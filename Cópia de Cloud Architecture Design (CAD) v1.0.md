# REX Gemini Guard By FoundLab 

# Cloud Architecture Design (CAD) v2.0 (GCP)

Documento oficial de arquitetura cloud para provisionamento e aprovação por CISO/CTO.  
Escopo: Reverse proxy/middleware de governança para IA generativa (Vertex AI Gemini) com Zero‑Persistence e prova criptográfica por decisão.

---

O REX Gemini Guard é uma solução de proxy reverso e camada de governança de missão crítica, estrategicamente posicionada para mediar e proteger a comunicação entre os clientes consumidores (seja via *Dashboard* interativo ou integrações de *API*) e o serviço subjacente de modelo de linguagem de grande escala, o Vertex AI (Gemini).Funções e Compromisso com a Privacidade

Sua função operacional primária e mais crítica é processar o fluxo de dados dos *prompts* de entrada e das respostas geradas exclusivamente em memória RAM (utilizando um mecanismo de *streaming* SSE \- *Server-Sent Events*). Este design de arquitetura é fundamental para garantir um princípio de segurança de dados estrito: nenhum dado de conteúdo, seja ele o *prompt* do usuário ou a resposta do modelo, é persistido em qualquer tipo de armazenamento secundário (disco, banco de dados ou *cache*). O REX Gemini Guard atua, portanto, como um *gateway* de segurança e privacidade, garantindo a natureza efêmera das interações.Principais Recursos e Arquitetura de Confiança

A arquitetura do REX Gemini Guard foi meticulosamente projetada para prover segurança, auditabilidade e escalabilidade:1. Governança e Controle de Uso

* Aplicação de Políticas: Implementação e execução rigorosa de políticas de uso, incluindo mecanismos essenciais como Rate Limit (limitação de taxa de requisições) para proteger a infraestrutura contra sobrecarga e garantir o uso justo.  
* Snapshot de Políticas: O sistema registra um *snapshot* exato das políticas de segurança e governança ativas no momento de cada requisição.

2\. Segurança, Imutabilidade e Não-Repúdio

* Evidência Matemática Criptográfica: Para garantir a integridade e a não-repudiação das transações, o sistema calcula hashes SHA-256 do *prompt* e da resposta. Estes *hashes* servem como uma evidência matemática única e imutável do evento de uso.  
* Assinatura Criptográfica: As evidências (os *hashes*) são subsequentemente assinadas digitalmente utilizando o serviço gerenciado de Cloud KMS (ECDSA P-256). Esta assinatura com chave assimétrica (ECDSA) comprova que a evidência foi gerada pelo REX Gemini Guard e não foi alterada, conferindo a propriedade de não-repúdio.

3\. Log de Evidência Auditável

* Ledger Imutável: Diferentemente de logs tradicionais, a arquitetura registra somente a evidência matemática (os *hashes* e as assinaturas) em um ledger BigQuery configurado como append-only (somente anexar).  
* Integridade do Log: Esta configuração garante que os logs de uso sejam imutáveis, fornecendo uma trilha de auditoria completa e inalterável para futuras verificações de conformidade e uso.

4\. Infraestrutura Moderna e Escalável

* Serverless e Stateless: A solução é implementada no Cloud Run, o que a torna intrinsecamente serverless (sem gerenciamento de infraestrutura) e stateless (sem estado persistido entre requisições), maximizando a escalabilidade sob demanda e minimizando a sobrecarga operacional.

5\. Proteção de Borda (Perímetro)

* Segurança de Rede: A camada de borda que expõe o serviço é protegida por um HTTPS Load Balancer, garantindo a criptografia de ponta a ponta e a terminação de SSL.  
* WAF (Web Application Firewall): A proteção é complementada pelo Cloud Armor, que atua como um *firewall* de aplicação para mitigar ataques DDoS (Distributed Denial of Service) e outras ameaças de segurança na camada de aplicação.

6\. Desenvolvimento e Gestão de Segredos

* CI/CD Seguro: O processo de *pipeline* de Integração Contínua e Entrega Contínua (CI/CD) é gerenciado pelo Cloud Build, garantindo um *deploy* seguro e automatizado do código.  
* Injeção Segura de Credenciais: As chaves de API e outros segredos de aplicação não são armazenados no código-fonte ou em arquivos de configuração. Em vez disso, são injetados de forma segura em tempo de execução via Secret Manager, aderindo às melhores práticas de *DevSecOps*.

---

1\) Objetivos, Não‑Objetivos e Invariantes

Este capítulo define os pilares estratégicos e técnicos que guiam o projeto da arquitetura de nuvem (Cloud Architecture Design \- CAD) para a solução em questão. A clareza nos objetivos, a delimitação precisa dos não-objetivos e o estabelecimento de invariantes rigorosos são fundamentais para garantir um desenvolvimento focado, em conformidade regulatória e otimizado em termos de custo.1.1 Objetivos Estratégicos e Técnicos

Os seguintes objetivos representam os resultados desejados e as funcionalidades críticas que o sistema deve entregar:

1. Zero‑Persistence Real e Irrestrita:  
   * Definição Operacional: O sistema deve garantir, por design, a não-persistência de qualquer dado sensível em qualquer estágio do processamento. Isso inclui, mas não se limita a:  
     * Conteúdo completo do prompt do usuário.  
     * Conteúdo completo da resposta gerada pelo modelo (LLM).  
     * Quaisquer Informações de Identificação Pessoal (PII) extraídas ou transitando pelo sistema.  
     * Metadados sensíveis que possam inferir o conteúdo do prompt ou da resposta (ex: IP de origem, User-ID em logs de payload, etc.).  
   * Mecanismo: A persistência deve ser restrita à memória volátil (RAM) e descartada imediatamente após a finalização da requisição. Não é permitido o *caching* em disco, armazenamento em bancos de dados (relacionais, NoSQL, caches persistentes) ou gravação em logs de acesso/aplicação que possam ser lidos posteriormente.  
2. Evidência Verificável por Decisão (Accountability):  
   * Definição Operacional: Para cada requisição processada (i.e., cada "decisão"), o sistema deve gerar um artefato criptográfico e/ou meta-informativo que permita a auditoria e verificação da conformidade, sem persistir o payload sensível.  
   * Artefatos Necessários:  
     * DecisionID único e rastreável.  
     * Hash Chain: Geração de um *hash* irreversível do *input* (e opcionalmente do *output*) usando um algoritmo *state-of-the-art* (ex: SHA-256), que não permite a reconstituição da informação original, mas permite a verificação posterior de integridade se o original for provido.  
     * Assinatura Digital: Aplicação de uma assinatura digital (via KMS/HSM) ao DecisionID e ao Hash para garantir a não-repúdio e a integridade dos metadados.  
     * Policy Snapshot: Registro exato da versão da política de segurança (WAF rules, IAM roles) que estava ativa no momento da decisão, associado ao DecisionID.  
3. Baixa Fricção e Adoção Simples (Drop-in Replacement):  
   * Definição Operacional: A integração da solução pelos times de desenvolvimento do cliente deve ser trivial, minimizando a necessidade de reescrita de código.  
   * Mecanismo de Integração: O sistema deve atuar como um *proxy* ou *sidecar* de segurança. A principal modificação de código permitida e necessária é a troca da Base URL ou do Gateway/Endpoint de destino, desviando as chamadas que originalmente iriam para o *endpoint* público do Gemini para o novo *endpoint* seguro.  
4. Aprovabilidade em Ambientes Regulados e de Alta Segurança:  
   * Definição Operacional: A arquitetura deve satisfazer os requisitos de auditoria e conformidade de setores altamente regulados (ex: financeiro, saúde).  
   * Controles de Segurança Mandatórios:  
     * IAM Least Privilege (Princípio do Mínimo Privilégio): Configuração granular de permissões, garantindo que cada componente de serviço (Compute Engine, Cloud Run, Functions) possua apenas o conjunto mínimo e estritamente necessário de permissões (via Service Accounts).  
     * Perímetro de Rede Sólido: Utilização de VPC Service Controls (VPC SC) para criar um perímetro de segurança que impeça a exfiltração de dados para serviços e projetos não autorizados.  
     * Segurança de Borda (WAF/Rate Limiting): Implementação de Web Application Firewall (WAF) robusto (ex: Cloud Armor) para proteção contra ataques comuns (OWASP Top 10\) e controle de tráfego excessivo (Rate Limiting) para prevenir sobrecarga e Denial of Service (DoS).  
     * Observabilidade Sem Payload (Telemetry): Implementação de métricas (via Prometheus/Cloud Monitoring), logs de acesso e traces (via Cloud Trace) que permitam o diagnóstico e monitoramento do sistema, mas que nunca contenham o conteúdo sensível (prompt, resposta, PII).  
5. Unit Economics Claro e Transparente:  
   * Definição Operacional: A estrutura de custos da solução deve ser facilmente rastreável e reportável, permitindo o cálculo preciso do ROI (Retorno sobre Investimento).  
   * Métricas de Faturamento:  
     * Custo Direto por 1.000 Decisões Processadas (milha de execução da infraestrutura no GCP).  
     * Percentual sobre o Preço Base do Modelo (LLM): Cálculo de uma margem de serviço (métrica interna Marketplace) aplicada sobre o custo de consumo da API Gemini, refletindo o valor agregado da camada de segurança.

