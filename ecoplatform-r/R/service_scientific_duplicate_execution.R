scientific_duplicate_checks <- function(m,rules) lapply(names(rules$rules),function(id){
  blocked<-identical(id,"DUP-03")&&identical(m$assess_conflicts,FALSE)
  list(rule_id=id,rule_version=rules$rules[[id]]$version,table_id=m$table_id,mapping_id=m$mapping_id,
    applicability=if(blocked||m$status%in%c("not_evaluated","unreadable"))"prerequisites_missing" else "applicable",
    execution_state=if(blocked||m$status%in%c("not_evaluated","unreadable"))"not_started" else "completed",
    population_count=m$population_count,evaluated_count=if(blocked)0L else m$evaluated_rows,unit="data rows",
    coverage=if(is.null(m$population_count))"unknown" else if(m$evaluated_rows==m$population_count)"complete" else "partial",
    affected_targets=m$summary[[switch(id,`DUP-02`="matching_rows",`DUP-03`="conflicting_rows",`DUP-04`="insufficient_rows")]],
    reason=m$reason)
})

bind_scientific_duplicate_group <- function(t,comparison,rows,index,classification,snapshot,spatial_precision=NULL) {
  id<-switch(classification,matching="DUP-02",conflicting="DUP-03",insufficient="DUP-04")
  originals<-lapply(rows,function(row)unname(as.list(vapply(t$data,function(col)col[[row]],character(1)))))
  selected<-unlist(comparison$columns,use.names=FALSE)
  missing<-if(classification=="insufficient")selected[vapply(selected,function(p)
    scientific_missing(t$data[[p+1L]][[rows[[1]]]],unlist(comparison$missing_markers,use.names=FALSE)),logical(1))] else integer()
  differing<-which(vapply(t$data,function(col)length(unique(col[rows]))>1L,logical(1)))-1L
  reason<-switch(classification,
    matching="Selected observation context and values agree exactly. Administrative or unselected fields may differ; this is a candidate, not proof of the same observation.",
    conflicting="Selected observation context agrees but selected abundance or measurement values differ. Review possible revisions or unrecorded sampling distinctions.",
    insufficient="Selected fields contain blank values or explicitly declared missing markers. This row was not compared as a scientific duplicate.")
  if(snapshot$version%in%c("scientific-duplicates-1.3","scientific-duplicates-1.4","scientific-duplicates-1.5")&&!is.null(spatial_precision)){
    reason<-paste(reason,switch(spatial_precision,
      coordinates="Locality and all selected coordinate components agree exactly. Coordinate spelling and datum are not converted or validated by this check.",
      coordinates_datum_unknown="Less precise reference: locality, latitude and longitude agree exactly, but at least one selected datum is missing. Different known coordinate pairs and datums remain separate candidates.",
      locality_only="Less precise: locality-only spatial evidence because coordinates were not selected or at least one member lacks latitude or longitude. Known differing coordinate tuples remain separate candidates."))
  } else spatial_precision<-NULL
  automatic<-identical(comparison$content_mode,"all_remaining")
  content_missing<-if(automatic)unlist(comparison$columns$values,use.names=FALSE)[vapply(unlist(comparison$columns$values,use.names=FALSE),function(p)
    any(scientific_missing(t$data[[p+1L]][rows],unlist(comparison$missing_markers,use.names=FALSE))),logical(1))] else integer()
  if(automatic)reason<-paste(switch(classification,
    matching="Confirmed sample context and all remaining recorded content agree exactly; excluded administrative IDs may differ.",
    conflicting="Confirmed sample context agrees but remaining recorded content differs; review possible conflicting records. Missing/value differences are incomplete-content differences, not proof of numeric disagreement.",
    insufficient="Essential sample context is missing or all remaining content is missing; no positive sample-content match was assigned."),
    if(length(content_missing))"Some remaining content is missing; equal recorded blanks do not establish equal underlying measurements." else "",
    if(identical(spatial_precision,"locality_only"))"Less precise: locality-only comparison because selected coordinates are missing or unavailable." else if(identical(spatial_precision,"coordinates_datum_unknown"))"Coordinates agree with an uncertain reference system." else "")
  if(identical(comparison$layout,"wide"))reason<-paste(reason,
    if(automatic)"Sample-context comparison:" else "Wide abundance sample comparison:",length(comparison$columns$values),if(automatic)"remaining content columns; selected units remain distinct." else "taxon columns; selected units remain distinct.",
    if(identical(comparison$replica_presence,"none"))"No replica information was declared; separate replicas cannot be distinguished." else "Different selected replicas always remain distinct.",
    if(identical(comparison$coordinate_type,"projected"))"Projected X/Y are compared literally; no geographic conversion." else "",
    if(nzchar(comparison$constant_unit))paste("Confirmed unit:",comparison$constant_unit) else "",
    if(nzchar(comparison$constant_crs))paste("Confirmed reference:",comparison$constant_crs) else "")
  seal_result(list(contract_version="scientific-duplicate-finding-1.0",kind="finding",family="scientific_duplicates",
    rule_id=id,rule_version=snapshot$snapshot$rules[[id]]$version,severity=snapshot$snapshot$rules[[id]]$severity,
    catalogue_sha256=snapshot$sha256,version_id=t$version_id,resource_id=t$resource_id,table_id=t$table_id,
    mapping_id=paste0(t$table_id,":scientific-duplicates"),group_id=paste0(t$table_id,":scientific:",classification,":",index),
    classification=classification,spatial_precision=spatial_precision,comparison=comparison,headers=t$schema$headers,
    row_numbers=unname(as.list(rows)),member_count=length(rows),original_rows=originals,
    row_locators=as.list(vapply(rows,function(row)row_locator(t$table_id,row),character(1))),
    original_values=lapply(originals,json_text),missing_columns=as.list(missing),missing_content_columns=as.list(content_missing),
    differing_columns=as.list(differing),reason=paste(reason,
      if(comparison$location_precision=="country"&&(is.null(spatial_precision)||spatial_precision=="locality_only"))"Country-only location is coarse evidence and cannot establish the same site." else
        "Only the selected location information is compared; matching locality labels do not establish precise spatial identity.")))
}

