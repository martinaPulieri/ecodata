# RF15 UI: source selection is a draft until its exact signature is confirmed.
taxonomy_information_ui <- function(id) {
  ns<-shiny::NS(id)
  shiny::tagList(shiny::h3("Scientific name formatting"),
    shiny::p(class="field-help","Check writing, identification completeness and consistency without external taxonomic databases. Original names are preserved."),
    shiny::uiOutput(ns("tables")),
    shiny::radioButtons(ns("source_mode"),"Where are the scientific names?",
      c("Names in a column"="values","Names in column headers"="headers"),selected="values",inline=TRUE),
    shiny::uiOutput(ns("fields")),
    shiny::selectInput(ns("precision"),"Identification precision",
      c("Mixed ranks and morphospecies"="mixed","Species-level identification required"="species")),
    shiny::checkboxInput(ns("compare_spellings"),"Compare similar spellings within this dataset (optional)",FALSE),
    shiny::p(class="field-help","Similar spellings are review candidates, not corrections. Genus-only names and local morphospecies are allowed under mixed precision."),
    shiny::uiOutput(ns("preview")),shiny::uiOutput(ns("confirmation")))
}

taxonomy_information_server <- function(id,repo,current_context,check_context=function()NULL,
  prepared_request=shiny::reactive(NULL),enabled=shiny::reactive(TRUE)) {
  shiny::moduleServer(id,function(input,output,session){
    ns<-session$ns
    tables<-stable_information_tables(prepared_request,current_context)
    local<-shiny::reactiveValues(confirmed=NULL,pending=NULL,error=NULL)
    available<-shiny::reactive(Filter(function(t)identical(t$status,"complete")&&!isTRUE(t$settings_pending),tables()))
    current_table<-shiny::reactive({
      if(!isTRUE(enabled()))return(NULL)
      ts<-available();id<-input$table
      if(is.null(id)||!nzchar(id))return(if(length(ts))ts[[1]] else NULL)
      found<-Filter(function(t)identical(t$table_id,id),ts)
      if(length(found)==1L)found[[1]] else NULL
    })
    positions<-shiny::reactive({
      t<-current_table();if(is.null(t))return(integer())
      selected<-suppressWarnings(as.integer(input$name_columns))
      if(anyNA(selected))stop("Select source column positions")
      if(identical(input$source_mode,"headers"))selected<-setdiff(selected,suppressWarnings(as.integer(input$metadata_columns)))
      sort(unique(selected))
    })
    signature<-shiny::reactive(hash_text(json_text(list(token=current_context()$token,
      table=current_table()$schema,reading=if(!is.null(current_table()))duplicate_reading_hash(current_table()),
      mode=input$source_mode,positions=as.list(positions()),metadata=input$metadata_columns,
      genus=input$genus,rank=input$rank,precision=input$precision,compare=input$compare_spellings))))
    shiny::observeEvent(signature(),{local$confirmed<-NULL;local$error<-NULL},priority=10)
    shiny::observeEvent(current_context()$token,{local$pending<-NULL;local$confirmed<-NULL},priority=25)
    shiny::observeEvent(input$name_columns,{
      if(!is.null(local$pending)&&identical(sort(as.character(input$name_columns)),sort(as.character(local$pending))))local$pending<-NULL
    },ignoreNULL=FALSE,priority=15)
    output$tables<-shiny::renderUI({
      if(!isTRUE(enabled()))return(NULL)
      ts<-available();choices<-stats::setNames(vapply(ts,`[[`,character(1),"table_id"),
        vapply(ts,function(t)if(is.null(t$member))current_context()$resource$original_name else t$member,character(1)))
      shiny::selectInput(ns("table"),"Scientific name source table",if(length(choices))choices else c("Preparing source tables..."=""))
    })
    output$fields<-shiny::renderUI({
      t<-current_table();if(is.null(t))return(shiny::p("The source menus appear after table preparation."))
      choices<-stats::setNames(as.character(seq_along(t$schema$headers)-1L),
        vapply(seq_along(t$schema$headers),function(i)paste0("[",i,"] ",t$schema$headers[[i]]),character(1)))
      header<-identical(input$source_mode,"headers")
      chosen<-shiny::isolate(input$name_columns)
      shiny::tagList(
        if(header&&!isTRUE(t$header_present))shiny::p(class="alert alert-warning","This table has no original header. Choose names in a column."),
        shiny::selectInput(ns("name_columns"),if(header)"Taxon columns" else "Scientific name column(s)",choices,selected=chosen,multiple=TRUE),
        if(header)shiny::tagList(
          shiny::selectInput(ns("metadata_columns"),"Exclude metadata columns",choices,selected=shiny::isolate(input$metadata_columns),multiple=TRUE),
          shiny::div(class="parser-grid",shiny::selectInput(ns("range_first"),"Range starts at",choices),
            shiny::selectInput(ns("range_last"),"Range ends at",choices)),
          shiny::uiOutput(ns("range_actions"))) else
          shiny::tags$details(shiny::tags$summary("Optional genus and rank columns"),
            shiny::selectInput(ns("genus"),"Genus column",c("Not supplied"="",choices)),
            shiny::selectInput(ns("rank"),"Rank column",c("Not supplied"="",choices))))
    })
    output$range_actions<-shiny::renderUI(shiny::div(class="action-row",
      validation_bound_button(ns,"apply_range","Select column range",list(signature=signature()),FALSE,"btn-outline-secondary"),
      validation_bound_button(ns,"clear","Clear taxon selection",list(signature=signature()),FALSE,"btn-outline-secondary")))
    shiny::observeEvent(input$apply_range,{
      local$error<-NULL
      tryCatch({
        if(!identical(input$apply_range$signature,signature()))stop("The range context changed; review its columns")
        t<-current_table();shiny::req(t,identical(input$source_mode,"headers"))
        span<-duplicate_column_range(length(t$schema$headers),input$range_first,input$range_last,
          suppressWarnings(as.integer(input$metadata_columns)))
        selected<-as.character(span$selected)
        local$confirmed<-NULL
        # An unchanged select value may not produce a browser change event.
        # It is already acknowledged; still require a fresh confirmation.
        local$pending<-if(identical(sort(as.character(input$name_columns)),sort(selected)))NULL else selected
        shiny::updateSelectInput(session,"name_columns",selected=selected)
      },error=function(e){local$error<-conditionMessage(e)})
    })
    shiny::observeEvent(input$clear,{
      if(identical(input$clear$signature,signature())){
        local$confirmed<-NULL;local$pending<-if(length(input$name_columns))character() else NULL
        shiny::updateSelectInput(session,"name_columns",selected=character())
      }
    })
    output$preview<-shiny::renderUI({
      t<-current_table();if(is.null(t))return(NULL)
      selected<-positions();if(!length(selected))return(shiny::p("Select scientific name columns to preview their source values."))
      examples<-if(identical(input$source_mode,"headers"))unlist(t$schema$headers)[selected+1L] else
        unlist(lapply(selected,function(p)utils::head(t$data[[p+1L]],3L)),use.names=FALSE)
      shiny::tagList(shiny::p(paste(length(selected),"selected name columns;",length(intersect(as.integer(input$name_columns),as.integer(input$metadata_columns))),"metadata columns excluded.")),
        shiny::tags$details(shiny::tags$summary("Original name preview"),
          shiny::tags$pre(paste(vapply(utils::head(examples,10L),structure_visible_text,character(1)),collapse="\n"))))
    })
    shiny::observeEvent(input$confirm,{
      if(is.null(local$pending)&&length(positions())&&identical(input$confirm$signature,signature()))local$confirmed<-signature()
    })
    output$confirmation<-shiny::renderUI(shiny::tagList(
      if(!is.null(local$error))shiny::p(class="alert alert-warning",local$error),
      shiny::div(class="action-row",validation_bound_button(ns,"confirm","Confirm name source and settings",
        list(signature=signature()),is.null(current_table())||!length(positions())||!is.null(local$pending)),
        shiny::span(role="status",if(identical(local$confirmed,signature()))"Selection confirmed" else "Selection needs confirmation"))))
    collect<-function(){
      if(!isTRUE(enabled()))return(NULL)
      check_context();ctx<-current_context();req<-prepared_request();t<-current_table()
      if(is.null(req)||is.null(t)||!identical(req$config_id,ctx$config$config_id))stop("Scientific name source table is not prepared")
      if(!is.null(local$pending))stop("Wait for the browser to acknowledge the taxon selection, then confirm it")
      if(!identical(local$confirmed,signature()))stop("Please confirm the scientific name source and settings")
      ps<-positions();if(!length(ps))stop("Select scientific name columns")
      mode<-contract_enum(input$source_mode,c("values","headers"),"name source")
      optional<-function(x)if(is.null(x)||!nzchar(x))NULL else as.numeric(x)
      sets<-if(mode=="headers")list(ps) else as.list(ps)
      ms<-lapply(sets,function(p)new_taxonomy_mapping(t,paste0(t$table_id,":taxonomy:",mode,":",paste(p,collapse="-")),
        mode,p,if(mode=="values")optional(input$genus),if(mode=="values")optional(input$rank),
        input$precision,isTRUE(input$compare_spellings),TRUE))
      list(config_id=ctx$config$config_id,config_hash=ctx$config$context_hash,workspace_revision=ctx$workspace_revision,
        preparation=req$preparation,mappings=ms,replace_table_ids=list(t$table_id))
    }
    list(collect=collect,signature=signature,confirmed=shiny::reactive(identical(local$confirmed,signature())))
  })
}

