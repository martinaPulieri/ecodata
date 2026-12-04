# Structural coverage counts real headers and decoded cells, never synthetic rows.
empty_structure_summary <- function(rules) list(evaluated_headers=0L,evaluated_cells=0L,
  affected_headers=0L,affected_cells=0L,detected_findings=0L,saved_findings=0L,omitted_findings=0L,
  evaluated_columns=0L,mixed_columns=0L,numeric_columns=0L,text_columns=0L,undetermined_columns=0L,
  rule_counts=stats::setNames(as.list(rep(0L,length(rules$rules))),names(rules$rules)))

structure_mapping_checks <- function(m, rules) {
  lapply(names(rules$rules),function(id){
    column<-identical(rules$rules[[id]]$target,"column")
    list(rule_id=id,rule_version=rules$rules[[id]]$version,
    table_id=m$table_id,mapping_id=m$mapping_id,
    applicability=if(m$status%in%c("not_evaluated","unreadable"))"prerequisites_missing" else "applicable",
    execution_state=if(m$status%in%c("not_evaluated","unreadable"))"not_started" else "completed",
    population_count=if(column)m$column_population else m$population_count,
    evaluated_count=if(column)m$summary$evaluated_columns else m$evaluated_rows,
    unit=if(column)"columns" else "headers and cells",
    coverage=if(is.null(m$population_count))"unknown" else if(m$unclassified_rows>0)"limited" else "complete",
    affected_targets=m$summary$rule_counts[[id]],reason=m$reason)})
}

# Typed finding contract: headers have no data-row number, positions remain
# source-scoped even with duplicate names, and original values are never repaired.
bind_structure_finding <- function(match, table, column_position, row_number, rules_snapshot) {
  validate_table_contract(table)
  contract_count(column_position,"structural column position")
  if(column_position>=length(table$headers))stop("Structural column is outside the source table")
  rule<-rules_snapshot$snapshot$rules[[match$rule_id]]
  if(is.null(rule)||!identical(rule$severity,match$severity)||!identical(rule$version,match$rule_version))stop("Structural finding rule mismatch")
  header<-is.null(row_number)
  if(header&&!identical(match$original_value,table$headers[[column_position+1L]]))stop("Structural header value mismatch")
  if(!header){contract_count(row_number,"structural row number");if(row_number<1L)stop("Structural data rows start at one")}
  locator<-paste0(table$table_id,if(header)":header" else paste0(":row:",row_number),":column:",column_position)
  payload<-match;payload$index<-NULL;payload$original_value<-NULL
  seal_result(c(list(contract_version="text-structure-finding-1.0",kind="finding",family="structure",
    version_id=table$version_id,resource_id=table$resource_id,table_id=table$table_id,
    mapping_id=paste0(table$table_id,":structure"),catalogue_sha256=rules_snapshot$sha256,
    column=list(position=column_position,original_header=table$headers[[column_position+1L]]),
    target=list(kind=if(header)"header" else "cell",row_number=row_number,column_position=column_position,locator=locator),
    row_locators=list(locator),original_values=list(match$original_value)),payload))
}

