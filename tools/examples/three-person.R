library(reviewStudioR)
# Constructed demonstration only; separate accounts test authorization, not human validation.
# Call with three separately supplied clients. No credential is created or copied here.
run_three_person_demo <- function(lead, first, second, mode = c("classical", "rsr")) {
  mode <- match.arg(mode)
  actors <- list(lead, first, second)
  identities <- vapply(actors, function(x) reviewStudioR::rs_metadata(reviewStudioR::rs_projects(x))$user, character(1))
  if (anyDuplicated(identities)) stop("Supply three distinct authorized accounts.")
  fix <- data.frame(id = c("A1","R","A2","B1"),
                    kind = c("primary","review","companion","primary"),
                    study = c("A",NA,"A","B"), stringsAsFactors = FALSE)
  run_graph <- function(mode) {
    spec <- rs_protocol(title = paste("Graph replay", mode), mode = mode, backward = "one_pass",
      cutoff = "2021-12-31", narrow = "Trials of gait training", broad = "Gait rehabilitation",
      seed_rule = "Inspect originals, companions and overlapping reviews", synthesis = "Walking speed",
      sources = "Direct\nForward\nUpdate", reasons = "Secondary review|Wrong design",
      members = identities[2:3], cloud = FALSE, review_process = "automated_demonstration")
    pid <- rs_create_project(lead, spec)$id
    snapshot <- function() rs_payload(rs_project_state(lead, pid))$state
    send <- function(op, data = list(), who = lead) {
      rev <- rs_metadata(rs_project_state(who, pid))$revision
      rs_command(who, pid, op, data, revision = rev, request_id = rs_request_id())
    }
    open_run <- function(id, source, phase, seeds = "")
      send("run", list(id=id,source=source,platform="Fictional index",query="gait",date="2022-01-03",phase=phase,seeds=seeds))
    finish <- function(id,n) send("finish_run",list(run=id,status="done",count=n))
    screen <- function(id) {
      x <- fix[fix$id == id,,drop=FALSE]
      original <- x$kind != "review"
      for (stage in c("abstract","full")) {
        if (stage == "full") send("retrieve", list(report=id,status="retrieved",basis="Fictional source card"))
        vote <- list(report=id,stage=stage,original=if (original) "yes" else "no",seed="yes",
          kind=x$kind,reason=if (original) "" else "Secondary review",basis="Synthetic adjudication",location="Fixture")
        send("vote",vote,actors[[2]]); send("vote",vote,actors[[3]])
      }
      if (original) {
        link <- list(report=id,study=x$study,component="original",basis="Fictional registration")
        send("link",link,actors[[2]]); send("resolve_link", c(link,list(status="confirmed")))
      }
    }
    open_run("D","Direct","direct")
    send("import",list(run="D",rows=lapply(c("A1","R"), function(id) list(report=id,title=paste("Fixture",id)))))
    finish("D",2L); screen("A1"); screen("R")
    if (mode == "rsr") send("freeze_forward")
    open_run("F","Forward","forward","A1"); finish("F",0L)
    open_run("U","Update","update"); finish("U",0L); send("baseline")
    edges <- c("R|Included-study list"="A2", "A2|Bibliography"="B1", "B1|Bibliography"="A1")
    for (iteration in seq_len(24L)) {
      tasks <- snapshot()$obligations
      pending <- Filter(function(t) identical(t$status,"pending"), tasks)
      if (!length(pending)) break
      wave <- min(vapply(pending,function(t) as.numeric(t$wave),numeric(1)))
      current <- names(Filter(function(t) t$wave==wave, pending))
      for (key in current) {
        target <- unname(edges[key]); n <- 0L
        if (!is.na(target)) {
          fresh <- is.null(snapshot()$reports[[target]])
          send("edge",list(task=key,report=target,title=paste("Fixture",target),
            component=if (pending[[key]]$report == "R") "review" else "original",
            relation="reference",location="Citation 1",date="2022-01-03"))
          if (fresh) screen(target)
          n <- 1L
        }
        send("inspect",list(task=key,status=if (n) "inspected" else "confirmed_empty",
                            count=n,basis="Inspected the complete synthetic list"))
      }
    }
    send("lock",list(status="complete",basis="Fixture obligations reconciled"))
    x <- snapshot()
    stopifnot(identical(x$lock$status,"complete"))
    expected <- if (mode == "rsr") 2L else 1L
    stopifnot(isTRUE(x$flow$included_studies == expected), isTRUE(x$flow$seed_only == 1L))
    if (mode == "rsr") {
      stopifnot(identical(unname(unlist(x$benchmark$one_pass)), "A"),
                setequal(unname(unlist(x$benchmark$observed)),c("A","B")),
                identical(unname(unlist(x$benchmark$without_review_edges)), "A"),
                isTRUE(x$flow$original_reports == 3L), isTRUE(x$flow$records_identified == 5L))
    }
    cat(mode, expected, "eligible studies in the constructed fixture.\n")
  }
  run_graph(mode)
}
