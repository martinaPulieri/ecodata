# Session work crosses the process boundary as plain data and a runtime path.
# No live connection, reactive object or callback is sent to the child.
workspace_task_context <- function(repo,ctx,latest=FALSE) {
  assert_workspace_active(repo,ctx$version_id,ctx$workspace_revision)
  cfg<-get_configuration(repo,ctx$config$config_id)
  if(!identical(cfg$version_id,ctx$version_id)||!identical(cfg$context_hash,ctx$config$context_hash))
    stop("Workspace task configuration changed")
  if(latest&&!identical(cfg$config_id,utils::tail(list_configurations(repo,ctx$version_id)$config_id,1)))
    stop("Select the latest configuration revision")
  invisible(cfg)
}

run_workspace_task <- function(repo,kind,request) {
  if(kind=="register")return(register_uploaded_inputs(repo,request$upload,request$title,request$actor))
  ctx<-request$context
  workspace_task_context(repo,ctx,kind%in%c("detect","prepare_units","save_units","save_preview","submit"))
  if(kind=="cleaning_counts"){
    run<-get_validation_run(repo,request$operation_id)
    if(!identical(run$frozen$version_id,ctx$version_id)||!identical(run$frozen$config_id,ctx$config$config_id)||
       !run$status%in%c("completed","completed_with_limitations"))stop("Cleaning Results context changed")
    return(cleaning_result_counts(repo,request$operation_id))
  }
  if(kind=="inspect")return(run_workspace_inspection(repo,ctx$version_id,ctx$config$config_id,request$actor,ctx$workspace_revision))
  if(kind=="save_preview") {
    saved<-do.call(save_configuration,c(list(repo=repo),request$configuration))
    result<-run_workspace_inspection(repo,ctx$version_id,saved$config_id,request$actor,ctx$workspace_revision)
    return(c(result,list(saved=saved)))
  }
  if(kind=="detect") {
    verified<-verify_input(repo,ctx$version_id)
    if(!verified$ok)stop("Input integrity failed before detection")
    resource<-verified$resources[verified$resources$resource_id==ctx$resource_id,,drop=FALSE]
    if(nrow(resource)!=1L)stop("Detection resource context changed")
    detected<-detect_parser(resource$owned_path,resource$original_name,settings=request$settings,manual_fields=request$manual)
    if(!verify_input(repo,ctx$version_id)$ok)stop("Input integrity changed during detection")
    detected$resource_sha256<-resource$sha256;detected$detected_at<-utc_now()
    return(detected)
  }
  if(kind=="prepare_units")return(read_validation_tables(repo,ctx$version_id,ctx$config$config_id,
    expected_workspace_revision=ctx$workspace_revision))
  if(kind=="save_units")return(save_unit_information(repo,ctx$version_id,request$mappings,ctx$config$revision,
    request$actor,replace_mapping_ids=request$replaced))
  if(kind=="submit")return(prepare_workspace_submission(repo,request))
  stop("Unknown workspace task")
}

