# Synthetic end-to-end report demonstration. Run from ecoplatform-r/ with
# Rscript --vanilla tools/manual-cleaning-report.R. Creates a fresh local runtime,
# performs three real cleaning rounds/revalidations and exports all three formats.
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
ns<-asNamespace("ecodata");internal<-function(name)get(name,ns)
root<-Sys.getenv("ECODATA_REPORT_DEMO_ROOT",unset=tempfile("ecodata-report-demo-"))
if(dir.exists(root))stop("Choose a new demonstration runtime directory")
repo<-open_repository(root);on.exit(close_repository(repo))
input<-tempfile(fileext=".csv")
writeLines(c("occurrenceID,locality,eventDate,bodyLength,bodyLengthUnit,mass (g),depth",
  'OBS-001," North Sea ",2024/03/07,12,mm,2,10',
  'OBS-002," Baltic Sea ",2024-3-7,13,cm,3,11',
  "OBS-003,Coast,03/04/2024,14,,4,12",paste0("OBS-004,Shelf\u0007,2024-02-30,15,,5,13")),input,useBytes=TRUE)
v<-register_input(input,list(title="Coastal survey - report demonstration"),repo,original_names="occurrences.csv")
table<-new_validation_table(v$version_id,v$resource_ids[1],c("occurrenceID","locality","eventDate","bodyLength","bodyLengthUnit","mass (g)","depth"))
mapping<-new_date_mapping(table,"event","sampling_date",c(value=2L),"user","Demonstration reviewer","Confirmed event-date column",TRUE)
cfg<-save_configuration(repo,v$version_id,actor_id="Demonstration reviewer",
  validation_spec=new_validation_spec(list(mapping),pattern_version="date-patterns-1.3",enabled_patterns=c("ymd-dash","dmy-slash","mdy-slash")))
prepared<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
confirm<-list(state="confirmed",actor_id="Demonstration reviewer",evidence="Synthetic report example")
units<-list(new_unit_source_mapping(prepared,3L,list(kind="column",position=4L),confirmation=confirm),
  new_unit_source_mapping(prepared,5L,list(kind="header",expression="g"),confirmation=confirm),
  new_unit_source_mapping(prepared,6L,list(kind="unknown"),confirmation=confirm))
cfg<-save_unit_information(repo,v$version_id,units,cfg$revision,"Demonstration reviewer")
run<-submit_validation_run(repo,v$version_id,cfg$config_id,"Demonstration reviewer","report-demo-baseline",families=c("structure","dates"))
execute_validation_run(repo$root,run$operation_id,"report-demo-baseline")
p<-internal("prepare_whitespace_cleaning")(repo,v$version_id,cfg$config_id,table$table_id,1L,validation_id=run$operation_id)
a<-internal("apply_whitespace_cleaning")(repo,p,"Demonstration reviewer","report-demo-whitespace")
execute_validation_run(repo$root,a$operation_id,"report-demo-round1")
tables<-read_validation_tables(repo,a$version_id,a$config_id)$tables
p2<-internal("prepare_date_cleaning")(repo,a$version_id,a$config_id,tables[[1]]$table_id,a$operation_id)
b<-internal("apply_date_cleaning")(repo,p2,"Demonstration reviewer","report-demo-dates")
execute_validation_run(repo$root,b$operation_id,"report-demo-round2")
tables<-read_validation_tables(repo,b$version_id,b$config_id)$tables
p3<-internal("prepare_control_cleaning")(repo,b$version_id,b$config_id,tables[[1]]$table_id,validation_id=b$operation_id)
b<-internal("apply_control_cleaning")(repo,p3,"Demonstration reviewer","report-demo-controls")
execute_validation_run(repo$root,b$operation_id,"report-demo-round3")
model<-internal("build_cleaning_report")(repo,b$version_id,b$config_id,b$operation_id)
output<-Sys.getenv("ECODATA_REPORT_DEMO_OUTPUT",unset=file.path(getwd(),"evidence","cleaning-report"))
dir.create(output,recursive=TRUE,showWarnings=FALSE)
for(format in c("html","docx","pdf")) {
  path<-file.path(output,internal("cleaning_report_filename")(model,format))
  internal("write_cleaning_report")(model,path,format);cat(normalizePath(path,winslash="/"),"\n")
}
saveRDS(list(root=root,version_id=b$version_id,config_id=b$config_id,operation_id=b$operation_id,model=model),file.path(output,"demonstration.rds"))
cat("Changed cells:",model$changed_cells,"; distinct rows:",model$changed_rows,
  "; baseline issues:",model$baseline$issue_total,"; current issues:",model$current$issue_total,"\n")
