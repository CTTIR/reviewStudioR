library(reviewStudioR)
env <- function(name) {
  x <- Sys.getenv(paste0("REVIEW_TEST_", name))
  if (!nzchar(x)) stop("Missing required acceptance environment variable: ", name)
  x
}
lead <- rs_connect(env("URL"), env("LEAD"))
first <- rs_connect(env("URL"), env("FIRST"))
second <- rs_connect(env("URL"), env("SECOND"))
outside <- rs_connect(env("URL"), env("OUTSIDE"))
invalid <- function(expr, class = "rs_validation_error") {
  e <- tryCatch({force(expr); NULL}, error = identity)
  stopifnot(inherits(e, class))
  invisible(e)
}
pid <- rs_create_project(lead, rs_protocol(paste("Live synthetic verification", rs_request_id()),
  "classical", "none", "2026-01-01", "Fictional trials", "Fictional therapy", "No backward traversal",
  "Narrative", "Fixture", "Review|Wrong design", c("first", "second")))$id
get <- function(con = lead) rs_project_state(con, pid)
send <- function(fun, ..., con = lead) do.call(fun, c(list(con, pid), list(...), list(revision = rs_metadata(get(con))$revision)))
invalid(get(outside), "rs_forbidden")
bad <- rs_connect(env("URL"), "incorrect-synthetic-credential")
invalid(rs_projects(bad), "rs_unauthenticated"); rs_disconnect(bad)
send(rs_register_run, id = "D", source = "Fixture", platform = "Local fixture", query = "fictional", date = "2026-01-02", phase = "direct")
csv <- tempfile(fileext = ".csv")
writeLines(c("report,title,doi,abstract", "A,Synthetic original trial,10.0000/fictional,Constructed trial result", "A,Synthetic original trial,10.0000/fictional,Repeat occurrence"), csv)
send(rs_import_file, path = csv, run = "D", format = "csv")
send(rs_finish_run, run = "D", count = 2L, status = "done")
s <- rs_payload(get())$state
stopifnot(length(s$occurrences) == 2L, s$flow$unique_reports == 1L, s$flow$duplicate_records == 1L)
stale <- rs_metadata(get())$revision
send(rs_define_field, id = "n", label = "Numerical value", instruction = "Read the exact synthetic number", type = "number")
invalid(rs_define_field(lead, pid, id = "stale", label = "Stale", instruction = "Stale", type = "number", revision = stale), "rs_conflict")
pdf <- tempfile(fileext = ".pdf")
grDevices::pdf(pdf, width = 6, height = 4, title = "Synthetic evidence fixture")
graphics::plot.new(); graphics::text(.5, .5, "Synthetic numeric result: 0")
grDevices::dev.off()
asset <- send(rs_upload_pdf, path = pdf, report = "A")$asset
index <- rs_file_index(first, pid, asset)
stopifnot(length(index$pages) == 1L, length(index$pages[[1L]]$anchors) > 0L)
anchor <- index$pages[[1L]]$anchors[[1L]]
png <- tempfile(fileext = ".png"); original <- tempfile(fileext = ".pdf")
invisible(rs_download_page(first, pid, asset, 1, png))
hash <- local({con <- file(pdf, "rb"); on.exit(close(con)); unclass(as.character(openssl::sha256(con)))})
receipt <- rs_download_original(first, pid, asset, original, sha256 = hash)
stopifnot(identical(receipt$sha256, hash))
invalid(rs_download_original(first, pid, asset, original), "rs_validation_error")
screen <- rs_assist(first, pid, "screen", "A", "local")$job
done <- rs_wait_job(first, pid, screen, timeout = 120)
stopifnot(done$status == "done", is.null(done$suggestion))
vote <- list(report = "A", stage = "abstract", original = "yes", seed = "no", kind = "primary", basis = "Private first-reviewer rationale", location = "Fictional abstract")
do.call(send, c(list(rs_vote), vote, list(con = first)))
status <- rs_payload(get(second))$state$vote_status[["A:abstract"]]
stopifnot(status$n == 1L, !status$mine, is.null(status$votes))
other_vote <- modifyList(vote, list(original = "no", reason = "Wrong design", basis = "Different synthetic appraisal"))
do.call(send, c(list(rs_vote), other_vote, list(con = second)))
stopifnot(is.null(rs_payload(get())$state$decisions[["A:abstract"]]))
do.call(send, c(list(rs_adjudicate), vote, list(con = lead)))
stopifnot(length(rs_payload(get())$state$suggestions) == 1L)
send(rs_retrieve, report = "A", status = "retrieved", basis = "Original synthetic PDF uploaded", con = first)
vote$stage <- "full"; vote$location <- "Page 1"
for (con in list(first, second)) do.call(send, c(list(rs_vote), vote, list(con = con)))
send(rs_link, report = "A", study = "S1", component = "original", basis = "Fictional registration", con = first)
send(rs_resolve_link, report = "A", study = "S1", component = "original", status = "confirmed", basis = "Source identity confirmed")
send(rs_set_rights, report = "A", allow = FALSE, basis = "Local synthetic-only processing")
invalid(rs_assist(first, pid, "screen", "A", "cloud"))
send(rs_freeze_baseline)
send(rs_close, status = "complete", basis = "No outstanding work and no backward traversal")
invalid(send(rs_register_run, id = "later", source = "Fixture", platform = "x", query = "x", date = "2026-01-02", phase = "direct"))
job <- rs_assist(first, pid, "extract", "A", "local", asset, "n", "Overall synthetic value at baseline", 1, 1)$job
done <- rs_wait_job(first, pid, job, timeout = 120)
stopifnot(done$status == "done", done$suggestion$result$status == "found", !is.null(done$suggestion$anchor))
stopifnot(length(rs_payload(get())$state$results) == 0L)
row <- list(study = "S1", report = "A", component = "original", comparison = "Synthetic overall", outcome = "Fictional value", visit = "Baseline", population = "Constructed fixture", field = "n", measurement = "reported", basis = "Exact source text", value = "0", units = "count", anchors = list(list(asset = asset, page = 1, id = anchor$id, quote = anchor$text)), suggestion = job)
do.call(send, c(list(rs_save_result), row, list(con = first)))
id <- names(rs_payload(get())$state$results)[1L]
stopifnot(nrow(rs_projection(get(), "results", TRUE)) == 0L)
invalid(send(rs_verify_result, id = id, verdict = "accept", basis = "Self-verification must fail", con = first))
send(rs_verify_result, id = id, verdict = "accept", basis = "Checked original page independently", con = second)
stopifnot(rs_payload(get())$state$results[[id]]$value == 0, nrow(rs_projection(get(), "results", TRUE)) == 1L)
row$supersedes <- id; row$basis <- "Clarified source definition; same zero"
do.call(send, c(list(rs_save_result), row, list(con = first)))
fresh <- setdiff(names(rs_payload(get())$state$results), id)
send(rs_verify_result, id = fresh, verdict = "accept", basis = "Checked replacement", con = second)
stopifnot(rs_payload(get())$state$results[[id]]$state == "superseded", nrow(rs_projection(get(), "results", TRUE)) == 1L)
send(rs_save_assessment, outcome = "Fictional value", basis = "Constructed narrative appraisal", scope = "narrative", tool = "Fixture worksheet", version = "1", domain = "Source clarity", judgement = "Clear synthetic text", location = "Page 1", comparison = "Synthetic overall", result = fresh, study = "S1", con = first)
assessment <- names(rs_payload(get())$state$assessments)[1L]
send(rs_verify_assessment, id = assessment, verdict = "accept", basis = "Checked appraisal against source", con = second)
send(rs_set_membership, study = "S1", eligible = "yes", independent = "no", heldout = "no", basis = "Synthetic known-set only")
archive <- tempfile(fileext = ".zip")
invalid(rs_download_release(first, pid, archive))
stopifnot(!file.exists(archive))
invisible(rs_download_release(lead, pid, archive))
check <- rs_verify_release(archive, event_chain = TRUE)
stopifnot(check$manifest, check$event_chain)
child <- rs_fork(lead, pid, "Synthetic amendment test")$id
child_state <- rs_payload(rs_project_state(lead, child))$state
stopifnot(child_state$lineage$parent == pid, is.null(child_state$lock), length(child_state$decisions) == 0L)
stopifnot(rs_job(first, pid, "job-not-in-current-window")$status == "unknown")
unlink(c(csv, pdf, png, original, archive))
cat("Live installed-client auth, import, independent decisions, adjudication, linkage, PDF, worker, lock, verification, supersession, assessment, manifest/event chain and fork passed.\n")
