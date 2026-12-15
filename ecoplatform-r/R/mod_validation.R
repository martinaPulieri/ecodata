# Saved run selection, progress, cancellation and result browsing. The guided
# selected-check workflow owns submission and its source-bound request token.
workspace_validation <- function(input,output,session,repo,current_context,state,tell,attempt) {
  ns<-session$ns
  local<-shiny::reactiveValues(active_operation=NULL,runs=data.frame(),active_run=NULL,selected_run=NULL,legacy=data.frame(),select_state=NULL,selection_context=NULL)
  refresh_revision<-NULL
  calendar<-workspace_calendar_results(input,output,session,repo,local)
  # A file changes before its configuration selector echoes back from the browser.
  # Expire navigation/choices on that raw identity, even while context is invalid.
  shiny::observeEvent(input$resource,{
    if(!identical(input$resource,shiny::isolate(local$selection_context))) {
      local$selection_context<-input$resource
      shiny::updateCheckboxGroupInput(session,"validation_families",selected=character())
      state$validation_watch<-NULL
    }
  },ignoreNULL=FALSE)
  shiny::observeEvent(current_context()$token,{
    local$active_operation<-NULL;local$active_run<-NULL;local$selected_run<-NULL
    refresh_revision<<-NULL
  },ignoreInit=FALSE,priority=20)
  refresh<-function(force=TRUE){
    refresh_validation_workers(repo)
    ctx<-current_context()
    # data_version observes other connections; total_changes also catches this
    # session's writes. Neither reads or decodes a frozen validation snapshot.
    revision<-list(context=ctx$token,
      external=DBI::dbGetQuery(repo$con,"PRAGMA data_version")[[1]],
      own=DBI::dbGetQuery(repo$con,"SELECT total_changes() AS n")$n,
      selected=shiny::isolate(input$validation_result),
      watch=shiny::isolate(state$validation_watch),preferred=shiny::isolate(state$validation_preferred))
    if(!force&&identical(revision,refresh_revision))return(invisible(FALSE))
    rows<-list_validation_runs(repo,ctx$version_id)
    local$runs<-rows
    pending<-rows$operation_id[rows$status%in%c("queued","running")]
    active<-if(length(pending))pending[1] else if(nrow(rows))rows$operation_id[1] else NULL
    watch<-shiny::isolate(state$validation_watch)
    if(!is.null(watch)&&(!identical(watch$version_id,ctx$version_id)||!identical(watch$resource_id,ctx$resource_id))) {
      state$validation_watch<-NULL;watch<-NULL
    }
    if(!is.null(watch)&&watch$operation_id%in%rows$operation_id)active<-watch$operation_id
    intents<-list_pending_operations(repo)
    local$legacy<-intents[intents$version_id==ctx$version_id & intents$operation_type=="validation" & !intents$operation_id%in%rows$operation_id,,drop=FALSE]
    local$active_operation<-active
    local$active_run<-if(is.null(active))NULL else get_validation_run(repo,active)
    selected<-shiny::isolate(input$validation_result)
    local$selected_run<-if(is.null(selected)||!selected%in%rows$operation_id)NULL else
      if(identical(selected,active))local$active_run else get_validation_run(repo,selected)
    finished<-!is.null(watch)&&identical(active,watch$operation_id)&&
      !local$active_run$status%in%c("queued","running")
    if(finished) {
      state$validation_watch<-NULL
      if(local$active_run$status%in%c("completed","completed_with_limitations"))state$validation_preferred<-watch$operation_id
    }
    choices<-if(nrow(rows))stats::setNames(rows$operation_id,paste(rows$created_at,validation_status_label(rows$status),sep=" \u2014 ")) else character()
    chosen<-shiny::isolate(input$validation_result)
    preferred<-shiny::isolate(state$validation_preferred)
    if(!is.null(preferred)&&preferred%in%rows$operation_id)chosen<-preferred
    if(is.null(chosen)||!chosen%in%rows$operation_id)chosen<-if(nrow(rows))rows$operation_id[1] else character()
    select_state<-list(choices=choices,selected=chosen)
    if(!identical(select_state,shiny::isolate(local$select_state))) {
      shiny::updateSelectInput(session,"validation_result",choices=choices,selected=chosen)
      local$select_state<-select_state
    }
    if(!is.null(preferred)&&(identical(shiny::isolate(input$validation_result),preferred)||!preferred%in%rows$operation_id))state$validation_preferred<-NULL
    if(finished&&local$active_run$status%in%c("completed","completed_with_limitations")) {
      shiny::updateTabsetPanel(session,"view",selected="results")
      session$onFlushed(function(){
        session$sendCustomMessage("ecodata-results-top",list(tabset=ns("view")))
      },once=TRUE)
    }
    refresh_revision<<-revision
    invisible(TRUE)
  }
  shiny::observe({
    current_context();input$validation_result;state$validation_watch;state$validation_preferred;state$history_tick
    shiny::isolate(refresh(force=FALSE))
    pending<-shiny::isolate(!is.null(local$active_run)&&local$active_run$status%in%c("queued","running"))
    shiny::invalidateLater(if(pending)800 else 1500,session)
  })

  shiny::observeEvent(input$validation_legacy_cancel,attempt(target="validation_legacy_cancel",function(){
    ctx<-current_context();payload<-input$validation_legacy_cancel
    if(!is.list(payload)||!identical(payload$token,ctx$token)||!payload$operation_id%in%local$legacy$operation_id)
      stop("The legacy validation context has changed")
    cancel_validation_run(repo,payload$operation_id,workspace_actor(input));refresh()
    state$history_tick<-state$history_tick+1L;tell("Legacy intent cancelled. Submit a new validation run with an exact snapshot.","info")
  }))
  check_run_action<-function(payload){
    ctx<-current_context();run<-local$active_run
    if(!is.list(payload)||is.null(run)||!identical(payload$operation_id,run$operation_id)||
      !identical(payload$token,ctx$token)||run$frozen$version_id!=ctx$version_id)stop("The validation run context has changed")
    run
  }
  shiny::observeEvent(input$validation_cancel,attempt(target="validation_cancel",function(){
    run<-check_run_action(input$validation_cancel)
    updated<-cancel_validation_run(repo,run$operation_id,workspace_actor(input));refresh()
    state$history_tick<-state$history_tick+1L
    tell(if(updated$status%in%c("queued","running","cancelled"))"Cancellation requested. Partial scientific results will not be accepted." else
      "The run had already finished. Its saved results remain available.","info")
  }))
  shiny::observeEvent(input$validation_recover,attempt(target="validation_recover",function(){
    run<-check_run_action(input$validation_recover)
    recover_validation_run(repo,run$operation_id,workspace_actor(input));refresh()
    state$history_tick<-state$history_tick+1L;tell("Stopped worker recorded as interrupted. Submit a new run to retry.","info")
  }))
  output$validation_panel<-shiny::renderUI({
    ctx<-current_context();run<-local$active_run
    pending<-!is.null(run)&&run$status%in%c("queued","running")
    legacy<-local$legacy
    if(is.null(run)&&!nrow(legacy)&&ctx$workspace_state=="active")return(NULL)
    shiny::tagList(
      if(ctx$workspace_state!="active")shiny::p("Restore this version to run new validation. Saved results remain available under Results."),
      if(nrow(legacy))shiny::div(class="alert alert-warning",
        shiny::p("An older validation intent has no frozen request. Cancel it explicitly before submitting a new run; its history will be preserved."),
        lapply(legacy$operation_id,function(id)validation_bound_button(ns,"validation_legacy_cancel","Cancel legacy request",list(token=ctx$token,operation_id=id),FALSE,"btn-outline-secondary"))),
      if(!is.null(run))shiny::tagList(
        shiny::h3(validation_status_label(run$status)),
        validation_activity_indicator(run),
        shiny::p(paste("Run uses revision",run$frozen$configuration$revision,"and the exact source/configuration snapshot saved when submitted.")),
        if(run$cancel_requested&&pending)shiny::p("Cancellation requested; waiting for the worker to stop."),
        if(pending)shiny::div(class="action-row",
          validation_bound_button(ns,"validation_cancel","Cancel run",list(token=ctx$token,operation_id=run$operation_id),run$cancel_requested,"btn-outline-danger"),
          if(nrow(run$claim)&&!validation_claim_alive(run$claim))validation_bound_button(ns,"validation_recover","Recover stopped run",list(token=ctx$token,operation_id=run$operation_id),FALSE,"btn-outline-secondary")),
        if(run$status%in%c("failed","interrupted"))shiny::div(class="alert alert-warning",utils::tail(run$events$reason,1)),
        shiny::p("Completed describes execution. Findings and unevaluated rows still require interpretation."),
        shiny::p(class="field-help","Validation processes rows in batches. The default budget is 100,000 result rows per check family. Country and locality comparisons are skipped when the corresponding information is not supplied.")))
  })
  output$validation_progress<-shiny::renderTable({
    run<-local$active_run
    if(is.null(run))return(NULL)
    p<-run$progress
    p<-p[!duplicated(p$family,fromLast=TRUE),,drop=FALSE]
    data.frame(Check=validation_family_label(p$family),State=validation_status_label(p$status),Detail=p$message)
  },striped=TRUE,rownames=FALSE)
  results<-workspace_validation_results(input,output,session,repo,current_context,local,calendar)
  list(local=local,refresh=refresh,details=results$details,summary=results$summary,issues=results$issues,calendar=calendar,cleaning_request=results$cleaning_request)
}