\-----1.2 Não-Objetivos (Out-of-Scope)

Os seguintes pontos estão explicitamente fora do escopo deste projeto para evitar desvios e garantir o foco nos objetivos principais:

* Implementação de Modelos de Linguagem Próprios: Não é objetivo substituir o Gemini; a solução foca na segurança da orquestração.  
* Armazenamento de Histórico de Conversas: O princípio de Zero-Persistence proíbe o armazenamento de qualquer histórico de sessão pelo sistema de segurança.  
* Soluções de Log Análise *Full-Text*: Soluções que exijam a persistência do *payload* completo para análise (ex: Elasticsearch/Splunk com logs de requisição) estão excluídas.

1.3 Invariantes Arquiteturais (Restrições Fundamentais)

Estes são requisitos não-negociáveis que devem ser mantidos em todas as fases de design e implementação:

1. Imutabilidade de Dados Sensíveis: Nenhuma instância de computação (VM, Container, Function) terá permissão para escrever, mesmo que temporariamente, o conteúdo do prompt ou da resposta em um volume persistente (disco local ou de rede).  
2. Segregação de Contas: Os ambientes de produção, staging e desenvolvimento devem estar em projetos/contas GCP completamente segregados, com controle de acesso cruzado rigorosamente vetado.  
3. Auditabilidade Criptográfica: O mecanismo de Evidência (DecisionID \+ Hash \+ Assinatura) deve ser o único ponto de persistência de metadados, e deve ser impossível reverter o hash para obter o conteúdo original.  
   1.2 Não-Objetivos (Escopo Excluído)  
     
   É crucial estabelecer o que esta arquitetura NÃO se propõe a ser, garantindo clareza de escopo e evitando expectativas incorretas:  
* Não é plataforma de DLP/classificação de dados (Data Loss Prevention): Embora esta arquitetura possa e deva integrar-se a soluções de DLP existentes para aplicar políticas de segurança e identificar dados sensíveis *antes* da ingestão no sistema, ela não executa as funcionalidades primárias de DLP, como a inspeção profunda de conteúdo ou a classificação automatizada de documentos e dados em repouso ou em trânsito (exceto o próprio *prompt* e *response* imediato, que são tratados por um controle de Zero-Persistence). A responsabilidade pela classificação de dados no ecossistema mais amplo permanece nas ferramentas de DLP dedicadas.  
* Não é SIEM/SOAR (Security Information and Event Management / Security Orchestration, Automation and Response): A arquitetura foi desenhada para ser uma fonte de dados e evidências de segurança. Ela exporta logs de auditoria detalhados, métricas de uso e artefatos de segurança (como hashes e assinaturas do Ledger) para plataformas SIEM/SOAR centralizadas. O objetivo é fornecer a visibilidade necessária para correlação de eventos, detecção de ameaças e resposta automatizada, mas o processamento, a análise preditiva e a orquestração da resposta a incidentes (que são as funções primárias de SIEM/SOAR) devem ocorrer nas plataformas dedicadas.  
* Não é armazenamento persistente de *prompts* e *outputs* (Proibido por Design \- Zero-Persistence): Esta é uma não-função fundamental e inegociável. Por design de segurança e privacidade (Zero-Persistence), a arquitetura proíbe estritamente o armazenamento de conteúdo de entrada (*prompts*) e de saída (*responses*) gerados pelo modelo de linguagem, exceto pelo tempo mínimo necessário para o processamento e geração da evidência criptográfica (ver 1.3).

1.3 Invariantes de Segurança e Privacidade (Requisitos Não Negociáveis)

Os seguintes pontos representam os pilares de segurança e privacidade desta arquitetura e devem ser seguidos rigorosamente:

* NUNCA armazenar *prompt* e *response* em qualquer forma persistente:  
  * Armazenamento Temporário/Volátil: Isso inclui explicitamente a proibição de persistir o conteúdo sensível em caminhos de sistema de arquivos temporários (/tmp), volumes de armazenamento provisionados, caches de disco ou memória de longa duração (além do necessário para a inferência).  
  * Logs, Traces e Monitoramento: É expressamente proibido registrar o conteúdo literal dos *prompts* ou *responses* em logs de aplicação (incluindo *debug* ou *info*), *traces* de execução de código (como OpenTelemetry ou similares), ou sistemas de APM (Application Performance Monitoring). Apenas metadados não-sensíveis (e.g., tamanho do *prompt*, ID do usuário, tempo de execução, status) são permitidos.  
  * Bancos de Dados: O conteúdo sensível não pode ser armazenado em qualquer tipo de sistema de banco de dados, seja ele relacional, NoSQL, ou de alta velocidade (e.g., BigQuery para análise, Redis para *caching*).  
* O Ledger de Auditoria guarda APENAS Prova Criptográfica: O sistema de registro de auditoria imutável (o "Ledger") deve ser utilizado exclusivamente para armazenar artefatos que comprovem a transação sem revelar o conteúdo. Isso inclui:  
  * Hashes Criptográficos: Um resumo digital irreversível do *prompt* e do *response* que permite a verificação de integridade posterior, mas que não pode ser decifrado para obter o texto original.  
  * Assinaturas Digitais: Comprovando a origem e autenticidade da transação.  
  * Fingerprints de Dados: Técnicas que criam uma representação única do dado sem expor o conteúdo.  
  * Tempos e Status: Carimbos de tempo precisos da transação e seu status de conclusão (sucesso/falha).  
* Princípio de *Fail-Closed* em caso de Risco de Violação de Zero-Persistence: Em qualquer cenário onde haja o risco iminente de que um *prompt* ou *response* possa ser persistido indevidamente ou de que a política de Zero-Persistence seja comprometida (e.g., falha no mecanismo de apagamento imediato, erro crítico de sistema), o sistema deve imediatamente e automaticamente entrar em um estado de "falha fechada" (*fail-closed*). Isso significa que:  
  * Todas as novas requisições de inferência devem ser rejeitadas.  
  * O componente comprometido deve ser isolado ou desativado.  
  * Um alerta de segurança de alta prioridade deve ser emitido para o SIEM/SOAR.

---

## 2\) Arquitetura de Alto Nível

### 2.1 Mapa de Serviços (Google Cloud)

```
flowchart LR
  U[User / Client App] -->|HTTPS| LB[External HTTPS Load Balancer]
  LB --> ARM[Cloud Armor\nWAF + Rate Limit]
  ARM -->|Serverless NEG| RUN[Cloud Run\nREX Guard (Fastify SSE) + React Static]

  RUN -->|GenerateContent (stream)| VAI[Vertex AI\nGemini (regional endpoint)]
  RUN -->|read at runtime| SM[Secret Manager]
  RUN -->|asymmetricSign(hash)| KMS[Cloud KMS\nEC_SIGN_P256_SHA256]
  RUN -->|append proof-only| BQ[BigQuery Ledger\nAppend-only (WORM-by-policy)]

  RUN --> OBS[Cloud Logging/Monitoring\nNo prompt/response body]
  CI[Cloud Build] --> AR[Artifact Registry] --> RUN
```

### 2.2 Sequência “1 decisão” (streaming SSE)

```
sequenceDiagram
  participant C as Client
  participant E as Edge (LB+Armor)
  participant R as Cloud Run (REX)
  participant V as Vertex AI (Gemini)
  participant K as KMS
  participant B as BigQuery Ledger

  C->>E: POST /v1/invoke
  E->>R: Forward (Serverless NEG)

  Note over R: RAM-only processing\nNo body logs\nHash incremental
  R->>V: streamGenerateContent
  V-->>R: tokens (stream)
  R-->>C: SSE tokens (stream)

  Note over R: finalize hash + hashchain
  R->>K: asymmetricSign(SHA-256 final)
  K-->>R: signature

  R->>B: insertAll(proof-only row)
  B-->>R: ack (best-effort)

  R-->>C: SSE final (DecisionID + ledger_status)
```

---

## 

3\) Mapeamento de Componentes GCP: Detalhamento Técnico, Estratégico e Financeiro3.1 Cloud Run (Compute Serverless, Escala Dinâmica e Streaming de Dados)

O Cloud Run é selecionado como o pilar fundamental para a camada de *compute* primária da aplicação. Essa escolha é estratégica, pois adota um modelo verdadeiramente serverless, que está intrinsecamente alinhado com a necessidade de escala sob demanda e uma otimização rigorosa de custos operacionais.Justificativa Técnica, Estratégica e Financeira

