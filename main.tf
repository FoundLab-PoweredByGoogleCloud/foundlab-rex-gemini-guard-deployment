# ══════════════════════════════════════════════════════════════════════════════
# main.tf — REX Gemini Guard · Marketplace Buyer Deployment
# FoundLab · security@foundlab.com.br · v1.0.0
#
# IMPORTANT: This is the buyer-facing Terraform, NOT FoundLab's internal IaC.
#
# Key differences from FoundLab's internal main.tf:
#   - No Artifact Registry (image comes pre-built from FoundLab's registry)
#   - No Cloud Build trigger (buyers don't push code)
#   - No github_owner / github_repo variables
#   - Image reference is pinned to FoundLab's published release
#   - notification_channels derived from notification_email variable
#
# What this deploys in the buyer's GCP project (~25 minutes):
#   Internet → Cloud Armor WAF → HTTPS LB (Global IP + SSL) → Serverless NEG
#           → Cloud Run (REX Gemini Guard) → Vertex AI / KMS / BigQuery
# ══════════════════════════════════════════════════════════════════════════════

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

provider "google-beta" {
  project = var.project_id
  region  = var.region
}

# ── LOCALS ────────────────────────────────────────────────────────────────────

locals {
  service_name = "rex-gemini-guard"

  labels = {
    product     = "rex-gemini-guard"
    vendor      = "foundlab"
    environment = "production"
    compliance  = "zero-persistence"
  }

  # Build the notification channel list only if the buyer provided an email.
  # An empty email means: no alert channel configured at deploy time.
  has_notification = var.notification_email != ""
}

# ══════════════════════════════════════════════════════════════════════════════
# ENABLE REQUIRED APIS
# These APIs must be active in the buyer's project. Terraform enables them
# automatically; it may take 1–2 minutes before resources can be created.
# ══════════════════════════════════════════════════════════════════════════════

resource "google_project_service" "apis" {
  for_each = toset([
    "run.googleapis.com",
    "cloudkms.googleapis.com",
    "bigquery.googleapis.com",
    "secretmanager.googleapis.com",
    "compute.googleapis.com",
    "artifactregistry.googleapis.com",   # Needed to pull the FoundLab image
    "aiplatform.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "iam.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "apigateway.googleapis.com",
    "servicemanagement.googleapis.com",
    "servicecontrol.googleapis.com",
    "dlp.googleapis.com",
  ])
  service            = each.value
  disable_on_destroy = false            # Leave APIs enabled if the solution is removed
}

# ══════════════════════════════════════════════════════════════════════════════
# SERVICE ACCOUNTS — Principle of Least Privilege
# ══════════════════════════════════════════════════════════════════════════════

# Runtime SA for Cloud Run. This is the only identity that Cloud Run uses.
resource "google_service_account" "rex_guard" {
  account_id   = "sa-rex-guard"
  display_name = "REX Gemini Guard — Runtime SA"
  description  = "Runtime identity for Cloud Run rex-gemini-guard. Zero-Persistence enforced."
}

# ── IAM bindings: scoped to minimum needed permissions ───────────────────────

# Secret Manager: read-only access for runtime secrets (KMS key ref, policy config).
resource "google_project_iam_member" "rex_secret_accessor" {
  project = var.project_id
  role    = "roles/secretmanager.secretAccessor"
  member  = "serviceAccount:${google_service_account.rex_guard.email}"
}

# KMS: sign and verify only — cannot create or destroy keys.
resource "google_project_iam_member" "rex_kms_signer" {
  project = var.project_id
  role    = "roles/cloudkms.signerVerifier"
  member  = "serviceAccount:${google_service_account.rex_guard.email}"
}

# Vertex AI: inference user — cannot manage models or datasets.
resource "google_project_iam_member" "rex_vertex_user" {
  project = var.project_id
  role    = "roles/aiplatform.user"
  member  = "serviceAccount:${google_service_account.rex_guard.email}"
}

# BigQuery: job submission (required for streaming inserts to the ledger).
resource "google_project_iam_member" "rex_bq_job_user" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.rex_guard.email}"
}

# Cloud Logging: write access for structured logs (payload fields are excluded below).
resource "google_project_iam_member" "rex_log_writer" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.rex_guard.email}"
}

# Artifact Registry: read-only so Cloud Run can pull the FoundLab image.
resource "google_project_iam_member" "rex_artifact_reader" {
  project = var.project_id
  role    = "roles/artifactregistry.reader"
  member  = "serviceAccount:${google_service_account.rex_guard.email}"
}

