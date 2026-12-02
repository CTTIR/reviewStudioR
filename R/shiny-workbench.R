.rs_require_shiny <- function() {
  if (!requireNamespace("shiny", quietly = TRUE))
    .rs_abort("Install the optional 'shiny' package to use the workbench.", "rs_dependency_error")
}
.rs_form_label <- function(key) {
  labels <- c(id = "Identifier", report = "Report ID", study = "Study ID", task = "Source-list key",
    original = "Eligible original contribution", seed = "Eligible citation seed", basis = "Supporting rationale",
    location = "Source location", lists = "Additional source lists (separate with |)",
    allow = "Permit cloud processing for this report", field = "Extraction field ID",
    manual_location = "Manual source location", manual_excerpt = "Exact source excerpt",
    supersedes = "Accepted entry to supersede", record = "Source occurrence ID")
  if (key %in% names(labels)) unname(labels[key]) else tools::toTitleCase(gsub("_", " ", key))
}
.rs_action_ui <- function(id, title) {
  ns <- shiny::NS(id)
  shiny::tagList(shiny::h3(title), shiny::selectInput(ns("action"), "Task", choices = character()),
    shiny::uiOutput(ns("fields")), shiny::actionButton(ns("submit"), "Save action", class = "btn-primary"),
    shiny::p(class = "rs-help", "Actions use the displayed revision. Refresh and review changes after a conflict."))
}
.rs_action_server <- function(id, category, ctx) {
  force(id)
  force(category)
  shiny::moduleServer(id, function(input, output, session) {
    lead_only <- c("run", "finish_run", "freeze_forward", "baseline", "lock", "adjudicate", "rights",
                   "field", "membership", "resolve_link", "dedup", "split_record", "correct_report")
    shiny::observe({
      schemas <- Filter(function(s) s$module == category && s$op != "import", .rs_actions)
      if (!isTRUE(ctx$state$lead)) schemas <- schemas[!names(schemas) %in% lead_only]
      if (!identical(ctx$state$snapshot$payload$state$mode, "rsr")) schemas$freeze_forward <- NULL
      choices <- stats::setNames(names(schemas), vapply(schemas, `[[`, character(1), "label"))
      selected <- shiny::isolate(input$action)
      if (is.null(selected) || !selected %in% choices) selected <- if (length(choices)) unname(choices[1L]) else character()
      shiny::updateSelectInput(session, "action", choices = choices, selected = selected)
    })
    output$fields <- shiny::renderUI({
      ctx$state$epoch
      shiny::req(input$action)
      schema <- .rs_actions[[input$action]]
      fields <- lapply(c(schema$required, schema$optional), function(key) {
        label <- paste0(.rs_form_label(key), if (key %in% schema$required) " *" else "")
        name <- session$ns(paste0("f_", key))
        if (key == "anchors") return(shiny::checkboxInput(name, "Attach the anchor selected in Evidence", FALSE))
        if (key %in% names(schema$choices)) return(shiny::selectInput(name, label, schema$choices[[key]]))
        if (key %in% schema$logical) return(shiny::checkboxInput(name, label, FALSE))
        if (key %in% schema$numeric) return(shiny::numericInput(name, label, 0, min = 0, step = 1))
        if (key %in% c("basis", "query", "instruction", "abstract", "manual_excerpt"))
          return(shiny::textAreaInput(name, label, rows = 3))
        shiny::textInput(name, label, value = if (key == "date") format(Sys.Date()) else "")
      })
      if (input$action %in% c("rights", "lock")) fields <- c(fields,
        list(shiny::checkboxInput(session$ns("confirm"), "I confirm this change and its recorded rationale", FALSE)))
      shiny::tagList(fields)
    })
    shiny::outputOptions(output, "fields", suspendWhenHidden = FALSE)
    shiny::observeEvent(input$submit, {
      schema <- .rs_actions[[input$action]]
      if (is.null(schema)) return()
      ctx$perform(function() {
        if (schema$op %in% c("rights", "lock") && !isTRUE(input$confirm))
          .rs_abort("Confirm this change before saving.")
        data <- list()
        for (key in c(schema$required, schema$optional)) {
          value <- input[[paste0("f_", key)]]
          if (key == "anchors") {
            if (isTRUE(value)) {
              if (is.null(ctx$state$anchor)) .rs_abort("Select an evidence anchor first.")
              data[[key]] <- list(ctx$state$anchor)
            }
          } else if (key %in% schema$required || !is.null(value) && (!is.character(value) || nzchar(value))) data[[key]] <- value
        }
        ctx$mutate(schema$fun, data)
      })
    })
  })
}