run_structure_family <- function(repo,frozen,limits,cancelled,progress=function(message)NULL) {
  snapshot<-frozen$structure_rules
  if(is.null(snapshot)||!snapshot$version%in%c("text-structure-1.0","text-structure-1.1")||
     !identical(hash_text(json_text(snapshot$snapshot)),snapshot$sha256))stop("Frozen structural rules integrity mismatch")
  rules<-snapshot$snapshot
  progress("Reading original headers and decoded cells without text conversion")
  prepared<-read_validation_tables(repo,frozen$version_id,frozen$config_id,cancelled=cancelled,
    expected_workspace_revision=frozen$workspace_revision)
  remaining<-limits$max_output_rows
  mappings<-lapply(prepared$tables,function(t){
    if(cancelled())read_stop("cancelled","Structural validation cancelled before table")
    m<-list(resource_id=t$resource_id,table_id=t$table_id,mapping_id=paste0(t$table_id,":structure"),
      member=t$member,status="not_evaluated",population_count=NULL,evaluated_rows=0L,unclassified_rows=NULL,
      summary=empty_structure_summary(rules),column_profiles=list(),column_population=NULL,
      findings=list(),rows=list(),checks=list(),reason=t$reason)
    readable<-t$status%in%c("complete","limited")&&!is.null(t$data)&&!is.null(t$schema)
    pending<-isTRUE(t$settings_pending)||clarification_parser_pending(prepared$configuration,t$resource_id)
    if(!readable||pending) {
      if(pending)m$reason<-"Parser settings require explicit confirmation before structural assessment"
      m$checks<-structure_mapping_checks(m,rules);return(m)
    }
    progress(paste("Scanning headers and cells:",if(is.null(t$member))t$table_id else t$member))
    headers<-isTRUE(t$header_present)
    if(t$status=="complete")m$population_count<-nrow(t$data)*ncol(t$data)+if(headers)ncol(t$data) else 0L
    process<-function(values,columns,rows=NULL){
      if(cancelled())read_stop("cancelled","Structural validation cancelled during table scan")
      found<-scan_text_structure(values,rules,cancelled)
      if(is.null(rows)) {
        m$summary$evaluated_headers<<-m$summary$evaluated_headers+length(values)
        m$summary$affected_headers<<-m$summary$affected_headers+length(unique(vapply(found,`[[`,numeric(1),"index")))
      } else {
        m$summary$evaluated_cells<<-m$summary$evaluated_cells+length(values)
        m$summary$affected_cells<<-m$summary$affected_cells+length(unique(vapply(found,`[[`,numeric(1),"index")))
      }
      for(f in found){
        m$summary$rule_counts[[f$rule_id]]<<-m$summary$rule_counts[[f$rule_id]]+1L
        if(remaining>0L){
          m$findings[[length(m$findings)+1L]]<<-bind_structure_finding(f,t$schema,columns[[f$index]],
            if(is.null(rows))NULL else rows[[f$index]],snapshot)
          remaining<<-remaining-1L
        }
      }
    }
    if(headers)for(batch in validation_row_batches(ncol(t$data)))process(unlist(t$schema$headers[batch],use.names=FALSE),batch-1L)
    if(!is.null(rules$rules[["STR-08"]]))m$column_population<-ncol(t$data)
    for(column in seq_len(ncol(t$data))) {
      for(batch in validation_row_batches(nrow(t$data)))
        process(t$data[[column]][batch],rep(column-1L,length(batch)),batch)
      if(!is.null(rules$rules[["STR-08"]])) {
        profile<-profile_structure_column(t$data[[column]],t$parser$decimal_mark,cancelled)
        profile$coverage<-if(t$status=="complete")"complete" else "limited"
        profile$column<-list(position=column-1L,original_header=t$schema$headers[[column]])
        m$column_profiles[[column]]<-profile
        m$summary$evaluated_columns<-m$summary$evaluated_columns+1L
        key<-paste0(profile$classification,"_columns")
        m$summary[[key]]<-m$summary[[key]]+1L
        if(profile$classification=="mixed") {
          m$summary$rule_counts[["STR-08"]]<-m$summary$rule_counts[["STR-08"]]+1L
          if(remaining>0L) {
            m$findings[[length(m$findings)+1L]]<-bind_column_type_finding(profile,t$schema,column-1L,snapshot)
            remaining<<-remaining-1L
          }
        }
      }
    }
    m$evaluated_rows<-m$summary$evaluated_headers+m$summary$evaluated_cells
    m$unclassified_rows<-if(is.null(m$population_count))NULL else m$population_count-m$evaluated_rows
    m$summary$detected_findings<-sum(unlist(m$summary$rule_counts))
    m$summary$saved_findings<-length(m$findings)
    m$summary$omitted_findings<-m$summary$detected_findings-m$summary$saved_findings
    m$status<-if(t$status=="complete"&&m$summary$omitted_findings==0L)"completed" else "completed_with_limitations"
    m$reason<-paste("Coverage counts original headers/cells, not data rows.",
      if(t$status!="complete")t$reason else "All readable headers/cells assessed.",
      "Column types describe observed representations in assessed rows only; blank values are excluded; no type conversion is performed.",
      paste(m$summary$omitted_findings,"finding details omitted by the output budget; detection counts retain all assessed findings."))
    m$checks<-structure_mapping_checks(m,rules);m
  })
  list(contract_version="text-structure-family-1.0",engine_version=rules$engine_version,rules=snapshot,
    status=if(length(mappings)&&all(vapply(mappings,function(m)m$status=="completed",logical(1))))"completed" else "completed_with_limitations",
    mappings=mappings)
}

invalidate_structure_sources <- function(result,bad) {
  for(i in seq_along(result$mappings))if(result$mappings[[i]]$resource_id%in%bad){
    m<-result$mappings[[i]];m$status<-"unreadable";m$population_count<-NULL;m$evaluated_rows<-0L;m$unclassified_rows<-NULL
    m$findings<-list();m$rows<-list();m$column_profiles<-list();m$column_population<-NULL
    m$summary<-empty_structure_summary(result$rules$snapshot)
    m$reason<-"Source integrity changed before result commit; structural findings discarded"
    m$checks<-structure_mapping_checks(m,result$rules$snapshot)
    result$mappings[[i]]<-m;result$status<-"completed_with_limitations"
  }
  result
}
