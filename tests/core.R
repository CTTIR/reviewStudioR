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
invalid <- function(expr, class = "rs_validation_error") {
  error <- tryCatch({force(expr); NULL}, error = identity)
  assert_contract(inherits(error, class))
}
assert_contract(!"shiny" %in% loadedNamespaces())
x <- rs_example()
before <- serialize(x, NULL)
assert_contract(inherits(x, "rs_snapshot"), nrow(rs_data(x)) == 2,
  identical(rs_metadata(x)$revision, 8L), is.list(rs_payload(x)$state),
  identical(before, serialize(x, NULL)))
copy <- rs_data(x); copy$title[1] <- "Changed copy"
assert_contract(!identical(copy$title, rs_data(x)$title))
empty <- rs_new_result(data.frame(id = character(), title = character(), mode = character(),
  revision = double(), closed = logical(), created = character()), list(user = "fixture"), list(), "projects")
assert_contract(nrow(rs_data(empty)) == 0L, identical(rs_data(empty)$revision, double()))
bad <- x; bad$metadata$revision <- 99L; invalid(rs_validate(bad))
bad <- x; bad$data$report <- c("same", "same"); invalid(rs_validate(bad))
bad <- x; bad$data$cloud_ok <- c("false", "false"); invalid(rs_validate(bad))
secret <- "synthetic-token-never-store-12345"
client <- rs_connect("http://127.0.0.1:8020", secret)
assert_contract(!any(grepl(secret, capture.output(str(client)), fixed = TRUE)),
  !any(grepl(secret, capture.output(print(client)), fixed = TRUE)),
  !grepl(secret, rawToChar(serialize(client, NULL, ascii = TRUE)), fixed = TRUE))
other <- rs_connect("https://example.org", "other-secret")
rs_disconnect(client)
invalid(rs_projects(client), "rs_unauthenticated")
assert_contract(inherits(other, "rs_client")); rs_disconnect(other)
for (url in c("http://example.org", "https://user:pass@example.org", "https://example.org?q=x",
  "https://example.org/#x", "https://example.org/path", "file:///tmp/x")) invalid(rs_connect(url, secret))
invalid(rs_connect("https://example.org", "bad\nheader"))
ids <- replicate(1000L, rs_request_id())
assert_contract(!anyDuplicated(ids), all(nchar(ids) >= 32L))
spec <- rs_protocol("UTF-8: Prüfung", "rsr", cutoff = "2026-01-01", narrow = "Clinical eligibility",
  broad = "Discovery", seed_rule = "Review seeds", synthesis = "Narrative", sources = "A\nB",
  reasons = "Wrong design|Review", members = "0001")
assert_contract(spec$backward == "recursive", identical(unclass(spec$members), "0001"))
invalid(rs_protocol("x", cutoff = "2026-02-31", narrow = "n", broad = "b", seed_rule = "s",
  synthesis = "s", sources = "s", reasons = "r"))
json <- getFromNamespace(".rs_json", "reviewStudioR")
object <- getFromNamespace(".rs_object", "reviewStudioR")
assert_contract(identical(json(object(list())), "{}"), grepl('"members":\\["0001"\\]', json(unclass(spec))))
invalid(json(list(value = Inf)))
invalid(json(list(value = NaN)))
invalid(rs_connect("https://example.org:99999", secret))
shape <- list(map = list("a:b|c" = list(value = 0, missing = NULL, flag = FALSE)),
  rows = list(list(id = "001")), empty = I(character()), object = object(list()))
decoded <- jsonlite::fromJSON(json(shape), simplifyVector = FALSE)
assert_contract(identical(decoded$rows[[1]]$id, "001"), identical(decoded$map[["a:b|c"]]$flag, FALSE),
  identical(decoded$map[["a:b|c"]]$value, 0L), is.null(decoded$map[["a:b|c"]]$missing),
  length(decoded$empty) == 0, length(decoded$object) == 0)
client <- rs_connect("http://127.0.0.1:1", secret, timeout = .1)
invalid(rs_command(client, "bad", "baseline", revision = 1))
invalid(rs_command(client, "0000000000000000", "baseline", revision = -1))
invalid(rs_vote(client, "0000000000000000", report = "A", revision = 1))
invalid(rs_import_records(client, "0000000000000000", run = "D", rows = list(), revision = 1))
invalid(rs_command(client, "0000000000000000", "suggestion", revision = 1))
rs_disconnect(client)
cat("Offline contract, shapes, credentials and validation passed.\n")
