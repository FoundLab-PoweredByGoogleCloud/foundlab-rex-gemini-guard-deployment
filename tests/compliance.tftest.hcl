# Simula o provider do GCP para não pedir credenciais nem gerar custo
mock_provider "google" {}
mock_provider "google-beta" {}

# Variáveis para teste
variables {
  project_id   = "mock-project-id"
  region       = "us-central1"
  environment  = "test"
  domain_name  = "mock.domain.com"
  image_tag    = "v1.0.0"
  github_owner = "mock-owner"
  github_repo  = "mock-repo"
}

# --- Teste 1: Governança do BigQuery (Imutabilidade) ---
run "validar_bigquery_ledger_imutabilidade" {
  command = plan

  # Valida se a proteção contra deleção está ativa (WORM-by-policy)
  assert {
    condition     = google_bigquery_table.decision_ledger.deletion_protection == true
    error_message = "VIOLAÇÃO DE GOVERNANÇA: A tabela de ledger DEVE ter deletion_protection = true para garantir a imutabilidade forense."
  }

  # Valida se o ID da tabela está correto (decision_ledger)
  assert {
    condition     = google_bigquery_table.decision_ledger.table_id == "decision_ledger"
    error_message = "Nome da tabela de ledger incorreto."
  }
}

# --- Teste 2: Governança do Cloud Run (Zero-Persistence & Segurança) ---
run "validar_cloud_run_zero_persistence" {
  command = plan

  # Valida se o Cloud Run está configurado para não aceitar tráfego público direto
  assert {
    condition     = google_cloud_run_v2_service.rex_guard.ingress == "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER"
    error_message = "VIOLAÇÃO DE SEGURANÇA: O Cloud Run deve aceitar tráfego APENAS do Load Balancer interno (ingress = internal-and-cloud-load-balancing)."
  }

  # Valida timeout para sessões longas de IA (SSE Streaming)
  assert {
    condition     = google_cloud_run_v2_service.rex_guard.template[0].timeout == "900s"
    error_message = "VIOLAÇÃO DE SLA: O timeout do Cloud Run deve ser de 900s para suportar streaming de IA."
  }
}

# --- Teste 3: Governança do KMS (Segurança Criptográfica) ---
run "validar_kms_assinatura" {
  command = plan

  # Valida se a chave não pode ser destruída (Não-Repúdio)
  assert {
    condition     = google_kms_crypto_key.decision_signing_key.lifecycle[0].prevent_destroy == true
    error_message = "VIOLAÇÃO DE AUDITORIA: A chave de assinatura KMS DEVE ter prevent_destroy = true."
  }

  # Valida o algoritmo de assinatura (ECDSA P-256)
  assert {
    condition     = google_kms_crypto_key.decision_signing_key.version_template[0].algorithm == "EC_SIGN_P256_SHA256"
    error_message = "VIOLAÇÃO DE CRIPTOGRAFIA: O algoritmo de assinatura DEVE ser EC_SIGN_P256_SHA256."
  }
}

# --- Teste 4: Governança de Rede (WAF / Cloud Armor) ---
run "validar_cloud_armor_waf" {
  command = plan

  # Valida se a política de segurança está atrelada ao Backend Service
  assert {
    condition     = google_compute_backend_service.rex_backend.security_policy != null
    error_message = "VIOLAÇÃO DE SEGURANÇA: O Backend Service DEVE ter uma política de Cloud Armor associada."
  }
}
