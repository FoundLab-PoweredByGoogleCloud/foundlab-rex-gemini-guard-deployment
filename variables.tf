# ══════════════════════════════════════════════════════════════════════════════
# variables.tf — REX Gemini Guard · Marketplace Buyer Deployment
# FoundLab · security@foundlab.com.br
#
# These variables are populated automatically from schema.yaml values
# collected during the GCP Marketplace purchase/deployment flow.
# The buyer never edits this file directly.
# ══════════════════════════════════════════════════════════════════════════════

# The buyer's GCP project. Injected automatically by the Marketplace runtime.
variable "project_id" {
  type        = string
  description = "GCP Project ID where REX Gemini Guard will be deployed."
}

# The buyer's domain — used for the managed SSL certificate.
variable "domain_name" {
  type        = string
  description = "Fully qualified domain name for the HTTPS endpoint (e.g. rex.yourcompany.com)."
}

# Deployment region — defaults to São Paulo for LGPD/BCB compliance.
variable "region" {
  type        = string
  default     = "southamerica-east1"
  description = "GCP region. Default is southamerica-east1 (São Paulo) for Brazilian data residency."
}

# Scaling floor — 1 keeps an instance warm at all times.
variable "min_instances" {
  type        = number
  default     = 1
  description = "Minimum Cloud Run instances. Use 1+ for production to eliminate cold starts."
}

# Scaling ceiling — protects the buyer from unexpected billing spikes.
variable "max_instances" {
  type        = number
  default     = 200
  description = "Maximum Cloud Run instances. Acts as a hard cost-protection cap."
}

# Optional alert email — can be left empty and configured later.
variable "notification_email" {
  type        = string
  default     = ""
  description = "Email for Cloud Monitoring critical alerts. Leave empty to configure later."
}

# Whether to include the API Gateway governance layer.
variable "api_gateway_enabled" {
  type        = bool
  default     = true
  description = "Deploy API Gateway for additional governance and monitoring."
}

# Optional: Enable Redis cache (default: false).
variable "enable_cache" {
  type        = bool
  default     = false
  description = "Enable Redis cache (optional). Default is false for Zero Persistence."
}

# ── Internal: FoundLab image reference (not exposed to buyer) ─────────────────
# This points to the pre-built, signed image published in FoundLab's
# Artifact Registry. Buyers receive this image as part of their subscription.
# The image tag is pinned by FoundLab at release time — buyers do not manage it.
variable "foundlab_image" {
  type        = string
  default     = "southamerica-east1-docker.pkg.dev/your-project-id/rex-guard-repo/rex-gemini-guard:1.0.0"
  description = "Pre-built FoundLab image. Managed by FoundLab — do not override."
}

# WAF Rate Limiting
variable "waf_rate_limit_requests" {
  type        = number
  default     = 100
  description = "Maximum requests allowed per interval per IP before throttling."
}

variable "waf_rate_limit_interval_sec" {
  type        = number
  default     = 60
  description = "Time interval in seconds for rate limiting."
}
