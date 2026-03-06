# Architecture Option 1: Performance-Optimized (Direct Access)

**Target Audience:** Network Engineers, Terraform Developers
**Context:** Zero-Persistence AI Proxy with SSE (Server-Sent Events) support.

## 1. Overview
In this architecture, the Global Load Balancer (GLB) routes traffic **directly** to the Cloud Run service via a Serverless NEG. The API Gateway is **removed** (or deployed as a standalone, non-critical component for specific management tasks only).

## 2. Traffic Flow
`Client (Internet)`  
  ⬇  
`Cloud Armor (WAF & DDoS)`  
  ⬇  
`Global External HTTPS Load Balancer`  
  ⬇  
`Serverless NEG (Region: southamerica-east1)`  
  ⬇  
`Cloud Run (rex-gemini-guard)`  
  ⬇  
`Vertex AI / BigQuery`

## 3. Technical Implementation Details

### Terraform Resources
*   **Keep:** `google_compute_region_network_endpoint_group` pointing to `cloud_run_service`.
*   **Remove/Disable:** `google_api_gateway_gateway`, `google_api_gateway_api`, `google_api_gateway_api_config`.
*   **Variables:** Remove `api_gateway_enabled` or set default to `false`.

### Performance & SSE
*   **Latency:** Minimal (Zero hops between LB and Compute).
*   **Streaming (SSE):** Fully supported. Cloud Run handles long-lived connections natively.
*   **Timeouts:** Configurable directly on the LB (default 30s) and Cloud Run (up to 60m).

## 4. Pros & Cons

| Feature | Status | Notes |
| :--- | :--- | :--- |
| **Latency** | 🟢 **Lowest** | Essential for LLM "Time to First Token" (TTFT). |
| **SSE Support** | 🟢 **Native** | No intermediate buffering risks. |
| **Cost** | 🟢 **Lower** | Saves ~$0.00 / million reqs (Gateway pricing) + ingress/egress. |
| **Governance** | 🟡 **Decentralized** | Auth/Quota must be handled by Cloud Armor or Code logic. |
| **Complexity** | 🟢 **Low** | Standard "Serverless LB" pattern. |

## 5. Recommendation
**Highly Recommended** for REX Gemini Guard.
Since the application requires **streaming AI responses**, removing the API Gateway middleware eliminates a potential point of failure for long-lived connections and reduces TTFT (Time To First Token). Compliance is already enforced by the "Signed Image" and "WORM Ledger" design.
