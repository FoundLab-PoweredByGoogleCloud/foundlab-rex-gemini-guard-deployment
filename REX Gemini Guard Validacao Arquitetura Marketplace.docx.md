**RELATÓRIO DE VALIDAÇÃO DE ARQUITETURA**

**Google Cloud Marketplace**

**REX Gemini Guard  |  FoundLab**

*Cloud Architecture Design (CAD) v2.0  —  GCP*

Documento oficial de validação para aprovação por CISO/CTO e aceitação no Google Cloud Marketplace

| Campo | Valor |
| :---- | :---- |
| Produto | REX Gemini Guard |
| Fornecedor | FoundLab |
| Tipo de Solução | SaaS — Reverse Proxy / Middleware de Governança para IA Generativa |
| Categoria no Marketplace | AI & Machine Learning / Security & Governance |
| Região de Deploy Primária | southamerica-east1 (São Paulo) |
| Modelo de Cobrança | Por Uso — Pay-per-decision (por 1.000 chamadas/invocações) |
| Versão do Documento | CAD v2.0 |
| Chief Architect | Alex Luiz Bolson |
| Status Google Partner | Google Cloud Select Technology Partner |
| 2RP Partner | Renê Esteves |
| Executivo de contas Google Cloud Brasil | Vito Colognori Ialongo |

# **1\. Resumo Executivo e Status Geral**

O REX Gemini Guard é uma solução de proxy reverso e camada de governança de missão crítica, posicionada para mediar e proteger a comunicação entre clientes consumidores (Dashboard ou API) e o Vertex AI (Gemini). Seu principal diferencial é o princípio de Zero-Persistence: nenhum dado de conteúdo (prompt ou resposta) é persistido em armazenamento secundário. A evidência de cada decisão é registrada exclusivamente como prova criptográfica (SHA-256 \+ ECDSA P-256 via Cloud KMS) em um ledger BigQuery append-only.

  **STATUS GERAL:  ⚠️  APROVADO COM RESSALVAS** 

| Pilar — Google Cloud Architecture Framework | Pontuação (0–10) | Observação |
| :---- | :---- | :---- |
| Excelência Operacional | 8 / 10 | CI/CD nativo Cloud Build \+ Artifact Registry; faltam SLOs formais publicados |
| Segurança | 9 / 10 | Zero-Persistence, KMS ECDSA, IAM PoLP, Cloud Armor OWASP — referência de mercado |
| Confiabilidade | 7 / 10 | Estratégias de fail-closed e circuit breakers definidas; SLA publicado pendente |
| Otimização de Custos | 8 / 10 | Serverless pay-per-use; COGS\_RATIO a ser validado via load tests |
| Performance | 7 / 10 | Concurrency=10 SSE bem justificado; testes de carga ainda pendentes |
| MÉDIA GERAL | 7,8 / 10 | Arquitetura sólida; itens abertos não bloqueadores críticos de Marketplace |

# **2\. Identificação e Contexto do Produto**

## **2.1 Nome do Produto e Tipo de Solução**

Nome: REX Gemini Guard — By FoundLab

Tipo: SaaS — Proxy reverso / middleware de governança para IA Generativa (Vertex AI Gemini) com Zero-Persistence e prova criptográfica por decisão.

O produto atua como um drop-in replacement transparente: a única modificação necessária no lado do cliente é a troca da Base URL / endpoint de destino, desviando chamadas do endpoint público do Gemini para o endpoint seguro do REX Guard.

## **2.2 Serviços GCP Utilizados**

