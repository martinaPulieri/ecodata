# RF11 candidates only: exact configured context/value comparisons, never repair.
scientific_duplicate_rules <- function() read_validation_catalogue("scientific-duplicates-1.5",c("scientific-duplicates-1.0","scientific-duplicates-1.1","scientific-duplicates-1.2","scientific-duplicates-1.3","scientific-duplicates-1.4","scientific-duplicates-1.5"))
freeze_scientific_duplicate_rules <- function() catalogue_snapshot(scientific_duplicate_rules())

empty_scientific_duplicate_summary <- function() list(assessed_rows=0L,comparison_ready_rows=0L,
  matching_groups=0L,matching_rows=0L,conflicting_groups=0L,conflicting_rows=0L,unassessed_conflict_groups=0L,
  coordinate_ready_rows=0L,locality_fallback_rows=0L,coordinate_matching_groups=0L,locality_only_matching_groups=0L,
  datum_unknown_rows=0L,datum_unknown_matching_groups=0L,
  affected_rows=0L,insufficient_rows=0L,additional_copies=0L,detected_findings=0L,
  saved_findings=0L,saved_members=0L,omitted_findings=0L,omitted_members=0L)

scientific_columns <- function(profile,columns,width) {
  contract_enum(profile,c("abundance","biological_measurement","environmental_measurement"),"scientific duplicate profile")
  roles<-c("taxon","date","time","location","latitude","longitude","datum","context","measure_type","unit","values")
  if(!is.list(columns)||is.null(names(columns))||anyDuplicated(names(columns))||any(!names(columns)%in%roles))
    stop("Invalid scientific comparison column roles")
  columns<-lapply(columns,function(p){
    p<-unlist(p,use.names=FALSE)
    if(is.null(p))p<-numeric()
    if(!is.numeric(p)||anyNA(p)||any(!is.finite(p)|p<0|p!=floor(p)|p>=width))stop("Scientific column is outside the source table")
    as.integer(p)
  })
  for(role in c("date","location","values"))if(!length(columns[[role]]))stop("Select scientific ",role," columns")
  if(profile!="environmental_measurement"&&length(columns$taxon)!=1L)stop("Select one scientific taxon column")
  if(profile=="environmental_measurement"&&length(columns$taxon))stop("Environmental comparison does not select a taxon")
  if(anyDuplicated(unlist(columns,use.names=FALSE)))stop("Scientific comparison columns cannot be reused across roles")
  if(length(columns$latitude)||length(columns$longitude)||length(columns$datum)){
    if(length(columns$latitude)!=1L||length(columns$longitude)!=1L)stop("Select one latitude and longitude column together")
    if(length(columns$datum)>1L)stop("Select at most one coordinate datum column")
  }
  columns[roles[roles%in%names(columns)]]
}

scientific_missing <- function(values,markers) grepl("^[\\h\\v]*$",values,perl=TRUE)|values%in%markers

scientific_equal_buckets <- function(data,rows,positions,cancelled) {
  if(!length(rows))return(list())
  classes<-seq_along(rows)
  repeated<-find_exact_repeated_rows(data[rows,positions+1L,drop=FALSE],cancelled)$groups
  for(g in repeated){
    if(cancelled())read_stop("cancelled","Scientific spatial comparison cancelled")
    classes[g]<-g[[1]]
  }
  unname(split(rows,factor(classes,levels=unique(classes))))
}

# Available latitude/longitude must still constrain candidates when a datum is
# unknown. Reference uncertainty is distinct from a missing coordinate pair.
scientific_coordinate_buckets <- function(data,known,spatial,datum_ready,cancelled,max_members) {
  groups<-list();precisions<-character();fallback<-list();members<-0
  add<-function(g,precision){
    if(cancelled())read_stop("cancelled","Scientific spatial comparison cancelled")
    cost<-if(length(g)>1L)length(g) else 0L
    if(members+cost>max_members)read_stop("limited","Coordinate fallback candidate membership quota exceeded; no partial scientific findings retained")
    members<<-members+cost;groups[[length(groups)+1L]]<<-g
    precisions[[length(precisions)+1L]]<<-precision
  }
  for(pair in scientific_equal_buckets(data,known,spatial[1:2],cancelled)){
    if(length(spatial)==2L){add(pair,"coordinates");fallback[[length(fallback)+1L]]<-pair;next}
    refs<-scientific_equal_buckets(data,pair[datum_ready[pair]],spatial[[3]],cancelled)
    unknown<-pair[!datum_ready[pair]]
    for(ref in refs)add(ref,"coordinates")
    if(length(unknown)){
      if(length(refs)){
        if(members+sum(lengths(refs))+as.double(length(unknown))*length(refs)>max_members)
          read_stop("limited","Coordinate fallback candidate membership quota exceeded; no partial scientific findings retained")
        for(ref in refs){g<-c(ref,unknown);add(g,"coordinates_datum_unknown");fallback[[length(fallback)+1L]]<-g}
      } else {add(unknown,"coordinates_datum_unknown");fallback[[length(fallback)+1L]]<-unknown}
    } else fallback<-c(fallback,refs)
  }
  list(groups=groups,precisions=precisions,fallback=fallback)
}

