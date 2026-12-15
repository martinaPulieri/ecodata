geographic_key <- function(x,upper=FALSE) {
  value<-coordinate_trim(x)
  if(upper)chartr("abcdefghijklmnopqrstuvwxyz","ABCDEFGHIJKLMNOPQRSTUVWXYZ",value) else
    chartr("ABCDEFGHIJKLMNOPQRSTUVWXYZ","abcdefghijklmnopqrstuvwxyz",value)
}

geographic_rules <- function() read_validation_catalogue("geographic-consistency-1.0","geographic-consistency-1.0")

#' Prepare explicit geographic reference geometry for offline screening
#' @param layers Named list: countries (sf with unit_id), land, lakes and disputed
#'   (sf/sfc, WGS 84). Missing layers remain unavailable; empty masks are explicit.
#' @param lookup Data frame with unit_id, code and name; repeated entries retain
#'   ambiguous candidates. This is a scoped lookup, not an exhaustive ISO registry.
#' @param manifest Plain provenance including reference_id, licence and viewpoint.
#' @return Prepared geodesic reference with immutable provenance hashes. Invalid
#'   geometry is rejected; acquisition must explicitly log any derived repairs.
#' @export
prepare_geographic_reference <- function(layers,lookup,manifest) {
  for(key in c("reference_id","licence","viewpoint"))scalar_text(manifest[[key]],paste("reference",key))
  lookup_available<-!is.null(lookup)
  if(is.null(lookup))lookup<-data.frame(unit_id=character(),code=character(),name=character())
  if(!is.data.frame(lookup)||!all(c("unit_id","code","name")%in%names(lookup))||
    anyNA(lookup[,c("unit_id","code","name")]))stop("Invalid geographic lookup")
  available<-list();geographies<-list();hashes<-list();locality_indexes<-list()
  for(key in c("countries","land","lakes","disputed")) {
    layer<-layers[[key]];available[[key]]<-!is.null(layer)
    if(is.null(layer))next
    if(!inherits(layer,c("sf","sfc"))||!identical(sf::st_crs(layer)$epsg,4326L))stop("Reference geometry must declare EPSG:4326")
    if(any(!sf::st_is_valid(layer)))stop("Invalid reference geometry; logged derivation required")
    if(key=="countries") {
      if(!inherits(layer,"sf")||!"unit_id"%in%names(layer)||anyDuplicated(layer$unit_id))stop("Country geometry requires unique unit IDs")
      if(any(sf::st_is_empty(layer)))stop("Country geometry contains an empty unit")
      if(any(!lookup$unit_id%in%layer$unit_id))stop("Lookup references an unknown country unit")
      geographies$countries<-sf::st_as_s2(layer)
      geographies$country_boundaries<-s2::s2_boundary(geographies$countries)
    } else {
      geographies[[key]]<-s2::s2_union_agg(sf::st_as_s2(layer))
      if(key%in%c("land","lakes"))geographies[[paste0(key,"_boundary")]]<-s2::s2_boundary(geographies[[key]])
    }
    hashes[[key]]<-digest::digest(sf::st_as_binary(sf::st_geometry(layer)),algo="sha256")
  }
  available$lookup<-lookup_available
  for(role in grep("^disputed_[0-9]+$",names(layers),value=TRUE)) {
    layer<-layers[[role]];epsg<-as.integer(sub("disputed_","",role,fixed=TRUE))
    valid<-inherits(layer,c("sf","sfc"))&&identical(sf::st_crs(layer)$epsg,epsg)&&
      all(sf::st_is_valid(layer)%in%TRUE)&&(epsg==4326L||identical(sf::st_crs(layer)$units_gdal,"metre"))
    available[[role]]<-isTRUE(valid)
    if(isTRUE(valid))hashes[[role]]<-digest::digest(sf::st_as_binary(sf::st_geometry(layer)),algo="sha256")
  }
  for(role in grep("^places_[0-9]+$",names(layers),value=TRUE)) {
    layer<-layers[[role]];epsg<-as.integer(sub("places_","",role,fixed=TRUE))
    valid<-inherits(layer,"sf")&&identical(sf::st_crs(layer)$epsg,epsg)&&
      all(c("kind","name","code")%in%names(layer))&&!anyNA(sf::st_drop_geometry(layer)[,c("kind","name","code")])&&
      all(sf::st_is_valid(layer)%in%TRUE)&&!any(sf::st_is_empty(layer))&&
      all(as.character(sf::st_geometry_type(layer))%in%c("POLYGON","MULTIPOLYGON"))&&
      (epsg==4326L||identical(sf::st_crs(layer)$units_gdal,"metre"))
    if(isTRUE(valid)&&"locality_type"%in%names(layer))valid<-geographic_locality_layer_valid(layer)
    available[[role]]<-isTRUE(valid)
    if(isTRUE(valid))hashes[[role]]<-digest::digest(list(geometry=sf::st_as_binary(sf::st_geometry(layer)),
      attributes=sf::st_drop_geometry(layer)),algo="sha256")
    if(isTRUE(valid)&&"locality_type"%in%names(layer))locality_indexes[[role]]<-prepare_locality_index(layer)
  }
  manifest$geometry_hashes<-hashes;manifest$lookup_hash<-hash_text(json_text(as.list(lookup)))
  manifest$spatial_software<-list(sf=as.character(utils::packageVersion("sf")),s2=as.character(utils::packageVersion("s2")))
  manifest$reference_hash<-hash_text(json_text(manifest))
  list(manifest=contract_copy(manifest),layers=layers,lookup=lookup,available=available,
    geographies=geographies,locality_indexes=locality_indexes,verification_files=list())
}

