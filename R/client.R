.rs_vault <- new.env(parent = emptyenv())
.rs_abort <- function(message, class = "rs_validation_error", status = NULL,
                      request_id = NULL, uncertain = FALSE) {
  cli::cli_abort(message, class = c(class, "rs_error"), call = NULL,
    status = status, request_id = request_id, uncertain = uncertain)
}
.rs_text <- function(x, name, empty = FALSE) {
  if (!is.character(x) || length(x) != 1L || is.na(x) || (!empty && !nzchar(trimws(x))))
    .rs_abort(paste0(name, " must be one ", if (!empty) "nonempty " else "", "string."))
  x
}
.rs_number <- function(x, name, minimum = 0, whole = TRUE) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || !is.finite(x) ||
      x < minimum || (whole && x != floor(x)))
    .rs_abort(paste0(name, " must be one finite ", if (whole) "whole " else "", "number."))
  x
}
.rs_object <- function(x, name = "data") {
  if (!is.list(x) || (length(x) && (is.null(names(x)) || anyNA(names(x)) ||
      any(!nzchar(names(x))) || anyDuplicated(names(x)))))
    .rs_abort(paste0(name, " must be a named list with unique nonempty names."))
  if (!length(x)) names(x) <- character()
  x
}
.rs_json <- function(x) {
  inspect <- function(value) {
    if (is.numeric(value) && any(is.nan(value) | is.infinite(value)))
      .rs_abort("JSON numeric fields must be finite or explicitly missing.")
    if (is.environment(value) || is.function(value) || is.language(value) || is.raw(value))
      .rs_abort("JSON data must contain plain values, arrays or named objects.")
    if (is.list(value)) for (item in value) inspect(item)
  }
  inspect(x)
  as.character(jsonlite::toJSON(x, auto_unbox = TRUE,
    null = "null", na = "null", digits = NA, force = TRUE))
}
.rs_origin <- function(url) {
  .rs_text(url, "url")
  p <- tryCatch(httr2::url_parse(url), error = function(e) NULL)
  if (is.null(p) || !p$scheme %in% c("http", "https") || is.null(p$hostname) ||
      !nzchar(p$hostname) || length(p$username) || length(p$password) ||
      length(p$query) || length(p$fragment) ||
      (!is.null(p$path) && !p$path %in% c("", "/")))
    .rs_abort("Use an HTTP(S) origin without userinfo, path, query or fragment.")
  loopback <- p$hostname %in% c("localhost", "127.0.0.1", "::1", "[::1]")
  if (!is.null(p$port) && (!grepl("^[0-9]+$", p$port) ||
      as.numeric(p$port) < 1 || as.numeric(p$port) > 65535))
    .rs_abort("Origin port must be between 1 and 65535.")
  if (p$scheme == "http" && !loopback)
    .rs_abort("Plain HTTP is allowed only on loopback; use HTTPS or a loopback SSH tunnel.")
  sub("/+$", "", url)
}

rs_request_id <- function() paste0(as.character(openssl::rand_bytes(24L)), collapse = "")

rs_connect <- function(url = "http://127.0.0.1:8020", token, timeout = 30) {
  url <- .rs_origin(url)
  .rs_text(token, "token")
  if (grepl("[\r\n]", token)) .rs_abort("The token contains invalid characters.")
  .rs_number(timeout, "timeout", 0.1, FALSE)
  handle <- new.env(parent = emptyenv())
  handle$id <- rs_request_id()
  .rs_vault[[handle$id]] <- list(token = token, origin = url)
  reg.finalizer(handle, function(x) {
    if (exists(x$id, envir = .rs_vault, inherits = FALSE)) rm(list = x$id, envir = .rs_vault)
  }, onexit = TRUE)
  structure(list(url = url, handle = handle, timeout = timeout), class = "rs_client")
}

rs_disconnect <- function(client) {
  .rs_client(client, credential = FALSE)
  if (exists(client$handle$id, envir = .rs_vault, inherits = FALSE))
    rm(list = client$handle$id, envir = .rs_vault)
  invisible(NULL)
}
.rs_client <- function(client, credential = TRUE) {
  if (!inherits(client, "rs_client") || !is.list(client) || !is.environment(client$handle) ||
      !is.character(client$handle$id)) .rs_abort("Supply an rs_client created by rs_connect().")
  .rs_origin(client$url)
  .rs_number(client$timeout, "timeout", 0.1, FALSE)
  entry <- .rs_vault[[client$handle$id]]
  if (credential && (is.null(entry) || !identical(entry$origin, client$url)))
    .rs_abort("This client has no current credential. Reconnect with rs_connect().", "rs_unauthenticated")
  invisible(entry)
}
print.rs_client <- function(x, ...) {
  .rs_client(x, FALSE)
  cat("<rs_client> ", x$url, "\nCredential: process-local handle\n", sep = "")
  invisible(x)
}
.rs_pid <- function(pid) {
  .rs_text(pid, "pid")
  if (!grepl("^[a-f0-9]{16}$", pid)) .rs_abort("pid must be a 16-character lowercase hexadecimal project ID.")
  pid
}
.rs_segment <- function(x) {
  .rs_text(x, "path segment")
  if (x %in% c(".", "..")) .rs_abort("Relative path segments are not valid identifiers.")
  utils::URLencode(x, reserved = TRUE)
}
.rs_path <- function(pid, suffix = "") paste0("/api/p/", .rs_pid(pid), suffix)

