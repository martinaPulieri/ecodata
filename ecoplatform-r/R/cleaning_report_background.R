# Reports read their own exact saved context in a child-owned connection. Cache
# keys cover all model evidence and rendering assets; the generation timestamp
# is excluded so a second download can reuse the same completed document.
render_cached_report <- function(root,selection,format,cache) {
  format<-contract_enum(format,c("html","pdf","docx"),"report format")
  repo<-open_repository(root);on.exit(close_repository(repo),add=TRUE)
  model<-build_cleaning_report(repo,selection$version_id,selection$config_id,selection$validation_id)
  evidence<-model;evidence$generated_at<-NULL
  assets<-vapply(c("cleaning-report.css","cleaning-report-reference.docx"),function(name)
    hash_file(system.file("reports",name,package="ecodata",mustWork=TRUE)),character(1))
  key<-digest::digest(list(evidence=evidence,format=format,assets=assets,code=validation_code_fingerprint()),algo="sha256")
  if(!dir.exists(cache)&&!dir.create(cache,recursive=TRUE))stop("Cannot create report cache")
  receipt<-file.path(cache,paste0(key,".rds"))
  saved<-if(file.exists(receipt))tryCatch(suppressWarnings(readRDS(receipt)),error=function(e)NULL) else NULL
  if(is.list(saved)&&is.character(saved$file)&&length(saved$file)==1L&&identical(basename(saved$file),saved$file)){
    path<-file.path(cache,saved$file)
    if(file.exists(path)&&isTRUE(identical(hash_file(path),saved$sha256)))
      return(list(path=path,filename=saved$filename,cached=TRUE))
  }
  temporary<-tempfile("report-",tmpdir=cache,fileext=paste0(".",format))
  metadata<-tempfile("receipt-",tmpdir=cache)
  on.exit(unlink(c(temporary,metadata)),add=TRUE)
  write_cleaning_report(model,temporary,format)
  checksum<-hash_file(temporary)
  path<-file.path(cache,paste0(key,"-",checksum,".",format))
  # Publish immutable content before its pointer. A concurrent reader can never
  # observe a partly written document; an incomplete pointer is simply retried.
  if(!file.rename(temporary,path)&&!(file.exists(path)&&identical(hash_file(path),checksum)))stop("Cannot publish report artifact")
  filename<-cleaning_report_filename(model,format)
  saveRDS(list(file=basename(path),sha256=checksum,filename=filename),metadata)
  if(!file.copy(metadata,receipt,overwrite=TRUE))stop("Cannot publish report receipt")
  list(path=path,filename=filename,cached=FALSE)
}

start_report_worker <- function(repo,selection,format,cache) {
  path<-getNamespaceInfo(asNamespace("ecodata"),"path")
  callr::r_bg(function(path,root,selection,format,cache){
    if(file.exists(file.path(path,"R","cleaning_report_background.R")))
      pkgload::load_all(path,quiet=TRUE,export_all=FALSE,helpers=FALSE) else library(ecodata)
    get("render_cached_report",asNamespace("ecodata"))(root,selection,format,cache)
  },args=list(path,repo$root,selection,format,cache),libpath=.libPaths(),supervise=TRUE,
    user_profile=FALSE,system_profile=FALSE,
    env=c(callr::rcmd_safe_env(),LANG="en_US.UTF-8",LC_ALL=if(.Platform$OS.type=="windows")"English_United States.utf8" else "C.UTF-8"))
}

# Shiny's download and data-object endpoints accept promises. The pending HTTP
# response therefore waits for its own file while the main event loop runs.
report_artifact_async <- function(repo,selection,format,cache,session=NULL,register=function(process)NULL) {
  process<-start_report_worker(repo,selection,format,cache)
  release<-register(process)
  promises::promise(function(resolve,reject){
    settled<-FALSE
    if(!is.null(session))session$onSessionEnded(function(){
      if(!settled){settled<<-TRUE
        if(process$is_alive())tryCatch(process$kill_tree(),error=function(e)process$kill())
        if(is.function(release))release()
        reject(simpleError("Report session ended"))}
    })
    poll<-function(){
      if(settled)return(invisible(NULL))
      if(process$is_alive()){later::later(poll,.1);return(invisible(NULL))}
      settled<<-TRUE
      if(is.function(release))release()
      result<-tryCatch(process$get_result(),error=identity)
      if(inherits(result,"error"))reject(result) else resolve(result)
      invisible(NULL)
    }
    poll()
  })
}