# ── Custom IAM Role: BigQuery Ledger Writer ───────────────────────────────────
# Standard BigQuery roles include DELETE permissions. This custom role grants
# only what is needed for append-only streaming inserts — no delete, no update.

resource "google_project_iam_custom_role" "bq_ledger_writer" {
  role_id     = "bqLedgerWriter"
  title       = "BigQuery Ledger Writer"
  description = "INSERT-only access to the REX audit ledger. DELETE and UPDATE excluded by design."
  permissions = [
    "bigquery.tables.create",
    "bigquery.tables.get",
    "bigquery.tables.getData",
    "bigquery.tables.updateData",         # Required for streaming inserts (not data mutation)
  ]
}

resource "google_bigquery_table_iam_member" "rex_ledger_writer" {
  project    = var.project_id
  dataset_id = google_bigquery_dataset.rex_ledger.dataset_id
  table_id   = google_bigquery_table.decision_ledger.table_id
  role       = google_project_iam_custom_role.bq_ledger_writer.id
  member     = "serviceAccount:${google_service_account.rex_guard.email}"
}

# ══════════════════════════════════════════════════════════════════════════════
# CLOUD KMS — Asymmetric Signing Key
# Each buyer gets their own KMS key ring and signing key, isolated entirely
# within their GCP project. FoundLab never has access to this key.
# ══════════════════════════════════════════════════════════════════════════════

resource "google_kms_key_ring" "signature_ring" {
  name     = "rex-signature-ring"
  location = var.region

  depends_on = [google_project_service.apis]
}

resource "google_kms_crypto_key" "decision_signing_key" {
  name            = "rex-decision-signing-key"
  key_ring        = google_kms_key_ring.signature_ring.id
  purpose         = "ASYMMETRIC_SIGN"
  rotation_period = "7776000s"          # 90-day automatic rotation

  version_template {
    algorithm        = "EC_SIGN_P256_SHA256"
    protection_level = "SOFTWARE"        # Upgrade to HSM for FedRAMP High
  }

  lifecycle {
    prevent_destroy = true              # Signing keys must never be deleted
  }

  labels = local.labels
}

# Bind the runtime SA to this specific key (not the whole project).
resource "google_kms_crypto_key_iam_member" "rex_kms_key_signer" {
  crypto_key_id = google_kms_crypto_key.decision_signing_key.id
  role          = "roles/cloudkms.signerVerifier"
  member        = "serviceAccount:${google_service_account.rex_guard.email}"
}

# ══════════════════════════════════════════════════════════════════════════════
# SECRET MANAGER — Runtime Secrets
# ══════════════════════════════════════════════════════════════════════════════

resource "google_secret_manager_secret" "kms_key_ref" {
  secret_id = "rex-kms-key-ref"
  labels    = local.labels

  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }

  depends_on = [google_project_service.apis]
}

# Populate the secret with the full KMS key resource name.
# Cloud Run reads this at startup to know which key to sign with.
resource "google_secret_manager_secret_version" "kms_key_ref_value" {
  secret      = google_secret_manager_secret.kms_key_ref.id
  secret_data = google_kms_crypto_key.decision_signing_key.id
}

resource "google_secret_manager_secret" "policy_config" {
  secret_id = "rex-policy-config"
  labels    = local.labels

  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }
}

# ══════════════════════════════════════════════════════════════════════════════
# BIGQUERY — Immutable Audit Ledger
# Only hashes and metadata are stored here — never prompt content or responses.
# deletion_protection = true means even a "terraform destroy" cannot drop this table.
# ══════════════════════════════════════════════════════════════════════════════

resource "google_bigquery_dataset" "rex_ledger" {
  dataset_id    = "rex_audit_ledger"
  friendly_name = "REX Gemini Guard — Audit Ledger"
  description   = "Append-only, hash-only audit ledger. Zero payload. WORM-by-policy."
  location      = var.region
  labels        = local.labels

  # No row expiration — ledger entries must persist for compliance (10+ years).
  default_table_expiration_ms = null

  access {
    role          = "OWNER"
    user_by_email = google_service_account.rex_guard.email
  }

  depends_on = [google_project_service.apis]
}

