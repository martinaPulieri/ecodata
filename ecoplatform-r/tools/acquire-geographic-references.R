# Explicit reference acquisition/build tool, never called by validation.
# Usage: Rscript --vanilla tools/acquire-geographic-references.R <local-root>
# Existing raw archives are preserved. Derived outputs use a fresh build directory.
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE)
if(length(args)!=1L)stop("Supply one managed local reference root outside Dropbox")
root<-normalizePath(args[[1]],winslash="/",mustWork=TRUE)
if(grepl("(^|/)Dropbox(/|$)",root,ignore.case=TRUE))stop("Reference files must stay outside Dropbox")
products<-list(
  list(role="countries",id="ne_10m_admin_0_map_units",category="cultural",version="5.1.1",
    page="https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-0-details/"),
  list(role="land",id="ne_10m_land",category="physical",version="5.1.1",
    page="https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-land/"),
  list(role="lakes",id="ne_10m_lakes",category="physical",version="5.0.0",
    page="https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-lakes/"),
  list(role="disputed",id="ne_10m_admin_0_disputed_areas",category="cultural",version="5.1.1",
    page="https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-0-breakaway-disputed-areas/"))
build<-paste0("derived-",format(Sys.time(),"%Y%m%dT%H%M%S",tz="UTC"),"-",Sys.getpid())
dir.create(file.path(root,build))
record_file<-function(relative)list(file=relative,sha256=hash_file(file.path(root,relative)),
  bytes=unname(file.info(file.path(root,relative))$size))
layers<-list();manifest_products<-list()
for(product in products) {
  archive<-paste0(product$id,".zip");path<-file.path(root,archive)
  url<-paste0("https://naciscdn.org/naturalearth/10m/",product$category,"/",archive)
  if(!file.exists(path))utils::download.file(url,path,mode="wb",quiet=TRUE)
  entries<-utils::unzip(path,list=TRUE)
  check_archive_entries(entries)
  if(any(grepl("[/\\\\:]",entries$Name))||any(!startsWith(entries$Name,product$id)))stop("Unexpected reference archive layout")
  folder<-file.path(build,product$id);dir.create(file.path(root,folder))
  utils::unzip(path,exdir=file.path(root,folder))
  observed<-trimws(readLines(file.path(root,folder,paste0(product$id,".VERSION.txt")),warn=FALSE))
  if(!identical(observed,product$version))stop("Reference release differs from approved pin")
  x<-sf::read_sf(file.path(root,folder,paste0(product$id,".shp")))
  if(!identical(sf::st_crs(x)$epsg,4326L))stop("Unexpected reference CRS")
  validity<-sf::st_is_valid(x,reason=TRUE)
  invalid<-which(validity!="Valid Geometry")
  if(length(invalid))x<-sf::st_make_valid(x)
  if(any(!sf::st_is_valid(x)))stop("Reference derivation remains invalid")
  if(product$role=="countries") {
    required<-c("NE_ID","ISO_A2","GEOUNIT","NAME_EN","NAME","NAME_LONG","FORMAL_EN","TYPE","FCLASS_ISO")
    if(any(!required%in%names(x)))stop("Reference country attributes changed")
    x<-x[,required];x$unit_id<-paste0("NE:",x$NE_ID)
  } else x<-sf::st_geometry(x)
  derived<-file.path(build,paste0(product$role,".rds"));saveRDS(x,file.path(root,derived),version=3)
  layers[[product$role]]<-x
  manifest_products[[length(manifest_products)+1L]]<-list(role=product$role,product=product$id,
    publisher="Natural Earth",source_url=product$page,download_url=url,
    advertised_release=product$version,observed_release=observed,retrieved_at=utc_now(),
    archive=record_file(archive),members=lapply(file.path(folder,entries$Name),record_file),
    derived=record_file(derived),feature_count=length(sf::st_geometry(x)),crs="EPSG:4326",
    derivation=list(method=if(length(invalid))"sf::st_make_valid with default s2 rebuild; attributes selected" else "No geometry repair; attributes selected",
      invalid_source_features=as.list(invalid),source_validity_reasons=as.list(validity[invalid]),
      sf_version=as.character(utils::packageVersion("sf")),s2_version=as.character(utils::packageVersion("s2")),
      external_software=as.list(sf::sf_extSoftVersion()),result_valid=TRUE))
}
lookup<-geographic_lookup(layers$countries)
lookup_file<-file.path(build,"country-lookup.rds");saveRDS(lookup,file.path(root,lookup_file),version=3)
manifest<-list(contract_version="geographic-reference-manifest-1.0",reference_id="geography-natural-earth-1.0",
  licence="Public domain",licence_url="https://www.naturalearthdata.com/about/terms-of-use/",
  viewpoint="Natural Earth default de facto; disputed-area mask applied",scale="1:10,000,000",
  spatial_coverage="Global cartographic coverage; omitted small features possible",
  temporal_coverage="Pinned modern reference snapshot; historical territorial status unavailable",
  created_at=utc_now(),products=manifest_products,lookup_hash=hash_text(json_text(as.list(lookup))),
  lookup_file=record_file(lookup_file),lookup_policy="ISO_A2 only; -99 excluded; explicit GEOUNIT/NAME_EN/NAME/NAME_LONG/FORMAL_EN aliases; no sovereignty substitution",
  limitations=as.list(c("coarse_screening","omitted_small_islands_and_lakes","known_coastline_limitations_northern_Russia_and_southern_Chile",
    "no_EEZ_or_historical_boundary_assessment","ambiguous_codes_and_names_unresolved",
    "observed_land_polygon_near_zero_coordinates")))
# Prove the derived geometry is usable before publishing its small manifest.
invisible(prepare_geographic_reference(layers,lookup,manifest))
dir.create("inst/reference-manifests",recursive=TRUE,showWarnings=FALSE)
target<-"inst/reference-manifests/geography-natural-earth-1.0.json"
writeLines(jsonlite::prettify(json_text(manifest)),target,useBytes=TRUE)
verified<-load_geographic_reference(root,target)
stopifnot(all(unlist(verified$available)))
cat("PASS: pinned archives, member hashes, logged repairs, derived hashes and offline reload\n")
cat("Manifest:",normalizePath(target,winslash="/"),"\n")
print(vapply(manifest_products,function(p)p$feature_count,numeric(1)))
