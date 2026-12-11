# Saved views use only immutable SQL output and the run's own policy snapshot.
workspace_calendar_results<-function(input,output,session,repo,local) {
  ns<-session$ns;details<-NULL
  bind<-function(selected) {
    summary<-shiny::reactive({run<-selected();get_validation_summary(repo,run$operation_id)})
    details<<-shiny::reactive({
      s<-summary();labels<-s$calendar_rules$snapshot$classifications
      filter<-input$calendar_filter;if(is.null(filter)||!filter%in%names(labels))filter<-NULL
      size<-suppressWarnings(as.integer(input$calendar_page_size))
      if(length(size)!=1L||is.na(size)||!size%in%c(25L,50L,100L))size<-25L
      page<-suppressWarnings(as.integer(input$calendar_page));if(length(page)!=1L||is.na(page)||page<1L)page<-1L
      d<-query_validation_details(repo,s$run$operation_id,"calendar",page,size,filter)
      last<-max(1L,ceiling(d$total/size))
      if(page>last)d<-query_validation_details(repo,s$run$operation_id,"calendar",last,size,filter)
      d
    })
    shiny::observeEvent(list(input$validation_result,input$calendar_filter,input$calendar_page_size),
      shiny::updateNumericInput(session,"calendar_page",value=1),ignoreInit=TRUE)
    output$calendar_saved_panel<-shiny::renderUI({
      s<-summary();run<-s$run
      if(!"dates"%in%unlist(run$request$families))return(NULL)
      if(is.null(s$calendar_rules))return(shiny::tagList(shiny::h3("Calendar validity"),
        shiny::p("Calendar validity was not assessed in this historical run. Saved dates describe format matching only. Submit a new validation run to assess calendar validity.")))
      progress<-run$progress[run$progress$family=="calendar",,drop=FALSE]
      has_result<-nrow(DBI::dbGetQuery(repo$con,"SELECT operation_id FROM validation_results WHERE operation_id=?",params=list(run$operation_id)))>0L
      heading<-shiny::h3("Saved calendar validity")
      if(!has_result)return(shiny::tagList(heading,shiny::p("No final calendar results have been saved for this run."),
        if(nrow(progress))shiny::p(paste(validation_status_label(utils::tail(progress$status,1)),utils::tail(progress$message,1),sep=" — "))))
      labels<-s$calendar_rules$snapshot$classifications
      mappings<-Filter(function(m)m$family=="calendar",s$mappings)
      if(!length(mappings))return(shiny::tagList(heading,
        shiny::p("No calendar classifications were saved. Review run status and progress for cancellation or technical failure.")))
      filter<-shiny::isolate(input$calendar_filter);if(is.null(filter)||!filter%in%c("",names(labels)))filter<-""
      size<-suppressWarnings(as.integer(shiny::isolate(input$calendar_page_size)))
      if(length(size)!=1L||is.na(size)||!size%in%c(25L,50L,100L))size<-25L
      page<-suppressWarnings(as.integer(shiny::isolate(input$calendar_page)))
      if(length(page)!=1L||is.na(page)||page<1L)page<-1L
      shiny::tagList(heading,
        shiny::tags$details(shiny::tags$summary("Calendar summary & policy"),
        shiny::p(paste("Saved with revision",run$frozen$configuration$revision,"and its exact source snapshot. Available after reload or restart.")),
        shiny::p(paste("Calendar policy:",s$calendar_rules$snapshot$policy_version,"—",s$calendar_rules$version,
          "— Engine:",s$calendar_rules$snapshot$engine_version)),
        shiny::p("Counts are per mapped date field/group. Timestamp and interval checks assess calendar-date components; time, timezone and interval ordering are not assessed."),
        if(any(vapply(mappings,function(m)!identical(m$status,"completed"),logical(1))))
          shiny::div(class="alert alert-warning","Some calendar fields could not be fully assessed. Review saved coverage and classifications."),
        shiny::tags$table(class="table table-sm",shiny::tags$tbody(lapply(names(labels),function(k)
          shiny::tags$tr(shiny::tags$th(labels[[k]]),shiny::tags$td(s$calendar_counts[[k]])))))),
        shiny::tags$details(shiny::tags$summary("Full calendar record table"),
          shiny::div(class="table-scroll",shiny::tableOutput(ns("calendar_saved_details"))),
          shiny::div(class="results-pagination-footer",
            shiny::uiOutput(ns("calendar_saved_page_info")),
            shiny::div(class="results-record-controls",
              shiny::selectInput(ns("calendar_page_size"),"Calendar rows per page",c(25,50,100),selected=size),
              shiny::numericInput(ns("calendar_page"),"Calendar page",value=page,min=1,step=1)))))
    })
    output$calendar_saved_page_info<-shiny::renderUI({d<-details();shiny::p(paste(d$total,"saved calendar records matching this view. Page",d$page,"of",max(1,ceiling(d$total/d$page_size))))})
    calendar_rows<-shiny::reactive({
      d<-details();s<-summary()
      if(!length(d$records))return(data.frame(Information="No saved calendar records on this page. See saved coverage."))
      format_labels<-c(matched="Matched",mismatch="Format mismatch",missing="Missing",incomplete="Incomplete",not_assessed="Not assessed")
      calendar_labels<-c(valid="Valid",invalid="Invalid",not_assessed="Not assessed",not_fully_assessable="Not fully assessable")
      do.call(rbind,lapply(d$records,function(r){
        a<-r$assessment;table<-r$mapping$table
        resources<-Filter(function(x)identical(x$resource_id,table$resource_id),s$run$frozen$resources)
        name<-if(!is.null(table$member))table$member else if(length(resources))resources[[1]]$original_name else r$table_id
        data.frame(Table=name,Row=r$row_number,
          Fields=paste(vapply(r$mapping$columns,function(c)paste0(c$original_header," [",c$position,"]"),character(1)),collapse="; "),
          Original=json_text(r$original_values),"Confirmed format"=if(is.null(a$pattern))"Not confirmed" else a$pattern$format,
          "Century policy"=century_policy_label(r$mapping$century_policy),
          "Interpreted year"=if(is.null(a$year_resolution))"" else as.character(a$year_resolution$interpreted_year),
          "Format result"=unname(format_labels[a$format_status]),"Calendar result"=unname(calendar_labels[a$calendar_status]),
          Precision=if(is.null(a$precision))"Unspecified" else a$precision,Classification=s$calendar_rules$snapshot$classifications[[r$status]],
          Explanation=a$explanation,check.names=FALSE)
      }))
    })
    output$calendar_saved_details<-shiny::renderTable(calendar_rows(),striped=TRUE,rownames=FALSE,spacing="s")
    output$calendar_saved_records<-shiny::renderUI(results_record_cards(calendar_rows()))
  }
  list(bind=bind,details=function()details())
}
