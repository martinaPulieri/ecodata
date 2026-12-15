# Explicit acquisition/build; never run from validation or a Shiny render.
# Rscript --vanilla tools/build-italy-veneto-references.R <new-local-root> <source-archive-folder> [base-reference-root]
# Supply the pinned archives from italy-veneto-sources-1.1.json. No networking.
extra<-Sys.getenv("ECODATA_R_LIBRARY")
if(nzchar(extra)).libPaths(c(extra,.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE)
if(!length(args)%in%c(2L,3L))stop("Supply a new local root, source archive folder and optional existing base reference root")
root<-normalizePath(args[[1]],winslash="/",mustWork=FALSE)
if(grepl("^//|(^|/)(Dropbox|OneDrive[^/]*)(/|$)",root,ignore.case=TRUE))stop("Reference files require local non-synchronised storage")
if(dir.exists(root))stop("Reference root already exists; preserve the immutable bundle and choose a new root")
target_root<-root
root<-paste0(target_root,"-build-",Sys.getpid())
if(dir.exists(root))stop("Build staging directory already exists")
sources<-decode_json(paste(readLines("inst/reference-manifests/italy-veneto-sources-1.1.json"),collapse="\n"))
for(s in sources$sources)if(!file.exists(file.path(args[[2]],s$file))||
  !identical(hash_file(file.path(args[[2]],s$file)),s$sha256))stop(paste("Missing or changed pinned archive",s$file))
dir.create(root,recursive=TRUE);dir.create(file.path(root,"sources"));dir.create(file.path(root,"derived"))
record<-function(file)list(file=file,sha256=hash_file(file.path(root,file)),bytes=unname(file.info(file.path(root,file))$size))
source_members<-list();repair_log<-list()
read_source<-function(id,pattern) {
  paths<-list.files(file.path(root,"sources",id),pattern=pattern,recursive=TRUE,full.names=TRUE)
  if(length(paths)!=1L)stop(paste("Unexpected source layer",id,pattern))
  # ARPAV SHAPE-ZIP DBF strings use the Windows encoding in its CST sidecar.
  x<-sf::read_sf(paths,options=if(id=="arpav-water")"ENCODING=ISO-8859-1" else character())
  bad<-which(!sf::st_is_valid(x))
  repair_log[[basename(paths)]]<<-as.list(bad)
  if(length(bad))x<-sf::st_make_valid(x)
  if(any(!sf::st_is_valid(x))||any(sf::st_is_empty(x)))stop("Unusable source polygons")
  x
}
for(s in sources$sources) {
  copied<-file.path("sources",s$file);stopifnot(file.copy(file.path(args[[2]],s$file),file.path(root,copied)))
  entries<-utils::unzip(file.path(root,copied),list=TRUE);check_archive_entries(entries)
  folder<-file.path(root,"sources",s$id);dir.create(folder)
  utils::unzip(file.path(root,copied),exdir=folder)
  files<-entries$Name[!file.info(file.path(folder,entries$Name))$isdir]
  source_members<-c(source_members,list(record(copied)),lapply(file.path("sources",s$id,files),record))
}
admin<-prepare_italian_administrative_areas(read_source("istat-2026","^Com.*[.]shp$"),
  read_source("istat-2026","^ProvCM.*[.]shp$"),read_source("istat-2026","^Reg.*[.]shp$"))
lagoons<-prepare_veneto_lagoons(read_source("arpav-water","[.]shp$"))
lagoons<-replace_venice_lagoon_extent(lagoons,read_source("arpav-transition","[.]shp$"))
products<-list()
for(epsg in c(4326L,3003L,3004L)) {
  a<-transform_locality_reference(admin,epsg);l<-transform_locality_reference(lagoons,epsg)
  layer<-rbind(a$layer,l$layer)
  if(!geographic_locality_layer_valid(layer))stop("Prepared locality attributes invalid")
  role<-paste0("places_",epsg);derived<-file.path("derived",paste0(role,".rds"))
  saveRDS(layer,file.path(root,derived),version=3)
  products[[length(products)+1L]]<-list(role=role,publisher="ISTAT; ARPAV",
    source_release="ISTAT 2026-01-01; ARPAV WFS 2026-12-11; Venice transitional extent revision 2026-12-14",
    locality_types=as.list(unique(layer$locality_type)),feature_count=nrow(layer),crs=paste0("EPSG:",epsg),
    archive=record("sources/istat-2026.zip"),members=source_members,derived=record(derived),
    operations=c(a$operations,l$operations),repairs=repair_log)
}
manifest<-list(contract_version="geographic-reference-manifest-1.0",reference_id=sources$reference_id,
  licence="ISTAT CC BY 4.0; ARPAV CC BY 3.0; base layers retain their original licences",
  viewpoint="Statistical administrative boundaries; CTR lagoon surfaces except Venice parent, which uses the reviewed union of fourteen ARPAV transitional waterbodies; no legal or certified historical shoreline authority",
  sources=sources$sources,created_at=utc_now(),products=products,
  software=list(sf=as.character(utils::packageVersion("sf")),external=as.list(sf::sf_extSoftVersion())),
  historical_suitability=sources$historical_suitability,
  limitations=list("generalised_administrative_boundaries","reference_accuracy_not_uniformly_known",
    "other_lagoon_surface_coverage_not_complete_ecological_extent","later_geometry_not_certified_2011_shoreline",
    "2011_review_applies_to_venice_parent_lagoon_screening_only"))
if(length(args)==3L) {
  base<-normalizePath(args[[3]],winslash="/",mustWork=TRUE)
  path<-file.path(base,"geographic-reference-manifest.json")
  if(!file.exists(path))path<-system.file("reference-manifests","geography-natural-earth-1.0.json",package="ecodata",mustWork=TRUE)
  verified<-load_geographic_reference(base,path)
  if(length(geographic_reference_files_ok(verified)))stop("Base reference integrity failed")
  base_manifest<-decode_json(paste(readLines(path),collapse="\n"))
  copy_record<-function(item){
    if(is.null(item))return(NULL)
    # Verify safe relative paths before reading/copying outside the build root.
    if(grepl("(^|[/\\\\])\\.\\.([/\\\\]|$)|^[/\\\\]|:",item$file))stop("Unsafe base reference path")
    target<-file.path("base",item$file);dir.create(dirname(file.path(root,target)),recursive=TRUE,showWarnings=FALSE)
    stopifnot(file.copy(file.path(base,item$file),file.path(root,target),overwrite=FALSE)||file.exists(file.path(root,target)))
    if(!identical(hash_file(file.path(root,target)),item$sha256))stop("Copied base reference integrity failed")
    item$file<-target;item
  }
  for(p in base_manifest$products)if(!grepl("^places_",p$role)) {
    p$archive<-copy_record(p$archive);p$derived<-copy_record(p$derived);p$members<-lapply(p$members,copy_record)
    manifest$products[[length(manifest$products)+1L]]<-p
  }
  if(!is.null(base_manifest$lookup_file)){manifest$lookup_file<-copy_record(base_manifest$lookup_file);manifest$lookup_hash<-base_manifest$lookup_hash}
  manifest$base_reference<-base_manifest$reference_id
}
target<-file.path(root,"geographic-reference-manifest.json")
writeLines(jsonlite::prettify(json_text(manifest)),target,useBytes=TRUE)
verified<-load_geographic_reference(root,target)
stopifnot(all(vapply(paste0("places_",c(4326,3003,3004)),function(role)isTRUE(verified$available[[role]]),logical(1))))
stopifnot(file.rename(root,target_root))
cat("PASS: immutable locality bundle",target_root,"\n",nrow(admin),"administrative areas;",nrow(lagoons),"named lagoon/waterbody surfaces\n")