| Serviço GCP | Camada | Função na Arquitetura |
| :---- | :---- | :---- |
| Cloud Run | Compute | Core da aplicação — serverless, stateless, SSE streaming (Fastify \+ React Static) |
| Vertex AI (Gemini) | AI / ML | Endpoint de inferência — streamGenerateContent (regional endpoint) |
| Cloud KMS (EC\_SIGN\_P256\_SHA256) | Segurança | Assinatura assimétrica ECDSA P-256 de cada decisão (não-repúdio) |
| BigQuery (Ledger Append-Only) | Governança | Ledger imutável WORM-by-Policy — apenas hashes e assinaturas, zero payload |
| Secret Manager | Segurança | Injeção segura de credenciais em runtime (zero segredos na imagem Docker) |
| Cloud Armor (WAF \+ Rate Limit) | Perímetro | DDoS L7, OWASP Top 10, rate limiting por IP e proteção para conexões SSE |
| HTTPS Load Balancer \+ Serverless NEG | Rede | Ponto de entrada TLS, IP anycast global, terminação SSL, roteamento para Cloud Run |
| Cloud Build \+ Artifact Registry | CI/CD | Pipeline CI/CD nativa GCP — build, test, push, deploy automatizado |
| Cloud Logging \+ Cloud Monitoring | Observabilidade | Logs de metadados (zero payload), métricas, alertas — sem conteúdo sensível |
| Sensitive Data Protection (Diagrama v1) | Governança | Identificado no diagrama v1 — integração para DLP futuro (out-of-scope atual) |
| Memorystore (Redis) | Performance | Identificado como opcional — cache de respostas para reduzir chamadas Vertex AI |

# **3\. Revisão de Arquitetura**

## **3.1 Topologia de Rede e Fluxo de Dados**

Fluxo de entrada (Ingress): Cliente → HTTPS Load Balancer (anycast global, terminação TLS) → Cloud Armor (WAF \+ Rate Limit) → Serverless NEG → Cloud Run (ingress=internal-and-cloud-load-balancing). O Cloud Run rejeita tráfego direto à sua URL padrão, forçando passagem pelo LB e pela camada Cloud Armor.

Fluxo de processamento in-memory: Cloud Run processa prompt/response exclusivamente em RAM (SSE streaming). Nenhum dado de conteúdo toca disco ou volume persistente.

Fluxo de evidência: Cloud Run → Cloud KMS (asymmetricSign SHA-256 final) → BigQuery Ledger (insertAll proof-only row, best-effort).

Fluxo de saída (Egress): Cloud Run → Vertex AI (streamGenerateContent, regional endpoint southamerica-east1). Recomendação de VPC Connector \+ Cloud NAT para IP fixo e allowlist em ambientes enterprise.

## **3.2 Configuração Recomendada do Cloud Run**

| Parâmetro | Valor Configurado | Justificativa |
| :---- | :---- | :---- |
| ingress | internal-and-cloud-load-balancing | Força passagem pelo LB; bloqueia acesso direto à URL padrão |
| concurrency | 10 (baseline) | Crítico para SSE — conexões longas mantêm recursos alocados; ajustar via load test |
| timeout | 900s (15 min) | Suporta sessões longas de streaming com LLMs avançados |
| max-instances | 200 (definido e limitado) | Fail-safe orçamentário — previne billing surpresa por picos ou ataques |
| cpu | 1 vCPU | Suficiente para overhead I/O de middleware e processamento de streaming |
| memory | 1–2 Gi | Calibrado por concorrência e tamanho médio de contexto de sessão |
| region | southamerica-east1 | Residência de dados no Brasil — conformidade LGPD |

## **3.3 Alta Disponibilidade e Escalabilidade**

* Cloud Run: escala horizontal automática zero → N instâncias, pay-as-you-go por CPU/memória ativamente consumidos.

* HTTPS Load Balancer: global, IP anycast, absorve picos em múltiplas regiões; backend Serverless NEG nativo.

* Estratégia de resiliência BigQuery: best-effort com timeout curto; ledger\_status=degraded retornado ao cliente sem afetar o streaming. Opção enterprise via Pub/Sub \+ Cloud Run Job assíncrono.

* Estratégia de resiliência Vertex AI: fail-closed por padrão (artefato de falha assinado com status vertex\_unavailable); failover controlado opcional (Pro→Flash ou mudança de região) sujeito a política/contrato.

* Circuit breakers: backoff/bloqueio temporário após N falhas consecutivas por tenant.

**4\. Segurança, Compliance e Boas Práticas**

## **4.1 Princípio de Zero-Persistence — Invariante Arquitetural**

Este é o diferencial central e invariante não-negociável da solução. Zero-Persistence significa que nenhum dado de conteúdo sensível (prompt, response, PII) é persistido em qualquer forma após o processamento da requisição:

* Camada de aplicação: framework web configurado para suprimir log de request.body e response.body; regras ESLint/TSLint no CI proibindo padrões de log de payload; SSE sem buffering em disco.

