guided_date_selection <- function(input,t,index,field,format_id,config) {
  structure<-input[[paste0("info_structure_",index)]]
  if(is.null(structure))stop("Choose date fields and confirm their format, or explicitly select No date fields.")
  if(date_mapping_ui_conflict(config,t$table_id)&&structure!="none")stop("Multiple saved date groups cannot be edited together. Review this configuration before running.")
  if(structure=="none")return(list(table_id=t$table_id,structure=structure))
  roles<-date_structure_roles(structure)
  values<-list(info_structure_1=structure)
  if(length(roles))for(role in roles)values[[paste0("info_",role,"_1")]]<-input[[paste0("info_",role,"_",index)]] else {
    fields<-input[[paste0("info_fields_",index)]];fields<-fields[nzchar(fields)]
    if(is.null(field)||!as.character(field)%in%fields)stop("Choose one or more date fields, or explicitly select No date fields.")
    values$info_fields_1<-as.character(field)
  }
  id<-format_id(index,if(length(roles))"components" else field)
  values[[id]]<-input[[id]]
  for(part in c("mode","base","cutoff")){key<-date_century_input_id(id,part);values[[key]]<-input[[key]]}
  collect_date_selections(values,list(t),function(i,j)format_id(index,j))
}

workspace_guided_review <- function(input,output,session,current_context,state,information) {
  retained<-shiny::reactiveVal(NULL)
  locked<-shiny::reactive(!is.null(retained()))
  review_context<-shiny::reactive(if(locked())retained()$review_token else current_context()$token)
  available<-shiny::reactive({
    if(locked())return(TRUE)
    isTRUE(information$local$started)&&identical(information$local$status,"ready")&&
      !is.null(state$validation_information_request())
  })
  items<-shiny::reactive({
    if(locked())return(retained()$items)
    if(!available())return(list())
    ctx<-current_context();request<-state$validation_information_request()
    families<-unlist(request$information_families,use.names=FALSE)
    ts<-Filter(function(t)identical(t$resource_id,ctx$resource_id),request$preparation$tables)
    result<-list()
    add<-function(id,family,label,detail=ctx$resource$original_name,scope=list(family=family),draft=function()TRUE,automatic=FALSE,confirm=NULL){
      if(length(ts)>1L&&family%in%c("geography","duplicate_check","units","categories","taxonomy"))
        scope$notice<-"Ready applies to the tables and columns configured in this editor. Use its table selector to review their scope; other tables may remain unassessed. Results coverage records what was evaluated."
      result[[length(result)+1L]]<<-guided_review_item(id,family,label,detail,scope,draft,automatic,confirm)
    }
    questions<-Filter(function(q)q$type!="date_mapping"&&identical(q$resource_id,ctx$resource_id),request$questions)
    unreadable<-Filter(function(t)t$status!="complete",ts)
    if(length(questions)||length(unreadable))add("reading","reading","Review source information",
      scope=list(family="reading"),draft=function()list(questions=questions,unreadable=lapply(unreadable,function(t)t[c("table_id","status","reason")])))
    if("dates"%in%families)for(index in seq_along(ts))local({
      i<-index;t<-ts[[i]];if(t$status!="complete")return()
      file<-if(is.null(t$member))ctx$resource$original_name else t$member
      structure<-input[[paste0("info_structure_",i)]]
      fields<-input[[paste0("info_fields_",i)]];fields<-fields[nzchar(fields)]
      positions<-if(identical(structure,"single")&&length(fields))fields else "setup"
      for(position in positions)local({
        field<-if(position=="setup")NULL else suppressWarnings(as.integer(position))
        valid_field<-!is.null(field)&&!is.na(field)&&field>=0L&&field<length(t$schema$headers)
        label<-if(valid_field)t$schema$headers[[field+1L]] else if(identical(structure,"none"))"No date fields" else
          if(length(date_structure_roles(structure)))"Separate date components" else "Choose date fields"
        add(paste("dates",i,position,sep=":"),"dates",label,file,list(family="dates",table=i,field=position),
          function()guided_date_selection(input,t,i,field,information$format_id,ctx$config))
      })
    })
    collector<-function(provider){
      f<-state[[provider]];if(!is.function(f))stop("Wait for the information form to finish loading.")
      draft<-f();if(is.null(draft))stop("Review the current information form.")
      # Do not hash the prepared source data; only settings that will be saved.
      draft[intersect(c("declarations","mappings","tables","replace_table_ids"),names(draft))]
    }
    if("geography"%in%families)add("geography","geography","Coordinate fields and datum",draft=function(){
      d<-state$geography_collect(TRUE)
      if(!length(d$replace_table_ids))stop("Choose coordinate fields, or explicitly set the number of coordinate groups to 0.")
      c(d[c("declarations","replace_table_ids")],list(reference_root=input$validation_reference_root))
    })
    if("duplicates"%in%families)add("duplicate_check","duplicate_check","Comparison columns",draft=function()collector("user_duplicate_collect"))
    if("units"%in%families)add("units","units","Measurement and unit associations",draft=function()collector("unit_overview_collect"))
    if("categories"%in%families)add("categories","categories","Column and vocabulary settings",draft=function()collector("category_collect"))
    if("taxonomy"%in%families)add("taxonomy","taxonomy","Scientific name source and settings",
      draft=function()collector("taxonomy_review_draft"),confirm=function()state$taxonomy_review_confirm())
    if("linkage"%in%families)add("linkage","linkage","Relationship information",automatic=TRUE)
    if("structure"%in%families)add("structure","structure","Reading settings ready",automatic=TRUE)
    result
  })
  review<-guided_review_controller(input,output,session,items,review_context,available,locked=locked)
  state$guided_review_freeze<-function(){
    if(!review$ready())stop("Confirm the remaining information items before running these checks")
    ctx<-current_context();request<-state$validation_information_request()
    captured<-lapply(review$model(),function(item){
      item$display<-guided_review_display_rows(item,request);item$automatic<-TRUE;item$confirm<-NULL;item
    })
    retained(list(items=captured,review_token=ctx$token,current_token=ctx$token,
      version_id=ctx$version_id,resource_id=ctx$resource_id,target_config=NULL,
      config_id=ctx$config$config_id,workspace_revision=ctx$workspace_revision,
      families=sort(input$validation_families),file=ctx$resource$original_name,operation_id=NULL))
  }
  state$guided_review_submitted<-function(config_id,operation_id){
    frozen<-retained();if(is.null(frozen))return()
    frozen$target_config<-if(identical(config_id,frozen$config_id))NULL else config_id
    frozen$operation_id<-operation_id;retained(frozen)
  }
  state$guided_review_release<-function(new_review=FALSE){
    retained(NULL)
    if(isTRUE(new_review))review$reset()
  }
  state$guided_review_locked<-locked
  shiny::observeEvent(current_context()$token,{
    frozen<-shiny::isolate(retained());if(is.null(frozen))return()
    ctx<-current_context()
    if(identical(ctx$token,frozen$current_token))return()
    expected<-identical(ctx$version_id,frozen$version_id)&&identical(ctx$resource_id,frozen$resource_id)&&
      contract_equal(ctx$workspace_revision,frozen$workspace_revision)&&
      !is.null(frozen$target_config)&&identical(ctx$config$config_id,frozen$target_config)&&identical(ctx$workspace_state,"active")
    if(expected){frozen$current_token<-ctx$token;frozen$target_config<-NULL;retained(frozen)} else retained(NULL)
  },priority=35)
  shiny::observeEvent(input$validation_families,{
    frozen<-shiny::isolate(retained())
    if(!is.null(frozen)&&!identical(sort(input$validation_families),frozen$families))retained(NULL)
  },ignoreNULL=FALSE,priority=25)
  output$guided_review_file<-shiny::renderUI({
    if(locked())return(shiny::p(class="guided-editor-source",paste(retained()$file,"·",length(retained()$families),"selected checks · Reviewed settings for this run")))
    ctx<-current_context();families<-input$validation_families
    shiny::p(class="guided-editor-source",paste(ctx$resource$original_name,"·",length(families),"selected checks"))
  })
  output$guided_review_run_note<-shiny::renderUI({
    if(locked())return(shiny::p(class="field-help","This run uses the confirmed information shown above. Validation progress is below."))
    if(!isTRUE(information$local$started))return(NULL)
    shiny::p(class="field-help",if(review$ready())"All selected checks are ready. Run checks saves the reviewed settings and starts validation." else
      "Complete and confirm the remaining information items before running these checks.")
  })
  state$guided_review_ready<-review$ready
  list(model=review$model,active=review$active,ready=review$ready,selected=review$selected,available=available,
    retained=retained,locked=locked)
}
