# ══════════════════════════════════════════════════════════════════════════════
# compliance.tf — REX Gemini Guard
# Additional Compliance & Governance Components (DLP, API Gateway, Redis)
# ══════════════════════════════════════════════════════════════════════════════

# ── API Gateway (Governance Layer) ─────────────────────────────────────────────
# Manages access, monitoring, and security policies at the edge.

resource "google_api_gateway_api" "rex_api" {
  count        = var.api_gateway_enabled ? 1 : 0
  provider     = google-beta
  api_id       = "rex-guard-api"
  display_name = "REX Gemini Guard API"
  labels       = local.labels

  depends_on = [google_project_service.apis]
}

resource "google_api_gateway_api_config" "rex_api_config" {
  count                = var.api_gateway_enabled ? 1 : 0
  provider             = google-beta
  api                  = google_api_gateway_api.rex_api[0].api_id
  api_config_id_prefix = "rex-config-"
  display_name         = "REX Guard Config v1"
  labels               = local.labels

  openapi_documents {
    document {
      path = "openapi.yaml"
      contents = base64encode(templatefile("${path.module}/openapi.yaml", {
        project_id  = var.project_id
        region      = var.region
        backend_url = google_cloud_run_v2_service.rex_guard.uri
      }))
    }
  }

  gateway_config {
    backend_config {
      google_service_account = google_service_account.rex_guard.email
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "google_api_gateway_gateway" "rex_gateway" {
  count        = var.api_gateway_enabled ? 1 : 0
  provider     = google-beta
  api_config   = google_api_gateway_api_config.rex_api_config[0].id
  gateway_id   = "rex-guard-gateway"
  display_name = "REX Guard Gateway"
  region       = var.region
  labels       = local.labels
}

# ── Sensitive Data Protection (Cloud DLP) ──────────────────────────────────────
# Scans and identifies sensitive data patterns (PII) for compliance auditing.

resource "google_data_loss_prevention_inspect_template" "rex_dlp_template" {
  parent       = "projects/${var.project_id}/locations/${var.region}"
  display_name = "REX PII Scanner Template"
  description  = "Scans for CPF, CNPJ, Email, and Credit Card numbers."

  inspect_config {
    info_types { name = "BRAZIL_CPF" }
    info_types { name = "BRAZIL_CNPJ" }
    info_types { name = "EMAIL_ADDRESS" }
    info_types { name = "CREDIT_CARD_NUMBER" }

    min_likelihood = "LIKELY"
  }
}

# ── Memorystore (Redis) - OPTIONAL ─────────────────────────────────────────────
# Disabled by default to maintain "Zero Persistence". Enable only if caching is strictly required.

resource "google_redis_instance" "rex_cache" {
  count          = var.enable_cache ? 1 : 0
  name           = "rex-guard-cache"
  tier           = "BASIC"
  memory_size_gb = 1
  region         = var.region
  redis_version  = "REDIS_6_X"
  display_name   = "REX Guard Cache (Optional)"
  labels         = local.labels

  authorized_network = "default" # Adjust if using Custom VPC
}