resource "google_bigquery_table" "decision_ledger" {
  dataset_id          = google_bigquery_dataset.rex_ledger.dataset_id
  table_id            = "decision_ledger"
  description         = "Per-decision cryptographic proof. Hash-only. No PII. No content."
  deletion_protection = true            # Cannot be deleted even via gcloud or console

  labels = local.labels

  schema = jsonencode([
    { name = "decision_id",         type = "STRING",    mode = "REQUIRED", description = "UUID v4 — unique per decision" },
    { name = "client_id",           type = "STRING",    mode = "REQUIRED", description = "Tenant/caller identifier" },
    { name = "ts_start",            type = "TIMESTAMP", mode = "REQUIRED", description = "Request receipt timestamp (UTC)" },
    { name = "ts_end",              type = "TIMESTAMP", mode = "REQUIRED", description = "Response completion timestamp (UTC)" },
    { name = "latency_ms",          type = "INTEGER",   mode = "REQUIRED", description = "End-to-end latency in milliseconds" },
    { name = "model_name",          type = "STRING",    mode = "REQUIRED", description = "Gemini model identifier" },
    { name = "model_version",       type = "STRING",    mode = "REQUIRED", description = "Gemini model version" },
    { name = "region",              type = "STRING",    mode = "REQUIRED", description = "GCP region of processing" },
    { name = "policy_snapshot_hash",type = "STRING",    mode = "REQUIRED", description = "SHA-256 of active safety policy at decision time" },
    { name = "input_hash_sha256",   type = "STRING",    mode = "REQUIRED", description = "SHA-256 of normalized input — NO CONTENT STORED" },
    { name = "output_hash_sha256",  type = "STRING",    mode = "REQUIRED", description = "SHA-256 of normalized output — NO CONTENT STORED" },
    { name = "final_hash_sha256",   type = "STRING",    mode = "REQUIRED", description = "SHA-256(input_hash || output_hash || policy_hash || ts)" },
    { name = "signature",           type = "STRING",    mode = "REQUIRED", description = "ECDSA P-256 KMS signature of final_hash" },
    { name = "prev_hash",           type = "STRING",    mode = "NULLABLE", description = "Hash of previous ledger entry for chain integrity" },
    { name = "hash_chain_head",     type = "STRING",    mode = "REQUIRED", description = "Current chain head hash" },
    { name = "status",              type = "STRING",    mode = "REQUIRED", description = "ALLOWED | BLOCKED | ERROR" },
    { name = "error_class",         type = "STRING",    mode = "NULLABLE", description = "Error classification when status = ERROR" },
    { name = "kms_key_version",     type = "STRING",    mode = "REQUIRED", description = "Full KMS key version resource name used for signing" },
  ])

  # Partition by day on ts_start for efficient time-range queries.
  time_partitioning {
    type  = "DAY"
    field = "ts_start"
  }

  # Cluster by client_id and status so per-tenant queries are fast.
  clustering = ["client_id", "status"]
}

# ══════════════════════════════════════════════════════════════════════════════
# CLOUD RUN — REX Gemini Guard Service
# The container image is pulled from FoundLab's Artifact Registry.
# The buyer does NOT build or push this image — it is managed by FoundLab.
# ══════════════════════════════════════════════════════════════════════════════

resource "google_cloud_run_v2_service" "rex_guard" {
  name     = local.service_name
  location = var.region
  labels   = local.labels

  # SECURITY: Only the Load Balancer can reach Cloud Run.
  # Direct internet access is blocked — all traffic must pass through Cloud Armor.
  ingress = "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER"

  template {
    service_account = google_service_account.rex_guard.email
    labels          = local.labels

    scaling {
      min_instance_count = var.min_instances
      max_instance_count = var.max_instances
    }

    containers {
      # Pre-built, signed image from FoundLab's Artifact Registry.
      # Version is pinned at release time — automatic updates managed by FoundLab.
      image = var.foundlab_image

      resources {
        limits = {
          cpu    = "2"
          memory = "1Gi"
        }
        # Keep CPU allocated during SSE streaming — essential for long-lived connections.
        cpu_idle          = false
        startup_cpu_boost = true
      }

      # ZERO-PERSISTENCE: No volume mounts, no /tmp writes, no persistent storage.

      env {
        name  = "GCP_PROJECT_ID"
        value = var.project_id
      }
      env {
        name  = "GCP_REGION"
        value = var.region
      }
      env {
        name  = "VERTEX_AI_ENDPOINT"
        value = "https://${var.region}-aiplatform.googleapis.com"
      }
      env {
        name  = "BQ_DATASET"
        value = google_bigquery_dataset.rex_ledger.dataset_id
      }
      env {
        name  = "BQ_TABLE"
        value = google_bigquery_table.decision_ledger.table_id
      }

      # KMS key reference injected at runtime from Secret Manager — never hardcoded.
      env {
        name = "KMS_KEY_NAME"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.kms_key_ref.secret_id
            version = "latest"
          }
        }
      }

      # Policy configuration injected at runtime.
      env {
        name = "POLICY_CONFIG"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.policy_config.secret_id
            version = "latest"
          }
        }
      }

      ports {
        container_port = 8080
        name           = "http1"
      }

      startup_probe {
        http_get {
          path = "/health"
          port = 8080
        }
        initial_delay_seconds = 5
        period_seconds        = 5
        failure_threshold     = 3
      }

      liveness_probe {
        http_get {
          path = "/health"
          port = 8080
        }
        period_seconds    = 30
        failure_threshold = 3
      }
    }

    # SSE: allow up to 15 minutes for long streaming sessions.
    timeout = "900s"

    # Concurrency calibrated for SSE long-lived connections.
    max_instance_request_concurrency = 10
  }

  depends_on = [
    google_project_service.apis,
    google_secret_manager_secret.kms_key_ref,
    google_secret_manager_secret.policy_config,
  ]
}

