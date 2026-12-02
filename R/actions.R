.rs_actions <- list(
  run = list(op = "run", fun = "rs_register_run", label = "Register source run", module = "search", required = c("id", "source", "platform", "query", "date", "phase"), optional = c("seeds", "filters", "archive", "peer_review"), choices = list(phase = c("direct", "forward", "update", "other")), numeric = character(), logical = character(), lists = character()),
  import = list(op = "import", fun = "rs_import_records", label = "Import source records", module = "search", required = c("run", "rows"), optional = character(), choices = list(), numeric = character(), logical = character(), lists = c("rows")),
  finish_run = list(op = "finish_run", fun = "rs_finish_run", label = "Finish source run", module = "search", required = c("run", "count", "status"), optional = c("note"), choices = list(status = c("done", "gap")), numeric = c("count"), logical = character(), lists = character()),
  dedup = list(op = "dedup", fun = "rs_merge_reports", label = "Merge duplicate reports", module = "search", required = c("from_report", "into_report", "basis"), optional = character(), choices = list(), numeric = character(), logical = character(), lists = character()),
  split_record = list(op = "split_record", fun = "rs_split_record", label = "Split an occurrence", module = "search", required = c("report", "record", "new_report", "title", "basis"), optional = c("abstract", "doi", "pmid"), choices = list(), numeric = character(), logical = character(), lists = character()),
  correct_report = list(op = "correct_report", fun = "rs_correct_report", label = "Correct report metadata", module = "search", required = c("report", "title", "basis"), optional = c("abstract"), choices = list(), numeric = character(), logical = character(), lists = character()),
  vote = list(op = "vote", fun = "rs_vote", label = "Submit independent role vote", module = "screening", required = c("report", "stage", "original", "seed", "kind", "basis", "location"), optional = c("reason", "lists"), choices = list(stage = c("abstract", "full"), original = c("yes", "no", "unclear"), seed = c("yes", "no", "unclear"), kind = c("primary", "companion", "review", "mixed", "protocol", "registry", "other")), numeric = character(), logical = character(), lists = character()),
  adjudicate = list(op = "adjudicate", fun = "rs_adjudicate", label = "Adjudicate two votes", module = "screening", required = c("report", "stage", "original", "seed", "kind", "basis", "location"), optional = c("reason", "lists"), choices = list(stage = c("abstract", "full"), original = c("yes", "no", "unclear"), seed = c("yes", "no", "unclear"), kind = c("primary", "companion", "review", "mixed", "protocol", "registry", "other")), numeric = character(), logical = character(), lists = character()),
  retrieve = list(op = "retrieve", fun = "rs_retrieve", label = "Record retrieval", module = "screening", required = c("report", "status", "basis"), optional = character(), choices = list(status = c("retrieved", "awaiting", "unavailable")), numeric = character(), logical = character(), lists = character()),
  gap = list(op = "gap", fun = "rs_record_gap", label = "Document exhausted retrieval", module = "screening", required = c("report", "basis"), optional = character(), choices = list(), numeric = character(), logical = character(), lists = character()),
  link = list(op = "link", fun = "rs_link", label = "Propose study linkage", module = "discovery", required = c("report", "study", "component", "basis"), optional = character(), choices = list(), numeric = character(), logical = character(), lists = character()),
  resolve_link = list(op = "resolve_link", fun = "rs_resolve_link", label = "Resolve proposed linkage", module = "discovery", required = c("report", "study", "component", "basis", "status"), optional = character(), choices = list(status = c("confirmed", "rejected", "gap")), numeric = character(), logical = character(), lists = character()),
  freeze_forward = list(op = "freeze_forward", fun = "rs_freeze_forward", label = "Freeze forward seeds", module = "discovery", required = character(), optional = character(), choices = list(), numeric = character(), logical = character(), lists = character()),
  baseline = list(op = "baseline", fun = "rs_freeze_baseline", label = "Freeze common baseline", module = "discovery", required = character(), optional = character(), choices = list(), numeric = character(), logical = character(), lists = character()),
  edge = list(op = "edge", fun = "rs_add_edge", label = "Add citation edge", module = "discovery", required = c("task", "title", "component", "relation", "location", "date"), optional = c("report", "doi", "pmid", "abstract"), choices = list(component = c("original", "review", "shared")), numeric = character(), logical = character(), lists = character()),
  inspect = list(op = "inspect", fun = "rs_inspect", label = "Complete source list", module = "discovery", required = c("task", "status", "basis"), optional = c("count"), choices = list(status = c("inspected", "confirmed_empty", "irretrievable")), numeric = c("count"), logical = character(), lists = character()),
  rights = list(op = "rights", fun = "rs_set_rights", label = "Set report processing rights", module = "evidence", required = c("report", "allow", "basis"), optional = character(), choices = list(), numeric = character(), logical = c("allow"), lists = character()),
  clock = list(op = "clock", fun = "rs_clock", label = "Record active work", module = "reporting", required = c("action"), optional = c("segment", "stage"), choices = list(action = c("start", "pause"), segment = c("common", "one_pass", "incremental")), numeric = character(), logical = character(), lists = character()),
  lock = list(op = "lock", fun = "rs_close", label = "Close discovery corpus", module = "reporting", required = c("status", "basis"), optional = character(), choices = list(status = c("complete", "with_documented_gaps", "truncated")), numeric = character(), logical = character(), lists = character()),
  field = list(op = "field", fun = "rs_define_field", label = "Define extraction field", module = "synthesis", required = c("id", "label", "instruction", "type"), optional = character(), choices = list(type = c("text", "number", "integer", "boolean")), numeric = character(), logical = character(), lists = character()),
  result = list(op = "result", fun = "rs_save_result", label = "Save extraction draft", module = "synthesis", required = c("study", "report", "component", "comparison", "outcome", "visit", "population", "field", "measurement", "basis"), optional = c("arm", "value", "units", "uncertainty", "anchors", "manual_location", "manual_excerpt", "suggestion", "supersedes"), choices = list(measurement = c("reported", "measured_unavailable", "unmeasured", "unknown"), arm = c("overall", "one_pass", "recursive")), numeric = character(), logical = character(), lists = c("anchors")),
  verify = list(op = "verify", fun = "rs_verify_result", label = "Verify extraction draft", module = "synthesis", required = c("id", "verdict", "basis"), optional = character(), choices = list(verdict = c("accept", "reject")), numeric = character(), logical = character(), lists = character()),
  assessment = list(op = "assessment", fun = "rs_save_assessment", label = "Save assessment draft", module = "synthesis", required = c("outcome", "basis", "scope", "tool", "version", "domain", "judgement", "location", "comparison", "result"), optional = c("study", "supersedes"), choices = list(scope = c("risk_of_bias", "certainty", "narrative")), numeric = character(), logical = character(), lists = character()),
  verify_assessment = list(op = "verify_assessment", fun = "rs_verify_assessment", label = "Verify assessment draft", module = "synthesis", required = c("id", "verdict", "basis"), optional = character(), choices = list(verdict = c("accept", "reject")), numeric = character(), logical = character(), lists = character()),
  membership = list(op = "membership", fun = "rs_set_membership", label = "Adjudicate reference membership", module = "reporting", required = c("study", "eligible", "independent", "heldout", "basis"), optional = character(), choices = list(eligible = c("yes", "no", "unclear"), independent = c("yes", "no", "unknown"), heldout = c("yes", "no", "unknown")), numeric = character(), logical = character(), lists = character())
)

