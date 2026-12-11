# Taxonomy findings retain their exact source targets, without synthetic rows.
empty_taxonomy_counts <- function() stats::setNames(as.list(rep(0L,11L)),c(
  "assessed_items","distinct_labels","flagged_labels","no_issues","unassessed_structures",
  "detected_findings","saved_findings","omitted_findings","detected_locations","saved_locations","omitted_locations"))

taxonomy_checks <- function(m) {
  assessed<-m$status%in%c("completed","completed_with_limitations")
  lapply(names(m$rule_versions),function(id){
    selected<-if(id=="TAX-12")isTRUE(m$policy$compare_spellings) else if(id=="TAX-10")
      !is.null(m$policy$genus_position)||!is.null(m$policy$rank_position) else TRUE
    dependent<-id%in%if(identical(m$catalogue_version,"taxonomy-formatting-1.0"))
      c("TAX-03","TAX-04","TAX-05","TAX-06","TAX-08","TAX-10") else c("TAX-03","TAX-04","TAX-10")
    evaluated<-if(!selected||!assessed)0L else if(dependent)m$evaluated_rows-m$summary$unassessed_structures else m$evaluated_rows
    coverage<-if(!selected||!assessed)"not_assessed" else if(!identical(m$input_coverage,"complete")||
      (dependent&&m$summary$unassessed_structures>0L))"limited" else "complete"
    if(id=="TAX-12"&&assessed&&selected&&!identical(m$comparison$coverage,"complete"))coverage<-"limited"
    list(rule_id=id,rule_version=m$rule_versions[[id]],catalogue_version=m$catalogue_version,
      table_id=m$table_id,mapping_id=m$mapping_id,
      applicability=if(selected)"applicable" else "not_selected",
      execution_state=if(selected&&assessed)"completed" else "not_started",
      population_count=m$population_count,evaluated_count=evaluated,coverage=coverage,reason=m$reason)
  })
}

taxonomy_cross_diagnostics <- function(assessment,table,row,mapping) {
  p<-assessment$parsed
  if(!isTRUE(p$supported))return(list())
  conflicts<-list()
  if(!is.null(mapping$genus_position)&&!isTRUE(p$abbreviated)&&!is.null(p$genus)&&nzchar(p$genus)) {
    original<-table$data[[mapping$genus_position+1L]][[row]]
    if(nzchar(original)&&!identical(original,p$genus))conflicts$genus<-list(original_value=original,parsed_value=p$genus,
      column=column_contract(table$schema,mapping$genus_position))
  }
  if(!is.null(mapping$rank_position)) {
    original<-table$data[[mapping$rank_position+1L]][[row]]
    rank<-tolower(trimws(original))
    declared<-switch(rank,species="species",sp="species",genus="genus",subspecies="subspecies",subsp="subspecies",
      "subsp."="subspecies",variety="variety",var="variety","var."="variety",forma="form",form="form",f="form",NULL)
    structure<-p$structure
    observed<-if(structure%in%c("genus","genus_only"))"genus" else if(grepl("subsp\\.|ssp\\.",assessment$original_value))"subspecies" else
      if(grepl(" var\\.",assessment$original_value))"variety" else if(grepl(" f\\.",assessment$original_value))"form" else
        if(structure=="trinomial")"subspecies" else if(structure%in%c("binomial","species"))"species" else NULL
    if(!is.null(declared)&&!is.null(observed)&&!identical(declared,observed))conflicts$rank<-list(original_value=original,
      parsed_value=observed,column=column_contract(table$schema,mapping$rank_position))
  }
  if(!length(conflicts))return(list())
  list(list(rule_id="TAX-10",severity="warning",reason=paste("Conflict with explicitly mapped",paste(names(conflicts),collapse=" and "),"column"),
    suggested_value=NULL,evidence=conflicts))
}

