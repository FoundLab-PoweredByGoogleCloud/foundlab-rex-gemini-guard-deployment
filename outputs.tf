# ══════════════════════════════════════════════════════════════════════════════
# outputs.tf — REX Gemini Guard · Marketplace Buyer Deployment
# FoundLab · security@foundlab.com.br
#
# These outputs are displayed to the buyer after a successful deployment,
# both in the GCP Marketplace console and via `terraform output`.
# The most important one is load_balancer_ip — the buyer must create a
# DNS A record pointing their domain to this IP before SSL will activate.
# ══════════════════════════════════════════════════════════════════════════════

# The static IP the buyer must point their DNS A record to.
# SSL certificate provisioning only completes after DNS propagation.
output "load_balancer_ip" {
  description = "Global static IP for the HTTPS Load Balancer. Create a DNS A record: <domain_name> → <this IP>."
  value       = google_compute_global_address.rex_ip.address
}

# The DNS instruction shown prominently — the most common post-deploy action.
output "dns_instruction" {
  description = "Step-by-step DNS instruction to activate the SSL certificate."
  value       = "Create a DNS A record: ${var.domain_name} → ${google_compute_global_address.rex_ip.address}"
}

# Health check URL — buyer can hit this immediately after DNS propagates.
output "health_check_url" {
  description = "Health check endpoint. Returns HTTP 200 with zero_persistence: true when deployment is healthy."
  value       = "https://${var.domain_name}/health"
}

# Decision API endpoint — the main integration point for the buyer's applications.
output "decision_api_url" {
  description = "REX Gemini Guard decision endpoint. POST prompts here with an Authorization: Bearer token."
  value       = "https://${var.domain_name}/v1/decision"
}

# BigQuery ledger table — useful for compliance queries and audit reporting.
output "bigquery_ledger_table" {
  description = "Full BigQuery table ID for the audit ledger. Query here for compliance reports."
  value       = "${var.project_id}.${google_bigquery_dataset.rex_ledger.dataset_id}.${google_bigquery_table.decision_ledger.table_id}"
}

# KMS signing key — shown so the buyer can verify signatures independently.
output "kms_signing_key" {
  description = "Full resource name of the ECDSA P-256 signing key used for decision signatures."
  value       = google_kms_crypto_key.decision_signing_key.id
  sensitive   = true
}

# Runtime service account — useful if the buyer needs to grant it additional permissions.
output "service_account_email" {
  description = "Runtime service account email (sa-rex-guard). Grant additional IAM roles here if needed."
  value       = google_service_account.rex_guard.email
}

# Cloud Run internal URL — for debugging only; not reachable from the internet.
output "cloud_run_url" {
  description = "Cloud Run internal service URL. Not directly reachable — use load_balancer_ip externally."
  value       = google_cloud_run_v2_service.rex_guard.uri
}

# Quick-start verification command — paste this into Cloud Shell after DNS propagates.
output "verify_command" {
  description = "Run this command in Cloud Shell to verify a successful deployment."
  value       = "curl -s https://${var.domain_name}/health | python3 -m json.tool"
}
