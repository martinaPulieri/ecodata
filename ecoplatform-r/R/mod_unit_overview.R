unit_overview_ui <- function(id,integrated=FALSE){
  ns<-shiny::NS(id)
  overview<-shiny::div(class="unit-group-overview",shiny::uiOutput(ns("overview")),shiny::uiOutput(ns("group_selection")))
  if(integrated)return(shiny::tagList(shiny::tags$hr(),shiny::h3("Unit information"),
    shiny::p("Review the detected unit sources. Run checks saves these associations and compares the recorded units with QUDT; findings appear in Results."),
    shiny::uiOutput(ns("table_choice")),overview,shiny::uiOutput(ns("notice"))))
  shiny::tagList(shiny::tags$hr(),shiny::h3("Unit information"),
    shiny::checkboxInput(ns("enabled"),"Prepare unit information",FALSE),
    shiny::conditionalPanel(sprintf("input['%s'] === true",ns("enabled")),
      shiny::p("Review the detected unit sources. Run checks saves these associations and compares the recorded units with QUDT; findings appear in Results."),
      shiny::actionButton(ns("prepare"),"Reload unit information"),shiny::uiOutput(ns("table_choice")),
      overview,shiny::uiOutput(ns("notice"))))
}

unit_overview_server <- function(id,repo,current_context,check_context=function()NULL,enabled=NULL,preparation=NULL){
  shiny::moduleServer(id,function(input,output,session){
    ns<-session$ns
    local<-shiny::reactiveValues(preparation=NULL,plans=list(),visited=character(),generation=0L,token=NULL,notice=NULL,epochs=list())
    views<-new.env(parent=emptyenv());drafts<-new.env(parent=emptyenv())
    attempt<-function(f)tryCatch(f(),error=function(e){local$notice<-paste("Unit information:",conditionMessage(e));NULL})
    is_enabled<-function()if(is.null(enabled))isTRUE(input$enabled) else isTRUE(enabled())
    load<-function(prep=NULL){
      check_context();ctx<-current_context()
      if(!identical(utils::tail(list_configurations(repo,ctx$version_id)$config_id,1),ctx$config$config_id))stop("Select the latest configuration revision")
      if(is.null(prep))prep<-read_validation_tables(repo,ctx$version_id,ctx$config$config_id,expected_workspace_revision=ctx$workspace_revision)
      else if(!identical(prep$config_id,ctx$config$config_id)||!identical(prep$version_id,ctx$version_id))stop("Unit information context changed")
      ts<-Filter(function(t)identical(t$resource_id,ctx$resource_id)&&t$status=="complete",prep$tables)
      local$generation<-local$generation+1L;local$token<-ctx$token;local$preparation<-prep
      views<<-new.env(parent=emptyenv());drafts<<-new.env(parent=emptyenv());local$epochs<-list()
      local$plans<-stats::setNames(lapply(ts,function(t)unit_overview_plan(t,ctx$config)),vapply(ts,`[[`,character(1),"table_id"))
      local$visited<-character();local$notice<-if(length(ts))NULL else "No completely readable table. Review reading settings first."
    }
    shiny::observeEvent(list(current_context()$token,is_enabled(),input$prepare,if(!is.null(preparation))preparation()),{
      if(!is_enabled()||!identical(local$token,current_context()$token)){
        local$preparation<-NULL;local$plans<-list();local$visited<-character()
      }
      if(!is_enabled())return()
      if(is.null(preparation))attempt(load) else {
        prep<-preparation();if(is.null(prep))return()
        if(!is.null(local$preparation)&&identical(local$token,current_context()$token))return()
        attempt(function()load(prep))
      }
    },ignoreNULL=FALSE,priority=40)
    tables<-shiny::reactive({if(is.null(local$preparation))return(list())
      Filter(function(t)identical(t$resource_id,current_context()$resource_id)&&t$status=="complete",local$preparation$tables)})
    current_table<-shiny::reactive({ts<-tables();found<-Filter(function(t)identical(t$table_id,input$table),ts)
      if(length(found))found[[1]] else if(length(ts))ts[[1]] else NULL})
    shiny::observeEvent(current_table()$table_id,{
      local$visited<-unique(c(shiny::isolate(local$visited),current_table()$table_id))
    },ignoreNULL=TRUE,priority=30)
    table_prefix<-function(t)paste0("uo_",substr(hash_text(paste(local$token,t$table_id,local$generation)),1,16),"_")
    source_epoch<-function(t){v<-local$epochs[[t$table_id]];if(is.null(v))0L else v}
    field_prefix<-function(t,position)paste0(table_prefix(t),"edit_",source_epoch(t),"_field_",position,"_")
    shared_prefix<-function(t)paste0(table_prefix(t),"edit_",source_epoch(t),"_shared_")
    draft_row<-function(t,row){
      cached<-drafts[[t$table_id]][[as.character(row$position)]]
      if(!is.null(cached))row$source<-cached
      row
    }
    selected_positions<-function(t){
      id<-paste0(table_prefix(t),"values");state<-input[[paste0(id,"_selection")]]
      raw<-if(!is.null(state))unlist(state$values,use.names=FALSE) else input[[id]]
      if(is.null(raw)&&is.null(state))return(local$plans[[t$table_id]]$positions)
      suppressWarnings(as.numeric(raw[nzchar(raw)]))
    }
    shared_mode<-function(t){
      p<-local$plans[[t$table_id]];ps<-selected_positions(t)
      rows<-lapply(ps,function(pos)p$all_rows[[as.character(pos)]])
      sources<-lapply(rows,function(r)r$source)
      same_source<-length(unique(vapply(rows,function(r)hash_text(json_text(draft_row(t,r)$source)),character(1))))==1L
      length(sources)>0L&&all(vapply(sources,function(s)identical(s$kind,"column")&&length(s$position)==1L&&!is.na(s$position),logical(1)))&&
        length(unique(vapply(sources,function(s)s$position,numeric(1))))==1L&&same_source
    }
    get<-function(id,default=NULL){v<-input[[id]];if(is.null(v))default else v}
    source_default<-function(t,row,kind){
      if(identical(row$source$kind,kind))return(row$source)
      p<-local$plans[[t$table_id]]
      switch(kind,header=list(kind=kind,expression=if(is.null(row$detected))"" else row$detected),
        column=list(kind=kind,position=if(length(p$unit_columns)==1L)p$unit_columns[[1]] else NULL),
        manual=list(kind=kind,expression="",reference=""),metadata=list(kind=kind,expression="",reference=""),
        dimensionless=list(kind=kind,reference=""),unknown=list(kind=kind,reference=""),list(kind=kind))
    }
    linked_prefix<-function(p,kind,id)paste0(p,kind,"_linked_",substr(hash_text(id),1,12),"_")
    read_source<-function(t,row,p){
      kind<-get(paste0(p,"kind"),row$source$kind)
      if(is.null(kind)||!nzchar(kind))return(list(kind=NULL))
      s<-source_default(t,row,kind);s$kind<-kind
      text<-function(key,default="")get(paste0(p,kind,"_",key),if(is.null(s[[key]]))default else s[[key]])
      position<-function(id,default=NULL){v<-get(id,if(is.null(default))"" else as.character(default));if(!length(v)||!nzchar(v))NULL else as.numeric(v)}
      if(kind%in%c("header","manual","metadata"))s$expression<-text("expression")
      if(kind%in%c("manual","metadata","dimensionless","unknown"))s$reference<-text("reference")
      if(kind%in%c("column","lookup"))s$position<-position(paste0(p,kind,"_position"),s$position)
      if(kind%in%c("metadata","lookup")){
        id<-text("table_id");s$table_id<-if(nzchar(id))id else NULL
        if(nzchar(id)){
          lp<-linked_prefix(p,kind,id);same<-identical(id,row$source$table_id)
          for(key in c("unit_position",if(kind=="lookup")"key_position"))s[[key]]<-position(paste0(lp,key),if(same)row$source[[key]] else NULL)
          if(kind=="metadata")s$row<-as.numeric(get(paste0(lp,"row"),if(same)row$source$row else 1))
        }else {s$binding<-NULL;s$unit_position<-NULL;s$key_position<-NULL;s$row<-NULL}
      }
      if(kind=="metadata"&&!is.null(s$table_id)&&identical(s$expression,"")&&is.null(row$source$expression))s$expression<-NULL
      if(kind=="unknown"&&identical(s$reference,"")&&is.null(row$source$reference))s$reference<-NULL
      s
    }
    selection_signal<-shiny::reactive({t<-current_table();if(is.null(t))return(NULL)
      list(table_id=t$table_id,positions=selected_positions(t))})
    shiny::observeEvent(selection_signal(),{
      t<-current_table();old<-views[[t$table_id]]
      if(!is.null(old)){
        cached<-drafts[[t$table_id]];if(is.null(cached))cached<-list()
        for(pos in old$positions){
          row<-local$plans[[t$table_id]]$all_rows[[as.character(pos)]]
          if(!is.null(row))cached[[as.character(pos)]]<-read_source(t,draft_row(t,row),
            if(old$shared)shared_prefix(t) else field_prefix(t,pos))
        }
        drafts[[t$table_id]]<-cached
      }
      mode<-shared_mode(t)
      if(!is.null(old)&&!identical(old$shared,mode)){
        epochs<-local$epochs;epochs[[t$table_id]]<-source_epoch(t)+1L;local$epochs<-epochs
      }
      views[[t$table_id]]<-list(shared=mode,positions=selected_positions(t))
    },ignoreNULL=TRUE,priority=35)
    view_shared<-function(t){v<-views[[t$table_id]];if(is.null(v))shared_mode(t) else v$shared}
    source_ui<-function(t,row,p){
      choices<-unit_column_choices(t$schema);kind<-shiny::isolate(get(paste0(p,"kind"),row$source$kind))
      shiny::tagList(shiny::selectInput(ns(paste0(p,"kind")),"Unit source",c("Choose source"="",unit_source_kinds()),selected=if(is.null(kind))"" else kind),
        lapply(unname(unit_source_kinds()),function(k){s<-source_default(t,row,k);base<-paste0(p,k,"_")
          text<-function(key,label)shiny::textInput(ns(paste0(base,key)),label,value=shiny::isolate(get(paste0(base,key),if(is.null(s[[key]]))"" else s[[key]])))
          col<-function(id,label,columns,default=NULL)shiny::selectInput(ns(id),label,c("Select column"="",columns),selected=shiny::isolate(get(id,if(is.null(default))"" else as.character(default))))
          shiny::conditionalPanel(sprintf("input['%s'] === '%s'",ns(paste0(p,"kind")),k),
            if(k%in%c("header","manual","metadata"))text("expression",if(k=="header")"Literal expression in header" else "Declared expression"),
            if(k%in%c("column","lookup"))col(paste0(base,"position"),if(k=="column")"Unit column" else "Measurement code column",choices,s$position),
            if(k%in%c("metadata","lookup")){
              linked<-Filter(function(x)x$status=="complete",local$preparation$tables)
              shiny::tagList(shiny::selectInput(ns(paste0(base,"table_id")),if(k=="lookup")"Registered dictionary table" else "Registered metadata table (optional)",
                c("No linked table"="",stats::setNames(vapply(linked,`[[`,character(1),"table_id"),vapply(linked,function(x)paste(x$resource_id,if(is.null(x$member))"" else x$member),character(1)))),
                selected=shiny::isolate(get(paste0(base,"table_id"),if(is.null(s$table_id))"" else s$table_id))),
                lapply(linked,function(x){lp<-linked_prefix(p,k,x$table_id);same<-identical(s$table_id,x$table_id)
                  shiny::conditionalPanel(sprintf("input['%s'] === %s",ns(paste0(base,"table_id")),json_text(x$table_id)),
                    col(paste0(lp,"unit_position"),"Unit-expression column",unit_column_choices(x$schema),if(same)s$unit_position else NULL),
                    if(k=="lookup")col(paste0(lp,"key_position"),"Dictionary key column",unit_column_choices(x$schema),if(same)s$key_position else NULL) else
                      shiny::numericInput(ns(paste0(lp,"row")),"Metadata data row",value=shiny::isolate(get(paste0(lp,"row"),if(same)s$row else 1)),min=1,step=1))}))
            })}))
    }
    output$table_choice<-shiny::renderUI({ts<-tables();if(length(ts)<2L)return(NULL)
      shiny::selectInput(ns("table"),"Measurement table",stats::setNames(vapply(ts,`[[`,character(1),"table_id"),vapply(ts,function(t)if(is.null(t$member))t$table_id else t$member,character(1))),selected=current_table()$table_id)})
    # Keep the selector mounted when its selection redraws the association editors.
    output$group_selection<-shiny::renderUI({
      t<-current_table();if(is.null(t))return(NULL)
      ps<-shiny::isolate(selected_positions(t))
      shiny::tags$details(shiny::tags$summary("Adjust measurement group"),
        shiny::selectizeInput(ns(paste0(table_prefix(t),"values")),"Measurement columns",unit_column_choices(t$schema),selected=as.character(ps),multiple=TRUE,
          options=unit_pairing_selectize_options(ns(paste0(table_prefix(t),"values")))))
    })
    output$overview<-shiny::renderUI({
      t<-current_table();if(is.null(t))return(NULL);plan<-local$plans[[t$table_id]];ps<-selected_positions(t)
      shared<-view_shared(t);rows<-lapply(ps,function(p)plan$all_rows[[as.character(p)]])
      if(any(vapply(rows,is.null,logical(1))))return(shiny::p(role="alert","Measurement selection changed; reload unit information"))
      body<-if(shared){
        row<-shiny::isolate(draft_row(t,rows[[1]]));p<-shared_prefix(t);summary_id<-paste0(p,"summary")
        output[[summary_id]]<-shiny::renderUI({
          s<-read_source(t,row,p)
          if(!identical(s$kind,"column"))return(shiny::tagList(shiny::p(shiny::strong(paste("Current shared source:",
            if(is.null(s$kind))"Choose a source" else names(unit_source_kinds())[match(s$kind,unname(unit_source_kinds()))]))),
            if(!is.null(s$expression))shiny::p(paste("Declared expression:",s$expression))))
          position<-s$position
          if(is.null(position)||is.na(position)||position<0||position>=ncol(t$data))return(shiny::p("Select a valid unit column."))
          values<-t$data[[position+1L]];keys<-unique(values)
          expressions<-data.frame(`Original unit expression`=ifelse(nzchar(keys),keys,"(missing unit)"),
            `Source rows`=vapply(keys,function(k)sum(values==k),numeric(1)),check.names=FALSE)
          shiny::tagList(shiny::p(shiny::strong(paste("Current unit column:",t$schema$headers[[position+1L]]))),
            shiny::p(paste("Applies to",length(ps),"measurement columns. Each unit is read from the same source row.")),
            shiny::h4(if(nrow(expressions)==1L)"Detected shared unit" else "Detected unit expressions"),
            if(nrow(expressions)>1L)shiny::p("Several expressions are recorded. Each remains associated with its own rows."),
            shiny::tags$table(class="table table-sm",shiny::tags$thead(shiny::tags$tr(lapply(names(expressions),shiny::tags$th))),
              shiny::tags$tbody(lapply(seq_len(nrow(expressions)),function(i)shiny::tags$tr(lapply(expressions[i,,drop=FALSE],function(v)shiny::tags$td(as.character(v))))))))
        })
        shiny::tagList(shiny::h4("Shared unit for measurement columns"),
          shiny::uiOutput(ns(summary_id)),
          shiny::tags$details(shiny::tags$summary("Edit shared association"),source_ui(t,row,p)),
          shiny::p(class="field-help",paste("Measurement group:",paste(vapply(utils::head(rows,4),`[[`,character(1),"header"),collapse="; "),if(length(rows)>4)paste("...",utils::tail(rows,1)[[1]]$header) else "")))
      }else shiny::tagList(shiny::h4("Measurement unit associations"),shiny::tags$table(class="table table-sm unit-overview-table",
        shiny::tags$thead(shiny::tags$tr(shiny::tags$th("Original measurement header"),shiny::tags$th("Unit and source"),shiny::tags$th("Edit association"))),
        shiny::tags$tbody(lapply(rows,function(row)shiny::tags$tr(shiny::tags$td(paste0("[",row$position+1L,"] ",row$header)),
          shiny::tags$td({
            row<-shiny::isolate(draft_row(t,row));p<-field_prefix(t,row$position);summary_id<-paste0(p,"summary")
            output[[summary_id]]<-shiny::renderUI(unit_overview_source_summary(t,read_source(t,row,p)))
            shiny::uiOutput(ns(summary_id))
          }),
          shiny::tags$td(shiny::tags$details(shiny::tags$summary("Edit association"),source_ui(t,shiny::isolate(draft_row(t,row)),field_prefix(t,row$position))),
            if(length(row$saved)>1L)shiny::p(class="field-help","Additional saved declarations and their scopes are retained.")))))))
      shiny::tagList(shiny::p(class="field-help",paste(nrow(t$data),"rows;",ncol(t$data),"columns;",length(ps),"measurement columns")),
        if(length(plan$stale_saved))shiny::div(class="alert alert-warning",
          shiny::p("Saved associations are outdated. Review the current fields and sources before replacing them. Changed linked evidence must be explicitly reassociated."),
          shiny::checkboxInput(ns(paste0(table_prefix(t),"reset_stale")),"I reviewed the current sources and want to replace the outdated associations",FALSE)),body,
        shiny::p(class="field-help","Run checks saves the displayed associations, then runs QUDT. Original headers, values and unit expressions remain unchanged."))
    })
    output$notice<-shiny::renderUI(if(!is.null(local$notice))shiny::p(role="status",local$notice))
    ready<-function(){
      if(!is_enabled()||is.null(local$preparation)||!identical(local$token,current_context()$token))return(FALSE)
      any(vapply(tables(),function(t)t$table_id%in%local$visited&&
        (length(selected_positions(t))>0L||length(unit_source_mappings(current_context()$config,t$table_id))>0L),logical(1)))
    }
    collect<-function(actor_id=workspace_actor(input)){
      if(!is_enabled())return(NULL)
      check_context();ctx<-current_context()
      if(is.null(local$preparation)||!identical(local$token,ctx$token))stop("Load unit information before running checks")
      visited<-Filter(function(t)t$table_id%in%local$visited,tables())
      mappings<-unlist(lapply(visited,function(t){
        plan<-local$plans[[t$table_id]];ps<-selected_positions(t);edits<-stats::setNames(lapply(ps,function(pos){
          row<-draft_row(t,plan$all_rows[[as.character(pos)]])
          read_source(t,row,if(view_shared(t))shared_prefix(t) else field_prefix(t,pos))
        }),as.character(ps))
        unit_overview_mappings(t,plan,ps,edits,actor_id,local$preparation$tables,
          acknowledge_stale=isTRUE(input[[paste0(table_prefix(t),"reset_stale")]]))
      }),recursive=FALSE)
      list(config_id=ctx$config$config_id,config_hash=ctx$config$context_hash,workspace_revision=ctx$workspace_revision,
        preparation=local$preparation,mappings=mappings,replace_table_ids=vapply(visited,`[[`,character(1),"table_id"))
    }
    list(local=local,ready=ready,preparation=function()if(ready())local$preparation else NULL,collect=collect)
  })
}
