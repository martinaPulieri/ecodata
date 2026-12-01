# Synthetic end-to-end worker/save/restart acceptance with the pinned real refs.
# Usage: Rscript --vanilla tools/manual-geography-results.R <reference-root> [--serve]
# --serve starts a separate synthetic Shiny runtime on 127.0.0.1:3876.
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE)
if(!length(args))stop("Supply the approved local reference folder")
root<-tempfile("ecodata-geography-results-")
repo<-open_repository(root)
path<-file.path(root,"tmp","geographic-observations.csv")
writeBin(charToRaw(paste0("latitude,longitude,countryCode,habitat,uncertainty\n",
  "43.7,11.2,IT,land,100\n43.7,11.2,IT,sea,100\n",
  "95,12,IT,land,100\n0,-30,IT,sea,100\n-1,33,,land,100\n")),path)
v<-register_input(path,list(title="Geographic execution and saved results — synthetic"),repo)
cfg<-save_configuration(repo,v$version_id,actor_id="synthetic-reviewer")
request<-prepare_geographic_information(repo,v$version_id,cfg$config_id)
cfg<-save_geographic_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
  group_id="sampling",columns=c(latitude=0,longitude=1,country_code=2,environment=3,uncertainty=4),
  crs=list(mode="table",value="EPSG:4326",evidence="Synthetic declared datum"),evidence="Synthetic field confirmation",
  environment_values=list(marine="sea",terrestrial="land"),country_context="current")),"synthetic-reviewer",TRUE)
op<-submit_validation_run(repo,v$version_id,cfg$config_id,"synthetic-reviewer","manual-geography-results",
  families="geography",reference_root=args[[1]])
start_validation_worker(repo,op$operation_id)
deadline<-proc.time()[["elapsed"]]+240
repeat {
  refresh_validation_workers(repo)
  run<-get_validation_run(repo,op$operation_id)
  if(!run$status%in%c("queued","running"))break
  if(proc.time()[["elapsed"]]>deadline)stop("Geographic worker exceeded synthetic acceptance deadline")
  Sys.sleep(.2)
}
result<-get_validation_result(repo,op$operation_id)
if(is.null(result))stop(paste("No saved results:",utils::tail(run$events$reason,1)))
details<-query_validation_details(repo,op$operation_id,"geography")
summary<-get_validation_summary(repo,op$operation_id)
stopifnot(details$total==5L,length(details$records[[1]]$checks)==9L,
  details$records[[1]]$coordinate$original_values$latitude=="43.7",
  query_validation_details(repo,op$operation_id,"findings",status="critical")$total==1L,
  query_validation_details(repo,op$operation_id,"checks")$total==9L,
  all(vapply(summary$geography_counts,function(counts)sum(unlist(counts))==5L,logical(1))),
  verify_input(repo,v$version_id)$ok,nrow(list_configurations(repo,v$version_id))==2L,
  DBI::dbGetQuery(repo$con,"PRAGMA user_version")[[1]]==3L)
close_repository(repo);repo<-open_repository(root)
stopifnot(identical(result,get_validation_result(repo,op$operation_id)),
  query_validation_details(repo,op$operation_id,"geography",page=2,page_size=1)$records[[1]]$row_number==2L)
cat("PASS: real background worker, five saved rows, nine rule summaries/checks, critical finding filter, source integrity and restart retrieval\n")
cat("Synthetic runtime:",root,"\nSaved run:",op$operation_id,"\n")
close_repository(repo)
if("--serve"%in%args) {
  Sys.setenv(ECODATA_GEOGRAPHIC_REFERENCE_ROOT=args[[1]])
  shiny::runApp(run_app(root),host="127.0.0.1",port=3876,launch.browser=FALSE)
}