# Missing spatial evidence is not an equivalence relation: A may match an
# unknown location and that unknown location may match B, while A differs from B.
# Keep known tuples separate, preserving precise subgroups as well as explicitly
# weaker fallback groups. Bound expansion before constructing repeated members.
scientific_spatial_groups <- function(data,rows,key,spatial,coordinate_ready,cancelled,max_members=1000000L,datum_ready=rep(TRUE,nrow(data))) {
  groups<-list();precisions<-character();members<-0
  check<-function(){if(cancelled())read_stop("cancelled","Scientific spatial comparison cancelled")}
  append_group<-function(group,precision){
    check();if(length(group)<2L)return(invisible(NULL))
    if(members+length(group)>max_members)read_stop("limited","Coordinate fallback candidate membership quota exceeded; no partial scientific findings retained")
    members<<-members+length(group);groups[[length(groups)+1L]]<<-sort(group)
    precisions[[length(precisions)+1L]]<<-precision
  }
  broad<-find_exact_repeated_rows(data[rows,key+1L,drop=FALSE],cancelled)$groups
  for(g in broad){
    check();g<-rows[g]
    if(!length(spatial)){append_group(g,"locality_only");next}
    known<-g[coordinate_ready[g]];unknown<-g[!coordinate_ready[g]]
    buckets<-list()
    if(length(known)){
      coordinate_buckets<-scientific_coordinate_buckets(data,known,spatial,datum_ready,cancelled,max_members-members)
      for(i in seq_along(coordinate_buckets$groups))append_group(coordinate_buckets$groups[[i]],coordinate_buckets$precisions[[i]])
      buckets<-coordinate_buckets$fallback
    }
    if(length(unknown)){
      if(length(buckets)){
        if(members+sum(lengths(buckets))+as.double(length(unknown))*length(buckets)>max_members)
          read_stop("limited","Coordinate fallback candidate membership quota exceeded; no partial scientific findings retained")
        for(bucket in buckets)append_group(c(bucket,unknown),"locality_only")
      } else append_group(unknown,"locality_only")
    }
  }
  check();list(groups=groups,precisions=precisions)
}

