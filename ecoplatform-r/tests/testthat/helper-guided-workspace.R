# Exercise the same prepared, source-bound Run event emitted by app_ui.
prepare_guided_test_run<-function(session,repo,ctx,information,families){
  session$setInputs(form_context=ctx$token,validation_families=families)
  process<-information$local$process
  if(!is.null(process)&&process$is_alive())process$kill()
  information$local$process<-NULL
  request<-prepare_date_information(repo,ctx$version_id,ctx$config$config_id,ctx$workspace_revision,families=families)
  information$local$request<-request;information$local$status<-"ready";session$flushReact()
  if("dates"%in%families){
    ts<-Filter(function(t)t$resource_id==ctx$resource_id,request$preparation$tables)
    for(i in seq_along(ts)){
      saved<-Filter(function(m)identical(m$table$table_id,ts[[i]]$table_id)&&!is.null(m$declared_pattern),ctx$config$validation_spec$date_mappings)
      if(!length(saved)){do.call(session$setInputs,stats::setNames(list("none"),paste0("info_structure_",i)));next}
      mapping<-saved[[1]];columns<-vapply(mapping$columns,function(c)c$position,numeric(1))
      structure<-date_mapping_structure(mapping)
      do.call(session$setInputs,stats::setNames(list(structure),paste0("info_structure_",i)))
      if(structure=="single"){
        do.call(session$setInputs,stats::setNames(list(as.character(columns)),paste0("info_fields_",i)))
        do.call(session$setInputs,stats::setNames(list(mapping$declared_pattern),information$format_id(i,columns[[1]])))
      } else stop("Add an explicit split fixture for this guided UI test")
    }
  }
  list(token=ctx$token,request_id=information$local$request_id)
}

# Explicitly review every prepared item before the source-bound Run event.
confirm_guided_workspace_review<-function(session,review,token){
  ids<-vapply(review$model(),`[[`,character(1),'id')
  for(id in ids){
    session$setInputs(review_select=list(token=token,id=id))
    item<-review$selected()
    if(!isTRUE(item$valid))stop(item$reason)
    if(!isTRUE(item$automatic))session$setInputs(review_confirm=list(token=token,id=item$id,signature=item$signature))
  }
  if(!isTRUE(review$ready()))stop('The prepared review is not ready to run')
}
