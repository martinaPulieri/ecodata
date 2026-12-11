# Direct, source-bound categorical menus. Run checks owns all persistence.
category_information_ui <- function(id) {
  ns<-shiny::NS(id)
  shiny::tagList(shiny::h3("Categorical columns"),
    shiny::uiOutput(ns("columns")),shiny::uiOutput(ns("column_select")),
    shiny::uiOutput(ns("editor")),
    shiny::p(class="field-help","Run checks saves the selected column and vocabulary settings, then starts validation. Original values are preserved."))
}

category_information_server <- function(id,repo,current_context,check_context=function()NULL,
  prepared_request=shiny::reactive(NULL),enabled=shiny::reactive(TRUE)) {
  shiny::moduleServer(id,function(input,output,session){
    ns<-session$ns
    local<-shiny::reactiveValues(catalogue=NULL,catalogue_token=NULL,rendered_table=NULL)
    stable_tables<-stable_information_tables(prepared_request,current_context)
    tables<-shiny::reactive({
      if(!isTRUE(enabled()))return(list())
      Filter(function(t)identical(t$status,"complete")&&!isTRUE(t$settings_pending),stable_tables())
    })
    current_table<-shiny::reactive({
      ts<-tables();id<-input$table
      if(is.null(id)||!nzchar(id))return(if(length(ts))ts[[1]] else NULL)
      found<-Filter(function(t)identical(t$table_id,id),ts)
      if(length(found)==1L)found[[1]] else NULL
    })
    saved_mapping<-function(t,position){
      ms<-Filter(function(m)identical(m$table$table_id,t$table_id)&&m$column$position==position,
        current_context()$config$metadata$category_information$mappings)
      if(length(ms))ms[[1]] else NULL
    }
    shiny::observeEvent(list(current_context()$token,isTRUE(enabled())),{
      ctx<-current_context()
      if(!identical(local$catalogue_token,ctx$token)){
        local$catalogue<-NULL;local$catalogue_token<-ctx$token;local$rendered_table<-NULL
      }
      if(isTRUE(enabled())&&is.null(local$catalogue))local$catalogue<-ecoportal_catalogue()
    },ignoreNULL=FALSE,priority=25)
    output$columns<-shiny::renderUI({
      if(!isTRUE(enabled()))return(NULL)
      ts<-tables();ctx<-current_context()
      choices<-stats::setNames(vapply(ts,`[[`,character(1),"table_id"),
        vapply(ts,function(t)if(is.null(t$member))ctx$resource$original_name else t$member,character(1)))
      previous<-shiny::isolate(input$table)
      selected<-if(length(previous)==1L&&previous%in%choices)previous else if(length(choices))choices[[1]] else ""
      shiny::tagList(shiny::selectInput(ns("table"),"Categorical source table",
        if(length(choices))choices else c("Preparing source tables..."=""),selected=selected),
        if(!length(ts))shiny::p(class="field-help","The table menus become available when source preparation is complete. Unreadable tables require corrected reading settings."))
    })
    output$column_select<-shiny::renderUI({
      if(!isTRUE(enabled()))return(NULL)
      t<-current_table()
      if(is.null(t))return(shiny::selectInput(ns("column"),"Categorical column",c("Choose a source table"="")))
      previous<-shiny::isolate(input$column)
      same<-identical(shiny::isolate(local$rendered_table),t$table_id)
      choices<-unit_column_choices(t$schema)
      saved<-Filter(function(m)identical(m$table$table_id,t$table_id),category_mappings(current_context()$config))
      selected<-if(same&&length(previous)==1L&&previous%in%choices)previous else
        if(length(saved))as.character(utils::tail(saved,1)[[1]]$column$position) else ""
      local$rendered_table<-t$table_id
      shiny::selectInput(ns("column"),"Categorical column",c("Choose a column"="",choices),selected=selected)
    })
    editor_context<-shiny::reactive({
      t<-current_table();position<-input$column
      if(is.null(t)||is.null(position)||!nzchar(position))return(NULL)
      column_contract(t$schema,suppressWarnings(as.integer(position)))
      hash_text(json_text(list(context=current_context()$token,table=t$table_id,position=position)))
    })
    output$editor<-shiny::renderUI({
      stamp<-editor_context();if(is.null(stamp))return(NULL)
      t<-current_table();m<-saved_mapping(t,as.integer(input$column));v<-m$vocabulary
      catalogue<-local$catalogue
      column<-column_contract(t$schema,as.integer(input$column))
      vocabularies<-category_available_vocabularies(catalogue)
      choices<-stats::setNames(vapply(vocabularies,`[[`,character(1),"acronym"),
        vapply(vocabularies,function(v)paste(v$name,paste0("[",v$acronym,"]")),character(1)))
      preferred<-category_default_vocabulary(column,v)
      selected<-if(preferred%in%choices)preferred else ""
      scope<-category_default_scope(column,selected,v)
      shiny::tagList(
        shiny::tags$script(shiny::HTML(paste0("Shiny.setInputValue(",json_text(ns("editor_context")),",",json_text(stamp),",{priority:'event'});"))),
        shiny::div(class="category-check-heading",shiny::h4("Run membership and consistency checks"),
          shiny::conditionalPanel(sprintf("input['%s'] === 'controlled'",ns("mode")),category_ecoportal_status(catalogue))),
        shiny::selectInput(ns("mode"),"Category membership",c("Controlled vocabulary"="controlled","No dictionary"="none"),
          selected=if(!is.null(m)&&is.null(v))"none" else "controlled"),
        shiny::conditionalPanel(sprintf("input['%s'] === 'controlled'",ns("mode")),
          shiny::selectInput(ns("vocabulary"),"Controlled vocabulary",
            c("Select a vocabulary from EcoPortal"="",choices),selected=selected),
          shiny::conditionalPanel(sprintf("input['%s'] === 'TRAITS_THES'",ns("vocabulary")),
            shiny::p(class="field-help","Trait concepts for aquatic organisms, supplied by EcoPortal. This is a configured reference selection; no terms are loaded until retrieval is verified."),
            shiny::radioButtons(ns("scope"),"Allowed terms",
              c("Life-stage concepts only"="life_stage","All concepts in TRAITS_THES"="all"),selected=scope),
            shiny::p(class="field-help","The life-stage subset and exact concept list remain pending verification. No vocabulary membership is certified until a complete verified reference is available."),
            shiny::p(class="field-help","Matching: exact preferred labels or concept URIs. The retrieved reference version will be saved with the run.")),
          if(is.null(catalogue)||!identical(catalogue$status,"available"))shiny::p(class="field-help",role="status",
            if(is.null(catalogue))"EcoPortal vocabulary information is being prepared." else catalogue$reason)),
        shiny::checkboxGroupInput(ns("consistency"),"Consistency checks",category_consistency_choices(),
          selected=if(is.null(m))unname(category_consistency_choices()) else category_consistency(m$consistency)),
        shiny::p(class="field-help","Inventories always retain original values. Exact membership requires a dictionary. Case and whitespace diagnostics also work with No dictionary. Similar labels suggests labels with one added word, such as Juvenile / Juvenile stage, for review; it does not confirm an error."),
        if(!is.null(m)&&identical(m$state,"stale"))shiny::p(class="field-help","The previous selection is stale. Run checks records the reviewed current selection."))
    })
    collect<-function(){
      if(!isTRUE(enabled()))return(NULL)
      check_context();ctx<-current_context();request<-prepared_request();t<-current_table()
      if(is.null(t)||is.null(request)||!identical(request$config_id,ctx$config$config_id))
        stop("Categorical source table is not prepared for this configuration")
      stamp<-editor_context()
      if(is.null(stamp)||!identical(input$editor_context,stamp))stop("Categorical column form context changed; wait for its current controls")
      position<-suppressWarnings(as.integer(input$column));column_contract(t$schema,position)
      mode<-contract_enum(input$mode,c("controlled","none"),"categorical membership")
      column<-column_contract(t$schema,position)
      acronym<-if(mode=="controlled"){
        if(!is.null(input$vocabulary))input$vocabulary else category_default_vocabulary(column,saved_mapping(t,position)$vocabulary)
      } else ""
      scope<-"all"
      if(mode=="controlled"&&nzchar(acronym)){
        allowed<-vapply(category_available_vocabularies(local$catalogue),`[[`,character(1),"acronym")
        if(!acronym%in%allowed)stop("Controlled vocabulary is not in the current EcoPortal list")
        scope<-ecoportal_scope(acronym,if(acronym=="TRAITS_THES"){
          if(!is.null(input$scope))input$scope else category_default_scope(column,acronym,saved_mapping(t,position)$vocabulary)
        } else "all")
      }
      list(config_id=ctx$config$config_id,config_hash=ctx$config$context_hash,
        workspace_revision=ctx$workspace_revision,preparation=request$preparation,
        declarations=list(list(table_id=t$table_id,position=position,mode=mode,acronym=acronym,scope=scope,
          consistency=as.list(category_consistency(as.character(input$consistency))))))
    }
    list(collect=collect,editor_context=editor_context)
  })
}
