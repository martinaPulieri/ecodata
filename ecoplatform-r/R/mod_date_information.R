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
    error=NULL,request_id=NULL,submission_id=NULL,submitted=FALSE,submitted_selection=NULL,
    operation=NULL,worker_selection=NULL,worker_scope=NULL,started=FALSE,resource=NULL)
  submission<-workspace_task_controller(repo,session,function(e){
    if(is.function(state$guided_review_release))state$guided_review_release()
    tell(paste("Operation not completed:",conditionMessage(e)),"danger","date_run_button")},
    function(){state$source_tick<-state$source_tick+1L;state$history_tick<-state$history_tick+1L})
  shiny::observe({if(submission$busy()){shiny::invalidateLater(300,session);shiny::isolate(submission$poll())}})
  date_request<-shiny::reactiveVal(NULL)
  formats_context<-NULL
  unit_pending<-function()is.function(state$unit_overview_ready)&&isTRUE(state$unit_overview_ready())
  selected_families<-function(){
    if(!length(input$validation_families)){
      ctx<-tryCatch(current_context(),shiny.silent.error=function(e)NULL)
      return(if(unit_pending()||(!is.null(ctx)&&length(unit_source_mappings(ctx$config))))"units" else character())
    }
    sort(unique(c(validation_selected_families(input$validation_families),if(unit_pending())"units")))
  }
  format_id<-function(i,j)paste0("info_format_",i,"_",j,"_",substr(hash_text(local$request_id),1,10))
  stop_worker<-function(){p<-shiny::isolate(local$process);if(!is.null(p)&&p$is_alive())p$kill();local$process<-NULL}
  session$onSessionEnded(stop_worker)
  shiny::observeEvent(current_context()$token,{
    ctx<-current_context();same_resource<-identical(local$resource,ctx$resource_id)
    stop_worker();local$request<-NULL;local$status<-"idle";local$error<-NULL
    local$token<-current_context()$token;local$request_id<-new_id(repo,"date_workflow")
    local$submission_id<-new_id(repo,"selected_validation");date_request(NULL)
    local$resource<-ctx$resource_id;local$started<-FALSE
    if(!same_resource)shiny::updateCheckboxGroupInput(session,"validation_families",selected=character())
    local$submitted<-FALSE;local$worker_selection<-NULL;local$worker_scope<-NULL;formats_context<<-NULL
  },ignoreInit=FALSE,priority=30)
  tables<-shiny::reactive({shiny::req(local$request);ctx<-current_context()
    Filter(function(t)t$resource_id==ctx$resource_id,local$request$preparation$tables)})
  output$date_next<-shiny::renderUI({
    ctx<-current_context()
    latest<-utils::tail(list_configurations(repo,ctx$version_id)$config_id,1)
    ready<-!is.null(state$inspection)&&identical(state$inspection$config_id,ctx$config$config_id)
    shiny::div(class="workflow-bottom",validation_bound_button(ns,"date_next","Next",
      list(token=ctx$token),!ready||!length(input$validation_families)||ctx$workspace_state!="active"||ctx$config$config_id!=latest))
  })
  begin<-function(){
    ctx<-check_form()
    if(!identical(input$date_next$token,ctx$token))stop("The Next button context has changed")
    if(is.null(state$inspection)||!identical(state$inspection$config_id,ctx$config$config_id))stop("Save and generate the preview first")
    validation_selected_families(input$validation_families)
    clarification_context(repo,list(contract_version="clarification-questions-1.0",version_id=ctx$version_id,
      config_id=ctx$config$config_id,config_hash=ctx$config$context_hash,workspace_revision=ctx$workspace_revision))
    if(is.function(state$guided_review_release))state$guided_review_release(new_review=TRUE)
    shiny::updateTabsetPanel(session,"view",selected="clarifications")
    local$started<-TRUE
    prepare_selected()
    session$onFlushed(function(){session$sendCustomMessage("ecodata-scroll",ns("date_information_panel"))},once=TRUE)
  }
  shiny::observeEvent(input$date_next,attempt(begin,target="date_next"))
  prepare_selected<-function(){
    if(!isTRUE(local$started))return(invisible(NULL))
    families<-selected_families()
    # An empty selection needs no source/configuration, including at startup.
    if(!length(families)){
      stop_worker();local$worker_selection<-NULL;local$worker_scope<-NULL;local$error<-NULL
      local$status<-if(is.null(local$request))"idle" else "ready"
      return(invisible(NULL))
    }
    ctx<-current_context()
    if(isTRUE(local$submitted)&&!identical(families,local$submitted_selection)&&!is.null(local$operation)){
      run<-get_validation_run(repo,local$operation)
      if(!run$status%in%c("queued","running")){
        local$submitted<-FALSE;local$submission_id<-new_id(repo,"selected_validation")
      }
    }
    if(!is.null(local$process)&&identical(families,local$worker_selection))return(invisible(NULL))
    stop_worker();local$worker_selection<-NULL;local$worker_scope<-NULL;local$error<-NULL
    if(validation_information_covers(local$request,families)){local$status<-"ready";return(invisible(NULL))}
    if(!is.null(validation$local$active_run)&&validation$local$active_run$status%in%c("queued","running"))return(invisible(NULL))
    current_preparation<-!is.null(local$request)&&identical(local$request$config_id,ctx$config$config_id)&&
      "tables"%in%prepared_information_capabilities(local$request)
    unit_preparation<-if(unit_pending()&&is.function(state$unit_overview_preparation))state$unit_overview_preparation() else NULL
    if(is.null(unit_preparation)&&!length(unit_source_mappings(ctx$config))&&!length(category_mappings(ctx$config))&&!current_preparation&&
       (is.null(state$inspection)||!identical(state$inspection$config_id,ctx$config$config_id))){
      local$status<-"idle";return(invisible(NULL))
    }
    ctx<-check_form()
    capabilities<-prepared_information_capabilities(local$request)
    scope<-families
    if("dates"%in%capabilities)scope<-setdiff(scope,"dates")
    if("linkage"%in%capabilities)scope<-setdiff(scope,"linkage")
    ctx$information_families<-scope
    ctx$information_preparation<-if(!is.null(local$request$preparation))local$request$preparation else unit_preparation
    if(identical(scope,"units")&&!is.null(unit_preparation)){
      local$request<-merge_validation_information(local$request,prepare_date_information(repo,ctx$version_id,ctx$config$config_id,
        ctx$workspace_revision,families="units",preparation=unit_preparation))
      local$status<-"ready";return(invisible(NULL))
    }
    local$status<-"checking";local$token<-ctx$token;local$worker_selection<-families;local$worker_scope<-scope
    local$process<-tryCatch(start_date_information_worker(repo,ctx),error=function(e){
      local$status<-"failed";local$error<-conditionMessage(e);stop(e)})
  }
  shiny::observeEvent(list(input$validation_families,unit_pending()),attempt(prepare_selected),ignoreNULL=FALSE,priority=20)
  shiny::observeEvent(input$information_retry,attempt(prepare_selected,target="information_retry"))
  shiny::observeEvent(list(current_context()$token,state$inspection$config_id,input$form_context),{
    if(isTRUE(local$started)&&identical(input$form_context,current_context()$token))attempt(prepare_selected())
  },ignoreInit=FALSE)
  shiny::observeEvent(validation$local$active_run$status,{
    run<-validation$local$active_run
    if(!is.null(run)&&!run$status%in%c("queued","running")&&isTRUE(local$submitted)&&
       !identical(tryCatch(selected_families(),error=function(e)NULL),local$submitted_selection))attempt(prepare_selected)
  },ignoreNULL=TRUE)
  poll<-function(){
    p<-local$process
    if(is.null(p)||p$is_alive())return(invisible(FALSE))
    local$process<-NULL
    result<-tryCatch(p$get_result(),error=identity)
    if(!identical(local$token,current_context()$token)||
       !identical(local$worker_selection,tryCatch(selected_families(),error=function(e)NULL)))return(invisible(FALSE))
    if(inherits(result,"error")){local$status<-"failed";local$error<-conditionMessage(result);return(invisible(FALSE))}
    local$request<-merge_validation_information(local$request,result);local$status<-"ready";invisible(TRUE)
  }
  shiny::observe({shiny::invalidateLater(300,session);current_context();shiny::isolate(poll())})
  output$date_information_panel<-shiny::renderUI({
    ctx<-current_context()
    if(is.function(state$guided_review_locked)&&isTRUE(state$guided_review_locked()))return(NULL)
    run<-validation$local$active_run
    if(!is.null(run)&&run$status%in%c("queued","running"))return(shiny::p("Validation is running. Follow its progress below."))
    families<-tryCatch(selected_families(),error=function(e)character())
    if(!length(families))return(shiny::p("Select checks to run in Configuration, then click Next."))
    if(!isTRUE(local$started)&&is.null(local$request))return(shiny::p("Click Next in Configuration to find the missing information for your selected checks."))
    content<-if(local$status=="checking")shiny::tagList(
      shiny::h3("Checking missing information"),
      shiny::p(role="status",if("dates"%in%local$worker_scope)"Preparing date information for selected checks..." else
        if("linkage"%in%local$worker_scope)"Preparing relationship information for selected checks..." else "Preparing source tables for selected checks..."),
      shiny::div(class="progress",role="progressbar",`aria-label`="Checking missing information",
        `aria-valuetext`="In progress; total duration is unknown",
        shiny::div(class="progress-bar progress-bar-striped progress-bar-animated active",style="width:100%"))) else
      if(local$status=="failed")shiny::div(class="alert alert-danger",role="alert",local$error,
        shiny::p("Review the reading settings or retry information review for the selected checks."),
        shiny::actionButton(ns("information_retry"),"Retry information review")) else
      if(is.null(local$request))shiny::p("Save and generate a preview under Configuration, then click Next to prepare the selected checks.") else NULL
    if(is.null(content))shiny::div() else content
  })
  output$date_information_common<-shiny::renderUI({
    ctx<-current_context();families<-tryCatch(selected_families(),error=function(e)character())
    if(is.null(local$request))NULL else {
      questions<-Filter(function(q)q$type!="date_mapping"&&q$resource_id==ctx$resource_id,
        selected_information_questions(local$request$questions,families))
      unreadable<-Filter(function(t)t$status!="complete",tables())
      shiny::tagList(
        if(length(unreadable))lapply(unreadable,function(t)shiny::p(role="alert",paste(if(is.null(t$member))ctx$resource$original_name else t$member,t$reason))),
        if(length(questions))shiny::uiOutput(ns("clarification_panel")),
        shiny::p(class="field-help","Unresolved source or relationship limitations remain visible in validation coverage; acknowledging this review does not certify these checks."))
    }
  })
  # This form stays mounted while selected checks/status change. Its source
  # changes only when date preparation or the file/configuration changes.
  output$date_information_fields<-shiny::renderUI({
    request<-date_request();if(is.null(request))return(NULL)
    ctx<-current_context()
        ts<-Filter(function(t)identical(t$resource_id,ctx$resource_id),request$preparation$tables)
        shiny::tagList(shiny::p(class="muted","Information check complete. Review fields needed for your selected checks."),
          shiny::h3("Date information"),shiny::tags$ul(class="date-requirements",lapply(seq_along(ts),function(i){
            t<-ts[[i]];label<-if(is.null(t$member))ctx$resource$original_name else t$member
            if(t$status!="complete")return(shiny::tags$li(shiny::strong(label),shiny::p(t$reason),
              shiny::p("Correct the source or reading settings. This table cannot be validated yet.")))
            saved<-Filter(function(m)identical(m$table$table_id,t$table_id)&&!is.null(m$declared_pattern),ctx$config$validation_spec$date_mappings)
            selected<-unlist(lapply(saved,function(m)if(setequal(names(m$columns),"value"))as.character(m$columns$value$position) else NULL),use.names=FALSE)
            split_saved<-Filter(function(m)!setequal(names(m$columns),"value"),saved)
            hints<-request$date_fields[[match(t$table_id,vapply(request$date_fields,`[[`,character(1),"table_id"))]]
            suggestions<-hints$suggestions
            shiny::tags$li(`data-guided-date-table`=i,shiny::strong(label),
              if(date_mapping_ui_conflict(ctx$config,t$table_id))shiny::p(class="alert alert-warning",
                "Multiple saved date groups cannot be edited together in this form. Running an incomplete replacement is blocked to preserve the saved groups."),
              if(length(saved))shiny::p(class="field-help",paste("Previously saved date columns and formats loaded from revision",ctx$config$revision,". Review the selections before running validation.")),
              shiny::selectInput(ns(paste0("info_structure_",i)),"Date structure",c("No date fields"="none","Single field(s)"="single","Separate day, month and year"="split","Separate month and year"="split-month-year","Year only"="split-year"),
                selected=if(length(split_saved)&&!length(selected))date_mapping_structure(split_saved[[1]]) else "single"),
              shiny::div(class="date-selection-row",
                shiny::div(class="date-field-cell",`data-date-field-structure`=ns(paste0("info_structure_",i)),
                  `data-date-field-input`=ns(paste0("info_fields_",i)),
                  shiny::selectInput(ns(paste0("info_fields_",i)),"Date field",c(list("Select column(s)"=""),ranked_date_column_choices(t$schema,suggestions)),selected=selected,multiple=TRUE)),
                shiny::div(class="date-format-cell",date_controls_output(ns(paste0("info_formats_",i)),
                  date_placeholder_format_ui(ns,format_id(i,"pending"))))),
              shiny::tags$details(class="guided-century-settings",shiny::tags$summary("Century settings (two-digit years)"),
                date_controls_output(ns(paste0("info_centuries_",i)),
                  date_century_policy_ui(ns,format_id(i,"pending"),available=FALSE))))
          })),
          shiny::p(class="field-help","Date checks require date columns and formats, or an explicit No date fields selection. Unselected checks do not require these fields. Original values remain unchanged."))
  })
  state$validation_information_request<-function(){
    families<-selected_families()
    if(!length(families)||local$status!="ready"||!validation_information_covers(local$request,families))return(NULL)
    request<-local$request;request$information_families<-as.list(families)
    request$questions<-selected_information_questions(request$questions,families)
    request
  }
  shiny::observe({
    ctx<-current_context()
    run<-validation$local$active_run
    pending<-!is.null(run)&&run$status%in%c("queued","running")
    if(is.function(state$guided_review_locked)&&isTRUE(state$guided_review_locked())){
      session$sendCustomMessage("ecodata-date-run",list(id=ns("date_run_button"),visible=TRUE,disabled=TRUE,
        label=if(submission$busy())"Preparing checks…" else if(pending)"Checks running…" else
          if(!is.null(run)&&run$status%in%c("completed","completed_with_limitations"))"Checks completed" else "Checks submitted",
        input=ns("date_run"),payload=list(token=ctx$token,request_id=local$request_id)))
      return()
    }
    families<-tryCatch(selected_families(),error=function(e)character())
    if((!length(families)||is.null(local$request)||local$status!="ready"||!validation_information_covers(local$request,families))&&!pending) {
      session$sendCustomMessage("ecodata-date-run",list(id=ns("date_run_button"),visible=FALSE,disabled=TRUE,
        input=ns("date_run"),payload=list(token=ctx$token,request_id=local$request_id)))
      return()
    }
    session$sendCustomMessage("ecodata-date-run",list(id=ns("date_run_button"),visible=TRUE,
      disabled=local$submitted||pending||ctx$workspace_state!="active"||
        (isTRUE(local$started)&&is.function(state$guided_review_ready)&&!isTRUE(state$guided_review_ready())),
      input=ns("date_run"),payload=list(token=ctx$token,request_id=local$request_id)))
  })
  # Register dependent format outputs once per prepared table. Format changes do
  # not recreate controls, so manual overrides survive ordinary reactive updates.
  shiny::observeEvent(local$request,{
    if(is.null(local$request)||is.null(local$request$date_fields))return()
    signature<-hash_text(json_text(list(config=local$request$config_id,date_fields=local$request$date_fields,
      schemas=lapply(local$request$preparation$tables,function(t)t$schema))))
    if(identical(formats_context,signature))return()
    formats_context<<-signature
    date_request(local$request)
    ts<-tables()
    for(i in seq_along(ts))local({
      index<-i;t<-ts[[i]];last_structure<-NULL;component_drafts<-list()
      output[[paste0("info_formats_",index)]]<-shiny::renderUI({
        shiny::req(date_request())
        if(t$status!="complete")return(NULL)
        structure<-input[[paste0("info_structure_",index)]]
        if(is.null(structure))structure<-"single"
        if(length(date_structure_roles(last_structure))) {
          previous_roles<-date_structure_roles(last_structure)
          component_drafts[[last_structure]]<<-shiny::isolate(list(
            fields=stats::setNames(lapply(previous_roles,function(role)input[[paste0("info_",role,"_",index)]]),previous_roles),
            pattern=input[[format_id(index,"components")]]))
        }
        last_structure<<-structure
        split_saved<-Filter(function(m)identical(m$table$table_id,t$table_id)&&date_mapping_structure(m)==structure,
          current_context()$config$validation_spec$date_mappings)
        roles<-date_structure_roles(structure)
        if(identical(structure,"none"))return(date_placeholder_format_ui(ns,format_id(index,"pending")))
        hints<-date_request()$date_fields[[match(t$table_id,vapply(date_request()$date_fields,`[[`,character(1),"table_id"))]]
        if(length(roles)) {
          selected<-stats::setNames(lapply(roles,function(role){
            previous<-component_drafts[[structure]]$fields[[role]]
            if(!is.null(previous))return(previous)
            if(length(split_saved))as.character(split_saved[[1]]$columns[[role]]$position) else ""
          }),roles)
          pattern<-switch(structure,split="split-numeric",`split-month-year`="split-month-year",`split-year`="split-year")
          previous<-component_drafts[[structure]]$pattern
          chosen<-if(length(split_saved))split_saved[[1]]$declared_pattern else ""
          if(!is.null(previous)&&previous%in%c("",pattern))chosen<-previous
          ready<-all(vapply(selected,function(x)length(x)==1L&&!is.na(x)&&nzchar(x),logical(1)))
          return(shiny::div(`data-date-components`=paste(vapply(roles,function(role)ns(paste0("info_",role,"_",index)),character(1)),collapse="|"),
            `data-component-format`=ns(format_id(index,"components")),
            lapply(roles,function(role)shiny::selectInput(ns(paste0("info_",role,"_",index)),
              paste0(toupper(substr(role,1,1)),substring(role,2)," field"),
              c(list("Select a column"=""),ranked_component_column_choices(t$schema,hints,structure,role)),selected=selected[[role]])),
            date_control_disabled(shiny::selectInput(ns(format_id(index,"components")),"Date format",
              c("Choose a format"="",stats::setNames(pattern,date_patterns("date-patterns-1.3")$patterns[[pattern]]$format)),selected=chosen),!ready)))
        }
        last_structure<<-structure
        fields<-input[[paste0("info_fields_",index)]]
        fields<-fields[nzchar(fields)]
        if(!length(fields))return(date_placeholder_format_ui(ns,format_id(index,"pending")))
        patterns<-date_patterns("date-patterns-1.3")$patterns
        ids<-names(Filter(function(p)p$kind!="split",patterns))
        shiny::tagList(lapply(fields[nzchar(fields)],function(position){
          j<-suppressWarnings(as.integer(position))
          if(is.na(j)||j<0L||j>=length(t$schema$headers))return(NULL)
          hint<-date_request()$date_fields[[match(t$table_id,vapply(date_request()$date_fields,`[[`,character(1),"table_id"))]]$fields[[j+1L]]
          saved<-Filter(function(m)identical(m$table$table_id,t$table_id)&&setequal(names(m$columns),"value")&&m$columns$value$position==j,
            current_context()$config$validation_spec$date_mappings)
          chosen<-if(length(saved)&&!is.null(saved[[1]]$declared_pattern))saved[[1]]$declared_pattern else ""
          previous<-shiny::isolate(input[[format_id(index,j)]])
          if(!is.null(previous)&&previous%in%c("",ids))chosen<-previous
          shiny::div(`data-guided-date-field`=j,shiny::selectInput(ns(format_id(index,j)),paste("Date format:",t$schema$headers[[j+1L]]),
            c(list("Choose a format"=""),ranked_date_format_choices(hint,patterns,ids)),selected=if(is.null(chosen))"" else chosen),
            shiny::p(class="field-help",if(is.null(hint$selected))hint$reason else
              paste("Suggested format:",patterns[[hint$selected]]$format,".",hint$reason)),
            if(!is.null(hint$selected)&&identical(patterns[[hint$selected]]$timezone,"unspecified"))
              shiny::p(class="field-help","Timezone is not specified in the source. UTC is not assumed."),
            shiny::p(class="field-help",paste("Examples:",paste(unlist(hint$examples),collapse=" | "))))
        }))
      })
      output[[paste0("info_centuries_",index)]]<-shiny::renderUI({
        shiny::req(date_request())
        if(t$status!="complete")return(NULL)
        structure<-input[[paste0("info_structure_",index)]]
        if(is.null(structure))structure<-"single"
        fields<-input[[paste0("info_fields_",index)]]
        fields<-fields[nzchar(fields)]
        if(!identical(structure,"single")||!length(fields))
          return(date_century_policy_ui(ns,format_id(index,"pending"),available=FALSE))
        shiny::tagList(lapply(fields[nzchar(fields)],function(position){
          j<-suppressWarnings(as.integer(position))
          if(is.na(j)||j<0L||j>=length(t$schema$headers))return(NULL)
          saved<-Filter(function(m)identical(m$table$table_id,t$table_id)&&setequal(names(m$columns),"value")&&m$columns$value$position==j,
            shiny::isolate(current_context()$config$validation_spec$date_mappings))
          policy<-if(length(saved))saved[[1]]$century_policy else NULL
          id<-format_id(index,j)
          # Only parent/field changes rebuild this output. Format and policy
          # visibility changes are client-side, preserving unsaved choices.
          draft<-shiny::isolate(stats::setNames(lapply(c("mode","base","cutoff"),
            function(part)input[[date_century_input_id(id,part)]]),c("mode","base","cutoff")))
          pattern<-shiny::isolate(input[[id]])
          if(is.null(pattern)&&length(saved))pattern<-saved[[1]]$declared_pattern
          shiny::div(`data-guided-date-field`=j,
            if(length(fields)>1L)shiny::p(class="field-help",paste("Century policy for",t$schema$headers[[j+1L]])),
            date_century_policy_ui(ns,id,policy,draft,pattern_id=pattern))
        }))
      })
      # Bind saved policies even while the advanced section is collapsed.
      shiny::outputOptions(output,paste0("info_centuries_",index),suspendWhenHidden=FALSE)
    })
  },ignoreNULL=TRUE)
  shiny::observeEvent(input$date_run,attempt(target="date_run_button",function(){
    ctx<-check_form();payload<-input$date_run
    if(local$submitted)return()
    if(submission$busy())stop("Selected checks are already being prepared")
    families<-selected_families()
    if(!length(families))stop("Select checks or save unit-source associations first")
    if(local$status!="ready"||is.null(local$request)||!identical(payload$token,ctx$token)||
       !identical(payload$request_id,local$request_id)||!validation_information_covers(local$request,families))
      stop("Selected-check information is not ready or its context changed; review the selected checks again")
    if(isTRUE(local$started)&&is.function(state$guided_review_ready)&&!isTRUE(state$guided_review_ready()))
      stop("Confirm the remaining information items before running these checks")
    pending<-list_pending_operations(repo)
    if(any(pending$version_id==ctx$version_id & pending$operation_type=="validation"))stop("A validation run is already queued or running")
    user_duplicates<-if("duplicates"%in%families&&is.function(state$user_duplicate_collect))state$user_duplicate_collect() else NULL
    unit_draft<-if(is.function(state$unit_overview_collect))state$unit_overview_collect() else NULL
    category_draft<-if("categories"%in%families&&is.function(state$category_collect))state$category_collect() else NULL
    taxonomy_draft<-if("taxonomy"%in%families&&is.function(state$taxonomy_collect))state$taxonomy_collect() else NULL
    ts<-tables()
    for(i in seq_along(ts))if("dates"%in%families&&ts[[i]]$status=="complete"&&
      !identical(input[[paste0("info_structure_",i)]],"none")&&date_mapping_ui_conflict(ctx$config,ts[[i]]$table_id))
      stop("Multiple saved date groups cannot be edited together in this form; the saved groups have not been changed")
    declarations<-if("dates"%in%families)collect_date_selections(input,ts,format_id) else list()
    geography<-if("geography"%in%families&&is.function(state$geography_collect))state$geography_collect(TRUE) else list(declarations=list(),replace_table_ids=character(),ready=FALSE)
    replacement_tables<-if("dates"%in%families)vapply(Filter(function(t)t$status=="complete",ts),`[[`,character(1),"table_id") else character()
    if(isTRUE(local$started)&&is.function(state$guided_review_freeze))state$guided_review_freeze()
    tell("Preparing selected checks...","info")
    tryCatch(submission$start("submit",list(context=ctx,actor=workspace_actor(input),families=families,
      information=local$request,declarations=declarations,geography=geography,user_duplicates=user_duplicates,
      unit_draft=unit_draft,category_draft=category_draft,taxonomy_draft=taxonomy_draft,replacement_tables=replacement_tables,
      submission_id=local$submission_id,reference_root=input$validation_reference_root),
      function()identical(ctx$token,current_context()$token)&&identical(families,selected_families()),function(result){
        op<-result$operation;saved<-result$saved
        if(is.function(state$guided_review_submitted))state$guided_review_submitted(saved$config_id,op$operation_id)
        local$submitted<-TRUE;local$submitted_selection<-sort(families);local$operation<-op$operation_id
        watch_validation_run(state,ctx,op$operation_id)
        refresh_configs(ctx$version_id,saved$config_id);state$source_tick<-state$source_tick+1L
        state$history_tick<-state$history_tick+1L;validation$refresh()
        tell("Selected checks submitted. Follow validation progress below; Results will open when checks finish. Reviewed settings remain available in Validation.","info","date_run_button")
      },mutating=TRUE),error=function(e){
        if(is.function(state$guided_review_release))state$guided_review_release()
        stop(e)
      })
  }))
  list(local=local,poll=poll,format_id=format_id)
}
