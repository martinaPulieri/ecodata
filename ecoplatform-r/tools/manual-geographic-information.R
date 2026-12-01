# Synthetic Step 2 acceptance. Run from ecoplatform-r with the existing R library.
# Optional --serve opens the verified synthetic runtime at 127.0.0.1:3875.
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
root<-tempfile("ecodata-geographic-review-")
repo<-open_repository(root)
source<-file.path(root,"tmp","geographic-observations.csv")
writeBin(charToRaw(paste0("id,latitude,longitude,countryCode,datum,habitat,uncertainty,date\n",
  "001,41.9,12.5,IT,EPSG:4326,terrestrial,100,2020-03-15\n",
  "002,0,0,NA,,marine,,2020-02-30\n")),source)
v<-register_input(source,list(title="Geographic confirmation: synthetic review"),repo)
cfg<-save_configuration(repo,v$version_id,actor_id="synthetic-reviewer")
request<-prepare_geographic_information(repo,v$version_id,cfg$config_id)
tid<-request$preparation$tables[[1]]$table_id
saved<-save_geographic_declarations(repo,request,list(list(table_id=tid,group_id="sampling",
  columns=c(latitude=1,longitude=2,country_code=3,crs=4,environment=5,uncertainty=6),
  crs=list(mode="column",value="",evidence="Explicit source datum column"),
  environment_values=list(marine="marine",terrestrial="terrestrial"),
  evidence="Synthetic sampling coordinates confirmed")),"synthetic-reviewer",TRUE)
stopifnot(length(saved$metadata$geographic_confirmation$groups)==1L,
  saved$metadata$geographic_confirmation$groups[[1]]$status=="confirmed",
  nrow(list_validation_runs(repo))==0L,verify_input(repo,v$version_id)$ok,
  is.null(get_configuration(repo,cfg$config_id)$metadata$geographic_confirmation))
original<-saved$metadata$geographic_confirmation
close_repository(repo);repo<-open_repository(root)
stopifnot(identical(original,get_configuration(repo,saved$config_id)$metadata$geographic_confirmation))
cat("PASS: explicit confirmation, immutable source, prior revision, no validation run, restart retrieval\n")
cat("Synthetic runtime:",root,"\n")
close_repository(repo)
if("--serve"%in%commandArgs(trailingOnly=TRUE))
  shiny::runApp(run_app(root),host="127.0.0.1",port=3875,launch.browser=FALSE)
