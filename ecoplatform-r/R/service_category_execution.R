# Frozen configuration contains exact dictionaries and positional declarations.
freeze_category_rules <- function() {
  rules<-list(version="categorical-1.2",comparison="exact decoded text",
    comparison_policy="Unique frequency maximum among nonblank eligible spellings in selected formatting groups is comparison evidence, not a symmetric warning; whitespace references require standard spacing when checked; ties remain ambiguous; intrinsic whitespace remains flagged",
    diagnostics="Selected ASCII case and Unicode surrounding/repeated internal whitespace diagnostics; optional one-word label extension review",
    similarity=list(policy="One word added at either end of a label; ASCII word of at least two letters; base at least six characters",candidate_limit=5L),
    example_rows=5L,missing_policy="Empty and whitespace-only counted separately; no markers inferred")
  list(snapshot=rules,sha256=hash_text(json_text(rules)))
}

category_check <- function(m,membership) {
  assessed<-m$status%in%c("completed","completed_with_limitations")
  coverage<-if(is.null(m$population_count))"unknown" else if(!assessed)"not_assessed" else
    if(m$status=="completed_with_limitations")"limited" else "complete"
  c(list(list(rule_id="CAT-01",rule_version="1.0",table_id=m$table_id,mapping_id=m$mapping_id,
    applicability=if(membership)"applicable" else "prerequisites_missing",
    execution_state=if(membership&&assessed)"completed" else "not_started",
    population_count=m$population_count,evaluated_count=if(membership)m$evaluated_rows else 0L,
    coverage=if(membership)coverage else "not_assessed",
    reason=if(membership)m$reason else paste("No dictionary supplied; membership not assessed.",m$reason)),
    list(rule_id="CAT-INVENTORY",rule_version="1.0",table_id=m$table_id,mapping_id=m$mapping_id,
      applicability="applicable",execution_state=if(assessed)"completed" else "not_started",coverage=coverage,
      population_count=m$population_count,evaluated_count=m$evaluated_rows,reason=m$reason)),
    lapply(c("CAT-02","CAT-06"),function(id){
      selected<-if(id=="CAT-02")any(c("case","whitespace")%in%category_consistency(m$consistency)) else
        "similar_labels"%in%category_consistency(m$consistency)
      list(rule_id=id,rule_version=if(id=="CAT-02")"1.2" else "1.0",table_id=m$table_id,mapping_id=m$mapping_id,
        applicability=if(selected)"applicable" else "not_selected",
        execution_state=if(selected&&assessed)"completed" else "not_started",
        population_count=m$population_count,evaluated_count=if(selected)m$evaluated_rows else 0L,
        coverage=if(selected)coverage else "not_assessed",reason=m$reason)
    }))
}

category_finding <- function(record,mapping,table) {
  diagnostics<-category_record_diagnostics(record)
  rule<-if(record$classification=="blank")"CAT-04" else if(record$classification=="whitespace_only")"CAT-05" else
    if(record$classification=="unlisted")"CAT-01" else if(identical(diagnostics,"similar_label"))"CAT-06" else "CAT-02"
  rows<-unlist(record$example_rows,use.names=FALSE)
  list(contract_version="categorical-finding-1.0",family="categories",rule_id=rule,rule_version=if(rule=="CAT-02")"1.2" else "1.0",
    classification=record$classification,diagnostics=record$diagnostics,diagnostic_candidates=record$diagnostic_candidates,
    comparison_values=record$comparison_values,comparison_basis=record$comparison_basis,
    severity=if(record$classification=="blank"||rule=="CAT-06")"information" else "warning",
    table_id=table$table_id,resource_id=table$resource_id,mapping_id=mapping$mapping_id,
    column=mapping$column,affected_rows=record$count,row_numbers=record$example_rows,
    evidence_coverage="Up to five source-row examples; affected_rows retains the full assessed count",
    row_locators=as.list(paste0(table$table_id,":row:",rows,":column:",mapping$column$position)),
    original_values=as.list(rep(record$original_value,length(rows))),candidates=record$candidates,
    dictionary_sha256=mapping$dictionary$sha256,reason=category_reason(record,!is.null(mapping$dictionary)))
}

