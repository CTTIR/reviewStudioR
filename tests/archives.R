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

local({
  if (!nzchar(Sys.which("zip"))) {
    message("Archive fixture checks require the optional zip command.")
    return(invisible(NULL))
  }
  folder <- tempfile("archive-contract-")
  dir.create(folder)
  original <- setwd(folder)
  on.exit({setwd(original); unlink(folder, recursive=TRUE)}, add=TRUE)
  json <- getFromNamespace(".rs_json", "reviewStudioR")
  hash <- function(x) unclass(as.character(openssl::sha256(charToRaw(x))))
  corpus <- "{}"
  event <- list(actor="fixture", data=stats::setNames(list(),character()), op="create",
                previous="", request="fixture-request", seq=1,
                state_sha256=hash(corpus), time="2026-01-01T00:00:00+00:00")
  head <- hash(json(event))
  audit <- paste0(json(list(event=event,sha256=head)),"\n")
  manifest <- list(revision=1,event_head=head,files=list(audit.jsonl=hash(audit),corpus.json=hash(corpus)))
  make_zip <- function(metadata, members=TRUE) {
    unlink("fixture.zip")
    writeBin(charToRaw(metadata),"manifest.json")
    if (members) {
      writeBin(charToRaw(corpus),"corpus.json");writeBin(charToRaw(audit),"audit.jsonl")
    }
    files <- c("manifest.json",if (members) c("corpus.json","audit.jsonl"))
    status <- utils::zip("fixture.zip",files,flags="-q")
    assert_contract(status==0)
  }
  invalid <- function() {
    error <- tryCatch({rs_verify_release("fixture.zip");NULL},error=identity)
    assert_contract(inherits(error,"rs_integrity_error"))
  }
  make_zip(json(manifest))
  result <- rs_verify_release("fixture.zip")
  assert_contract(isTRUE(result$manifest),identical(result$event_chain,FALSE),result$revision==1)
  python <- Sys.which("python3")
  if (nzchar(python)) assert_contract(isTRUE(rs_verify_release("fixture.zip",TRUE,python)$event_chain))
  make_zip("{\"files\":{}}",FALSE);invalid()
  make_zip("7",FALSE);invalid()
  duplicate <- sub('"files":{', paste0('"files":{"audit.jsonl":"',hash(audit),'",'),
                   json(manifest),fixed=TRUE)
  make_zip(duplicate);invalid()
  make_zip(sub('{','{"revision":1,',json(manifest),fixed=TRUE));invalid()
  manifest$revision <- TRUE
  make_zip(json(manifest));invalid()
  cat("Release metadata, required evidence members and duplicate manifest keys checked.\n")
})