* Camada de plataforma: sem volumes persistentes (Persistent Disks, Filestore) nos containers; proibição de escrita em /tmp; Cloud Logging com exclusions que descartam campos body, prompt, input\_text, response\_data.

* Observabilidade: APM/tracing configurado para capturar apenas metadados (latência, status, decision\_id) — nunca payload de requisição.

* Fail-Closed: se o guardrail detectar configuração que permita persistência (LOG\_BODY=true, volume não autorizado montado), o serviço entra em estado de falha fechada, rejeita novas requisições e emite alerta de alta prioridade para SIEM/SOAR.

## **4.2 Evidência Criptográfica por Decisão**

Para cada decisão processada, o sistema gera e persiste no BigQuery Ledger APENAS os seguintes artefatos criptográficos (zero payload):

| Campo | Tipo | Descrição |
| :---- | :---- | :---- |
| decision\_id | UUID/ULID | Identificador único e rastreável da decisão |
| client\_id | Pseudônimo | Identificador lógico do cliente (sem PII) |
| ts\_start / ts\_end | Timestamp | Carimbos de tempo de início e fim |
| latency\_ms | Integer | Latência da decisão em ms |
| model\_name / model\_version | String | Modelo Gemini utilizado |
| region | String | Região de processamento |
| policy\_snapshot\_hash | SHA-256 | Hash do bundle de políticas ativas no momento da decisão |
| input\_hash\_sha256 | SHA-256 | Hash do prompt após normalização (irreversível) |
| output\_hash\_sha256 | SHA-256 | Hash da resposta final (irreversível) |
| final\_hash\_sha256 | SHA-256 | Hash canônico final do artefato |
| signature | ECDSA | Assinatura digital KMS EC\_SIGN\_P256\_SHA256 |
| prev\_hash / hash\_chain\_head | SHA-256 | Hash da decisão anterior (hash chain por cliente) |
| status | Enum | success | vertex\_unavailable | ledger\_degraded | policy\_blocked |
| error\_class | String | Classe do erro (sem payload) |

## **4.3 IAM e Princípio do Mínimo Privilégio (PoLP)**

**Service Account Principal do Cloud Run: sa-rex-guard**

| Serviço | Role / Permissão | Escopo (PoLP) |
| :---- | :---- | :---- |
| Secret Manager | roles/secretmanager.secretAccessor | Scoped: apenas secrets explicitamente mapeados via IAM Conditions |
| Cloud KMS | roles/cloudkms.signerVerifier | Scoped: Key-Version específica em Key Ring dedicada (signature-ring) |
| Vertex AI | roles/aiplatform.user | Apenas inferência — sem capacidade de modificar, treinar ou administrar |
| BigQuery (Jobs) | roles/bigquery.jobUser | Submissão e monitoramento de jobs apenas — sem manipulação direta de dados |
| BigQuery (Ledger) | Custom Role: bq.ledgerWriter | Apenas INSERT/APPEND na tabela ledger específica — DELETE/UPDATE explicitamente negados |

**Service Account do Cloud Build: PROJECT\_NUMBER@cloudbuild.gserviceaccount.com**

| Role | Escopo |
| :---- | :---- |
| roles/artifactregistry.writer | Scoped: repositório rex-guard-repo específico |
| roles/run.admin | Ciclo de vida do serviço Cloud Run (build → deploy) |
| roles/iam.serviceAccountUser | Scoped: apenas sa-rex-guard (impersonation somente para deploy) |

## **4.4 Conformidade Regulatória**

| Framework | Atendimento | Mecanismo |
| :---- | :---- | :---- |
| LGPD (Lei 13.709/2018) | ✅ Atendido | Zero-Persistence \+ minimização de dados; ledger armazena apenas prova criptográfica; region southamerica-east1 (residência no Brasil) |
| GDPR (Referência) | ✅ Compatível | Privacy by Design; dados sensíveis nunca persistidos; retenção zero para conteúdo; ledger longo prazo (5-10 anos) para prova de integridade |
| BCB (Banco Central do Brasil) | ✅ Compatível | IAM granular, monitoramento contínuo, trilha de auditoria imutável via ledger criptográfico \+ DecisionID |
| OWASP Top 10 | ✅ Atendido | Cloud Armor WAF com regras pré-configuradas para SQLi, XSS e demais vulnerabilidades |
| Zero Trust / PoLP | ✅ Atendido | Service Accounts com permissões mínimas, IAM Conditions escopadas por recurso |
| VPC Service Controls | ⚠️ Recomendado | Previsto nos objetivos (seção 1.1) — implementação pendente de validação |

