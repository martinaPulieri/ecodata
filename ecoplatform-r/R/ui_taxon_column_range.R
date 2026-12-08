taxon_column_range <- function(width,first,last,metadata=integer()) {
  position<-function(value,label){
    if(length(value)!=1L||is.na(value)||!grepl("^(0|[1-9][0-9]*)$",as.character(value)))stop("Choose a ",label," column")
    value<-as.numeric(value)
    if(value>=width)stop("Selected column is outside the source table")
    as.integer(value)
  }
  first<-position(first,"first");last<-position(last,"last")
  if(first>last)stop("The first column must be before or equal to the last column")
  metadata<-unique(vapply(as.list(metadata),position,integer(1),label="metadata"))
  span<-seq.int(first,last)
  list(selected=setdiff(span,metadata),excluded=intersect(span,metadata))
}

# Only drafts change here. Selection acknowledgement is checked before Run,
# preventing a fast confirmation from submitting values from before Apply/Clear.
workspace_taxon_range <- function(input,output,session,current_context,selected_table,approval) {
  ns<-session$ns;pending<-shiny::reactiveVal(NULL);message<-shiny::reactiveVal(NULL)
  seen<-new.env(parent=emptyenv());acted<-new.env(parent=emptyenv())
  current<-shiny::reactive({
    t<-selected_table();if(is.null(t))return(NULL)
    p<-scientific_duplicate_input_prefix(current_context()$token,t$table_id)
    if(!identical(input[[paste0(p,"profile")]],"abundance")||!identical(input[[paste0(p,"layout")]],"wide"))return(NULL)
    saved<-scientific_duplicate_comparisons(current_context()$config,t$table_id);saved<-if(length(saved)==1L)saved[[1]] else NULL
    if(!identical(scientific_content_mode(input,p,saved),"selected_fields"))return(NULL)
    list(table=t,prefix=p)
  })
  metadata<-function(p){
    roles<-c("record_ids","date","time","location","context","measure_type","unit")
    if(identical(input[[paste0(p,"replica_presence")]],"columns"))roles<-c(roles,"replica")
    kind<-input[[paste0(p,"coordinate_type")]]
    if(identical(kind,"geographic"))roles<-c(roles,"latitude","longitude","datum")
    if(identical(kind,"projected"))roles<-c(roles,"easting","northing","datum")
    unique(unlist(lapply(roles,function(k)input[[paste0(p,k)]]),use.names=FALSE))
  }
  shiny::observe({
    target<-pending();if(is.null(target))return()
    ctx<-current()
    if(is.null(ctx)||!identical(ctx$prefix,target$prefix)||
       setequal(as.character(input[[paste0(target$prefix,"values")]]),target$selected))pending(NULL)
  })
  output$scientific_taxon_range_controls<-shiny::renderUI({
    ctx<-current();if(is.null(ctx))return(NULL)
    p<-ctx$prefix;choices<-column_choices(ctx$table$schema)
    selected<-shiny::isolate(input[[paste0(p,"values")]])
    first<-shiny::isolate(input[[paste0(p,"range_first")]])
    last<-shiny::isolate(input[[paste0(p,"range_last")]])
    if(is.null(first))first<-if(length(selected))as.character(min(as.numeric(selected))) else ""
    if(is.null(last))last<-if(length(selected))as.character(max(as.numeric(selected))) else ""
    shiny::tagList(shiny::h4("Select a range of taxon columns"),
      shiny::p("Apply range replaces the current taxon selection. Assigned metadata is excluded. You can edit individual columns afterward."),
      shiny::selectInput(ns(paste0(p,"range_first")),"First taxon column",c("Choose first column"="",choices),selected=first),
      shiny::selectInput(ns(paste0(p,"range_last")),"Last taxon column",c("Choose last column"="",choices),selected=last),
      shiny::actionButton(ns(paste0(p,"range_apply")),"Apply range"),
      shiny::actionButton(ns(paste0(p,"range_clear")),"Clear selection"))
  })
  output$scientific_taxon_range_preview<-shiny::renderUI({
    ctx<-current();if(is.null(ctx))return(NULL)
    p<-ctx$prefix;choices<-column_choices(ctx$table$schema)
    selected<-unique(input[[paste0(p,"values")]])
    labels<-function(values)names(choices)[match(as.character(values),unname(choices))]
    items<-function(values)shiny::tags$ul(lapply(labels(values),shiny::tags$li))
    range<-tryCatch(taxon_column_range(length(choices),input[[paste0(p,"range_first")]],input[[paste0(p,"range_last")]],metadata(p)),error=identity)
    notice<-message()
    shiny::tagList(shiny::p(paste(length(selected),"taxon columns selected")),
      if(!is.null(notice)&&identical(notice$prefix,p))shiny::p(role="status",notice$text),
      shiny::tags$details(shiny::tags$summary("Selected columns"),if(length(selected))items(selected) else shiny::p("None.")),
      if(inherits(range,"error"))shiny::p(role="status",conditionMessage(range)) else shiny::tagList(
        shiny::p(paste("Range preview:",length(range$selected),"eligible taxon columns;",length(range$excluded),"metadata columns excluded.")),
        shiny::tags$details(shiny::tags$summary("Columns included by this range"),if(length(range$selected))items(range$selected) else shiny::p("None.")),
        shiny::tags$details(shiny::tags$summary(paste("Excluded metadata columns (",length(range$excluded),")",sep="")),
          if(length(range$excluded))items(range$excluded) else shiny::p("None."))))
  })
  click<-function(action){
    ctx<-current();if(is.null(ctx))return(NULL)
    n<-input[[paste0(ctx$prefix,action)]]
    if(is.null(n))return(NULL)
    list(prefix=ctx$prefix,count=n)
  }
  change<-function(action,clear=FALSE){
    event<-click(action);if(is.null(event))return()
    key<-paste0(event$prefix,action)
    previous<-if(exists(key,seen,inherits=FALSE))get(key,seen,inherits=FALSE) else NULL
    assign(key,event$count,seen)
    if(identical(previous,event$count)||event$count<=0)return()
    ctx<-current();p<-ctx$prefix
    target<-tryCatch(if(clear)integer() else taxon_column_range(length(ctx$table$schema$headers),
      input[[paste0(p,"range_first")]],input[[paste0(p,"range_last")]],metadata(p))$selected,error=identity)
    if(inherits(target,"error")){
      message(list(prefix=p,text=conditionMessage(target)));return()
    }
    approval$signature<-NULL
    assign(p,TRUE,acted)
    shiny::updateCheckboxInput(session,paste0(p,"confirmed"),value=FALSE)
    pending(list(prefix=p,selected=as.character(target)))
    message(list(prefix=p,text=if(clear)"Selection cleared. Confirm updated settings before running." else "Range applied. Review selected columns and confirm updated settings before running."))
    shiny::updateSelectInput(session,paste0(p,"values"),selected=as.character(target))
  }
  shiny::observeEvent(click("range_apply"),change("range_apply"),ignoreNULL=TRUE)
  shiny::observeEvent(click("range_clear"),change("range_clear",TRUE),ignoreNULL=TRUE)
  list(draft_selection=function(p,fallback){
    target<-shiny::isolate(pending())
    if(!is.null(target)&&identical(target$prefix,p))return(target$selected)
    value<-shiny::isolate(input[[paste0(p,"values")]])
    if(!is.null(value))value else if(exists(p,acted,inherits=FALSE))character() else fallback
  },assert_ready=function(p){
    target<-pending()
    if(!is.null(target)&&identical(target$prefix,p)&&
      !setequal(as.character(input[[paste0(p,"values")]]),target$selected))stop("Taxon selection is updating; wait for the selected columns before confirming")
  })
}
