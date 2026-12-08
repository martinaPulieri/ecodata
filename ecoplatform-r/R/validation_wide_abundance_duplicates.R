# Wide comparisons keep the source matrix intact; headers supply taxon identity.
validate_wide_abundance <- function(comparison,data,headers=names(data)) {
  if(!identical(comparison$profile,"abundance")||!identical(comparison$layout,"wide"))stop("Select the wide abundance layout")
  roles<-c("date","time","location","replica","context","measure_type","unit","values","latitude","longitude","easting","northing","datum")
  columns<-comparison$columns
  if(!is.list(columns)||is.null(names(columns))||anyDuplicated(names(columns))||any(!names(columns)%in%roles))stop("Invalid wide abundance column roles")
  columns<-lapply(columns,function(p){
    p<-unlist(p,use.names=FALSE)
    if(!is.numeric(p)||anyNA(p)||any(!is.finite(p)|p<0|p!=floor(p)|p>=ncol(data))||anyDuplicated(p))stop("Wide abundance column is outside the source table")
    as.integer(p)
  })
  if(anyDuplicated(unlist(columns,use.names=FALSE)))stop("Wide scientific comparison columns cannot be reused across roles")
  for(role in c("date","location","values"))if(!length(columns[[role]]))stop("Select wide abundance ",role," columns")
  contract_enum(comparison$replica_presence,c("columns","none"),"replica declaration")
  if(identical(comparison$replica_presence,"columns")&&!length(columns$replica))stop("Select replica fields")
  if(identical(comparison$replica_presence,"none")&&length(columns$replica))stop("No replica declaration conflicts with selected replica fields")
  for(key in c("constant_unit","constant_crs")){
    if(is.null(comparison[[key]]))comparison[[key]]<-""
    if(!is.character(comparison[[key]])||length(comparison[[key]])!=1L||is.na(comparison[[key]]))stop("Invalid ",key)
  }
  if(!length(columns$unit)&&!nzchar(trimws(comparison$constant_unit)))stop("Select a unit column or declare a constant unit")
  if(length(columns$unit)&&nzchar(comparison$constant_unit))stop("Choose unit fields or a constant unit, not both")
  kind<-comparison$coordinate_type
  contract_enum(kind,c("none","geographic","projected"),"coordinate type")
  pair<-switch(kind,geographic=c("latitude","longitude"),projected=c("easting","northing"),character())
  spatial<-c("latitude","longitude","easting","northing")
  if(any(lengths(columns[intersect(names(columns),setdiff(spatial,pair))])>0L))stop("Coordinate fields do not match the coordinate type")
  if(length(pair)&&any(vapply(pair,function(k)length(columns[[k]])!=1L,logical(1))))stop("Select one complete coordinate pair")
  if(length(columns$datum)>1L||(!length(pair)&&(length(columns$datum)||nzchar(comparison$constant_crs))))stop("Reference system requires a coordinate pair")
  if(length(columns$datum)&&nzchar(comparison$constant_crs))stop("Choose a reference field or a constant CRS, not both")
  taxa<-headers[columns$values+1L]
  if(any(!nzchar(trimws(taxa)))||anyDuplicated(taxa))stop("Selected taxon headers are blank or repeated; disambiguate the mapping")
  comparison$columns<-columns
  comparison
}

find_wide_abundance_duplicates <- function(data,comparison,cancelled=function()FALSE) {
  comparison<-validate_wide_abundance(comparison,data)
  columns<-comparison$columns
  # The shared spatial grouper compares exact strings, never latitude ranges or
  # numeric values. Its pair slots can therefore carry projected X/Y positions.
  selected<-columns[intersect(names(columns),c("date","time","location","measure_type","unit","values"))]
  selected$context<-unlist(columns[c("replica","context")],use.names=FALSE)
  pair<-switch(comparison$coordinate_type,geographic=c("latitude","longitude"),projected=c("easting","northing"),character())
  if(length(pair)){
    selected$latitude<-columns[[pair[[1]]]];selected$longitude<-columns[[pair[[2]]]]
    if(length(columns$datum))selected$datum<-columns$datum else {
      # A server-owned temporary reference column carries only a confirmed
      # constant, or missing-reference uncertainty. It never enters source data.
      selected$datum<-ncol(data);data[[ncol(data)+1L]]<-rep(comparison$constant_crs,nrow(data))
    }
  }
  find_scientific_duplicates(data,"environmental_measurement",selected,
    as.character(unlist(comparison$missing_markers,use.names=FALSE)),cancelled,isTRUE(comparison$assess_conflicts))
}
