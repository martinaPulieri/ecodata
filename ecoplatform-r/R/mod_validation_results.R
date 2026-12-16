# SQL-backed result browsing never rereads current input files or parser settings.
workspace_validation_results<-function(input,output,session,repo,current_context,local,calendar=NULL) {
  cleaning_request<-shiny::reactiveVal(NULL)
  cleaning_counts<-shiny::reactiveVal(NULL)
  counts_jobs<-workspace_task_controller(repo,session,function(e){
    cleaning_counts(list(key=shiny::isolate(paste(local$selected_run$operation_id,current_context()$token)),
      error=conditionMessage(e),flagged=0L,date_count=0L,control_count=0L))
  })
  shiny::observe({if(counts_jobs$busy()){shiny::invalidateLater(300,session);shiny::isolate(counts_jobs$poll())}})
  selected<-shiny::reactive({
    ctx<-current_context()
    id<-input$validation_result
    run<-local$selected_run
    shiny::req(id,run,identical(run$operation_id,id))
    shiny::req(run$frozen$version_id==ctx$version_id)
    run
  })
  if(!is.null(calendar))calendar$bind(selected)
  shiny::observeEvent(list(input$validation_result,current_context()$token),cleaning_request(NULL),ignoreNULL=FALSE,priority=30)
  clean_scope<-shiny::reactive({
    run<-selected();ctx<-current_context()
    eligible<-run$status%in%c("completed","completed_with_limitations")&&identical(ctx$workspace_state,"active")&&
      identical(run$frozen$config_id,ctx$config$config_id)&&
      identical(utils::tail(list_configurations(repo,ctx$version_id)$config_id,1),ctx$config$config_id)
    key<-paste(run$operation_id,ctx$token);counts<-cleaning_counts()
    ready<-!is.null(counts)&&identical(counts$key,key)
    list(eligible=eligible,pending=eligible&&!ready,key=key,
      flagged=if(ready)counts$flagged else 0L,date_count=if(ready)counts$date_count else 0L,
      control_count=if(ready)counts$control_count else 0L,error=if(ready)counts$error else NULL,run=run,token=ctx$token)
  })
  shiny::observe({
    scope<-clean_scope()
    if(!scope$pending||counts_jobs$busy())return(invisible(NULL))
    ctx<-current_context();key<-scope$key
    counts_jobs$start("cleaning_counts",list(context=ctx,operation_id=scope$run$operation_id),
      current=function()identical(paste(selected()$operation_id,current_context()$token),key),
      success=function(result)cleaning_counts(c(list(key=key),result)))
  })
  output$results_clean_action<-shiny::renderUI({
    scope<-clean_scope()
    shiny::tagList(shiny::p(class="field-help",if(!scope$eligible)"Cleaning requires completed Results for the current source and latest configuration." else
      if(scope$pending)"Preparing cleaning options from saved results..." else if(!is.null(scope$error))paste("Cleaning options unavailable:",scope$error) else
      if(!scope$flagged)"No supported saved cleaning findings in this run." else if(scope$control_count)
        paste(scope$control_count,"character issues available for review. Only eligible boundary BEL / DEL corrections can be applied; excluded issues stay unchanged.") else if(scope$date_count)
        paste(scope$date_count,"date-format and timestamp corrections available from saved Results. Ambiguous or invalid dates stay unchanged.") else "Review the extra-whitespace findings before applying corrections."),
      validation_bound_button(session$ns,"results_clean","Clean",list(token=scope$token,operation_id=scope$run$operation_id),
        disabled=!scope$eligible||!scope$flagged))
  })
  shiny::observeEvent(input$results_clean,{
    cleaning_request(NULL)
    tryCatch({
      payload<-input$results_clean;scope<-clean_scope()
      if(!is.list(payload)||!identical(payload$token,scope$token)||!identical(payload$operation_id,scope$run$operation_id)||
         !scope$eligible||!scope$flagged)stop("Results context changed; select the completed run and try Clean again")
      assert_workspace_active(repo,scope$run$frozen$version_id)
      cleaning_request(list(operation_id=scope$run$operation_id,token=scope$token))
      shiny::updateTabsetPanel(session,"view",selected="cleaning")
    },error=function(e)shiny::showNotification(conditionMessage(e),type="error",session=session))
  })
  shiny::observeEvent(selected(),{
    run<-selected();current<-shiny::isolate(input$validation_detail)
    if(isTRUE(current%in%c("dates","calendar")) && "dates"%in%unlist(run$request$families)) {
      shiny::updateSelectInput(session,"validation_detail",selected="date_checks")
    } else if(is.null(current)||!current%in%unname(results_navigation_choices(run))) {
      shiny::updateSelectInput(session,"validation_detail",selected="findings")
    }
  })
  summary<-shiny::reactive({run<-selected();get_validation_summary(repo,run$operation_id)})
  finding_counts<-shiny::reactive({
    run<-selected()
    DBI::dbGetQuery(repo$con,"SELECT family,severity,count(*) AS count FROM validation_findings WHERE operation_id=? GROUP BY family,severity",params=list(run$operation_id))
  })
  output$results_overview<-shiny::renderUI({
    s<-summary();counts<-finding_counts()
    shiny::tagList(
      shiny::p(class="results-run-meta",paste(validation_status_label(s$run$status),"· Saved revision",s$run$frozen$configuration$revision,"· Operator:",s$run$request$actor_id)),
      shiny::div(class="results-overview",
        shiny::span(paste(length(setdiff(unname(results_navigation_choices(s$run)),c("all_issues","findings","checks","duplicates","scientific_duplicates"))),"check views")),
        shiny::span(class="results-error",paste(sum(counts$count[counts$severity%in%c("critical","error")]),"errors / critical findings")),
        shiny::span(class="results-warning",paste(sum(counts$count[counts$severity=="warning"]),"warnings")),
        shiny::span(paste(sum(counts$count[counts$severity=="information"]),"information findings"))),
      shiny::p(class="results-count-note","Counts are saved findings, not unique rows. See check summaries for incomplete or unevaluated populations."),
      if(any(s$run$progress$status=="failed"))shiny::div(class="alert alert-warning",paste(unique(s$run$progress$message[s$run$progress$status=="failed"]),collapse="; ")))
  })
  output$results_navigator<-shiny::renderUI({
    s<-summary();model<-results_navigation_model(s,finding_counts())
    choice<-input$validation_detail
    if(is.null(choice)||!choice%in%vapply(model,`[[`,character(1),"kind"))choice<-model[[1]]$kind
    results_navigator_ui(model,choice,session$ns)
  })
  output$results_selected_heading<-shiny::renderUI({
    s<-summary();choices<-results_navigation_choices(s$run);kind<-input$validation_detail
    if(is.null(kind)||!kind%in%choices)kind<-unname(choices[[1]])
    item<-Filter(function(x)x$kind==kind,results_navigation_model(s,finding_counts()))[[1]]
    shiny::div(class="results-selected-heading",shiny::h3(item$label),shiny::p(class="muted",item$status))
  })
  output$results_selected_summary<-shiny::renderUI(results_selected_summary(summary(),input$validation_detail))
  output$results_taxonomy_summary<-shiny::renderUI({
    if(identical(input$validation_detail,"taxonomy"))taxonomy_summary_ui(summary()) else NULL
  })
  issues<-shiny::reactive({
    run<-selected()
    kind<-input$validation_detail
    if(is.null(kind)||!kind%in%unname(results_navigation_choices(run)))kind<-"findings"
    page<-suppressWarnings(as.integer(input$results_issue_page))
    if(length(page)!=1L||is.na(page)||page<1L)page<-1L
    size<-suppressWarnings(as.integer(input$results_issue_page_size))
    if(length(size)!=1L||is.na(size)||!size%in%c(5L,10L,25L,50L,100L))size<-25L
    query_results_issues(repo,run$operation_id,kind,page,size)
  })
  shiny::observeEvent(list(input$validation_detail,input$validation_result,input$results_issue_page_size),{
    shiny::updateNumericInput(session,"results_issue_page",value=1)
  },ignoreInit=TRUE)
  output$results_error_table<-shiny::renderUI({
    results_issue_table(issues()$records,selected(),summary())
  })
  output$results_issue_page_info<-shiny::renderUI({
    d<-issues();last<-max(1L,ceiling(d$total/d$page_size))
    start<-if(d$total) (d$page-1L)*d$page_size+1L else 0L
    end<-min(d$page*d$page_size,d$total)
    shiny::p(class="results-count-note",paste0("Showing ",start,"–",end," of ",d$total," saved issues · Page ",d$page," of ",last))
  })
  shiny::observe({
    d<-issues();requested<-input$results_issue_page
    if(!is.null(requested)&&!identical(as.integer(requested),as.integer(d$page)))
      shiny::updateNumericInput(session,"results_issue_page",value=d$page)
  })
  output$validation_summary<-shiny::renderUI({
    s<-summary();run<-s$run
    has_result<-nrow(DBI::dbGetQuery(repo$con,"SELECT operation_id FROM validation_results WHERE operation_id=?",params=list(run$operation_id)))>0L
    shiny::tagList(shiny::h3(validation_status_label(run$status)),
      shiny::p(paste("Saved revision",run$frozen$configuration$revision,"\u2014 Operator:",run$request$actor_id)),
      shiny::p(if(is.null(s$calendar_rules))"These are saved results for the run's exact configuration. Date recognition is not calendar validation; findings do not change original data." else
        "These are saved results for the run's exact configuration. Date format recognition and calendar validity are separate assessments; findings do not change original data."),
      if(!has_result)shiny::div(class="alert alert-info","No final results have been saved for this run.",utils::tail(run$events$reason,1)),
      if(has_result)shiny::tagList(
        if("geography"%in%unlist(run$request$families)) {
          progress<-run$progress[run$progress$family=="geography",,drop=FALSE]
          if(nrow(progress))shiny::p(paste("Coordinates and geography:",validation_status_label(utils::tail(progress$status,1)),
            "—",utils::tail(progress$message,1)))
        },
        shiny::div(class="validation-counts",
          if("dates"%in%unlist(run$request$families))validation_counts_table("Date classifications",s$date_counts),
          if("linkage"%in%unlist(run$request$families))validation_counts_table("Linkage outcomes",s$linkage_counts)),
        if(length(s$geography_counts))validation_geography_counts(s$geography_counts,s$geography_rule_names),
        if("structure"%in%unlist(run$request$families))structure_summary_ui(s,run),
        if("categories"%in%unlist(run$request$families))category_summary_ui(s),
        if("taxonomy"%in%unlist(run$request$families))taxonomy_summary_ui(s),
        if("duplicates"%in%unlist(run$request$families))duplicate_summary_ui(s),
        if("scientific_duplicates"%in%unlist(run$request$families))scientific_duplicate_summary_ui(s),
        if(nrow(s$findings))shiny::p(paste("Saved findings:",paste(paste(s$findings$severity,s$findings$count),collapse="; "))),
        shiny::h3("Coverage by table, mapped field or relationship"),
        shiny::tags$table(class="table table-striped validation-coverage",
          shiny::tags$thead(shiny::tags$tr(lapply(c("Check","Mapping","State","Population","Evaluated","Unassessed / unclassified units","Explanation"),shiny::tags$th))),
          shiny::tags$tbody(lapply(s$mappings,function(m){
            population<-if(m$family%in%c("dates","calendar","geography","structure","duplicates","scientific_duplicates","units","categories","taxonomy"))m$population_count else m$extension_population
            evaluated<-if(m$family%in%c("dates","calendar","geography","structure","duplicates","scientific_duplicates","units","categories","taxonomy"))m$evaluated_rows else m$evaluated_measurements
            label<-if(m$family=="geography")paste(m$group_id,validation_geography_table_label(run,m$table_id),sep=" — ") else
              if(m$family%in%c("structure","duplicates","scientific_duplicates"))validation_geography_table_label(run,m$table_id) else
              if(is.null(m$mapping_id))"Unresolved mapping" else m$mapping_id
            values<-list(validation_family_label(m$family),label,
              validation_status_label(m$status),if(is.null(population))"Unknown" else population,evaluated,
              if(is.null(m$unclassified_rows))"Unknown" else m$unclassified_rows,m$reason)
            shiny::tags$tr(lapply(values,shiny::tags$td))
          })))),
      if(any(run$progress$status=="failed"))shiny::div(class="alert alert-warning",
        paste(run$progress$message[run$progress$status=="failed"],collapse="; ")))
  })
  shiny::observeEvent(input$validation_detail,{
    choices<-switch(input$validation_detail,
      categories=c("All category values"="","Exact allowed values"="allowed","Possible case variants"="case_variant","Possible whitespace variants"="whitespace_variant","Possible case and whitespace variants"="case_whitespace_variant","Unlisted values"="unlisted","Empty values"="blank","Whitespace-only values"="whitespace_only","Membership not assessed"="not_assessed"),
      units=c("All unit findings"="","Not found in QUDT"="not_found","Ambiguous match"="ambiguous","Deprecated entry"="deprecated","Missing unit"="missing","Not assessed"="not_assessed"),
      dates=c("All statuses"="",Recognised="recognised",Ambiguous="ambiguous",Unrecognised="unrecognised",Missing="missing",Incomplete="incomplete","Not evaluated"="not_evaluated"),
      linkage=c("All outcomes"="",Linked="linked",Ambiguous="ambiguous","Missing reference"="missing_reference","Unresolved reference"="unresolved_reference","Not evaluated"="not_evaluated"),
      geography=c("All outcomes"="",Pass="pass",Finding="finding",Uncertain="uncertain","Not evaluated"="not_evaluated","Not applicable"="not_applicable"),
      structure=c("All severities"="",Warning="warning",Information="information"),
      duplicate_check=c("All outcomes"="","Matching selected values"="user_match","Missing comparison data"="user_missing","Exact repeated rows"="exact","Copied content with different IDs"="copied_content","Matching scientific information"="matching","Conflicting values"="conflicting","Insufficient selected information"="insufficient"),
      duplicates=c("All groups"="",Warning="warning"),
      scientific_duplicates=c("All outcomes"="","Matching scientific information"="matching",
        "Conflicting values"="conflicting","Insufficient selected information"="insufficient"),
      findings=c("All severities"="",Critical="critical",Error="error",Warning="warning",Information="information"),c("All checks"=""))
    shiny::updateSelectInput(session,"validation_filter",choices=choices,selected="")
    shiny::updateNumericInput(session,"validation_page",value=1)
  })
  shiny::observeEvent(list(input$validation_result,input$validation_filter,input$validation_page_size),
    shiny::updateNumericInput(session,"validation_page",value=1),ignoreInit=TRUE)
  details<-shiny::reactive({
    run<-selected()
    kind<-input$validation_detail
    if(identical(kind,"all_issues"))kind<-"findings"
    if(is.null(kind)||!kind%in%c("date_checks","dates","calendar","linkage","geography","structure","duplicates","scientific_duplicates","duplicate_check","units","categories","taxonomy","findings","checks"))kind<-"findings"
    page<-suppressWarnings(as.integer(input$validation_page));if(length(page)!=1L||is.na(page)||page<1L)page<-1L
    size<-suppressWarnings(as.integer(input$validation_page_size));if(length(size)!=1L||is.na(size)||!size%in%c(1L,25L,50L,100L))size<-25L
    filter<-input$validation_filter
    # Changing detail kind can leave a stale browser filter until its update
    # arrives. Ignore incompatible filters rather than silently hiding rows.
    allowed<-switch(kind,dates=c("recognised","ambiguous","unrecognised","missing","incomplete","not_evaluated"),
      categories=category_classes(),
      units=c("not_found","ambiguous","deprecated","missing","not_assessed"),
      linkage=c("linked","ambiguous","missing_reference","unresolved_reference","not_evaluated"),
      geography=c("pass","finding","uncertain","not_evaluated","not_applicable"),
      structure=c("warning","information"),
      duplicate_check=c("exact","copied_content","matching","conflicting","insufficient","user_match","user_missing"),
      duplicates="warning",
      scientific_duplicates=c("matching","conflicting","insufficient"),
      findings=c("critical","error","warning","information"),character())
    if(is.null(filter)||!filter%in%allowed)filter<-NULL
    if(kind=="date_checks")query_date_result_details(repo,run$operation_id,page,size) else
      query_validation_details(repo,run$operation_id,kind,page,size,filter)
  })
  output$validation_page_info<-shiny::renderUI({
    d<-details();shiny::p(paste(d$total,"saved records matching this view. Page",d$page,"of",max(1,ceiling(d$total/d$page_size)),"\u2014",d$page_size,"rows per page."))
  })
  record_rows<-shiny::reactive({
    d<-details();kind<-input$validation_detail
    if(identical(kind,"date_checks"))return(results_date_record_rows(d$records,selected(),summary()))
    if(identical(kind,"all_issues"))kind<-"findings"
    if(identical(kind,"calendar"))return(data.frame(Information="See the saved calendar validity view."))
    if(!length(d$records))return(data.frame(Information="No saved records on this page. See coverage for unevaluated or unclassified populations."))
    rows<-lapply(d$records,function(r){
      table_ids<-r[["table_id"]]
      if(is.null(table_ids))table_ids<-unlist(r[["table_ids"]])
      binding<-list(Table=if(!length(table_ids))"" else paste(vapply(table_ids,function(id)validation_geography_table_label(selected(),id),character(1)),collapse="; "),
        Group=if(is.null(r$group_id))"" else r$group_id,Mapping=if(is.null(r$mapping_id))"" else r$mapping_id)
      if(kind=="units")return(unit_finding_record(r,binding$Table))
      if(kind=="categories")return(category_inventory_record(r,binding$Table))
      if(kind=="taxonomy")return(taxonomy_finding_record(r,binding$Table))
      if(kind%in%c("duplicate_check","duplicates")&&identical(r$contract_version,"user-duplicate-group-1.0"))return(data.frame(
        Table=binding$Table,Comparison=r$comparison$name,Outcome=duplicate_outcome_label(r),Members=r$member_count,Rows=duplicate_rows_display(r),
        "Compared columns"=duplicate_column_display(r,r$comparison$columns),
        "Rows, IDs and source values"=duplicate_original_display(r),Explanation=r$reason,check.names=FALSE))
      if(kind=="duplicate_check")return(data.frame(Table=binding$Table,Outcome=duplicate_outcome_label(r),Precision=duplicate_precision_label(r),Members=r$member_count,Rows=duplicate_rows_display(r),
        "Source values"=if(identical(r$family,"scientific_duplicates"))duplicate_member_values_display(r) else duplicate_original_display(r),
        Explanation=r$reason,check.names=FALSE))
      if(kind=="scientific_duplicates")return(data.frame(binding,Outcome=scientific_duplicate_label(r$classification),
        Profile=geographic_display(r$comparison$profile),Precision=duplicate_precision_label(r),Members=r$member_count,Rows=duplicate_rows_display(r),
        "Selected scientific values"=duplicate_member_values_display(r),
        "Differing source columns"=duplicate_column_display(r,r$differing_columns),
        "Missing selected columns"=duplicate_column_display(r,r$missing_columns),
        Explanation=r$reason,check.names=FALSE))
      if(kind=="duplicates")return(data.frame(binding,Rule=r$rule_id,Severity=r$severity,
        Members=r$member_count,Rows=duplicate_rows_display(r),
        "Identical source values"=duplicate_original_display(r),Explanation=r$reason,check.names=FALSE))
      if(kind=="structure")return(data.frame(binding,Rule=r$rule_id,Severity=r$severity,Location=structure_location_label(r),
        Field=paste0("[",r$column$position+1L,"] ",structure_visible_text(r$column$original_header,64L)),
        Original=if(identical(r$target$kind,"column"))structure_examples_display(r$profile) else structure_original_display(r$original_values[[1]]),
        Visible=if(identical(r$target$kind,"column"))"See numeric/text examples" else r$visible_value,
        Characters=if(identical(r$target$kind,"column"))"Not applicable" else paste(paste0(unlist(r$codepoints)," @",unlist(r$positions)),collapse="; "),
        "Evidence limit"=if(identical(r$target$kind,"column"))paste("Up to three examples per group;",r$profile$coverage,"row coverage") else if(isTRUE(r$positions_truncated))paste("First",length(r$positions),"of",r$matched_character_count,"matched characters") else "All matched character positions",
        Explanation=r$reason,check.names=FALSE))
      if(kind=="findings")return(data.frame(binding,Rule=r$rule_id,Severity=r$severity,Locations=if(identical(r$family,"scientific_duplicates")||identical(r$family,"duplicates"))duplicate_rows_display(r) else if(identical(r$family,"structure"))structure_location_label(r) else paste(unlist(r$row_locators),collapse="; "),
        Original=if(identical(r$family,"scientific_duplicates"))duplicate_member_values_display(r) else if(identical(r$family,"duplicates"))duplicate_original_display(r) else if(identical(r$family,"structure")) {
          if(identical(r$target$kind,"column"))structure_examples_display(r$profile) else structure_original_display(r$original_values[[1]])
        } else paste(vapply(r$original_values,function(x)json_text(x),character(1)),collapse="; "),
        Explanation=geographic_display(r$reason),check.names=FALSE))
      if(kind=="checks")return(data.frame(binding,Rule=r$rule_id,Applicability=geographic_display(r$applicability),State=geographic_display(r$execution_state),
        Population=if(is.null(r$population_count))"Unknown" else r$population_count,Evaluated=r$evaluated_count,Coverage=geographic_display(r$coverage),Explanation=geographic_display(r$reason),check.names=FALSE))
      if(kind=="linkage")return(data.frame(Table=r$mapping$extension$table$member,Mapping=r$mapping_id,Row=r$row_number,Outcome=r$outcome,Reference=json_text(r$original_reference),
        Targets=length(r$candidate_core_locators),"Candidate rows"=paste(unlist(r$candidate_core_locators),collapse="; "),check.names=FALSE))
      if(kind=="geography")return(data.frame(Table=validation_geography_table_label(selected(),r$table_id),Group=r$group_id,Row=r$row_number,Outcome=geographic_display(r$status),
        `Y / Latitude`=json_text(if(is.null(r$coordinate$original_values$y))r$coordinate$original_values$latitude else r$coordinate$original_values$y),
        `X / Longitude`=json_text(if(is.null(r$coordinate$original_values$x))r$coordinate$original_values$longitude else r$coordinate$original_values$x),
        "Declared CRS"=if(is.null(r$coordinate$crs$original))"Unknown" else r$coordinate$crs$original,
        "Original context"=json_text(r$original_values),
        "Rule outcomes"=paste(vapply(r$checks,function(c)paste(c$rule_id,geographic_display(c$outcome),geographic_display(c$reason),sep=": "),character(1)),collapse="; "),
        geographic_locality_result_fields(r),
        "Spatial evidence"=json_text(r$evidence),"Review margins (m)"=json_text(r$margin_m),
        Limitations=paste(geographic_display(unlist(r$limitations)),collapse="; "),check.names=FALSE))
      data.frame(Table=if(is.null(r$mapping$table$member))r$table_id else r$mapping$table$member,Mapping=r$mapping_id,Row=r$row_number,Role=r$date_role,Status=r$status,Precision=if(is.null(r$date_precision))"" else r$date_precision,
        Fields=paste(vapply(r$mapping$columns,function(c)paste0(c$original_header," [",c$position,"]"),character(1)),collapse="; "),
        Original=paste(paste(names(r$original_values),vapply(r$original_values,function(x)json_text(x),character(1)),sep="="),collapse="; "),
        Patterns=paste(vapply(r$candidates,function(c)c$pattern$format,character(1)),collapse="; "),
        Widths=paste(paste(names(r$observed_widths),unlist(r$observed_widths),sep="="),collapse="; "),
        "Missing components"=paste(unlist(r$missing_components),collapse="; "),check.names=FALSE)
    })
    do.call(rbind,rows)
  })
  output$validation_details<-shiny::renderTable(record_rows(),striped=TRUE,rownames=FALSE,spacing="s")
  output$results_records<-shiny::renderUI(results_record_cards(record_rows()))
  output$validation_context<-shiny::renderText({
    run<-selected()
    paste("Source version:",run$frozen$version_id,"\nConfiguration:",run$frozen$config_id,
      "\nConfiguration hash:",run$frozen$config_hash,"\nFrozen request hash:",run$frozen_hash,
      "\nApplication code hash:",run$frozen$code_hash,
      if(!is.null(run$frozen$scientific_duplicate_rules))paste("\nScientific duplicate rule catalogue:",run$frozen$scientific_duplicate_rules$version,
        "\nScientific duplicate rule snapshot hash:",run$frozen$scientific_duplicate_rules$sha256) else "",
      if(!is.null(run$frozen$duplicate_rules))paste("\nExact-row rule catalogue:",run$frozen$duplicate_rules$version,
        "\nExact-row rule snapshot hash:",run$frozen$duplicate_rules$sha256) else "",
      if(!is.null(run$frozen$structure_rules))paste("\nStructural rule catalogue:",run$frozen$structure_rules$version,
        "\nStructural rule snapshot hash:",run$frozen$structure_rules$sha256) else "",
      if(!is.null(run$frozen$calendar_rules))paste("\nCalendar rule catalogue:",run$frozen$calendar_rules$version,
        "\nCalendar policy:",run$frozen$calendar_rules$snapshot$policy_version,"\nCalendar engine:",run$frozen$calendar_rules$snapshot$engine_version,
        "\nCalendar rule snapshot hash:",run$frozen$calendar_rules$sha256) else "",
      if(!is.null(run$frozen$geographic_reference))paste("\nReference snapshot:",run$frozen$geographic_reference$manifest$reference_id,
        "\nReference manifest hash:",run$frozen$geographic_reference$manifest_hash,
        "\nReference folder:",if(is.null(run$frozen$geographic_reference$root))"Not supplied" else run$frozen$geographic_reference$root) else "",
      "\nSource files:",paste(vapply(run$frozen$resources,function(r)paste(r$original_name,r$sha256),character(1)),collapse="\n"))
  })
  list(details=details,summary=summary,issues=issues,cleaning_request=cleaning_request)
}