run_scientific_duplicate_family <- function(repo,frozen,limits,cancelled,progress=function(message)NULL) {
  snapshot<-frozen$scientific_duplicate_rules
  if(is.null(snapshot)||!snapshot$version%in%c("scientific-duplicates-1.0","scientific-duplicates-1.1","scientific-duplicates-1.2","scientific-duplicates-1.3","scientific-duplicates-1.4","scientific-duplicates-1.5")||
     !identical(hash_text(json_text(snapshot$snapshot)),snapshot$sha256))stop("Frozen scientific duplicate rules integrity mismatch")
  prepared<-read_validation_tables(repo,frozen$version_id,frozen$config_id,cancelled=cancelled,
    expected_workspace_revision=frozen$workspace_revision)
  remaining<-limits$max_output_rows
  mappings<-lapply(prepared$tables,function(t){
    if(cancelled())read_stop("cancelled","Scientific duplicate check cancelled before table")
    comparison<-scientific_duplicate_comparisons(frozen$configuration,t$table_id)
    m<-list(resource_id=t$resource_id,table_id=t$table_id,mapping_id=paste0(t$table_id,":scientific-duplicates"),
      member=t$member,status="not_evaluated",population_count=if(t$status=="complete")t$population_count else NULL,
      evaluated_rows=0L,unclassified_rows=if(t$status=="complete")t$population_count else NULL,
      summary=empty_scientific_duplicate_summary(),findings=list(),rows=list(),comparison=NULL,checks=list(),reason=t$reason)
    readable<-t$status%in%c("complete","limited")&&!is.null(t$data)&&!is.null(t$schema)
    pending<-isTRUE(t$settings_pending)||clarification_parser_pending(prepared$configuration,t$resource_id)
    valid<-length(comparison)==1L&&identical(comparison[[1]]$status,"confirmed")
    if(!readable||pending||!valid){
      if(!valid)m$reason<-"No current confirmed scientific comparison for this table; select and confirm its fields"
      if(pending)m$reason<-"Parser settings require confirmation before scientific comparisons"
      m$checks<-scientific_duplicate_checks(m,snapshot$snapshot);return(m)
    }
    comparison<-comparison[[1]];m$comparison<-comparison
    if(identical(comparison$profile,"none")){
      m$status<-"completed";m$reason<-"Scientific comparisons were explicitly disabled; exact rows and confirmed record-ID content are assessed separately."
      m$checks<-scientific_duplicate_checks(m,snapshot$snapshot)
      for(j in seq_along(m$checks)){m$checks[[j]]$applicability<-"not_applicable";m$checks[[j]]$execution_state<-"not_started"}
      return(m)
    }
    wide<-identical(comparison$layout,"wide")
    automatic<-identical(comparison$content_mode,"all_remaining")
    if(automatic&&snapshot$version!="scientific-duplicates-1.5")stop("Automatic sample content requires scientific duplicate catalogue 1.5")
    if(wide&&!snapshot$version%in%c("scientific-duplicates-1.4","scientific-duplicates-1.5"))stop("Wide abundance requires scientific duplicate catalogue 1.4 or later")
    m$assess_conflicts<-if(automatic)isTRUE(comparison$assess_conflicts) else if(snapshot$version%in%c("scientific-duplicates-1.2","scientific-duplicates-1.3","scientific-duplicates-1.4","scientific-duplicates-1.5"))isTRUE(comparison$assess_conflicts)&&length(c(comparison$columns$context,if(wide)comparison$columns$replica))>0L else TRUE
    if(!snapshot$version%in%c("scientific-duplicates-1.3","scientific-duplicates-1.4","scientific-duplicates-1.5")&&any(c("latitude","longitude","datum")%in%names(comparison$columns)))
      stop("Coordinate comparison requires scientific duplicate catalogue 1.3")
    resources<-Filter(function(r)identical(r$resource_id,t$resource_id),prepared$resources)
    if(!contract_equal(comparison$table,t$schema)||!identical(comparison$reading_hash,scientific_reading_hash(t))||
       length(resources)!=1L||!identical(comparison$source_sha256,resources[[1]]$sha256)){
      m$reason<-"Confirmed scientific source/schema/reading context changed; confirm again"
      m$checks<-scientific_duplicate_checks(m,snapshot$snapshot);return(m)
    }
    progress(paste("Comparing confirmed scientific fields:",if(is.null(t$member))t$table_id else t$member))
    if(wide){
      if(automatic){
        validated<-validate_sample_content_comparison(comparison,t$schema)
        if(!contract_equal(validated$columns,comparison$columns))stop("Frozen automatic content partition changed")
      } else validate_wide_abundance(comparison,t$data,unlist(t$schema$headers,use.names=FALSE))
      comparison$assess_conflicts<-m$assess_conflicts
    }
    found<-if(automatic)find_sample_content_duplicates(t$data,comparison,cancelled) else if(wide)find_wide_abundance_duplicates(t$data,comparison,cancelled) else find_scientific_duplicates(t$data,comparison$profile,comparison$columns,
      as.character(unlist(comparison$missing_markers,use.names=FALSE)),cancelled,assess_conflicts=m$assess_conflicts)
    m$summary<-found$summary;m$evaluated_rows<-nrow(t$data)
    m$unclassified_rows<-if(is.null(m$population_count))NULL else m$population_count-m$evaluated_rows
    save_group<-function(rows,i,classification,precision=NULL){
      if(cancelled())read_stop("cancelled","Scientific duplicate check cancelled while preparing evidence")
      if(length(rows)>remaining)return(invisible(NULL))
      m$findings[[length(m$findings)+1L]]<<-bind_scientific_duplicate_group(t,comparison,rows,i,classification,snapshot,precision)
      remaining<<-remaining-length(rows);m$summary$saved_members<<-m$summary$saved_members+length(rows)
    }
    for(i in seq_along(found$matches))save_group(found$matches[[i]],i,"matching",found$match_precisions[[i]])
    for(i in seq_along(found$conflicts))save_group(found$conflicts[[i]],i,"conflicting",found$conflict_precisions[[i]])
    for(i in seq_along(found$insufficient))save_group(found$insufficient[[i]],i,"insufficient")
    m$summary$saved_findings<-length(m$findings)
    m$summary$omitted_findings<-m$summary$detected_findings-m$summary$saved_findings
    m$summary$omitted_members<-sum(lengths(found$matches))+sum(lengths(found$conflicts))+length(found$insufficient)-m$summary$saved_members
    m$status<-if(t$status=="complete"&&m$summary$omitted_findings==0L&&m$summary$unassessed_conflict_groups==0L)"completed" else "completed_with_limitations"
    m$reason<-paste("Confirmed exact scientific comparison within this table only.",
      if(wide)paste(if(automatic)"Sample context and automatic content:" else "Wide abundance:",length(comparison$columns$values),if(automatic)"remaining content columns; selected unit identity preserved." else "taxon columns; selected unit identity preserved.",
        if(identical(comparison$replica_presence,"none"))"No replica information: separate replicas cannot be distinguished." else "Different selected replicas remain distinct.") else "",
      if(t$status=="complete")"All rows assessed." else paste("Partial table:",t$reason),
      if(!m$assess_conflicts)paste(m$summary$unassessed_conflict_groups,"shared-context groups with differing measurements were not classified as conflicts: no observation unit was confirmed.") else "Observation unit confirmed for conflict assessment.",
      if(automatic)paste(length(found$incomplete_rows),"rows have missing recorded content; blanks were compared literally, never filled with zero.") else "",
      "Match/conflict membership can overlap; affected rows count the union. Missing selected fields are not positive matches.",
      paste(m$summary$omitted_findings,"whole finding records omitted by the shared member budget."))
    m$checks<-scientific_duplicate_checks(m,snapshot$snapshot);m
  })
  list(contract_version="scientific-duplicates-family-1.0",engine_version=snapshot$snapshot$engine_version,
    rules=snapshot,status=if(length(mappings)&&all(vapply(mappings,function(m)m$status=="completed",logical(1))))
      "completed" else "completed_with_limitations",mappings=mappings)
}

invalidate_scientific_duplicate_sources <- function(result,bad) {
  for(i in seq_along(result$mappings))if(result$mappings[[i]]$resource_id%in%bad){
    m<-result$mappings[[i]];m$status<-"unreadable";m$population_count<-NULL;m$evaluated_rows<-0L;m$unclassified_rows<-NULL
    m$findings<-list();m$rows<-list();m$summary<-empty_scientific_duplicate_summary()
    m$reason<-"Source integrity changed before result commit; scientific duplicate evidence discarded"
    m$checks<-scientific_duplicate_checks(m,result$rules$snapshot)
    result$mappings[[i]]<-m;result$status<-"completed_with_limitations"
  }
  result
}