geographic_reference_files_ok <- function(reference) {
  failures<-character()
  for(file in reference$verification_files)if(!isTRUE(tryCatch(file.exists(file$path)&&
    identical(hash_file(file$path),file$sha256),error=function(e)FALSE)))failures<-c(failures,file$role)
  unique(failures)
}

geographic_reference_dependent <- function(check) {
  !check$reason%in%c("country_not_supplied","environment_not_supplied","locality_not_supplied")
}

#' Load and verify a pinned local geographic reference bundle without networking
#' @param root Managed local reference directory containing the pinned files.
#' @param manifest_path Explicit JSON manifest; NULL uses the installed manifest.
#' @return Prepared reference with independent per-layer availability/reasons.
#'   Missing or changed layer files disable their dependent checks. No files
#'   are downloaded, repaired or written by this function.
#' @export
load_geographic_reference <- function(root,manifest_path=NULL) {
  scalar_text(root,"reference root")
  if(is.null(manifest_path))manifest_path<-system.file("reference-manifests","geography-natural-earth-1.0.json",package="ecodata",mustWork=TRUE)
  manifest<-decode_json(paste(readLines(manifest_path,warn=FALSE),collapse="\n"))
  if(!identical(manifest$contract_version,"geographic-reference-manifest-1.0"))stop("Unsupported geographic reference manifest")
  layers<-list();files<-list();errors<-list()
  root<-normalizePath(root,winslash="/",mustWork=TRUE)
  for(product in manifest$products) {
    role<-product$role
    tryCatch({
      for(item in c(list(product$archive,product$derived),product$members)) {
        scalar_text(item$file,"reference member")
        if(grepl("(^|[/\\\\])\\.\\.([/\\\\]|$)|^[/\\\\]|:",item$file))stop("Unsafe reference member")
        path<-file.path(root,item$file)
        files[[length(files)+1L]]<-list(path=path,sha256=item$sha256,role=role)
        if(!file.exists(path)||!identical(hash_file(path),item$sha256))stop("Missing or changed reference file")
      }
      layers[[role]]<-readRDS(file.path(root,product$derived$file))
    },error=function(e){errors[[role]]<<-conditionMessage(e)})
  }
  lookup<-if(!is.null(layers$countries))geographic_lookup(layers$countries) else NULL
  if(!is.null(manifest$lookup_file)) {
    item<-manifest$lookup_file
    if(grepl("(^|[/\\\\])\\.\\.([/\\\\]|$)|^[/\\\\]|:",item$file))stop("Unsafe lookup reference member")
    path<-file.path(root,item$file)
    files[[length(files)+1L]]<-list(path=path,sha256=item$sha256,role="lookup")
    if(!file.exists(path)||!identical(hash_file(path),item$sha256)) {
      lookup<-NULL;errors$lookup<-"Missing or changed reference lookup file"
    } else lookup<-readRDS(path)
  }
  if(!is.null(lookup)&&!identical(hash_text(json_text(as.list(lookup))),manifest$lookup_hash)) {
    lookup<-NULL;errors$lookup<-"Reference lookup derivation mismatch"
  }
  ref<-prepare_geographic_reference(layers,lookup,manifest)
  ref$verification_files<-files;ref$errors<-errors
  ref
}

# Vetted attributes only: no sovereignty substitution, ISO fallback or fuzzy names.
geographic_lookup <- function(countries) {
  names_used<-c("GEOUNIT","NAME_EN","NAME","NAME_LONG","FORMAL_EN")
  rows<-lapply(seq_len(nrow(countries)),function(i){
    code<-countries$ISO_A2[[i]]
    if(is.na(code)||!grepl("^[A-Z]{2}$",code))code<-""
    labels<-unique(as.character(unlist(sf::st_drop_geometry(countries[i,intersect(names_used,names(countries)),drop=FALSE]))))
    labels<-labels[!is.na(labels)&nzchar(labels)&labels!="-99"]
    data.frame(unit_id=countries$unit_id[[i]],code=code,name=labels,stringsAsFactors=FALSE)
  })
  unique(do.call(rbind,rows))
}