.rs_perform_bounded <- function(req, destination = NULL) {
  limit <- if (is.null(destination)) 64 * 1024^2 else 512 * 1024^2
  resp <- httr2::req_perform_connection(req)
  on.exit(close(resp), add = TRUE)
  # Error bodies are deliberately not exposed or buffered by this client.
  if (httr2::resp_status(resp) >= 300L) return(list(response = resp, raw = raw()))
  length_header <- httr2::resp_header(resp, "content-length")
  declared <- suppressWarnings(as.numeric(length_header %||% NA_character_))
  if (!is.na(declared) && declared > limit)
    .rs_abort("Response exceeds the client byte limit.", "rs_response_too_large")
  sink <- if (is.null(destination)) rawConnection(raw(), "wb") else file(destination, "wb")
  on.exit(close(sink), add = TRUE)
  total <- 0
  consume <- function(chunk) {
    total <<- total + length(chunk)
    if (total > limit) .rs_abort("Response exceeds the client byte limit.", "rs_response_too_large")
    writeBin(chunk, sink)
  }
  if (is.raw(resp$body)) {
    # httr2 mocked responses already contain their body in memory.
    consume(resp$body)
  } else {
    while (!httr2::resp_stream_is_complete(resp)) consume(httr2::resp_stream_raw(resp, kb = 64))
  }
  list(response = resp, raw = if (is.null(destination)) rawConnectionValue(sink) else NULL)
}

.rs_transport <- function(client, path, method = "GET", body = NULL, query = list(),
                          upload = NULL, content_type = "application/json", public = FALSE,
                          destination = NULL, expected = "application/json", request_id = NULL) {
  entry <- .rs_client(client, !public)
  req <- httr2::request(paste0(client$url, path))
  req <- httr2::req_options(req, followlocation = FALSE, unrestricted_auth = FALSE,
                            connecttimeout = min(10, client$timeout))
  req <- httr2::req_timeout(req, client$timeout)
  req <- httr2::req_headers(req, Accept = expected, `User-Agent` = "reviewStudioR/0.0.0.9001")
  if (!public) req <- httr2::req_auth_bearer_token(req, entry$token)
  if (length(query)) req <- do.call(httr2::req_url_query, c(list(req), query))
  if (method == "POST") {
    req <- httr2::req_headers(req, `X-Review-Client` = "1")
    if (!is.null(upload)) req <- httr2::req_body_file(req, upload, type = content_type)
    else req <- httr2::req_body_raw(req, charToRaw(enc2utf8(.rs_json(body))), type = "application/json")
  }
  req <- httr2::req_method(req, method)
  req <- httr2::req_error(req, is_error = function(resp) FALSE)
  attempts <- if (method == "GET") 2L else 1L
  resp <- NULL
  for (attempt in seq_len(attempts)) {
    failure <- NULL
    received <- tryCatch(.rs_perform_bounded(req, destination), error = function(e) {
      if (inherits(e, "rs_response_too_large"))
        .rs_abort("Response exceeds the client byte limit.", "rs_response_too_large",
                  request_id = request_id, uncertain = method == "POST")
      failure <<- if (inherits(e, "httr2_timeout") || grepl("timed out|Timeout", conditionMessage(e)))
        "rs_timeout" else "rs_connection_error"
      NULL
    })
    resp <- if (is.null(received)) NULL else received$response
    if (!is.null(resp) && !httr2::resp_status(resp) %in% c(502L, 503L, 504L)) break
    if (attempt < attempts) Sys.sleep(0.1)
  }
  if (is.null(resp)) .rs_abort(if (method == "POST")
    "The write outcome is uncertain. Refresh and reconcile before replaying the same request ID and body."
    else "The service could not be reached within the connection/read limit.",
    failure, request_id = request_id, uncertain = method == "POST")
  status <- httr2::resp_status(resp)
  if (status >= 300L && status < 400L)
    .rs_abort("The service redirected the request. Redirects are refused; verify the configured origin.",
              "rs_redirect_error", status, request_id, method == "POST")
  if (status >= 400L) {
    class <- switch(as.character(status), `401` = "rs_unauthenticated", `403` = "rs_forbidden",
      `409` = "rs_conflict", `413` = "rs_request_too_large", `422` = "rs_validation_error",
      if (status >= 500) "rs_server_error" else "rs_http_error")
    message <- switch(as.character(status),
      `401` = "Authentication failed. Reconnect with your assigned credential.",
      `403` = "Access denied. Check project membership and account authorization.",
      `409` = "Revision changed. Refresh, review changes and explicitly resubmit.",
      `413` = "The upload/request exceeds the service limit.",
      `422` = "The service rejected this action. Check required fields, account role, revision and workflow stage.",
      "The service returned an HTTP error.")
    .rs_abort(message, class, status, request_id, method == "POST" && status >= 500)
  }
  type <- tolower(sub(";.*$", "", httr2::resp_header(resp, "content-type") %||% ""))
  if (!type %in% expected) .rs_abort("Unexpected response content type.", "rs_content_type_error", status, request_id, method == "POST")
  if (!is.null(destination)) return(list(content_type = type, bytes = file.info(destination)$size))
  raw <- received$raw
  if (length(raw) > 64 * 1024^2) .rs_abort("JSON response exceeds the 64 MiB client limit.", "rs_response_too_large")
  result <- tryCatch(jsonlite::fromJSON(rawToChar(raw), simplifyVector = FALSE), error = function(e) NULL)
  if (is.null(result) || !is.list(result) || is.null(names(result)))
    .rs_abort("The service returned malformed JSON or an unexpected top-level shape.", "rs_response_error", status, request_id, method == "POST")
  result
}
`%||%` <- function(a, b) if (is.null(a)) b else a

