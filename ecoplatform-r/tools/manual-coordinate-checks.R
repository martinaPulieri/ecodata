# Synthetic Step 3 acceptance; never uses an existing application runtime.
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
root<-tempfile("ecodata-coordinate-checks-")
repo<-open_repository(root)
source<-file.path(root,"tmp","coordinates.csv")
writeBin(charToRaw(paste0("lat,lon,datum\n",
  "95.2,12.5,EPSG:4326\n0,0,EPSG:4326\n41.9,,EPSG:4326\n",
  "Inf,12,EPSG:4326\n41N,12,EPSG:4326\n90,180,EPSG:4326\n",
  "41,12,\n-999,12,EPSG:4326\n 41.9 ,12,EPSG:4326\n")),source)
v<-register_input(source,list(title="Synthetic coordinate checks"),repo)
cfg<-save_configuration(repo,v$version_id,actor_id="synthetic-reviewer")
r<-prepare_geographic_information(repo,v$version_id,cfg$config_id)
cfg<-save_geographic_declarations(repo,r,list(list(table_id=r$preparation$tables[[1]]$table_id,
  group_id="sampling",columns=c(latitude=0,longitude=1,crs=2),
  crs=list(mode="column",value="",evidence="Explicit datum field"),
  missing_markers=list(latitude="-999"),evidence="Synthetic field confirmation")),"synthetic-reviewer",TRUE)
out<-run_coordinate_validation(repo,v$version_id,cfg$config_id)
g<-out$groups[[1]]
stopifnot(g$population_count==9L,g$evaluated_rows==9L,
  g$rows[[1]]$checks[["GEO-04"]]$severity=="critical",
  g$rows[[2]]$checks[["GEO-04"]]$outcome=="pass",
  g$rows[[3]]$checks[["GEO-02"]]$reason=="incomplete_pair",
  g$rows[[4]]$checks[["GEO-03"]]$severity=="critical",
  g$rows[[5]]$checks[["GEO-03"]]$reason=="unsupported_format",
  g$rows[[6]]$checks[["GEO-04"]]$outcome=="pass",
  g$rows[[7]]$checks[["GEO-04"]]$reason=="missing_crs",
  g$rows[[8]]$components$latitude$status=="missing",
  g$rows[[9]]$original_values$latitude==" 41.9 ",
  g$rows[[9]]$checks[["GEO-09"]]$severity=="information",
  all(vapply(g$summary$rules,function(c)sum(unlist(c))==9L,logical(1))),
  verify_input(repo,v$version_id)$ok,nrow(list_operations(repo))==0L,
  nrow(list_configurations(repo,v$version_id))==2L)
close_repository(repo);repo<-open_repository(root)
stopifnot(identical(out,run_coordinate_validation(repo,v$version_id,cfg$config_id)))
print(data.frame(rule=names(g$summary$rules),do.call(rbind,lapply(g$summary$rules,unlist)),row.names=NULL))
cat("PASS: nine rows, exact expected outcomes, reconciled rule counts, unchanged sources, no result writes, repeatable after restart\n")
close_repository(repo)
