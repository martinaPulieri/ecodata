#' Connect the input workspace to its repository
#'
#' Each app session passes its own open connection. The module never closes a
#' caller-owned connection. Forms bind version/resource/configuration IDs and a
#' context token; server guards also reject historical or stale revision writes.
#' @param id Shiny module namespace.
#' @param repo Open, session-owned repository handle.
#' @param duplicate_settings Duplicate settings module; defaults to the user-defined
#'   comparison editor. The legacy module can be supplied for compatible tooling.
#' @return List of reactive context/inspection accessors for app composition.
#' @export
workspace_server <- function(id, repo, duplicate_settings=workspace_user_duplicates) {
  shiny::moduleServer(id, function(input, output, session) {
    ns <- session$ns
    state <- shiny::reactiveValues(source_tick = 0L, history_tick = 0L,
      preferred_version = NULL, registered_upload = NULL, inspection = NULL,
      inspection_operation = NULL, notice = NULL, notice_kind = "info")
    tell <- function(text, kind = "success") { state$notice <- text; state$notice_kind <- kind }
    attempt <- function(fn) tryCatch(fn(), error = function(e) tell(paste("Operation not completed:", conditionMessage(e)), "danger"))
    selected_version <- shiny::reactive(workspace_resource_version(repo, input$resource))
    lifecycle <- workspace_lifecycle(input, output, session, repo, state, tell, attempt, selected_version)
    refresh_configs <- function(version, selected = NULL) {
      if (!is.null(selected)) state$config_preference <- selected
      rows <- list_configurations(repo, version)
      choices <- if (nrow(rows)) stats::setNames(rev(rows$config_id), paste0("Revision ", rev(rows$revision), " - ", rev(rows$actor_id))) else character()
      if (is.null(selected) && length(choices)) selected <- choices[[1]]
      shiny::updateSelectInput(session, "config", choices = choices, selected = selected)
    }
    shiny::observeEvent(lifecycle$configurations(), {
      rows <- lifecycle$configurations()
      if (is.null(rows)) return()
      choices <- if (nrow(rows)) stats::setNames(rev(rows$config_id), paste0("Revision ", rev(rows$revision), " - ", rev(rows$actor_id))) else character()
      selected <- shiny::isolate(input$config)
      preferred <- shiny::isolate(state$config_preference)
      if (!is.null(preferred) && preferred %in% choices) selected <- preferred
      if (is.null(selected) || !selected %in% choices) selected <- if (length(choices)) choices[[1]] else character()
      shiny::updateSelectInput(session, "config", choices = choices, selected = selected)
      state$config_preference <- NULL
    }, ignoreNULL = FALSE)
    shiny::observe({
      lifecycle$snapshot()
      files <- workspace_file_inventory(repo, lifecycle$view())
      choices <- stats::setNames(files$resource_id, files$label)
      selected <- shiny::isolate(input$resource)
      preferred <- shiny::isolate(state$preferred_version)
      use_preferred <- !is.null(preferred) && preferred %in% files$version_id
      if (use_preferred) selected <- files$resource_id[match(preferred, files$version_id)]
      if (is.null(selected) || !selected %in% choices) selected <- if (length(choices)) choices[[1]] else character()
      shiny::updateSelectInput(session, "resource", choices = choices, selected = selected)
      if (use_preferred) state$preferred_version <- NULL
    })
    shiny::observeEvent(selected_version(), {
      if (is.null(selected_version()) || !nzchar(selected_version())) {
        shiny::updateSelectInput(session, "config", choices = character())
        return()
      }
      refresh_configs(selected_version())
    }, ignoreNULL = FALSE)
    current_context <- shiny::reactive({
      lifecycle$selected()
      shiny::req(selected_version(), input$resource, input$config)
      manifest <- get_input(repo, selected_version())
      config <- get_configuration(repo, input$config)
      shiny::req(config$version_id == selected_version(), input$resource %in% manifest$resources$resource_id)
      membership <- get_workspace_state(repo, selected_version())
      list(version_id = selected_version(), resource_id = input$resource, config = config,
        workspace_state = membership$state, workspace_revision = membership$revision,
        resource = manifest$resources[manifest$resources$resource_id == input$resource, , drop = FALSE],
        token = hash_text(paste(selected_version(), input$resource, input$config, membership$revision, sep = ":")))
    })
    parser_form_token <- function(ctx) {
      proposal<-state$parser_proposal
      if(!is.null(proposal)&&identical(proposal$token,ctx$token))proposal$form_token else ctx$token
    }
    check_form <- function() {
      if (lifecycle$view() != "active" || !nrow(lifecycle$selected())) stop("The active context has changed. Reload and try again.")
      ctx <- current_context()
      if (!identical(lifecycle$selected()$version_id, ctx$version_id)) stop("The active context has changed")
      if (is.null(input$form_context) || !identical(input$form_context, parser_form_token(ctx))) stop("The form context has changed. Wait for it to load and try again.")
      assert_workspace_active(repo, ctx$version_id, ctx$workspace_revision)
      ctx
    }
    shiny::observeEvent(list(selected_version(), input$resource, input$config), {
      preview <- state$preview_context
      if(!is.null(preview)&&identical(selected_version(),preview$version)&&
         identical(input$resource,preview$resource)&&identical(input$config,preview$config))return()
      state$inspection <- NULL
      state$inspection_operation <- NULL
    }, ignoreNULL = FALSE)
    shiny::observeEvent(lifecycle$selected(), {
      selected<-lifecycle$selected()
      if(nrow(selected)==1L&&identical(selected$workspace_state,"active")&&
         !is.null(state$preview_context)&&identical(selected$version_id,state$preview_context$version))return()
      state$inspection <- NULL
      state$inspection_operation <- NULL
    }, ignoreInit = TRUE)
    shiny::observeEvent(input$register, attempt(function() {
      if (is.null(input$upload)) stop("Select at least one file")
      signature <- hash_text(json_text(as.list(input$upload)))
      if (identical(signature, state$registered_upload)) { tell("These files are already registered. Choose a new upload to register them again.", "info"); return() }
      title <- paste(input$upload$name, collapse = ", ")
      result <- register_uploaded_inputs(repo, input$upload, title, workspace_actor(input))
      state$registered_upload <- signature
      state$preferred_version <- result$version_id
      state$source_tick <- state$source_tick + 1L
      shiny::updateTabsetPanel(session,"view",selected="config")
      tell("Inputs registered. Original files are preserved; you can configure how they are read.")
    }))
    shiny::observeEvent(input$refresh, {
      state$source_tick <- state$source_tick + 1L
      state$history_tick <- state$history_tick + 1L
      if (!is.null(selected_version()) && nzchar(selected_version())) refresh_configs(selected_version())
    })
    shiny::observeEvent(input$init_config, attempt(function() {
      shiny::req(selected_version())
      row <- lifecycle$selected()
      if (lifecycle$view() != "active" || nrow(row) != 1L || !identical(selected_version(), row$version_id)) stop("Select an active version")
      check_workspace_click(input$init_config, row$version_id, row$workspace_revision)
      cfg <- save_configuration(repo, row$version_id, actor_id = workspace_actor(input), expected_workspace_revision = input$init_config$revision)
      refresh_configs(selected_version(), cfg$config_id)
      tell("Initial configuration saved.")
    }))
    shiny::observeEvent(input$save, attempt(function() {
      ctx <- check_form()
      revisions <- list_configurations(repo, ctx$version_id)
      if (ctx$config$config_id != utils::tail(revisions$config_id, 1)) stop("The selected revision is historical: select the latest revision before saving.")
      parsers <- ctx$config$parsers
      proposal<-state$parser_proposal
      if(is.null(proposal)||!identical(proposal$token,ctx$token))proposal<-NULL
      archive<-tolower(tools::file_ext(ctx$resource$original_name))=="zip"
      if(!archive)parsers[[ctx$resource_id]] <- parser_form_settings(input,if(is.null(proposal))parsers[[ctx$resource_id]] else proposal$parser)
      evidence<-ctx$config$parser_detection
      if(is.null(evidence))evidence<-list()
      if(!is.null(proposal))evidence[[ctx$resource_id]]<-proposal$evidence
      receipts<-clarification_receipts(ctx$config)
      if(!archive)receipts<-c(receipts,list(list(contract_version="clarification-answer-1.0",
        question_id=new_id(repo,"reading_confirmation"),question_key=paste("parser",ctx$resource_id,"settings",sep=":"),
        type="parser",version_id=ctx$version_id,base_config_id=ctx$config$config_id,resource_id=ctx$resource_id,
        source_sha256=ctx$resource$sha256,answer=parsers[[ctx$resource_id]],applied_value=parsers[[ctx$resource_id]],
        approved=TRUE,actor_id=workspace_actor(input),evidence="Reading settings confirmed with Save and generate preview",approved_at=utc_now())))
      state$inspection<-NULL;state$inspection_operation<-NULL
      saved <- save_configuration(repo, ctx$version_id, parsers = parsers, metadata = ctx$config$metadata,
        schema = ctx$config$schema, parser_detection = evidence,
        expected_revision = ctx$config$revision, actor_id = workspace_actor(input), expected_workspace_revision = ctx$workspace_revision,
        clarifications=receipts)
      state$preview_context<-list(version=ctx$version_id,resource=ctx$resource_id,config=saved$config_id)
      refresh_configs(ctx$version_id, saved$config_id)
      state$source_tick <- state$source_tick + 1L
      on.exit({state$history_tick<-state$history_tick+1L},add=TRUE)
      result<-run_workspace_inspection(repo,ctx$version_id,saved$config_id,workspace_actor(input),ctx$workspace_revision)
      state$inspection<-result$inspection;state$inspection_operation<-result$operation_id
      feedback<-preview_feedback(result$inspection,ctx$resource_id,paste("Revision",saved$revision,"saved."))
      tell(feedback$message,feedback$kind)
    }))
    shiny::observeEvent(input$detect, attempt(function() {
      ctx <- check_form()
      if(ctx$config$config_id!=utils::tail(list_configurations(repo,ctx$version_id)$config_id,1))stop("Select the latest revision before detection")
      if(!is_standalone_table(ctx$resource$original_name))stop("Review archive member settings under Validation")
      previous<-state$parser_proposal
      if(is.null(previous)||!identical(previous$token,ctx$token))previous<-NULL
      settings<-parser_form_settings(input,if(is.null(previous))ctx$config$parsers[[ctx$resource_id]] else previous$parser)
      manual<-parser_explicit_fields(ctx$config,ctx$resource_id,settings,previous)
      verified<-verify_input(repo,ctx$version_id)
      if(!verified$ok)stop("Input integrity failed before detection")
      resource<-verified$resources[verified$resources$resource_id==ctx$resource_id,,drop=FALSE]
      detected<-detect_parser(resource$owned_path,resource$original_name,settings=settings,manual_fields=manual)
      if(!verify_input(repo,ctx$version_id)$ok)stop("Input integrity changed during detection")
      detected$resource_sha256<-resource$sha256;detected$detected_at<-utc_now()
      state$parser_proposal<-list(token=ctx$token,form_token=hash_text(paste(ctx$token,new_id(repo,"reading_draft"),sep=":")),
        parser=detected$parser,evidence=detected,manual_fields=as.list(manual))
      state$inspection<-NULL;state$inspection_operation<-NULL;state$preview_context<-NULL
      tell("Detection proposals updated; not saved. Review the visible settings, then use Save and generate preview.","info")
    }))
    shiny::observeEvent(input$inspect, attempt(function() {
      ctx <- check_form()
      # A rerun cannot keep presenting a prior success if the new attempt fails.
      state$inspection <- NULL
      state$inspection_operation <- NULL
      on.exit({ state$history_tick <- state$history_tick + 1L }, add = TRUE)
      result <- run_workspace_inspection(repo, ctx$version_id, ctx$config$config_id, workspace_actor(input), ctx$workspace_revision)
      state$inspection <- result$inspection
      state$inspection_operation <- result$operation_id
      state$preview_context<-list(version=ctx$version_id,resource=ctx$resource_id,config=ctx$config$config_id)
      shiny::updateTabsetPanel(session, "view", selected = "config")
      feedback<-preview_feedback(result$inspection,ctx$resource_id,"Preview attempt recorded in history.")
      tell(feedback$message,feedback$kind)
    }))
    output$notice <- shiny::renderUI({
      if (!is.null(state$notice)) shiny::div(class = paste0("alert alert-", state$notice_kind), role = "status", state$notice)
    })
    output$resource_summary <- shiny::renderUI({
      if (!nrow(lifecycle$selected())) return(workspace_empty("No file selected", "Upload local files or select a registered file."))
      if (is.null(selected_version()) || !nzchar(selected_version()) || is.null(input$resource) || !nzchar(input$resource)) return(workspace_empty("Start with your files", "Upload one or more files or select a registered version."))
      x <- get_input(repo, selected_version())$resources
      x <- x[x$resource_id == input$resource, , drop = FALSE]
      shiny::req(nrow(x) == 1L)
      shiny::tagList(shiny::div(class = "file-title", shiny::span(class = "file-icon", shiny::icon("file-lines")),
        shiny::div(shiny::div(class = "file-name", x$original_name), shiny::div(class = "meta-line", paste(format(x$size_bytes, big.mark = " ", scientific = FALSE), "bytes - Registered original copy")))),
        shiny::span(class = "pill", paste("Acquisition:", x$acquisition_status)), shiny::span(class = "pill", "Original values preserved"),
        shiny::tags$details(class = "context-details", shiny::tags$summary("Identifiers and SHA-256 fingerprint"),
          shiny::p(shiny::tags$code(x$resource_id)), shiny::p(shiny::tags$code(x$sha256))))
    })
    output$parser_form <- shiny::renderUI({
      lifecycle$configurations()
      if (!nrow(lifecycle$selected())) return(NULL)
      shiny::req(selected_version())
      membership <- get_workspace_state(repo, selected_version())
      if (membership$state == "removed") {
        rows <- list_configurations(repo, selected_version())
        details <- if (nrow(rows)) {
          ctx <- current_context()
          p <- ctx$config$parsers[[ctx$resource_id]]
          if (tolower(tools::file_ext(ctx$resource$original_name)) == "zip") shiny::p("ZIP archives with meta.xml use their descriptor. For other ZIP archives, review and approve each table's settings under Validation.")
          else shiny::p(paste("Encoding:", p$encoding, "- Delimiter:", if (p$delimiter == "\t") "tab" else p$delimiter,
            "- Decimal mark:", p$decimal_mark, "- Text quoting:", p$quote))
        } else shiny::p("No configuration recorded.")
        return(shiny::tagList(shiny::div(class = "alert alert-info",
          "Removed version: read-only access. Configurations and history are preserved. Restore the version to generate previews or save changes."), details))
      }
      if (!nrow(list_configurations(repo, selected_version()))) return(shiny::tagList(shiny::p("No configuration available."),
        workspace_bound_button(ns, "init_config", "Create initial configuration", selected_version(), membership$revision)))
      ctx <- current_context()
      p <- ctx$config$parsers[[ctx$resource_id]]
      proposal<-state$parser_proposal
      if(is.null(proposal)||!identical(proposal$token,ctx$token))proposal<-NULL
      if(!is.null(proposal))p<-proposal$parser
      historical <- ctx$config$config_id != utils::tail(list_configurations(repo, ctx$version_id)$config_id, 1)
      archive <- tolower(tools::file_ext(ctx$resource$original_name)) == "zip"
      tabular <- is_standalone_table(ctx$resource$original_name)
      detection <- ctx$config$parser_detection[[ctx$resource_id]]
      if(!is.null(proposal))detection<-proposal$evidence
      labels<-c(delimiter="Delimiter",encoding="Encoding",decimal_mark="Declared decimal mark",quote="Text quoting")
      fields <- if (archive) shiny::div(class = "alert alert-info", "ZIP archives with meta.xml use their descriptor. For other ZIP archives, review and approve each table's settings under Validation.") else shiny::div(class = "parser-grid",
        lapply(names(labels),function(key)shiny::div(
          shiny::selectInput(ns(key),labels[[key]],choices=parser_dropdown_choices(key,detection),selected=p[[key]]),
          parser_dropdown_help(key,detection,p))))
      shiny::tagList(shiny::div(style = "display:none", shiny::textInput(ns("form_context"), NULL, value = parser_form_token(ctx))),
        if (historical) shiny::div(class = "alert alert-info", "You are viewing a historical revision. Changes cannot be saved from this view."),
        if(!is.null(proposal))shiny::p(class="field-help","Unsaved detection draft. Save and generate preview confirms the visible reading settings."),
        fields, shiny::p(class = "field-help", "Settings describe how the file is read. Numbers and dates remain text in the preview."),
        shiny::div(class = "action-row", if (!historical) shiny::actionButton(ns("save"), "Save and generate preview", icon = shiny::icon("floppy-disk"), class = "btn-primary"),
          if (!historical && tabular) shiny::actionButton(ns("detect"), "Detect format", icon = shiny::icon("wand-magic-sparkles"), class = "btn-outline-secondary"),
          if(historical)shiny::actionButton(ns("inspect"), "Preview saved revision", icon = shiny::icon("table"), class = "btn-outline-secondary")))
    })
    selected_preview <- shiny::reactive({
      shiny::req(state$inspection, input$resource)
      matches <- Filter(function(x) identical(x$resource_id, input$resource), state$inspection$resources)
      shiny::req(length(matches) == 1L)
      matches[[1]]
    })
    output$preview_summary <- shiny::renderUI({
      if (is.null(state$inspection)) return(workspace_empty("Preview", "Save the reading configuration to display a preview here."))
      x <- selected_preview()
      cfg <- get_configuration(repo, state$inspection$config_id)
      shiny::tagList(shiny::h2("Data as read"), shiny::span(class = "pill", paste("Revision", cfg$revision)),
        shiny::p(class = "muted", "Up to 20 rows per table. No numeric or date conversions."),
        if (x$status != "ready") shiny::div(class = "alert alert-warning", x$diagnostic),
        if(length(x$table_outcomes))shiny::tags$table(class="table table-sm",shiny::tags$thead(shiny::tags$tr(
          lapply(c("Table","Reading status","Explanation"),shiny::tags$th))),
          shiny::tags$tbody(lapply(x$table_outcomes,function(t)shiny::tags$tr(lapply(list(t$member,t$status,t$reason),shiny::tags$td))))),
        if(x$status!="ready"&&is_standalone_table(current_context()$resource$original_name))
          shiny::div(class="alert alert-info",parser_settings_label(cfg$parsers[[input$resource]]),
            shiny::p("Review Encoding first for decoding errors; review Delimiter and Text quoting for field-count or quote errors. Then save and generate the preview again. Original data is unchanged.")),
        shiny::tags$details(class = "context-details", shiny::tags$summary("Preview context"), shiny::p(shiny::tags$code(state$inspection$config_id)), shiny::p(shiny::tags$code(state$inspection_operation))))
    })
    output$table_selector <- shiny::renderUI({
      x <- selected_preview()
      if (length(x$tables)) shiny::selectInput(ns("table"), "Table", choices = stats::setNames(seq_along(x$tables), vapply(x$tables, function(t) if (is.null(t$member)) "Main table" else t$member, character(1))))
    })
    output$preview_table <- shiny::renderTable({
      x <- selected_preview()
      shiny::req(length(x$tables) > 0L)
      index <- suppressWarnings(as.integer(input$table))
      if (length(index) != 1L || is.na(index) || index < 1L || index > length(x$tables)) index <- 1L
      x$tables[[index]]$preview
    }, striped = TRUE, bordered = FALSE, spacing = "s", rownames = FALSE)
    shiny::observe({
      state$history_tick
      rows <- lifecycle$operations()
      choices <- stats::setNames(rev(rows$operation_id), paste(rev(rows$created_at), rev(rows$status)))
      selected <- shiny::isolate(input$operation)
      if (is.null(selected) || !selected %in% choices) selected <- if (length(choices)) choices[[1]] else character()
      shiny::updateSelectInput(session, "operation", choices = choices, selected = selected)
    })
    output$history_table <- shiny::renderTable({
      state$history_tick
      rows <- lifecycle$operations()
      if (!nrow(rows)) return(data.frame(Information = "No preview or validation has been generated yet."))
      data.frame(Date = rev(rows$created_at), Activity = ifelse(rev(rows$operation_type)=="validation","Validation","Preview"), Status = rev(rows$status), check.names = FALSE)
    }, striped = TRUE, rownames = FALSE)
    output$operation_summary <- shiny::renderUI({
      shiny::req(input$operation)
      op <- get_operation(repo, input$operation)
      shiny::div(class = "context-details", shiny::p(paste("Revision", op$configuration$revision, "- Operator:", op$operation$actor_id)),
        shiny::p(shiny::tags$code(op$operation$version_id)), shiny::p(shiny::tags$code(op$operation$config_id)))
    })
    output$events_table <- shiny::renderTable({
      lifecycle$operations()
      shiny::req(input$operation)
      events <- get_operation(repo, input$operation)$events
      data.frame(Step = events$sequence, Status = events$status, Date = events$created_at, Operator = events$actor_id)
    }, striped = TRUE, rownames = FALSE)
    # Keep context tokens current while the operator uses another tab.
    shiny::outputOptions(output,"parser_form",suspendWhenHidden=FALSE)
    clarification <- workspace_clarifications(input,output,session,repo,current_context,
      check_form,state,refresh_configs,tell,attempt)
    validation <- workspace_validation(input,output,session,repo,current_context,state,tell,attempt)
    date_information <- workspace_date_information(input,output,session,repo,current_context,
      check_form,state,refresh_configs,tell,attempt,validation)
    geography_information <- workspace_geographic_information(input,output,session,repo,current_context,
      check_form,state,refresh_configs,tell,attempt,shiny::reactive(date_information$local$request))
    scientific_information <- duplicate_settings(input,output,session,repo,current_context,
      shiny::reactive(date_information$local$request),state)
    list(context = current_context, inspection = shiny::reactive(state$inspection),validation=validation)
  })
}

workspace_empty <- function(title, detail) shiny::div(class = "empty-state", shiny::icon("seedling"), shiny::h3(title), shiny::p(detail))
