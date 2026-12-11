# Synthetic end-to-end demonstration. Run from ecoplatform-r/; add --serve for UI.
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(strsplit(extra,.Platform$path.sep,fixed=TRUE)[[1]],.libPaths()))
pkgload::load_all(".",quiet=TRUE)
output_override<-Sys.getenv("ECODATA_TAXONOMY_OUTPUT")
out<-normalizePath(if(nzchar(output_override))output_override else
  file.path("..","..","..","outputs","taxonomy-implementation"),winslash="/",mustWork=TRUE)
runtime<-tempfile("ecodata-taxonomy-demo-")
repo<-open_repository(runtime)
labels<-c(" Quercus  robur ","quercus Robur","Quercus sp.1","Quercus cf. robur","Q. robur",
  "Quercus robur / Pinus pinea","Quercus robur subsp.","Quercus\u200Brobur",
  "Quercus robur","Pinus pinea","Calanus finmarchicus","Quercus")
source<-file.path(out,"scientific-names-demo.csv")
write.csv(data.frame(id=seq_along(labels),scientificName=labels),source,row.names=FALSE,fileEncoding="UTF-8")
v<-register_input(source,list(title="Scientific name formatting — synthetic demonstration"),repo)
cfg<-save_configuration(repo,v$version_id,actor_id="taxonomy-demo")
t<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
m<-new_taxonomy_mapping(t,"demo-cell-names","values",1,confirmed=TRUE)
metadata<-cfg$metadata;metadata$taxonomy_information<-list(contract_version="taxonomy-information-1.0",mappings=list(m))
cfg<-save_configuration(repo,v$version_id,parsers=cfg$parsers,metadata=metadata,expected_revision=cfg$revision,actor_id="taxonomy-demo")
op<-submit_validation_run(repo,v$version_id,cfg$config_id,"taxonomy-demo","taxonomy-demo-values",families="taxonomy")
start_validation_worker(repo,op$operation_id)
deadline<-Sys.time()+90
repeat {
  refresh_validation_workers(repo);run<-get_validation_run(repo,op$operation_id)
  if(!run$status%in%c("queued","running"))break
  if(Sys.time()>deadline)stop("Taxonomy demonstration worker timed out")
  Sys.sleep(.1)
}
if(!run$status%in%c("completed","completed_with_limitations"))stop("Demonstration failed: ",run$status)
s<-get_validation_summary(repo,op$operation_id)
findings<-query_validation_details(repo,op$operation_id,"taxonomy",page_size=200)$records
frame<-do.call(rbind,lapply(findings,taxonomy_finding_record,table_label="scientific-names-demo.csv"))
write.csv(frame,file.path(out,"scientific-name-findings.csv"),row.names=FALSE,fileEncoding="UTF-8")
writeLines(jsonlite::toJSON(list(runtime=runtime,operation_id=op$operation_id,config_id=cfg$config_id,
  version_id=v$version_id,resource_id=t$resource_id,counts=s$taxonomy_counts,port=8917L),auto_unbox=TRUE,pretty=TRUE),
  file.path(out,"demo-context.json"))
stopifnot(verify_input(repo,v$version_id)$ok,s$taxonomy_counts$distinct_labels==12L,s$taxonomy_counts$flagged_labels==8L,s$taxonomy_counts$no_issues==4L)
close_repository(repo);repo<-open_repository(runtime)
stopifnot(identical(query_validation_details(repo,op$operation_id,"taxonomy",page_size=200)$records,findings))
close_repository(repo)
print(frame[,c("Finding","Level","Original")],row.names=FALSE)
print(s$taxonomy_counts)
if("--serve"%in%commandArgs(TRUE))shiny::runApp(run_app(runtime),host="127.0.0.1",port=8917,launch.browser=FALSE)
