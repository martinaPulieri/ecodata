# New synthetic runtime only; no existing source/runtime is modified. Run from
# ecoplatform-r with ECODATA_R_LIBRARY and an optional ECODATA_SCIENTIFIC_DEMO_ROOT.
extra_library<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra_library)).libPaths(c(extra_library,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
root<-Sys.getenv("ECODATA_SCIENTIFIC_DEMO_ROOT",unset=tempfile("ecodata-scientific-demo-"))
if(dir.exists(root))stop("Choose a new demonstration runtime path")
repo<-open_repository(root)
texts<-list(
  abundance=paste0('source_id,scientificName,date,station,replicate,abundance,quantity_type,unit\n',
    'a1,Quercus robur,2020-05-01,A,1,5,individual count,individuals\n',
    'a2,Quercus robur,2020-05-01,A,1,5,individual count,individuals\n',
    'a3,Quercus robur,2020-05-01,A,1,7,individual count,individuals\n',
    'a4,Quercus robur,2020-05-01,A,2,5,individual count,individuals\n',
    'a5,Pinus pinea,2020-05-01,B,1,9,individual count,individuals\n',
    'a6,Pinus pinea,2020-05-01,B,1,9,individual count,individuals\n',
    'a7,Quercus robur,2020-05-01,,1,5,individual count,individuals\n'),
  biological=paste0('source_id,scientificName,date,locality,specimen,type,value,unit\n',
    'b1,Pinus pinea,2020-05-02,B,specimen-1,length,10,cm\n',
    'b2,Pinus pinea,2020-05-02,B,specimen-1,length,10,cm\n',
    'b3,Pinus pinea,2020-05-02,B,specimen-1,length,11,cm\n',
    'b4,Pinus pinea,2020-05-02,B,specimen-2,length,10,cm\n',
    'b5,Pinus pinea,2020-05-02,B,specimen-1,mass,10,g\n',
    'b6,Pinus pinea,2020-05-02,B,specimen-1,length,10,m\n'),
  environmental=paste0('source_id,date,station,depth_m,temperature_C,salinity_psu\n',
    'e1,2020-05-03,C,0,20,35\n',
    'e2,2020-05-03,C,0,20,35\n',
    'e3,2020-05-03,C,0,21,35\n',
    'e4,2020-05-03,C,10,20,35\n',
    'e5,2020-05-03,,0,20,35\n',
    'e6,2020-05-03,C,0,,35\n'))
paths<-vapply(texts,function(text){path<-tempfile(fileext=".csv");writeBin(charToRaw(text),path);path},character(1))
v<-register_input(unname(paths),list(title="Synthetic scientific duplicate comparison - three profiles"),repo,
  original_names=paste0(names(texts),"-scientific-demo.csv"))
cfg<-save_configuration(repo,v$version_id,actor_id="demo-reviewer")
request<-prepare_date_information(repo,v$version_id,cfg$config_id)
tables<-lapply(v$resource_ids,function(id)Filter(function(t)identical(t$resource_id,id),request$preparation$tables)[[1]])
declarations<-list(
  list(table_id=tables[[1]]$table_id,profile="abundance",location_precision="locality",
    columns=list(taxon=1L,date=2L,location=3L,context=4L,values=5L,measure_type=6L,unit=7L)),
  list(table_id=tables[[2]]$table_id,profile="biological_measurement",location_precision="locality",
    columns=list(taxon=1L,date=2L,location=3L,context=4L,measure_type=5L,values=6L,unit=7L)),
  list(table_id=tables[[3]]$table_id,profile="environmental_measurement",location_precision="locality",
    columns=list(date=1L,location=2L,context=3L,values=c(4L,5L))))
cfg<-save_scientific_duplicate_declarations(repo,request,declarations,"demo-reviewer",TRUE)
before<-get_input(repo,v$version_id)$resources$sha256
op<-submit_validation_run(repo,v$version_id,cfg$config_id,"demo-reviewer","scientific-demo",0L,
  families=c("scientific_duplicates","duplicates"))
invisible(start_validation_worker(repo,op$operation_id))
deadline<-proc.time()[["elapsed"]]+180
repeat {
  refresh_validation_workers(repo)
  run<-get_validation_run(repo,op$operation_id)
  if(!run$status%in%c("queued","running"))break
  if(proc.time()[["elapsed"]]>deadline)stop("Demonstration worker timed out")
  Sys.sleep(.1)
}
stopifnot(run$status=="completed")
s<-get_validation_summary(repo,op$operation_id)
counts<-s$scientific_duplicate_counts
stopifnot(counts$assessed_rows==19L,counts$matching_groups==4L,counts$conflicting_groups==3L,
  counts$affected_rows==11L,counts$insufficient_rows==3L,counts$detected_findings==10L,
  s$duplicate_counts$repeated_groups==0L,identical(get_input(repo,v$version_id)$resources$sha256,before),
  verify_input(repo,v$version_id)$ok)
result<-do.call(rbind,lapply(Filter(function(m)m$family=="scientific_duplicates",s$mappings),function(m)
  data.frame(Profile=m$comparison$profile,Rows=m$summary$assessed_rows,Matching_groups=m$summary$matching_groups,
    Conflicting_groups=m$summary$conflicting_groups,Unique_affected_rows=m$summary$affected_rows,
    Insufficient_rows=m$summary$insufficient_rows)))
cat("Runtime:",repo$root,"\nRun:",op$operation_id,"\n")
print(result,row.names=FALSE)
cat("Exact full-row groups: 0 (source IDs differ). Scientific matches are candidates only.\n")
close_repository(repo)
reopened<-open_repository(root)
stopifnot(get_validation_summary(reopened,op$operation_id)$scientific_duplicate_counts$affected_rows==11L)
close_repository(reopened)
cat("Real background worker, per-member saved evidence, source preservation and reopen verified.\n")