run_taxonomy_family <- function(repo,frozen,limits,cancelled,progress=function(message)NULL) {
  rules<-frozen$taxonomy_rules
  if(is.null(rules)||!identical(rules$sha256,hash_text(json_text(rules$snapshot))))stop("Frozen taxonomy policy integrity mismatch")
  prep<-read_validation_tables(repo,frozen$version_id,frozen$config_id,cancelled=cancelled,
    expected_workspace_revision=frozen$workspace_revision)
  remaining<-limits$max_output_rows
  mappings<-lapply(taxonomy_mappings(frozen$configuration),function(declaration){
    if(cancelled())read_stop("cancelled","Taxonomy validation cancelled")
    t<-find_prepared_table(prep,declaration$table$table_id)
    m<-list(table_id=declaration$table$table_id,resource_id=declaration$table$resource_id,
      mapping_id=declaration$mapping_id,source_mode=declaration$source_mode,policy=declaration,
      rule_versions=lapply(rules$snapshot$rules,`[[`,"version"),catalogue_version=rules$version,
      input_coverage="not_assessed",population_unit=if(declaration$source_mode=="headers")"column headers" else "name cells",
      status="not_evaluated",population_count=NULL,evaluated_rows=0L,unclassified_rows=NULL,
      rows=list(),findings=list(),checks=list(),summary=NULL,comparison=NULL,
      reason="Taxonomy source or declaration is stale, unreadable or unconfirmed")
    readable<-!is.null(t)&&t$status%in%c("complete","limited")&&!is.null(t$data)&&
      taxonomy_mapping_matches(t,declaration)&&identical(declaration$state,"confirmed")&&isTRUE(declaration$confirmed)&&
      (declaration$source_mode!="headers"||isTRUE(t$header_present))&&
      !isTRUE(t$settings_pending)&&!clarification_parser_pending(prep$configuration,t$resource_id)
    if(!readable){m$checks<-taxonomy_checks(m);return(m)}
    progress(paste("Assessing scientific name",m$population_unit))
    positions<-unlist(declaration$name_positions,use.names=FALSE)
    headers<-identical(declaration$source_mode,"headers")
    m$input_coverage<-if(headers||t$status=="complete")"complete" else "limited"
    values<-if(headers)unlist(t$schema$headers[positions+1L],use.names=FALSE) else t$data[[positions+1L]]
    distinct<-unique(values)
    assessments<-scan_taxonomic_names(distinct,declaration,rules$snapshot,cancelled)
    comparison<-compare_taxonomic_labels(assessments,declaration,cancelled)
    # Dataset comparisons use the entire assessed distinct inventory.
    for(group in comparison$groups)for(index in unlist(group$indices,use.names=FALSE)) {
      candidates<-distinct[unlist(group$indices,use.names=FALSE)]
      assessments[[index]]$diagnostics[[length(assessments[[index]]$diagnostics)+1L]]<-list(
        rule_id=group$rule_id,severity="warning",reason=group$reason,suggested_value=NULL,
        evidence=list(candidate_labels=as.list(utils::head(candidates,5L)),candidate_count=length(candidates),
          omitted_candidates=max(0L,length(candidates)-5L)))
    }
    label_index<-match(values,distinct)
    occurrence_sets<-split(seq_along(values),factor(label_index,levels=seq_along(distinct)))
    findings<-list();flagged<-rep(FALSE,length(distinct));supported<-vapply(assessments,function(a)isTRUE(a$structure_assessed),logical(1))
    detected_locations<-0L;saved_locations<-0L;detected<-0L
    # Group by exact original label and diagnostic, retaining full source counts.
    for(index in seq_along(assessments)) {
      if((index-1L)%%1000L==0L&&cancelled())read_stop("cancelled","Taxonomy validation cancelled")
      a<-assessments[[index]];occurrences<-occurrence_sets[[index]]
      diagnostics<-a$diagnostics
      source_sets<-rep(list(occurrences),length(diagnostics))
      if(!headers&&(!is.null(declaration$genus_position)||!is.null(declaration$rank_position))) {
        conflicts<-vapply(seq_along(occurrences),function(k){
          if((k-1L)%%1000L==0L&&cancelled())read_stop("cancelled","Taxonomy consistency assessment cancelled")
          length(taxonomy_cross_diagnostics(a,t,occurrences[[k]],declaration))>0L
        },logical(1))
        affected<-occurrences[conflicts]
        if(length(affected)) {
          diagnostics[[length(diagnostics)+1L]]<-list(rule_id="TAX-10",severity="warning",
            reason="Conflict with explicitly mapped genus or rank column",suggested_value=NULL)
          source_sets[[length(source_sets)+1L]]<-affected
        }
      }
      flagged[[index]]<-length(diagnostics)>0L
      detected<-detected+length(diagnostics)
      for(j in seq_along(diagnostics)) {
        d<-diagnostics[[j]];source_indices<-source_sets[[j]]
        detected_locations<-detected_locations+length(source_indices)
        if(is.null(d$rule_version))d$rule_version<-rules$snapshot$rules[[d$rule_id]]$version
        if(is.null(d$catalogue_version))d$catalogue_version<-rules$version
        f<-c(list(contract_version="taxonomy-finding-1.0",family="taxonomy",
          table_id=t$table_id,resource_id=t$resource_id,mapping_id=m$mapping_id,source_kind=if(headers)"header" else "cell",
          original_value=a$original_value,affected_items=length(source_indices),affected_rows=if(headers)NULL else length(source_indices)),d)
        f$targets<-list();f$row_locators<-list();f$original_values<-list()
        if(remaining>0L) {
          remaining<<-remaining-1L
          save<-utils::head(source_indices,max(0L,remaining))
          for(saved_index in seq_along(save)) {
            if((saved_index-1L)%%1000L==0L&&cancelled())read_stop("cancelled","Taxonomy evidence staging cancelled")
            k<-save[[saved_index]]
            position<-if(headers)positions[[k]] else positions[[1]]
            target<-list(source_kind=if(headers)"header" else "cell",table_id=t$table_id,column_position=position,
              original_header=t$schema$headers[[position+1L]],row_number=if(headers)NULL else k,
              locator=if(headers)paste0(t$table_id,":column:",position) else paste0(t$table_id,":row:",k,":column:",position),
              original_value=values[[k]])
            if(identical(d$rule_id,"TAX-10"))target$consistency_evidence<-taxonomy_cross_diagnostics(a,t,k,declaration)[[1]]$evidence
            f$targets[[length(f$targets)+1L]]<-target
          }
          remaining<<-remaining-length(save);saved_locations<-saved_locations+length(save)
          f$row_locators<-lapply(f$targets,`[[`,"locator");f$original_values<-lapply(f$targets,`[[`,"original_value")
          f$saved_locations<-length(save);f$omitted_locations<-length(source_indices)-length(save)
          findings[[length(findings)+1L]]<-f
        }
      }
    }
    comparison$groups<-NULL
    m$evaluated_rows<-length(values);m$population_count<-if(headers||t$status=="complete")length(values) else NULL
    m$unclassified_rows<-if(is.null(m$population_count))NULL else 0L;m$findings<-findings;m$comparison<-comparison
    m$summary<-list(assessed_items=length(values),distinct_labels=length(distinct),flagged_labels=sum(flagged),
      no_issues=sum(!flagged&supported),unassessed_structures=sum(!supported[label_index]),
      detected_findings=detected,saved_findings=length(findings),omitted_findings=detected-length(findings),
      detected_locations=detected_locations,saved_locations=saved_locations,omitted_locations=detected_locations-saved_locations)
    complete<-(headers||t$status=="complete")&&m$summary$omitted_findings==0L&&m$summary$omitted_locations==0L&&
      comparison$coverage%in%c("complete","not_selected")&&all(supported)
    m$status<-if(complete)"completed" else "completed_with_limitations"
    m$reason<-paste(if(headers||t$status=="complete")"All selected source items assessed." else "Only the readable prefix was assessed; inventory comparisons cover that subset.",
      m$summary$unassessed_structures,"structures not assessed;",m$summary$omitted_findings,"finding details and",
      m$summary$omitted_locations,"source locations omitted by the shared output budget.",comparison$reason)
    m$checks<-taxonomy_checks(m);m
  })
  list(contract_version="taxonomy-family-1.0",rules=rules,rows=list(),mappings=mappings,
    status=if(length(mappings)&&all(vapply(mappings,function(m)m$status=="completed",logical(1))))"completed" else "completed_with_limitations")
}

invalidate_taxonomy_sources <- function(result,bad) {
  for(i in seq_along(result$mappings))if(result$mappings[[i]]$resource_id%in%bad) {
    m<-result$mappings[[i]];m$status<-"unreadable";m$population_count<-NULL;m$evaluated_rows<-0L
    m$input_coverage<-"not_assessed"
    m$unclassified_rows<-NULL;m$summary<-NULL;m$comparison<-NULL;m$rows<-list();m$findings<-list()
    m$reason<-"Source integrity changed before result commit; taxonomy results discarded"
    m$checks<-taxonomy_checks(m);result$mappings[[i]]<-m;result$status<-"completed_with_limitations"
  }
  result
}