# **5\. Requisitos Técnicos do Google Cloud Marketplace**

## **5.1 Tipo de Listing e Modelo de Billing**

Tipo: SaaS listing via Cloud Commerce API. O produto é publicado como serviço gerenciado pelo fornecedor (FoundLab), consumido pelo cliente via endpoint seguro. Não é uma VM Image nem Kubernetes App.

Modelo de billing: Pay-per-use por unidade de valor definida como decisão (1 decision \= 1 invoke). Precificação padrão a cada 1.000 chamadas.

| SKU | Modelo Gemini Base | Recomendação COGS\_RATIO |
| :---- | :---- | :---- |
| Standard (Flash) | Gemini Flash | COGS\_RATIO \< 10% — altamente recomendado para viabilidade financeira |
| Premium (Pro) | Gemini Pro | Precificação separada ou output limitado (caps) para garantir margem |

## **5.2 Infraestrutura e Empacotamento**

* Contêineres OCI (Docker multi-stage) — padrão aprovado para Cloud Marketplace.

* CI/CD nativo GCP: Cloud Build trigger → Artifact Registry → Cloud Run deploy.

* Sem VMs, sem GKE — arquitetura serverless reduz requisitos de provisionamento para o listing.

* Output Contract documentado em JSON (seção 14 do CAD) — facilita validação automatizada.

## **5.3 Checklist de Provisioning (Seção 13 do CAD)**

| Recurso | Status | Observação |
| :---- | :---- | :---- |
| Artifact Registry repo | ✅ Definido | Configurado no pipeline Cloud Build |
| Cloud Build trigger | ✅ Definido | Push-triggered, logs rastreáveis via Cloud Logging |
| Cloud Run service \+ SA | ✅ Definido | sa-rex-guard com PoLP rigoroso |
| HTTPS LB \+ Serverless NEG | ✅ Definido | IP anycast global, terminação TLS |
| Cloud Armor policy \+ rules | ✅ Definido | WAF OWASP \+ rate limiting configurados |
| Secret Manager secrets | ✅ Definido | HASH\_SALT\_IP, POLICY\_BUNDLE\_HASH |
| Cloud KMS keyring \+ asymmetric key | ✅ Definido | EC\_SIGN\_P256\_SHA256, Key Ring signature-ring |
| BigQuery dataset \+ ledger table | ✅ Definido | Append-only WORM-by-Policy com Custom Role bq.ledgerWriter |
| Logging exclusions \+ alert policies | ✅ Definido | Exclusions para body/prompt/response; alertas para ledger\_degraded\_rate e vertex\_unavailable |
| VPC Service Controls | ⚠️ Pendente | Previsto nos objetivos — implementação a validar antes do go-live enterprise |
| IAP (Identity-Aware Proxy) | ⚠️ Opcional | Recomendado para Dashboard — pendente de configuração |
| Terraform / Deployment Manager IaC | ⚠️ Pendente | Output Contract JSON (seção 14\) disponível — formalizar em IaC para Marketplace listing |

# **6\. Testes de Aceitação (UAT) — Critérios de Aceite**

## **6.1 Deploy Funcional (Greenfield)**

* Deploy em projeto GCP limpo a partir do Output Contract JSON (seção 14 do CAD) — tempo esperado \< 30 min.

* Verificar que URL padrão do Cloud Run rejeita tráfego direto (HTTP 403\) e que apenas o domínio do LB aceita requisições.

* Confirmar que nenhum volume persistente está montado e que /tmp não é utilizado pela aplicação.

## **6.2 Fluxo End-to-End — Zero-Persistence**

* Executar requisição de inferência e verificar que decision\_id, hashes e assinatura são registrados corretamente no BigQuery Ledger.

* Confirmar que Cloud Logging NÃO contém campos body, prompt, input\_text, response\_data em nenhum log gerado.

