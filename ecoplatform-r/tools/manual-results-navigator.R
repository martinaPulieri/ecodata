# Disposable multi-check example. Run from ecoplatform-r/; never opens user data.
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
root<-Sys.getenv("ECODATA_RESULTS_DEMO_ROOT",unset=tempfile("ecodata-results-navigator-"))
if(dir.exists(root))stop("Choose a new demonstration runtime")
repo<-open_repository(root)
path<-file.path(root,"observations.csv")
writeBin(charToRaw(paste0("id,site,eventDate,decimalLatitude,decimalLongitude,note\n",
  "OBS-001,A,30/02/2020,43.7,11.2,field observation\n",
  "OBS-002,A,29/02/2020,124.56,11.2,check latitude\n",
  "OBS-003,B,2020-03-15,44.1,12.3, uncertain \n",
  "OBS-004,B,01/03/2020,44.1,12.3,field observation\n",
  "OBS-004,B,01/03/2020,44.1,12.3,field observation\n",
  "OBS-006,C,,12.0,,missing longitude\n")),path)
v<-register_input(path,list(title="Results navigator · synthetic demonstration"),repo,original_names="observations.csv")
cfg<-save_configuration(repo,v$version_id,actor_id="demo-reviewer")
req<-prepare_date_information(repo,v$version_id,cfg$config_id)
cfg<-save_date_declarations(repo,req,list(list(table_id=req$preparation$tables[[1]]$table_id,columns=c(value=2),pattern_id="dmy-slash")),"demo-reviewer")
req<-prepare_geographic_information(repo,v$version_id,cfg$config_id)
cfg<-save_geographic_declarations(repo,req,list(list(table_id=req$preparation$tables[[1]]$table_id,
  group_id="sampling",columns=c(latitude=3,longitude=4),
  crs=list(mode="table",value="EPSG:4326",evidence="Synthetic declared datum"),evidence="Confirmed geographic fields")),"demo-reviewer",TRUE)
req<-prepare_date_information(repo,v$version_id,cfg$config_id,families="duplicate_check")
cfg<-save_user_duplicate_declarations(repo,req,list(list(table_id=req$preparation$tables[[1]]$table_id,
  comparisons=list(list(comparison_id="entire",name="Entire row",mode="entire",blank_policy="literal",display_id_columns=0L)))),"demo-reviewer")
op<-submit_validation_run(repo,v$version_id,cfg$config_id,"demo-reviewer","results-navigator-demo",0L,
  families=c("dates","geography","structure","duplicates"))
execute_validation_run(repo$root,op$operation_id,"results-demo-worker")
stopifnot(!is.null(get_validation_result(repo,op$operation_id)),verify_input(repo,v$version_id)$ok)
cat("Synthetic runtime:",root,"\nRun:",op$operation_id,"\n")
cat("Saved findings:",query_validation_details(repo,op$operation_id,"findings")$total,"\n")
close_repository(repo)
if(identical(Sys.getenv("ECODATA_RESULTS_SERVE"),"1"))
  shiny::runApp(run_app(root),host="127.0.0.1",port=as.integer(Sys.getenv("ECODATA_PORT","8798")),launch.browser=FALSE)
