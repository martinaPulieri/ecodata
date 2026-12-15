# One module owns the selection tab and the separate Harmonisation input page.
# It is independent of Configuration's currently selected individual resource.
harmonisation_selection_ui <- function(id) {
  ns<-shiny::NS(id)
  shiny::div(class="surface tab-surface harmonisation-selection",
    shiny::h2("Choose datasets to harmonise"),
    shiny::p(class="field-help","Select one or more datasets and one version for each. Related files and archive tables stay together."),
    shiny::uiOutput(ns("notice")),shiny::uiOutput(ns("dataset_list")),
    shiny::uiOutput(ns("selection_summary")),
    shiny::div(class="workflow-bottom",shiny::uiOutput(ns("continue_action"))))
}

harmonisation_inputs_ui <- function(id) {
  ns<-shiny::NS(id)
  shiny::tagList(shiny::div(class="surface harmonisation-inputs",
    shiny::div(class="harmonisation-input-heading",shiny::h2("Selected datasets"),
      shiny::actionButton(ns("change"),"Change selection",class="btn-outline-secondary")),
    shiny::uiOutput(ns("selected_inputs"))),
    shiny::div(class="surface harmonisation-workspace",shiny::h2("Harmonisation workspace"),
      shiny::p(class="field-help","The selected datasets and their validation evidence are available here. Variable matching, Darwin Core mapping, unit conversion, taxonomy and value standardisation will be added in later steps.")))
}

