scientific_duplicate_input_prefix <- function(token,table_id) paste0("sd_",substr(hash_text(paste(token,table_id)),1,12),"_")

# Confirmation joins the existing guided Run transaction; no table scanning in
# reactive UI handlers. Prepared schemas come from the server-owned worker.
workspace_scientific_duplicates <- function(input,output,session,repo,current_context,prepared_request,state) {
  ns<-session$ns
  section_active<-validation_information_section(input,current_context,c("scientific_duplicates","duplicate_check"))
  stable_tables<-stable_information_tables(prepared_request,current_context)
  initialized_ids<-new.env(parent=emptyenv())
  tables<-shiny::reactive({
    Filter(function(t)t$status=="complete",stable_tables())
  })
  selected_table<-shiny::reactive({
    found<-Filter(function(t)identical(t$table_id,input$sd_table),tables())
    if(length(found)==1L)found[[1]] else NULL
  })
  approval<-shiny::reactiveValues(signature=NULL)
  draft_signature<-shiny::reactive({
    t<-selected_table();if(is.null(t))return(NULL)
    ctx<-current_context();p<-scientific_duplicate_input_prefix(ctx$token,t$table_id)
    keys<-c("profile","record_ids","assess_conflicts","taxon","date","time","location","latitude","longitude","datum","context","measure_type","unit","values","precision","markers")
    hash_text(json_text(list(token=ctx$token,table_id=t$table_id,
      fields=stats::setNames(lapply(keys,function(key)input[[paste0(p,key)]]),keys))))
  })
  # Invalidate on the server before Run can execute, even while the browser is
  # still echoing an old checked value. Checking the box binds the exact draft.
  shiny::observeEvent(draft_signature(),{
    approval$signature<-NULL
    t<-selected_table()
    if(!is.null(t))shiny::updateCheckboxInput(session,paste0(scientific_duplicate_input_prefix(current_context()$token,t$table_id),"confirmed"),value=FALSE)
  },ignoreNULL=FALSE,priority=20)
  shiny::observeEvent({
    t<-selected_table();if(is.null(t))FALSE else
      isTRUE(input[[paste0(scientific_duplicate_input_prefix(current_context()$token,t$table_id),"confirmed")]])
  },{
    t<-selected_table()
    checked<-!is.null(t)&&isTRUE(input[[paste0(scientific_duplicate_input_prefix(current_context()$token,t$table_id),"confirmed")]])
    approval$signature<-if(checked)shiny::isolate(draft_signature()) else NULL
  },ignoreNULL=FALSE)
  output$scientific_duplicate_panel<-shiny::renderUI({
    if(!section_active())return(NULL)
    ctx<-current_context();ts<-tables()
    shiny::tagList(shiny::h3("Duplicate check settings"),
      shiny::p("Exact repeated rows are always checked. Optionally confirm administrative record IDs to also find copied content with different IDs. Select a scientific profile for an additional comparison. Each comparison stays within its table."),
      shiny::p("Run validation saves confirmed scientific selections only when this check is selected. Review sample/replicate distinctions, measurement or quantity types and units. Missing metadata limits what equal values can establish."),
      if(!length(ts))shiny::p("Save and generate a preview, then select Duplicate check to prepare its fields. Wait for the selected-check information review to finish.") else shiny::tagList(
        shiny::selectInput(ns("sd_table"),"Scientific comparison table",
          stats::setNames(vapply(ts,`[[`,character(1),"table_id"),vapply(ts,function(t)
            if(is.null(t$member))ctx$resource$original_name else t$member,character(1))),selected=shiny::isolate(input$sd_table)),
        shiny::uiOutput(ns("scientific_duplicate_fields"))))
  })
  output$scientific_duplicate_fields<-shiny::renderUI({
    t<-selected_table();if(is.null(t))return(NULL)
    ctx<-current_context();p<-scientific_duplicate_input_prefix(ctx$token,t$table_id)
    saved<-scientific_duplicate_comparisons(ctx$config,t$table_id);saved<-if(length(saved)==1L)saved[[1]] else NULL
    draft<-function(key,default){value<-shiny::isolate(input[[paste0(p,key)]]);if(is.null(value))default else value}
    profile<-input[[paste0(p,"profile")]]
    if(is.null(profile))profile<-if(is.null(saved))"none" else saved$profile
    choices<-column_choices(t$schema)
    ids<-input[[paste0(p,"record_ids")]]
    if(is.null(ids)&&!exists(p,initialized_ids,inherits=FALSE))ids<-as.character(unlist(saved$record_id_columns,use.names=FALSE))
    assign(p,TRUE,initialized_ids)
    scientific_choices<-choices[!unname(choices)%in%ids]
    field<-function(role,label){
      old<-as.character(unlist(saved$columns[[role]],use.names=FALSE))
      shiny::selectInput(ns(paste0(p,role)),label,scientific_choices,selected=intersect(draft(role,old),unname(scientific_choices)),multiple=TRUE)
    }
    shiny::tagList(
      if(!is.null(saved))shiny::p(paste("Saved comparison:",saved$status,
        if(is.null(saved$stale_reason))"" else saved$stale_reason)),
      shiny::selectInput(ns(paste0(p,"record_ids")),"Administrative record ID columns to exclude from copied-content comparison (optional)",choices,selected=ids,multiple=TRUE),
      shiny::p(class="field-help","Only designate IDs that label rows, rather than distinguish real observations. All remaining source columns must match literally, even if blank. IDs remain visible in results. Keep specimen, sample or replicate identifiers as scientific context when they distinguish observations. An ID cannot serve both roles."),
      if(any(grepl("(^id$|id$|identifier)",unlist(t$schema$headers),ignore.case=TRUE)))shiny::p(class="field-help",paste("Review possible ID fields:",paste(unlist(t$schema$headers)[grepl("(^id$|id$|identifier)",unlist(t$schema$headers),ignore.case=TRUE)],collapse=", "),". No field is excluded automatically.")),
      shiny::selectInput(ns(paste0(p,"profile")),"Additional scientific comparison",c("No scientific comparison"="none",Abundance="abundance",
        "Biological measurements"="biological_measurement","Environmental measurements"="environmental_measurement"),selected=profile),
      if(profile%in%c("abundance","biological_measurement","environmental_measurement"))shiny::tagList(
        if(profile!="environmental_measurement")field("taxon","Scientific name (one column)"),
        field("date","Date or combined timestamp fields (include split date components if applicable)"),
        field("time","Time fields (optional; include split hour/minute/second components if applicable)"),
        shiny::p(class="field-help","Select separate time columns here to distinguish observations at different times. If one timestamp column already contains date and time, select it once under Date and leave Time empty. Selected blank times are insufficient; time formats and time zones are not converted."),
        field("location","Locality, station or country fields"),
        field("latitude","Latitude column (optional; one column)"),
        field("longitude","Longitude column (optional; one column)"),
        field("datum","Coordinate datum column (optional; one column)"),
        shiny::p(class="field-help","Select latitude and longitude together. When both records have coordinates, locality and coordinates must agree. If either record lacks latitude or longitude, matching uses locality and is flagged as less precise. A missing selected datum keeps the coordinate comparison and is flagged as uncertain reference information. Select coordinates only here, not again under locality. Values and datums are compared as exact text; no rounding, tolerance or CRS conversion is performed."),
        shiny::selectInput(ns(paste0(p,"precision")),"Location evidence",
          c("Station or locality"="locality","Country only - coarse evidence"="country"),
          selected=draft("precision",if(is.null(saved))"locality" else saved$location_precision)),
        field("context","Sample, replicate, individual, depth or other distinguishing context"),
        shiny::checkboxInput(ns(paste0(p,"assess_conflicts")),"The context fields identify one observation unit; assess differing measurements as possible conflicts",value=isTRUE(draft("assess_conflicts",saved$assess_conflicts))),
        field("measure_type",if(profile=="abundance")"Quantity type fields (if supplied)" else "Measurement type fields (for long tables)"),
        field("unit","Unit fields (if supplied)"),
        field("values",if(profile=="abundance")"Abundance value column(s)" else "Measurement value column(s)"),
        shiny::p(class="field-help","Select every field that distinguishes separate observations. For wide data, select all measurement value columns to compare together. Type and unit may be described by column definitions; no missing units or sampling context are invented."),
        shiny::textAreaInput(ns(paste0(p,"markers")),"Additional missing markers (one exact value per line)",
          value=draft("markers",paste(unlist(saved$missing_markers),collapse="\n")),rows=2),
        shiny::p(class="field-help","Blank or whitespace-only essential fields are insufficient. Missing coordinate components fall back to locality with a less-precise flag. Literal NA and zero remain values unless explicitly declared missing. Dates, spelling, units and numeric representations are not converted."),
        shiny::p(class="field-help","Without a confirmed observation unit, differing measurements are not labelled conflicts; shared-context groups are disclosed in the summary.")),
      shiny::checkboxInput(ns(paste0(p,"confirmed")),
        "I confirm these duplicate settings, record ID roles and scientific observation context",value=FALSE))
  })
  collect<-function(){
    ctx<-current_context();request<-prepared_request();t<-selected_table()
    empty<-list(request=request,declarations=list())
    combined<-"duplicate_check"%in%input$validation_families
    if(is.null(t)||is.null(request)||!identical(request$config_id,ctx$config$config_id)) {
      if(combined&&!length(scientific_duplicate_comparisons(ctx$config)))return(empty)
      if(any(vapply(scientific_duplicate_comparisons(ctx$config),function(c)identical(c$status,"confirmed"),logical(1))))return(empty)
      stop("Select and confirm a scientific comparison table first")
    }
    p<-scientific_duplicate_input_prefix(ctx$token,t$table_id)
    profile<-input[[paste0(p,"profile")]]
    if(combined&&(is.null(profile)||identical(profile,"none"))&&!length(input[[paste0(p,"record_ids")]])&&
       !length(scientific_duplicate_comparisons(ctx$config,t$table_id)))return(empty)
    if(!isTRUE(input[[paste0(p,"confirmed")]]))stop("Explicitly confirm the scientific comparison fields before Run")
    if(!identical(approval$signature,draft_signature()))stop("Scientific comparison fields changed; confirm them again before Run")
    profile<-input[[paste0(p,"profile")]]
    columns<-list()
    for(role in if(identical(profile,"none"))character() else c("taxon","date","time","location","latitude","longitude","datum","context","measure_type","unit","values")){
      if(role=="taxon"&&identical(profile,"environmental_measurement"))next
      value<-input[[paste0(p,role)]]
      if(!length(value))next
      if(anyNA(value)||any(!grepl("^(0|[1-9][0-9]*)$",value)))stop("Choose scientific columns by position")
      columns[[role]]<-as.numeric(value)
    }
    text<-input[[paste0(p,"markers")]];if(is.null(text))text<-""
    markers<-strsplit(gsub("\r\n","\n",text,fixed=TRUE),"\n",fixed=TRUE)[[1]]
    declaration<-list(table_id=t$table_id,profile=profile,columns=columns,
      record_id_columns=as.numeric(input[[paste0(p,"record_ids")]]),assess_conflicts=!identical(profile,"none")&&isTRUE(input[[paste0(p,"assess_conflicts")]]),
      location_precision=input[[paste0(p,"precision")]],missing_markers=as.list(markers[nzchar(markers)]))
    draft<-list(request=request,declarations=list(declaration))
    scientific_duplicate_draft_metadata(ctx$config,draft,"validation-review") # validate before any configuration writes
    draft
  }
  state$scientific_duplicate_collect<-collect
  list(collect=collect)
}
