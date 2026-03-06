# Status da Arquitetura vs. Implementação

Comparativo entre o diagrama de arquitetura planejado (FoundLab REX GCP Architecture) e a implementação atual (Terraform + Código).

## ✅ Implementado (100% Funcional)

Os componentes principais (Core) estão todos codificados e prontos no Terraform.

| Componente (Diagrama) | Implementação (Código/Terraform) | Status |
| :--- | :--- | :--- |
| **Clients** | HTTP Clients (cURL, Postman, Web) | ✅ OK |
| **Cloud Load Balancing** | `google_compute_global_forwarding_rule` (HTTPS Global) | ✅ OK |
| **Cloud Armor** | `google_compute_security_policy` (WAF com regras OWASP) | ✅ OK |
| **Cloud Run** | `google_cloud_run_v2_service` (Zero-Persistence Node.js) | ✅ OK |
| **Vertex AI** | Integração via SDK (`@google-cloud/vertexai`) | ✅ OK |
| **Ledger (BigQuery)** | Tabela `decision_ledger` (Append-Only) | ✅ OK |
| **Secret Manager** | Injeção de segredos em tempo de execução | ✅ OK |
| **Cloud KMS** | Assinatura digital das decisões (`cryptoKeyVersions`) | ✅ OK |
| **Monitoração** | Cloud Logging & Monitoring (ativados por padrão) | ✅ OK |

## ⚠️ Diferenças / Adaptações

Pequenas divergências entre o desenho conceitual e a prática da infraestrutura.

| Componente (Diagrama) | Implementação Real | Motivo |
| :--- | :--- | :--- |
| **API Gateway** | **Substituído pelo Load Balancer** | O Load Balancer Global já faz o roteamento L7 e SSL Offloading. O "API Gateway" do GCP adicionaria latência e custo desnecessário para um proxy simples. |
| **Sensitive Data Protection** | **Implementação via Código (App)** | O diagrama sugere Cloud DLP. Atualmente, a proteção é feita no código (hashing SHA-256 e redação de logs). **Sugestão:** Adicionar Cloud DLP no futuro para sanitização ativa de PII. |

## ❌ Não Implementado (Propositalmente?)

Itens marcados com "?" no diagrama.

| Componente | Status | Análise |
| :--- | :--- | :--- |
| **Memorystore (Redis)** | ❌ Off | **Correto.** Para manter a garantia de "Zero-Persistence" (sem estado), não usamos cache persistente. O app é stateless. |
| **Apigee** | ❌ Off | **Correto.** Apigee é uma solução Enterprise cara. O Cloud Armor + Load Balancer cobrem 90% dos casos de segurança necessários para o MVP. |

---

**Conclusão:** O projeto está **Pronto para Produção (MVP)** e segue rigorosamente os princípios de Zero Trust e Zero Persistence.
