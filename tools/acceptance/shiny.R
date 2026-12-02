library(reviewStudioR)
if (!requireNamespace("shinytest2", quietly = TRUE) || !requireNamespace("chromote", quietly = TRUE))
  stop("Shiny acceptance requires shinytest2, chromote and a working Chromium browser.")
Sys.setenv(NOT_CRAN = "true", SHINYTEST2_APP_DRIVER_TEST_ON_CRAN = "true")
env <- function(name) {
  value <- Sys.getenv(paste0("REVIEW_TEST_", name))
  if (!nzchar(value)) stop("Missing required REVIEW_TEST_ variable: ", name)
  value
}
lead <- rs_connect(env("URL"), env("LEAD"))
first <- rs_connect(env("URL"), env("FIRST"))
second <- rs_connect(env("URL"), env("SECOND"))
pid <- rs_create_project(lead, rs_protocol(paste("Synthetic RSR", substr(rs_request_id(), 1, 8)),
  "rsr", cutoff = "2026-01-01", narrow = "Fictional trials", broad = "Fictional therapy",
  seed_rule = "Inspect eligible sources", synthesis = "Narrative", sources = "Direct\nForward\nUpdate",
  reasons = "Review|Wrong design", members = c("first", "second"),
  review_process = "automated_demonstration"))$id
state <- function(con = lead) rs_project_state(con, pid)
send <- function(fun, ..., con = lead) do.call(fun, c(list(con, pid), list(...), list(revision = rs_metadata(state(con))$revision)))
invisible(send(rs_register_run, id = "D", source = "Direct", platform = "Fixture", query = "fictional", date = "2026-01-02", phase = "direct"))
invisible(send(rs_import_records, run = "D", rows = list(list(report = "A", title = "Synthetic browser trial", abstract = "Constructed record"))))
invisible(send(rs_finish_run, run = "D", count = 1L, status = "done"))
app_dir <- tempfile("shiny-acceptance-")
dir.create(app_dir)
writeLines("reviewStudioR::review_studio_app(Sys.getenv('REVIEW_TEST_URL'))", file.path(app_dir, "app.R"))
apps <- list()
cleanup <- function() {
  for (app in apps) try(app$stop(), silent = TRUE)
  unlink(app_dir, recursive = TRUE)
}
tryCatch({
  for (who in c("FIRST", "SECOND")) {
    app <- shinytest2::AppDriver$new(app_dir, name = tolower(who), load_timeout = 60000,
      timeout = 30000, width = 1280, height = 1000, check_names = FALSE)
    apps[[who]] <- app
    app$set_inputs(server_url = env("URL"), token = env(who))
    app$click("connect")
    app$set_inputs(project = pid)
    app$click(selector = "a[data-value='screening']")
    app$wait_for_value(output = "reports")
    app$wait_for_js("!!document.getElementById('screening-f_report')")
    stopifnot(!nzchar(app$get_value(input = "token")))
  }
  a <- apps$FIRST; b <- apps$SECOND
  a$set_inputs("screening-action" = "vote", wait_ = FALSE)
  a$set_inputs("screening-f_report" = "A", "screening-f_stage" = "abstract",
    "screening-f_original" = "yes", "screening-f_seed" = "yes", "screening-f_kind" = "primary",
    "screening-f_basis" = "Private browser reviewer A", "screening-f_location" = "Fictional abstract")
  a$click("screening-submit")
  votes <- rs_payload(state(second))$state$vote_status[["A:abstract"]]
  stopifnot(votes$n == 1L, !votes$mine, is.null(votes$votes))
  b$click("refresh")
  masked <- paste(b$get_value(output = "vote_status"), collapse = "")
  stopifnot(grepl("Masked until independent", masked), !grepl("Private browser reviewer A", masked))
  b$set_inputs("screening-action" = "vote", wait_ = FALSE)
  b$set_inputs("screening-f_report" = "A", "screening-f_stage" = "abstract",
    "screening-f_original" = "yes", "screening-f_seed" = "yes", "screening-f_kind" = "primary",
    "screening-f_basis" = "Independent browser reviewer B", "screening-f_location" = "Fictional abstract")
  b$click("screening-submit")
  stopifnot(rs_payload(state())$state$decisions[["A:abstract"]]$original == "yes")
  a$click("refresh")
  a$set_inputs("screening-action" = "retrieve")
  a$set_inputs("screening-f_report" = "A", "screening-f_status" = "retrieved",
               "screening-f_basis" = "Synthetic external source card")
  invisible(send(rs_define_field, id = "f", label = "Fixture", instruction = "Read fixture", type = "text"))
  a$click("screening-submit")
  stopifnot(grepl("Revision changed", a$get_value(output = "status_text")))
  a$click("refresh")
  a$click("screening-submit")
  stopifnot(rs_payload(state())$state$retrieval$A$status == "retrieved")
  vote <- list(report = "A", stage = "full", original = "yes", seed = "yes", kind = "primary",
               basis = "Synthetic source card", location = "Card 1")
  for (con in list(first, second)) invisible(do.call(send, c(list(rs_vote), vote, list(con = con))))
  invisible(send(rs_link, report = "A", study = "S1", component = "original", basis = "Synthetic registration", con = first))
  invisible(send(rs_resolve_link, report = "A", study = "S1", component = "original", basis = "Identity checked", status = "confirmed"))
  invisible(send(rs_freeze_forward))
  invisible(send(rs_register_run, id = "F", source = "Forward", platform = "Fixture", query = "A", date = "2026-01-02", phase = "forward", seeds = "A"))
  invisible(send(rs_finish_run, run = "F", count = 0, status = "done"))
  invisible(send(rs_register_run, id = "U", source = "Update", platform = "Fixture", query = "fictional", date = "2026-01-02", phase = "update"))
  invisible(send(rs_finish_run, run = "U", count = 0, status = "done"))
  invisible(send(rs_freeze_baseline))
  a$click("refresh")
  a$click(selector = "a[data-value='discovery']")
  a$wait_for_value(output = "obligations")
  stopifnot(grepl("Bibliography", paste(a$get_value(output = "obligations"), collapse = "")))
  a$set_inputs("discovery-action" = "inspect", wait_ = FALSE)
  a$wait_for_js("!!document.getElementById('discovery-f_task')")
  a$wait_for_idle()
  a$set_inputs("discovery-f_task" = "A|Bibliography", "discovery-f_status" = "confirmed_empty",
               "discovery-f_basis" = "Inspected entire synthetic bibliography")
  a$click("discovery-submit")
  stopifnot(rs_payload(state())$state$obligations[["A|Bibliography"]]$status == "confirmed_empty")
  screenshot <- Sys.getenv("REVIEW_TEST_SCREENSHOT")
  if (nzchar(screenshot)) {
    a$run_js("window.scrollTo(0,0)")
    tryCatch({
      shot <- a$get_chromote_session()$Page$captureScreenshot(format = "png", captureBeyondViewport = FALSE)
      writeBin(jsonlite::base64_dec(shot$data), screenshot)
    }, error = function(e) warning("Optional browser screenshot capture was unavailable.", call. = FALSE))
  }
  a$click("disconnect")
  stopifnot(grepl("Not connected", a$get_value(output = "identity")),
            grepl("No project", a$get_value(output = "context")))
  cat("Installed Shiny browser verification passed: two isolated users, masked first vote, independent second vote, stale-revision refusal and recovery, RSR obligation inspection and disconnect cleanup.\n")
}, finally = cleanup())
