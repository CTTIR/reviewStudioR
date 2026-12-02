# This executable is supplied by the kit and tests the installed package against real HTTP.
library(reviewStudioR)
url <- Sys.getenv("REVIEW_TEST_URL")
client <- function(who) {
  token <- Sys.getenv(paste0("REVIEW_TEST_", who))
  stopifnot(nzchar(token))
  rs_connect(url = url, token = token)
}
lead <- client("LEAD")
first <- client("FIRST")
second <- client("SECOND")
outside <- client("OUTSIDE")
stopifnot(inherits(lead, "rs_client"), isTRUE(rs_health(lead)$status == "ok"))
stopifnot(is.data.frame(rs_data(rs_projects(lead))))
spec <- rs_protocol(title = "R acceptance / classical", mode = "classical", backward = "none",
  cutoff = "2026-01-01", narrow = "Trials of a fictional therapy", broad = "Therapy",
  seed_rule = "Direct sources only", synthesis = "Narrative synthesis", sources = "Demo DB",
  reasons = "Wrong design|Review", members = c("first", "second"), cloud = FALSE)
pid <- rs_create_project(lead, spec)$id
state <- function(con = lead) rs_project_state(con, pid)
revision <- function(con = lead) rs_metadata(state(con))$revision
reject <- function(expr, class) {
  err <- tryCatch({force(expr); NULL}, error = identity)
  stopifnot(inherits(err, class))
}
reject(state(outside), "rs_forbidden")
stopifnot(is.data.frame(rs_data(state())), inherits(state(), "rs_snapshot"))
call <- function(con, op, data, rev = revision(con), key = rs_request_id()) {
  rs_command(con, pid, op, data, revision = rev, request_id = key)
}
rev0 <- revision()
key <- rs_request_id()
spec_run <- list(id = "D1", source = "Demo DB", platform = "Fixture", query = "therapy", phase = "direct", date = "2026-01-02")
ok <- call(lead, "run", spec_run, rev0, key)
again <- call(lead, "run", spec_run, rev0, key)
stopifnot(isTRUE(ok$revision == rev0 + 1), isTRUE(ok$revision == again$revision))
reject(call(lead, "run", modifyList(spec_run, list(id = "D2")), rev0, rs_request_id()), "rs_conflict")
call(lead, "import", list(run = "D1", rows = list(list(report = "A", title = "Synthetic trial", abstract = "Pilot trial"))))
call(lead, "finish_run", list(run = "D1", count = 1L, status = "done"))
vote <- list(report = "A", stage = "abstract", original = "yes", seed = "no", kind = "primary", reason = "", basis = "Trial", location = "Title")
call(first, "vote", vote)
one <- rs_payload(state(second))$state$vote_status[["A:abstract"]]
stopifnot(isTRUE(one$n == 1), isTRUE(!one$mine), is.null(one$votes))
reject(call(first, "vote", vote), "rs_validation_error")
call(second, "vote", vote)
two <- rs_payload(state(lead))$state
stopifnot(isTRUE(two$flow$abstract_decisions == 1), isTRUE(two$flow$included_studies == 0))
stopifnot(!any(grepl(Sys.getenv("REVIEW_TEST_LEAD"), capture.output(print(lead)), fixed = TRUE)))
cat("Independent installed-package HTTP contract passed.\n")
