date_structure_roles <- function(structure) {
  switch(if(is.null(structure)) "single" else structure,
    split=c("day","month","year"), `split-month-year`=c("month","year"),
    `split-year`="year", character())
}

date_mapping_structure <- function(mapping) {
  if(setequal(names(mapping$columns), "value")) "single" else
    if(length(mapping$columns)==3L) "split" else
      if(length(mapping$columns)==2L) "split-month-year" else "split-year"
}

# Approved date workflow. Background preparation never shares a SQLite handle.
workspace_date_information <- function(input,output,session,repo,current_context,
  check_form,state,refresh_configs,tell,attempt,validation) {
  ns<-session$ns
  local<-shiny::reactiveValues(request=NULL,token=NULL,process=NULL,status="idle",
    error=NULL,request_id=NULL,submitted=FALSE,operation=NULL)
  format_id<-function(i,j)paste0("info_format_",i,"_",j,"_",substr(hash_text(local$request_id),1,10))
  stop_worker<-function(){p<-shiny::isolate(local$process);if(!is.null(p)&&p$is_alive())p$kill();local$process<-NULL}
  session$onSessionEnded(stop_worker)
  shiny::observeEvent(current_context()$token,{
    stop_worker();local$request<-NULL;local$status<-"idle";local$error<-NULL
    local$token<-current_context()$token;local$request_id<-new_id(repo,"date_workflow")
    local$submitted<-FALSE
  },ignoreInit=FALSE)
  tables<-shiny::reactive({shiny::req(local$request);ctx<-current_context()
    Filter(function(t)t$resource_id==ctx$resource_id,local$request$preparation$tables)})
  output$date_next<-shiny::renderUI({
    ctx<-current_context()
    latest<-utils::tail(list_configurations(repo,ctx$version_id)$config_id,1)
    ready<-!is.null(state$inspection)&&identical(state$inspection$config_id,ctx$config$config_id)
    shiny::div(class="workflow-bottom",validation_bound_button(ns,"date_next","Next",
      list(token=ctx$token),!ready||ctx$workspace_state!="active"||ctx$config$config_id!=latest||local$status=="checking"))
  })
  begin<-function(){
    ctx<-check_form()
    if(!identical(input$date_next$token,ctx$token))stop("The Next button context has changed")
    if(is.null(state$inspection)||!identical(state$inspection$config_id,ctx$config$config_id))stop("Save and generate the preview first")
    clarification_context(repo,list(contract_version="clarification-questions-1.0",version_id=ctx$version_id,
      config_id=ctx$config$config_id,config_hash=ctx$config$context_hash,workspace_revision=ctx$workspace_revision))
    stop_worker();local$request<-NULL;local$error<-NULL;local$status<-"checking";local$token<-ctx$token
    local$request_id<-new_id(repo,"date_workflow");local$submitted<-FALSE
    shiny::updateTabsetPanel(session,"view",selected="clarifications")
    session$onFlushed(function(){session$sendCustomMessage("ecodata-scroll",ns("date_information_panel"))},once=TRUE)
    local$process<-tryCatch(start_date_information_worker(repo,ctx),error=function(e){
      local$status<-"failed";local$error<-conditionMessage(e);stop(e)})
  }
  shiny::observeEvent(input$date_next,attempt(begin))
  poll<-function(){
    p<-local$process
    if(is.null(p)||p$is_alive())return(invisible(FALSE))
    local$process<-NULL
    result<-tryCatch(p$get_result(),error=identity)
    if(!identical(local$token,current_context()$token))return(invisible(FALSE))
    if(inherits(result,"error")){local$status<-"failed";local$error<-conditionMessage(result);return(invisible(FALSE))}
    local$request<-result;local$status<-"ready";invisible(TRUE)
  }
  shiny::observe({shiny::invalidateLater(300,session);current_context();shiny::isolate(poll())})
  output$date_information_panel<-shiny::renderUI({
    ctx<-current_context()
    content<-if(local$status=="checking")shiny::tagList(
      shiny::p(role="status","Checking missing information: reading tables and inspecting date formats..."),
      shiny::div(class="progress",role="progressbar",`aria-label`="Checking missing information",
        `aria-valuetext`="In progress; total duration is unknown",
        shiny::div(class="progress-bar progress-bar-striped progress-bar-animated active",style="width:100%"))) else
      if(local$status=="failed")shiny::div(class="alert alert-danger",role="alert",local$error,
        shiny::p("Return to Data and configuration, correct the reading settings and select Next again.")) else
      if(is.null(local$request)) {
        run<-validation$local$active_run
        if(!is.null(run)&&run$status%in%c("queued","running"))shiny::p("Validation is running. Follow its progress below.") else
          shiny::p("Save and generate a preview under Data and configuration, then select Next to review required information.")
      } else {
        ts<-tables()
        shiny::tagList(shiny::p(class="muted","Information check complete. Review fields needed for your selected checks."),
          shiny::h3("Required information"),shiny::tags$ul(class="date-requirements",lapply(seq_along(ts),function(i){
            t<-ts[[i]];label<-if(is.null(t$member))ctx$resource$original_name else t$member
            if(t$status!="complete")return(shiny::tags$li(shiny::strong(label),shiny::p(t$reason),
              shiny::p("Correct the source or reading settings. This table cannot be validated yet.")))
            saved<-Filter(function(m)identical(m$table$table_id,t$table_id)&&!is.null(m$declared_pattern),ctx$config$validation_spec$date_mappings)
            selected<-unlist(lapply(saved,function(m)if(setequal(names(m$columns),"value"))as.character(m$columns$value$position) else NULL),use.names=FALSE)
            split_saved<-Filter(function(m)!setequal(names(m$columns),"value"),saved)
            hints<-local$request$date_fields[[match(t$table_id,vapply(local$request$date_fields,`[[`,character(1),"table_id"))]]
            suggestions<-hints$suggestions
            shiny::tags$li(shiny::strong(label),
              if(date_mapping_ui_conflict(ctx$config,t$table_id))shiny::p(class="alert alert-warning",
                "Multiple saved date groups cannot be edited together in this form. Running an incomplete replacement is blocked to preserve the saved groups."),
              if(length(saved))shiny::p(class="field-help",paste("Previously saved date columns and formats loaded from revision",ctx$config$revision,". Review the selections before running validation.")),
              shiny::selectInput(ns(paste0("info_structure_",i)),"Date structure",c("No date fields"="none","Single field(s)"="single","Separate day, month and year"="split","Separate month and year"="split-month-year","Year only"="split-year"),
                selected=if(length(split_saved)&&!length(selected))date_mapping_structure(split_saved[[1]]) else "single"),
              shiny::conditionalPanel(sprintf("input['%s'] === 'single'",ns(paste0("info_structure_",i))),
                shiny::selectInput(ns(paste0("info_fields_",i)),"Date field",c(list("Select column(s)"=""),ranked_date_column_choices(t$schema,suggestions)),selected=selected,multiple=TRUE)),
              shiny::uiOutput(ns(paste0("info_formats_",i))))
          })),
          if(length(Filter(function(q)q$type!="date_mapping"&&q$resource_id==ctx$resource_id,local$request$questions)))
            shiny::tags$details(shiny::tags$summary("Other reading or relationship information"),shiny::uiOutput(ns("clarification_panel"))),
          shiny::p(class="field-help","Choose checks below. Date checks require date columns and formats, or an explicit No date fields selection. Unselected checks do not require these fields. Original values remain unchanged."))
      }
    shiny::tagList(shiny::h2("Validation"),content)
  })
  shiny::observe({
    ctx<-current_context()
    run<-validation$local$active_run
    pending<-!is.null(run)&&run$status%in%c("queued","running")
    if((is.null(local$request)||local$status!="ready")&&!pending) {
      session$sendCustomMessage("ecodata-date-run",list(id=ns("date_run_button"),visible=FALSE,disabled=TRUE,
        input=ns("date_run"),payload=list(token=ctx$token,request_id=local$request_id)))
      return()
    }
    session$sendCustomMessage("ecodata-date-run",list(id=ns("date_run_button"),visible=TRUE,
      disabled=local$submitted||pending||ctx$workspace_state!="active",
      input=ns("date_run"),payload=list(token=ctx$token,request_id=local$request_id)))
  })
  # Register dependent format outputs once per prepared table. Format changes do
  # not recreate controls, so manual overrides survive ordinary reactive updates.
  shiny::observeEvent(local$request,{
    if(is.null(local$request))return()
    ts<-tables()
    for(i in seq_along(ts))local({
      index<-i;t<-ts[[i]];last_structure<-NULL
      output[[paste0("info_formats_",index)]]<-shiny::renderUI({
        shiny::req(local$request)
        if(t$status!="complete")return(NULL)
        split_saved<-Filter(function(m)identical(m$table$table_id,t$table_id)&&date_mapping_structure(m)==input[[paste0("info_structure_",index)]],
          current_context()$config$validation_spec$date_mappings)
        structure<-input[[paste0("info_structure_",index)]]
        roles<-date_structure_roles(structure)
        if(identical(structure,"none"))return(NULL)
        hints<-local$request$date_fields[[match(t$table_id,vapply(local$request$date_fields,`[[`,character(1),"table_id"))]]
        if(length(roles)) {
          selected<-stats::setNames(lapply(roles,function(role){
            previous<-shiny::isolate(input[[paste0("info_",role,"_",index)]])
            if(identical(last_structure,structure)&&!is.null(previous))return(previous)
            if(length(split_saved))as.character(split_saved[[1]]$columns[[role]]$position) else ""
          }),roles)
          pattern<-switch(structure,split="split-numeric",`split-month-year`="split-month-year",`split-year`="split-year")
          previous<-shiny::isolate(input[[format_id(index,"components")]])
          chosen<-if(length(split_saved))split_saved[[1]]$declared_pattern else ""
          if(!is.null(previous)&&previous%in%c("",pattern)&&identical(last_structure,structure))chosen<-previous
          last_structure<<-structure
          return(shiny::tagList(
            lapply(roles,function(role)shiny::selectInput(ns(paste0("info_",role,"_",index)),
              paste0(toupper(substr(role,1,1)),substring(role,2)," field"),
              c(list("Select a column"=""),ranked_component_column_choices(t$schema,hints,structure,role)),selected=selected[[role]])),
            shiny::selectInput(ns(format_id(index,"components")),"Date format",
              c("Choose a format"="",stats::setNames(pattern,date_patterns("date-patterns-1.3")$patterns[[pattern]]$format)),selected=chosen)))
        }
        last_structure<<-structure
        fields<-input[[paste0("info_fields_",index)]]
        patterns<-date_patterns("date-patterns-1.3")$patterns
        ids<-names(Filter(function(p)p$kind!="split",patterns))
        shiny::tagList(lapply(fields[nzchar(fields)],function(position){
          j<-suppressWarnings(as.integer(position))
          if(is.na(j)||j<0L||j>=length(t$schema$headers))return(NULL)
          hint<-local$request$date_fields[[match(t$table_id,vapply(local$request$date_fields,`[[`,character(1),"table_id"))]]$fields[[j+1L]]
          saved<-Filter(function(m)identical(m$table$table_id,t$table_id)&&setequal(names(m$columns),"value")&&m$columns$value$position==j,
            current_context()$config$validation_spec$date_mappings)
          chosen<-if(length(saved)&&!is.null(saved[[1]]$declared_pattern))saved[[1]]$declared_pattern else ""
          previous<-shiny::isolate(input[[format_id(index,j)]])
          if(!is.null(previous)&&previous%in%c("",ids))chosen<-previous
          shiny::tagList(shiny::selectInput(ns(format_id(index,j)),paste("Date format:",t$schema$headers[[j+1L]]),
            c(list("Choose a format"=""),ranked_date_format_choices(hint,patterns,ids)),selected=if(is.null(chosen))"" else chosen),
            shiny::p(class="field-help",if(is.null(hint$selected))hint$reason else
              paste("Suggested format:",patterns[[hint$selected]]$format,".",hint$reason)),
            if(!is.null(hint$selected)&&identical(patterns[[hint$selected]]$timezone,"unspecified"))
              shiny::p(class="field-help","Timezone is not specified in the source. UTC is not assumed."),
            if(any(vapply(patterns[unlist(hint$candidates)],function(p)isTRUE(p$widths$year==2),logical(1))))
              shiny::p(class="field-help","Two-digit years are preserved as written. A century is not inferred."),
            shiny::p(class="field-help",paste("Examples:",paste(unlist(hint$examples),collapse=" | "))))
        }))
      })
    })
  },ignoreNULL=TRUE)
  shiny::observeEvent(input$date_run,attempt(function(){
    ctx<-check_form();payload<-input$date_run
    if(local$submitted)return()
    if(local$status!="ready"||is.null(local$request)||!identical(payload$token,ctx$token)||
       !identical(payload$request_id,local$request_id))stop("Date information context has changed; select Next again")
    pending<-list_pending_operations(repo)
    if(any(pending$version_id==ctx$version_id & pending$operation_type=="validation"))stop("A validation run is already queued or running")
    families<-validation_selected_families(input$validation_families)
    ts<-tables()
    for(i in seq_along(ts))if("dates"%in%families&&ts[[i]]$status=="complete"&&
      !identical(input[[paste0("info_structure_",i)]],"none")&&date_mapping_ui_conflict(ctx$config,ts[[i]]$table_id))
      stop("Multiple saved date groups cannot be edited together in this form; the saved groups have not been changed")
    declarations<-if("dates"%in%families)collect_date_selections(input,ts,format_id) else list()
    geography<-if("geography"%in%families&&is.function(state$geography_collect))state$geography_collect(TRUE) else list(declarations=list(),replace_table_ids=character(),ready=FALSE)
    metadata<-geographic_draft_metadata(ctx$config,geography,workspace_actor(input))
    replacement_tables<-if("dates"%in%families)vapply(Filter(function(t)t$status=="complete",ts),`[[`,character(1),"table_id") else character()
    saved_date_tables<-vapply(Filter(function(m)!is.null(m$declared_pattern),ctx$config$validation_spec$date_mappings),
      function(m)m$table$table_id,character(1))
    save_dates<-length(declarations)>0L||any(saved_date_tables%in%replacement_tables)
    saved<-if(save_dates)save_date_declarations(repo,local$request,declarations,workspace_actor(input),
      replace_table_ids=replacement_tables,geographic_draft=geography) else ctx$config
    if(!save_dates&&length(geography$replace_table_ids))saved<-save_configuration(repo,ctx$version_id,parsers=saved$parsers,
      metadata=metadata,schema=saved$schema,expected_revision=saved$revision,actor_id=workspace_actor(input),
      expected_workspace_revision=ctx$workspace_revision)
    op<-submit_validation_run(repo,ctx$version_id,saved$config_id,workspace_actor(input),local$request_id,
      ctx$workspace_revision,families=families,reference_root=input$validation_reference_root)
    local$submitted<-TRUE;local$operation<-op$operation_id
    watch_validation_run(state,ctx,op$operation_id)
    refresh_configs(ctx$version_id,saved$config_id);state$source_tick<-state$source_tick+1L
    start_validation_worker(repo,op$operation_id);state$history_tick<-state$history_tick+1L
    validation$refresh()
    tell("Selected checks submitted. Follow validation progress below; Results will open when the run finishes.","info")
  }))
  list(local=local,poll=poll,format_id=format_id)
}
