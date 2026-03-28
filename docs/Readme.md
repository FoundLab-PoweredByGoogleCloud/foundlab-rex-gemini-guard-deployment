# REX Foundation

## Declarative Infrastructure Control Layer for Runtime AI Governance

REX Foundation defines the institutional infrastructure layer that governs the runtime environment of **REX Gemini Guard**.

This repository provisions, secures, and version-controls the Google Cloud infrastructure responsible for cryptographic sealing, immutable audit trails, controlled environment separation, and production-grade infrastructure governance.

It does not contain application logic. It defines the structural trust boundary that supports it.

---

# 1. Architectural Intent

REX Foundation exists to ensure that runtime AI governance is not dependent on operational discipline alone, but is enforced by infrastructure constraints.

The design is guided by five invariants:

1. Infrastructure must be declarative and reproducible.
2. Runtime data must not persist beyond execution scope.
3. Only cryptographic proof artifacts are durable.
4. Production changes must be review-gated.
5. Access must be minimal, separated, and auditable.

---

# 2. System Boundaries

This repository controls:

- GCP project provisioning
- KMS key hierarchy and signing policies
- BigQuery audit ledger datasets
- Cloud Run runtime infrastructure
- IAM role boundaries
- CI/CD-based infrastructure changes
- Logging and monitoring baseline

It explicitly does NOT manage:

- Application source code
- Model logic
- Business rules
- External integrations

This separation reduces blast radius and simplifies audit review.

---

# 3. Environment Model

Two isolated environments are defined:

- staging
- prod

Each environment has independent:

- Service Accounts
- KMS keys
- BigQuery datasets
- Runtime services
- Terraform state prefixes

There is no shared runtime infrastructure between staging and production.

---

# 4. Repository Structure

```
rex-foundation/
│
├── versions.tf
├── providers.tf
│
├── bootstrap/
│   ├── backend.tf
│   └── state-bucket.tf
│
├── environments/
│   ├── staging/
│   ├── prod/
│
├── modules/
│   ├── project-factory/
│   ├── kms-signer/
│   ├── bigquery-ledger/
│   ├── cloudrun-runtime/
│   ├── iam/
│   └── logging/
│
└── .github/workflows/
    └── terraform.yml
```

The `bootstrap` layer provisions the remote Terraform state bucket and foundational resources.

The `modules` directory contains reusable, composable infrastructure components.

The `environments` directory defines concrete deployments.

---

# 5. Terraform Backend

Remote state is stored in Google Cloud Storage.

```hcl
terraform {
  backend "gcs" {
    bucket  = "rex-terraform-state"
    prefix  = "prod"
  }
}
```

Requirements:

- Versioning enabled
- Uniform bucket-level access enforced
- Access restricted to deployer service account
- State locking enforced
- No local state files committed

Terraform state integrity is considered a control surface.

---

# 6. Core Infrastructure Modules

## 6.1 KMS Signer Module

Provisions:

- KeyRing (per environment)
- CryptoKey using ECDSA\_P256\_SHA256
- Automatic rotation policy
- IAM binding restricted to signer service account

Runtime flow:

1. Payload hash (SHA-256)
2. asymmetricSign via KMS
3. Signature persisted in audit ledger

Only hashes are signed. Raw data is never persisted.

---

## 6.2 BigQuery Ledger Module

Creates:

- Dataset with retention policy
- Partitioned audit table
- Immutable schema

Minimum schema:

| Field          | Type      |
| -------------- | --------- |
| decision\_id   | STRING    |
| input\_hash    | STRING    |
| signature      | BYTES     |
| model\_version | STRING    |
| timestamp      | TIMESTAMP |

No prompts, responses, or PII are stored.

Retention configuration aligns with regulatory record-keeping requirements while respecting data minimization.

---

## 6.3 Cloud Run Runtime Module

Deploys:

- Stateless container
- Dedicated runtime Service Account
- Restricted ingress (no public mutation surfaces)
- Minimal IAM permissions

Runtime instances are ephemeral.

---

## 6.4 IAM Module

Defines explicit separation of roles:

- sa-runtime
- sa-deployer
- sa-kms-signer
- sa-audit-reader

No service account shares broad roles. No owner/editor roles in production.

---

## 6.5 Logging & Monitoring

Baseline configuration includes:

- Cloud Audit Logs enabled
- Log retention policies defined
- Export sink (optional) to centralized project
- Error reporting enabled for runtime services

Operational observability is mandatory, not optional.

---

# 7. CI/CD Governance

Infrastructure changes are applied via pipeline only.

Pipeline steps:

1. terraform init
2. terraform validate
3. terraform plan
4. Manual approval (production)
5. terraform apply

Production changes must not auto-apply.

All plans and applies are logged.

---

# 8. Org Policy Baseline

The following policies are expected at folder or org level:

- Disable legacy service account keys
- Restrict public IP assignment
- Enforce uniform bucket-level access
- Require CMEK for BigQuery datasets
- Restrict resource locations

These policies reduce configuration drift and accidental exposure.

---

# 9. Runtime Governance Flow

Conceptual flow:

Client → Cloud Run → Vertex AI → SHA-256 hash → KMS sign → BigQuery ledger

Inference artifacts are ephemeral. Proof artifacts are durable.

This distinction is foundational.

---

# 10. Compliance Positioning

This architecture supports alignment with:

- SOX (audit trail integrity)
- EU AI Act Article 12 (record-keeping)
- BACEN Resolution 538/2025 (model governance)
- LGPD data minimization principles

Compliance is achieved by structural enforcement rather than post-hoc documentation.

---

# 11. Operational Constraints

Mandatory constraints:

- No manual production changes
- No local Terraform state
- No shared service accounts
- No broad roles in prod
- No storage of raw inference data

Violations are considered control failures.

---

# 12. Design Scope

REX Foundation is intentionally minimal.

It implements only the infrastructure controls necessary to:

- Enforce runtime integrity
- Preserve decision auditability
- Maintain institutional discipline
- Avoid unnecessary enterprise complexity

Foundation Lite emphasizes control without operational paralysis.

---

# 13. Maturity Model

Level 1 — Manual infrastructure Level 2 — Terraform-managed projects Level 3 — Environment separation + CI/CD approval gates Level 4 — Org policy enforcement + centralized audit

REX Foundation targets Level 3 as baseline, extensible to Level 4.

---

# 14. Status

Version: v1.0 Scope: Foundation Lite Target Team Size: 2–5 engineers

Designed for execution discipline without enterprise overhead.

Control over complexity. Structure over improvisation. Proof over assumption.

