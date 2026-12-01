geography_execution_fixture <- function(repo,text="lat,lon,code,habitat,u\n2,2,AA,land,100\n95,12,AA,land,100\n2,12,AA,sea,0\n") {
  f<-full_fixture(repo,write_fixture(text))
  r<-prepare_geographic_information(repo,f$v$version_id,f$cfg$config_id)
  d<-list(table_id=r$preparation$tables[[1]]$table_id,group_id="sampling",
    columns=c(latitude=0,longitude=1,country_code=2,environment=3,uncertainty=4),
    crs=list(mode="table",value="EPSG:4326",evidence="Source datum"),evidence="Confirmed geographic roles",
    environment_values=list(marine="sea",terrestrial="land"))
  f$cfg<-save_geographic_declarations(repo,r,list(d),"tester",TRUE)
  f
}

geography_reference_fixture <- function() {
  ref<-synthetic_geographic_reference();root<-tempfile("geography-reference-");dir.create(root)
  countries<-ref$layers$countries;countries$ISO_A2<-countries$code;countries$GEOUNIT<-countries$name
  ref$layers$countries<-countries
  products<-lapply(names(ref$layers),function(role){
    raw<-paste0(role,".source");derived<-paste0(role,".rds")
    writeBin(charToRaw(paste("Immutable reference",role)),file.path(root,raw))
    saveRDS(ref$layers[[role]],file.path(root,derived))
    list(role=role,archive=list(file=raw,sha256=hash_file(file.path(root,raw))),members=list(),
      derived=list(file=derived,sha256=hash_file(file.path(root,derived))))
  })
  lookup<-geographic_lookup(countries);saveRDS(lookup,file.path(root,"lookup.rds"))
  manifest<-list(contract_version="geographic-reference-manifest-1.0",reference_id="synthetic-execution-1.0",
    licence="Synthetic",viewpoint="synthetic",products=products,
    lookup_hash=hash_text(json_text(as.list(lookup))),lookup_file=list(file="lookup.rds",sha256=hash_file(file.path(root,"lookup.rds"))))
  path<-file.path(root,"manifest.json");writeLines(json_text(manifest),path)
  list(root=root,path=path,manifest=manifest)
}
