# Synthetic acceptance and optional real-workspace browser demonstration.
# ECODATA_UNIT_DEMO=1 launches a disposable workspace on ECODATA_PORT (default 8794).
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
root<-tempfile("ecodata-unit-information-")
repo<-open_repository(root)
source<-tempfile(fileext=".csv");dictionary<-tempfile(fileext=".csv");metadata<-tempfile(fileext=".csv")
writeBin(charToRaw(enc2utf8(paste0("Temperature (°C),bodyLength_mm,Dissolved oxygen,oxygen_unit,Biomass,Salinity,inlineValue,unitCode\n",
  "18.2,12,7.2,mg/L,3.4,31.2,<0.5 mg/L,U1\n19.1,15,7.4,,4.1,30.8,0.8 mg/L,U2\n17.8,11,7.1,mg/L,2.9,32.0,0.9 mg/L,U3\n"))),source)
writeBin(charToRaw("code,unit\nU1,mg/L\nU2,g/L\nU3,mg/L\n"),dictionary)
writeBin(charToRaw(enc2utf8("field,unit\nBiomass,g/m²\n")),metadata)
v<-register_input(c(source,dictionary,metadata),list(title="Unit-source demonstration"),repo,
  original_names=c("ecological_measurements.csv","units.csv","data_dictionary.csv"))
cfg<-save_configuration(repo,v$version_id,actor_id="unit-demo")
prep<-read_validation_tables(repo,v$version_id,cfg$config_id);t<-prep$tables[[1]]
confirmed<-list(state="confirmed",actor_id="unit-demo",evidence="Synthetic source and scope reviewed")
mappings<-list(
  new_unit_source_mapping(t,0,list(kind="header",expression="°C"),confirmation=confirmed),
  new_unit_source_mapping(t,1,list(kind="header",expression="mm"),confirmation=confirmed),
  new_unit_source_mapping(t,2,list(kind="column",position=3),confirmation=confirmed),
  new_unit_source_mapping(t,4,list(kind="metadata",table_id=prep$tables[[3]]$table_id,unit_position=1,row=1,reference="data_dictionary.csv · row 1"),confirmation=confirmed),
  new_unit_source_mapping(t,5,list(kind="unknown")),
  new_unit_source_mapping(t,6,list(kind="value"),confirmation=confirmed),
  new_unit_source_mapping(t,6,list(kind="lookup",position=7,table_id=prep$tables[[2]]$table_id,key_position=0,unit_position=1),confirmation=confirmed))
resolved<-resolve_unit_sources(t,mappings,prep$tables)
stopifnot(nrow(resolved$records)==18L,resolved$coverage$complete,
  resolved$coverage$counts$missing==1L,resolved$coverage$counts$conflicting==1L,
  identical(resolved$records$original_value[resolved$records$value_position==6],c("<0.5 mg/L","0.8 mg/L","0.9 mg/L")))
saved<-save_unit_information(repo,v$version_id,mappings,cfg$revision,"unit-demo")
stopifnot(length(ecodata:::unit_source_mappings(saved))==7L,nrow(list_validation_runs(repo))==0L,verify_input(repo,v$version_id)$ok)
cat("Synthetic acceptance passed: 6 measurement fields, 7 declarations, 18 row/field outcomes; no validation runs or conversions.\n")
close_repository(repo)
if(identical(Sys.getenv("ECODATA_UNIT_DEMO"),"1")){
  cat("Demo runtime:",root,"\n")
  shiny::runApp(run_app(root),host="127.0.0.1",port=as.integer(Sys.getenv("ECODATA_PORT","8794")),launch.browser=FALSE)
}