# The former Run checks observer's persistence sequence, with the same service
# calls and arguments. Only collection of browser inputs stays in the session.
prepare_workspace_submission <- function(repo,request) {
  ctx<-request$context;families<-request$families;actor<-request$actor
  declarations<-request$declarations;geography<-request$geography
  user_duplicates<-request$user_duplicates;unit_draft<-request$unit_draft;category_draft<-request$category_draft
  taxonomy_draft<-if("taxonomy"%in%families)request$taxonomy_draft else NULL
  pending<-list_pending_operations(repo)
  if(any(pending$version_id==ctx$version_id & pending$operation_type=="validation"))stop("A validation run is already queued or running")
  metadata<-geographic_draft_metadata(ctx$config,geography,actor)
  duplicate_cfg<-ctx$config;duplicate_cfg$metadata<-metadata
  metadata<-user_duplicate_draft_metadata(duplicate_cfg,user_duplicates,actor)
  replacement_tables<-request$replacement_tables
  saved_date_tables<-vapply(Filter(function(m)!is.null(m$declared_pattern),ctx$config$validation_spec$date_mappings),
    function(m)m$table$table_id,character(1))
  save_dates<-length(declarations)>0L||any(saved_date_tables%in%replacement_tables)
  if(!save_dates){unit_cfg<-ctx$config;unit_cfg$metadata<-metadata
    metadata<-unit_overview_draft_metadata(repo,unit_cfg,unit_draft,actor)
    category_cfg<-ctx$config;category_cfg$metadata<-metadata
    metadata<-category_draft_metadata(repo,category_cfg,category_draft,actor)
    taxonomy_cfg<-ctx$config;taxonomy_cfg$metadata<-metadata
    metadata<-taxonomy_draft_metadata(repo,taxonomy_cfg,taxonomy_draft,actor)}
  saved<-if(save_dates)save_date_declarations(repo,request$information,declarations,actor,
    replace_table_ids=replacement_tables,geographic_draft=geography,user_duplicate_draft=user_duplicates,
    unit_draft=unit_draft,category_draft=category_draft,taxonomy_draft=taxonomy_draft) else ctx$config
  if(!save_dates&&(length(geography$replace_table_ids)||!is.null(user_duplicates)||!is.null(unit_draft)||!is.null(category_draft)||!is.null(taxonomy_draft)))
    saved<-save_configuration(repo,ctx$version_id,parsers=saved$parsers,metadata=metadata,schema=saved$schema,
      expected_revision=saved$revision,actor_id=actor,expected_workspace_revision=ctx$workspace_revision)
  previous_guard<-repo$workspace_submission_guard
  repo$workspace_submission_guard<-TRUE
  on.exit({repo$workspace_submission_guard<-previous_guard},add=TRUE)
  op<-submit_validation_run(repo,ctx$version_id,saved$config_id,actor,request$submission_id,
    ctx$workspace_revision,families=families,reference_root=request$reference_root)
  list(saved=saved,operation=op)
}

# Keep supervised mutating children alive even if their initiating session ends.
# Reap finished handles on subsequent task polls; process lifetime is app-owned.
workspace_task_processes<-new.env(parent=emptyenv())
reap_workspace_tasks<-function(){
  for(key in ls(workspace_task_processes,all.names=TRUE)){
    child<-get(key,workspace_task_processes)
    if(child$kind!="submit"&&!child$process$is_alive()){
      unlink(c(child$receipt,child$uploads))
      rm(list=key,envir=workspace_task_processes)
    }
  }
}

# Pin uploads before returning to Shiny: its session cleanup may remove the
# temporary filename immediately. Hard links are constant-time on the usual
# same-volume runtime; cross-volume systems require an owning copy here.
pin_workspace_upload<-function(repo,upload){
  if(!is.data.frame(upload)||!nrow(upload)||!all(c("name","size","type","datapath")%in%names(upload)))stop("Select files before registration")
  actual<-file.info(upload$datapath)$size
  if(anyNA(actual)||anyNA(upload$size)||any(actual!=upload$size))stop("Upload size does not match the received file size")
  paths<-character();complete<-FALSE
  on.exit(if(!complete)unlink(paths),add=TRUE)
  for(i in seq_len(nrow(upload))){
    path<-tempfile("upload-pin-",tmpdir=file.path(repo$root,"logs"));paths<-c(paths,path)
    if(!suppressWarnings(file.link(upload$datapath[[i]],path))&&!file.copy(upload$datapath[[i]],path))stop("Cannot retain uploaded file")
  }
  upload$datapath<-paths;complete<-TRUE;upload
}

# Associate by persistent request_id, not just the transient result receipt.
# This also covers a crash between committing a queue entry and publishing it.
track_workspace_validations<-function(repo){
  for(key in ls(workspace_task_processes,all.names=TRUE)){
    child<-get(key,workspace_task_processes)
    if(child$kind!="submit"||!identical(child$root,repo$root))next
    rows<-DBI::dbGetQuery(repo$con,"SELECT operation_id FROM operations WHERE request_id=?",params=list(child$request_id))
    if(nrow(rows)==1L){
      id<-rows$operation_id[[1]];worker_key<-paste(repo$root,id,sep="|")
      if(!exists(worker_key,validation_workers,inherits=FALSE))assign(worker_key,
        list(process=child$process,token=key,root=repo$root,operation_id=id,receipt=child$receipt),validation_workers)
      rm(list=key,envir=workspace_task_processes)
    } else if(!child$process$is_alive()){
      unlink(child$receipt);rm(list=key,envir=workspace_task_processes)
    }
  }
  reap_workspace_tasks()
}

