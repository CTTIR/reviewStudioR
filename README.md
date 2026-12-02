# reviewStudioR <img src="man/figures/logo.png" align="right" width="150" alt="reviewStudioR hex: connected source documents" />

An R client and native Shiny workbench for auditable classical and recursive evidence reviews. Review Studio owns the corpus, scientific rules, account permissions and event history. R preserves typed snapshots and provides the same explicit operations to scripts and reviewers.

This is a development release. Synthetic verification demonstrates software behaviour; clinical retrieval performance, extraction accuracy and reviewer time savings require separate empirical assessment.

## Install and connect

    install.packages("reviewStudioR", repos = c(
      CTTIR = "https://cttir.r-universe.dev",
      CRAN = "https://cloud.r-project.org"
    ))

For a locally built source distribution:

    R CMD INSTALL reviewStudioR_0.0.0.9000.tar.gz

An independently operated compatible Review Studio backend is required for live work. Package loading and the offline example need no service. Create a client with your assigned personal token:

    library(reviewStudioR)
    client <- rs_connect("http://127.0.0.1:8020", Sys.getenv("REVIEW_TOKEN"))
    rs_health(client)
    rs_projects(client)

The optional native app uses the same exported client:

    reviewStudioR::run_review_studio("http://127.0.0.1:8020")
    app <- reviewStudioR::review_studio_app()  # headless app factory

Install shiny and optionally bslib for the workbench. Tokens remain session-local; backend provider credentials never enter the browser. Use HTTPS for a remote origin or an SSH loopback tunnel.

## Two questions, one provenance trail

Each report receives separate decisions about original study evidence and citation-seed eligibility. A source-only review may lead to an eligible original study without entering a primary synthesis. Multiple reports may describe one study; multiple source occurrences may describe one report.

| Workflow | Backward discovery | Shared controls |
|---|---|---|
| Classical | None or one eligible citation layer | Source runs, two role votes, retrieval, study linkage and explicit closure |
| Recursive saturation review | Recorded lists expanded in wave order from a frozen common baseline | Same controls plus frozen forward seeds, common update and graph benchmarks |

Closure distinguishes complete, documented gaps and truncation. An observed network reaching closure does not establish population-level retrieval sensitivity. Explicit computational demonstrations are labelled separately from independent human reviews.

    snapshot <- rs_example()  # Constructed offline teaching fixture
    rs_data(snapshot)
    rs_metadata(snapshot)$provenance

Live operations bind to an observed revision. A stale revision raises rs_conflict; a write timeout preserves its request ID and reports an uncertain outcome. Refresh, review changes and deliberately reconcile before resubmitting.

See the [contract](CONTRACT.md), [workflow index](development/ACTION-INDEX.md), package articles and [verification matrix](development/TEST-MATRIX.md). Source PDFs, credentials and clinical corpora are excluded from this repository.
