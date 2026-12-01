# Synthetic installed/source-package acceptance; no coordinate conversion.
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
root<-tempfile("ecodata-datum-acceptance-")
repo<-open_repository(root)
source<-file.path(root,"tmp","projected-localities.csv")
writeLines("x,y,locality\n1765000,4995000,Caleri",source)
v<-register_input(source,list(title="Projected registration acceptance"),repo)
cfg<-save_configuration(repo,v$version_id,actor_id="acceptance")
request<-prepare_geographic_information(repo,v$version_id,cfg$config_id)
cfg<-save_geographic_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
  group_id="sampling",columns=c(x=0,y=1,locality=2),crs=list(mode="table",value="EPSG:3003",evidence="Synthetic datum"),
  evidence="Synthetic field selections")),"acceptance",TRUE)
op<-submit_validation_run(repo,v$version_id,cfg$config_id,"acceptance","datum-acceptance",families="geography")
start_validation_worker(repo,op$operation_id)
deadline<-proc.time()[["elapsed"]]+120
repeat {
  refresh_validation_workers(repo)
  run<-get_validation_run(repo,op$operation_id)
  if(!run$status%in%c("queued","running"))break
  if(proc.time()[["elapsed"]]>deadline)stop("Acceptance worker timed out")
  Sys.sleep(.2)
}
rows<-query_validation_details(repo,op$operation_id,"geography")$records
stopifnot(length(rows)==1L,rows[[1]]$coordinate$original_values$x=="1765000",
  is.null(rows[[1]]$coordinate$original_values$latitude),
  rows[[1]]$checks[["GEO-03"]]$outcome=="pass",
  rows[[1]]$checks[["GEO-04"]]$outcome=="not_applicable",
  rows[[1]]$checks[["GEO-10"]]$outcome=="not_evaluated",
  length(get_validation_summary(repo,op$operation_id)$geography_counts)==10L,
  verify_input(repo,v$version_id)$ok,DBI::dbGetQuery(repo$con,"PRAGMA user_version")[[1]]==3L)
saved<-get_validation_result(repo,op$operation_id)
close_repository(repo);repo<-open_repository(root)
stopifnot(identical(saved,get_validation_result(repo,op$operation_id)))
close_repository(repo)
cat("PASS: projected worker, ten independent rules, original X/Y, explicit missing locality reference, schema v3 and identical reopen results\n")