harmonisation_selection_server <- function(id,repo,navigate,actor=function()"local-reviewer",refresh=function()NULL) {
  shiny::moduleServer(id,function(input,output,session){
    receipt<-latest_harmonisation_selection(repo,shiny::isolate(actor()))
    initial_choices<-if(is.null(receipt))list() else lapply(receipt$inputs,function(x)
      list(dataset_id=x$dataset_id,version_id=x$version_id,selected=TRUE))
    state<-shiny::reactiveValues(choices=initial_choices,receipt=receipt,notice=NULL)
    action_request<-shiny::reactiveVal(new_id(repo,"handoff_request"))
    inventory<-shiny::reactivePoll(1500,session,
      checkFunc=function()list(refresh=refresh(),external=DBI::dbGetQuery(repo$con,"PRAGMA data_version")[[1]],
        own=DBI::dbGetQuery(repo$con,"SELECT total_changes() AS n")$n),
      valueFunc=function()harmonisation_inventory(repo))
    # Only active workspace versions are selectable. Prune expired choices so
    # restoring a version later does not silently reselect it.
    groups<-shiny::reactive(inventory())
    active_choices<-shiny::reactive({
      all<-groups()
      Filter(function(choice)any(vapply(all,function(g)
        identical(g$dataset_id,choice$dataset_id)&&choice$version_id%in%
          vapply(g$versions,`[[`,character(1),"version_id"),logical(1))),state$choices)
    })
    shiny::observe({
      choices<-active_choices()
      if(!identical(choices,state$choices))state$choices<-choices
    },priority=100)
    model<-shiny::reactive({
      all<-groups();choices<-active_choices()
      selected<-list();display<-lapply(all,function(g){
        matching<-Filter(function(x)identical(x$dataset_id,g$dataset_id),choices)
        choice<-if(length(matching))matching[[1]] else NULL
        version<-if(is.null(choice))g$versions[[1]] else Filter(function(x)identical(x$version_id,choice$version_id),g$versions)
        if(!is.null(choice))version<-if(length(version))version[[1]] else g$versions[[1]]
        checked<-!is.null(choice)&&isTRUE(choice$selected)
        if(checked)selected[[length(selected)+1L]]<<-version
        list(group=g,version=version,checked=checked)
      })
      list(display=display,selected=selected,
        ready=length(selected)>0L&&all(vapply(selected,function(x)isTRUE(x$ready),logical(1))),
        token=hash_text(json_text(lapply(display,function(x)list(dataset_id=x$group$dataset_id,
          version_id=x$version$version_id,token=x$version$token,selected=x$checked)))))
    })
    shiny::observeEvent(input$choices,{
      tryCatch({
        payload<-input$choices
        choices<-if(is.list(payload))payload$choices else NULL
        if(!is.list(choices))stop("Invalid dataset selection")
        all<-groups();known<-vapply(all,`[[`,character(1),"dataset_id")
        ids<-vapply(choices,function(x){
          scalar_text(x$dataset_id,"dataset_id");scalar_text(x$version_id,"version_id")
          if(!is.logical(x$selected)||length(x$selected)!=1L||is.na(x$selected))stop("Invalid selection state")
          index<-match(x$dataset_id,known)
          if(is.na(index)||!x$version_id%in%vapply(all[[index]]$versions,`[[`,character(1),"version_id"))stop("Dataset versions changed; reload the selection")
          x$dataset_id
        },character(1))
        if(anyDuplicated(ids))stop("Choose only one version per dataset")
        state$choices<-choices;state$notice<-NULL
        action_request(new_id(repo,"handoff_request"))
      },error=function(e)state$notice<-conditionMessage(e))
    })
    output$notice<-shiny::renderUI(if(!is.null(state$notice))shiny::div(class="alert alert-danger",role="alert",state$notice))
    output$dataset_list<-shiny::renderUI({
      m<-model()
      if(!length(m$display))return(shiny::p("No registered datasets. Add files in Configuration to get started."))
      # Native controls share one explicit event. A complete choice set survives
      # background refreshes without silently falling back to another version.
      change<-paste0("var r=this.closest('.harmonisation-selection-list'); Shiny.setInputValue(",json_text(session$ns("choices")),
        ",{choices:Array.from(r.querySelectorAll('[data-harmonisation-dataset]')).map(function(x){return {dataset_id:x.dataset.harmonisationDataset,version_id:x.querySelector('select').value,selected:x.querySelector('input[type=checkbox]').checked};})},{priority:'event'});")
      shiny::div(class="harmonisation-selection-list",lapply(m$display,function(x){
        g<-x$group;v<-x$version
        choices<-stats::setNames(vapply(g$versions,`[[`,character(1),"version_id"),
          vapply(g$versions,function(z)paste(z$label,substr(z$version_id,9,16),sep=" · "),character(1)))
        status<-if(v$ready)validation_status_label(v$validation_status) else v$reason
        shiny::tags$article(class=paste("harmonisation-dataset",if(x$checked)"is-selected"),`data-harmonisation-dataset`=g$dataset_id,
          shiny::div(class="harmonisation-dataset-row",
            shiny::tags$label(class="harmonisation-dataset-name",
              do.call(shiny::tags$input,c(list(type="checkbox",onchange=change,`aria-label`=paste("Select",g$display_name)),if(x$checked)list(checked="checked"))),
              shiny::span(shiny::strong(g$display_name),shiny::span(class="field-help",
                paste(length(v$resources),ngettext(length(v$resources),"source file","source files"),
                  if(is.null(v$table_count))"· Table count not recorded" else paste("·",v$table_count,ngettext(v$table_count,"table","tables")),
                  if(is.null(v$table_rows))"· Row count not recorded" else paste("·",format(v$table_rows,big.mark=","),ngettext(v$table_rows,"table row","table rows")))))),
            shiny::tags$label(class="harmonisation-version",shiny::span(class="field-help","Version to use"),
              shiny::tags$select(class="form-select",onchange=change,`aria-label`=paste(g$display_name,"version"),
                lapply(seq_along(choices),function(i)do.call(shiny::tags$option,c(list(value=unname(choices[i]),names(choices)[i]),
                  if(identical(unname(choices[i]),v$version_id))list(selected="selected"))))),
              if(!is.null(v$changes))shiny::span(class="field-help",paste(v$changes,ngettext(v$changes,"saved correction","saved corrections")))),
            shiny::div(class="harmonisation-validation",shiny::span(class=if(v$ready)"harmonisation-status" else "text-danger",status),
              shiny::p(class="field-help",paste(v$finding_count,ngettext(v$finding_count,"saved finding","saved findings"))))),
          shiny::tags$details(shiny::tags$summary("Validation and source details"),
            shiny::p(paste(vapply(v$resources,`[[`,character(1),"original_name"),collapse=" · ")),
            shiny::p(paste("Acquisition:",paste(unique(vapply(v$resources,`[[`,character(1),"acquisition_status")),collapse=", "))),
            shiny::p(paste("Version:",v$version_id)),shiny::p(paste("Configuration:",v$config_id,"· Validation:",v$validation_id)),
            shiny::p(class="field-help","Saved finding counts are not unique-row counts. Review of every finding is optional. Only requested checks are represented below."),
            lapply(v$coverage,function(c)shiny::p(paste(validation_family_label(c$family),validation_status_label(c$status),c$reason,sep=" · ")))))
      }))
    })
    output$selection_summary<-shiny::renderUI({
      m<-model();n<-length(m$selected)
      shiny::div(class="harmonisation-selection-summary",`aria-live`="polite",
        shiny::h3(paste(n,if(n==1L)"dataset selected" else "datasets selected")),
        if(n)shiny::p(class="field-help",paste(sum(vapply(m$selected,`[[`,numeric(1),"finding_count")),"saved findings across the selected versions.")),
        if(n&&!m$ready)shiny::div(class="alert alert-warning",role="status","One or more selected versions need attention. Choose a validated version or deselect that dataset to continue."),
        if(n&&m$ready)shiny::p(class="field-help","Unreviewed findings and coverage limitations accompany the selection. Cleaning is optional."))
    })
    output$continue_action<-shiny::renderUI({
      m<-model();n<-length(m$selected)
      validation_bound_button(session$ns,"continue",if(n)paste("Continue with",n,if(n==1L)"dataset" else "datasets") else "Select datasets to continue",
        list(token=m$token,request_id=action_request()),disabled=!m$ready)
    })
    shiny::observeEvent(input$continue,{
      tryCatch({
        m<-model();payload<-input$continue
        if(!is.list(payload)||!identical(payload$token,m$token)||!identical(payload$request_id,action_request()))stop("Selection changed; review the datasets and try again.")
        if(!m$ready)stop("Choose at least one dataset with completed validation for its latest configuration.")
        state$receipt<-save_harmonisation_selection(repo,m$selected,actor(),payload$request_id)
        action_request(new_id(repo,"handoff_request"))
        state$notice<-NULL
        navigate("harmonisation")
      },error=function(e)state$notice<-conditionMessage(e))
    })
    shiny::observeEvent(input$change,navigate("selection"))
    output$selected_inputs<-shiny::renderUI({
      saved<-state$receipt
      if(is.null(saved))return(shiny::p("Choose datasets in Validation's Dataset selection tab to begin."))
      all<-unlist(lapply(inventory(),function(g)g$versions),recursive=FALSE)
      stale<-any(vapply(saved$inputs,function(x)!any(vapply(all,function(y)
        identical(x$version_id,y$version_id)&&identical(x$token,y$token),logical(1))),logical(1)))
      shiny::tagList(if(stale)shiny::div(class="alert alert-warning",role="status",
          "This saved selection needs refreshing because a source, configuration or validation context changed. Use Change selection before proceeding."),
        shiny::p(class="field-help",paste("Selection saved",saved$created_at,"·",length(saved$inputs),"datasets")),
        lapply(saved$inputs,function(x){
          manifest<-get_input(repo,x$version_id);title<-manifest$metadata$title
          if(is.null(title))title<-paste(vapply(x$resources,`[[`,character(1),"original_name"),collapse=", ")
          shiny::div(class="harmonisation-saved-input",shiny::h3(title),shiny::p(paste(x$label,"·",x$finding_count,"saved findings")),
            shiny::p(class="field-help",paste("Dataset",substr(x$dataset_id,9,16))),
            shiny::p(class="field-help",paste(vapply(x$resources,`[[`,character(1),"original_name"),collapse=" · ")),
            shiny::tags$details(shiny::tags$summary("Saved validation baseline"),shiny::p(paste("Version:",x$version_id)),
              shiny::p(paste("Configuration:",x$config_id)),shiny::p(paste("Validation:",x$validation_id)),
              shiny::p(paste("Status:",validation_status_label(x$validation_status))),
              lapply(x$coverage,function(c)shiny::p(paste(validation_family_label(c$family),validation_status_label(c$status),c$reason,sep=" · ")))))
        }),shiny::p(class="field-help","Each dataset retains its tables, source versions and validation evidence."))
    })
    list(selection=shiny::reactive(state$receipt))
  })
}