# Unknown duration: show real activity/stages rather than a fabricated percentage.
validation_activity_indicator<-function(run) {
  if(is.null(run)||!run$status%in%c("queued","running"))return(NULL)
  p<-run$progress
  p<-p[!duplicated(p$family,fromLast=TRUE),,drop=FALSE]
  stage<-if(nrow(p))paste(paste(validation_family_label(p$family),p$message,sep=": "),collapse="; ") else "Waiting for background worker"
  shiny::div(shiny::p(role="status",stage),
    shiny::div(class="progress",role="progressbar",`aria-label`="Validation progress",
      `aria-valuetext`=paste(validation_status_label(run$status),stage),
      shiny::div(class="progress-bar progress-bar-striped progress-bar-animated active",style="width:100%")))
}

validation_bound_button<-function(ns,id,label,payload,disabled=FALSE,class="btn-primary") {
  shiny::tags$button(type="button",id=ns(paste0(id,"_button")),class=paste("btn",class),
    disabled=if(disabled)"disabled" else NULL,
    onclick=paste0("Shiny.setInputValue(",json_text(ns(id)),",",json_text(payload),",{priority:'event'});"),label)
}

validation_status_label<-function(x) {
  labels<-c(queued="Queued",running="Running",completed="Completed",completed_with_limitations="Completed with limitations",
    failed="Technical failure",interrupted="Interrupted",cancelled="Cancelled",not_evaluated="Not evaluated",
    not_applicable="Not applicable",limited="Limited",unreadable="Unreadable")
  result<-unname(labels[x]); result[is.na(result)]<-x[is.na(result)];result
}
validation_family_label<-function(x) {
  labels<-c(taxonomy="Scientific name formatting",categories="Categorical columns",units="Units - QUDT",linkage="Occurrence\u2013measurement linkage",dates="Date patterns",calendar="Calendar validity",geography="Coordinates and geography",structure="Text structure",duplicates="Duplicate check",scientific_duplicates="Duplicate check: scientific candidates (legacy)",run="Run")
  result<-unname(labels[x]);result[is.na(result)]<-x[is.na(result)];result
}