geographic_display <- function(x) gsub("_"," ",x,fixed=TRUE)

validation_geography_table_label <- function(run,table_id) {
  groups<-geographic_groups(run$frozen$configuration,table_id)
  if(!length(groups)) {
    for(resource in run$frozen$resources) {
      prefix<-paste0(resource$resource_id,":")
      if(startsWith(table_id,prefix)) {
        member<-substring(table_id,nchar(prefix)+1L)
        return(if(member=="table")resource$original_name else paste(resource$original_name,member,sep=" / "))
      }
    }
    return(table_id)
  }
  table<-groups[[1]]$table
  if(!is.null(table$member))return(table$member)
  resources<-Filter(function(r)identical(r$resource_id,table$resource_id),run$frozen$resources)
  if(length(resources))resources[[1]]$original_name else table_id
}

validation_geography_counts <- function(counts,names_by_rule=list()) {
  columns<-c("pass","finding","uncertain","not_evaluated","not_applicable")
  shiny::div(shiny::h3("Geographic rule outcomes"),
    shiny::p("Counts are per rule and mapped group. One row may contribute to several rules; these are not unique-row totals."),
    shiny::tags$table(class="table table-sm",
      shiny::tags$thead(shiny::tags$tr(lapply(c("Rule","Pass","Finding","Uncertain","Not evaluated","Not applicable"),shiny::tags$th))),
      shiny::tags$tbody(lapply(sort(names(counts)),function(id)shiny::tags$tr(
        shiny::tags$th(if(is.null(names_by_rule[[id]]))id else paste(id,names_by_rule[[id]],sep=" — ")),
        lapply(columns,function(s)shiny::tags$td(if(is.null(counts[[id]][[s]]))"Unknown" else counts[[id]][[s]])))))))
}

validation_counts_table<-function(title,counts) {
  labels<-c(recognised="Recognised",ambiguous="Ambiguous",unrecognised="Unrecognised",missing="Missing",incomplete="Incomplete",not_evaluated="Not evaluated",
    listed="QUDT-listed",not_found="Not found in QUDT",deprecated="Deprecated QUDT entry",not_assessed="Not assessed",dimensionless="Explicitly dimensionless",custom="Custom declaration (annotation subset)",
    linked="Uniquely linked",missing_reference="Missing reference",unresolved_reference="Unresolved reference")
  shiny::div(shiny::h3(title),shiny::tags$table(class="table table-sm",
    shiny::tags$tbody(lapply(names(counts),function(label)shiny::tags$tr(shiny::tags$th(labels[[label]]),shiny::tags$td(counts[[label]]))))))
}
