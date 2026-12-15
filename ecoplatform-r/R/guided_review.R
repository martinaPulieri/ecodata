# Review approvals are local draft signatures, never saved scientific results.
guided_review_item <- function(id,family,label,detail,scope,draft,automatic=FALSE,confirm=NULL) {
  value<-tryCatch(list(valid=TRUE,value=draft(),reason=NULL),error=function(e)
    list(valid=FALSE,value=NULL,reason=if(nzchar(conditionMessage(e)))conditionMessage(e) else "Wait for the current form, then review its fields."))
  list(id=id,family=family,label=label,detail=detail,scope=scope,valid=value$valid,
    reason=value$reason,values=value$value,signature=hash_text(json_text(list(id=id,value=value$value,valid=value$valid))),automatic=automatic,confirm=confirm)
}

guided_review_family_label <- function(family) {
  switch(family,dates="Dates format and validity",geography="Coordinates & geography",units="Units of measurement",
    categories="Categorical columns",taxonomy="Scientific name formatting",duplicate_check="Duplicate check",
    linkage="Occurrence–measurement linkage",structure="Text & structure",reading="Reading & relationships",family)
}

guided_review_controller <- function(input,output,session,items,context,available,locked=shiny::reactive(FALSE)) {
  active<-shiny::reactiveVal(NULL);confirmed<-shiny::reactiveVal(list());message<-shiny::reactiveVal(NULL)
  model<-shiny::reactive({
    token<-context();approvals<-confirmed()
    lapply(items(),function(item){
      item$ready<-isTRUE(item$valid)&&(isTRUE(item$automatic)||identical(approvals[[item$id]],list(token=token,signature=item$signature)))
      item$status<-if(item$ready)"Ready" else if(item$valid)"Needs confirmation" else "Needs input"
      item
    })
  })
  ready<-shiny::reactive(!isTRUE(locked())&&isTRUE(available())&&length(model())>0L&&all(vapply(model(),`[[`,logical(1),"ready")))
  selected<-shiny::reactive({found<-Filter(function(x)identical(x$id,active()),model());if(length(found))found[[1]] else NULL})
  shiny::observeEvent(context(),{confirmed(list());active(NULL);message(NULL)},priority=25)
  shiny::observe({
    ms<-model();approvals<-shiny::isolate(confirmed());ids<-vapply(ms,`[[`,character(1),"id")
    keep<-approvals[intersect(names(approvals),ids)]
    for(item in ms)if(!item$ready&&!is.null(keep[[item$id]]))keep[[item$id]]<-NULL
    if(!identical(approvals,keep))confirmed(keep)
  },priority=15)
  shiny::observe({
    ms<-model();ids<-vapply(ms,`[[`,character(1),"id");current<-shiny::isolate(active())
    if(is.null(current)||!current%in%ids){pending<-Filter(function(x)!x$ready,ms);active(if(length(pending))pending[[1]]$id else if(length(ms))ms[[1]]$id else NULL)}
  },priority=10)
  move_next<-function(){
    ms<-model();ids<-vapply(ms,`[[`,character(1),"id");i<-match(active(),ids)
    if(!length(ids)||is.na(i))return()
    for(offset in seq_along(ids)){j<-(i+offset-1L)%%length(ids)+1L;if(!ms[[j]]$ready){active(ids[j]);return()}}
  }
  shiny::observeEvent(input$review_select,{
    p<-input$review_select
    if(is.list(p)&&identical(p$token,context())&&p$id%in%vapply(model(),`[[`,character(1),"id")){active(p$id);message(NULL)}
  })
  shiny::observeEvent(input$review_later,{p<-input$review_later
    if(isTRUE(locked()))return()
    if(is.list(p)&&identical(p$token,context())&&identical(p$id,active())){move_next();message(NULL)}
  })
  shiny::observeEvent(input$review_confirm,{
    if(isTRUE(locked()))return()
    p<-input$review_confirm;item<-selected()
    if(!isTRUE(available())||is.null(item)||!is.list(p)||!identical(p$token,context())||!identical(p$id,item$id)||!identical(p$signature,item$signature)){
      message("This item changed. Review the current fields and confirm again.");return()
    }
    if(!item$valid){message(item$reason);return()}
    if(is.function(item$confirm))item$confirm()
    approvals<-confirmed();approvals[[item$id]]<-list(token=context(),signature=item$signature);confirmed(approvals)
    message(NULL);move_next()
  })
  output$guided_review_nav<-shiny::renderUI({
    if(!isTRUE(available()))return(NULL)
    ms<-model();families<-unique(vapply(ms,`[[`,character(1),"family"))
    shiny::tags$nav(`aria-label`="Information to review",lapply(families,function(family){
      group<-Filter(function(x)x$family==family,ms)
      shiny::tagList(shiny::div(class="guided-group-heading",shiny::span(guided_review_family_label(family)),
        shiny::span(paste(sum(vapply(group,`[[`,logical(1),"ready")),"/",length(group)))),
        lapply(group,function(item){
          click<-paste0("Shiny.setInputValue(",json_text(session$ns("review_select")),",",
            json_text(list(token=context(),id=item$id)),",{priority:'event'});")
          shiny::tags$button(type="button",class=paste("guided-review-item",if(item$ready)"is-ready"),
            onclick=click,`aria-pressed`=if(identical(item$id,active()))"true" else "false",`aria-controls`=session$ns("guided_editor"),
            shiny::span(class="guided-item-icon",`aria-hidden`="true",if(item$ready)"✓" else "○"),
            shiny::span(shiny::strong(item$label),shiny::span(class="guided-item-status",item$status),shiny::span(class="guided-item-source",item$detail)))
        }))
    }))
  })
  output$guided_review_progress<-shiny::renderUI({
    if(!isTRUE(available()))return(NULL)
    ms<-model();count<-sum(vapply(ms,`[[`,logical(1),"ready"));n<-length(ms);remaining<-n-count
    shiny::tagList(shiny::p(class="guided-search-complete","✓ Missing-information search complete"),
      shiny::div(class="guided-progress-label",shiny::strong(if(remaining)paste(remaining,if(remaining==1L)"item needs your input" else "items need your input") else "All information is ready"),
        shiny::span(paste(count,"of",n,"ready"))),
      shiny::div(class="guided-progress-track",role="progressbar",`aria-label`="Information ready for validation",
        `aria-valuemin`=0,`aria-valuemax`=max(1,n),`aria-valuenow`=count,
        shiny::div(class="guided-progress-bar",style=paste0("width:",if(n)100*count/n else 0,"%"))))
  })
  output$guided_review_heading<-shiny::renderUI({
    item<-selected();if(is.null(item)||!isTRUE(available()))return(NULL)
    shiny::tagList(shiny::p(class="guided-editor-family",guided_review_family_label(item$family)),shiny::h3(item$label),
      shiny::p(class="guided-editor-source",item$detail),
      if(!is.null(item$scope$notice))shiny::p(class="field-help",item$scope$notice))
  })
  output$guided_review_actions<-shiny::renderUI({
    item<-selected();if(is.null(item)||!isTRUE(available()))return(NULL)
    if(isTRUE(locked()))return(shiny::p(class="guided-search-complete","Confirmed settings for this run · read-only. Original values remain unchanged."))
    shiny::tagList(if(!is.null(message()))shiny::p(class="alert alert-warning",role="alert",message()),
      if(!item$valid)shiny::p(class="field-help",role="status",item$reason),
      if(isTRUE(item$automatic))shiny::p(class="guided-search-complete","✓ No additional information is required for this check.") else
        shiny::div(class="guided-review-actions",
          validation_bound_button(session$ns,"review_later","Review later →",list(token=context(),id=item$id)),
          validation_bound_button(session$ns,"review_confirm","Confirm & next →",
            list(token=context(),id=item$id,signature=item$signature),disabled=!item$valid)))
  })
  output$guided_review_retained_editor<-shiny::renderUI({
    item<-selected();if(!isTRUE(locked())||is.null(item))return(NULL)
    guided_review_readonly_ui(item$display)
  })
  output$guided_review_retained_note<-shiny::renderUI({
    if(!isTRUE(locked()))return(NULL)
    shiny::p(class="guided-retained-note",role="status",
      "Reviewed information is kept visible for this run. You can browse every item; its settings are read-only.")
  })
  shiny::observe({
    item<-selected();show<-isTRUE(available())&&!is.null(item)
    session$sendCustomMessage("ecodata-guided-review",list(root=session$ns("guided_review"),available=show,
      scope=if(show)item$scope else list(),token=context(),locked=isTRUE(locked())))
  })
  list(model=model,active=active,selected=selected,ready=ready,
    reset=function(){confirmed(list());active(NULL);message(NULL)})
}