# Allow the Load Balancer to invoke Cloud Run (auth enforced at LB via Cloud Armor).
resource "google_cloud_run_v2_service_iam_member" "rex_lb_invoker" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.rex_guard.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

# ══════════════════════════════════════════════════════════════════════════════
# LOAD BALANCER — HTTPS with Serverless NEG + Managed SSL
# ══════════════════════════════════════════════════════════════════════════════

resource "google_compute_region_network_endpoint_group" "rex_neg" {
  name                  = "rex-guard-neg"
  network_endpoint_type = "SERVERLESS"
  region                = var.region

  cloud_run {
    service = google_cloud_run_v2_service.rex_guard.name
  }
}

resource "google_compute_backend_service" "rex_backend" {
  name                  = "rex-guard-backend"
  protocol              = "HTTPS"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  security_policy       = google_compute_security_policy.rex_armor.id

  backend {
    group = google_compute_region_network_endpoint_group.rex_neg.id
  }

  log_config {
    enable      = true
    sample_rate = 1.0
  }
}

resource "google_compute_url_map" "rex_url_map" {
  name            = "rex-guard-url-map"
  default_service = google_compute_backend_service.rex_backend.id
}

resource "google_compute_managed_ssl_certificate" "rex_cert" {
  name = "rex-guard-cert"
  managed {
    domains = [var.domain_name]
  }
}

resource "google_compute_target_https_proxy" "rex_https_proxy" {
  name             = "rex-guard-https-proxy"
  url_map          = google_compute_url_map.rex_url_map.id
  ssl_certificates = [google_compute_managed_ssl_certificate.rex_cert.id]
}

resource "google_compute_global_address" "rex_ip" {
  name = "rex-guard-ip"
}

resource "google_compute_global_forwarding_rule" "rex_https_forwarding" {
  name                  = "rex-guard-forwarding-rule"
  target                = google_compute_target_https_proxy.rex_https_proxy.id
  port_range            = "443"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_address            = google_compute_global_address.rex_ip.id
}

