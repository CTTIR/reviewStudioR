.rs_project_columns <- list(id = character(), title = character(), mode = character(),
  revision = double(), closed = logical(), created = character())
.rs_report_columns <- list(report = character(), title = character(), doi = character(),
  pmid = character(), abstract = character(), cloud_ok = logical())
.rs_frame <- function(rows, columns) {
  out <- as.data.frame(columns, stringsAsFactors = FALSE)
  if (!length(rows)) return(out)
  if (!is.list(rows)) .rs_abort("The server returned a malformed row collection.", "rs_response_error")
  for (row in rows) {
    if (!is.list(row)) .rs_abort("The server returned a malformed row.", "rs_response_error")
    item <- lapply(names(columns), function(key) {
      value <- row[[key]]
      expected <- typeof(columns[[key]])
      if (is.null(value)) return(switch(expected, character = NA_character_, logical = NA, double = NA_real_))
      if (length(value) != 1L || (expected == "double" && !is.numeric(value)) ||
          (expected == "character" && !is.character(value)) || (expected == "logical" && !is.logical(value)))
        .rs_abort("A server projection has an unexpected column type.", "rs_response_error")
      value
    })
    names(item) <- names(columns)
    out <- rbind(out, as.data.frame(item, stringsAsFactors = FALSE))
  }
  rownames(out) <- NULL
  out
}
rs_new_result <- function(data, metadata, payload = list(), kind = c("projects", "snapshot")) {
  kind <- match.arg(kind)
  metadata <- .rs_object(metadata, "metadata")
  payload <- .rs_object(payload, "payload")
  metadata$kind <- kind
  metadata$contract_version <- "1.0.0"
  x <- structure(list(data = data, metadata = metadata, payload = payload),
    class = c(if (kind == "snapshot") "rs_snapshot" else "rs_projects", "rs_result"))
  rs_validate(x)
  x
}
rs_validate <- function(x) {
  if (!inherits(x, "rs_result") || !is.list(x) || !is.data.frame(x$data) ||
      anyDuplicated(names(x$data))) .rs_abort("Malformed review result.")
  .rs_object(x$metadata, "metadata")
  .rs_object(x$payload, "payload")
  if (!is.character(x$metadata$kind) || length(x$metadata$kind) != 1L ||
      !identical(x$metadata$contract_version, "1.0.0") ||
      !x$metadata$kind %in% c("projects", "snapshot")) .rs_abort("Invalid result metadata.")
  columns <- if (x$metadata$kind == "projects") .rs_project_columns else .rs_report_columns
  if (length(setdiff(names(columns), names(x$data)))) .rs_abort("Required projection columns are missing.")
  for (key in names(columns)) {
    expected <- typeof(columns[[key]])
    if (expected == "double" && !is.numeric(x$data[[key]]) ||
        expected != "double" && typeof(x$data[[key]]) != expected) .rs_abort("Invalid projection column type.")
  }
  id <- x$data[[names(columns)[1L]]]
  if (anyNA(id) || any(!nzchar(id)) || anyDuplicated(id)) .rs_abort("Projection row IDs must be unique and nonempty.")
  if (x$metadata$kind == "snapshot") {
    .rs_number(x$metadata$revision, "snapshot revision")
    if (!inherits(x, "rs_snapshot")) .rs_abort("Snapshot class is missing.")
    if (!identical(x$metadata$revision, x$payload$revision) || !is.list(x$payload$state) ||
        !is.list(x$payload$jobs)) .rs_abort("Snapshot metadata and payload disagree.")
  }
  invisible(x)
}
rs_data <- function(x) { rs_validate(x); x$data }
rs_metadata <- function(x) { rs_validate(x); x$metadata }
rs_payload <- function(x) { rs_validate(x); x$payload }
print.rs_result <- function(x, ...) {
  rs_validate(x)
  cat("<", class(x)[1L], "> ", nrow(x$data), " ",
      if (x$metadata$kind == "projects") "projects" else "reports", sep = "")
  if (!is.null(x$metadata$revision)) cat("; revision ", x$metadata$revision, sep = "")
  cat("\n")
  invisible(x)
}
rs_projects <- function(client) {
  x <- .rs_transport(client, "/api/projects")
  if (!is.list(x$projects) || !is.character(x$user) || length(x$user) != 1L ||
      !is.logical(x$lead) || length(x$lead) != 1L) .rs_abort("Malformed project directory.", "rs_response_error")
  rs_new_result(.rs_frame(x$projects, .rs_project_columns),
    list(user = x$user, lead = x$lead, origin = client$url, fetched_at = format(Sys.time(), tz = "UTC", usetz = TRUE)), x, "projects")
}
rs_project_state <- function(client, pid) {
  x <- .rs_transport(client, .rs_path(pid))
  .rs_number(x$revision, "server revision")
  if (!is.list(x$state) || !is.list(x$state$reports) || !is.list(x$jobs))
    .rs_abort("Malformed project state.", "rs_response_error")
  rows <- lapply(names(x$state$reports), function(id) c(list(report = id), x$state$reports[[id]]))
  rs_new_result(.rs_frame(rows, .rs_report_columns), list(project_id = pid,
    revision = x$revision, mode = x$state$mode, closure = x$state$lock$status %||% "open",
    origin = client$url, fetched_at = format(Sys.time(), tz = "UTC", usetz = TRUE)), x, "snapshot")
}
rs_projection <- function(x, collection = c("occurrences", "runs", "obligations", "links", "results", "assessments", "jobs", "suggestions"),
                          verified_only = FALSE) {
  rs_validate(x)
  if (!inherits(x, "rs_snapshot")) .rs_abort("A project snapshot is required.")
  collection <- match.arg(collection)
  rows <- if (collection == "jobs") x$payload$jobs else x$payload$state[[collection]]
  if (is.null(rows)) return(data.frame(id = character(), stringsAsFactors = FALSE))
  if (!is.list(rows)) .rs_abort("Expected a list collection.", "rs_response_error")
  if (verified_only) {
    if (!collection %in% c("results", "assessments")) .rs_abort("verified_only applies to results or assessments.")
    rows <- Filter(function(v) identical(v$state, "accepted"), rows)
  }
  if (!length(rows)) return(data.frame(id = character(), stringsAsFactors = FALSE))
  ids <- names(rows) %||% as.character(seq_along(rows))
  keys <- unique(c("id", unlist(lapply(rows, names), use.names = FALSE)))
  out <- lapply(seq_along(rows), function(i) {
    row <- rows[[i]]
    if (is.null(row$id)) row$id <- ids[i]
    lapply(stats::setNames(keys, keys), function(k) {
      value <- row[[k]]
      if (is.null(value)) return(NA_character_)
      if (is.list(value) || length(value) != 1L) return(.rs_json(value))
      as.character(value)
    })
  })
  do.call(rbind, lapply(out, as.data.frame, stringsAsFactors = FALSE))
}
