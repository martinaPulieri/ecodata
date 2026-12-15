# Run from ecoplatform-r with ECODATA_R_LIBRARY and an existing dependency library.
# Rscript --vanilla tools/benchmark-validation-refresh.R <before-R-files> <evidence-dir>
# Uses synthetic inputs and new temporary runtimes; never opens the user's database.
.libPaths(c(Sys.getenv("ECODATA_R_LIBRARY"),.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==2L)
destination<-normalizePath(args[[2]],winslash="/",mustWork=FALSE)
dir.create(destination,recursive=TRUE,showWarnings=FALSE)
ns<-asNamespace("ecodata");old<-new.env(parent=ns)
for(file in c("repository_validation_results.R","service_validation.R","mod_validation.R",
  "mod_validation_results.R","mod_calendar_saved.R"))sys.source(file.path(args[[1]],file),envir=old)
old_ui<-new.env(parent=ns)
for(file in c("mod_validation.R","mod_validation_results.R","mod_calendar_saved.R"))
  sys.source(file.path(args[[1]],file),envir=old_ui)
source("tests/testthat/helper-foundation.R")
source("tests/testthat/helper-full-tables.R")
source("tests/testthat/helper-validation.R")

# Differential execution from the same queued database/input snapshot gives both
# implementations identical operation, configuration, source and mapping IDs.
compare_run<-function(path,label) {
  base<-open_repository(tempfile("perf-base-"));on.exit(close_repository(base))
  f<-full_fixture(base,path)
  op<-submit_validation_run(base,f$v$version_id,f$cfg$config_id,"tester",paste0("equivalence-",label),0L,
    families=c("linkage","dates","structure","duplicates"))
  clone<-function() {
    root<-tempfile("perf-clone-");dir.create(file.path(root,"database"),recursive=TRUE)
    stopifnot(file.copy(file.path(base$root,"inputs"),root,recursive=TRUE))
    backup_repository(base,file.path(root,"database","history.sqlite"))
    root
  }
  a<-clone();b<-clone()
  old$execute_validation_run(a,op$operation_id,"same-worker")
  execute_validation_run(b,op$operation_id,"same-worker")
  ra<-open_repository(a);rb<-open_repository(b)
  on.exit({close_repository(ra);close_repository(rb)},add=TRUE)
  expected<-get_validation_result(ra,op$operation_id);actual<-get_validation_result(rb,op$operation_id)
  stopifnot(identical(actual,expected))
  for(table in c("validation_mappings","validation_rows","validation_checks","validation_findings","validation_finding_targets")) {
    x<-DBI::dbGetQuery(ra$con,paste("SELECT * FROM",table,"ORDER BY rowid"))
    y<-DBI::dbGetQuery(rb$con,paste("SELECT * FROM",table,"ORDER BY rowid"))
    stopifnot(identical(x,y))
  }
  cat("Identical scientific payload and saved result tables:",label,"\n")
}
compare_run(full_archive(),"declared ZIP")
compare_run(write_fixture("id,date,value\n001,2020-03-15,1\n001,2020-03-15,1\n002,03/04/2020, NA \n"),"CSV with duplicates and whitespace")
compare_run(write_fixture("id,date\n1,2020-03-15,extra\n"),"malformed CSV")

repo<-open_repository(tempfile("perf-read-"))
f<-full_fixture(repo,full_archive())
op<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","benchmark",0L)
old_cancel<-function()get_validation_run(repo,op$operation_id)$cancel_requested
new_cancel<-function()get("validation_cancel_requested",ns)(repo,op$operation_id)
stopifnot(identical(old_cancel(),new_cancel()))
n<-200L
elapsed<-function(fn)median(replicate(3L,system.time(for(i in seq_len(n))fn())[["elapsed"]]))
timings<-c(old=elapsed(old_cancel),new=elapsed(new_cancel))
queries<-function(fn) {
  count<-0L;query<-DBI::dbGetQuery
  testthat::with_mocked_bindings({fn()},dbGetQuery=function(...) {count<<-count+1L;query(...)},.package="DBI")
  count
}
query_counts<-c(old=queries(old_cancel),new=queries(new_cancel))
cat("Cancellation reads (",n," calls; median of 3): ",paste(names(timings),timings,collapse="; ")," seconds\n",sep="")
cat("SQL queries per cancellation checkpoint:",paste(names(query_counts),query_counts,collapse="; "),"\n")

invisible(execute_validation_run(repo$root,op$operation_id,"benchmark-worker"))
refresh_benchmark<-function(baseline,live_operation=NULL) {
  count<-new.env();count$run<-0L;count$summary<-0L;count$issues<-0L
  run<-get_validation_run;summary<-get_validation_summary;issues<-query_results_issues
  server<-function(input,output,session) {
    ctx<-shiny::reactive(list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],
      token="benchmark",workspace_state="active",config=f$cfg))
    state<-shiny::reactiveValues(history_tick=0L)
    module<-if(baseline)old_ui$workspace_validation else get("workspace_validation",ns)
    validation<-module(input,output,session,repo,ctx,state,function(...)NULL,function(fn)fn())
  }
  seconds<-NULL
  testthat::with_mocked_bindings({
    shiny::testServer(server,{
      session$setInputs(resource=f$v$resource_ids[1],validation_result=op$operation_id,validation_detail="all_issues")
      validation$refresh();validation$summary();validation$issues();session$flushReact()
      count$run<-0L;count$summary<-0L;count$issues<-0L
      seconds<<-system.time(for(i in 1:20) {
        if(!is.null(live_operation))validation_progress(repo,live_operation,"live-worker","dates","running",paste("Progress",baseline,i))
        if(baseline)validation$refresh() else validation$refresh(force=FALSE)
        session$flushReact();validation$summary();validation$issues()
      })[["elapsed"]]
    })
  },get_validation_run=function(...) {count$run<-count$run+1L;run(...)},
    get_validation_summary=function(...) {count$summary<-count$summary+1L;summary(...)},
    query_results_issues=function(...) {count$issues<-count$issues+1L;issues(...)},.package="ecodata")
  c(seconds=seconds,unlist(as.list(count)))
}
refresh<-rbind(old=refresh_benchmark(TRUE),new=refresh_benchmark(FALSE))
live<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","live-benchmark",0L)
stopifnot(get("claim_validation_run",ns)(repo,live$operation_id,"live-worker"))
live_refresh<-rbind(old=refresh_benchmark(TRUE,live$operation_id),new=refresh_benchmark(FALSE,live$operation_id))
cat("Idle refreshes (20 checks):\n")
print(refresh)
cat("Historical result queries during another run's progress (20 updates):\n")
print(live_refresh)
saveRDS(list(cancellation_seconds=timings,cancellation_queries=query_counts,idle_refresh=refresh,live_refresh=live_refresh),file.path(destination,"benchmark.rds"))
stopifnot(query_counts[["new"]]<query_counts[["old"]],refresh["new","run"]==0,
  refresh["new","summary"]==0,refresh["new","issues"]==0,
  live_refresh["new","summary"]==0,live_refresh["new","issues"]==0,
  live_refresh["old","summary"]>0,live_refresh["old","issues"]>0)
close_repository(repo)
