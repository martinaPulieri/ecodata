# Run from ecoplatform-r/. Creates a NEW synthetic runtime and never alters
# an existing source/runtime. Set ECODATA_EXACT_DEMO_ROOT to retain a chosen path.
extra_library <- Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra_library)) .libPaths(c(extra_library,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
root <- Sys.getenv("ECODATA_EXACT_DEMO_ROOT",unset=tempfile("ecodata-exact-demo-"))
if(dir.exists(root))stop("Choose a new demonstration runtime path")
repo <- open_repository(root)
path <- tempfile(fileext=".csv")
writeBin(charToRaw(paste0('source_id,scientificName,date,locality,value\n',
  '01,Quercus robur,2020-05-01,Station A,5\n',
  '01,Quercus robur,2020-05-01,Station A,5\n',
  '02,Quercus robur,2020-05-01,Station A,5\n',
  '03,Pinus pinea,2020-05-02,Station B,7\n',
  '03,Pinus pinea,2020-05-02,Station B,7\n',
  '03,Pinus pinea,2020-05-02,Station B,7\n',
  '03,Pinus pinea,2020-05-02,Station B,7.0\n',
  '03,Pinus pinea,2020-05-02,Station B," 7"\n',
  '04,Pinus pinea,2020-05-02,Station B,NA\n',
  '04,Pinus pinea,2020-05-02,Station B,\n')),path)
v <- register_input(path,list(title="Synthetic exact repeated-row demonstration"),repo,
  original_names="exact-repeated-rows-demo.csv")
cfg <- save_configuration(repo,v$version_id,actor_id="demo-reviewer")
op <- submit_validation_run(repo,v$version_id,cfg$config_id,"demo-reviewer","exact-row-demo",
  0L,families="duplicates")
start_validation_worker(repo,op$operation_id)
deadline <- proc.time()[["elapsed"]]+90
repeat {
  refresh_validation_workers(repo)
  run <- get_validation_run(repo,op$operation_id)
  if(!run$status%in%c("queued","running"))break
  if(proc.time()[["elapsed"]]>deadline)stop("Demonstration worker timed out")
  Sys.sleep(.1)
}
stopifnot(run$status=="completed")
counts <- get_validation_summary(repo,op$operation_id)$duplicate_counts
stopifnot(counts$evaluated_rows==10L,counts$repeated_groups==2L,
  counts$affected_rows==5L,counts$additional_copies==3L,verify_input(repo,v$version_id)$ok)
groups <- query_validation_details(repo,op$operation_id,"duplicates")$records
stopifnot(identical(lapply(groups,function(g)as.integer(unlist(g$row_numbers))),list(c(1L,2L),c(4L,5L,6L))))
cat("Runtime:",repo$root,"\nRun:",op$operation_id,"\n")
print(unlist(counts))
print(data.frame(Group=seq_along(groups),Rows=vapply(groups,function(g)paste(unlist(g$row_numbers),collapse=", "),character(1))))
close_repository(repo)
reopened <- open_repository(root)
stopifnot(get_validation_summary(reopened,op$operation_id)$duplicate_counts$affected_rows==5L)
close_repository(reopened)
cat("Real background worker, saved groups, source preservation and reopen verified.\n")
