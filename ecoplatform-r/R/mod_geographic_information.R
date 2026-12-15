# Confirmation only: no coordinate values are assessed or transformed here.
workspace_geographic_information <- function(input,output,session,repo,current_context,
  check_form,state,refresh_configs,tell,attempt,prepared_request) {
  ns<-session$ns
  section_active<-validation_information_section(input,current_context,"geography")
  stable_tables<-stable_information_tables(prepared_request,current_context)
  prefix<-function(table_id)paste0("geo_",substr(hash_text(paste(current_context()$token,table_id)),1,12),"_")
  tables<-shiny::reactive({
    stable_tables()
  })
  output$geographic_information_panel<-shiny::renderUI({
    if(!section_active())return(NULL)
    ctx<-current_context();ts<-tables()
    if(!length(ts))return(NULL)
    readable<-Filter(function(t)t$status=="complete",ts)
    if(!length(readable))return(shiny::tagList(shiny::h3("Geographic field confirmation"),
      shiny::p("No completely readable geographic table is available. Correct the reading settings first.")))
    choices<-stats::setNames(vapply(readable,`[[`,character(1),"table_id"),
      vapply(readable,function(t)if(is.null(t$member))ctx$resource$original_name else t$member,character(1)))
    shiny::tagList(shiny::tags$hr(),shiny::h3("Geographic field confirmation"),
      shiny::p("Select coordinate fields, Geodetic Datum and country or locality. Review suggestions before running validation."),
      shiny::p(class="field-help","Run validation registers these selections and starts the checks. Original coordinates remain unchanged; conversion belongs to Harmonisation."),
      shiny::selectInput(ns("geo_table"),"Geographic table",choices,selected=shiny::isolate(input$geo_table)),
      shiny::uiOutput(ns("geographic_table_form")))
  })
  selected_table<-shiny::reactive({
    ts<-tables();found<-Filter(function(t)identical(t$table_id,input$geo_table),ts)
    if(length(found)!=1L||found[[1]]$status!="complete")return(NULL)
    found[[1]]
  })
  output$geographic_table_form<-shiny::renderUI({
    t<-selected_table();if(is.null(t))return(NULL)
    p<-prefix(t$table_id);saved<-geographic_groups(current_context()$config,t$table_id)
    shiny::tagList(shiny::numericInput(ns(paste0(p,"count")),"Number of coordinate groups (0 clears this table)",
      value=if(length(saved))length(saved) else 1L,min=0,max=20,step=1),
      shiny::uiOutput(ns("geographic_group_fields")))
  })
  output$geographic_group_fields<-shiny::renderUI({
    t<-selected_table();if(is.null(t))return(NULL)
    p<-prefix(t$table_id);count<-input[[paste0(p,"count")]]
    if(is.null(count))count<-max(1L,length(geographic_groups(current_context()$config,t$table_id)))
    if(length(count)!=1L||!is.finite(count)||count<0||count>20||count!=floor(count))return(shiny::p(role="alert","Choose 0 to 20 coordinate groups."))
    info<-geographic_table_information(t,current_context()$config)
    shiny::tagList(lapply(seq_len(count),function(i){
      id<-paste0(p,i,"_");g<-if(length(info$groups)>=i)info$groups[[i]] else NULL
      # Adding/removing a group must preserve drafts in every surviving group.
      draft<-function(key,default){value<-shiny::isolate(input[[paste0(id,key)]])
        if(is.null(value))default else value}
      datum<-input[[paste0(id,"crs_value")]]
      if(is.null(datum))datum<-if(!is.null(g))if(g$crs$mode=="column")"column" else g$crs$value else info$datum$value
      projected<-datum_projected(datum)||(datum%in%c("","column")&&(!is.null(g$columns$x)||!is.null(info$suggestions$x)))
      datums<-c(datum_choices(),"Declared in each record"="column")
      if(nzchar(datum)&&!datum%in%datums)datums<-c(datums,stats::setNames(datum,datum))
      choices<-c("Not selected"="",column_choices(t$schema))
      field<-function(role){
        saved<-g$columns[[role]]$position;suggested<-info$suggestions[[role]]
        selected<-draft(role,if(!is.null(saved))as.character(saved) else if(is.null(g)&&!is.null(suggested))as.character(suggested) else "")
        shiny::tagList(shiny::selectInput(ns(paste0(id,role)),geographic_roles()[[role]],choices,selected=selected),
          if(!is.null(suggested))shiny::p(class="field-help",paste("Suggestion:",t$schema$headers[[suggested+1]],
            "· column",suggested+1,"·",info$suggestion_sources[[role]],"— review before running")))
      }
      shiny::tags$fieldset(shiny::tags$legend(paste("Coordinate group",i)),
        if(!is.null(g))shiny::p(class="field-help",paste("Saved status:",g$status,
          if(!is.null(g$stale_reason))g$stale_reason else "")),
        shiny::textInput(ns(paste0(id,"label")),"Group label",draft("label",if(is.null(g))paste0("coordinates-",i) else g$group_id)),
        shiny::div(class="parser-grid",lapply(if(projected)c("x","y") else c("latitude","longitude"),field)),
        shiny::selectInput(ns(paste0(id,"crs_value")),"Geodetic Datum",datums,selected=datum),
        shiny::p(class="field-help",if(is.null(g))paste("Suggestion source:",info$datum$source) else "Previously registered selection; editable for this run."),
        if(identical(datum,"column"))field("crs"),
        shiny::div(class="parser-grid",lapply(c("country","country_code","locality","uncertainty"),field)),
        shiny::div(class="parser-grid",
          shiny::selectInput(ns(paste0(id,"locality_type")),"Locality type",geographic_locality_types(),
            selected=draft("locality_type",if(is.null(g$locality$type))"unspecified" else g$locality$type)),
          shiny::textInput(ns(paste0(id,"parent_area")),"Parent area (exact name or code, optional)",
            draft("parent_area",if(is.null(g$locality$parent_area))"" else g$locality$parent_area))),
        shiny::p(class="field-help","Select lagoon for LAGUNA, municipality for a comune, province or region for administrative areas. Names are matched only to reviewed references and aliases; sampling-station references are not included."),
        geographic_reference_readiness_ui(input$validation_reference_root,datum,
          {v<-input[[paste0(id,"locality_type")]];if(is.null(v))if(is.null(g$locality$type))"unspecified" else g$locality$type else v}),
        shiny::tags$details(shiny::tags$summary("Context, review margins and missing markers"),
          shiny::numericInput(ns(paste0(id,"locality_margin")),"Locality-boundary review margin (metres)",
            value=draft("locality_margin",geographic_locality_settings(g)$margin_m),min=0),
          shiny::p(class="field-help","Default 100 m is a screening margin, not certified accuracy. Known reference accuracy and supplied coordinate uncertainty are added. Missing uncertainty or accuracy remains a limitation."),
          shiny::selectInput(ns(paste0(id,"country_context")),"Country context",
            c("Not specified"="unspecified","Current territorial context"="current","Historical territorial context"="historical"),
            selected=draft("country_context",if(is.null(g$country_context))"unspecified" else g$country_context)),
          shiny::checkboxInput(ns(paste0(id,"territorial")),"An offshore location is explicitly expected to fall within the declared land-country geometry",
            value=draft("territorial",isTRUE(g$territorial_expectation))),
          shiny::numericInput(ns(paste0(id,"country_margin")),"Country-border review margin (metres)",
            value=draft("country_margin",if(is.null(g$spatial_margins$country_m))5000 else g$spatial_margins$country_m),min=0),
          shiny::numericInput(ns(paste0(id,"coast_margin")),"Coast/lake review margin (metres)",
            value=draft("coast_margin",if(is.null(g$spatial_margins$coast_m))5000 else g$spatial_margins$coast_m),min=0),
          lapply(c("latitude","longitude"),function(role)shiny::textAreaInput(ns(paste0(id,"missing_",role)),
            paste(geographic_roles()[[role]],"additional missing markers (one exact value per line)"),
            value=draft(paste0("missing_",role),paste(unlist(g$missing_markers[[role]]),collapse="\n")),rows=2))))
    }))
  })
  shiny::observeEvent(input$geo_save,attempt(target="geo_save",function(){
    ctx<-check_form();payload<-input$geo_save;t<-selected_table();request<-prepared_request()
    if(is.null(t)||is.null(request)||!identical(payload$token,ctx$token)||
      !identical(payload$table_id,t$table_id)||!identical(request$config_id,ctx$config$config_id))
      stop("Geographic confirmation context changed; select Next again")
    p<-prefix(t$table_id)
    if(!isTRUE(input[[paste0(p,"confirmed")]]))stop("Explicit geographic confirmation is required")
    count<-input[[paste0(p,"count")]]
    if(is.null(count)||length(count)!=1L||!is.finite(count)||count<0||count>20||count!=floor(count))stop("Choose 0 to 20 coordinate groups")
    declarations<-lapply(seq_len(count),function(i){
      id<-paste0(p,i,"_");columns<-list()
      saved_groups<-geographic_groups(ctx$config,t$table_id)
      old<-if(length(saved_groups)>=i)saved_groups[[i]] else NULL
      supplied<-function(key,default){value<-input[[paste0(id,key)]];if(is.null(value))default else value}
      markers<-stats::setNames(lapply(c("latitude","longitude"),function(role){
        text<-supplied(paste0("missing_",role),paste(unlist(old$missing_markers[[role]]),collapse="\n"))
        values<-strsplit(gsub("\r\n","\n",text,fixed=TRUE),"\n",fixed=TRUE)[[1]]
        values[nzchar(values)]
      }),c("latitude","longitude"))
      mode<-input[[paste0(id,"crs_mode")]]
      for(role in names(geographic_roles())) {
        if(role=="crs"&&!identical(mode,"column"))next
        value<-input[[paste0(id,role)]]
        if(is.null(value)||!nzchar(value))next
        if(!grepl("^(0|[1-9][0-9]*)$",value))stop("Choose a geographic column")
        columns[[role]]<-as.numeric(value)
      }
      list(table_id=t$table_id,group_id=input[[paste0(id,"label")]],columns=columns,
        crs=list(mode=mode,value=if(identical(mode,"table"))input[[paste0(id,"crs_value")]] else "",
          evidence=input[[paste0(id,"crs_evidence")]]),evidence=input[[paste0(id,"evidence")]],
        environment_values=if("environment"%in%names(columns))list(marine=input[[paste0(id,"marine")]],
          terrestrial=input[[paste0(id,"terrestrial")]]) else NULL,
        missing_markers=markers,country_context=supplied("country_context",if(is.null(old$country_context))"unspecified" else old$country_context),
        territorial_expectation=supplied("territorial",isTRUE(old$territorial_expectation)),
        spatial_margins=list(country_m=supplied("country_margin",if(is.null(old$spatial_margins$country_m))5000 else old$spatial_margins$country_m),
          coast_m=supplied("coast_margin",if(is.null(old$spatial_margins$coast_m))5000 else old$spatial_margins$coast_m)))
    })
    saved<-save_geographic_declarations(repo,request,declarations,workspace_actor(input),TRUE,t$table_id)
    refresh_configs(ctx$version_id,saved$config_id);state$source_tick<-state$source_tick+1L
    state$history_tick<-state$history_tick+1L
    shiny::updateTabsetPanel(session,"view",selected="clarifications")
    tell("Geographic confirmation saved. Select the checks and reference folder under Validation, then run validation.","info")
  }))
  collect_table<-function(t,strict=TRUE){
    request<-prepared_request();ctx<-current_context()
    empty<-list(declarations=list(),replace_table_ids=character(),ready=FALSE)
    if(is.null(t)||is.null(request)||!identical(request$config_id,ctx$config$config_id))return(empty)
    p<-prefix(t$table_id);saved<-geographic_groups(ctx$config,t$table_id)
    if(!identical(t$table_id,input$geo_table)&&!length(saved)&&is.null(input[[paste0(p,"count")]]))return(empty)
    count<-input[[paste0(p,"count")]];if(is.null(count))count<-max(1L,length(saved))
    if(length(count)!=1L||!is.finite(count)||count<0||count>20||count!=floor(count))stop("Choose 0 to 20 coordinate groups")
    declarations<-list()
    for(i in seq_len(count)) {
      id<-paste0(p,i,"_");old<-if(length(saved)>=i)saved[[i]] else NULL
      value<-function(key,default=NULL){v<-input[[paste0(id,key)]];if(is.null(v))default else v}
      datum<-value("crs_value",if(is.null(old))"" else if(old$crs$mode=="column")"column" else old$crs$value)
      projected<-datum_projected(datum)||(datum%in%c("","column")&&(!is.null(old$columns$x)||nzchar(value("x",""))))
      roles<-if(projected)c("x","y") else c("latitude","longitude")
      columns<-list()
      for(role in c(roles,"country","country_code","locality","uncertainty",if(datum=="column")"crs")) {
        v<-value(role,if(!is.null(old$columns[[role]]))as.character(old$columns[[role]]$position) else "")
        if(!nzchar(v))next
        if(!grepl("^(0|[1-9][0-9]*)$",v))stop("Choose a geographic column")
        columns[[role]]<-as.numeric(v)
      }
      if(!any(roles%in%names(columns)))next
      if(!all(roles%in%names(columns))) {if(strict)stop("Select both coordinate columns") else return(empty)}
      if(!is.null(old$columns$environment))columns$environment<-old$columns$environment$position
      markers<-stats::setNames(lapply(c("latitude","longitude"),function(role){
        raw<-value(paste0("missing_",role),paste(unlist(old$missing_markers[[role]]),collapse="\n"))
        values<-strsplit(gsub("\r\n","\n",raw,fixed=TRUE),"\n",fixed=TRUE)[[1]];values[nzchar(values)]}),c("latitude","longitude"))
      declarations[[length(declarations)+1L]]<-list(table_id=t$table_id,group_id=value("label",paste0("coordinates-",i)),columns=columns,
        crs=list(mode=if(datum=="column")"column" else if(nzchar(datum))"table" else "unknown",value=if(datum=="column")"" else datum,
          evidence="Geodetic Datum registered by Run validation"),evidence="Field selections registered by Run validation",
        environment_values=old$environment_values,
        locality=list(type=value("locality_type",geographic_locality_settings(old)$type),
          parent_area=value("parent_area",geographic_locality_settings(old)$parent_area),
          margin_m=value("locality_margin",geographic_locality_settings(old)$margin_m)),
        missing_markers=markers,country_context=value("country_context",if(is.null(old$country_context))"unspecified" else old$country_context),
        territorial_expectation=value("territorial",isTRUE(old$territorial_expectation)),
        spatial_margins=list(country_m=value("country_margin",if(is.null(old$spatial_margins$country_m))5000 else old$spatial_margins$country_m),
          coast_m=value("coast_margin",if(is.null(old$spatial_margins$coast_m))5000 else old$spatial_margins$coast_m)))
    }
    list(declarations=declarations,replace_table_ids=if(length(declarations)||count==0)t$table_id else character(),ready=length(declarations)>0,request=request)
  }
  collect<-function(strict=TRUE){
    request<-prepared_request()
    if(is.null(request))return(list(declarations=list(),replace_table_ids=character(),ready=FALSE))
    drafts<-lapply(Filter(function(t)t$status=="complete",tables()),collect_table,strict=strict)
    declarations<-unlist(lapply(drafts,`[[`,"declarations"),recursive=FALSE)
    list(declarations=declarations,replace_table_ids=unique(as.character(unlist(lapply(drafts,`[[`,"replace_table_ids")))),
      ready=length(declarations)>0,request=request)
  }
  state$geography_collect<-collect
  list(prefix=prefix,collect=collect)
}
