#' Connect the input workspace to its repository
#'
#' Each app session passes its own open connection. The module never closes a
#' caller-owned connection. Forms bind version/resource/configuration IDs and a
#' context token; server guards also reject historical or stale revision writes.
#' @param id Shiny module namespace.
#' @param repo Open, session-owned repository handle.
#' @return List of reactive context/inspection accessors for app composition.
#' @export
workspace_server <- function(id, repo) {
  shiny::moduleServer(id, function(input, output, session) {
    ns <- session$ns
    state <- shiny::reactiveValues(source_tick = 0L, history_tick = 0L,
      preferred_version = NULL, registered_upload = NULL, inspection = NULL,
      inspection_operation = NULL, notice = NULL, notice_kind = "info",
      adding_dataset=FALSE,upload_revision=0L,ignored_upload=NULL)
    feedback <- workspace_action_feedback(state, output, session)
    tell <- feedback$tell
    attempt <- feedback$attempt
    job_feedback_target <- NULL
    jobs<-workspace_task_controller(repo,session,function(e)tell(paste("Operation not completed:",conditionMessage(e)),"danger",job_feedback_target),
      function(){state$source_tick<-state$source_tick+1L;state$history_tick<-state$history_tick+1L})
    start_job <- function(target, ...) {
      if (!jobs$busy()) job_feedback_target <<- target
      jobs$start(...)
    }
    shiny::observe({if(jobs$busy()){shiny::invalidateLater(300,session);shiny::isolate(jobs$poll())}})
    task_current<-function(ctx)identical(tryCatch(current_context()$token,error=function(e)NULL),ctx$token)
    selected_version <- shiny::reactive({
      if(isTRUE(state$adding_dataset))NULL else workspace_resource_version(repo,input$resource)
    })
    shiny::observeEvent(input$resource,{
      if(isTRUE(state$adding_dataset)&&!is.null(input$resource)&&nzchar(input$resource))state$adding_dataset<-FALSE
    },ignoreInit=TRUE,priority=100)
    # Each fresh control has its own input ID so late uploads from retired
    # controls cannot enter the new registration workflow.
    upload_input_id<-shiny::reactive({
      if(state$upload_revision==0L)"upload" else paste0("upload_",state$upload_revision)
    })
    current_upload<-shiny::reactive(input[[upload_input_id()]])
    output$upload_control<-shiny::renderUI({
      revision<-state$upload_revision
      shiny::tagList(shiny::fileInput(ns(upload_input_id()),"Local files",multiple=TRUE,
        buttonLabel="Choose files",placeholder="CSV, TSV, TXT or ZIP"),
        if(revision>0L)shiny::tags$script(shiny::HTML(paste0(
          "Shiny.setInputValue(",json_text(ns(upload_input_id())),",null,{priority:'event'});",
          "Shiny.setInputValue(",json_text(ns("resource")),",'',{priority:'event'});",
          "Shiny.setInputValue(",json_text(ns("config")),",null,{priority:'event'});",
          "var box=document.getElementById(",json_text(ns("upload_control")),");if(box)box.scrollIntoView({block:'center'});",
          "var e=document.getElementById(",json_text(ns(upload_input_id())),");if(e)e.focus({preventScroll:true});"))))
    })
    begin_new_dataset<-function(){
      if(jobs$busy())stop("Wait for the current workspace operation to finish before adding a dataset")
      state$ignored_upload<-if(is.null(current_upload()))NULL else hash_text(json_text(as.list(current_upload())))
      state$adding_dataset<-TRUE;state$upload_revision<-state$upload_revision+1L
      state$preferred_version<-NULL;state$config_preference<-NULL
      state$inspection<-NULL;state$inspection_operation<-NULL;state$preview_context<-NULL;state$parser_proposal<-NULL
      state$validation_watch<-NULL;state$validation_preferred<-NULL
      shiny::updateSelectInput(session,"config",choices=character(),selected=character())
      shiny::updateCheckboxGroupInput(session,"validation_families",selected=character())
      state$source_tick<-state$source_tick+1L
      bslib::nav_select("page",selected="validation",session=session)
      shiny::updateTabsetPanel(session,"view",selected="config")
      tell("Upload and register files to begin a new validation. Existing datasets remain available.","info","register")
    }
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
    resource_select_state<-NULL
    shiny::observe({
      lifecycle$snapshot()
      files <- workspace_file_inventory(repo, lifecycle$view())
      choices <- stats::setNames(files$resource_id, files$label)
      if(isTRUE(state$adding_dataset))choices<-c("Choose a registered dataset"="",choices)
      selected <- input$resource
      preferred <- state$preferred_version
      use_preferred <- !is.null(preferred) && preferred %in% files$version_id
      if (use_preferred) selected <- files$resource_id[match(preferred, files$version_id)]
      if(isTRUE(state$adding_dataset))selected<-"" else
        if (is.null(selected) || !selected %in% choices) selected <- if (length(choices)) choices[[1]] else character()
      selection<-list(choices=choices,selected=selected)
      if(!identical(selection,resource_select_state)) {
        shiny::updateSelectInput(session,"resource",choices=choices,selected=selected)
        resource_select_state<<-selection
      }
      # A background write may already be visible in the cached inventory.
      # Keep the explicit version preference until the browser echoes it back.
      if(use_preferred&&identical(input$resource,selected))state$preferred_version<-NULL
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
    shiny::observeEvent(input$register, attempt(target="register", function() {
      if (is.null(current_upload())) stop("Select at least one file")
      signature <- hash_text(json_text(as.list(current_upload())))
      if(identical(signature,state$ignored_upload))stop("Choose files for the new dataset before registering")
      if (identical(signature, state$registered_upload)) { tell("These files are already registered. Choose a new upload to register them again.", "info"); return() }
      title <- paste(current_upload()$name, collapse = ", ")
      selection<-list(resource=input$resource,config=input$config)
      tell("Registering inputs and detecting reading settings...","info")
      start_job("register","register",list(upload=current_upload(),title=title,actor=workspace_actor(input)),
        function()identical(signature,hash_text(json_text(as.list(current_upload()))))&&
          identical(selection,list(resource=input$resource,config=input$config)),function(result){
          state$registered_upload<-signature;state$preferred_version<-result$version_id
          state$adding_dataset<-FALSE;state$ignored_upload<-NULL
          state$source_tick<-state$source_tick+1L
          shiny::updateTabsetPanel(session,"view",selected="config")
          tell("Inputs registered. Original files are preserved; you can configure how they are read.",target="register")
        },mutating=TRUE)
    }))
    shiny::observeEvent(input$init_config, attempt(target="init_config", function() {
      shiny::req(selected_version())
      row <- lifecycle$selected()
      if (lifecycle$view() != "active" || nrow(row) != 1L || !identical(selected_version(), row$version_id)) stop("Select an active version")
      check_workspace_click(input$init_config, row$version_id, row$workspace_revision)
      cfg <- save_configuration(repo, row$version_id, actor_id = workspace_actor(input), expected_workspace_revision = input$init_config$revision)
      refresh_configs(selected_version(), cfg$config_id)
      tell("Initial configuration saved.")
    }))
    shiny::observeEvent(input$save, attempt(target="save", function() {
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
      configuration<-list(version_id=ctx$version_id,parsers=parsers,metadata=ctx$config$metadata,
        schema = ctx$config$schema, parser_detection = evidence,
        expected_revision = ctx$config$revision, actor_id = workspace_actor(input), expected_workspace_revision = ctx$workspace_revision,
        clarifications=receipts)
      tell("Saving reading settings and generating preview...","info")
      start_job("save","save_preview",list(context=ctx,actor=workspace_actor(input),configuration=configuration),
        function()task_current(ctx),function(result){
          saved<-result$saved
          state$preview_context<-list(version=ctx$version_id,resource=ctx$resource_id,config=saved$config_id)
          refresh_configs(ctx$version_id,saved$config_id)
          state$source_tick<-state$source_tick+1L
          state$inspection<-result$inspection;state$inspection_operation<-result$operation_id
          feedback<-preview_feedback(result$inspection,ctx$resource_id,paste("Revision",saved$revision,"saved."))
          tell(feedback$message,feedback$kind,"save")
        },mutating=TRUE)
    }))
    shiny::observeEvent(input$detect, attempt(target="detect", function() {
      ctx <- check_form()
      if(ctx$config$config_id!=utils::tail(list_configurations(repo,ctx$version_id)$config_id,1))stop("Select the latest revision before detection")
      if(!is_standalone_table(ctx$resource$original_name))stop("Review archive member settings under Validation")
      previous<-state$parser_proposal
      if(is.null(previous)||!identical(previous$token,ctx$token))previous<-NULL
      settings<-parser_form_settings(input,if(is.null(previous))ctx$config$parsers[[ctx$resource_id]] else previous$parser)
      manual<-parser_explicit_fields(ctx$config,ctx$resource_id,settings,previous)
      tell("Detecting reading settings...","info")
      start_job("detect","detect",list(context=ctx,actor=workspace_actor(input),settings=settings,manual=manual),
        function()task_current(ctx)&&identical(ctx$config$config_id,utils::tail(list_configurations(repo,ctx$version_id)$config_id,1))&&
          identical(settings,parser_form_settings(input,if(is.null(previous))ctx$config$parsers[[ctx$resource_id]] else previous$parser)),function(detected){
          state$parser_proposal<-list(token=ctx$token,form_token=hash_text(paste(ctx$token,new_id(repo,"reading_draft"),sep=":")),
            parser=detected$parser,evidence=detected,manual_fields=as.list(manual))
          state$inspection<-NULL;state$inspection_operation<-NULL;state$preview_context<-NULL
          tell("Detection proposals updated; not saved. Review the visible settings, then use Save and generate preview.","info","detect")
        })
    }))
    shiny::observeEvent(input$inspect, attempt(target="inspect", function() {
      ctx <- check_form()
      # A rerun cannot keep presenting a prior success if the new attempt fails.
      state$inspection <- NULL
      state$inspection_operation <- NULL
      tell("Generating preview...","info")
      start_job("inspect","inspect",list(context=ctx,actor=workspace_actor(input)),function()task_current(ctx),function(result){
        state$inspection<-result$inspection;state$inspection_operation<-result$operation_id
        state$preview_context<-list(version=ctx$version_id,resource=ctx$resource_id,config=ctx$config$config_id)
        shiny::updateTabsetPanel(session,"view",selected="config")
        feedback<-preview_feedback(result$inspection,ctx$resource_id,"Preview attempt recorded in history.")
        tell(feedback$message,feedback$kind,"inspect")
      },mutating=TRUE)
    }))
    output$resource_summary <- shiny::renderUI({
      if (!nrow(lifecycle$selected()) || is.null(selected_version()) || !nzchar(selected_version()) ||
          is.null(input$resource) || !nzchar(input$resource)) return(shiny::h2("Reading configuration"))
      x <- get_input(repo, selected_version())$resources
      x <- x[x$resource_id == input$resource, , drop = FALSE]
      shiny::req(nrow(x) == 1L)
      shiny::h2(paste("Reading configuration for", x$original_name))
    })
    output$new_dataset_prompt<-shiny::renderUI({
      if(is.null(selected_version()))shiny::p(class="field-help","Upload and register files to configure a new dataset, or choose a registered dataset above.")
    })
    output$parser_form <- shiny::renderUI({
      lifecycle$configurations()
      if(is.null(selected_version()))return(NULL)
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
      if (is.null(state$inspection)) return(NULL)
      x <- selected_preview()
      if (identical(x$status, "ready")) return(NULL)
      cfg <- get_configuration(repo, state$inspection$config_id)
      shiny::tagList(shiny::div(class = "alert alert-warning", x$diagnostic),
        if(length(x$table_outcomes))shiny::tags$table(class="table table-sm",shiny::tags$thead(shiny::tags$tr(
          lapply(c("Table","Reading status","Explanation"),shiny::tags$th))),
          shiny::tags$tbody(lapply(x$table_outcomes,function(t)shiny::tags$tr(lapply(list(t$member,t$status,t$reason),shiny::tags$td))))),
        if(x$status!="ready"&&is_standalone_table(current_context()$resource$original_name))
          shiny::div(class="alert alert-info",parser_settings_label(cfg$parsers[[input$resource]]),
            shiny::p("Review Encoding first for decoding errors; review Delimiter and Text quoting for field-count or quote errors. Then save and generate the preview again. Original data is unchanged.")))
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
      utils::head(x$tables[[index]]$preview, 10L)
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
    duplicate_information <- workspace_user_duplicates(input,output,session,repo,current_context,
      shiny::reactive(date_information$local$request),state)
    unit_information <- unit_overview_server("units",repo,current_context,check_form,
      enabled=shiny::reactive("units"%in%input$validation_families),
      preparation=shiny::reactive({
        if(date_information$local$status!="ready")return(NULL)
        date_information$local$request$preparation
      }))
    state$unit_overview_ready<-unit_information$ready
    state$unit_overview_preparation<-unit_information$preparation
    state$unit_overview_collect<-function()unit_information$collect(workspace_actor(input))
    category_information <- category_information_server("categories",repo,current_context,check_form,
      prepared_request=shiny::reactive(date_information$local$request),
      enabled=shiny::reactive("categories"%in%input$validation_families))
    state$category_collect<-category_information$collect
    taxonomy_information <- taxonomy_information_server("taxonomy",repo,current_context,check_form,
      prepared_request=shiny::reactive(date_information$local$request),
      enabled=shiny::reactive("taxonomy"%in%input$validation_families))
    state$taxonomy_collect<-taxonomy_information$collect
    state$taxonomy_review_draft<-taxonomy_information$review_draft
    state$taxonomy_review_confirm<-taxonomy_information$review_confirm
    guided_review <- workspace_guided_review(input,output,session,current_context,state,date_information)
    cleaning <- cleaning_server("cleaning",repo,current_context,
      active=shiny::reactive(identical(input$view,"cleaning")),
      validation_id=shiny::reactive({
        request<-validation$cleaning_request()
        if(!is.null(request)&&identical(request$token,current_context()$token))return(request$operation_id)
        run<-validation$local$selected_run;if(is.null(run))NULL else run$operation_id
      }),
      on_applied=function(result){
        state$source_tick<-state$source_tick+1L;state$history_tick<-state$history_tick+1L
        tell(if(is.null(result$validation_error))"Selected corrections saved to a new version. Revalidation requested; further cleaning rounds remain available." else
          paste("Changes saved. Revalidation needs attention:",result$validation_error),"info","cleaning-apply")
      },on_results=function(result){
        if(!is.null(result$version_id)) {
          state$preferred_version<-result$version_id;state$config_preference<-result$config_id
          state$source_tick<-state$source_tick+1L
        }
        if(!is.null(result$operation_id))state$validation_preferred<-result$operation_id
        shiny::updateTabsetPanel(session,"view",selected="results")
      },on_new_dataset=begin_new_dataset,on_next=function(){
        bslib::nav_select("page",selected="validation",session=session)
        shiny::updateTabsetPanel(session,"view",selected="selection")
      })
    handoff<-harmonisation_selection_server("handoff",repo,navigate=function(page){
      if(identical(page,"selection")) {
        bslib::nav_select("page",selected="validation",session=session)
        shiny::updateTabsetPanel(session,"view",selected="selection")
      } else bslib::nav_select("page",selected="harmonisation",session=session)
    },actor=function()workspace_actor(input),refresh=shiny::reactive(state$source_tick))
    list(context = current_context, inspection = shiny::reactive(state$inspection),validation=validation,cleaning=cleaning,handoff=handoff)
  })
}

workspace_empty <- function(title, detail) shiny::div(class = "empty-state", shiny::icon("seedling"), shiny::h3(title), shiny::p(detail))