run_category_family <- function(repo,frozen,limits,cancelled,progress=function(message)NULL) {
  rules<-frozen$category_rules
  if(is.null(rules)||!identical(rules$sha256,hash_text(json_text(rules$snapshot))))stop("Frozen category policy integrity mismatch")
  prep<-read_validation_tables(repo,frozen$version_id,frozen$config_id,cancelled=cancelled,
    expected_workspace_revision=frozen$workspace_revision)
  remaining<-limits$max_output_rows
  mappings<-lapply(category_mappings(frozen$configuration),function(declaration){
    if(cancelled())read_stop("cancelled","Categorical validation cancelled")
    t<-find_prepared_table(prep,declaration$table$table_id)
    m<-list(table_id=declaration$table$table_id,resource_id=declaration$table$resource_id,
      mapping_id=declaration$mapping_id,column=declaration$column,dictionary=declaration$dictionary,vocabulary=declaration$vocabulary,
      consistency=as.list(category_consistency(declaration$consistency)),
      status="not_evaluated",population_count=NULL,evaluated_rows=0L,unclassified_rows=NULL,
      rows=list(),findings=list(),checks=list(),summary=NULL,reason="Categorical source or declaration is stale, unreadable or unconfirmed")
    readable<-!is.null(t)&&t$status%in%c("complete","limited")&&!is.null(t$data)&&
      category_mapping_matches(t,declaration)&&identical(declaration$state,"confirmed")&&
      !isTRUE(t$settings_pending)&&!clarification_parser_pending(prep$configuration,t$resource_id)
    if(!readable){m$checks<-category_check(m,!is.null(m$dictionary));return(m)}
    validate_category_dictionary(declaration$dictionary)
    progress(paste("Inventorying categorical column",declaration$column$original_header))
    profile<-profile_categories(t$data[[declaration$column$position+1L]],declaration$dictionary,cancelled,
      consistency=category_consistency(declaration$consistency))
    m$population_count<-if(t$status=="complete")nrow(t$data) else NULL
    m$evaluated_rows<-profile$assessed_rows
    m$unclassified_rows<-if(is.null(m$population_count))NULL else m$population_count-m$evaluated_rows
    detected<-0L
    unavailable<-!is.null(m$vocabulary)&&m$vocabulary$status!="available"
    if(unavailable){
      detected<-1L
      if(remaining>0L){
        m$findings<-list(list(contract_version="categorical-finding-1.0",family="categories",rule_id="CAT-03",rule_version="1.0",
          classification="not_assessed",severity="information",table_id=t$table_id,resource_id=t$resource_id,
          mapping_id=m$mapping_id,column=m$column,affected_rows=m$population_count,
          row_locators=list(),original_values=list(),vocabulary=m$vocabulary,reason=m$vocabulary$reason))
        remaining<<-remaining-1L
      }
    }
    for(i in seq_along(profile$inventory)) {
      if((i-1L)%%1000L==0L&&cancelled())read_stop("cancelled","Categorical validation cancelled")
      r<-profile$inventory[[i]]
      issue<-!r$classification%in%c("allowed","not_assessed")||length(r$diagnostics)>0L
      if(issue)detected<-detected+1L
      if(remaining>0L){
        r$row_number<-unlist(r$example_rows)[1];r$table_id<-t$table_id;r$mapping_id<-m$mapping_id
        r$column<-m$column;r$outcome<-r$classification;r$reason<-paste(if(unavailable)m$vocabulary$reason else "",category_reason(r,profile$membership_assessed))
        m$rows[[length(m$rows)+1L]]<-r;remaining<<-remaining-1L
      }
      if(issue&&remaining>0L){
        m$findings[[length(m$findings)+1L]]<-category_finding(r,declaration,t)
        remaining<<-remaining-1L
      }
    }
    m$summary<-list(counts=profile$counts,diagnostic_counts=profile$diagnostic_counts,distinct_values=profile$distinct_values,
      membership_assessed=profile$membership_assessed,detected_findings=detected,
      saved_inventory=length(m$rows),omitted_inventory=profile$distinct_values-length(m$rows),
      saved_findings=length(m$findings),omitted_findings=detected-length(m$findings))
    complete<-t$status=="complete"&&m$summary$omitted_inventory==0L&&m$summary$omitted_findings==0L&&!unavailable
    m$status<-if(complete)"completed" else "completed_with_limitations"
    m$reason<-paste(if(t$status=="complete")"All source rows inventoried." else paste("Only the readable prefix was assessed.",t$reason),
      if(profile$membership_assessed)"Exact membership uses the saved dictionary." else "Membership not assessed because no dictionary was supplied; selected consistency checks still run.",
      "Empty and whitespace-only cells are separate. Case/whitespace matches remain diagnostics, not accepted values.",
      m$summary$omitted_inventory,"inventory records and",m$summary$omitted_findings,"finding details omitted by the shared output budget.")
    if(unavailable)m$reason<-paste(m$vocabulary$reason,m$reason)
    m$checks<-category_check(m,profile$membership_assessed);m
  })
  list(contract_version="categorical-family-1.0",rules=rules,
    status=if(length(mappings)&&all(vapply(mappings,function(m)m$status=="completed",logical(1))))"completed" else "completed_with_limitations",
    mappings=mappings)
}

invalidate_category_sources <- function(result,bad) {
  for(i in seq_along(result$mappings))if(result$mappings[[i]]$resource_id%in%bad){
    m<-result$mappings[[i]];m$status<-"unreadable";m$population_count<-NULL;m$evaluated_rows<-0L
    m$unclassified_rows<-NULL;m$summary<-NULL;m$rows<-list();m$findings<-list()
    m$reason<-"Source integrity changed before result commit; categorical results discarded"
    m$checks<-category_check(m,!is.null(m$dictionary));result$mappings[[i]]<-m;result$status<-"completed_with_limitations"
  }
  result
}
