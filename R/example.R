rs_example <- function() {
  payload <- list(revision = 8L, state = list(title = "Fictional gait-review demonstration",
    mode = "rsr", backward = "recursive", cutoff = "2021-12-31", reports = list(
      A1 = list(title = "Fictional trial A", doi = "", pmid = "", abstract = "Constructed teaching example", cloud_ok = FALSE),
      R = list(title = "Fictional source review", doi = "", pmid = "", abstract = "Constructed review-only seed", cloud_ok = FALSE)),
    flow = list(records_identified = 2L, unique_reports = 2L, original_reports = 1L,
      seed_only = 1L, included_studies = 1L), lock = NULL, suggestions = list()), jobs = list())
  rows <- lapply(names(payload$state$reports), function(id) c(list(report = id), payload$state$reports[[id]]))
  rs_new_result(.rs_frame(rows, .rs_report_columns), list(project_id = "0000000000000000",
    revision = 8L, mode = "rsr", closure = "open", provenance = "Constructed offline fixture; no empirical review was run."), payload, "snapshot")
}
