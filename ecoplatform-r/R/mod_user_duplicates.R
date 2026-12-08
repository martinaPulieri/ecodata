# New workspace editor; legacy scientific modules remain available to history/API.
workspace_user_duplicates <- function(input,output,session,repo,current_context,prepared_request,state) {
  ns<-session$ns
  active<-validation_information_section(input,current_context,c("duplicate_check","duplicates"))
  tables<-stable_information_tables(prepared_request,current_context)
  drafts<-shiny::reactiveValues(items=list(),pending=list(),visited=list());seen<-new.env(parent=emptyenv())
  selected<-shiny::reactive({ts<-tables();id<-input$ud_table;if(is.null(id)&&length(ts))return(ts[[1]]);found<-Filter(function(t)identical(t$table_id,id),ts);if(length(found))found[[1]] else NULL})
  table_key<-function(t)paste(current_context()$token,t$table_id,sep=":")
  prefix<-function(id,t=selected())paste0("ud_",substr(hash_text(paste(table_key(t),id)),1,14),"_")
  saved_entry<-function(t){
    settings<-user_duplicate_settings(current_context()$config)
    saved<-Filter(function(x)identical(x$table$table_id,t$table_id),settings$tables)
    if(length(saved))saved[[1]] else NULL
  }
  compatible<-function(t,saved){
    resource<-Filter(function(r)identical(r$resource_id,t$resource_id),prepared_request()$preparation$resources)
    !is.null(saved)&&contract_equal(saved$table,t$schema)&&identical(saved$reading_hash,scientific_reading_hash(t))&&
      length(resource)==1L&&identical(saved$source_sha256,resource[[1]]$sha256)
  }
  initial<-function(t){
    saved<-saved_entry(t)
    if(compatible(t,saved))saved$comparisons else list(list(comparison_id="entire",name="Exact repeated rows",mode="entire",columns=integer(),blank_policy="literal",display_id_columns=integer()))
  }
  rules<-function(t=selected()){
    if(is.null(t))return(list())
    stored<-drafts$items[[table_key(t)]]
    if(is.null(stored))initial(t) else stored
  }
  rule_ids<-shiny::reactive(vapply(rules(),`[[`,character(1),"comparison_id"))
  value<-function(p,key,default){v<-input[[paste0(p,key)]];if(is.null(v))default else v}
  display_ids<-function(p,d){
    v<-input[[paste0(p,"ids")]]
    if(!is.null(v))return(v)
    if(exists(paste0(p,"ids"),seen,inherits=FALSE))character() else as.character(unlist(d$display_id_columns))
  }
  columns<-function(p,d){
    target<-drafts$pending[[p]]
    if(!is.null(target))return(target)
    v<-input[[paste0(p,"columns")]]
    if(!is.null(v)){assign(p,TRUE,seen);return(v)}
    if(exists(p,seen,inherits=FALSE))character() else as.character(unlist(d$columns))
  }
  read_rule<-function(d,t){
    p<-prefix(d$comparison_id,t);mode<-value(p,"mode",d$mode)
    target<-drafts$pending[[p]]
    if(mode=="selected"&&!is.null(target)&&!setequal(as.character(input[[paste0(p,"columns")]]),target))
      stop("Column selection is updating; wait for its preview before Run")
    validate_user_duplicate(list(comparison_id=d$comparison_id,name=value(p,"name",d$name),mode=mode,
      columns=as.numeric(columns(p,d)),blank_policy=value(p,"blanks",d$blank_policy),
      display_id_columns=as.numeric(display_ids(p,d))),length(t$schema$headers))
  }
  # Register one set of observers per source/token/rule. Removed rules cannot act.
  registered<-new.env(parent=emptyenv())
  install<-function(d,t){
    p<-prefix(d$comparison_id,t);key<-table_key(t);token<-current_context()$token
    if(exists(p,registered,inherits=FALSE))return()
    assign(p,TRUE,registered)
    shiny::observe({v<-input[[paste0(p,"columns")]];if(!is.null(v))assign(p,TRUE,seen)
      if(!is.null(input[[paste0(p,"ids")]]))assign(paste0(p,"ids"),TRUE,seen)
      pending<-drafts$pending[[p]]
      if(!is.null(pending)&&setequal(as.character(v),pending)){
        # Keep the acknowledged value as fallback until an individual edit arrives.
        if(!is.null(v))assign(p,TRUE,seen)
      }
    })
    shiny::observeEvent(input[[paste0(p,"columns")]],{
      pending<-shiny::isolate(drafts$pending[[p]])
      if(!is.null(pending)&&setequal(as.character(input[[paste0(p,"columns")]]),pending)){
        items<-shiny::isolate(drafts$items);defs<-items[[key]];if(is.null(defs))defs<-initial(t)
        for(i in seq_along(defs))if(defs[[i]]$comparison_id==d$comparison_id)defs[[i]]$columns<-as.numeric(pending)
        items[[key]]<-defs;drafts$items<-items
        pending_list<-shiny::isolate(drafts$pending);pending_list[p]<-list(NULL);drafts$pending<-pending_list
      }
    },ignoreNULL=FALSE,ignoreInit=TRUE)
    bulk<-function(target){
      if(!identical(current_context()$token,token))return()
      pending<-shiny::isolate(drafts$pending);pending[[p]]<-as.character(target);drafts$pending<-pending
      assign(p,TRUE,seen)
      shiny::updateSelectInput(session,paste0(p,"columns"),selected=as.character(target))
    }
    shiny::observeEvent(input[[paste0(p,"all")]],bulk(seq_along(t$schema$headers)-1L),ignoreInit=TRUE,priority=100)
    shiny::observeEvent(input[[paste0(p,"clear")]],bulk(integer()),ignoreInit=TRUE,priority=100)
    shiny::observeEvent(input[[paste0(p,"apply")]],{
      span<-tryCatch(taxon_column_range(length(t$schema$headers),input[[paste0(p,"first")]],input[[paste0(p,"last")]])$selected,error=identity)
      if(inherits(span,"error"))shiny::showNotification(conditionMessage(span),type="error",session=session) else bulk(span)
    },ignoreInit=TRUE,priority=100)
    shiny::observeEvent(input[[paste0(p,"remove")]],{
      if(!identical(table_key(selected()),key))return()
      items<-shiny::isolate(drafts$items);items[[key]]<-Filter(function(x)x$comparison_id!=d$comparison_id,shiny::isolate(rules(t)));drafts$items<-items
    },ignoreInit=TRUE,priority=100)
    output[[paste0(p,"preview")]]<-shiny::renderUI({
      if(!identical(table_key(selected()),key))return(NULL)
      mode<-value(p,"mode",d$mode);ps<-if(mode=="entire")seq_along(t$schema$headers)-1L else as.numeric(columns(p,d))
      labels<-vapply(ps,function(i)paste0("[",i+1L,"] ",t$schema$headers[[i+1L]]),character(1))
      replica<-which(grepl("replica|replicate",unlist(t$schema$headers),ignore.case=TRUE))-1L
      shiny::tagList(shiny::p(paste(length(ps),"columns compared")),
        shiny::tags$details(shiny::tags$summary("Compared columns"),shiny::tags$ul(lapply(labels,shiny::tags$li))),
        if(length(replica)&&!all(replica%in%ps))shiny::p(class="alert alert-warning","Replica columns are not compared. This check can group different replicas."),
        if(mode=="entire")shiny::p("Entire row includes every source column, including IDs."))
    })
  }
  shiny::observe({t<-selected();if(is.null(t))return();for(d in rules(t))install(d,t)
    if(active()&&!isTRUE(shiny::isolate(drafts$visited[[table_key(t)]]))){v<-shiny::isolate(drafts$visited);v[[table_key(t)]]<-TRUE;drafts$visited<-v}
  },priority=20)
  shiny::observeEvent(input$ud_add,{
    t<-selected();shiny::req(t);items<-shiny::isolate(drafts$items);defs<-shiny::isolate(rules(t))
    defs[[length(defs)+1L]]<-list(comparison_id=new_id(repo,"comparison"),name=paste("Comparison",length(defs)+1L),
      mode="selected",columns=integer(),blank_policy="literal",display_id_columns=integer())
    items[[table_key(t)]]<-defs;drafts$items<-items
  },ignoreInit=TRUE,priority=100)
  output$scientific_duplicate_panel<-shiny::renderUI({
    if(!active())return(NULL)
    ts<-tables();t<-shiny::isolate(selected())
    shiny::tagList(shiny::h3("Duplicate check settings"),
      shiny::p("Add independent comparisons using one column, several columns or the entire row. Every selected value must match literally within the same table. Only these comparisons run."),
      if(!length(ts))shiny::p("Preparing columns for the selected Duplicate check.") else shiny::tagList(
        shiny::selectInput(ns("ud_table"),"Comparison table",stats::setNames(vapply(ts,`[[`,character(1),"table_id"),
          vapply(ts,function(t)if(is.null(t$member))current_context()$resource$original_name else t$member,character(1))),selected=if(is.null(t))character() else t$table_id),
        shiny::uiOutput(ns("user_duplicate_fields")),shiny::actionButton(ns("ud_add"),"Add comparison")))
  })
  output$user_duplicate_fields<-shiny::renderUI({
    t<-selected();if(is.null(t))return(NULL)
    choices<-stats::setNames(as.character(seq_along(t$schema$headers)-1L),paste0("[",seq_along(t$schema$headers),"] ",unlist(t$schema$headers)))
    shiny::tagList(if(!is.null(saved_entry(t))&&!compatible(t,saved_entry(t)))shiny::p(class="alert alert-warning","Source or reading settings changed. Previous column selections were reset; review the new comparison."),lapply(rules(t),function(d){
      p<-prefix(d$comparison_id,t);mode<-value(p,"mode",d$mode)
      shiny::tags$fieldset(class="duplicate-comparison",shiny::tags$legend(d$name),
        shiny::textInput(ns(paste0(p,"name")),"Comparison name",value=shiny::isolate(value(p,"name",d$name))),
        shiny::selectInput(ns(paste0(p,"mode")),"Compare",c("Selected columns"="selected","Entire row"="entire"),selected=mode),
        if(mode=="selected")shiny::tagList(
          shiny::selectInput(ns(paste0(p,"columns")),"Columns to compare",choices,selected=shiny::isolate(columns(p,d)),multiple=TRUE),
          shiny::actionButton(ns(paste0(p,"all")),"Select all"),shiny::actionButton(ns(paste0(p,"clear")),"Clear selection"),
          shiny::tags$details(shiny::tags$summary("Select a column range"),
            shiny::selectInput(ns(paste0(p,"first")),"First column",c("Choose first column"="",choices),selected=shiny::isolate(value(p,"first",""))),
            shiny::selectInput(ns(paste0(p,"last")),"Last column",c("Choose last column"="",choices),selected=shiny::isolate(value(p,"last",""))),
            shiny::actionButton(ns(paste0(p,"apply")),"Apply range"))),
        shiny::uiOutput(ns(paste0(p,"preview"))),
        shiny::selectInput(ns(paste0(p,"blanks")),"Blank values",c("Compare literally and flag"="literal","Skip rows with a selected blank"="skip"),selected=shiny::isolate(value(p,"blanks",d$blank_policy))),
        shiny::selectInput(ns(paste0(p,"ids")),"Display record IDs (optional; does not exclude columns)",choices,selected=shiny::isolate(display_ids(p,d)),multiple=TRUE),
        shiny::actionButton(ns(paste0(p,"remove")),"Remove comparison"))
    }),shiny::p("All-blank comparison keys are reported separately as missing comparison data. Literal NA and zero remain values. Case, whitespace, date formats and coordinates are not converted. No scientific context is required."))
  })
  collect<-function(){
    ctx<-current_context();request<-prepared_request()
    if(is.null(request)||!identical(request$config_id,ctx$config$config_id))stop("Prepare duplicate comparison columns first")
    ts<-tables();if(!length(ts))stop("No comparison tables available")
    # Untouched tables retain their saved definitions; the current table gets a
    # default entire-row check only when the user has not configured it before.
    current<-selected();items<-lapply(ts,function(t){
      initialized<-!is.null(drafts$items[[table_key(t)]])||isTRUE(drafts$visited[[table_key(t)]])
      saved<-Filter(function(x)identical(x$table$table_id,t$table_id),user_duplicate_settings(ctx$config)$tables)
      if(length(saved)&&!compatible(t,saved[[1]])&&!initialized&&!identical(t$table_id,current$table_id))
        stop("Reading settings changed for another comparison table; review its columns before Run")
      if(!initialized&&!identical(t$table_id,current$table_id)&&!length(saved))return(NULL)
      defs<-rules(t);if(!length(defs))return(NULL)
      list(table_id=t$table_id,comparisons=lapply(defs,read_rule,t=t))
    })
    draft<-list(request=request,tables=Filter(Negate(is.null),items),replace_table_ids=vapply(ts,`[[`,character(1),"table_id"))
    user_duplicate_draft_metadata(ctx$config,draft,"validation-review")
    draft
  }
  state$user_duplicate_collect<-collect
  list(rule_ids=rule_ids,prefix=prefix,collect=collect)
}