.rs_action <- function(client, pid, op, data, revision, request_id) {
  schema <- .rs_actions[[op]]
  data <- .rs_object(data)
  if (length(setdiff(names(data), c(schema$required, schema$optional))))
    .rs_abort("Unknown field for this operation. Consult its documented schema.")
  if (length(setdiff(schema$required, names(data))))
    .rs_abort(paste("Missing required fields:", paste(setdiff(schema$required, names(data)), collapse = ", ")))
  for (key in names(data)) {
    value <- data[[key]]
    if (key %in% schema$lists) {
      if (!is.list(value) || !is.null(names(value))) .rs_abort(paste(key, "must be an unnamed list of records."))
      if (key == "rows" && !length(value)) .rs_abort("rows must contain at least one source record.")
      for (row in value) .rs_object(row, key)
    } else if (key %in% schema$numeric) .rs_number(value, key)
    else if (key %in% schema$logical) {
      if (!is.logical(value) || length(value) != 1L || is.na(value)) .rs_abort(paste(key, "must be TRUE or FALSE."))
    } else .rs_text(value, key, empty = key %in% schema$optional)
    if (key %in% names(schema$choices) && !value %in% schema$choices[[key]])
      .rs_abort(paste("Unsupported choice for", key))
  }
  rs_command(client, pid, op, data, revision = revision, request_id = request_id)
}

rs_register_run <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "run", list(...), revision, request_id)
}

rs_import_records <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "import", list(...), revision, request_id)
}

rs_finish_run <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "finish_run", list(...), revision, request_id)
}

rs_merge_reports <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "dedup", list(...), revision, request_id)
}

rs_split_record <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "split_record", list(...), revision, request_id)
}

rs_correct_report <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "correct_report", list(...), revision, request_id)
}

rs_vote <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "vote", list(...), revision, request_id)
}

rs_adjudicate <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "adjudicate", list(...), revision, request_id)
}

rs_retrieve <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "retrieve", list(...), revision, request_id)
}

rs_record_gap <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "gap", list(...), revision, request_id)
}

rs_link <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "link", list(...), revision, request_id)
}

rs_resolve_link <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "resolve_link", list(...), revision, request_id)
}

rs_freeze_forward <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "freeze_forward", list(...), revision, request_id)
}

rs_freeze_baseline <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "baseline", list(...), revision, request_id)
}

rs_add_edge <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "edge", list(...), revision, request_id)
}

rs_inspect <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "inspect", list(...), revision, request_id)
}

rs_set_rights <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "rights", list(...), revision, request_id)
}

rs_clock <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "clock", list(...), revision, request_id)
}

rs_close <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "lock", list(...), revision, request_id)
}

rs_define_field <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "field", list(...), revision, request_id)
}

rs_save_result <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "result", list(...), revision, request_id)
}

rs_verify_result <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "verify", list(...), revision, request_id)
}

rs_save_assessment <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "assessment", list(...), revision, request_id)
}

rs_verify_assessment <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "verify_assessment", list(...), revision, request_id)
}

rs_set_membership <- function(client, pid, ..., revision, request_id = rs_request_id()) {
  .rs_action(client, pid, "membership", list(...), revision, request_id)
}
