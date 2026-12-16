# Cleaning consumes saved Results findings. It never presents a general column
# browser or interprets a validation acknowledgement as correction approval.
cleaning_ui <- function(id) {
  ns<-shiny::NS(id)
  shiny::div(id=ns("root"),class="surface tab-surface cleaning-workspace",
    shiny::tags$script(shiny::HTML("Shiny.addCustomMessageHandler('ecodata-cleaning-all', function(x) { var e = document.getElementById(x.id); if(e) { e.checked = x.checked; e.indeterminate = x.partial; e.setAttribute('aria-checked', x.partial ? 'mixed' : String(x.checked)); } });")),
    shiny::h2("Review your corrections"),shiny::uiOutput(ns("context")),
    shiny::uiOutput(ns("review_progress")),
    shiny::uiOutput(ns("notice")),shiny::uiOutput(ns("availability")),shiny::uiOutput(ns("body")),shiny::uiOutput(ns("workflow")),
    shiny::tags$details(class="cleaning-history",shiny::tags$summary("Cleaning rounds & change history"),
      shiny::uiOutput(ns("history")),shiny::downloadButton(ns("audit"),"Download selected version's change log")),
    shiny::div(class="cleaning-new-dataset-footer",shiny::uiOutput(ns("add_dataset_action")),cleaning_report_dropdown(ns),
      shiny::uiOutput(ns("next_action"))))
}

cleaning_version_number <- function(repo,version_id) {
  inputs<-list_inputs(repo)
  dataset<-inputs$dataset_id[match(version_id,inputs$version_id)]
  match(version_id,inputs$version_id[inputs$dataset_id==dataset])
}

# Join already escaped inline tags before wrapping them in code. A tagList would
# pretty-print extra line breaks, misrepresenting the original single-line value.
cleaning_original_value_ui <- function(value,show_whitespace=TRUE) {
  display<-function(x)if(isTRUE(show_whitespace))whitespace_visible(x) else x
  cleaned<-trim_whitespace_values(value)
  if(identical(cleaned,value))return(shiny::HTML(paste0("<code>",as.character(shiny::tags$span(display(value))),"</code>")))
  leading<-regmatches(value,regexpr("^[ \t\u00a0]+",value,perl=TRUE))
  trailing<-regmatches(value,regexpr("[ \t\u00a0]+$",value,perl=TRUE))
  before<-if(length(leading))as.character(shiny::tags$mark(display(leading))) else ""
  middle<-as.character(shiny::tags$span(display(cleaned)))
  after<-if(length(trailing))as.character(shiny::tags$mark(display(trailing))) else ""
  shiny::HTML(paste0("<code>",before,middle,after,"</code>"))
}