| Aspecto | Detalhamento da Vantagem | Implicação Estratégica |
| :---- | :---- | :---- |
| Escala Automática e Modelo Pay-as-you-go | O Cloud Run oferece escala horizontal imediata e milissegundo a milissegundo. O modelo de cobrança é estritamente proporcional ao uso real (tempo de CPU e memória ativamente consumidos). O custo de infraestrutura ociosa é zero, garantindo que o investimento seja diretamente atrelado à demanda de negócios. | Eficiência Financeira Máxima: Minimiza o risco de *over-provisioning* e otimiza o *Total Cost of Ownership (TCO)*, liberando capital para investimento em áreas de maior valor (ex: desenvolvimento de modelos de IA). |
| Isolamento de Segurança e Custo via Service Account (SA) | Implementa o princípio do menor privilégio (Zero Trust) de forma granular. Cada serviço ou revisão de *deploy* pode ser configurado com uma Service Account exclusiva. Esta SA delimita precisamente os acessos a outros serviços GCP (como a leitura/escrita no Cloud Storage ou a chamada à API do Vertex AI). | Governança Reforçada: Facilita a rastreabilidade completa e a segregação contábil de custos (chargeback), permitindo identificar o custo exato de cada funcionalidade ou microsserviço. Melhora a postura de segurança contra movimentos laterais em caso de vulnerabilidade. |
| Empacotamento, Distribuição e Google Cloud Marketplace | Utiliza o padrão de contêineres OCI, permitindo a portabilidade da aplicação e o uso de qualquer linguagem de programação e *framework*. A integração nativa com o ecossistema GCP, via Cloud Build e Artifact Registry, simplifica o fluxo de CI/CD. | Vantagem Competitiva e Monetização: Esta arquitetura é um facilitador crucial para o futuro empacotamento e *listing* da solução no Google Cloud Marketplace. Isso acelera a jornada de *Go-to-Market* e potencializa novos canais de receita. |
| Gerenciamento Simplificado da Infraestrutura | Por ser um serviço gerenciado, elimina a necessidade de gerenciar VMs, *patching* de SO, *load balancers* internos e a configuração de grupos de escala (Auto Scaling Groups). | Foco no Código: A equipe de desenvolvimento pode dedicar 100% de seu tempo à lógica de negócios e à otimização da experiência do usuário, em vez de se preocupar com tarefas operacionais de infraestrutura. |

Configuração Recomendada e Calibração para Streaming de Chat/SSE

A natureza *stateful* (conexão de longa duração) de protocolos como *Server-Sent Events (SSE)* exige uma calibração cuidadosa dos parâmetros do Cloud Run para garantir estabilidade, segurança e eficiência de custo.

| Parâmetro | Valor Recomendado | Justificativa Técnica e Estratégica Detalhada |
| :---- | :---- | :---- |
| ingress | internal-and-cloud-load-balancing | Segurança e Camada de Borda (Edge): O serviço deve rejeitar tráfego direto para sua URL pública interna. O tráfego de entrada deve ser forçado a passar por um Cloud Load Balancer (CLB) de ponta. Isso permite a aplicação centralizada de políticas de segurança (via Cloud Armor para mitigação de DDoS e WAF), a terminação de TLS/SSL, e roteamento inteligente. |
| concurrency | 10 (Baseline) | Controle de Saturação de Instância: Este parâmetro (requisições simultâneas por instância) é o mais crítico para aplicações de *streaming*. Em conexões SSE, a conexão está aberta e mantém recursos (threads, memória) alocados por períodos longos. Um valor conservador (como 10\) é vital para evitar que uma única instância se torne um gargalo de latência ou esgote sua memória. A validação deste valor é mandatória via testes de carga (load testing) reais para encontrar o *sweet spot* entre densidade e latência. |
| timeout | 900s (15 minutos) | Tempo Máximo de Sessão: É o limite máximo permitido pelo Cloud Run para uma única requisição. É necessário para suportar interações longas, complexas ou pausas que ocorrem em sessões de chat com modelos de linguagem avançados (LMs) sem interrupção abrupta. |
| max-instances | Definido e Limitado | Mecanismo de Fail-Safe e Controle Orçamentário: Essencial para evitar surpresas na fatura. O limite máximo de instâncias atua como um mecanismo de proteção contra picos de tráfego não previstos (ex: ataque de negação de serviço, *bug* em *loop* infinito, ou viralização súbita). Garante que o custo máximo mensal com *compute* seja previsível. |
| cpu | 1 CPU | Poder de Processamento Base: Configuração geralmente suficiente para gerenciar o *overhead* de I/O, a lógica de negócios da aplicação (*middleware*), e o processamento de *payloads* em *streaming* antes de chamar ou após receber dados do Vertex AI. |
| memory | 1–2Gi | Alocação de Memória por Concorrência: O requisito de memória é diretamente influenciado pela concorrência (concurrency) e pela quantidade de dados (histórico/contexto) que a aplicação precisa manter em memória para cada sessão ativa. A calibração precisa deve considerar a média de sessões simultâneas e o tamanho médio do *payload* do *stream*. |

Ponto Crítico de Custo e Desempenho: O Verdadeiro Driver Financeiro

É imperativo mitigar a falsa percepção de que o Cloud Run será o principal *driver* de custo na solução.

A adoção de Server-Sent Events (SSE) ou qualquer protocolo de *streaming* (como WebSockets) implica em conexões de longa duração e, consequentemente, um aumento significativo no *billed time* (tempo cobrado) das instâncias do Cloud Run. A instância permanece ativa e cobrando até o *timeout* ou o fechamento da conexão.

No entanto, o verdadeiro *driver* de custo e latência para a aplicação será o consumo de recursos do modelo (Vertex AI), especificamente o custo por token processado ou por hora de *inferência* em modelos *deployados*. O Cloud Run é apenas um *middleware* eficiente, projetado para ser o elo mais econômico da cadeia.

Portanto, a otimização de custo mais impactante deve focar em:

1. Eficiência das Chamadas ao Vertex AI: Minimizar o número e o tamanho das chamadas de inferência.  
2. *Caching* de Respostas: Implementar camadas de cache (ex: Redis no Memorystore) para respostas comuns ou perguntas contextuais, evitando chamadas repetidas e caras ao modelo.  
3. Otimização de *Prompts*: Refinar a engenharia de *prompt* para reduzir o *context window* (histórico) enviado em cada chamada, diminuindo o custo por token de entrada.

Seleção do Modelo: Escolher o modelo de IA mais adequado para a tarefa (custo/benefício), em vez de sempre usar o modelo mais potente..

3.2 Vertex AI (Gemini)

Por que: A escolha pela Vertex AI, especificamente para hospedar o modelo Gemini, é estratégica por diversos fatores críticos de uma arquitetura de IA responsável e corporativa. Ela oferece um endpoint de inferência totalmente gerenciado na nuvem, o que elimina a complexidade operacional de gerenciar a infraestrutura subjacente (VMs, orquestração de containers, balanceamento de carga e atualizações de segurança). Sua escalabilidade horizontal e vertical é nativa e sob demanda, permitindo que a solução suporte picos de tráfego sem intervenção manual. Crucialmente, o acesso ao modelo é rigidamente controlável por Identity and Access Management (IAM), garantindo que apenas serviços e usuários autorizados possam interagir com o modelo, aplicando o princípio de menor privilégio. Por fim, a localização de dados (data locality) permite a escolha da região onde o modelo será implantado e processado, atendendo a requisitos de residência de dados e latência.

Requisito de Compliance (Zero-Persistence): Para garantir a conformidade com políticas de privacidade e segurança rigorosas, como o Zero-Persistence (ou Zero Data Retention), é imperativo que sejam habilitadas as configurações de zero data retention/caching off na configuração do endpoint, sempre que permitido e aplicável ao contrato e às políticas internas. Esta configuração impede que o Google armazene ou use o conteúdo dos *prompts* e das *respostas* para melhorar o modelo. Adicionalmente, é fundamental desabilitar qualquer logging de prompts que possa ser ativado por padrão na plataforma e que conflite com o princípio de Zero‑Persistence, assegurando que o conteúdo sensível não seja registrado em *logs* persistentes.-----3.3 Cloud KMS (Assinatura Assimétrica para Não-Repúdio)

Por que: O Cloud Key Management Service (KMS) é a fundação para a garantia de integridade e não-repúdio na arquitetura. Ao utilizar uma chave de assinatura assimétrica, garantimos que a chave privada nunca saia do domínio seguro do KMS, mesmo durante a operação de assinatura. Isso mitiga drasticamente o risco de vazamento da chave mestra de autenticidade. O uso do algoritmo ECDSA P‑256 para a assinatura criptográfica é uma escolha técnica robusta, que confere não‑repúdio (a origem da decisão não pode ser negada) e verificabilidade pública (qualquer parte pode verificar a autenticidade da assinatura usando a chave pública correspondente). Isso transforma cada decisão ou transação registrada em uma prova criptográfica auditável.

Modelo de Custo: O modelo de custo é extremamente previsível e eficiente para esta função. Há a incidência de 1 operação de assinatura por cada decisão ou registro crucial no *ledger*. Sendo uma operação de baixo custo (e volumetria controlada pela quantidade de decisões), o custo é constante e baixo em relação ao valor de segurança e integridade que ele proporciona.-----3.4 BigQuery (Ledger Append‑Only e WORM‑by‑Policy)

Por que: O BigQuery serve como o ledger central da arquitetura, oferecendo uma solução de storage e query de dados em escala com governança integrada. Sua robustez em lidar com grandes volumes de dados de forma performática o torna ideal para a função de registro de auditoria. A integração nativa com outras ferramentas de compliance e auditoria simplifica a geração de relatórios e a verificação de trilhas de auditoria.

Importante (Correção e Esclarecimento de Claim): É vital desmistificar a crença de que o BigQuery é um “WORM (Write Once, Read Many) nativo” no sentido estrito de *storage* imutável de dados. A implementação da garantia de WORM é feita através de uma arquitetura defensiva que denominamos WORM‑by‑Policy, aplicada no nível da plataforma e da aplicação:

1. Ledger Append‑Only via IAM: O controle é imposto por meio de políticas estritas de IAM, onde as contas de serviço e usuários têm permissão exclusiva para inserir dados (instruções INSERT), mas são explicitamente negados os privilégios de delete (DELETE) e update (UPDATE) (DML).  
2. Detecção e Alerta de DML: Implementamos mecanismos de monitoramento (e.g., Cloud Logging com alertas) para detectar e emitir alertas imediatos em caso de qualquer tentativa de execução de instruções DML proibidas, servindo como uma linha de defesa ativa contra ataques ou erros de configuração.  
3. Integridade Criptográfica (Hash Chain): A garantia máxima de que os dados não foram adulterados é obtida através de uma camada criptográfica: cada novo registro no *ledger* contém o hash criptográfico do registro anterior (hash chain). Toda a cadeia é então validada periodicamente e, criticamente, o registro raiz ou *checkpoint* é assinado pela chave do KMS (Seção 3.3). Isso fornece uma integridade criptográfica imutável, mesmo que as políticas de IAM falhem.

### 3.5 Secret Manager (Gestão de Segredos em Runtime)

Por que: O Secret Manager é essencial para a segurança operacional da aplicação. Seu propósito é manter segredos sensíveis (chaves de API, credenciais de banco de dados, tokens) fora da imagem de *deploy* da aplicação. Isso significa que, mesmo que o código-fonte ou a imagem do container sejam comprometidos, os segredos não são expostos. Ele permite a rotação de segredos sem a necessidade de *rebuild* e *redeploy* da aplicação, simplificando a conformidade com políticas de rotação periódica. Por fim, todo o acesso aos segredos é auditável via Cloud Logging, criando um rastro de quem acessou qual segredo e quando, o que é um requisito fundamental para a segurança e *compliance*.

## 3.6 Edge: HTTPS Load Balancer \+ Cloud Armor

## 

## Visão Geral e Justificativa Detalhada:

## 

## A camada de *Edge* é a primeira linha de defesa e o ponto de entrada primário para a nossa aplicação, desempenhando um papel crucial na segurança, desempenho e na gestão da identidade. Optamos por uma arquitetura consolidada utilizando o HTTPS Load Bal Balancer (LB) do Google Cloud, integrado ao Cloud Armor.

* HTTPS Load Balancer (LB):  
  * Terminação TLS/SSL e Offload: O LB é o responsável por receber e terminar todas as conexões seguras (HTTPS). Isso permite que a decodificação e criptografia intensivas de CPU sejam *descarregadas* dos serviços de backend (como o Cloud Run), que podem focar apenas na lógica de negócio. Garantimos que todo o tráfego externo utilize HTTPS, reforçando a segurança.  
  * Domínio Customizado e Certificado Gerenciado: Serve como base para configurar o domínio personalizado da aplicação (ex: api.nossoapp.com) e permite a utilização de Certificados SSL/TLS gerenciados pelo Google, eliminando a complexidade de renovação manual e garantindo a validade ininterrupta.  
  * Roteamento Inteligente: O LB roteia o tráfego de forma eficiente para o Serverless NEG (Network Endpoint Group). Esta integração nativa é essencial para aplicações *serverless*, garantindo que o LB se comunique diretamente e de forma escalável com os serviços de backend (Cloud Run), independentemente da sua escala ou localização geográfica.  
  * Alta Disponibilidade e Globalidade: Por ser um serviço global, o HTTPS LB oferece um único endereço IP anycast, distribuindo o tráfego e absorvendo picos de carga em múltiplas regiões, aumentando a resiliência e a latência percebida para usuários finais.  
* Cloud Armor (WAF/Rate Limiting):  
  * Web Application Firewall (WAF): O Cloud Armor é implementado como uma camada de segurança essencial *antes* de o tráfego chegar aos serviços de backend. Ele protege contra os ataques web mais comuns, como injeção de SQL (SQLi), Cross-Site Scripting (XSS), e outras vulnerabilidades listadas no OWASP Top 10, inspecionando o tráfego HTTP/S.  
  * Proteção de Custos (Rate Limiting): A capacidade de limitar a taxa de requisições por endereço IP (DDoS/Burst Protection) é essencial, especialmente para serviços que utilizam conexões de longa duração (*Server-Sent Events \- SSE*) ou para endpoints de alto custo computacional. Isso impede que um único atacante ou um erro de configuração em um cliente gere um consumo desnecessário e elevado dos recursos do Cloud Run.  
  * Segurança para SSE (Conexões Longas): O Cloud Armor é crítico na gestão de conexões *longas* utilizadas pelo SSE. Ele garante que essas conexões persistentes sejam inspecionadas e protegidas contra abuso sem impactar a funcionalidade legítima do *streaming* de dados.

3.7 CI/CD: Cloud Build \+ Artifact Registry

## 

## Visão Geral e Justificativa Detalhada:

## 

## Adotamos uma abordagem de Integração Contínua e Entrega Contínua (CI/CD) totalmente nativa do Google Cloud, visando simplificar o *pipeline*, aumentar a segurança da cadeia de suprimentos de software e garantir a rastreabilidade completa das implantações.

* Cloud Build (CI/CD Pipeline):  
  * Pipeline Nativo e Integrado: O Cloud Build oferece um motor de CI/CD que se integra nativamente ao ecossistema do Google Cloud (Cloud Run, Artifact Registry, etc.). Isso reduz a sobrecarga de configuração e manutenção de ferramentas de terceiros.  
  * Fluxo de Trabalho Simplificado (Push \+ Deploy): O processo é desencadeado por um *push* ao repositório de código-fonte (Cloud Source Repositories ou GitHub/GitLab). O Cloud Build orquestra os seguintes passos:  
    1. Build: Cria a imagem de contêiner a partir do Dockerfile.  
    2. Testes: Executa testes unitários e de integração (se aplicável).  
    3. Armazenamento: Envia a imagem construída (aprovada) para o Artifact Registry.  
    4. Deploy: Aciona o deploy do novo contêiner no Cloud Run.  
  * Logs, Rastreabilidade e Controles: Cada etapa do build e deploy é totalmente logada, fornecendo trilhas de auditoria (via Cloud Logging) sobre *quem* e *o quê* foi implantado. Isso é fundamental para conformidade e para depuração rápida em caso de falha na implantação.  
* Artifact Registry (Gerenciamento de Artefatos):  
  * Supply Chain Simplificada e Segura: O Artifact Registry atua como um repositório central e seguro para armazenar as imagens de contêineres construídas e *outros* artefatos binários. Substitui o antigo Container Registry (GCR), oferecendo suporte a repositórios de múltiplos formatos (Docker, Maven, npm).  
  * Imutabilidade e Segurança: Garante que apenas imagens aprovadas pelo pipeline (com *hashing* e *tagging* únicos) sejam usadas no deploy, prevenindo adulterações (*tampering*) e garantindo que o que foi testado é exatamente o que será executado em produção.  
  * Controle de Acesso Fino: O controle de acesso (IAM) ao registro de artefatos é mais granular, permitindo definir políticas que restringem o acesso de escrita (para o Cloud Build) e de leitura (para o Cloud Run) de forma precisa, fortalecendo a segurança da cadeia de suprimentos.

* 4.1 Artefato Mínimo por Decisão (Linha do Ledger)  
* O Ledger não armazena conteúdo, apenas os seguintes metadados essenciais para cada decisão:

| Campo | Descrição |
| :---- | :---- |
| decision\_id | Identificador único da decisão (UUID/ULID). |
| client\_id | Identificador lógico/pseudônimo do cliente. |
| ts\_start, ts\_end | Carimbos de tempo de início e fim da decisão. |
| latency\_ms | Latência da decisão em milissegundos. |
| model\_name, model\_version | Nome e versão do modelo utilizado. |
| region | Região de processamento. |
| policy\_snapshot\_hash | Hash do *bundle* de regras (políticas) em vigor. |
| input\_hash\_sha256 | Hash SHA256 do *prompt* após normalização (opcional; pode ser apenas o *hash* final). |
| output\_hash\_sha256 | Hash SHA256 da resposta final (opcional; pode ser apenas o *hash* final). |
| final\_hash\_sha256 | Hash canônico final do artefato. |
| signature | Assinatura digital (ECDSA). |
| prev\_hash / hash\_chain\_head | Hash da decisão anterior na cadeia por cliente. |
| status | Estado da decisão (e.g., success, vertex\_unavailable, ledger\_degraded, policy\_blocked). |
| error\_class | Classe do erro (sem *payload*). |

  4.2 Determinismo e Normalização Criptográfica


  Para que o processo de *hashing* com SHA-256 seja consistente e inviolável, é absolutamente crítico garantir o determinismo dos dados de entrada. Qualquer pequena variação nos dados originais resulta em um *hash* completamente diferente, comprometendo a integridade da prova.


  Para tal, as seguintes regras de normalização devem ser rigorosamente aplicadas antes do cálculo do *hash*:

1. Normalização de *Encoding*: Todos os dados textuais devem ser convertidos para um *encoding* padrão e universalmente aceito. O UTF-8 é o padrão obrigatório devido à sua ampla compatibilidade e capacidade de representar todos os caracteres Unicode. É recomendável utilizar a forma de normalização NFKC (Normalization Form Compatibility Composition) para garantir que caracteres graficamente equivalentes sejam representados pela mesma sequência de bytes.  
2. Tratamento de *Whitespace*: Espaços em branco (espaços, tabulações e retornos de carro) devem ser padronizados. Uma prática comum é a remoção de espaços em excesso no início e fim de *strings* (*trimming*) e a substituição de múltiplas ocorrências de espaços/tabulações internas por um único espaço.  
3. Padronização de Quebras de Linha: Variações entre sistemas operacionais (e.g., CRLF no Windows e LF no Unix/Linux) devem ser resolvidas. A conversão de todas as quebras de linha para um único formato canônico, como LF (\\n), é essencial.  
4. *String* Canônica e Ordenação de Dados: Quando a estrutura de dados é complexa (como JSON, XML ou objetos), é necessário definir uma representação canônica. Para o JSON, o padrão é o JSON Canônico Ordenado. Isso significa que:  
   * As chaves dos objetos devem ser ordenadas lexicograficamente (alfabeticamente) antes da serialização.  
   * Não deve haver *whitespace* desnecessário na serialização (JSON "compacto").  
   * Essa *string* final, totalmente normalizada e canônica, é a única entrada válida para a função SHA-256.

4.3 Política de Retenção de Dados e Gestão de Privacidade

A política de retenção de dados é um pilar da conformidade legal e da arquitetura de segurança, especialmente no que tange a dados sensíveis.

| Tipo de Dado | Finalidade | Período de Retenção | Justificativa |
| :---- | :---- | :---- | :---- |
| Ledger (Prova de Integridade) | Auditoria, comprovação da não-alteração do conteúdo original e atendimento a requisitos regulatórios (e.g., GDPR, LGPD). | Longo Prazo (5 a 10 anos ou mais) | O registro de *hash* (a prova) é o elemento central do sistema e deve ser mantido pelo período exigido pelas regulamentações de arquivamento e auditoria. |
| Conteúdo Sensível (Dados Pessoais, Sigilosos, etc.) | Informação que gerou o *hash*, mas cuja persistência no sistema representa um risco legal ou de privacidade. | Retenção Zero (Não-Persistência) | Em conformidade com os princípios de *Privacy by Design* e minimização de dados, dados sensíveis nunca devem ser armazenados no sistema de prova de integridade. A única informação persistida deve ser o *hash* criptográfico irreversível (SHA-256). O conteúdo sensível deve ser tratado e armazenado fora do escopo deste sistema, idealmente em sistemas com controle de acesso rigoroso e criptografia em repouso. |

A Retenção Zero para Conteúdo Sensível assegura que o sistema de *ledger* funcione apenas como um repositório de provas criptográficas, desvinculado dos dados que as geraram. Isso minimiza o vetor de ataque e reduz drasticamente as obrigações de conformidade de dados sensíveis para este componente específico.

---

5\) Zero-Persistence: Controles Técnicos Obrigatórios e Detalhados

A arquitetura e a implementação devem ser rigorosamente desenhadas para garantir a política de *Zero-Persistence*, assegurando que dados sensíveis (inputs do usuário, prompts, respostas completas, etc.) nunca sejam armazenados, logados ou capturados em qualquer camada do sistema, seja em disco, memória persistente ou logs de terceiros.-----5.1 Anti-persistência na Camada de Aplicação (Código e Runtime)

Esta seção descreve as medidas de segurança que devem ser incorporadas diretamente no código-fonte e no ambiente de execução da aplicação (e.g., Fastify/Node.js), focando em prevenir a persistência de dados sensíveis na fonte:

* Desabilitar Logs Detalhados de Request/Response Body:  
  * Obrigatório: Configurar o framework web (e.g., Fastify, Express) para suprimir totalmente o log do request.body e do response.body. Isso deve ser feito no nível da configuração do logger do framework, garantindo que nenhum middleware inadvertido ou log de erro padrão capture esses dados.  
  * Justificativa: Previne a gravação acidental de prompts ou respostas geradas em arquivos de log de acesso ou logs de debug da aplicação.  
* Redação (Redaction) Agressiva de Headers e Query Parameters:  
  * Implementar rotinas de sanitização rigorosas para remover ou mascarar (com \*\*\*REDACTED\*\*\*) qualquer valor em *headers* (e.g., Authorization, *cookies*, *custom headers*) e *query parameters* que possam conter informações sensíveis ou de identificação.  
  * Focar especificamente em *query parameters* que possam ser usados para debug ou controle, garantindo que não transportem dados do prompt.  
* Uso de reply.hijack() e Server-Sent Events (SSE) Sem Buffering em Disco:  
  * Para fluxos de streaming de resposta (e.g., modelos que respondem em tempo real), utilizar mecanismos de controle de *streams* (como reply.hijack() no Fastify ou equivalentes) para garantir que a resposta seja enviada diretamente ao cliente.  
  * Crítico: Configurar a infraestrutura de SSE ou *streaming* para proibir qualquer tipo de buffering em disco rígido (SSD/HDD). O *stream* deve fluir da API do modelo para a rede de forma efêmera, apenas usando memória volátil.  
* Proibição de Logs de Desenvolvimento (Linting/CI):  
  * Implementar regras de Linting estáticas (e.g., ESLint, TSLint) e verificações obrigatórias no pipeline de Integração Contínua (CI) que impeçam o uso de funções de log que possam incluir dados de entrada.  
  * Exemplo de Regra: Proibir explicitamente padrões como console.log(prompt), console.error(request.body), ou logs de variáveis de contexto que contenham os dados do usuário.

\-----5.2 Anti-persistência na Camada de Plataforma (Infraestrutura)

As configurações da plataforma de *deployment* (e.g., Google Cloud Run, Kubernetes, VMs) devem reforçar a efemeridade e a ausência de persistência de dados:

* Cloud Run/Containers: Restrição de Volumes e /tmp:  
  * Não montar volumes persistentes (Persistent Disks, Filestore) nos *containers* de serviço. A aplicação deve rodar em um ambiente totalmente *stateless*.  
  * Proibir a escrita em /tmp ou em qualquer diretório de disco local, mesmo que seja um volume efêmero. Se a aplicação necessitar de armazenamento temporário (o que deve ser evitado ao máximo), ela deve usar exclusivamente memória RAM volátil ou *streams* de rede.  
* Cloud Logging (Centralização e Exclusões):  
  * Política de Logging Mínimo e Essencial: O log de acesso deve ser estritamente limitado a metadados de execução, de forma a não comprometer a privacidade:  
    * decision\_id (ID da transação/guarda).  
    * hashes (Hashes criptográficos dos prompts/respostas para auditoria de integridade, *nunca o conteúdo original*).  
    * latency (Tempo de resposta).  
    * status (HTTP Status Code).  
    * model (Modelo de IA utilizado).  
    * policy\_hash (Hash da política de guarda aplicada).  
  * Criação de Exclusions (Filtros de Exclusão):  
    * Implementar filtros de exclusão no serviço de log central (e.g., Cloud Logging Sinks) que descartem imediatamente (Drop) qualquer log que contenha campos proibidos, palavras-chave suspeitas (body, prompt, input\_text, response\_data, etc.) ou logs de *debug* excessivamente verbosos.  
    * As exclusões devem ser configuradas para ter precedência máxima.

5.3 Anti-persistência em Observability (Monitoramento)

Ferramentas de monitoramento de performance (APM) e *tracing* são vetores comuns de persistência acidental e devem ser configuradas de forma restritiva:

* APM/Tracing: Proibição de Captura de Payload:  
  * Configurar o agente de Application Performance Monitoring (APM) para não capturar o *payload* da requisição (request body).  
  * O *tracing* distribuído deve registrar apenas os metadados necessários para a correlação de erros e latência (e.g., ID da transação, *span* de tempo), nunca o conteúdo da mensagem.  
* Proibir "Request Body Capture" em Agentes de Monitoramento:  
  * Garantir que a configuração do agente (e.g., New Relic, Datadog, OpenTelemetry Agents) tenha a funcionalidade de "Body Capture" ou "Payload Logging" explicitamente desabilitada ou configurada para um nível de redação total.  
  * Essa regra deve ser verificada e aplicada como uma configuração de segurança de *baseline* nos ambientes de produção e *staging*.

\-----5.4 Fail-Closed e Autodefesa do Sistema (Guardrails)

O sistema deve incluir mecanismos de autodefesa que garantam que qualquer falha na política de persistência resulte em interrupção imediata do serviço para evitar vazamento de dados:

* Mecanismo de Guardrail de Persistência:  
  * Implementar um *guardrail* (um módulo de segurança) que monitore o ambiente de execução em tempo real ou no *startup*.  
  * Critério de Abort: Se o *guardrail* detectar que configurações de ambiente (env vars) ou arquivos de configuração da aplicação permitem a persistência de conteúdo (e.g., *debug level* ativado, LOG\_BODY=true, um *volume* não autorizado montado), ele deve entrar em estado de Fail-Closed.  
* Ação de Fail-Closed:  
  * O serviço deve abortar a requisição atual e desligar o processo imediatamente. A ação de Fail-Closed garante que, em caso de erro de configuração que comprometa a política de Zero-Persistence, o sistema falhe de forma segura (parada total) em vez de continuar operando e persistindo dados.

---

6\) Rede e Segurança (Ingress/Egress/DDoS)