* Validar assinatura ECDSA: recuperar chave pública do KMS e verificar signature do registro no ledger.

* Simular falha do BigQuery: confirmar retorno de ledger\_status=degraded sem afetar o streaming SSE ao cliente.

* Simular falha do Vertex AI: confirmar fail-closed (HTTP 5xx \+ artefato de falha assinado com status vertex\_unavailable).

## 

## 

## **6.3 Testes de Carga e Performance**

| Cenário | Threshold Mínimo Esperado | Responsável |
| :---- | :---- | :---- |
| Latência P95 por decisão (infra-only) | \< 200ms overhead de proxy | Fernando Batagin Jr. |
| Latência P95 por decisão (all-in com Gemini Flash) | \< 2s TTFB | Fernando Batagin Jr. |
| Concorrência SSE simultânea por instância | Validar sweet-spot concurrency=10 | Fernando Batagin Jr. |
| Throughput sustentado | ≥ 1.000 decisões/min sem degradação | Fernando Batagin Jr. |
| COGS\_RATIO validado | \< 10% para SKU Standard (Flash) | Fernando Batagin Jr. |

## **6.4 Segurança e WAF**

* Executar testes de SQLi e XSS contra o endpoint público — confirmar bloqueio pelo Cloud Armor.

* Simular ataque volumétrico (rate limiting): confirmar bloqueio por IP após threshold configurado.

* Verificar que sa-rex-guard NÃO consegue executar DELETE ou UPDATE na tabela ledger BigQuery.

* Confirmar que guardrail de Fail-Closed entra em ação ao detectar LOG\_BODY=true no ambiente.

# **7\. Não-Conformidades e Plano de Ação**

| ID | Não-Conformidade | Severidade | Plano de Ação | Prazo Sugerido |
| :---- | :---- | :---- | :---- | :---- |
| NC-01 | VPC Service Controls não implementado — risco de exfiltração lateral entre projetos | Alta | Implementar VPC SC antes do go-live em clientes enterprise/regulados (BCB, financeiro, saúde) | Sprint 1 pós-aprovação |
| NC-02 | Terraform / IaC formal para Marketplace não disponível — apenas Output Contract JSON | Alta | Converter Output Contract (seção 14 do CAD) para Terraform; obrigatório para listing no Marketplace | Sprint 1 pós-aprovação |
| NC-03 | SLA publicado não documentado no CAD — exigência do Marketplace | Média | Definir e publicar SLA (ex: 99,5% uptime mensal), política de suporte e runbook de incidentes | Sprint 2 |
| NC-04 | Load tests e validação do COGS\_RATIO pendentes — precificação sem base empírica | Média | Executar testes de carga com premissas reais (chars in/out, stream seconds) e preencher calculadora de COGS | Sprint 2 |
| NC-05 | IAP (Identity-Aware Proxy) para Dashboard não configurado | Baixa | Configurar IAP para acesso ao Dashboard; documentar integração com IdP corporativo | Sprint 3 |
| NC-06 | Sensitive Data Protection (Apigee visíveis no diagrama v1) com ponto de interrogação — status indefinido | Baixa | Definir formalmente se Sensitive Data Protection e Apigee estão in-scope ou out-of-scope para v2.0 | Sprint 1 pós-aprovação |

# **8\. Documentação Exigida — Status**

| Artefato | Status | Localização / Observação |
| :---- | :---- | :---- |
| Cloud Architecture Design (CAD) v2.0 | ✅ Disponível | Documento oficial aprovação CISO/CTO — 42 páginas completas |
| Diagrama de arquitetura GCP | ✅ Disponível | Diagrama v1 (PDF) \+ flowchart Mermaid no CAD v2.0 |
| Output Contract JSON (Infra as Data) | ✅ Disponível | Seção 14 do CAD — estrutura completa de deploy |
| Checklist de Provisionamento (seção 13\) | ✅ Disponível | Inclui checklist de validação Zero-Persistence |
| Matriz IAM (Service Accounts \+ Roles) | ✅ Disponível | Seções 7.1, 7.2 e 7.3 do CAD — granularidade exemplar |
| Política de Retenção de Dados | ✅ Disponível | Seção 4.3 do CAD — Zero para conteúdo; longo prazo (5-10 anos) para ledger |
| Guia de Integração (Drop-in Replacement) | ✅ Disponível | Seção 1.1 (objetivo 3\) — troca de Base URL como única modificação |
| Runbook Operacional | ⚠️ Parcial | Estratégias de resiliência (seção 9\) documentadas — runbook formal pendente |
| SLA / Política de Suporte | ❌ Ausente | BLOQUEADOR MÉDIO para Marketplace — elaborar e publicar |
| Release Notes / Versionamento | ⚠️ Parcial | CAD v2.0 identificado; política formal de versionamento e changelog pendente |
| Terraform / IaC para Marketplace | ❌ Ausente | BLOQUEADOR ALTO para listing — converter Output Contract JSON |

