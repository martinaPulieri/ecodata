# Measure foreground blocking separately from total task duration.
# Run from package source: Rscript --vanilla tools/benchmark-workspace-background.R <evidence-directory>
.libPaths(c(Sys.getenv("ECODATA_R_LIBRARY"),.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE);stopifnot(length(args)==1L)
destination<-normalizePath(args[[1]],winslash="/",mustWork=FALSE)
dir.create(destination,recursive=TRUE,showWarnings=FALSE)
for(file in list.files("tests/testthat",pattern="^helper.*[.]R$",full.names=TRUE))source(file)
repo<-open_repository(tempfile("background-timing-"));on.exit(close_repository(repo))
text<-paste0("id,value,label,note\n",paste(rep('001,12.5,"a,b",plain',50000L),collapse="\n"),"\n")
path<-write_fixture(text);f<-full_fixture(repo,path)
context<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[[1]],config=f$cfg,workspace_revision=0L)
upload<-data.frame(name="timing.csv",size=file.info(path)$size,type="text/csv",datapath=path)
cases<-list(
  register=list(upload=upload,title="Synthetic timing",actor="tester"),
  detect=list(context=context,settings=f$cfg$parsers[[f$v$resource_ids[[1]]]],manual=character()),
  inspect=list(context=context,actor="tester"),
  prepare_units=list(context=context))
scientific_value<-function(kind,result){
  if(kind=="register"){
    manifest<-get_input(repo,result$version_id);cfg<-get_configuration(repo,result$config_id)
    evidence<-lapply(cfg$parser_detection,function(x){x$detected_at<-NULL;x})
    return(list(sha256=manifest$resources$sha256,parsers=unname(cfg$parsers),evidence=unname(evidence)))
  }
  if(kind=="detect"){result$detected_at<-NULL;return(result)}
  if(kind=="inspect")return(result$inspection)
  result
}
measure<-function(kind,request,background){
  start<-proc.time()[["elapsed"]];probes<-numeric();p<-NULL;delivery<-0
  if(background){
    p<-start_workspace_task(repo,kind,request)
    blocked<-proc.time()[["elapsed"]]-start
    deadline<-Sys.time()+180
    while(!p$ready()){
      t<-proc.time()[["elapsed"]];list_workspace_inputs(repo)
      probes<-c(probes,proc.time()[["elapsed"]]-t)
      if(Sys.time()>deadline){p$kill();stop("Timing worker exceeded bounded duration")}
      Sys.sleep(.05)
    }
    t<-proc.time()[["elapsed"]];value<-p$get_result();delivery<-proc.time()[["elapsed"]]-t
  } else {
    value<-run_workspace_task(repo,kind,request)
    blocked<-proc.time()[["elapsed"]]-start
  }
  list(blocked_seconds=blocked,total_seconds=proc.time()[["elapsed"]]-start,
    result_delivery_seconds=delivery,foreground_probes=length(probes),longest_probe_seconds=if(length(probes))max(probes) else NA_real_,
    value=scientific_value(kind,value))
}
results<-list()
for(kind in names(cases)){
  runs<-list()
  for(i in 1:3){
    cat("Timing",kind,"repetition",i,"\n");flush.console()
    if(i%%2L){before<-measure(kind,cases[[kind]],FALSE);after<-measure(kind,cases[[kind]],TRUE)} else {
      after<-measure(kind,cases[[kind]],TRUE);before<-measure(kind,cases[[kind]],FALSE)
    }
    stopifnot(identical(before$value,after$value))
    before$value<-NULL;after$value<-NULL;runs[[i]]<-list(before=before,after=after)
  }
  results[[kind]]<-runs
  frame<-do.call(rbind,lapply(runs,function(r)rbind(before=unlist(r$before),after=unlist(r$after))))
  print(frame)
  saveRDS(results,file.path(destination,"timings.rds"))
}
cat("All repetitions preserved exact service values (registration IDs/timestamps excluded).\n")