Esta seção detalha a arquitetura de rede e as estratégias de segurança implementadas para garantir a confidencialidade, integridade e disponibilidade da aplicação, cobrindo os fluxos de tráfego de entrada (Ingress), saída (Egress), autenticação de usuários e serviços, e proteção contra ataques de negação de serviço (DDoS) e abuso.6.1 Ingress (Fluxo de Entrada)

A política de Ingress é rigorosa, garantindo que todo o tráfego externo passe por camadas de segurança e balanceamento de carga antes de atingir os serviços de aplicação.

* Ponto de Entrada Principal (Edge Network):  
  * External HTTPS Load Balancer: Atua como o ponto de terminação SSL/TLS global, distribuindo o tráfego de forma eficiente e segura. Oferece um IP anycast global para baixa latência e resiliência.  
  * Cloud Armor: Essencial para a segurança da borda. É configurado para fornecer:  
    * Proteção contra DDoS de Camada 7 (Aplicação): Mitigação de ataques HTTP/S.  
    * Web Application Firewall (WAF): Aplicação de regras pré-configuradas (e customizadas) para bloquear ataques comuns como SQL Injection (SQLi) e Cross-Site Scripting (XSS).  
    * Filtragem de Acesso Geográfico e por IP: Controle de onde o tráfego pode se originar.  
* Serviços de Aplicação:  
  * Cloud Run com ingress=internal-and-cloud-load-balancing: Esta configuração restringe o acesso ao serviço Cloud Run para aceitar tráfego *apenas* do External Load Balancer (ou de redes internas, como a VPC, se aplicável).  
  * Sem Acesso Público Direto: É crucial que a URL padrão do Cloud Run não seja exposta publicamente. O acesso deve ser exclusivamente através do domínio configurado no External Load Balancer, garantindo que as políticas do Cloud Armor e do IAP (quando ativo) sejam sempre aplicadas.

6.2 Autenticação e Autorização (Identidade)

A estratégia de autenticação é segmentada por tipo de cliente para otimizar a experiência e a segurança.

* Padrão para Interface de Usuário (Dashboard):  
  * Identity-Aware Proxy (IAP) (Recomendado): O IAP atua como um controle de acesso centralizado no nível da infraestrutura (L7), antes mesmo do tráfego atingir o serviço.  
    * Funcionalidade: Permite que apenas usuários autenticados com a identidade corporativa (e-mail ou grupo específico) e autorizados (via políticas IAM) acessem o Dashboard.  
    * Benefício: Remove a necessidade de implementar a lógica de login/sessão no próprio aplicativo (Cloud Run), simplificando o desenvolvimento e centralizando a segurança.  
  * Integração de Identidade: Utilização de um provedor de identidade (IdP) corporativo (e.g., Google Workspace, Azure AD, Okta, via Google Cloud Identity) para autenticação.  
* Padrão para API Programática (Serviço-a-Serviço ou Clientes Externos):  
  * OAuth2/JWT: É o padrão recomendado para comunicação programática e integração de parceiros.  
    * Fluxo: O cliente obtém um *token* JWT (JSON Web Token) e o apresenta no cabeçalho Authorization de cada requisição. O serviço (Cloud Run) deve validar a assinatura, a audiência (aud) e a expiração do *token*.  
    * API Gateway (Opcional): A implementação de um API Gateway pode centralizar a validação do JWT, gerenciamento de chaves de API, e o roteamento, desonerando o serviço de aplicação. É altamente recomendado para um ecossistema de APIs mais complexo.  
  * mTLS (Mutual TLS): Se o requisito de segurança exigir comprovação de identidade de ambas as partes (cliente e servidor) e criptografia de canal a nível de transporte.  
    * Uso: Geralmente exigido em ambientes altamente regulamentados (e.g., financeiro) ou em comunicações de *backend* extremamente sensíveis.

6.3 Egress (Fluxo de Saída)

O controle sobre o tráfego de saída é fundamental para a segurança e conformidade.

* Baseline (Padrão):  
  * O tráfego de saída para Google APIs e serviços (e.g., Cloud Storage, BigQuery) usa o *egress* padrão da plataforma, geralmente roteado pela rede interna do Google.  
* Regulado (Recomendado para controle de rede):  
  * Serverless VPC Connector: Permite que o Cloud Run (um ambiente *serverless*) se conecte a recursos dentro da Virtual Private Cloud (VPC) do projeto.  
  * Cloud NAT (Network Address Translation): Ao usar o VPC Connector, o tráfego de saída para a internet (fora da rede do Google) pode ser roteado através de um serviço Cloud NAT.  
    * Benefícios:  
      * IP Fixo (IP Estático): O NAT permite que o tráfego de saída para a internet utilize um conjunto de IPs estáticos predefinidos.  
      * Allowlist/Whitelisting: Essencial para integrar-se a serviços de terceiros que exigem que o IP de origem seja previamente cadastrado (em uma *allowlist*).  
      * Controle de Firewall: O tráfego de saída pode ser inspecionado e controlado por regras de Firewall na VPC.

6.4 Proteção Contra Abuso e Negação de Serviço

Mecanismos de defesa em múltiplas camadas para proteger o serviço contra ataques de abuso de recursos e DDoS (Distributed Denial of Service).

* Na Borda (Camada de Rede):  
  * Cloud Armor Rate Limiting por IP: Limitação do número de requisições que um único endereço IP pode fazer em um determinado período. Essencial para mitigar ataques volumétricos simples e *scrapping* agressivo.  
* Na Aplicação (Camada de Serviço):  
  * Quotas por Tenant/Cliente: Implementação de limites de requisição no código da aplicação, atrelados à identidade do cliente (client\_id, user\_id ou tenant\_id). Isso protege um cliente de ser impactado pelo abuso de outro cliente e garante o uso justo dos recursos.  
  * Cloud Armor Rate Limiting por client\_id (no app): Embora o Cloud Armor atue por IP, a aplicação pode ser configurada para identificar abuso e enviar sinais (ou *headers* customizados) que podem ser lidos por regras mais avançadas do Cloud Armor.  
* Na Infraestrutura (Cloud Run):  
  * max-instances no Run: Configuração de um limite máximo de instâncias que o serviço pode escalar. Isso evita que um ataque de alto volume leve a custos inesperadamente altos, controlando o consumo máximo de recursos computacionais.  
  * Timeouts e Limites de Tamanho de Payload: Configurações de serviço que definem:  
    * Timeouts: Tempo máximo permitido para que uma requisição seja processada. Requisições muito lentas podem ser cortadas para liberar recursos.  
    * Limites de Payload: Restrição do tamanho máximo de dados (e.g., JSON, arquivos) que podem ser enviados em uma única requisição. Isso previne ataques que tentam exaurir a memória do serviço com dados massivos.  
* 

---

* 7\) Gerenciamento de Identidade e Acesso (IAM) \- Implementação Estratégica do Princípio do Mínimo Privilégio (PoLP) em Arquiteturas *Cloud-Native*  
*   
* A espinha dorsal da postura de segurança e da resiliência operacional em qualquer arquitetura *cloud-native* reside na aplicação rigorosa e não negociável do Princípio do Mínimo Privilégio (PoLP). Este princípio fundamental, que transcende plataformas e tecnologias, estabelece a regra de ouro: cada entidade computacional – seja ela um desenvolvedor, um operador, uma *Service Account* automatizada (SA) ou um recurso de máquina – deve ser munida apenas com as permissões estritamente necessárias para cumprir sua função designada e nenhuma permissão a mais.  
*   
* A aderência intransigente ao PoLP não é apenas uma prática recomendada; é a primeira e mais crucial linha de defesa contra a ameaça de movimento lateral (*lateral movement*) em cenários de credenciais comprometidas ou em ambientes com vulnerabilidades exploradas. Ao limitar o escopo de atuação de cada identidade, reduzimos dramaticamente o potencial de dano de um ataque bem-sucedido.  
*   
* A seção a seguir não se limita a ser um mero inventário de permissões. Ela constitui a Matriz de Acesso Exata, Justificada e Auditável da solução proposta. Esta matriz identifica as *Service Accounts* (SAs) que são críticas para o funcionamento do sistema e especifica o conjunto de permissões que é simultaneamente minimalista, granular e contextualmente limitado para cada componente central. O objetivo estratégico é duplo: minimizar drasticamente a superfície de ataque e limitar o potencial "raio de explosão" (*blast radius*) caso credenciais venham a ser acidentalmente expostas ou maliciosamente comprometidas.-----7.1 Service Account Primária do Cloud Run (sa-rex-guard): O Core da Lógica de Negócios e Persistência Segura  
*   
* A sa-rex-guard é a identidade principal e operacional sob a qual o serviço *stateless* e *serverless* do Cloud Run é executado. Sua responsabilidade é multifacetada, abrangendo desde a execução da lógica de negócios central até o gerenciamento de estado transacional efêmero e a persistência segura de dados. Sua configuração de IAM é um exercício de engenharia de segurança que busca o equilíbrio perfeito entre máxima funcionalidade e o mínimo risco.  
*   
* Identificador Central: sa-rex-guard@PROJECT\_ID.iam.gserviceaccount.com  
*   
* Conjunto de Permissões Mínimas Necessárias e Justificativas Estratégicas:

