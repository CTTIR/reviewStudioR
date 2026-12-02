# Verification matrix

The development client was installed from its built source distribution and tested against service 1.0.1. All live records and evidence used here are explicitly constructed software fixtures. These checks do not establish clinical retrieval or extraction performance.

| Lane | Observed result | Evidence |
|---|---|---|
| Source distribution | R 4.6.1, Linux; R CMD build and R CMD check --no-manual; 0 errors, 0 warnings, 0 notes | verification/R-CMD-check.log |
| Installed offline contract | Typed and empty snapshots, lossless JSON shapes, opaque credentials, URL and field validation, request IDs | verification/core-log.txt; tests/core.R |
| Transport failures | No token on health, sanitized typed failures, bounded GET retry, no automatic write replay, stable write ID, atomic download cleanup | verification/transport-log.txt; tests/transport.R |
| Independent HTTP contract | Supplied acceptance executed unchanged against the real service | verification/contract-log.txt; tools/acceptance/kit-contract.R |
| Independent RSR graph | Supplied classical and recursive replay executed unchanged; 1 versus 2 eligible studies | verification/rsr-log.txt; tools/acceptance/kit-rsr.R |
| Installed live client | Auth, role masking, dual decisions, adjudication, linkage, raw CSV/PDF, actual queued worker, revision conflict, lock, zero-valued result, independent verification, supersession, assessment, manifest/event chain, fork | verification/live-log.txt; tools/acceptance/live.R |
| Installed native Shiny | Two isolated browser sessions; masked first vote, second vote, stale-revision refusal and refresh recovery, native RSR inspection, token clearing and disconnect cleanup | verification/shiny-log.txt; tools/acceptance/shiny.R |
| Documentation | pkgdown site built successfully with themakR; three executable offline articles and API documentation | _pkgdown.yml; vignettes/ |
| Branding | Shared CTTIR v5 renderer and evidence-family palette; original connected-document motif | tools/branding/; man/figures/ |

## Workbench coverage

| Module | Operations represented | Exercised browser behaviour |
|---|---|---|
| Protocol | Create, select, fork; display frozen protocol/process | Authentication, project selection and context invalidation |
| Search | Source registration, import, run closure, duplicate merge/split/correction | Backing API exercised in live and graph lanes |
| Screening | Separate original/seed roles, retrieval, adjudication, linkage | Native dual vote and stale-revision retrieval recovery |
| Discovery | Forward/baseline freezing, edges, obligations, gaps, wave clock, closure | Native obligation inspection; graph semantics in independent replay |
| Evidence | PDF upload, page and anchor inspection, local/cloud rights and proposals | File/anchor/worker/rights APIs in live lane |
| Synthesis | Fields, anchored results, verification, assessments, benchmark membership | API zero, self-verification refusal, supersession and assessment checks |
| Reporting | Flow/benchmark tables and locked release ZIP | API lead restriction, manifest/event chain verification |

Schema-driven forms share the same exported action validation; the browser lane exercises representative stateful workflows rather than claiming every field was manually reviewed. Browser screenshots are optional: Chromium CDP capture timed out on the validation host, while DOM interactions and all mandatory assertions passed. Hosted CI, macOS/Windows checks, empirical model performance and a production security assessment are separate from these local receipts.

## Reproduction

Run R CMD build and R CMD check on the resulting tarball, then install that tarball. For disposable HTTP acceptance, provide REVIEW_TEST_URL and REVIEW_TEST_LEAD, REVIEW_TEST_FIRST, REVIEW_TEST_SECOND, REVIEW_TEST_OUTSIDE. The service must provide named accounts lead, first, second, outside, and its deterministic provider plus worker. Invoke tools/acceptance/kit-contract.R, kit-rsr.R, live.R and shiny.R with Rscript --vanilla. Browser checks additionally need shinytest2, chromote and Chromium. Never direct acceptance scripts at a real review service: they create synthetic projects and events.

Public reusable CI checks offline package behaviour without private credentials. Service integration CI checks out an explicit public package revision and provisions a separate disposable backend.

The initial hosted offline assertion coverage was 24.94%; the public regression floor is 24%. This excludes live service and browser assertions, which run in the separate service integration job. Shared house lint is a blocking gate. Test assertion failures use a dedicated condition class.