# 

# 

# **9\. Observabilidade e Monitoramento**

## **9.1 Métricas Chave Definidas**

| Métrica | Tipo | Threshold / Alerta |
| :---- | :---- | :---- |
| requests\_total | Counter | Baseline de volume; alerta em queda súbita \> 50% |
| stream\_seconds | Gauge | Média de duração SSE; alerta em p95 \> 600s (timeout risk) |
| vertex\_latency\_ms | Histogram | Alerta em p95 \> 5.000ms |
| run\_latency\_ms | Histogram | Alerta em p95 \> 500ms (proxy overhead) |
| ledger\_success\_rate | Gauge | Alerta em queda abaixo de 95% |
| ledger\_degraded\_rate | Counter | Alerta imediato em qualquer pico acima de baseline |
| policy\_block\_rate | Counter | Monitorar padrões de abuso ou misconfiguration |
| rate\_limited\_rate | Counter | Alerta em picos que possam indicar ataque DDoS |

## **9.2 Logs Permitidos (Apenas Metadados — Zero Payload)**

Os logs de acesso são estritamente limitados a: decision\_id, client\_id, policy\_hash, model, region, status, hash\_head, latency\_ms. Qualquer log contendo body, prompt, input\_text ou response\_data é descartado por Cloud Logging Exclusions com precedência máxima.

## **9.3 Alertas Essenciais Configurados**

* Aumento da taxa de degradação do ledger (ledger\_degraded\_rate).

* Picos de indisponibilidade do Vertex AI (vertex\_unavailable).

* Detecção de picos de conexões SSE — possível abuso ou vazamento de conexões.

* Tentativa de DML proibido (DELETE/UPDATE) no BigQuery Ledger — detecção de ataque ou misconfiguration.

# **10\. Unit Economics e Modelo de Custo para o Marketplace**

## **10.1 Definição da Unidade de Valor**

1 Decisão \= 1 chamada / invoke ao endpoint do REX Guard. Precificação padrão: por 1.000 decisões.

| Componente de Custo | Driver | Classificação |
| :---- | :---- | :---- |
| Vertex AI (Gemini) | Custo por token (input/output) \+ hora de inferência | DOMINANTE — principal driver de custo (ordem de grandeza superior) |
| Cloud Run | CPU \+ Memória por segundo de stream (SSE \= longa duração) | Secundário — middleware eficiente, custo previsível com max-instances |
| Cloud KMS | 1 operação de assinatura por decisão | Baixo — custo constante e previsível |
| BigQuery Ledger | Inserções streaming (proof-only rows) | Baixo — apenas metadados, volume controlado |
| Cloud Armor \+ LB | Processamento de regras \+ tráfego | Baixo — fixo por política ativa |
| Secret Manager | Acessos em runtime | Mínimo |

## **10.2 Métricas de Marketplace (COGS)**

| Métrica | Fórmula / Valor Alvo |
| :---- | :---- |
| Unidade de Faturamento | 1.000 decisões (chamadas) |
| Preço de Venda | PRICE\_USD\_PER\_1000 (a definir — Sprint 2\) |
| Custo de Entrega GCP | GCP\_COST\_USD\_PER\_1000 (a medir via load tests — NC-04) |
| COGS\_RATIO (SKU Standard/Flash) | \< 10% do preço final (target) |
| COGS\_RATIO (SKU Premium/Pro) | A calcular com separação infra-only vs all-in |
| Formato de apresentação | "Cobramos USD X por 1.000 chamadas; custo GCP esperado USD Y (Z% do preço final)" |

