# Downloads always read immutable, integrity-checked resources, never a UI table.
cleaning_download_info <- function(repo,version_id) {
  manifest<-get_input(repo,version_id)
  if(is.null(manifest$metadata$cleaning))stop("Select a saved cleaned dataset version to download")
  resources<-manifest$resources
  if(!nrow(resources))stop("The cleaned dataset has no resources")
  name<-basename(gsub("\\\\","/",resources$original_name[1]))
  name<-gsub("[^[:alnum:]_.-]","_",name)
  extension<-tools::file_ext(name)
  stem<-tools::file_path_sans_ext(name)
  filename<-if(nrow(resources)==1L)paste0(stem,"_cleaned",if(nzchar(extension))paste0(".",extension)) else "cleaned_dataset.zip"
  list(filename=filename,content_type=if(nrow(resources)>1L||tolower(extension)=="zip")"application/zip" else "application/octet-stream",
    resources=resources)
}

cleaning_download <- function(repo,version_id,destination) {
  info<-cleaning_download_info(repo,version_id)
  if(!verify_input(repo,version_id)$ok)stop("Cleaned dataset integrity check failed; download stopped")
  resources<-info$resources
  if(nrow(resources)==1L) {
    if(!file.copy(resources$owned_path[1],destination,overwrite=TRUE))stop("Cannot prepare cleaned dataset download")
  } else {
    if(!requireNamespace("zip",quietly=TRUE))stop("The zip package is required to download multiple resources")
    work<-tempfile("cleaning-download-",tmpdir=file.path(repo$root,"tmp"));dir.create(work)
    on.exit(unlink(work,recursive=TRUE),add=TRUE)
    names<-sprintf("%03d_%s",seq_len(nrow(resources)),gsub("[^[:alnum:]_.-]","_",basename(gsub("\\\\","/",resources$original_name))))
    for(i in seq_len(nrow(resources)))if(!file.copy(resources$owned_path[i],file.path(work,names[i])))stop("Cannot prepare resource download")
    zip::zipr(destination,files=names,root=work,mode="mirror")
  }
  invisible(destination)
}

# The worker owns a separate database connection. Stage notifications contain no
# source values; a partially written notification is retried at the next poll.
start_cleaning_worker <- function(repo,preview,actor_id,request_id) {
  path<-getNamespaceInfo(asNamespace("ecodata"),"path")
  progress_file<-tempfile("cleaning-progress-",tmpdir=file.path(repo$root,"tmp"),fileext=".rds")
  process<-callr::r_bg(function(path,root,preview,actor,request,progress_file){
    if(file.exists(file.path(path,"R","service_cleaning.R")))pkgload::load_all(path,quiet=TRUE,export_all=FALSE,helpers=FALSE) else library(ecodata)
    repo<-ecodata::open_repository(root);on.exit(ecodata::close_repository(repo),add=TRUE)
    ecodata:::apply_whitespace_cleaning(repo,preview,actor,request,progress=function(stage)try(saveRDS(stage,progress_file),silent=TRUE))
  },args=list(path,repo$root,preview,actor_id,request_id,progress_file),libpath=.libPaths(),
    stdout="|",stderr="|",supervise=TRUE,user_profile=FALSE,system_profile=FALSE,
    env=c(callr::rcmd_safe_env(),LANG="en_US.UTF-8",LC_ALL=if(.Platform$OS.type=="windows")"English_United States.utf8" else "C.UTF-8"))
  list(process=process,progress_file=progress_file,root=repo$root,preview=preview,actor_id=actor_id,request_id=request_id)
}

poll_cleaning_worker <- function(worker) {
  if(worker$process$is_alive())return(list(status="running",stage=tryCatch(suppressWarnings(readRDS(worker$progress_file)),error=function(e)"checking")))
  on.exit(unlink(worker$progress_file),add=TRUE)
  result<-tryCatch(worker$process$get_result(),error=identity)
  if(inherits(result,"error")) {
    # COMMIT may have succeeded before a process failure. Recover the exact
    # idempotent request before declaring the application unsuccessful.
    recovered<-tryCatch({
      repo<-open_repository(worker$root);on.exit(close_repository(repo),add=TRUE)
      saved<-cleaning_existing_request(repo,worker$request_id,worker$preview,worker$actor_id)
      if(is.null(saved))NULL else cleaning_queue_validation(repo,saved,worker$preview,worker$actor_id,worker$request_id)
    },error=function(e)NULL)
    if(is.null(recovered))return(list(status="failed",error=conditionMessage(result)))
    result<-recovered
  }
  list(status="completed",result=result)
}

# Keep the process referenced and supervised after a browser disconnect. This
# callback uses its own repository; the closed Shiny session owns no further UI.
detach_cleaning_worker <- function(worker,schedule=later::later) {
  finish<-function() {
    status<-poll_cleaning_worker(worker)
    if(status$status=="running"){schedule(finish,0.5);return(invisible(NULL))}
    if(status$status=="completed"&&!is.null(status$result$operation_id)) {
      repo<-open_repository(worker$root);on.exit(close_repository(repo),add=TRUE)
      tryCatch(start_validation_worker(repo,status$result$operation_id),error=function(e)invisible(NULL))
    }
    invisible(NULL)
  }
  finish()
  invisible(NULL)
}
