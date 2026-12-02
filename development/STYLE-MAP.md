# CTTIR style and compatibility map

The service contract, acceptance scenarios and reference packages were inspected before implementation.

| Decision | Reference inspected | Application |
|---|---|---|
| Plain S3 data/metadata/payload values | infercalcR CONTRACT.md and R/result-contract.R at 2adf4ba0f15ec8ad74e31a3eeacb0c6fb611ffa3 | Review-specific classes and revisions, no statistical-engine dependency |
| Installed base-R tests | infercalcR tests/contract.R and DESCRIPTION at same revision | Pure offline contract/transport tests and separate opt-in HTTP/browser lanes |
| Prefixes, typed errors, visible Shiny source | CTTIR .github CONTRIBUTING.md; qviewparsR R/read_qview_template.R and DESCRIPTION | rs_ verbs, cli::cli_abort, all workbench source in R/ |
| Required launcher names | Supplied acceptance contract; shinylaunchR src/main/r-scripts.ts at c134a4e6e5c8e44860662e329aee7ec0ff748939 | review_studio_app returns shiny.appobj; run_review_studio is interactive entry. These two explicit names are compatibility exceptions to the prefix rule |
| Documentation theme | themakR DESCRIPTION and template at 268576825d2f2503d6335f5a85553657458f2869 | themakR pkgdown template, system fonts and blue interactive accent |
| CTTIR v5 identity | infercalcR tools/branding/R and design_tokens.csv at 2adf4ba0f15ec8ad74e31a3eeacb0c6fb611ffa3 | Shared renderer/tokens; new connected-document motif in evidence family |
| Shared checks | CTTIR .github CONTRIBUTING.md and shared workflows | Reusable check, coverage and lint; separate Pages workflow because no shared documentation entry exists |
| Authorship | Effective local user identity, verified by coordinating repository owner | R. Heller with configured account contact; no copied contributor list, funding or DOI |

Backend-owned scientific rules are never reimplemented in the R package. HTTP introduces explicit transport dependencies (cli, httr2, jsonlite, openssl), safe client handles and typed network failures. Shiny and documentation dependencies remain optional. All returned private server fields stay in the lossless payload; only documented projections are normalized.
