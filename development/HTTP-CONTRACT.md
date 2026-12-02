# Service compatibility

The client was implemented against the Review Studio service contract, then exercised against backward-compatible service 1.0.1. The separately operated backend may be private; its source and review corpus are not distributed with this public client.

| Route | Request / response |
|---|---|
| GET /health | Public health object; no bearer credential |
| GET, POST /api/projects | Authorized directory / typed protocol creation |
| GET /api/p/{pid} | Role-filtered state, revision and latest 100 jobs |
| POST /api/p/{pid}/action/{op} | Named data object, revision, stable request ID |
| POST /api/p/{pid}/fork | Reason and optional protocol changes; no idempotency key |
| POST /api/p/{pid}/import/{format} | Raw bytes, run/rev/request_id query; 8 MiB |
| POST /api/p/{pid}/pdf | Raw PDF, report/name/rev/request_id query; 30 MiB |
| GET /api/p/{pid}/files/{asset}/index | Source parser/index pages and anchors |
| GET /api/p/{pid}/files/{asset}/page/{page} | One-based page as PNG |
| GET /api/p/{pid}/files/{asset}/original | Original PDF bytes |
| POST /api/p/{pid}/assist | Queued screen/extract task; local/cloud route |
| GET /api/p/{pid}/export | Lead-only locked internal ZIP |

All API routes require a personal bearer token. POSTs require X-Review-Client: 1. Middleware rejects excessive request bodies; domain errors normally use 422 and revision conflicts use 409. Some lead/lock failures therefore arrive as validation errors rather than 403. The client does not infer nonexistent user, chat, job-by-ID or provider-search routes.

Run installed-client acceptance against a separately provisioned disposable instance using REVIEW_TEST_URL and REVIEW_TEST_LEAD/FIRST/SECOND/OUTSIDE. The deterministic provider and worker must run. Account names are lead, first, second and outside. Invoke tools/acceptance/live.R and tools/acceptance/shiny.R with Rscript --vanilla. Keep the synthetic instance's credentials and data distinct from every real review. The private service CI checks out an explicit public package revision and runs these same scripts; public package CI needs no private service credential.
