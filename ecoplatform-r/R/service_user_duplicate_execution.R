bind_user_duplicate_group <- function(table,data,rows,index,d,snapshot,missing=FALSE) {
  rule<-if(missing)"DUP-07" else "DUP-06"
  original<-lapply(rows,function(row)unname(as.list(vapply(data,function(col)col[[row]],character(1)))))
  blank_rows<-sum(vapply(original,function(row)any(!nzchar(trimws(unlist(row)[d$columns+1L]))),logical(1)))
  seal_result(list(contract_version="user-duplicate-group-1.0",kind="finding",family="duplicates",
    rule_id=rule,rule_version=snapshot$snapshot$rules[[rule]]$version,severity=snapshot$snapshot$rules[[rule]]$severity,
    classification=if(missing)"user_missing" else "user_match",catalogue_sha256=snapshot$sha256,
    version_id=table$version_id,resource_id=table$resource_id,table_id=table$table_id,
    mapping_id=paste(table$table_id,d$comparison_id,sep=":"),comparison=d,
    group_id=paste(table$table_id,d$comparison_id,index,sep=":"),headers=table$headers,
    row_numbers=as.list(rows),member_count=length(rows),original_rows=original,
    original_values=lapply(original,json_text),row_locators=as.list(vapply(rows,function(row)row_locator(table$table_id,row),character(1))),
    blank_member_rows=blank_rows,reason=if(missing)paste("Not compared:",if(d$blank_policy=="skip")"a selected field is blank." else "all selected fields are blank.") else
      paste("Every selected value matches literally for",d$name,".",blank_rows,"members contain selected blanks. Equal selected values do not establish that whole records are duplicates. No values were changed or removed.")))
}

run_user_duplicate_family <- function(repo,frozen,limits,cancelled,progress=function(message)NULL) {
  snapshot<-frozen$duplicate_rules;settings<-user_duplicate_settings(frozen$configuration)
  if(!identical(snapshot$version,"user-duplicates-1.0")||!identical(hash_text(json_text(snapshot$snapshot)),snapshot$sha256))
    stop("Frozen user duplicate rules integrity mismatch")
  if(!identical(settings$contract_version,"user-duplicate-comparisons-1.0"))stop("Unsupported duplicate comparison settings")
  if(!length(settings$tables))stop("No duplicate comparisons selected")
  prepared<-read_validation_tables(repo,frozen$version_id,frozen$config_id,cancelled=cancelled,
    expected_workspace_revision=frozen$workspace_revision)
  mappings<-list();remaining<-limits$max_output_rows
  for(item in settings$tables){
    if(cancelled())read_stop("cancelled","User duplicate comparison cancelled")
    t<-find_prepared_table(prepared,item$table$table_id)
    resource<-Filter(function(r)identical(r$resource_id,item$table$resource_id),prepared$resources)
    readable<-!is.null(t)&&t$status%in%c("complete","limited")&&!is.null(t$data)&&!isTRUE(t$settings_pending)
    valid<-readable&&contract_equal(t$schema,item$table)&&identical(scientific_reading_hash(t),item$reading_hash)&&
      length(resource)==1L&&identical(resource[[1]]$sha256,item$source_sha256)&&
      !clarification_parser_pending(prepared$configuration,t$resource_id)
    affected<-integer();first<-length(mappings)+1L
    for(definition in item$comparisons){
      d<-validate_user_duplicate(definition,length(item$table$headers))
      if(!contract_equal(d,definition))stop("Frozen comparison columns disagree with the source schema")
      m<-list(resource_id=item$table$resource_id,table_id=item$table$table_id,
        mapping_id=paste(item$table$table_id,d$comparison_id,sep=":"),comparison=d,
        status="not_evaluated",population_count=NULL,evaluated_rows=0L,unclassified_rows=NULL,
        summary=empty_duplicate_summary(),findings=list(),rows=list(),checks=list(),reason="Source, parser or schema changed; review this comparison again")
      if(valid){
        progress(paste("Comparing",d$name,"within",item$table$table_id))
        found<-find_user_duplicates(t$data,d,cancelled);m$summary<-found$summary;m$evaluated_rows<-nrow(t$data)
        m$population_count<-if(t$status=="complete")nrow(t$data) else NULL
        m$unclassified_rows<-if(is.null(m$population_count))NULL else length(found$missing_rows)
        affected<-union(affected,unlist(found$groups,use.names=FALSE))
        for(i in seq_along(found$groups)){
          if(cancelled())read_stop("cancelled","User duplicate evidence cancelled")
          rows<-found$groups[[i]];if(length(rows)>remaining)next
          m$findings[[length(m$findings)+1L]]<-bind_user_duplicate_group(item$table,t$data,rows,i,d,snapshot)
          remaining<-remaining-length(rows);m$summary$saved_groups<-m$summary$saved_groups+1L
          m$summary$saved_members<-m$summary$saved_members+length(rows)
        }
        m$summary$omitted_groups<-m$summary$repeated_groups-m$summary$saved_groups
        m$summary$omitted_members<-m$summary$affected_rows-m$summary$saved_members
        m$summary$missing_saved<-0L
        if(length(found$missing_rows)&&length(found$missing_rows)<=remaining){
          m$findings[[length(m$findings)+1L]]<-bind_user_duplicate_group(item$table,t$data,found$missing_rows,"missing",d,snapshot,TRUE)
          remaining<-remaining-length(found$missing_rows);m$summary$missing_saved<-length(found$missing_rows)
        }
        m$summary$missing_omitted<-length(found$missing_rows)-m$summary$missing_saved
        m$status<-if(t$status=="complete"&&m$summary$omitted_groups==0L&&m$summary$missing_omitted==0L)"completed" else "completed_with_limitations"
        m$reason<-paste(d$name,":",length(d$columns),"columns compared literally;",m$summary$eligible_rows,"eligible rows;",
          m$summary$missing_rows,"rows with missing comparison data;",m$summary$blank_member_rows,"matching members contain blanks;",
          m$summary$omitted_groups,"whole matching groups and",m$summary$missing_omitted,"missing-data members omitted from details.",
          if(t$status!="complete")paste("Partial source coverage:",t$reason) else "All source rows assessed.")
      }
      m$checks<-list(list(rule_id="DUP-06",table_id=m$table_id,mapping_id=m$mapping_id,
        applicability=if(valid)"applicable" else "prerequisites_missing",execution_state=if(valid)"completed" else "not_started",
        population_count=m$population_count,evaluated_count=m$evaluated_rows,unit="data rows",
        coverage=if(is.null(m$population_count))"unknown" else if(m$evaluated_rows==m$population_count)"complete" else "partial",reason=m$reason))
      mappings[[length(mappings)+1L]]<-m
    }
    if(length(mappings)>=first)mappings[[first]]$user_unique_rows<-length(affected)
  }
  list(contract_version="user-duplicates-family-1.0",engine_version="user-duplicates-1.0",rules=snapshot,
    status=if(length(mappings)&&all(vapply(mappings,function(m)m$status=="completed",logical(1))))"completed" else "completed_with_limitations",mappings=mappings)
}