taxonomy_summary_ui <- function(s,run=NULL) {
  ms<-Filter(function(m)identical(m$family,"taxonomy"),s$mappings)
  shiny::tagList(shiny::p("Original names are preserved. No formatting issues detected does not confirm taxonomic correctness."),
    lapply(ms,function(m){
      a<-m$summary
      if(is.null(a))return(shiny::p(m$reason))
      title<-if(identical(m$source_mode,"headers"))"Selected taxon column headers" else
        paste(unlist(m$policy$table$headers)[unlist(m$policy$name_positions)+1L],collapse="; ")
      shiny::tags$section(class="taxonomy-summary",shiny::h4(title),
        shiny::div(class="validation-counts",
          shiny::div(shiny::strong(a$distinct_labels)," distinct original labels assessed"),
          shiny::div(shiny::strong(a$flagged_labels)," labels with findings"),
          shiny::div(shiny::strong(a$no_issues)," with no formatting issues detected")),
        shiny::p(paste(a$assessed_items,m$population_unit,"assessed;",a$detected_findings,"findings;",
          a$unassessed_structures,"structures not fully assessed;",a$omitted_findings,"finding details omitted.")),
        shiny::p(m$reason))
    }))
}

taxonomy_finding_record <- function(r,table_label) {
  data.frame(Table=table_label,Finding=r$rule_id,Level=r$severity,
    Original=r$original_value,Visible=structure_visible_text(r$original_value),
    Occurrences=r$affected_items,Explanation=r$reason,
    Suggestion=if(is.null(r$suggested_value))"No automatic correction proposed" else r$suggested_value,
    check.names=FALSE)
}
