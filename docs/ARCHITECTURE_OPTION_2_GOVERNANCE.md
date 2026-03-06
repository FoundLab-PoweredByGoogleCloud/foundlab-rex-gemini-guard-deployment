# Architecture Option 2: Governance-First (API Gateway Layer)

**Target Audience:** Security Architects, Compliance Officers
**Context:** Zero-Persistence AI Proxy with centralized policy enforcement.

## 1. Overview
In this architecture, the Global Load Balancer routes traffic to a **Google API Gateway**, which then proxies the request to Cloud Run. This enforces the OpenAPI specification (swagger) strictly before the request ever touches the compute layer.

## 2. Traffic Flow
`Client (Internet)`  
  ⬇  
`Cloud Armor (WAF & DDoS)`  
  ⬇  
`Global External HTTPS Load Balancer`  
  ⬇  
`Serverless NEG (pointing to API Gateway)` ⚠️ *Complex Setup*  
  ⬇  
`API Gateway (Managed Service)`  
  ⬇  
`Cloud Run (rex-gemini-guard)`  
  ⬇  
`Vertex AI / BigQuery`

## 3. Technical Implementation Details

### Terraform Resources
*   **Modify:** `google_compute_region_network_endpoint_group` must change type or target to point to the Gateway (requires manual URL masking or specific backend config, as Gateway is not a direct NEG target in all regions).
*   **Enable:** `google_api_gateway_gateway` (Essential).
*   **OpenAPI:** Must explicitly define `x-google-backend` for every path.

### Performance & SSE
*   **Latency:** Adds **~100ms+** overhead per request (double hop + processing).
*   **Streaming (SSE):** ⚠️ **High Risk.** API Gateway buffers responses in some configurations. Streaming LLM tokens might arrive in "chunks" or time out if the gateway imposes strict limits (default 30s, max 540s).

## 4. Pros & Cons

| Feature | Status | Notes |
| :--- | :--- | :--- |
| **Latency** | 🔴 **Higher** | Increases TTFT (Time To First Token). |
| **SSE Support** | 🟠 **Risky** | May break streaming user experience. |
| **Cost** | 🟡 **Higher** | API Gateway charges per million calls. |
| **Governance** | 🟢 **Strong** | API Keys, Quotas, and Validation enforced at edge. |
| **Complexity** | 🔴 **High** | Wiring LB -> Gateway -> Cloud Run is non-trivial in Terraform. |

## 5. Recommendation
**Not Recommended** for this specific use case.
While excellent for standard REST APIs, API Gateway often interferes with the delicate nature of **AI Streaming (Server-Sent Events)**. The governance gains (API Key management) are redundant since Cloud Armor and IAM are already handling security. Use this only if strict enterprise policy demands a "Gateway Pattern" regardless of performance impact.