review_studio_app <- function(url = "http://127.0.0.1:8020") {
  .rs_require_shiny()
  url <- .rs_origin(url)
  theme <- if (requireNamespace("bslib", quietly = TRUE))
    bslib::bs_theme(version = 5, primary = "#1565c0", bg = "#f6f8fb", fg = "#172b4d",
                    base_font = "system-ui", heading_font = "system-ui") else NULL
  ui <- shiny::fluidPage(theme = theme,
    shiny::tags$head(shiny::tags$style(shiny::HTML(
      ".rs-heading{padding:1.2rem 0;border-bottom:3px solid #1565c0;margin-bottom:1rem}.rs-help{color:#40566f;font-size:.95rem;margin-top:.7rem}.rs-status{padding:1rem;background:#fff;border-left:4px solid #1565c0;margin:1rem 0}table{width:100%;overflow:auto}td,th{overflow-wrap:anywhere}.tab-content{padding-top:1rem}.shiny-image-output img{max-width:100%;height:auto}.rs-context{font-weight:600}.well{background:#fff}input:focus,button:focus,a:focus,select:focus,textarea:focus{outline:3px solid #e68a00!important;outline-offset:2px}.shiny-input-container{max-width:100%}")),
      shiny::tags$script(shiny::HTML("Shiny.addCustomMessageHandler('rs-busy',function(v){document.querySelectorAll('button.action-button').forEach(function(b){b.disabled=v;});});Shiny.addCustomMessageHandler('rs-focus',function(id){var x=document.getElementById(id);if(x)x.focus();});"))),
    shiny::div(class = "rs-heading", shiny::h1("Review Studio"),
      shiny::p("CTTIR \u00b7 Classical and recursive evidence review")),
    shiny::sidebarLayout(
      shiny::sidebarPanel(width = 3,
        shiny::textInput("server_url", "Review service", url),
        shiny::passwordInput("token", "Personal reviewer token"),
        shiny::actionButton("connect", "Connect", class = "btn-primary"),
        shiny::actionButton("disconnect", "Disconnect"),
        shiny::p(class = "rs-help", "Use your own assigned account. Credentials stay in this session."),
        shiny::textOutput("identity"), shiny::selectInput("project", "Project", choices = character()),
        shiny::actionButton("refresh", "Refresh and review"),
        shiny::textInput("row_filter", "Filter evidence tables"),
        shiny::numericInput("row_page", "Evidence table page", 1, min = 1, step = 1),
        shiny::p(class = "rs-help", "Evidence tables show 50 matching rows per page. Counts describe the complete corpus."),
        shiny::uiOutput("retry_ui"), shiny::hr(), shiny::textOutput("context"),
        shiny::tableOutput("flow")),
      shiny::mainPanel(width = 9,
        shiny::div(id = "status", class = "rs-status", role = "status", `aria-live` = "polite", tabindex = "-1", shiny::textOutput("status_text")),
        shiny::tabsetPanel(id = "workspace",
          shiny::tabPanel("Protocol", value = "protocol",
            shiny::h2("Create a review protocol"),
            shiny::textInput("p_title", "Review title"),
            shiny::selectInput("p_mode", "Method", c("Classical" = "classical", "Recursive saturation" = "rsr")),
            shiny::selectInput("p_process", "Review process", c("Independent human review" = "human_dual", "Computational demonstration" = "automated_demonstration")),
            shiny::conditionalPanel("input.p_mode === 'classical'", shiny::selectInput("p_backward", "Backward citation policy", c("None" = "none", "One pass" = "one_pass"))),
            shiny::dateInput("p_cutoff", "Evidence cutoff", Sys.Date()),
            shiny::textAreaInput("p_narrow", "Narrow eligibility and synthesis question", rows = 3),
            shiny::textAreaInput("p_broad", "Broad discovery question", rows = 3),
            shiny::textAreaInput("p_seed_rule", "Citation seed eligibility rule", rows = 2),
            shiny::textAreaInput("p_synthesis", "Prespecified synthesis", rows = 2),
            shiny::textAreaInput("p_sources", "Named sources (one per line)", rows = 3),
            shiny::textInput("p_reasons", "Clinical exclusion codes (separate with |)"),
            shiny::textInput("p_members", "Additional account names (separate with |)"),
            shiny::checkboxInput("p_cloud", "Permit report-specific cloud routing", FALSE),
            shiny::actionButton("create", "Create protocol", class = "btn-primary"),
            shiny::h3("Current protocol"), shiny::tableOutput("protocol_table")),
          shiny::tabPanel("Search", value = "search",
            .rs_action_ui("search", "Source runs and report identity"),
            shiny::h3("Upload bibliography"), shiny::textInput("import_run", "Open source-run ID"),
            shiny::selectInput("import_format", "Bibliography format", c("csv", "ris", "nbib", "bib")),
            shiny::fileInput("import_file", "Original UTF-8 export (up to 8 MiB)", accept = c(".csv", ".ris", ".nbib", ".bib")),
            shiny::actionButton("import_submit", "Import original file"),
            shiny::h3("Source runs"), shiny::tableOutput("runs"),
            shiny::h3("Source occurrences"), shiny::tableOutput("occurrences"),
            shiny::h3("Possible duplicates"), shiny::tableOutput("duplicates")),
          shiny::tabPanel("Screening", value = "screening",
            shiny::h2("Independent report decisions"), shiny::tableOutput("reports"),
            shiny::h3("Vote availability"), shiny::tableOutput("vote_status"),
            .rs_action_ui("screening", "Screen, retrieve and adjudicate")),
          shiny::tabPanel("Discovery", value = "discovery",
            shiny::h2("Study linkage and citation expansion"), shiny::textOutput("method_status"),
            shiny::h3("Pending and completed source lists"), shiny::tableOutput("obligations"),
            shiny::h3("Study links"), shiny::tableOutput("links"),
            .rs_action_ui("discovery", "Progress the registered method")),
          shiny::tabPanel("Evidence", value = "evidence",
            shiny::h2("Documents and source anchors"), shiny::textInput("pdf_report", "Report ID for upload"),
            shiny::fileInput("pdf_file", "Original PDF (up to 30 MiB)", accept = ".pdf"),
            shiny::actionButton("pdf_submit", "Upload and index PDF"),
            shiny::selectInput("asset", "Indexed document", choices = character()),
            shiny::numericInput("page", "Page (one-based)", 1, min = 1, step = 1),
            shiny::actionButton("show_page", "Inspect selected page"),
            shiny::textOutput("parser_status"), shiny::imageOutput("page_image", height = "auto"),
            shiny::tableOutput("anchors"), shiny::selectInput("anchor_id", "Anchor to attach to an extraction", choices = character()),
            shiny::textAreaInput("anchor_quote", "Exact excerpt within selected anchor", rows = 2),
            shiny::actionButton("choose_anchor", "Use this evidence anchor"),
            shiny::downloadButton("original_download", "Download original PDF"),
            .rs_action_ui("evidence", "Document rights"),
            shiny::h3("Queue a suggestion"),
            shiny::selectInput("job_task", "Task", c("Screening" = "screen", "Extraction" = "extract")),
            shiny::selectInput("job_route", "Service route", c("local", "cloud")),
            shiny::textInput("job_report", "Report ID"),
            shiny::conditionalPanel("input.job_task === 'extract'",
              shiny::textInput("job_field", "Registered field ID"), shiny::textInput("job_target", "Comparison, population and visit"),
              shiny::numericInput("job_start", "First supplied page", 1, min = 1), shiny::numericInput("job_end", "Last supplied page", 1, min = 1)),
            shiny::actionButton("job_submit", "Queue suggestion"), shiny::textOutput("job_status"),
            shiny::tableOutput("suggestions")),
          shiny::tabPanel("Synthesis", value = "synthesis",
            shiny::h2("Source-supported results and assessments"),
            shiny::checkboxInput("verified_only", "Show current accepted entries only", TRUE),
            shiny::tableOutput("results"), shiny::tableOutput("assessments"),
            .rs_action_ui("synthesis", "Draft, verify or supersede")),
          shiny::tabPanel("Reporting", value = "reporting",
            shiny::h2("Closure, work and benchmark"), shiny::tableOutput("blockers"), shiny::tableOutput("benchmark"),
            .rs_action_ui("reporting", "Record work and close discovery"),
            shiny::h3("Amend a version"), shiny::textAreaInput("fork_reason", "Reason for amendment", rows = 2),
            shiny::checkboxInput("fork_confirm", "Create a new version with a new independent screen", FALSE),
            shiny::actionButton("fork_submit", "Create amended version"),
            shiny::uiOutput("export_ui"))))))
  server <- function(input, output, session) {
    state <- shiny::reactiveValues(client = NULL, directory = NULL, snapshot = NULL, pid = NULL,
      lead = FALSE, status = "Connect to a Review Studio service using your personal account.",
      busy = FALSE, pending = NULL, page_file = NULL, index = NULL, anchor = NULL,
      job = NULL, job_deadline = NULL, job_status = "No active job.", epoch = 0L)
    session_dir <- tempfile("reviewstudio-session-")
    dir.create(session_dir, mode = "0700")
    clear_project <- function() {
      state$epoch <- state$epoch + 1L; state$snapshot <- NULL; state$pending <- NULL
      state$page_file <- NULL; state$index <- NULL; state$anchor <- NULL; state$job <- NULL
      state$job_status <- "No active job."; unlink(list.files(session_dir, full.names = TRUE), recursive = TRUE)
      for (id in c("pdf_report", "import_run", "job_report", "job_field", "job_target", "anchor_quote")) shiny::updateTextInput(session, id, value = "")
      for (id in c("p_title", "p_narrow", "p_broad", "p_seed_rule", "p_synthesis", "p_sources", "p_reasons", "p_members", "row_filter"))
        shiny::updateTextInput(session, id, value = "")
      shiny::updateNumericInput(session, "row_page", value = 1)
      shiny::updateSelectInput(session, "asset", choices = character())
      shiny::updateSelectInput(session, "anchor_id", choices = character())
    }
    disconnect <- function() {
      if (!is.null(state$client)) rs_disconnect(state$client)
      clear_project(); state$client <- NULL; state$directory <- NULL; state$pid <- NULL; state$lead <- FALSE
      shiny::updateSelectInput(session, "project", choices = character())
    }
    refresh_directory <- function(selected = state$pid) {
      state$directory <- rs_projects(state$client)
      state$lead <- isTRUE(rs_metadata(state$directory)$lead)
      d <- rs_data(state$directory)
      choices <- stats::setNames(d$id, paste0(d$title, " \u00b7 ", d$mode))
      if (is.null(selected) || !selected %in% d$id) selected <- if (nrow(d)) d$id[1L] else character()
      shiny::updateSelectInput(session, "project", choices = choices, selected = selected)
    }
    refresh_state <- function() {
      if (is.null(state$client) || is.null(state$pid)) return(invisible(NULL))
      epoch <- state$epoch; value <- rs_project_state(state$client, state$pid)
      if (!identical(epoch, state$epoch)) return(invisible(NULL))
      state$snapshot <- value
      files <- rs_payload(value)$state$files
      choices <- stats::setNames(names(files), vapply(files, function(x) paste(x$report, x$name, sep = " \u00b7 "), character(1)))
      chosen <- shiny::isolate(input$asset)
      if (is.null(chosen) || !chosen %in% names(files)) chosen <- if (length(files)) names(files)[1L] else character()
      shiny::updateSelectInput(session, "asset", choices = choices, selected = chosen)
      invisible(value)
    }
    perform <- function(fun) {
      if (isTRUE(state$busy)) return(invisible(NULL))
      state$busy <- TRUE; session$sendCustomMessage("rs-busy", TRUE)
      on.exit({state$busy <- FALSE; session$sendCustomMessage("rs-busy", FALSE)}, add = TRUE)
      tryCatch({ fun(); state$status <- "Action completed. The displayed state is current." }, error = function(e) {
        state$status <- if (inherits(e, "rs_error")) conditionMessage(e) else "The action failed. Check the service and the form fields, then refresh."
        if (!isTRUE(e$uncertain)) state$pending <- NULL
        if (!is.null(e$request_id)) state$status <- paste(state$status, "Request:", e$request_id)
        session$sendCustomMessage("rs-focus", "status")
      })
      invisible(NULL)
    }
    require_state <- function() {
      if (is.null(state$client) || is.null(state$pid) || is.null(state$snapshot)) .rs_abort("Connect and select a project first.")
    }
    mutate <- function(fun, data) {
      require_state()
      args <- c(list(client = state$client, pid = state$pid), data,
        list(revision = rs_metadata(state$snapshot)$revision, request_id = rs_request_id()))
      state$pending <- list(fun = fun, args = args, epoch = state$epoch)
      do.call(getExportedValue("reviewStudioR", fun), args)
      state$pending <- NULL; refresh_state()
    }
    ctx <- list(state = state, perform = perform, mutate = mutate)
    table_page <- function(data) {
      query <- input$row_filter %||% ""
      if (nzchar(query) && nrow(data)) {
        keep <- apply(data, 1L, function(row) any(grepl(query, as.character(row), fixed = TRUE)))
        data <- data[keep, , drop = FALSE]
      }
      page <- input$row_page %||% 1
      if (!is.finite(page) || page < 1) page <- 1
      index <- seq_len(nrow(data))
      data[index > (floor(page) - 1) * 50 & index <= floor(page) * 50, , drop = FALSE]
    }
    for (category in c("search", "screening", "discovery", "evidence", "synthesis", "reporting"))
      .rs_action_server(category, category, ctx)
    shiny::observeEvent(input$connect, {
      perform(function() {
        disconnect()
        con <- rs_connect(input$server_url, input$token)
        shiny::updateTextInput(session, "token", value = "")
        state$client <- con; rs_health(con); refresh_directory()
      })
    })
    shiny::observeEvent(input$disconnect, { disconnect(); state$status <- "Disconnected. Session review data and credentials cleared." })
    shiny::observeEvent(input$server_url, {
      if (!is.null(state$client) && !identical(input$server_url, state$client$url)) {
        disconnect(); state$status <- "Service changed. Reconnect before viewing review data."
      }
    }, ignoreInit = TRUE)
    shiny::observeEvent(input$token, {
      if (!is.null(state$client) && nzchar(input$token)) {
        disconnect(); state$status <- "Credential changed. Reconnect to load this account's projects."
      }
    }, ignoreInit = TRUE)
    shiny::observeEvent(input$project, {
      if (is.null(state$client) || !nzchar(input$project) || identical(state$pid, input$project)) return()
      perform(function() { clear_project(); state$pid <- input$project; refresh_state() })
    }, ignoreNULL = TRUE)
    shiny::observeEvent(input$refresh, perform(function() { require_state(); refresh_state(); refresh_directory() }))
    output$retry_ui <- shiny::renderUI(if (!is.null(state$pending)) shiny::tagList(
      shiny::p("A write outcome is uncertain. Refresh and inspect state before replaying."),
      shiny::actionButton("retry", "Replay unchanged request")))
    shiny::observeEvent(input$retry, perform(function() {
      pending <- state$pending
      if (is.null(pending) || !identical(pending$epoch, state$epoch)) .rs_abort("No pending write for this project.")
      do.call(getExportedValue("reviewStudioR", pending$fun), pending$args)
      state$pending <- NULL; refresh_state()
    }))
    shiny::observeEvent(input$create, perform(function() {
      if (is.null(state$client)) .rs_abort("Connect before creating a protocol.")
      members <- trimws(strsplit(input$p_members, "|", fixed = TRUE)[[1L]])
      spec <- rs_protocol(title = input$p_title, mode = input$p_mode, backward = input$p_backward,
        cutoff = as.character(input$p_cutoff), narrow = input$p_narrow, broad = input$p_broad,
        seed_rule = input$p_seed_rule, synthesis = input$p_synthesis, sources = input$p_sources,
        reasons = input$p_reasons, members = members[nzchar(members)], cloud = input$p_cloud,
        review_process = input$p_process)
      pid <- rs_create_project(state$client, spec)$id
      clear_project(); state$pid <- pid; refresh_directory(pid); refresh_state()
    }))
    shiny::observeEvent(input$import_submit, perform(function() {
      shiny::req(input$import_file); mutate("rs_import_file", list(path = input$import_file$datapath,
        run = input$import_run, format = input$import_format))
    }))
    shiny::observeEvent(input$pdf_submit, perform(function() {
      shiny::req(input$pdf_file); mutate("rs_upload_pdf", list(path = input$pdf_file$datapath,
        report = input$pdf_report, name = input$pdf_file$name))
    }))
    shiny::observeEvent(input$show_page, perform(function() {
      require_state(); state$index <- rs_file_index(state$client, state$pid, input$asset)
      file <- tempfile("page-", tmpdir = session_dir, fileext = ".png")
      rs_download_page(state$client, state$pid, input$asset, input$page, file)
      state$page_file <- file
      page <- state$index$pages[[as.integer(input$page)]]
      choices <- vapply(page$anchors, `[[`, character(1), "id")
      shiny::updateSelectInput(session, "anchor_id", choices = choices)
      state$anchor <- NULL
    }))
    shiny::observeEvent(list(input$asset, input$page), {
      state$index <- NULL; state$page_file <- NULL; state$anchor <- NULL
      shiny::updateSelectInput(session, "anchor_id", choices = character())
      shiny::updateTextInput(session, "anchor_quote", value = "")
    }, ignoreInit = TRUE)
    shiny::observeEvent(input$choose_anchor, perform(function() {
      require_state()
      if (is.null(state$index)) .rs_abort("Inspect the page before selecting an anchor.")
      matches <- Filter(function(x) identical(x$id, input$anchor_id), state$index$pages[[as.integer(input$page)]]$anchors)
      if (!length(matches) || !nzchar(input$anchor_quote) || !grepl(input$anchor_quote, matches[[1L]]$text, fixed = TRUE))
        .rs_abort("Enter an exact nonempty excerpt from the selected anchor.")
      state$anchor <- list(asset = input$asset, page = input$page, id = input$anchor_id, quote = input$anchor_quote)
    }))
    shiny::observeEvent(input$job_submit, perform(function() {
      require_state()
      job <- rs_assist(state$client, state$pid, input$job_task, input$job_report, input$job_route,
        asset = input$asset, field = input$job_field, target = input$job_target, start = input$job_start, end = input$job_end)
      state$job <- job$job; state$job_deadline <- Sys.time() + 120; state$job_status <- "Queued. Suggestions never change review decisions."
    }))
    shiny::observe({
      job <- state$job
      if (is.null(job) || is.null(state$client) || is.null(state$pid)) return()
      if (Sys.time() > state$job_deadline) {
        state$job_status <- "Polling deadline reached; work may continue on the service. Refresh to inspect jobs."
        state$job <- NULL; return()
      }
      shiny::invalidateLater(1500, session)
      result <- tryCatch(rs_job(state$client, state$pid, job), error = function(e) NULL)
      if (is.null(result)) { state$job_status <- "Unable to read job status. Refresh the service."; state$job <- NULL; return() }
      state$job_status <- paste("Job", job, result$status,
        if (identical(result$status, "done") && is.null(result$suggestion)) "\u00b7 suggestion remains masked" else "")
      if (result$status %in% c("done", "failed", "unknown")) {state$job <- NULL; tryCatch(refresh_state(), error = function(e) NULL)}
    })
    shiny::observeEvent(input$fork_submit, perform(function() {
      require_state()
      if (!isTRUE(input$fork_confirm)) .rs_abort("Confirm the amended version first.")
      pid <- rs_fork(state$client, state$pid, input$fork_reason)$id
      clear_project(); state$pid <- pid; refresh_directory(pid); refresh_state()
    }))
    output$export_ui <- shiny::renderUI({
      if (isTRUE(state$lead) && !is.null(state$snapshot$payload$state$lock))
        shiny::tagList(shiny::h3("Internal research release"),
          shiny::p("Contains private evidence, source excerpts and reviewer identities. Choose its destination deliberately."),
          shiny::downloadButton("export_download", "Download locked review release"))
    })
    output$export_download <- shiny::downloadHandler(filename = function() paste0("review-", state$pid, ".zip"),
      content = function(file) { require_state(); rs_download_release(state$client, state$pid, file, overwrite = TRUE) }, contentType = "application/zip")
    output$original_download <- shiny::downloadHandler(filename = function() "original-report.pdf",
      content = function(file) { require_state(); rs_download_original(state$client, state$pid, input$asset, file, overwrite = TRUE) }, contentType = "application/pdf")
    output$status_text <- shiny::renderText(state$status)
    output$identity <- shiny::renderText(if (is.null(state$directory)) "Not connected" else
      paste(rs_metadata(state$directory)$user, if (state$lead) "\u00b7 lead" else "\u00b7 reviewer"))
    output$context <- shiny::renderText(if (is.null(state$snapshot)) "No project selected" else
      paste(state$snapshot$payload$state$title, "\u00b7", state$snapshot$payload$state$mode,
        "\u00b7 revision", rs_metadata(state$snapshot)$revision, "\u00b7", rs_metadata(state$snapshot)$closure,
        if (identical(state$snapshot$payload$state$review_process, "automated_demonstration")) "\u00b7 COMPUTATIONAL DEMONSTRATION" else "\u00b7 independent human workflow"))
    output$flow <- shiny::renderTable({
      shiny::req(state$snapshot)
      flow <- state$snapshot$payload$state$flow
      keys <- c(records_identified = "Source records", unique_reports = "Reports", original_reports = "Original reports", seed_only = "Seed-only reports", included_studies = "Eligible studies")
      data.frame(Unit = unname(keys), Count = vapply(names(keys), function(k) as.numeric(flow[[k]]), numeric(1)))
    })
    output$protocol_table <- shiny::renderTable({
      shiny::req(state$snapshot)
      x <- state$snapshot$payload$state
      keys <- c("title", "mode", "review_process", "backward", "cutoff", "narrow", "broad", "seed_rule", "synthesis", "sources", "reasons")
      data.frame(Field = keys, Definition = vapply(keys, function(k) as.character(x[[k]] %||% "unreported"), character(1)))
    })
    for (collection in c("runs", "occurrences", "obligations", "links", "suggestions")) local({
      key <- collection
      output[[key]] <- shiny::renderTable({shiny::req(state$snapshot); table_page(rs_projection(state$snapshot, key))})
    })
    output$results <- shiny::renderTable({shiny::req(state$snapshot); table_page(rs_projection(state$snapshot, "results", input$verified_only))})
    output$assessments <- shiny::renderTable({shiny::req(state$snapshot); table_page(rs_projection(state$snapshot, "assessments", input$verified_only))})
    output$reports <- shiny::renderTable({shiny::req(state$snapshot); table_page(rs_data(state$snapshot))})
    output$duplicates <- shiny::renderTable({
      shiny::req(state$snapshot)
      x <- state$snapshot$payload$state$duplicate_candidates
      if (!length(x)) return(data.frame(Status = "No candidate duplicate pairs."))
      data.frame(Candidate = vapply(x, .rs_json, character(1)))
    })
    output$vote_status <- shiny::renderTable({
      shiny::req(state$snapshot)
      x <- state$snapshot$payload$state$vote_status
      if (!length(x)) return(data.frame(Status = "No votes recorded."))
      data.frame(Stage = names(x), Votes = vapply(x, function(y) y$n, numeric(1)),
        Mine = vapply(x, function(y) y$mine, logical(1)),
        Details = vapply(x, function(y) if (is.null(y$votes)) "Masked until independent voting permits access" else .rs_json(y$votes), character(1)))
    })
    output$method_status <- shiny::renderText({
      shiny::req(state$snapshot); x <- state$snapshot$payload$state
      paste("Mode:", x$mode, "\u00b7 backward policy:", x$backward, "\u00b7 common baseline:",
        if (is.null(x$baseline)) "open" else "frozen", "\u00b7 forward seeds:", if (is.null(x$forward)) "not frozen" else length(x$forward))
    })
    output$blockers <- shiny::renderTable({
      shiny::req(state$snapshot); x <- state$snapshot$payload$state$outstanding
      data.frame(Type = c(rep("Outstanding work", length(x[[1L]])), rep("Documented gap", length(x[[2L]]))),
        Item = as.character(unlist(x, use.names = FALSE)))
    })
    output$benchmark <- shiny::renderTable({
      shiny::req(state$snapshot); x <- state$snapshot$payload$state$benchmark
      data.frame(Measure = names(x), Value = vapply(x, function(v) if (is.null(v)) "Unavailable" else .rs_json(v), character(1)))
    })
    output$page_image <- shiny::renderImage({
      shiny::req(state$page_file)
      list(src = state$page_file, contentType = "image/png", alt = "Original PDF page. Inspect the indexed anchor table for selectable text.")
    }, deleteFile = FALSE)
    output$parser_status <- shiny::renderText({
      shiny::req(state$index); page <- state$index$pages[[as.integer(input$page)]]
      paste(state$index$engine, "\u00b7 page mode:", page$mode)
    })
    output$anchors <- shiny::renderTable({
      shiny::req(state$index); x <- state$index$pages[[as.integer(input$page)]]$anchors
      if (!length(x)) return(data.frame(Status = "No indexed text; use an exact manual source location."))
      data.frame(Anchor = vapply(x, `[[`, character(1), "id"), Kind = vapply(x, `[[`, character(1), "kind"),
        Text = vapply(x, `[[`, character(1), "text"))
    })
    output$job_status <- shiny::renderText(state$job_status)
    for (name in c("runs", "occurrences", "obligations", "links", "suggestions", "results",
                   "assessments", "reports", "duplicates", "vote_status", "method_status",
                   "blockers", "benchmark", "protocol_table", "export_ui"))
      shiny::outputOptions(output, name, suspendWhenHidden = FALSE)
    session$onSessionEnded(function() { if (!is.null(state$client)) rs_disconnect(state$client); unlink(session_dir, recursive = TRUE) })
  }
  shiny::shinyApp(ui, server, options = list(bookmarkStore = "disable"))
}
run_review_studio <- function(url = "http://127.0.0.1:8020", host = "127.0.0.1", port = NULL,
                              launch.browser = interactive(), ...) {
  .rs_require_shiny()
  shiny::runApp(review_studio_app(url), host = host, port = port, launch.browser = launch.browser, ...)
}