rs_health <- function(client) {
  x <- .rs_transport(client, "/health", public = TRUE)
  if (!identical(x$status, "ok")) .rs_abort("The service did not report healthy status.", "rs_response_error")
  x
}

rs_protocol <- function(title, mode = c("classical", "rsr"), backward = c("none", "one_pass"),
                        cutoff, narrow, broad, seed_rule, synthesis, sources, reasons,
                        members = character(), cloud = FALSE,
                        review_process = c("human_dual", "automated_demonstration")) {
  mode <- match.arg(mode)
  review_process <- match.arg(review_process)
  backward <- if (mode == "rsr") "recursive" else match.arg(backward)
  x <- list(title = title, mode = mode, backward = backward, cutoff = cutoff,
            narrow = narrow, broad = broad, seed_rule = seed_rule, synthesis = synthesis,
            sources = sources, reasons = reasons)
  for (name in names(x)) .rs_text(x[[name]], name)
  date <- suppressWarnings(as.Date(cutoff, format = "%Y-%m-%d"))
  if (is.na(date) || !identical(format(date, "%Y-%m-%d"), cutoff)) .rs_abort("cutoff must be an ISO YYYY-MM-DD date.")
  if (!is.character(members) || anyNA(members) || any(!nzchar(members)) || anyDuplicated(members))
    .rs_abort("members must be unique account names, or character().")
  if (!is.logical(cloud) || length(cloud) != 1L || is.na(cloud)) .rs_abort("cloud must be TRUE or FALSE.")
  x$members <- I(members)
  x$cloud <- cloud
  x$review_process <- review_process
  structure(x, class = "rs_protocol")
}
print.rs_protocol <- function(x, ...) {
  cat("<rs_protocol> ", x$mode, "/", x$backward, "; evidence cutoff ", x$cutoff, "\n", sep = "")
  invisible(x)
}
rs_create_project <- function(client, spec) {
  if (!inherits(spec, "rs_protocol")) .rs_abort("spec must be created with rs_protocol().")
  validated <- do.call(rs_protocol, unclass(spec))
  x <- .rs_transport(client, "/api/projects", "POST", unclass(validated))
  .rs_pid(x$id)
  x
}
rs_command <- function(client, pid, op, data = list(), revision, request_id = rs_request_id()) {
  .rs_text(op, "op")
  if (!grepl("^[a-z_]+$", op) || op %in% c("document", "suggestion")) .rs_abort("Use a supported public command or its dedicated endpoint.")
  .rs_number(revision, "revision")
  .rs_text(request_id, "request_id")
  if (nchar(request_id, type = "bytes") < 8L || nchar(request_id, type = "bytes") > 100L)
    .rs_abort("request_id must contain 8 to 100 bytes.")
  x <- .rs_transport(client, .rs_path(pid, paste0("/action/", op)), "POST",
    list(data = .rs_object(data), revision = revision, request = request_id), request_id = request_id)
  .rs_number(x$revision, "response revision")
  x
}
rs_fork <- function(client, pid, reason, changes = list()) {
  .rs_text(reason, "reason")
  x <- .rs_transport(client, .rs_path(pid, "/fork"), "POST",
                     list(reason = reason, changes = .rs_object(changes)))
  .rs_pid(x$id)
  x
}