| Serviço | Permissão / Role | Justificativa Estratégica e Escopo de Ação (PoLP) Detalhado |
| :---- | :---- | :---- |
| Secret Manager | roles/secretmanager.secretAccessor | Acesso Controlado para Consumo de Credenciais em *Runtime*: Esta permissão é fundamental. Ela habilita a recuperação segura, no momento da execução, de dados sensíveis essenciais (ex: chaves de API de terceiros, *tokens* de acesso, credenciais de banco de dados, variáveis de configuração criptografadas). Restrição de Escopo (IAM Conditions): É crucialmente restrita através de Condições de Binding (IAM Conditions). Isso significa que a SA pode acessar *apenas* os SECRETS que foram explicitamente listados e que são vitais para a aplicação (e.g., projects/\*/secrets/db-password/versions/latest). Este controle impede que a SA utilize a capacidade de listar (inventário) ou acessar *qualquer* outro segredo não mapeado no projeto. |
| Cloud KMS | roles/cloudkms.signerVerifier | Operações Criptográficas de Alto Nível Sem Exposição da Chave: Esta *role* concede à SA a capacidade essencial de realizar operações criptográficas (como assinatura digital de dados, verificação de assinaturas ou uso de chaves assimétricas). A grande vantagem de segurança é que a SA realiza estas operações sem, no entanto, precisar de qualquer permissão de administração, rotação, ou, mais importante, visualização da chave criptográfica em si. Escopo de Atuação Altamente Granular: A permissão deve ser confinada à Key-Version específica dentro de uma Key Ring dedicada (e.g., projects/\*/locations/\*/keyRings/signature-ring/cryptoKeys/api-signer/cryptoKeyVersions/\*), atuando como um bloqueio contra o uso indevido de outras chaves de KMS que possam estar no mesmo projeto. |
| Vertex AI | roles/aiplatform.user | Consumo Exclusivo de Modelos de IA (Inferência): Permite a interação controlada via API com os *endpoints* de modelos de IA previamente *deployados* (apenas para inferência/previsão) na plataforma Vertex AI. É uma permissão intrinsecamente focada no *uso* e consumo de recursos. Mitigação de Risco: Ao optar pela *role* aiplatform.user ao invés da *role* mais ampla aiplatform.admin ou aiplatform.editor, garante-se que a SA não possui a capacidade de modificar, iniciar novos treinamentos, ou administrar a infraestrutura de Machine Learning, focando-se unicamente na funcionalidade de negócio. |
| BigQuery (Jobs) | roles/bigquery.jobUser | Submissão e Monitoramento de Jobs Assíncronos: Esta permissão é fundamental para a submissão e o subsequente monitoramento de *jobs* de BigQuery, o que é um padrão em operações como consultas de *analytics* de longa duração, *queries* parametrizadas com transformações complexas ou operações assíncronas de carregamento de dados (ETLs intermediários). Nota de Segurança: Por definição, esta *role* não concede a manipulação direta de dados (leitura ou escrita de tabelas), atuando apenas no ciclo de vida dos *jobs*. A manipulação de dados em si é controlada por outras permissões, como as da próxima linha. |
| BigQuery (Tabela Ledger) | Custom Role bq.ledgerWriter | Escrita Imutável com Granularidade Extrema (Append-Only): Esta é uma Permissão Customizada de alta criticidade e foco em integridade e não-repúdio. Ela é aplicada exclusivamente ao recurso da tabela designada como *ledger* (registro de eventos ou transações). A Custom Role garante que a SA possa *apenas* anexar novos registros (APPEND), sendo totalmente impedida de alterar ou deletar dados históricos. Isso garante a imutabilidade forense e auditabilidade, conforme detalhado na Subseção 7.2. |

* \-----7.2 Detalhamento da Custom Role: bq.ledgerWriter \- A Garantia de Imutabilidade e Auditabilidade  
*   
* Em arquiteturas que demandam integridade de dados inegociável e alta auditabilidade, como sistemas de *ledger* de transações financeiras, registro de eventos críticos de segurança ou cadeias de custódia, a proteção contra modificação do histórico de dados é essencial. A *Custom Role* bq.ledgerWriter é desenhada como um artefato de segurança ativo, meticulosamente blindando a tabela do BigQuery contra qualquer modificação acidental ou maliciosa de dados, permitindo apenas a operação de anexação (*append-only*).  
* Nome Oficial da Role: bq.ledgerWriter  
* Política de Escopo e Concessões Mínimas (O QUE É PERMITIDO):  
* A eficácia desta *Custom Role* depende de sua aplicação correta: ela é configurada para ser aplicada *somente* ao recurso da Tabela BigQuery específica (e.g., projects/PROJECT\_ID/datasets/data\_ledger/tables/transactions\_2026), jamais ao Dataset ou Projeto inteiro, limitando seu poder.  
* 

| Permissão | Justificativa Técnica para Inserção Segura |
| :---- | :---- |
| bigquery.tables.get | Validação de Schema e Existência: Essencial para permitir que o serviço consulte os metadados cruciais da tabela (verificar existência, *schema* atual, *timestamp* de criação/última modificação). Isso é vital para a prevenção de erros de schema incompatíveis e para a validação da integridade da tabela de destino antes de qualquer escrita. |
| bigquery.tables.updateData | Prerrogativa Crítica de Escrita (INSERT/STREAMING): Este é o privilégio central que confere a capacidade de inserir novos registros (novas linhas), seja através de comandos DML INSERT INTO (via *jobs* submetidos pela SA) ou por meio da *Streaming API* do BigQuery para ingestão em tempo real. Mitigação de Risco: O potencial risco inerente a esta permissão é totalmente neutralizado pela ausência intencional de quaisquer outras permissões de DDL (Definição de Dados) ou DML (Manipulação de Dados) de modificação (UPDATE) ou deleção (DELETE). |

* Permissões Explicitamente NÃO Concedidas (Bloqueio Estratégico e Imutabilidade \- O Coração da Defesa): A negação intencional destas permissões é a garantia fundamental da imutabilidade forense e da integridade histórica do *ledger*.

| Permissão Bloqueada | Consequência e Impacto Crítico no Bloqueio |
| :---- | :---- |
| bigquery.tables.delete | Integridade do Histórico e Não Repúdio: Bloqueia qualquer tentativa de exclusão total (DROP) ou exclusão parcial de registros (DELETE FROM) da tabela *ledger*. Este bloqueio é a base que garante a persistência do histórico de dados, a rastreabilidade e a manutenção da cadeia de custódia. |
| bigquery.tables.update | Imutabilidade do Schema (DDL) e de Dados Existentes (UPDATE): Impede a modificação da estrutura da tabela (adição/remoção de colunas, alteração de tipos de dados) e, crucialmente, impede a modificação de dados já inseridos. Este controle cego é vital para blindar o *ledger* contra alterações de schema que poderiam corromper dados antigos ou quebrar *pipelines* de consumo dependentes. |
| bigquery.datasets.update | Proteção do Contêiner Lógico (Dataset): Evita que a SA, que opera apenas em uma tabela, modifique as configurações a nível do *dataset* (conjunto de tabelas) onde o *ledger* reside. Isso protege contra alterações amplas de configuração (ex: localização geográfica, política de expiração padrão, ou controles de acesso amplos). |
| bigquery.tables.export | Prevenção de Exfiltração de Dados em Massa: Bloqueia a exportação em massa e não autorizada de dados do *ledger* para destinos externos como o Cloud Storage (GCS). Esta é uma camada essencial de controle para a prevenção da exfiltração não sancionada de dados sensíveis e críticos, reforçando a conformidade e privacidade. |

* \-----7.3 Service Account do Cloud Build (CI/CD Pipeline): O Agente de Automação de Deploy Restrito  
*   
* A Service Account do Cloud Build (Cloud Build SA) é o motor de automação que orquestra o fluxo de Integração Contínua e Entrega Contínua (CI/CD). Suas permissões devem ser rigorosamente confinadas às funções de *build* (construção da imagem) e *deploy* (entrega do serviço) e nada mais. Este confinamento é essencial para minimizar o vetor de ataque de um processo de *build* comprometido, impedindo que ele seja usado indevidamente para acesso ou manipulação de dados em ambientes de produção.  
*   
* Identificador Padrão: PROJECT\_NUMBER@cloudbuild.gserviceaccount.com  
*   
* Permissões Típicas de CI/CD e Justificativas de Segurança:

| Permissão / Role | Justificativa Funcional e Escopo de Uso (Foco na Automação) |
| :---- | :---- |
| roles/artifactregistry.writer | Persistência Segura de Artefatos de Build: Esta *role* permite o *push* (envio) das imagens Docker construídas durante o processo de *build* para o repositório centralizado e privado (Artifact Registry). Controle de Escopo: Para reforçar o PoLP, o escopo desta permissão deve ser estritamente limitado ao repositório específico que hospeda as imagens do serviço (e.g., projects/\*/locations/\*/repositories/rex-guard-repo), evitando que a SA possa poluir ou utilizar outros repositórios de projetos ou de outras aplicações. |
| roles/run.admin | Orquestração Completa do Ciclo de Vida de Deploy: Concede a capacidade de gerenciar o ciclo de vida do serviço Cloud Run. Isso inclui: criação de novas revisões, atualização de variáveis de ambiente, configuração de regras de tráfego, e até a exclusão do serviço. É a permissão de *deploy* principal e permite a transição do artefato (imagem Docker) para um serviço ativo e acessível. |
| roles/iam.serviceAccountUser | Representação para Deploy (Impersonation) \- O Ponto Mais Sensível e Crítico: Esta permissão é a mais sensível, mas é estritamente necessária. Ela permite que o Cloud Build possa "atuar como" ou "assumir a identidade" (impersonate) da Service Account de execução do Cloud Run (sa-rex-guard) no momento exato da atualização do *deploy*. Isso garante que a nova revisão do serviço seja executada com a identidade correta e restrita (sa-rex-guard). Controle de Risco Crítico e Imposição de PoLP: Esta permissão *deve* ser aplicada de forma altamente escopada, concedida apenas na sa-rex-guard (SA de Execução do serviço) e jamais em outras Service Accounts críticas do projeto (como SAs de administração, SAs de auditoria ou SAs de outros serviços). O *impersonation* é o único momento em que a Cloud Build SA tem acesso, de fato, ao poder de execução da aplicação. |

---

Arquitetura de Cloud: CI/CD, Resiliência e Observabilidade8) CI/CD (Cloud Build) e Gestão de Segredos em Runtime8.1 Fluxo da Pipeline

1. Compilação da imagem (Docker multi-stage).  
2. Envio da imagem ao Artifact Registry.  
3. Implantação no Cloud Run.  
4. Mapeamento de segredos via \--set-secrets (variáveis de ambiente em tempo de execução).

8.2 Políticas de Segurança

* Segredos não devem ser embutidos na imagem Docker.  
* O Cloud Build deve apenas referenciar os segredos, sem necessidade de lê-los.  
* Rastreabilidade garantida por logs do Cloud Build e revisões do Cloud Run.

9\) Estratégias de Resiliência e Degradação Controlada9.1 Cenário: Indisponibilidade do BigQuery

Objetivo: Preservar a resposta ao usuário, especialmente em fluxos de *streaming*.

Abordagem de Best-Effort:

* Inserção de *ledger* com *timeout* curto e natureza melhor-esforço.  
* Em caso de falha: retornar ledger\_status=degraded.  
* Registro restrito a métricas e erros (sem dados sensíveis — *payload*).

Opção Enterprise (Recomendada): Buffer *Proof-Only*

* Utilização de Pub/Sub para mensagens de prova (apenas *hash* \+ assinatura, sem o conteúdo original).  
* *Worker* assíncrono (Cloud Run job) para retentar a inserção no BigQuery.

9.2 Cenário: Indisponibilidade do Vertex AI

Modos de Operação:

* Fail-Closed (Padrão Regulatório): Retorna um erro e gera um artefato de falha assinado (status vertex\_unavailable).  
* Failover Controlado (Opcional): Recuo estratégico (ex: Pro→Flash ou mudança de região), sujeito à validação por política/contrato.

9.3 Circuit Breakers

* Aplicação de *backoff*/bloqueio temporário após um número predefinido (*N*) de falhas consecutivas para o mesmo *tenant*.

10\) Observabilidade (Minimizando Exposição de Conteúdo)10.1 Métricas Chave

* requests\_total, stream\_seconds, vertex\_latency\_ms, run\_latency\_ms  
* ledger\_success\_rate, ledger\_degraded\_rate  
* policy\_block\_rate, rate\_limited\_rate

10.2 Logs Permitidos (Somente Metadados)

* decision\_id, client\_id, policy\_hash, model, region, status, hash\_head, latency\_ms

10.3 Alertas Essenciais

* Aumento da taxa de degradação do *ledger* (ledger\_degraded\_rate).  
* Picos de indisponibilidade do Vertex AI (vertex\_unavailable).  
* Detecção de picos de conexões SSE (*Server-Sent Events*).

---

11\) Custo: Métrica de Marketplace "Custo Google por Unidade de Valor"11.1 Definição da Unidade de Valor

A métrica base para precificação e comparação é a decisão, onde:

* 1 decisão equivale a 1 chamada / *invoke*.  
* O padrão de precificação é estabelecido a cada 1.000 decisões (1.000 chamadas).

11.2 Separação de Custos para Precificação (Obrigatória)

Para evitar superestimar o custo base, o cálculo deve ser segregado:

1. Infraestrutura Básica (Infra-only): Engloba os serviços de suporte (REX/Veritas, sem LLM), incluindo Cloud Run, KMS, BigQuery, Armor/LB e Secret.  
2. Solução Completa (All-in): Custo de Infra-only mais o custo de inferência do modelo (Vertex AI / Gemini), calculado por caracteres.

11.3 Métricas de Marketplace e COGS (Conforme Solicitação Interna)

A métrica interna para o Marketplace é definida pela relação entre o Preço de Venda e o Custo GCP:

* Preço de Venda (Cobrado): PRICE\_USD\_PER\_1000  
* Custo de Entrega (Custo GCP): GCP\_COST\_USD\_PER\_1000  
* Margem de Custo (Share): COGS\_RATIO \= GCP\_COST\_USD\_PER\_1000 / PRICE\_USD\_PER\_1000

Formato Sugerido para Apresentação (Paste-Ready):

“Cobramos USD X por 1.000 chamadas; o custo esperado do Google Cloud é de USD Y por 1.000 chamadas (Z% do preço final).”11.4 Fatores Predominantes de Custo (Verdade Operacional)

* SKUs com Gemini: O componente Vertex AI é o principal e dominante *driver* de custo.  
* SKUs Apenas Infraestrutura (Infra-only): O custo total é significativamente menor, em uma ordem de magnitude inferior.

---

12\) Conformidade: LGPD e Requisitos de Segurança (BCB)12.1 Conformidade com a LGPD

A arquitetura aborda a LGPD nos seguintes pontos chave:

* Minimização de Dados: O *ledger* (registro imutável) armazena a prova da transação, não o seu conteúdo em si.  
* Segurança e Integridade: Garantida por meio de mecanismos de assinatura, integridade dos dados e rastreabilidade completa das operações.  
* Transparência e Auditoria: O uso do DecisionID e do *policy hash* permite a explicabilidade operacional das decisões, facilitando auditorias sem expor dados sensíveis.

12.2 Atendimento a Exigências de Segurança Cibernética e Terceiros

Para cumprir com as exigências de segurança (como as do Banco Central \- BCB) e de terceiros, são implementados:

* Governança de Acessos (IAM): Rigoroso gerenciamento de identidade e acesso.  
* Monitoramento e Resposta: Sistemas de alerta (alerting) para monitoramento contínuo e resposta imediata a incidentes.  
* Verificação de Controles: O *ledger* fornece evidência verificável e imutável do cumprimento dos controles de segurança.

---

## 13\) Provisionamento (Checklist)

### 13.1 Recursos

* Artifact Registry repo  
* Cloud Build trigger  
* Cloud Run service \+ SA  
* HTTPS LB \+ Serverless NEG  
* Cloud Armor policy \+ rules  
* Secret Manager secrets  
* Cloud KMS keyring \+ asymmetric key  
* BigQuery dataset \+ ledger table  
* Logging exclusions \+ alert policies

### 13.2 Checklist de validação Zero‑Persistence

### ---

## 14\) Output Contract (Infra as Data)

```json
{
  "service": "rex-gemini-guard",
  "region": "southamerica-east1",
  "runtime": {
    "platform": "cloud-run",
    "ingress": "internal-and-cloud-load-balancing",
    "concurrency": 10,
    "timeout_seconds": 900,
    "max_instances": 200
  },
  "edge": {
    "https_lb": true,
    "cloud_armor": {
      "waf": "owasp",
      "rate_limit": true
    }
  },
  "security": {
    "kms": {"algorithm": "EC_SIGN_P256_SHA256"},
    "secrets": ["HASH_SALT_IP", "POLICY_BUNDLE_HASH"],
    "ledger": "bigquery_append_only_by_policy"
  },
  "iam": {
    "cloud_run_sa": [
      "roles/secretmanager.secretAccessor (scoped)",
      "roles/cloudkms.signerVerifier (scoped)",
      "roles/aiplatform.user",
      "roles/bigquery.jobUser",
      "customRole:bq.ledgerWriter (scoped)"
    ]
  },
  "resilience": {
    "bigquery": "best-effort (optional proof-only buffer)",
    "vertex": "fail-closed (optional controlled failover)"
  },
  "unit_economics": {
    "unit": "1000_calls",
    "marketplace_metric": "gcp_cost_per_1000 / price_per_1000"
  }
}
```

---

15\) Apêndice – Sugestão de SKUs (Marketplace)

* SKU Standard (Padrão Flash): Recomendado para manter o COGS\_RATIO baixo (geralmente abaixo de 10% com carga de trabalho típica).  
* SKU Premium (Pro): Deve ser precificado separadamente ou ter seu *output* limitado (limites/caps) para garantir a margem de lucro.

Próximos Passos – Responsável: Fernando Batagin Junior

1. Definição de SKU e Preços: Estabelecer o SKU padrão (Flash ou Pro) e o preço por 1.000 chamadas.  
2. Validação do COGS\_RATIO: Realizar testes de carga (*load tests*) e preencher a calculadora com as premissas (*assumptions*) — como caracteres de entrada/saída e segundos de *stream* — para validar o COGS\_RATIO com um valor defensável.

