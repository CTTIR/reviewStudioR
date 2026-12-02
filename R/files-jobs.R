.rs_upload <- function(client, pid, path, suffix, query, revision, request_id, cap, type) {
  .rs_text(path, "path")
  if (!file.exists(path) || dir.exists(path)) .rs_abort("Upload path must name an existing file.")
  size <- file.info(path)$size
  if (is.na(size) || size <= 0 || size > cap) .rs_abort("Upload size is outside the permitted limit.", "rs_request_too_large")
  .rs_number(revision, "revision")
  .rs_text(request_id, "request_id")
  if (nchar(request_id, type = "bytes") < 8 || nchar(request_id, type = "bytes") > 100)
    .rs_abort("request_id must contain 8 to 100 bytes.")
  .rs_transport(client, .rs_path(pid, suffix), "POST", query = c(query,
    list(rev = revision, request_id = request_id)), upload = path, content_type = type,
    request_id = request_id)
}
rs_import_file <- function(client, pid, path, run, format = c("csv", "ris", "nbib", "bib"),
                           revision, request_id = rs_request_id()) {
  format <- match.arg(format)
  .rs_text(run, "run")
  .rs_upload(client, pid, path, paste0("/import/", format), list(run = run), revision,
    request_id, 8 * 1024^2, "text/plain; charset=utf-8")
}
rs_upload_pdf <- function(client, pid, path, report, name = basename(path), revision,
                          request_id = rs_request_id()) {
  .rs_text(report, "report"); .rs_text(name, "name")
  if (!file.exists(path)) .rs_abort("PDF file does not exist.")
  con <- file(path, "rb"); on.exit(close(con), add = TRUE)
  if (!identical(readBin(con, "raw", 5), charToRaw("%PDF-"))) .rs_abort("The file does not begin with a PDF signature.")
  .rs_upload(client, pid, path, "/pdf", list(report = report, name = name), revision,
    request_id, 30 * 1024^2, "application/pdf")
}
rs_file_index <- function(client, pid, asset) {
  x <- .rs_transport(client, .rs_path(pid, paste0("/files/", .rs_segment(asset), "/index")))
  if (!is.list(x$pages) || !length(x$pages)) .rs_abort("Malformed document index.", "rs_response_error")
  x
}
.rs_download <- function(client, pid, suffix, path, overwrite, type, signature, sha256 = NULL) {
  .rs_text(path, "path")
  if (!is.logical(overwrite) || length(overwrite) != 1L || is.na(overwrite)) .rs_abort("overwrite must be TRUE or FALSE.")
  if (!dir.exists(dirname(path)) || dir.exists(path)) .rs_abort("Destination directory must exist and path must be a file.")
  if (file.exists(path) && !overwrite) .rs_abort("Destination exists; explicitly set overwrite = TRUE to replace it.")
  stage <- tempfile(".review-download-", tmpdir = dirname(path))
  on.exit(unlink(stage), add = TRUE)
  meta <- .rs_transport(client, .rs_path(pid, suffix), destination = stage, expected = type)
  if (!file.exists(stage) || is.na(meta$bytes)) .rs_abort("The completed download file is unavailable.", "rs_file_error")
  if (meta$bytes > 512 * 1024^2) .rs_abort("Download exceeds the 512 MiB client limit.", "rs_response_too_large")
  con <- file(stage, "rb")
  prefix <- readBin(con, "raw", length(signature)); close(con)
  if (!identical(prefix, signature)) .rs_abort("Downloaded bytes have an invalid file signature.", "rs_response_error")
  con <- file(stage, "rb"); hash <- unclass(as.character(openssl::sha256(con))); close(con)
  if (!is.null(sha256) && !identical(tolower(.rs_text(sha256, "sha256")), hash))
    .rs_abort("Downloaded bytes do not match the expected SHA-256.", "rs_integrity_error")
  installed <- if (overwrite) file.rename(stage, path) else suppressWarnings(file.link(stage, path))
  if (!installed) .rs_abort("Could not atomically install the completed download without violating the overwrite policy.", "rs_file_error")
  structure(c(list(path = normalizePath(path), sha256 = hash), meta), class = "rs_download")
}
rs_download_page <- function(client, pid, asset, page, path, overwrite = FALSE) {
  .rs_number(page, "page", 1)
  .rs_download(client, pid, paste0("/files/", .rs_segment(asset), "/page/", page), path,
    overwrite, "image/png", as.raw(c(137, 80, 78, 71, 13, 10, 26, 10)))
}
rs_download_original <- function(client, pid, asset, path, overwrite = FALSE, sha256 = NULL) {
  .rs_download(client, pid, paste0("/files/", .rs_segment(asset), "/original"), path,
    overwrite, "application/pdf", charToRaw("%PDF-"), sha256)
}
rs_download_release <- function(client, pid, path, overwrite = FALSE) {
  .rs_download(client, pid, "/export", path, overwrite, "application/zip", as.raw(c(80, 75, 3, 4)))
}
rs_assist <- function(client, pid, task = c("screen", "extract"), report,
                      route = c("local", "cloud"), asset = NULL, field = NULL,
                      target = NULL, start = NULL, end = start) {
  task <- match.arg(task); route <- match.arg(route)
  data <- list(task = task, route = route, report = .rs_text(report, "report"))
  if (task == "extract") {
    for (n in c("asset", "field", "target")) data[[n]] <- .rs_text(get(n), n)
    .rs_number(start, "start", 1); .rs_number(end, "end", start)
    data$start <- start; data$end <- end
  }
  x <- .rs_transport(client, .rs_path(pid, "/assist"), "POST", data)
  .rs_text(x$job, "job")
  x
}
rs_job <- function(client, pid, job) {
  .rs_text(job, "job")
  x <- rs_payload(rs_project_state(client, pid))
  matches <- Filter(function(j) identical(j$id, job), x$jobs)
  if (!length(matches)) return(list(id = job, status = "unknown", suggestion = NULL))
  result <- matches[[1L]]
  if (!result$status %in% c("queued", "running", "done", "failed")) .rs_abort("Unknown server job status.", "rs_response_error")
  result$detail <- NULL
  visible <- Filter(function(s) identical(s$id, job), x$state$suggestions)
  result$suggestion <- if (length(visible)) visible[[1L]] else NULL
  result
}
rs_wait_job <- function(client, pid, job, timeout = 120, interval = 0.5) {
  .rs_number(timeout, "timeout", 0.01, FALSE); .rs_number(interval, "interval", 0.01, FALSE)
  deadline <- Sys.time() + timeout
  repeat {
    remaining <- as.numeric(difftime(deadline, Sys.time(), units = "secs"))
    if (remaining <= 0) .rs_abort("Polling deadline reached. The server job may still be running; refresh its status.",
                                "rs_timeout", request_id = job)
    bounded <- client
    bounded$timeout <- max(0.1, min(client$timeout, remaining / 2))
    x <- rs_job(bounded, pid, job)
    if (x$status %in% c("done", "failed", "unknown")) return(x)
    remaining <- as.numeric(difftime(deadline, Sys.time(), units = "secs"))
    if (remaining <= 0) .rs_abort("Polling deadline reached. The server job may still be running; refresh its status.",
                                "rs_timeout", request_id = job)
    Sys.sleep(min(interval, remaining))
  }
}
rs_verify_release <- function(path, event_chain = FALSE, python = Sys.which("python3")) {
  .rs_text(path, "path")
  if (!is.logical(event_chain) || length(event_chain) != 1L || is.na(event_chain))
    .rs_abort("event_chain must be TRUE or FALSE.")
  if (!file.exists(path) || dir.exists(path) || is.na(file.info(path)$size) || file.info(path)$size > 512 * 1024^2)
    .rs_abort("Archive is unavailable or exceeds the 512 MiB limit.", "rs_integrity_error")
  entries <- tryCatch(utils::unzip(path, list = TRUE), error = function(e) NULL)
  if (is.null(entries) || !nrow(entries)) .rs_abort("Not a readable review ZIP.", "rs_integrity_error")
  names <- entries$Name
  bad <- grepl("(^/|:|\\\\|(^|/)\\.\\.(/|$))", names) | !nzchar(names)
  if (nrow(entries) > 1000L || any(bad) || anyDuplicated(names) || sum(entries$Length) > 512 * 1024^2)
    .rs_abort("Unsafe, duplicated or oversized archive members.", "rs_integrity_error")
  read_member <- function(name) {
    con <- unz(path, name, "rb"); on.exit(close(con))
    readBin(con, "raw", n = entries$Length[match(name, entries$Name)])
  }
  if (!"manifest.json" %in% names) .rs_abort("Missing release manifest.", "rs_integrity_error")
  manifest <- tryCatch(jsonlite::fromJSON(rawToChar(read_member("manifest.json")), simplifyVector = FALSE),
                       error = function(e) NULL)
  if (!is.list(manifest) || anyDuplicated(names(manifest)) || !is.list(manifest$files) || is.null(names(manifest$files)) ||
      anyDuplicated(names(manifest$files)) || !all(c("audit.jsonl", "corpus.json") %in% names(manifest$files)) ||
      !setequal(names, c(names(manifest$files), "manifest.json")))
    .rs_abort("Release members and manifest disagree.", "rs_integrity_error")
  if (!is.numeric(manifest$revision) || length(manifest$revision) != 1L ||
      !is.finite(manifest$revision) || manifest$revision < 1 || manifest$revision != floor(manifest$revision) ||
      !is.character(manifest$event_head) || length(manifest$event_head) != 1L ||
      !grepl("^[a-f0-9]{64}$", manifest$event_head) ||
      !all(vapply(manifest$files, function(x) is.character(x) && length(x) == 1L &&
        !is.na(x) && grepl("^[a-f0-9]{64}$", x), logical(1))))
    .rs_abort("Malformed release manifest metadata.", "rs_integrity_error")
  for (name in names(manifest$files)) if (!identical(unclass(as.character(openssl::sha256(read_member(name)))), manifest$files[[name]]))
    .rs_abort("Release member digest mismatch.", "rs_integrity_error")
  if (event_chain) {
    if (!nzchar(python)) .rs_abort("Install Python 3 to verify the canonical event chain.", "rs_dependency_error")
    script <- system.file("python", "verify_release.py", package = "reviewStudioR", mustWork = TRUE)
    result <- suppressWarnings(system2(python, c(shQuote(script), shQuote(normalizePath(path))), stdout = TRUE, stderr = TRUE))
    if (!is.null(attr(result, "status"))) .rs_abort("Canonical event chain verification failed.", "rs_integrity_error")
  }
  list(manifest = TRUE, event_chain = isTRUE(event_chain), revision = manifest$revision,
       event_head = manifest$event_head, files = length(manifest$files))
}