cleaning_server <- function(id,repo,current_context,active=function()TRUE,validation_id=function()NULL,
  on_applied=function(result)NULL,on_results=function(result)NULL,on_new_dataset=function()NULL,on_next=function()NULL) {
  shiny::moduleServer(id,function(input,output,session) {
    ns<-session$ns
    state<-shiny::reactiveValues(preparation=NULL,plans=list(),date_plans=list(),control_plans=list(),candidates=NULL,preview=NULL,selected_ids=character(),
      confirmation=NULL,source_token=NULL,source_run=NULL,notice=NULL,last_application=NULL,history_tick=0L,
      applying=FALSE,application=NULL,review_groups=list(),review_active=NULL,review_choices=list(),review_confirmed=list(),review_submitted=FALSE)
    worker<-NULL
    # Downloads are bound to the exact selected saved context. A selected Results
    # run may still refer to the parent after cleaning; never substitute it for
    # the child's pending or absent assessment.
    report_selection<-function() {
      ctx<-shiny::isolate(current_context())
      saved<-shiny::isolate(state$last_application);app<-shiny::isolate(state$application)
      if(!is.null(saved)&&!is.null(app)&&identical(ctx$token,app$source_token))
        return(list(version_id=saved$version_id,config_id=saved$config_id,validation_id=saved$operation_id))
      id<-shiny::isolate(validation_id())
      runs<-list_validation_runs(repo,ctx$version_id)
      runs<-runs[runs$config_id==ctx$config$config_id,,drop=FALSE]
      if(is.null(id)||!id%in%runs$operation_id)id<-if(nrow(runs))runs$operation_id[1] else NULL
      list(version_id=ctx$version_id,config_id=ctx$config$config_id,validation_id=id)
    }
    report_model<-function() {
      selection<-report_selection()
      build_cleaning_report(repo,selection$version_id,selection$config_id,selection$validation_id)
    }
    report_cache<-tempfile("ecodata-session-reports-")
    report_jobs<-new.env(parent=emptyenv());report_job_number<-0L
    register_report<-function(process){
      report_job_number<<-report_job_number+1L;key<-as.character(report_job_number)
      report_jobs[[key]]<-process
      function(){if(exists(key,report_jobs,inherits=FALSE))rm(list=key,envir=report_jobs)}
    }
    report_file<-function(format)report_artifact_async(repo,report_selection(),format,report_cache,session,register_report)
    session$onSessionEnded(function(){
      for(key in ls(report_jobs,all.names=TRUE)){
        process<-report_jobs[[key]]
        if(process$is_alive())tryCatch(process$kill_tree(),error=function(e)process$kill())
      }
      unlink(report_cache,recursive=TRUE)
    })
    output$report_browser_link<-shiny::renderUI(cleaning_report_browser_link(session,report_model,report_file))
    for(report_format in c("pdf","html","docx"))local({
      format<-report_format
      output[[paste0("report_",format)]]<-shiny::downloadHandler(
        filename=function() {
          selected<-report_selection();manifest<-get_input(repo,selected$version_id)
          cleaning_report_filename(list(title=report_or(manifest$metadata$title,manifest$resources$original_name[1]),
            version_number=cleaning_version_number(repo,selected$version_id)),format)
        },contentType=switch(format,pdf="application/pdf",html="text/html; charset=utf-8",docx="application/vnd.openxmlformats-officedocument.wordprocessingml.document"),
        content=function(file) {
          progress<-shiny::Progress$new(session);progress$set(message="Preparing report",value=.1)
          pending<-tryCatch(report_file(format),error=function(e){progress$close();stop(e)})
          promises::finally(promises::then(pending,function(result){
            if(!file.copy(result$path,file,overwrite=TRUE))stop("Cannot prepare report download")
            invisible(NULL)
          },function(e){state$notice<-paste("Report download failed:",conditionMessage(e));stop(e)}),
            function()progress$close())
        })
    })
    session$onSessionEnded(function(){if(!is.null(worker)){detach_cleaning_worker(worker);worker<<-NULL}})
    workflow_busy<-function()isTRUE(state$applying)||(!is.null(state$application)&&state$application$phase%in%c("cleaning","validation"))
    source_applied<-function()!is.null(state$last_application)&&!is.null(state$application)&&
      identical(current_context()$version_id,state$application$source_version)
    attempt<-function(fn)tryCatch(fn(),error=function(e){state$notice<-conditionMessage(e);NULL})
    output$add_dataset_action<-shiny::renderUI(shiny::tagList(
      shiny::actionButton(ns("add_new_dataset"),"Add new dataset",icon=shiny::icon("plus"),
        class="btn-outline-secondary",disabled=workflow_busy(),`aria-label`="Add new dataset"),
      shiny::p(class="field-help","Start again from upload in Configuration.")))
    shiny::observeEvent(input$add_new_dataset,attempt(function(){
      if(!workflow_busy())on_new_dataset()
    }))
    next_ready<-function(){
      if(workflow_busy())return(FALSE)
      if(!is.null(state$application)&&identical(current_context()$token,state$application$source_token))return(identical(state$application$phase,"complete"))
      !is.null(state$preparation)&&(!length(state$review_groups)||(review_ready()&&is.null(review_preview())))
    }
    output$next_action<-shiny::renderUI(shiny::actionButton(ns("next_step"),"Next",
      class="btn-primary",disabled=!next_ready()))
    shiny::observeEvent(input$next_step,attempt(function(){
      if(next_ready())on_next()
    }))
    available_run<-shiny::reactive({
      ctx<-current_context();selected<-validation_id()
      rows<-list_validation_runs(repo,ctx$version_id)
      rows<-rows[rows$config_id==ctx$config$config_id&rows$status%in%c("completed","completed_with_limitations"),,drop=FALSE]
      if(!is.null(selected))return(if(selected%in%rows$operation_id)selected else NULL)
      if(nrow(rows))rows$operation_id[1] else NULL
    })
    active_group<-shiny::reactive({if(is.null(state$review_active))NULL else state$review_groups[[state$review_active]]})
    current_kind<-shiny::reactive({g<-active_group();if(is.null(g))"whitespace" else g$kind})
    output$heading<-shiny::renderUI({
      if(current_kind()=="controls")return(shiny::tagList(shiny::h2("Invisible and control characters"),
        shiny::p(class="muted","Only flagged cells from saved Results. Context-dependent characters remain unchanged."),
        shiny::p(class="field-help","Proposed rule: remove only boundary BEL (U+0007) and DEL (U+007F) from descriptive text."),
        shiny::tags$details(shiny::tags$summary("Meaningful characters and cleaning rules"),
          shiny::p("Accents, combining marks, non-Latin text, scientific symbols, punctuation and emoji remain exact. No Unicode normalisation or replacement of look-alike characters."),
          shiny::p("Internal controls, zero-width spaces, joiners, direction marks, soft hyphens, U+FEFF, other controls, tabs and line breaks stay unchanged. Possible decoding loss (U+FFFD) must be checked in the source file. Mixed unresolved issues veto the whole cell. Headers, identifiers, references, numeric/date values and empty results are protected. Unreadable/NUL-containing inputs remain in parsing diagnostics."))))
      if(current_kind()=="dates")shiny::tagList(shiny::h2("Clean dates and timestamps"),
        shiny::p(class="muted","Review only date issues from the saved Results. Mixed formats are assessed value by value."),
        shiny::p(class="field-help","Output: YYYY-MM-DD or YYYY-MM-DDTtime[zone] · Time, fractional precision and time zones preserved"),
        shiny::tags$details(shiny::tags$summary("Which dates can be changed?"),shiny::p("Full year-first dates can change separators and zero-padding. Year-last dates need a saved confirmed order or exactly one valid calendar interpretation. Surrounding spaces, tabs and non-breaking spaces are removed only when the whole value is valid and unambiguous. Date-only values remain date-only. Times and time zones are preserved exactly, with no conversion. Ambiguous or invalid dates, invalid times or offsets, two-digit years, partial dates, intervals and missing values remain unchanged. No components are swapped or inferred. Cleaned format declarations apply only to the selected cells."))) else
        shiny::tagList(shiny::h2("Correct extra whitespace"),shiny::p(class="muted","Review only the extra-whitespace issues reported in Results."))
    })
    current_plan<-shiny::reactive({
      g<-active_group();if(is.null(g))NULL else g$plan
    })
    table_label<-function(t,manifest) {
      name<-manifest$resources$original_name[match(t$resource_id,manifest$resources$resource_id)]
      if(is.null(t$member))name else paste(name,t$member,sep=" / ")
    }
    load_source<-function() {
      ctx<-current_context();run<-available_run()
      if(is.null(run))return(NULL)
      cleaning_validate_context(repo,ctx$version_id,ctx$config$config_id,run,ctx$workspace_revision)
      prep<-read_validation_tables(repo,ctx$version_id,ctx$config$config_id,expected_workspace_revision=ctx$workspace_revision)
      findings<-cleaning_whitespace_findings(repo,run)
      dates<-cleaning_date_findings(repo,run)
      controls<-cleaning_control_findings(repo,run)
      plans<-list();date_plans<-list();control_plans<-list()
      for(t in prep$tables) {
        if(!identical(t$status,"complete")||isTRUE(t$settings_pending))next
        if(t$table_id%in%findings$table_id) {
          choices<-whitespace_columns(t,prep$configuration)
          columns<-intersect(unique(findings$column_position[findings$table_id==t$table_id]),choices$position[choices$eligible])
          if(length(columns)){p<-cleaning_preview_from_preparation(prep,t$table_id,columns,run,findings);if(nrow(p$changes))plans[[t$table_id]]<-p}
        }
        if(t$table_id%in%dates$table_id)date_plans[[t$table_id]]<-cleaning_date_preview(prep,t$table_id,run,dates)
        if(t$table_id%in%controls$table_id)control_plans[[t$table_id]]<-cleaning_control_preview(prep,t$table_id,run,controls)
      }
      state$preparation<-prep;state$plans<-plans;state$date_plans<-date_plans;state$control_plans<-control_plans;state$source_token<-ctx$token;state$source_run<-run;state$notice<-NULL
      groups<-cleaning_review_groups(list(whitespace=plans,dates=date_plans,controls=control_plans))
      state$review_groups<-groups;state$review_active<-if(length(groups))names(groups)[1] else NULL
      over_limit<-sum(vapply(groups,function(g)nrow(g$candidate$entries),integer(1)))>cleaning_application_limit()
      state$review_choices<-lapply(groups,function(g)if(over_limit)character() else g$candidate$entries$finding_id)
      state$review_confirmed<-list();state$review_submitted<-FALSE
    }
    review_ready<-function() {
      groups<-state$review_groups
      length(groups)>0L&&all(vapply(names(groups),function(id)isTRUE(state$review_confirmed[[id]]),logical(1)))
    }
    review_preview<-function() {
      groups<-state$review_groups
      bases<-split(groups,vapply(groups,function(g)paste(g$kind,g$table_id,sep="|"),character(1)))
      cleaning_review_batch(lapply(bases,function(batch){
        ids<-unlist(lapply(batch,function(g)state$review_choices[[g$id]]),use.names=FALSE)
        cleaning_select_findings(batch[[1]]$plan,as.character(ids))
      }))
    }
    review_locked<-function()isTRUE(state$review_submitted)
    navigate_group<-function(id){
      if(length(id)!=1L||!id%in%names(state$review_groups))stop("The correction group changed; reload Cleaning")
      state$review_active<-id
    }
    shiny::observeEvent(input$review_group,attempt(function()navigate_group(input$review_group)))
    confirm_group<-function(keep=FALSE){
      if(review_locked()||is.null(active_group()))return()
      id<-state$review_active
      if(keep)set_selection(character())
      if(is.null(state$preview))stop("Review the current correction selection before confirming")
      confirmed<-state$review_confirmed;confirmed[[id]]<-TRUE;state$review_confirmed<-confirmed
      remaining<-names(state$review_groups)[!vapply(names(state$review_groups),function(key)isTRUE(confirmed[[key]]),logical(1))]
      if(length(remaining))state$review_active<-remaining[1]
    }
    shiny::observeEvent(input$confirm_group,attempt(function()confirm_group()))
    shiny::observeEvent(input$keep_group,attempt(function()confirm_group(TRUE)))
    output$review_progress<-shiny::renderUI({
      groups<-state$review_groups;if(!length(groups))return(NULL)
      n<-sum(vapply(names(groups),function(id)isTRUE(state$review_confirmed[[id]]),logical(1)))
      shiny::div(class="guided-review-progress",shiny::strong(if(n==length(groups))"All correction groups reviewed" else "Review and confirm each correction group"),
        shiny::span(class="muted",paste(n,"of",length(groups),"reviewed")),
        shiny::div(class="progress",role="progressbar",`aria-label`="Correction groups reviewed",`aria-valuemin`=0,`aria-valuemax`=length(groups),`aria-valuenow`=n,
          shiny::div(class="progress-bar",style=paste0("width:",100*n/length(groups),"%"))),
        if(review_locked())shiny::p(class="guided-retained-note","Confirmed corrections are read-only. You can still browse every group."))
    })
    output$review_nav<-shiny::renderUI({
      groups<-state$review_groups;last<-NULL;items<-list()
      labels<-c(whitespace="Extra whitespace",dates="Dates and timestamps",controls="Invisible and control characters")
      for(g in groups){
        if(!identical(last,g$kind)){items[[length(items)+1L]]<-shiny::h4(class="guided-group-heading",labels[[g$kind]]);last<-g$kind}
        confirmed<-isTRUE(state$review_confirmed[[g$id]]);n<-length(state$review_choices[[g$id]])
        table<-Filter(function(t)identical(t$table_id,g$table_id),state$preparation$tables)[[1]]
        label<-table_label(table,get_input(repo,state$preparation$version_id))
        items[[length(items)+1L]]<-shiny::tags$button(type="button",class=paste("guided-review-item",if(confirmed)"is-ready"),
          `aria-pressed`=if(identical(state$review_active,g$id))"true" else "false",
          onclick=paste0("Shiny.setInputValue(",json_text(ns("review_group")),",",json_text(g$id),",{priority:'event'});"),
          shiny::span(class="guided-item-icon",if(confirmed)"✓" else "○"),shiny::span(shiny::strong(structure_visible_text(g$header)),
            shiny::span(class="guided-item-status",if(confirmed)if(n)"Confirmed" else "Keep unchanged" else "Needs confirmation"),
            shiny::tags$small(class="guided-item-help",paste(nrow(g$candidate$entries),"proposed ·",if(is.null(g$candidate$blocked))0L else nrow(g$candidate$blocked),"left unchanged")),
            shiny::tags$small(class="guided-item-help",label)))
      }
      shiny::tags$nav(`aria-label`="Correction groups",items)
    })
    output$group_actions<-shiny::renderUI({
      if(review_locked())return(shiny::p(class="field-help","Confirmed settings for this run · read-only."))
      shiny::div(class="guided-review-actions",
        shiny::actionButton(ns("keep_group"),"Keep this group unchanged",class="btn-outline-secondary"),
        shiny::actionButton(ns("confirm_group"),"Confirm & next →",class="btn-primary"))
    })
    shiny::observeEvent(list(current_context()$token,available_run()),{
      if(!is.null(state$preparation)&&identical(state$source_token,current_context()$token)&&identical(state$source_run,available_run()))return()
      state$preparation<-NULL;state$plans<-list();state$date_plans<-list();state$control_plans<-list();state$candidates<-NULL;state$preview<-NULL
      state$confirmation<-NULL;state$source_token<-NULL;state$source_run<-NULL
      state$review_groups<-list();state$review_active<-NULL;state$review_choices<-list();state$review_confirmed<-list();state$review_submitted<-FALSE
      shiny::removeModal(session=session)
      if(isTRUE(active()))attempt(load_source)
    },priority=50,ignoreNULL=FALSE)
    shiny::observeEvent(active(),{if(isTRUE(active())&&is.null(state$preparation))attempt(load_source)},ignoreNULL=FALSE)
    shiny::observeEvent(input$load,attempt(load_source))
    output$context<-shiny::renderUI({
      ctx<-current_context();manifest<-get_input(repo,ctx$version_id)
      g<-active_group();t<-Filter(function(t)identical(t$table_id,g$table_id),state$preparation$tables)
      name<-if(length(t))table_label(t[[1]],manifest) else manifest$resources$original_name[match(ctx$resource_id,manifest$resources$resource_id)]
      shiny::p(class="cleaning-context",paste(name,"·",paste("Version",cleaning_version_number(repo,ctx$version_id)),"· From Results"))
    })
    output$notice<-shiny::renderUI({if(!is.null(state$notice))shiny::div(class="alert alert-info",role="status",state$notice)})
    output$availability<-shiny::renderUI({
      app<-state$application
      if(!is.null(app)&&app$phase%in%c("cleaning","validation")&&
        current_context()$version_id%in%c(app$source_version,state$last_application$version_id))return(NULL)
      if(current_context()$workspace_state!="active")return(shiny::p("Restore this dataset version before cleaning. Its history remains available."))
      if(is.null(available_run()))return(shiny::div(class="empty-state",shiny::h3("Validate this version first"),
        shiny::p("Cleaning uses the selected completed Results run and its exact source and configuration. Revalidation results appear in Results.")))
      if(is.null(state$preparation))shiny::actionButton(ns("load"),"Load saved cleaning issues",class="btn-primary")
    })
    output$body<-shiny::renderUI({
      if(is.null(state$preparation))return(NULL)
      if(!length(state$review_groups))return(shiny::div(class="cleaning-no-changes",shiny::strong("No supported corrections in these Results."),
        shiny::p(class="field-help","Other findings remain in Results. Unchanged values and unaffected fields are not shown."),
        shiny::actionButton(ns("results"),"Back to Results",class="btn-outline-secondary")))
      shiny::tagList(
        shiny::div(class="guided-review-layout cleaning-guided-layout",
        shiny::tags$aside(class="guided-review-queue",shiny::h3("Corrections to review"),shiny::uiOutput(ns("review_nav"))),
        shiny::tags$section(class="guided-review-editor",`aria-label`="Selected correction group",
        shiny::uiOutput(ns("group_heading")),shiny::uiOutput(ns("heading")),
        shiny::div(class="cleaning-preview-header",shiny::uiOutput(ns("counts")),
          shiny::checkboxInput(ns("show_whitespace"),"Show invisible characters",value=TRUE)),
        shiny::uiOutput(ns("preview_table")),
        shiny::p(class="cleaning-legend","· space     ⇥ tab     ⍽ non-breaking space · Highlighted characters will be removed. Labelled control tokens show their Unicode positions."),
        shiny::uiOutput(ns("pagination")),
        shiny::uiOutput(ns("blocked_dates")),shiny::uiOutput(ns("blocked_controls")),
        shiny::uiOutput(ns("group_actions")))),
        shiny::div(class="cleaning-footer",shiny::div(shiny::strong("Original dataset preserved"),
          shiny::p(class="field-help","Approved corrections create a new version and run validation again.")),
          shiny::actionButton(ns("results"),"Back to Results",class="btn-outline-secondary"),shiny::uiOutput(ns("review_action"))))
    })
    output$group_heading<-shiny::renderUI({g<-active_group();if(is.null(g))return(NULL)
      shiny::tagList(shiny::h3(structure_visible_text(g$header)),shiny::p(class="field-help",paste("Column",g$column+1L)))})
    shiny::observeEvent(list(state$review_active,state$source_token),{
      state$confirmation<-NULL;state$preview<-NULL;state$candidates<-NULL;state$selected_ids<-character()
      p<-current_plan();if(is.null(p))return()
      state$candidates<-active_group()$candidate
      state$selected_ids<-state$review_choices[[state$review_active]]
      state$preview<-cleaning_select_findings(p,state$selected_ids)
      shiny::updateNumericInput(session,"page",value=1)
    },ignoreNULL=FALSE)
    set_selection<-function(ids) {
      state$preview<-cleaning_select_findings(current_plan(),ids)
      state$selected_ids<-state$preview$selected_finding_ids
      choices<-state$review_choices;choices[[state$review_active]]<-state$selected_ids;state$review_choices<-choices
      confirmed<-state$review_confirmed;confirmed[state$review_active]<-list(FALSE);state$review_confirmed<-confirmed
      n<-length(state$selected_ids);total<-nrow(state$candidates$entries)
      session$sendCustomMessage("ecodata-cleaning-all",list(id=ns("select_all"),checked=n==total,partial=n>0L&&n<total))
    }
    check_selection<-function(payload) {
      if(is.null(state$candidates)||!is.list(payload)||!identical(payload$candidate_hash,state$candidates$preview_hash))
        stop("The finding selection changed; reload the Results preview and choose again")
    }
    shiny::observeEvent(input$selection,{
      if(review_locked())return()
      state$confirmation<-NULL;state$preview<-NULL
      confirmed<-state$review_confirmed;confirmed[state$review_active]<-list(FALSE);state$review_confirmed<-confirmed
      attempt(function(){
        payload<-input$selection;check_selection(payload)
        visible<-as.character(unlist(payload$visible_ids,use.names=FALSE))
        chosen<-as.character(unlist(payload$selected_ids,use.names=FALSE))
        if(anyNA(visible)||anyDuplicated(visible)||any(!visible%in%state$candidates$entries$finding_id)||
           anyNA(chosen)||anyDuplicated(chosen)||any(!chosen%in%visible))stop("Invalid finding selection; review the preview again")
        set_selection(union(setdiff(state$selected_ids,visible),chosen))
      })
    })
    shiny::observeEvent(input$selection_all,{
      if(review_locked())return()
      state$confirmation<-NULL;state$preview<-NULL
      confirmed<-state$review_confirmed;confirmed[state$review_active]<-list(FALSE);state$review_confirmed<-confirmed
      attempt(function(){
        payload<-input$selection_all;check_selection(payload)
        if(!is.logical(payload$selected)||length(payload$selected)!=1L||is.na(payload$selected))stop("Invalid finding selection")
        set_selection(if(payload$selected)state$candidates$entries$finding_id else character())
      })
    })
    output$counts<-shiny::renderUI({
      candidate<-state$candidates;p<-state$preview
      if(is.null(candidate))return(NULL)
      n<-if(is.null(p))0L else nrow(p$changes)
      shiny::tagList(shiny::p(role="status",shiny::strong(paste(n,"of",nrow(candidate$entries),"corrections selected"))),
        shiny::p(class="field-help",paste(length(unique(candidate$entries$column_position)),if(identical(candidate$kind,"dates"))"affected date fields · only saved Results assessments" else if(identical(candidate$kind,"controls"))"affected fields · only saved character findings" else "affected fields · only saved extra-whitespace findings")),
        if(nrow(candidate$entries)>cleaning_application_limit())shiny::p(class="field-help","Select up to 100,000 corrections per round. Larger result sets start with no corrections selected."))
    })
    output$preview_table<-shiny::renderUI({
      p<-state$candidates;if(is.null(p))return(NULL)
      rows<-p$entries;total<-nrow(rows)
      is_date<-identical(p$kind,"dates")
      is_control<-identical(p$kind,"controls")
      if(!total)return(shiny::p(class="field-help",if(is_control)"No eligible boundary character corrections. Excluded issues remain unchanged." else "No unambiguous date corrections can be applied. Excluded date issues remain unchanged."))
      page<-suppressWarnings(as.integer(input$page))
      if(length(page)!=1L||is.na(page)||page<1L)page<-1L
      page<-min(page,max(1L,ceiling(total/10L)))
      rows<-rows[seq.int((page-1L)*10L+1L,min(page*10L,total)),,drop=FALSE]
      ids<-shiny::isolate(state$selected_ids)
      display<-function(value)if(!is_date&&!is_control&&isTRUE(input$show_whitespace))whitespace_visible(value) else value
      selection_js<-paste0("var b=Array.from(document.getElementById(",json_text(ns("preview_table")),
        ").querySelectorAll('input[data-cleaning-finding]'));Shiny.setInputValue(",json_text(ns("selection")),
        ",{candidate_hash:",json_text(p$preview_hash),",visible_ids:b.map(x=>x.dataset.cleaningFinding),selected_ids:b.filter(x=>x.checked).map(x=>x.dataset.cleaningFinding)},{priority:'event'});")
      all_js<-paste0("var b=document.getElementById(",json_text(ns("preview_table")),
        ").querySelectorAll('input[data-cleaning-finding]');b.forEach(x=>x.checked=this.checked);Shiny.setInputValue(",json_text(ns("selection_all")),
        ",{candidate_hash:",json_text(p$preview_hash),",selected:this.checked},{priority:'event'});")
      shiny::div(class="table-scroll",shiny::tags$table(class="table cleaning-table",
        shiny::tags$thead(shiny::tags$tr(shiny::tags$th(shiny::tags$input(type="checkbox",id=ns("select_all"),
          checked=if(length(ids)==total)"checked" else NULL,disabled=if(review_locked()||total>cleaning_application_limit())"disabled" else NULL,
          `aria-label`="Select all flagged corrections",`aria-checked`=if(length(ids)>0L&&length(ids)<total)"mixed" else if(length(ids)==total)"true" else "false",onchange=all_js),
          shiny::tags$script(shiny::HTML(paste0("(function(){var e=document.getElementById(",json_text(ns("select_all")),
            ");if(e)e.indeterminate=",if(length(ids)>0L&&length(ids)<total)"true" else "false",";})();")))),
          lapply(c("Row / field","Original","After cleaning",if(is_date)"Why this is safe" else if(is_control)"Character / position"),shiny::tags$th))),
        shiny::tags$tbody(lapply(seq_len(nrow(rows)),function(i)shiny::tags$tr(`data-finding-id`=rows$finding_id[i],
          shiny::tags$td(shiny::tags$input(type="checkbox",`data-cleaning-finding`=rows$finding_id[i],
            checked=if(rows$finding_id[i]%in%ids)"checked" else NULL,
            disabled=if(review_locked())"disabled" else NULL,
            `aria-label`=paste("Correct row",rows$row_number[i],if(is_control)structure_visible_text(rows$original_header[i]) else rows$original_header[i]),onchange=selection_js)),
          shiny::tags$td(rows$row_number[i],shiny::tags$br(),shiny::span(class="muted",if(is_control)cleaning_control_value_ui(rows$original_header[i],TRUE) else rows$original_header[i]),
            shiny::span(class="cleaning-column-position",paste(" · col",rows$column_position[i]+1L))),
          shiny::tags$td(if(is_control)cleaning_control_value_ui(rows$original_value[i],isTRUE(input$show_whitespace),rows$removed_positions[[i]]) else cleaning_original_value_ui(rows$original_value[i],isTRUE(input$show_whitespace))),
          shiny::tags$td(if(is_control)cleaning_control_value_ui(rows$cleaned_value[i],FALSE) else shiny::tags$code(display(rows$cleaned_value[i]))),
          if(is_date)shiny::tags$td(rows$reason[i]) else if(is_control)shiny::tags$td(
            cleaning_control_positions_label(rows$original_value[i],rows$removed_positions[[i]]),shiny::tags$br(),shiny::span(class="muted",rows$reason[i])))))))
    })
    output$blocked_controls<-shiny::renderUI({
      p<-state$candidates;if(is.null(p)||!identical(p$kind,"controls")||!nrow(p$blocked))return(NULL)
      rows<-p$blocked;total<-nrow(rows)
      page<-suppressWarnings(as.integer(input$excluded_page))
      if(length(page)!=1L||is.na(page)||page<1L)page<-1L
      page<-min(page,max(1L,ceiling(total/25L)))
      rows<-rows[seq.int((page-1L)*25L+1L,min(page*25L,total)),,drop=FALSE]
      shiny::tags$details(open="open",shiny::tags$summary(paste(total,"excluded character issues · left unchanged")),
        shiny::div(class="table-scroll",shiny::tags$table(class="table cleaning-blocked-controls",
          shiny::tags$thead(shiny::tags$tr(lapply(c("Row / field","Original value","Why excluded"),shiny::tags$th))),
          shiny::tags$tbody(lapply(seq_len(nrow(rows)),function(i)shiny::tags$tr(
            shiny::tags$td(if(is.na(rows$row_number[i]))"Header" else rows$row_number[i],shiny::tags$br(),cleaning_control_value_ui(rows$original_header[i],TRUE)),
            shiny::tags$td(cleaning_control_value_ui(rows$original_value[i],isTRUE(input$show_whitespace)),shiny::tags$br(),
              shiny::span(class="muted",cleaning_control_positions_label(rows$original_value[i]))),shiny::tags$td(rows$reason[i])))))),
        if(total>25L)shiny::numericInput(ns("excluded_page"),"Excluded issues page",value=page,min=1,max=ceiling(total/25L),step=1))
    })
    output$blocked_dates<-shiny::renderUI({
      p<-state$candidates;if(is.null(p)||!identical(p$kind,"dates")||!nrow(p$blocked))return(NULL)
      rows<-p$blocked;total<-nrow(rows)
      page<-suppressWarnings(as.integer(input$excluded_page))
      if(length(page)!=1L||is.na(page)||page<1L)page<-1L
      page<-min(page,max(1L,ceiling(total/25L)))
      rows<-rows[seq.int((page-1L)*25L+1L,min(page*25L,total)),,drop=FALSE]
      shiny::tags$details(open="open",shiny::tags$summary(paste(total,"excluded date issues · left unchanged")),
        shiny::p(class="field-help","These saved findings remain in Results. No correction is proposed."),
        shiny::div(class="table-scroll",shiny::tags$table(class="table cleaning-blocked-dates",
          shiny::tags$thead(shiny::tags$tr(lapply(c("Row / field","Original","Reason"),shiny::tags$th))),
          shiny::tags$tbody(lapply(seq_len(nrow(rows)),function(i)shiny::tags$tr(
            shiny::tags$td(rows$row_number[i],shiny::tags$br(),rows$original_header[i]),
            shiny::tags$td(shiny::tags$code(rows$original_value[i])),shiny::tags$td(rows$reason[i])))))),
        if(total>25L)shiny::numericInput(ns("excluded_page"),"Excluded issues page",value=page,min=1,max=ceiling(total/25L),step=1))
    })
    output$pagination<-shiny::renderUI({
      p<-state$candidates;if(is.null(p)||!nrow(p$entries))return(NULL)
      shiny::div(class="cleaning-pagination",shiny::p(paste(nrow(p$entries),"flagged issues · 10 per page")),
        shiny::numericInput(ns("page"),"Page",value=1,min=1,max=ceiling(nrow(p$entries)/10L),step=1))
    })
    output$review_action<-shiny::renderUI({
      p<-review_preview();n<-if(is.null(p))0L else nrow(p$changes)
      shiny::div(shiny::p(class="field-help",paste(n,"corrections selected across all groups")),
        validation_bound_button(ns,"apply","Apply confirmed corrections & validate",list(preview_hash=p$preview_hash),
        disabled=workflow_busy()||source_applied()||review_locked()||!review_ready()||!n||n>cleaning_application_limit()))
    })
    preview_matches_selection<-function(p) {
      !is.null(p)&&identical(p$validation_id,available_run())&&identical(current_context()$token,state$source_token)&&
        identical(p$preview_hash,review_preview()$preview_hash)
    }
    shiny::observeEvent(input$apply,attempt(function(){
      if(workflow_busy()||source_applied()||review_locked())return()
      if(!review_ready())stop("Review and confirm every correction group before applying changes")
      p<-review_preview()
      if(is.null(p)||!contract_equal(input$apply,list(preview_hash=p$preview_hash))||!preview_matches_selection(p))
        stop("The cleaning preview changed; check the selected corrections and try again")
      if(!nrow(p$changes))stop("No changes to apply; select a flagged correction first")
      if(nrow(p$changes)>cleaning_application_limit())stop("Select at most 100,000 corrections per cleaning round")
      cleaning_validate_context(repo,p$version_id,p$config_id,p$validation_id,p$workspace_revision)
      worker<<-start_cleaning_worker(repo,p,workspace_actor(input),new_id(repo,"cleaning"))
      state$last_application<-NULL
      state$applying<-TRUE
      state$review_submitted<-TRUE
      state$application<-list(phase="cleaning",stage="checking",source_version=p$version_id,source_token=state$source_token,error=NULL)
      state$confirmation<-NULL;state$notice<-NULL
    }))
    progress_ui<-function(application) {
      if(is.null(application))return(NULL)
      labels<-c(checking="Checking approved corrections…",trimming="Trimming selected values…",standardising="Standardising selected dates and timestamps…",removing_controls="Removing selected boundary control characters…",saving="Saving cleaned dataset…",saved="Cleaned dataset saved")
      phase<-application$phase
      label<-if(phase=="cleaning")unname(labels[application$stage]) else if(phase=="validation")application$label else
        if(phase=="complete")"Cleaning and validation complete" else "Cleaning workflow needs attention"
      shiny::div(class="cleaning-progress",shiny::p(role="status",label),
        if(phase!="failed")shiny::div(class="progress",role="progressbar",`aria-label`="Cleaning and validation progress",
          `aria-valuetext`=label,`aria-valuemin`=0,`aria-valuemax`=100,`aria-valuenow`=if(phase=="complete")100 else NULL,
          shiny::div(class=if(phase=="complete")"progress-bar" else "progress-bar progress-bar-striped progress-bar-animated active",style="width:100%")),
        shiny::p(class=if(phase=="failed")"text-danger" else "field-help",
          if(!is.null(application$error))application$error else if(phase=="complete")"The cleaned version is saved. Review its validation findings before further use." else
            "Working in the background. Your original dataset is preserved."))
    }
    output$workflow<-shiny::renderUI({
      ctx<-current_context();app<-state$application
      relevant<-!is.null(app)&&ctx$version_id%in%c(app$source_version,state$last_application$version_id)
      saved<-get_input(repo,ctx$version_id)$metadata$cleaning
      downloadable<-relevant&&!is.null(state$last_application)&&identical(app$phase,"complete")
      if(!relevant&&!is.null(saved)) {
        runs<-list_validation_runs(repo,ctx$version_id)
        runs<-runs[runs$config_id==ctx$config$config_id,,drop=FALSE]
        downloadable<-nrow(runs)>0L&&runs$status[1]%in%c("completed","completed_with_limitations")
        if(!downloadable)shiny::invalidateLater(1500,session)
      }
      shiny::tagList(if(relevant)progress_ui(app),
        if(downloadable)shiny::div(class="cleaning-download",shiny::div(shiny::strong("Cleaned dataset saved"),
          shiny::p(class="field-help","Download the saved cleaned version in its original format. Multiple source files are packaged together as ZIP.")),
          shiny::downloadButton(ns("dataset"),"Download cleaned dataset",class="btn-primary")),
        if(relevant&&!is.null(state$last_application$operation_id)&&app$phase%in%c("complete","failed"))
          validation_bound_button(ns,"results","View validation results",list(version_id=state$last_application$version_id),class="btn-outline-secondary"))
    })
    poll_application<-function() {
      app<-shiny::isolate(state$application)
      if(is.null(app))return(invisible(NULL))
      if(!is.null(worker)) {
        status<-poll_cleaning_worker(worker)
        if(status$status=="running") {app$stage<-status$stage;state$application<-app;return(invisible(NULL))}
        worker<<-NULL;state$applying<-FALSE
        if(status$status=="failed") {app$phase<-"failed";app$error<-status$error;state$application<-app;state$review_submitted<-FALSE;return(invisible(NULL))}
        result<-status$result;state$last_application<-result;state$history_tick<-state$history_tick+1L
        app$phase<-"validation";app$label<-"Waiting for validation…";app$error<-result$validation_error
        if(is.null(result$operation_id)){app$phase<-"failed"} else {
          tryCatch(start_validation_worker(repo,result$operation_id),error=function(e){app$phase<<-"failed";app$error<<-conditionMessage(e)})
        }
        state$application<-app
        token<-tryCatch(shiny::isolate(current_context()$token),error=function(e)NULL)
        if(identical(token,app$source_token))on_applied(result)
      }
      app<-shiny::isolate(state$application)
      if(app$phase=="validation") {
        refresh_validation_workers(repo)
        run<-get_validation_run(repo,shiny::isolate(state$last_application$operation_id))
        if(run$status%in%c("completed","completed_with_limitations")) {
          app$phase<-"complete"
          if(run$status=="completed_with_limitations")app$error<-"Validation completed with limitations. Review Results for unevaluated checks and remaining findings."
        } else if(!run$status%in%c("queued","running")) {
          app$phase<-"failed";app$error<-paste("Cleaned dataset saved. Validation",validation_status_label(run$status),"— review Results before continuing.")
        } else {
          app$label<-if(run$status=="queued")"Waiting for validation…" else "Validating cleaned dataset…"
          if(nrow(run$progress))app$label<-paste(app$label,utils::tail(run$progress$message,1))
        }
        state$application<-app
      }
      invisible(NULL)
    }
    shiny::observe({
      app<-state$application
      if(!is.null(app)&&app$phase%in%c("cleaning","validation")) {
        shiny::invalidateLater(400,session);shiny::isolate(poll_application())
      }
    })
    download_version<-shiny::reactive({
      ctx<-current_context();app<-state$application
      if(!is.null(app)&&ctx$version_id%in%c(app$source_version,state$last_application$version_id)&&!is.null(state$last_application))
        state$last_application$version_id else ctx$version_id
    })
    output$dataset<-shiny::downloadHandler(filename=function()cleaning_download_info(repo,download_version())$filename,
      content=function(file)cleaning_download(repo,download_version(),file))
    output$history<-shiny::renderUI({
      state$history_tick;history<-cleaning_history(repo,current_context()$version_id)
      if(!nrow(history))return(shiny::p("No cleaning rounds have been applied to this dataset."))
      shiny::tagList(shiny::tags$table(class="table",shiny::tags$thead(shiny::tags$tr(lapply(c("Round","Changes","Operator","Applied"),shiny::tags$th))),
        shiny::tags$tbody(lapply(seq_len(nrow(history)),function(i)shiny::tags$tr(shiny::tags$td(history$round[i]),shiny::tags$td(history$changes[i]),
          shiny::tags$td(history$actor[i]),shiny::tags$td(history$created_at[i]))))),
        shiny::p(class="field-help","Earlier versions and their audits remain available in Configuration."))
    })
    shiny::observeEvent(input$results,{
      app<-state$application;ctx<-current_context()
      relevant<-!is.null(app)&&ctx$version_id%in%c(app$source_version,state$last_application$version_id)
      on_results(if(relevant)state$last_application else NULL)
    })
    output$audit<-shiny::downloadHandler(filename=function()paste0(if(current_kind()=="controls")"control-character-changes-" else "whitespace-changes-",current_context()$version_id,".json"),
      content=function(file)writeLines(json_text(get_input(repo,current_context()$version_id)$metadata$cleaning),file,useBytes=TRUE))
    list(state=state)
  })
}