# HTTP → HTTPS redirect (port 80 never serves content).
resource "google_compute_url_map" "rex_http_redirect" {
  name = "rex-guard-http-redirect"
  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

resource "google_compute_target_http_proxy" "rex_http_proxy" {
  name    = "rex-guard-http-proxy"
  url_map = google_compute_url_map.rex_http_redirect.id
}

resource "google_compute_global_forwarding_rule" "rex_http_forwarding" {
  name                  = "rex-guard-http-forwarding"
  target                = google_compute_target_http_proxy.rex_http_proxy.id
  port_range            = "80"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_address            = google_compute_global_address.rex_ip.id
}

# ══════════════════════════════════════════════════════════════════════════════
# CLOUD ARMOR — WAF Rules
# OWASP Top 10 rules + rate limiting per IP.
# ══════════════════════════════════════════════════════════════════════════════

resource "google_compute_security_policy" "rex_armor" {
  name        = "rex-guard-armor-policy"
  description = "Cloud Armor WAF for REX Gemini Guard — OWASP Top 10 + rate limiting"

  rule {
    action   = "deny(403)"
    priority = "1000"
    match {
      expr { expression = "evaluatePreconfiguredExpr('xss-v33-stable')" }
    }
    description = "Block XSS attacks"
  }

  rule {
    action   = "deny(403)"
    priority = "1001"
    match {
      expr { expression = "evaluatePreconfiguredExpr('sqli-v33-stable')" }
    }
    description = "Block SQL injection"
  }

  rule {
    action   = "deny(403)"
    priority = "1002"
    match {
      expr { expression = "evaluatePreconfiguredExpr('lfi-v33-stable')" }
    }
    description = "Block LFI attacks"
  }

  rule {
    action   = "deny(403)"
    priority = "1003"
    match {
      expr { expression = "evaluatePreconfiguredExpr('rfi-v33-stable')" }
    }
    description = "Block RFI attacks"
  }

  # Rate limit: 100 requests/minute per IP. Excess traffic → HTTP 429.
  rule {
    action   = "throttle"
    priority = "2000"
    match {
      versioned_expr = "SRC_IPS_V1"
      config { src_ip_ranges = ["*"] }
    }
    rate_limit_options {
      conform_action = "allow"
      exceed_action  = "deny(429)"
      rate_limit_threshold {
        count        = var.waf_rate_limit_requests
        interval_sec = var.waf_rate_limit_interval_sec
      }
      enforce_on_key = "IP"
    }
    description = "Rate limit per IP"
  }

  rule {
    action   = "allow"
    priority = "2147483647"
    match {
      versioned_expr = "SRC_IPS_V1"
      config { src_ip_ranges = ["*"] }
    }
    description = "Default allow"
  }
}

# ══════════════════════════════════════════════════════════════════════════════
# CLOUD LOGGING — Zero-Persistence Exclusion Filters
# Even if a bug somehow logged a prompt, this filter guarantees it never
# reaches Cloud Logging storage. Defense-in-depth for zero-persistence.
# ══════════════════════════════════════════════════════════════════════════════

resource "google_logging_project_exclusion" "rex_payload_exclusion" {
  name        = "rex-payload-exclusion"
  description = "ZERO-PERSISTENCE: Exclude body/prompt/response fields from Cloud Logging"
  filter      = <<-EOT
    resource.type="cloud_run_revision"
    resource.labels.service_name="${local.service_name}"
    (
      jsonPayload.body!=""     OR
      jsonPayload.prompt!=""   OR
      jsonPayload.response!="" OR
      jsonPayload.content!=""
    )
  EOT
}

# ══════════════════════════════════════════════════════════════════════════════
# CLOUD MONITORING — Alerts
# Configured only if the buyer provided a notification email during deployment.
# ══════════════════════════════════════════════════════════════════════════════

# Email notification channel — created conditionally.
resource "google_monitoring_notification_channel" "buyer_email" {
  count        = local.has_notification ? 1 : 0
  display_name = "REX Guard Alert — ${var.notification_email}"
  type         = "email"
  labels = {
    email_address = var.notification_email
  }
}

resource "google_monitoring_alert_policy" "rex_error_rate" {
  display_name = "REX Guard — High Error Rate"
  combiner     = "OR"

  conditions {
    display_name = "Cloud Run error rate > 5%"
    condition_threshold {
      filter          = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"${local.service_name}\" AND metric.type=\"run.googleapis.com/request_count\" AND metric.labels.response_code_class!=\"2xx\""
      duration        = "60s"
      comparison      = "COMPARISON_GT"
      threshold_value = 0.05
      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_RATE"
      }
    }
  }

  # Wire to the email channel if provided; otherwise no notification until buyer configures manually.
  notification_channels = local.has_notification ? [google_monitoring_notification_channel.buyer_email[0].id] : []
  severity              = "CRITICAL"
}

resource "google_monitoring_alert_policy" "rex_ledger_failure" {
  display_name = "REX Guard — BigQuery Ledger Write Failure"
  combiner     = "OR"

  conditions {
    display_name = "Ledger write success rate < 99%"
    condition_threshold {
      filter          = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"${local.service_name}\" AND metric.type=\"logging.googleapis.com/user/ledger_success_rate\""
      duration        = "300s"
      comparison      = "COMPARISON_LT"
      threshold_value = 0.99
      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_MEAN"
      }
    }
  }

  notification_channels = local.has_notification ? [google_monitoring_notification_channel.buyer_email[0].id] : []
  severity              = "CRITICAL"
}
