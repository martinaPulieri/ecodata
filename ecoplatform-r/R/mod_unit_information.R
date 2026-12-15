# Unit preparation is independent from executable validation families.
unit_column_choices <- function(schema)stats::setNames(as.character(seq_along(schema$headers)-1L),
  vapply(seq_along(schema$headers),function(i)paste0("[",i,"] ",schema$headers[[i]]),character(1)))

unit_information_ui <- function(id) {
  ns<-shiny::NS(id)
  shiny::tagList(shiny::tags$hr(),shiny::h3("Unit information"),
    shiny::p("Identify the source of each measurement's unit. QUDT comparison runs automatically with Run checks and appears in Results."),
    shiny::checkboxInput(ns("enabled"),"Prepare unit information",FALSE),
    shiny::conditionalPanel(sprintf("input['%s'] === true",ns("enabled")),
      shiny::actionButton(ns("prepare"),"Load measurement fields"),
      shiny::uiOutput(ns("setup")),shiny::uiOutput(ns("editor")),shiny::uiOutput(ns("save_control")),
      shiny::uiOutput(ns("notice"))))
}

unit_information_server <- function(id,repo,current_context,check_context=function()NULL,after_save=function(saved)NULL) {
  shiny::moduleServer(id,function(input,output,session){
    ns<-session$ns
    local<-shiny::reactiveValues(preparation=NULL,items=list(),index=1L,generation=0L,confirmed=list(),baselines=list(),notice=NULL,token=NULL,
      editing_pairings=TRUE,setup_revision=0L,pairing_seed=NULL,pairing_baseline=NULL,pairing_baseline_raw=NULL,applied_pairings=NULL,replacement_fields=list(),retired_measurements=character())
    attempt<-function(fn)tryCatch(fn(),error=function(e){local$notice<-paste("Unit information:",conditionMessage(e));NULL})
    jobs<-workspace_task_controller(repo,session,function(e)local$notice<-paste("Unit information:",conditionMessage(e)))
    shiny::observe({if(jobs$busy()){shiny::invalidateLater(300,session);shiny::isolate(jobs$poll())}})
    task_current<-function(ctx)identical(tryCatch(current_context()$token,error=function(e)NULL),ctx$token)
    prefix<-function(item)paste0("um_",substr(hash_text(paste(local$token,item$id,item$incarnation,if(is.null(item$edit_revision))0L else item$edit_revision)),1,16),"_")
    shiny::observeEvent(current_context()$token,{
      local$preparation<-NULL;local$items<-list();local$index<-1L;local$confirmed<-list();local$baselines<-list();local$notice<-NULL
      local$editing_pairings<-TRUE;local$setup_revision<-local$setup_revision+1L;local$pairing_seed<-NULL
      local$pairing_baseline<-NULL;local$applied_pairings<-NULL;local$replacement_fields<-list()
      local$pairing_baseline_raw<-NULL
      local$retired_measurements<-character()
      local$token<-current_context()$token;local$generation<-local$generation+1L
    },priority=50)
    current_table<-shiny::reactive({
      prep<-local$preparation;if(is.null(prep))return(NULL)
      ts<-Filter(function(t)t$resource_id==current_context()$resource_id&&t$status=="complete",prep$tables)
      found<-Filter(function(t)identical(t$table_id,input$table),ts)
      if(length(found)==1L)found[[1]] else if(length(ts))ts[[1]] else NULL
    })
    shiny::observeEvent(current_table()$table_id,{
      t<-current_table()
      if(length(local$items)&&!identical(local$items[[1]]$table_id,t$table_id)){
        local$items<-list();local$confirmed<-list();local$baselines<-list();local$index<-1L;local$generation<-local$generation+1L
        local$editing_pairings<-TRUE;local$setup_revision<-local$setup_revision+1L;local$pairing_seed<-NULL
        local$pairing_baseline<-NULL;local$applied_pairings<-NULL;local$replacement_fields<-list()
        local$pairing_baseline_raw<-NULL
        local$retired_measurements<-character()
      }
    },priority=45)
    shiny::observeEvent(input$prepare,attempt(function(){
      check_context();ctx<-current_context()
      latest<-utils::tail(list_configurations(repo,ctx$version_id)$config_id,1)
      if(!identical(latest,ctx$config$config_id))stop("Select the latest configuration revision")
      local$notice<-"Loading measurement fields..."
      jobs$start("prepare_units",list(context=ctx),function()task_current(ctx)&&
        identical(ctx$config$config_id,utils::tail(list_configurations(repo,ctx$version_id)$config_id,1)),function(result){
          local$preparation<-result
          local$notice<-"Select measurement fields and start the review. No unit checks have run."
        })
    }))
    output$setup<-shiny::renderUI({
      prep<-local$preparation;if(is.null(prep))return(NULL)
      ts<-Filter(function(t)t$resource_id==current_context()$resource_id&&t$status=="complete",prep$tables)
      if(!length(ts))return(shiny::p(role="alert","No completely readable table. Review reading settings first."))
      choices<-stats::setNames(vapply(ts,`[[`,character(1),"table_id"),vapply(ts,function(t)if(is.null(t$member))"Selected file" else t$member,character(1)))
      shiny::tagList(if(length(ts)>1L)shiny::selectInput(ns("table"),"Measurement table",choices),shiny::uiOutput(ns("field_selection")))
    })
    output$field_selection<-shiny::renderUI({
      t<-current_table();if(is.null(t)||t$status!="complete")return(NULL)
      if(length(local$items)&&!local$editing_pairings)return(shiny::div(class="unit-pairing-summary",
        shiny::p(paste(length(measurement_ids()),"measurement(s) prepared. Review their unit-source associations below.")),
        shiny::actionButton(ns("edit_pairings"),"Edit value / unit pairings")))
      unit_pairing_fields_ui(ns,setup_prefix(),t,setup_defaults(),if(is.null(local$pairing_seed))setup_saved() else local$pairing_seed)
    })
    setup_prefix<-function()paste0("up_",substr(hash_text(paste(local$token,current_table()$table_id,local$setup_revision)),1,14),"_")
    setup_input<-function(key,default=NULL){
      if(key=="values"||startsWith(key,"type_keys")){
        state<-input[[paste0(setup_prefix(),key,"_selection")]]
        if(!is.null(state)){v<-unlist(state$values,use.names=FALSE);return(if(is.null(v))character() else as.character(v))}
      }
      v<-input[[paste0(setup_prefix(),key)]];if(is.null(v))v<-input[[key]];if(is.null(v))default else v
    }
    setup_saved<-function(){
      saved<-unit_source_mappings(current_context()$config,current_table()$table_id)
      seed<-local$pairing_seed;if(is.null(seed))return(saved)
      extras<-lapply(saved,function(m){
        covered<-Filter(function(x)contract_equal(x$scope,m$scope),seed)
        positions<-unique(unlist(lapply(covered,function(x)vapply(x$value_columns,`[[`,numeric(1),"position")),use.names=FALSE))
        m$value_columns<-Filter(function(ref)!ref$position%in%positions,m$value_columns)
        if(length(m$value_columns))m else NULL
      })
      c(seed,Filter(Negate(is.null),extras))
    }
    setup_defaults<-function()unit_pairing_defaults(current_table(),if(is.null(local$pairing_seed))setup_saved() else local$pairing_seed)
    setup_choice<-function(table,pos,hints=NULL){
      seed<-Filter(function(m)pos%in%vapply(m$value_columns,`[[`,numeric(1),"position"),local$pairing_seed)
      unit_pairing_choice(table,pos,if(length(seed))seed else setup_saved(),hints)
    }
    collect_pairing_roles<-function(){
      t<-current_table();if(is.null(t))stop("Load a readable measurement table")
      d<-setup_defaults();hints<-suggest_unit_sources(t)
      legacy<-is.null(input[[paste0(setup_prefix(),"layout")]])&&is.null(input$layout)&&!is.null(input$values)
      layout<-setup_input("layout",if(legacy&&!is.null(input$type_column)&&nzchar(input$type_column))"long" else d$layout)
      value<-if(layout=="long")setup_input("long_value",if(legacy&&!is.null(input$values))input$values else if(length(d$values))as.character(d$values[[1]]) else "") else
        setup_input("values",as.character(d$values))
      values<-suppressWarnings(as.numeric(value[nzchar(value)]))
      type<-if(layout=="long")setup_input("type_column",if(is.null(d$type_position))"" else as.character(d$type_position)) else ""
      tp<-if(nzchar(type))as.numeric(type) else NULL
      pairs<-lapply(values,function(pos){
        if(is.na(pos))return(list(position=pos,kind="unknown",unit_position=NULL))
        choice<-setup_choice(t,pos,hints)
        kind<-setup_input(if(layout=="long")"long_kind" else paste0("wide_kind_",pos),if(legacy)"keep" else choice$kind)
        unit<-setup_input(if(layout=="long")"long_unit" else paste0("wide_unit_",pos),if(is.null(choice$unit_position))"" else as.character(choice$unit_position))
        list(position=pos,kind=kind,unit_position=if(kind=="column"&&length(unit)&&nzchar(unit))as.numeric(unit) else NULL)
      })
      types<-setup_input("types",d$types)
      if(!legacy&&!is.null(tp)&&!is.na(tp)&&tp>=0&&tp<ncol(t$data)){
        available<-unique(t$data[[tp+1L]])
        defaults<-if(identical(as.numeric(tp),as.numeric(d$type_position)))as.character(match(d$types,available)) else character()
        defaults<-defaults[!is.na(defaults)]
        keys<-setup_input(paste0("type_keys_",tp),defaults)
        types<-if(length(keys))available[as.numeric(keys)] else available
      }
      list(layout=layout,values=values,type_position=tp,types=types,pairs=pairs)
    }
    collect_setup<-function(){
      r<-collect_pairing_roles()
      unit_pairing_plan(current_table(),r$layout,r$values,r$type_position,r$types,r$pairs,setup_saved(),local$preparation$tables)
    }
    output$wide_values<-shiny::renderUI({
      t<-current_table();if(is.null(t))return(NULL)
      d<-setup_defaults();choices<-unit_column_choices(t$schema)
      if(!isTRUE(setup_input("show_all",FALSE))){
        names_normal<-gsub("[^[:alnum:]]","",tolower(unlist(t$schema$headers)))
        excluded<-unique(c(suggest_unit_sources(t)$unit_columns,which(names_normal%in%c("measurementtype","organismquantitytype","type","code","unitcode"))-1L))
        choices<-choices[!as.numeric(choices)%in%setdiff(excluded,d$values)]
      }
      shiny::selectizeInput(ns(paste0(setup_prefix(),"values")),"Measurement value fields",choices,
        selected=shiny::isolate(setup_input("values",as.character(d$values))),multiple=TRUE,
        options=unit_pairing_selectize_options(ns(paste0(setup_prefix(),"values"))))
    })
    output$pairing_rows<-shiny::renderUI({
      t<-current_table();if(is.null(t))return(NULL)
      d<-setup_defaults();values<-as.numeric(setup_input("values",as.character(d$values)));hints<-suggest_unit_sources(t)
      if(!length(values))return(shiny::p("Select value fields to configure their unit sources."))
      shiny::div(class="unit-pairing-table",shiny::tags$table(class="table",
        shiny::tags$thead(shiny::tags$tr(lapply(c("Measurement value field","Where is its unit recorded?","Unit column"),shiny::tags$th))),
        shiny::tags$tbody(lapply(values,function(pos){
          choice<-setup_choice(t,pos,hints);p<-setup_prefix();kind_id<-paste0(p,"wide_kind_",pos);unit_id<-paste0(p,"wide_unit_",pos)
          shiny::tags$tr(shiny::tags$th(paste0("[",pos+1L,"] ",t$schema$headers[[pos+1L]])),
            shiny::tags$td(shiny::selectInput(ns(kind_id),NULL,choice$choices,selected=shiny::isolate(setup_input(paste0("wide_kind_",pos),choice$kind)))),
            shiny::tags$td(shiny::conditionalPanel(sprintf("input['%s'] === 'column'",ns(kind_id)),
              shiny::selectInput(ns(unit_id),NULL,c("Select a unit column"="",unit_column_choices(t$schema)),
                selected=shiny::isolate(setup_input(paste0("wide_unit_",pos),if(is.null(choice$unit_position))"" else as.character(choice$unit_position)))))))
        }))))
    })
    output$type_selection<-shiny::renderUI({
      t<-current_table();d<-if(is.null(t))NULL else setup_defaults()
      p<-setup_input("type_column",if(is.null(d$type_position))"" else as.character(d$type_position))
      if(is.null(t)||is.null(p)||!nzchar(p))return(NULL)
      position<-as.numeric(p);column_contract(t$schema,position)
      types<-unique(t$data[[position+1L]])
      selected<-if(identical(as.numeric(position),as.numeric(d$type_position)))as.character(match(d$types,types)) else character()
      selected<-selected[!is.na(selected)]
      labels<-ifelse(nzchar(types),types,"(blank measurement type)")
      key<-paste0("type_keys_",position)
      shiny::selectizeInput(ns(paste0(setup_prefix(),key)),"Measurement types to review (empty selects all)",
        stats::setNames(as.character(seq_along(types)),labels),
        selected=shiny::isolate(setup_input(key,selected)),multiple=TRUE,
        options=unit_pairing_selectize_options(ns(paste0(setup_prefix(),key))))
    })
    output$pairing_preview<-shiny::renderTable({tryCatch(collect_setup()$preview,error=function(e)data.frame(Information=conditionMessage(e)))},rownames=FALSE)
    output$pairing_status<-shiny::renderUI({tryCatch({plan<-collect_setup()
      shiny::p(paste(length(plan$measurements),"measurement(s) will be reviewed. Unit columns are source roles, not measurements."))
    },error=function(e)shiny::p(role="status",conditionMessage(e)))})
    shiny::observeEvent(input$edit_pairings,attempt(function(){
      local$pairing_seed<-lapply(local$items,mapping_for)
      local$setup_revision<-local$setup_revision+1L;local$editing_pairings<-TRUE
      plan<-collect_setup();local$pairing_baseline<-stats::setNames(lapply(plan$measurements,unit_pairing_identity),vapply(plan$measurements,`[[`,character(1),"id"))
      local$pairing_baseline_raw<-collect_pairing_roles()
    }))
    shiny::observe({
      if(!local$editing_pairings||!length(local$items)||is.null(local$pairing_baseline_raw))return()
      raw<-tryCatch(collect_pairing_roles(),error=function(e)NULL);base<-local$pairing_baseline_raw
      changed<-vapply(local$items,function(item){
        pos<-item$positions[[1]]
        pair<-function(r)Filter(function(p)identical(p$position,pos),r$pairs)
        different<-is.null(raw)||!identical(base$layout,raw$layout)||!identical(base$type_position,raw$type_position)||
          !pos%in%raw$values||!contract_equal(pair(base),pair(raw))||
          (!is.null(item$scope$type_value)&&!item$scope$type_value%in%raw$types)
        if(different)item$measurement_id else ""
      },character(1));changed<-unique(changed[nzchar(changed)])
      if(length(changed)){
        confirmed<-shiny::isolate(local$confirmed)
        for(item in shiny::isolate(local$items))if(item$measurement_id%in%changed)confirmed[[item$id]]<-NULL
        if(!identical(confirmed,shiny::isolate(local$confirmed)))local$confirmed<-confirmed
        retired<-unique(c(shiny::isolate(local$retired_measurements),changed))
        if(!identical(retired,shiny::isolate(local$retired_measurements)))local$retired_measurements<-retired
      }
    },priority=35)
    make_item<-function(t,positions,scope,label,id,saved=NULL){
      hints<-suggest_unit_sources(t)
      header<-Filter(function(h)h$position==positions[[1]],hints$headers)
      source<-if(length(header))list(kind="header",expression=header[[1]]$expression) else
        if(length(hints$unit_columns)==1L&&!hints$unit_columns%in%positions)list(kind="column",position=hints$unit_columns[[1]]) else
        if(length(hints$metadata)==1L)list(kind="metadata",expression=hints$metadata[[1]]$expression,reference=hints$metadata[[1]]$reference) else list(kind="unknown")
      list(id=id,mapping_id=if(is.null(saved))id else if(length(saved$value_columns)>1L)paste0(saved$mapping_id,"-field-",positions[[1]]) else saved$mapping_id,
        incarnation=local$setup_revision,
        origin_mapping_id=if(is.null(saved))NULL else saved$mapping_id,
        measurement_id=id,label=label,table_id=t$table_id,positions=positions,scope=scope,source=if(is.null(saved))source else saved$source,
        saved=saved,drafts=list(),confirmed=FALSE)
    }
    install_review_observer<-function(item){
      key<-item$id
      shiny::observe({
        local$generation
        live<-Filter(function(x)identical(x$id,key),shiny::isolate(local$items));if(!length(live))return()
        raw<-collect_item(live[[1]])
        signature<-hash_text(json_text(raw))
        confirmed<-shiny::isolate(local$confirmed[[key]])
        if(!is.null(confirmed)&&!identical(confirmed,signature)){
          all<-shiny::isolate(local$confirmed);all[[key]]<-NULL;local$confirmed<-all
        }
      },priority=30)
    }
    shiny::observeEvent(input$start,attempt(function(){
      t<-current_table();if(is.null(t)||t$status!="complete")stop("Load a readable measurement table")
      plan<-collect_setup()
      saved<-unit_source_mappings(current_context()$config,t$table_id)
      old<-local$items;old_confirmed<-local$confirmed;baselines<-local$baselines;items<-list()
      signatures<-stats::setNames(lapply(plan$measurements,unit_pairing_identity),vapply(plan$measurements,`[[`,character(1),"id"))
      for(spec in plan$measurements){
        pos<-spec$position;id<-spec$id
        previous<-Filter(function(x)identical(x$measurement_id,id),old)
        if(length(previous)){
          pairing_changed<-!spec$preserve&&!identical(local$applied_pairings[[id]],signatures[[id]])
          for(j in seq_along(previous)){
            item<-previous[[j]]
            if(j==1L&&pairing_changed){
              raw<-collect_item(item)
              if(!contract_equal(raw$source,spec$source)){
                item$source<-spec$source;item$scope<-raw$scope;item$positions<-unlist(raw$positions)
                item$edit_revision<-if(is.null(item$edit_revision))1L else item$edit_revision+1L
                item$saved<-NULL;old_confirmed[[item$id]]<-NULL
                local$retired_measurements<-unique(c(local$retired_measurements,id))
              }
            }
            item$layout<-plan$layout;items[[length(items)+1L]]<-item
          }
          next
        }
        matches<-Filter(function(m)pos%in%vapply(m$value_columns,`[[`,numeric(1),"position")&&unit_pairing_same_group(m$scope,spec$scope),saved)
        if(length(matches))for(j in seq_along(matches)){
          m<-matches[[j]]
          item<-make_item(t,pos,m$scope,spec$label,
            if(j==1L)id else paste0(id,"-declaration-",j),m)
          item$measurement_id<-id
          if(j==1L&&!spec$preserve&&!contract_equal(unit_vocabulary_source(m),spec$source)){
            item$source<-spec$source;item$saved<-NULL
          }
          if(!is.null(item$saved)&&(!unit_mapping_matches(t,m)||identical(m$confirmation$state,"stale")))item$saved$confirmation$state<-"stale"
          item$layout<-plan$layout
          items[[length(items)+1L]]<-item
        }else {
          item<-make_item(t,pos,spec$scope,spec$label,id);item$source<-spec$source;item$layout<-plan$layout
          items[[length(items)+1L]]<-item
        }
      }
      # Scope/layout changes retire incompatible associations only for selected
      # fields; untouched fields in a shared saved declaration are split on Save.
      replacements<-list()
      assigned_units<-unique(unlist(lapply(plan$measurements,function(m)if(m$source$kind=="column")m$source$position else NULL),use.names=FALSE))
      for(m in saved){
        conflict<-!identical(as.numeric(m$scope$type_position),as.numeric(plan$type_position))
        fields<-vapply(m$value_columns,`[[`,numeric(1),"position")
        ps<-unique(c(if(conflict)intersect(plan$values,fields),intersect(assigned_units,fields)))
        if(length(ps)){
          key<-hash_text(json_text(list(m$table$table_id,m$mapping_id)))
          replacements[[key]]<-list(table_id=m$table$table_id,mapping_id=m$mapping_id,positions=ps)
        }
      }
      local$replacement_fields<-replacements
      local$items<-items;local$index<-1L;local$generation<-local$generation+1L
      for(item in items)install_review_observer(item)
      confirmed<-list()
      old_ids<-vapply(old,`[[`,character(1),"id")
      for(item in items){
        if(item$id%in%old_ids){if(!is.null(old_confirmed[[item$id]]))confirmed[[item$id]]<-old_confirmed[[item$id]]}
        else{
          baselines[[item$id]]<-hash_text(json_text(collect_item(item)))
          if(!item$measurement_id%in%local$retired_measurements&&!is.null(item$saved)&&identical(item$saved$confirmation$state,"confirmed"))confirmed[[item$id]]<-baselines[[item$id]]
        }
      }
      local$baselines<-baselines
      local$confirmed<-confirmed
      local$applied_pairings<-signatures;local$pairing_baseline<-signatures;local$editing_pairings<-FALSE
      local$pairing_baseline_raw<-collect_pairing_roles()
      local$notice<-"Review each measurement. Navigation preserves drafts and does not confirm them."
    }))
    input_value<-function(id,default){v<-input[[id]];if(is.null(v))default else v}
    linked_prefix<-function(item,kind,table_id)paste0(prefix(item),kind,"_linked_",substr(hash_text(table_id),1,12),"_")
    source_defaults<-function(item,kind){
      t<-find_prepared_table(local$preparation,item$table_id)
      if(identical(item$source$kind,kind))return(item$source)
      hints<-suggest_unit_sources(t)
      head<-Filter(function(h)h$position==item$positions[[1]],hints$headers)
      switch(kind,header=list(kind=kind,expression=if(length(head))head[[1]]$expression else ""),
        column=list(kind=kind,position=if(length(hints$unit_columns)==1L)hints$unit_columns[[1]] else NULL),
        metadata=if(length(hints$metadata)==1L)list(kind=kind,expression=hints$metadata[[1]]$expression,reference=hints$metadata[[1]]$reference) else list(kind=kind,expression="",reference=""),value=list(kind=kind),
        lookup=list(kind=kind),manual=list(kind=kind,expression="",reference=""),
        dimensionless=list(kind=kind,reference=""),unknown=list(kind=kind,reference=""))
    }
    collect_item<-function(item){
      p<-prefix(item);kind<-input_value(paste0(p,"kind"),item$source$kind);d<-source_defaults(item,kind)
      get<-function(name,default=NULL)input_value(paste0(p,kind,"_",name),default)
      position<-function(name,default=NULL){v<-get(name,if(is.null(default))"" else as.character(default));if(!nzchar(v))NULL else as.numeric(v)}
      s<-list(kind=kind)
      if(kind%in%c("header","manual","metadata"))s$expression<-get("expression",if(is.null(d$expression))"" else d$expression)
      if(kind%in%c("manual","metadata","dimensionless","unknown"))s$reference<-get("reference",if(is.null(d$reference))"" else d$reference)
      if(kind=="metadata"){
        rid<-get("resource_id",if(is.null(d$resource_id))"" else d$resource_id)
        if(nzchar(rid)){
          s$resource_id<-rid;s$locator<-get("locator",if(is.null(d$locator))"" else d$locator)
          s$excerpt<-get("excerpt",if(is.null(d$excerpt))"" else d$excerpt)
        }
      }
      if(kind%in%c("column","lookup"))s$position<-position("position",d$position)
      if(kind%in%c("metadata","lookup")){
        linked<-get("table_id",if(is.null(d$table_id))"" else d$table_id)
        if(nzchar(linked)){
          lp<-linked_prefix(item,kind,linked);same<-identical(linked,d$table_id)
          linked_position<-function(key){v<-input_value(paste0(lp,key),if(same&&!is.null(d[[key]]))as.character(d[[key]]) else "");if(!nzchar(v))NULL else as.numeric(v)}
          s$table_id<-linked;s$unit_position<-linked_position("unit_position")
          if(kind=="lookup")s$key_position<-linked_position("key_position") else s$row<-as.numeric(input_value(paste0(lp,"row"),if(same&&!is.null(d$row))d$row else 1))
        }
      }
      scope<-item$scope
      if(isTRUE(input_value(paste0(p,"limit_rows"),!is.null(scope$rows)))){
        t<-find_prepared_table(local$preparation,item$table_id)
        scope$rows<-as.list(c(input_value(paste0(p,"first_row"),if(is.null(scope$rows))1 else scope$rows[[1]]),
          input_value(paste0(p,"last_row"),if(is.null(scope$rows))max(1,nrow(t$data)) else scope$rows[[2]])))
      }else scope$rows<-NULL
      shared<-as.numeric(input_value(paste0(p,"shared"),character()))
      list(source=s,scope=scope,positions=as.list(sort(unique(c(item$positions,shared)))))
    }
    measurement_ids<-shiny::reactive(unique(vapply(local$items,`[[`,character(1),"measurement_id")))
    validate_current_roles<-function(){
      roles<-lapply(local$items,function(item){r<-collect_item(item);r$table_id<-item$table_id;r})
      unit_pairing_validate_roles(roles)
    }
    reviewed_count<-shiny::reactive({
      sum(vapply(measurement_ids(),function(id){
        declarations<-Filter(function(item)identical(item$measurement_id,id),local$items)
        all(vapply(declarations,function(item){h<-local$confirmed[[item$id]]
          !is.null(h)&&identical(h,hash_text(json_text(collect_item(item))))},logical(1)))
      },logical(1)))
    })
    current_item<-function(){if(!length(local$items))return(NULL);local$items[[local$index]]}
    output$editor<-shiny::renderUI({
      local$generation;index<-local$index;items<-shiny::isolate(local$items)
      if(!length(items)||local$editing_pairings)return(NULL)
      item<-items[[index]];p<-prefix(item);t<-shiny::isolate(find_prepared_table(local$preparation,item$table_id))
      ids<-unique(vapply(items,`[[`,character(1),"measurement_id"));measure_index<-match(item$measurement_id,ids)
      declarations<-Filter(function(x)identical(x$measurement_id,item$measurement_id),items)
      other_tables<-shiny::isolate(Filter(function(x)x$status=="complete",local$preparation$tables))
      table_choices<-c("Referenced text / no linked table"="",stats::setNames(vapply(other_tables,`[[`,character(1),"table_id"),
        vapply(other_tables,function(x){r<-Filter(function(r)identical(r$resource_id,x$resource_id),shiny::isolate(local$preparation$resources))
          paste(if(length(r))r[[1]]$original_name else "Registered table",if(is.null(x$member))"" else paste("/",x$member))},character(1))))
      fields<-lapply(unname(unit_source_kinds()),function(kind){
        d<-shiny::isolate(source_defaults(item,kind));id<-paste0(p,kind,"_")
        text<-function(key,label,default="")shiny::textInput(ns(paste0(id,key)),label,
          value=shiny::isolate(input_value(paste0(id,key),if(is.null(d[[key]]))default else d[[key]])))
        column<-function(key,label)shiny::selectInput(ns(paste0(id,key)),label,c("Select a column"="",unit_column_choices(t$schema)),
          selected=shiny::isolate(input_value(paste0(id,key),if(is.null(d[[key]]))"" else as.character(d[[key]]))))
        shiny::conditionalPanel(sprintf("input['%s'] === '%s'",ns(paste0(p,"kind")),kind),
          if(kind%in%c("header","metadata","manual"))text("expression",if(kind=="header")"Unit expression exactly as recorded in the header" else "Declared unit expression"),
          if(kind%in%c("column","lookup"))column("position",if(kind=="column")"Unit column" else "Unit-code column"),
          if(kind=="metadata")shiny::tags$details(shiny::tags$summary("Registered source excerpt (optional)"),
            shiny::selectInput(ns(paste0(id,"resource_id")),"Registered evidence file",c("No registered excerpt"="",stats::setNames(
              vapply(shiny::isolate(local$preparation$resources),`[[`,character(1),"resource_id"),
              vapply(shiny::isolate(local$preparation$resources),`[[`,character(1),"original_name"))),
              selected=shiny::isolate(input_value(paste0(id,"resource_id"),if(is.null(d$resource_id))"" else d$resource_id))),
            text("locator","Section, page or other locator"),text("excerpt","Original supporting excerpt")),
          if(kind%in%c("metadata","lookup"))shiny::tagList(
            shiny::selectInput(ns(paste0(id,"table_id")),if(kind=="lookup")"Registered dictionary table" else "Registered metadata table (optional)",table_choices,
              selected=shiny::isolate(input_value(paste0(id,"table_id"),if(is.null(d$table_id))"" else d$table_id))),
            shiny::uiOutput(ns(paste0(id,"linked_fields")))),
          if(kind=="value")shiny::p(class="field-help","Propose numeric-expression and unit separation for each cell; original cells and qualifiers are preserved."))
      })
      shiny::div(class="unit-review-box",
        shiny::uiOutput(ns("review_progress")),
        shiny::div(class="unit-review-heading",shiny::div(shiny::p(class="field-help",paste("Value field \u00b7 column",paste(item$positions+1,collapse=", "))),shiny::h3(item$label)),shiny::uiOutput(ns("review_status"))),
        if(length(declarations)>1L)shiny::selectInput(ns("active_declaration"),"Unit-source declaration",stats::setNames(vapply(declarations,`[[`,character(1),"id"),
          paste("Declaration",seq_along(declarations),"\u00b7",vapply(declarations,function(x)x$source$kind,character(1)))),selected=item$id),
        shiny::selectInput(ns(paste0(p,"kind")),"Where is its unit recorded?",unit_source_kinds(),selected=shiny::isolate(input_value(paste0(p,"kind"),item$source$kind))),
        fields,shiny::uiOutput(ns("source_evidence")),shiny::uiOutput(ns("source_discrepancies")),
        shiny::h4("Association preview"),shiny::tableOutput(ns("association_preview")),shiny::p(class="field-help","First 5 applicable data rows \u00b7 this preview does not establish full-table coverage."),
        shiny::tags$details(shiny::tags$summary("Additional declarations and scope"),
          shiny::uiOutput(ns("scope_summary")),
          shiny::selectizeInput(ns(paste0(p,"shared")),"Additional value fields sharing this declaration",unit_column_choices(t$schema),
            selected=shiny::isolate(input_value(paste0(p,"shared"),character())),multiple=TRUE),
          shiny::checkboxInput(ns(paste0(p,"limit_rows")),"Limit this declaration to a data-row range",value=shiny::isolate(input_value(paste0(p,"limit_rows"),!is.null(item$scope$rows)))),
          shiny::conditionalPanel(sprintf("input['%s'] === true",ns(paste0(p,"limit_rows"))),
            shiny::div(class="parser-grid",shiny::numericInput(ns(paste0(p,"first_row")),"First data row",value=shiny::isolate(input_value(paste0(p,"first_row"),if(is.null(item$scope$rows))1 else item$scope$rows[[1]])),min=1,step=1),
              shiny::numericInput(ns(paste0(p,"last_row")),"Last data row",value=shiny::isolate(input_value(paste0(p,"last_row"),if(is.null(item$scope$rows))max(1,nrow(t$data)) else item$scope$rows[[2]])),min=1,step=1))),
          shiny::uiOutput(ns("other_declarations")),
          shiny::actionButton(ns("add_declaration"),"Add another unit-source declaration")),
        shiny::div(class="unit-review-actions",shiny::actionButton(ns("confirm"),"Confirm association",class="btn-primary")),
        shiny::div(class="unit-review-navigation",shiny::actionButton(ns("previous_measure"),"Previous",icon=shiny::icon("arrow-left"),disabled=if(measure_index==1L)"disabled" else NULL),
          shiny::span(paste("Measurement",measure_index,"of",length(ids))),
          shiny::actionButton(ns("next_measure"),"Next",icon=shiny::icon("arrow-right"),disabled=if(measure_index==length(ids))"disabled" else NULL)))
    })
    # Linked-table columns use the linked schema, never the measurement schema.
    shiny::observeEvent(local$generation,{
      for(item in local$items)for(kind in c("metadata","lookup"))local({
        it<-item;k<-kind;id<-paste0(prefix(it),k,"_")
        output[[paste0(id,"linked_fields")]]<-shiny::renderUI({
          d<-source_defaults(it,k);tid<-input_value(paste0(id,"table_id"),if(is.null(d$table_id))"" else d$table_id)
          linked<-find_prepared_table(local$preparation,tid);if(is.null(linked))return(NULL)
          lp<-linked_prefix(it,k,tid);same<-identical(tid,d$table_id)
          selected<-function(key)shiny::isolate(input_value(paste0(lp,key),if(!same||is.null(d[[key]]))"" else as.character(d[[key]])))
          shiny::tagList(if(k=="lookup")shiny::selectInput(ns(paste0(lp,"key_position")),"Dictionary code column",c("Select a column"="",unit_column_choices(linked$schema)),selected=selected("key_position")),
            shiny::selectInput(ns(paste0(lp,"unit_position")),"Unit-expression column",c("Select a column"="",unit_column_choices(linked$schema)),selected=selected("unit_position")),
            if(k=="metadata")shiny::numericInput(ns(paste0(lp,"row")),"Metadata data-row number",value=shiny::isolate(input_value(paste0(lp,"row"),if(!same||is.null(d$row))1 else d$row)),min=1,step=1))
        })
      })
    },ignoreInit=FALSE)
    mapping_for<-function(item,confirmed=FALSE){
      t<-find_prepared_table(local$preparation,item$table_id);raw<-collect_item(item)
      unchanged<-!is.null(item$saved)&&identical(local$baselines[[item$id]],hash_text(json_text(raw)))
      m<-new_unit_source_mapping(t,unlist(raw$positions),raw$source,raw$scope,
        evidence=if(unchanged)item$saved$evidence else "Unit-source association reviewed in the measurement navigator",
        confirmation=if(unchanged&&confirmed&&item$saved$confirmation$state=="confirmed")item$saved$confirmation else
          list(state=if(confirmed)"confirmed" else "suggested",actor_id=workspace_actor(input),
          evidence=if(confirmed)"Source and scope explicitly reviewed" else "Unconfirmed draft"),mapping_id=item$mapping_id)
      if(unchanged)m$vocabulary_review<-project_unit_custom_annotations(t,item$saved,m,local$preparation$tables)
      m$setup_layout<-if(is.null(item$layout))"wide" else item$layout
      m
    }
    source_discrepancies_for<-function(item){
      active<-unlist(collect_item(item)$positions)
      related<-Filter(function(x)identical(x$table_id,item$table_id)&&length(intersect(unlist(collect_item(x)$positions),active)),local$items)
      unit_source_discrepancies(find_prepared_table(local$preparation,item$table_id),lapply(related,mapping_for),local$preparation$tables)
    }
    output$source_discrepancies<-shiny::renderUI({
      item<-current_item();if(is.null(item))return(NULL)
      tryCatch({d<-source_discrepancies_for(item)
        if(d$count)shiny::p(role="status",paste(length(d$rows),"data row(s) have differing source declarations. Data rows:",
          paste(utils::head(d$rows,20L),collapse=", "),". No source was selected automatically."))
      },error=function(e)NULL)
    })
    output$source_evidence<-shiny::renderUI({
      item<-current_item();if(is.null(item))return(NULL)
      raw<-collect_item(item);t<-find_prepared_table(local$preparation,item$table_id)
      s<-raw$source
      text<-switch(s$kind,header=paste("Original header:",t$schema$headers[[item$positions[[1]]+1]]),
        column=if(is.null(s$position))"Select the column containing units for the same source rows." else paste("Unit source:",t$schema$headers[[s$position+1]],"\u00b7 blanks remain missing"),
        value="Original cells are retained; ambiguous separations require review.",
        metadata=paste("Metadata declaration:",s$reference),lookup="Exact dictionary-code lookup; duplicate keys remain ambiguous.",
        manual=paste("User-supplied declaration:",s$reference),unknown="No unit inferred. This measurement remains unresolved.",
        dimensionless="Explicit dimensionless declaration; distinct from a missing unit.")
      shiny::div(class="unit-source-evidence",shiny::strong("Source evidence"),shiny::p(text))
    })
    output$association_preview<-shiny::renderTable({
      item<-current_item();if(is.null(item))return(NULL)
      tryCatch({t<-find_prepared_table(local$preparation,item$table_id);m<-mapping_for(item)
        rows<-utils::head(unit_scope_rows(t,m),5)
        active_positions<-unlist(collect_item(item)$positions)
        related<-Filter(function(x)identical(x$table_id,item$table_id)&&length(intersect(unlist(collect_item(x)$positions),active_positions)),local$items)
        maps<-lapply(related,function(x)mapping_for(x))
        resolved<-resolve_unit_sources(t,maps,local$preparation$tables,row_selection=rows)
        keep<-resolved$records$value_position%in%active_positions
        result<-resolved$records[keep,,drop=FALSE]
        locations<-vapply(resolved$evidence[keep],function(facts)paste(vapply(facts,function(f)paste(f$kind,
          if(!is.null(f$unit_column))paste0("[",f$unit_column$position+1,"] ",f$unit_column$original_header) else if(!is.null(f$reference))f$reference else "",
          "\u2192",if(nzchar(f$unit_expression))f$unit_expression else f$status),character(1)),collapse="; "),character(1))
        data.frame(`Data row`=result$row_number,`Value field`=result$original_header,`Original value`=result$original_value,
          `Unit expression`=result$unit_expression,Status=result$status,`Source evidence`=locations,check.names=FALSE)
      },error=function(e)data.frame(Information=conditionMessage(e)))
    },rownames=FALSE)
    output$scope_summary<-shiny::renderUI({
      item<-current_item();if(is.null(item))return(NULL)
      raw<-collect_item(item)
      shiny::p(paste("Scope:",if(is.null(raw$scope$rows))"all data rows" else paste("data rows",paste(unlist(raw$scope$rows),collapse="\u2013")),
        if(!is.null(raw$scope$type_position))paste("\u00b7 exact measurement type:",raw$scope$type_value) else "",
        "\u00b7 value columns",paste(unlist(raw$positions)+1,collapse=", ")))
    })
    output$review_progress<-shiny::renderUI({
      n<-length(measurement_ids());done<-reviewed_count()
      shiny::tagList(shiny::div(class="unit-review-heading",shiny::strong("Review progress"),shiny::span(paste(done,"of",n,"reviewed"),`aria-live`="polite")),
        shiny::div(class="unit-review-track",role="progressbar",`aria-label`="Reviewed measurements",`aria-valuemin`=0,`aria-valuemax`=n,`aria-valuenow`=done,
          shiny::div(class="unit-review-fill",style=paste0("width:",if(n)100*done/n else 0,"%"))))
    })
    output$review_status<-shiny::renderUI({
      item<-current_item();if(is.null(item))return(NULL)
      confirmed<-local$confirmed[[item$id]]
      shiny::span(class="pill",if(is.null(confirmed))"Needs review" else if(collect_item(item)$source$kind=="unknown")"Reviewed \u00b7 unit unresolved" else "Reviewed \u00b7 unsaved")
    })
    output$other_declarations<-shiny::renderUI({
      item<-current_item();if(is.null(item))return(NULL)
      others<-Filter(function(x)x$id!=item$id&&identical(x$table_id,item$table_id)&&length(intersect(x$positions,item$positions)),local$items)
      if(!length(others))return(shiny::p("No additional declaration for this measurement."))
      shiny::tagList(lapply(others,function(x){s<-collect_item(x)$source;shiny::p(paste(x$label,"\u00b7",s$kind,if(is.null(s$expression))"" else s$expression))}),
        shiny::p("All declarations are retained. Different overlapping expressions require review; no source is chosen automatically."))
    })
    navigate<-function(delta){
      if(!length(local$items))return()
      ids<-measurement_ids();position<-match(current_item()$measurement_id,ids)
      target<-ids[[max(1L,min(length(ids),position+delta))]]
      local$index<-which(vapply(local$items,function(x)identical(x$measurement_id,target),logical(1)))[[1]]
    }
    shiny::observeEvent(input$active_declaration,{
      item<-current_item();if(is.null(item))return()
      matches<-which(vapply(local$items,function(x)identical(x$id,input$active_declaration)&&identical(x$measurement_id,item$measurement_id),logical(1)))
      if(length(matches)==1L&&matches!=local$index)local$index<-matches
    })
    shiny::observeEvent(input$previous_measure,navigate(-1L))
    shiny::observeEvent(input$next_measure,navigate(1L))
    shiny::observeEvent(input$confirm,attempt(function(){
      if(local$editing_pairings)stop("Apply the value / unit pairings with Start / update measurement review first")
      validate_current_roles()
      item<-current_item();if(is.null(item))stop("Select measurement fields first")
      m<-mapping_for(item,TRUE);t<-find_prepared_table(local$preparation,item$table_id)
      resolve_unit_sources(t,list(m),local$preparation$tables,row_selection=utils::head(unit_scope_rows(t,m),5))
      confirmed<-local$confirmed;confirmed[[item$id]]<-hash_text(json_text(collect_item(item)));local$confirmed<-confirmed
      local$notice<-if(m$source$kind=="unknown")"Reviewed as unknown; the unit remains unresolved." else "Association reviewed. Save unit information to retain this decision."
    }))
    shiny::observeEvent(input$add_declaration,attempt(function(){
      item<-current_item();if(is.null(item))return()
      item$id<-paste0(item$id,"-additional-",length(local$items)+1L);item$source<-list(kind="unknown");item$saved<-NULL
      item$mapping_id<-item$id;item$origin_mapping_id<-NULL
      local$items<-append(local$items,list(item),after=local$index);local$index<-local$index+1L
      local$generation<-local$generation+1L;install_review_observer(item)
    }))
    output$save_control<-shiny::renderUI({if(length(local$items)&&!local$editing_pairings)shiny::div(class="action-row",shiny::actionButton(ns("save"),"Save unit information",class="btn-primary"),
      shiny::p(class="field-help","Drafts may be saved before every measurement is reviewed. Review completion does not certify unit consistency."))})
    shiny::observeEvent(input$save,attempt(function(){
      check_context();ctx<-current_context()
      if(is.null(local$preparation)||!identical(local$token,ctx$token)||!identical(local$preparation$config_id,ctx$config$config_id))stop("Unit information context changed; load fields again")
      if(!length(local$items))stop("Select measurements first")
      if(local$editing_pairings)stop("Apply the value / unit pairings with Start / update measurement review before saving")
      validate_current_roles()
      mappings<-lapply(local$items,function(item){h<-local$confirmed[[item$id]]
        m<-mapping_for(item,!is.null(h)&&identical(h,hash_text(json_text(collect_item(item)))))
        m})
      replaced<-unique(c(unlist(lapply(local$items,`[[`,"origin_mapping_id"),use.names=FALSE),
        vapply(local$replacement_fields,`[[`,character(1),"mapping_id")))
      # Split shared saved declarations only for reviewed fields; keep their
      # untouched positional scope and original confirmation provenance.
      target_tables<-unique(vapply(local$items,`[[`,character(1),"table_id"))
      for(old in unit_source_mappings(ctx$config))if(old$mapping_id%in%replaced&&old$table$table_id%in%target_tables){
        reviewed<-Filter(function(item)identical(item$origin_mapping_id,old$mapping_id)&&identical(item$table_id,old$table$table_id),local$items)
        explicit<-Filter(function(x)identical(x$mapping_id,old$mapping_id)&&identical(x$table_id,old$table$table_id),local$replacement_fields)
        ps<-unique(c(unlist(lapply(reviewed,`[[`,"positions"),use.names=FALSE),unlist(lapply(explicit,`[[`,"positions"),use.names=FALSE)))
        rest<-Filter(function(ref)!ref$position%in%ps,old$value_columns)
        if(length(rest)){
          original<-old;old$value_columns<-rest
          old$vocabulary_review<-project_unit_custom_annotations(find_prepared_table(local$preparation,old$table$table_id),original,old,local$preparation$tables)
          mappings[[length(mappings)+1L]]<-old
        }
      }
      local$notice<-"Saving unit information..."
      jobs$start("save_units",list(context=ctx,actor=workspace_actor(input),mappings=mappings,replaced=replaced),
        function()task_current(ctx),function(saved){
          after_save(saved);local$notice<-"Unit-source associations saved. QUDT comparison will run when you click Run checks; see Results afterwards. The original dataset is unchanged."
        },mutating=TRUE)
    }))
    output$notice<-shiny::renderUI({if(!is.null(local$notice))shiny::p(role="status",`aria-live`="polite",local$notice)})
    list(local=local,reviewed_count=reviewed_count)
  })
}