# **11\. Recomendações de Otimização**

## **11.1 Quick Wins (Curto Prazo — Sprint 1-2)**

* Converter Output Contract JSON em Terraform (bloqueador de Marketplace — NC-02).

* Publicar SLA formal com uptime target, janela de manutenção e política de suporte (NC-03).

* Implementar VPC Service Controls para clientes enterprise/regulados (NC-01).

* Executar load tests para validar COGS\_RATIO e definir precificação defensável (NC-04).

## **11.2 Melhorias de Médio Prazo**

* Implementar Pub/Sub \+ Cloud Run Job como buffer proof-only para garantir zero perda de evidência mesmo em indisponibilidade do BigQuery (opção enterprise recomendada na seção 9.1 do CAD).

* Configurar IAP para Dashboard com integração a IdP corporativo (Google Workspace, Azure AD, Okta).

* Adicionar Cloud Trace com metadados-only para correlação de latência end-to-end sem captura de payload.

* Implementar Memorystore (Redis) para cache de respostas comuns — reduz chamadas ao Vertex AI e melhora COGS\_RATIO.

## **11.3 Melhorias de Longo Prazo**

* Avaliar integração com Sensitive Data Protection (identificado no diagrama v1) para inspeção pré-ingress de PII — mantendo Zero-Persistence como princípio central.

* Publicar SDK/biblioteca cliente para múltiplas linguagens (Python, Node.js, Java) facilitando onboarding drop-in replacement.

* Considerar suporte a múltiplas regiões (multi-region) para clientes com requisitos globais de latência e residência de dados.

* Roadmap de modelos: documentar política de suporte a novas versões do Gemini e processo de atualização de model\_name/model\_version no ledger.

# **12\. Próximos Passos**

| \# | Ação | Responsável | Prazo | Critério de Fechamento |
| :---- | :---- | :---- | :---- | :---- |
| 1 | Converter Output Contract JSON em Terraform para Marketplace listing (NC-02) | Fernando Batagin Jr. | Sprint 1 | Terraform apply em projeto limpo cria todos os recursos em \< 30 min |
| 2 | Implementar VPC Service Controls (NC-01) | Fernando Batagin Jr. | Sprint 1 | VPC SC configurado e testado com tentativa de exfiltração bloqueada |
| 3 | Definir SKU e preços: Flash e Pro (NC-04) | Fernando Batagin Jr. | Sprint 1 | Planilha COGS com premissas (chars in/out, stream seconds) aprovada internamente |
| 4 | Executar load tests e validar COGS\_RATIO (NC-04) | Fernando Batagin Jr. | Sprint 2 | COGS\_RATIO \< 10% para SKU Standard confirmado com dados reais |
| 5 | Publicar SLA formal \+ Runbook operacional (NC-03) | Fernando Batagin Jr. | Sprint 2 | Documento SLA aprovado pelo time jurídico/produto; runbook revisado por ops |
| 6 | Configurar IAP para Dashboard (NC-05) | Fernando Batagin Jr. | Sprint 3 | Acesso ao Dashboard restrito a usuários autenticados via IdP corporativo |
| 7 | Formalizar status de Sensitive Data Protection e Apigee no escopo (NC-06) | Fernando Batagin Jr. | Sprint 1 | Decisão documentada no CAD v2.1 — in-scope ou out-of-scope confirmado |

# **Aprovação e Assinatura**

| Papel | Nome | Data | Assinatura |
| :---- | :---- | :---- | :---- |
| Chief Architect | Alex Luiz Bolson | \_\_\_/\_\_\_/\_\_\_\_\_\_ | \_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_ |
| Cloud Engineer | Fernando Batagin Junior | \_\_\_/\_\_\_/\_\_\_\_\_\_ | \_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_ |
| CTO / Aprovação Técnica | Renê Esteves | \_\_\_/\_\_\_/\_\_\_\_\_\_ | \_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_ |
| Google Marketplace Review | Fernando Batagin Junior | \_\_\_/\_\_\_/\_\_\_\_\_\_ | \_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_\_ |

*Documento gerado a partir do CAD v2.0 — REX Gemini Guard by FoundLab  |  Uso Interno / Confidencial*