#' Find candidates sharing explicitly selected scientific information
#'
#' RF11: exact decoded text comparisons within one table. Matching subgroups may
#' also belong to a conflicting context group; affected_rows counts their union.
#' Missing essential values are never used as positive matching evidence. Original
#' data are neither converted nor changed, and candidates do not prove identity.
#' @param data Data frame of decoded non-NA character columns.
#' @param profile abundance, biological_measurement or environmental_measurement.
#' @param columns Named list of zero-based column positions. date, location and
#'   values are required; biological profiles also require one taxon column.
#'   time, context, measure_type and unit are optional distinguishing fields.
#'   Optional latitude and longitude each select one column and must be paired;
#'   datum optionally selects one reference column. Complete coordinate pairs
#'   must agree alongside location. Missing pairs fall back to location with
#'   locality_only precision. A missing selected datum retains coordinate
#'   constraints with coordinates_datum_unknown precision. Comparisons are exact
#'   text; zero is retained and no coordinate/CRS conversion is performed.
#'   time can bind a separate time column or split hour/minute/second components;
#'   selected blank times are insufficient, and no time or timezone conversion is
#'   performed. A combined timestamp is selected once, under date. Multiple
#'   value columns support wide measurement tables. Positions cannot be reused.
#' @param missing_markers Explicit exact text markers; blank/whitespace-only
#'   selected fields always lack context. Literal NA is otherwise retained.
#' @param cancelled Cooperative cancellation callback; no partial result returned.
#' @param assess_conflicts Whether differing values in shared context are assessed
#'   as possible conflicts. Direct calls retain TRUE for compatibility. Managed
#'   runs require an explicitly confirmed observation-unit context; otherwise
#'   differing groups are counted as unassessed without conflict findings.
#' @return matches and conflicts as lists of one-based source-row numbers,
#'   insufficient as row numbers, coverage/group/unique affected-row counts and
#'   aligned match_precisions/conflict_precisions. Precise and fallback groups
#'   may overlap; differing known coordinate tuples are never merged. Candidate
#'   membership expansion is limited to one million per grouping pass.
#' @export
find_scientific_duplicates <- function(data,profile,columns,missing_markers=character(),cancelled=function()FALSE,assess_conflicts=TRUE) {
  if(!is.data.frame(data)||ncol(data)<1L||any(!vapply(data,function(v)is.character(v)&&!anyNA(v),logical(1))))
    stop("Scientific comparisons require non-NA decoded character columns")
  columns<-scientific_columns(profile,columns,ncol(data))
  contract_texts(missing_markers,"scientific missing markers",TRUE)
  cancel<-function(){if(cancelled())read_stop("cancelled","Scientific duplicate check cancelled")};cancel()
  spatial_roles<-c("latitude","longitude","datum")
  spatial<-unlist(columns[intersect(names(columns),spatial_roles)],use.names=FALSE)
  context<-unlist(columns[setdiff(names(columns),c("values",spatial_roles))],use.names=FALSE)
  selected<-c(context,columns$values)
  bad<-rep(FALSE,nrow(data))
  for(position in selected){cancel();bad<-bad|scientific_missing(data[[position+1L]],missing_markers)}
  ready<-which(!bad)
  coordinate_ready<-rep(length(spatial)>0L,nrow(data))
  for(position in unlist(columns[c("latitude","longitude")],use.names=FALSE)){
    cancel();coordinate_ready<-coordinate_ready&!scientific_missing(data[[position+1L]],missing_markers)
  }
  datum_ready<-rep(TRUE,nrow(data))
  if(length(columns$datum))datum_ready<-!scientific_missing(data[[columns$datum[[1]]+1L]],missing_markers)
  matching<-scientific_spatial_groups(data,ready,c(context,columns$values),spatial,coordinate_ready,cancelled,datum_ready=datum_ready)
  contexts<-scientific_spatial_groups(data,ready,context,spatial,coordinate_ready,cancelled,datum_ready=datum_ready)
  classes<-seq_len(nrow(data))
  equal_values<-find_exact_repeated_rows(data[ready,columns$values+1L,drop=FALSE],cancelled)$groups
  for(group in equal_values){cancel();classes[ready[group]]<-ready[group[[1]]]}
  conflict_index<-which(vapply(contexts$groups,function(group){cancel();length(unique(classes[group]))>1L},logical(1)))
  conflicts<-contexts$groups[conflict_index];conflict_precisions<-contexts$precisions[conflict_index]
  unassessed<-if(isTRUE(assess_conflicts))0L else length(conflicts)
  if(!isTRUE(assess_conflicts)){conflicts<-list();conflict_precisions<-character()}
  matches<-matching$groups
  matching_rows<-unique(unlist(matches,use.names=FALSE));conflicting_rows<-unique(unlist(conflicts,use.names=FALSE))
  s<-empty_scientific_duplicate_summary();s$unassessed_conflict_groups<-unassessed;s$assessed_rows<-nrow(data);s$comparison_ready_rows<-length(ready)
  s$matching_groups<-length(matches);s$matching_rows<-length(matching_rows)
  s$coordinate_ready_rows<-sum(coordinate_ready[ready]);s$locality_fallback_rows<-length(ready)-s$coordinate_ready_rows
  s$coordinate_matching_groups<-sum(matching$precisions!="locality_only")
  s$locality_only_matching_groups<-sum(matching$precisions=="locality_only")
  s$datum_unknown_rows<-sum(coordinate_ready[ready]&!datum_ready[ready])
  s$datum_unknown_matching_groups<-sum(matching$precisions=="coordinates_datum_unknown")
  s$conflicting_groups<-length(conflicts);s$conflicting_rows<-length(conflicting_rows)
  s$affected_rows<-length(union(matching_rows,conflicting_rows));s$insufficient_rows<-sum(bad)
  s$additional_copies<-sum(lengths(matches)-1L)
  s$detected_findings<-length(matches)+length(conflicts)+sum(bad)
  cancel();list(matches=matches,conflicts=conflicts,insufficient=which(bad),summary=s,
    match_precisions=matching$precisions,conflict_precisions=conflict_precisions)
}
