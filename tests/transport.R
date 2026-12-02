assert_contract <- function(...) {
  expressions <- as.list(substitute(list(...)))[-1L]
  for (expression in expressions) {
    value <- eval(expression, envir = parent.frame())
    if (!is.logical(value) || anyNA(value) || !all(value)) {
      cli::cli_abort("Contract assertion failed: {deparse1(expression)}",
                     class = "rs_test_assertion")
    }
  }
  invisible(NULL)
}

library(reviewStudioR)
mock <- httr2::with_mocked_responses
response <- function(code = 200L, body = '{"status":"ok"}', type = "application/json")
  httr2::response(status_code = code, headers = list("content-type" = type), body = charToRaw(body))
invalid <- function(expr, class) {
  e <- tryCatch({force(expr); NULL}, error = identity)
  assert_contract(inherits(e, class))
  invisible(e)
}
client <- rs_connect("http://127.0.0.1:8020", "synthetic-transport-token")
mock(function(req) {
  assert_contract(is.null(req$headers$Authorization))
  response()
}, assert_contract(rs_health(client)$status == "ok"))
mock(function(req) response(body = "{broken"), invalid(rs_health(client), "rs_response_error"))
mock(function(req) response(type = "text/html"), invalid(rs_health(client), "rs_content_type_error"))
mock(function(req) response(302L), invalid(rs_health(client), "rs_redirect_error"))
for (pair in list(c("401", "rs_unauthenticated"), c("403", "rs_forbidden"),
                 c("409", "rs_conflict"), c("413", "rs_request_too_large"),
                 c("422", "rs_validation_error"), c("500", "rs_server_error"))) {
  mock(function(req) response(as.integer(pair[1L]), '{"detail":"private clinical excerpt"}'),
    {err <- invalid(rs_projects(client), pair[2L])
     assert_contract(!grepl("private clinical excerpt|synthetic-transport-token", conditionMessage(err)))})
}
attempts <- 0L
mock(function(req) {attempts <<- attempts + 1L; response(503L)},
     invalid(rs_health(client), "rs_server_error"))
assert_contract(attempts == 2L)
attempts <- 0L
key <- rs_request_id()
mock(function(req) {
  attempts <<- attempts + 1L
  assert_contract(identical(req$headers[["X-Review-Client"]], "1"))
  body <- jsonlite::fromJSON(rawToChar(req$body$data), simplifyVector = FALSE)
  assert_contract(identical(body$request, key), identical(body$revision, 3L),
            grepl('"data":{}', rawToChar(req$body$data), fixed = TRUE))
  response(503L)
}, {err <- invalid(rs_command(client, "0000000000000000", "baseline", revision = 3, request_id = key), "rs_server_error")
    assert_contract(err$uncertain, identical(err$request_id, key))})
assert_contract(attempts == 1L)
target <- tempfile(fileext = ".pdf")
mock(function(req) response(body = "not a PDF", type = "application/pdf"),
     invalid(rs_download_original(client, "0000000000000000", "opaque id:+&", target), "rs_response_error"))
assert_contract(!file.exists(target), !length(list.files(dirname(target), pattern = "^\\.review-download-", all.files = TRUE)))
rs_disconnect(client)
cat("Transport authentication, error classes, bounded retries, write keys, JSON objects and download cleanup passed.\n")