execute_workspace_task<-function(root,kind,request,receipt,token){
  on.exit(if(length(request$staged_uploads))unlink(request$staged_uploads),add=TRUE)
  r<-open_repository(root);on.exit(close_repository(r),add=TRUE)
  result<-run_workspace_task(r,kind,request)
  if(kind=="submit") {
    # Publish the queued receipt before the same child claims validation.
    # Validation therefore continues if the browser/session goes away.
    saveRDS(result,paste0(receipt,".tmp"))
    if(!file.rename(paste0(receipt,".tmp"),receipt))stop("Cannot publish submission receipt")
    execute_validation_run(root,result$operation$operation_id,token)
  }
  result
}

start_workspace_task <- function(repo,kind,request) {
  reap_workspace_tasks()
  path<-getNamespaceInfo(asNamespace("ecodata"),"path")
  receipt<-tempfile("workspace-task-",tmpdir=file.path(repo$root,"logs"))
  token<-new_id(repo,"workspace_worker")
  uploads<-character();launched<-FALSE
  if(kind=="register"){
    request$upload<-pin_workspace_upload(repo,request$upload)
    uploads<-request$upload$datapath;request$staged_uploads<-uploads
  }
  on.exit(if(!launched)unlink(uploads),add=TRUE)
  p<-callr::r_bg(function(path,root,kind,request,receipt,token){
    if(file.exists(file.path(path,"R","service_workspace_tasks.R")))pkgload::load_all(path,quiet=TRUE,export_all=FALSE,helpers=FALSE) else library(ecodata)
    get("execute_workspace_task",asNamespace("ecodata"))(root,kind,request,receipt,token)
  },args=list(path,repo$root,kind,request,receipt,token),libpath=.libPaths(),
    supervise=TRUE,user_profile=FALSE,system_profile=FALSE,
    env=c(callr::rcmd_safe_env(),LANG="en_US.UTF-8",LC_ALL=if(.Platform$OS.type=="windows")"English_United States.utf8" else "C.UTF-8"))
  assign(token,list(process=p,receipt=receipt,kind=kind,root=repo$root,
    request_id=request$submission_id,uploads=uploads),workspace_task_processes)
  launched<-TRUE
  list(is_alive=p$is_alive,kill=p$kill,
    ready=function()file.exists(receipt)||!p$is_alive(),
    get_result=function(){
      if(file.exists(receipt)){result<-readRDS(receipt);unlink(receipt);return(result)}
      p$get_result()
    })
}

# One lane per form: no overlapping duplicate clicks. UI callbacks run only in
# the initiating session and only while its frozen context is still selected.
workspace_task_controller <- function(repo,session,on_error,changed=function()NULL) {
  active<-NULL;busy<-shiny::reactiveVal(FALSE)
  current<-function(job)isTRUE(tryCatch(job$current(),error=function(e)FALSE))
  poll<-function(){
    job<-active;if(is.null(job))return(invisible(FALSE))
    if(!job$mutating&&!current(job)){
      if(job$process$is_alive())job$process$kill()
      active<<-NULL;busy(FALSE);return(invisible(FALSE))
    }
    if(!job$process$ready())return(invisible(FALSE))
    active<<-NULL;busy(FALSE)
    result<-tryCatch(job$process$get_result(),error=identity)
    changed()
    if(!current(job))return(invisible(FALSE))
    if(inherits(result,"error"))on_error(result) else
      tryCatch(job$success(result),error=on_error)
    invisible(TRUE)
  }
  start<-function(kind,request,current,success,mutating=FALSE){
    if(!is.null(active))stop("An operation is already in progress; wait for it to finish")
    process<-start_workspace_task(repo,kind,request)
    active<<-list(process=process,current=current,success=success,mutating=mutating)
    busy(TRUE);poll();invisible(NULL)
  }
  session$onSessionEnded(function(){
    if(!is.null(active)&&!active$mutating&&active$process$is_alive())active$process$kill()
    active<<-NULL;busy(FALSE)
  })
  list(start=start,poll=poll,busy=busy)
}
