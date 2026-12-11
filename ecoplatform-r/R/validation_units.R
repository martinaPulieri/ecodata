# Automatic, read-only assessment of literal saved unit sources.
freeze_unit_catalogue <- function(){
  root<-system.file("qudt",package="ecodata",mustWork=TRUE)
  manifest<-jsonlite::fromJSON(file.path(root,"manifest.json"))
  if(!identical(hash_file(file.path(root,"catalogue.json")),manifest$catalogue_sha256))stop("QUDT catalogue integrity failed")
  contract_copy(manifest)
}

unit_validation_families <- function(families,config){
  if(length(unit_source_mappings(config)))unique(c(families,"units")) else families
}

empty_unit_counts <- function()stats::setNames(as.list(rep(0L,8)),
  c("listed","not_found","ambiguous","deprecated","missing","not_assessed","dimensionless","custom"))

unit_validation_summary <- function(mappings){
  counts<-empty_unit_counts()
  for(m in mappings)for(key in names(counts)){
    value<-m$summary$counts[[key]]
    if(!is.null(value))counts[[key]]<-counts[[key]]+value
  }
  counts
}

unit_validation_finding <- function(table,mapping,classification,expression,rows,reason,candidates=character(),custom=NULL){
  positions<-vapply(mapping$value_columns,`[[`,numeric(1),"position")
  # Targets are actual affected data rows, never fictitious corrections.
  locators<-table$record_ids[rows]
  list(rule_id=paste0("UOM-",switch(classification,not_found="01",ambiguous="02",deprecated="03",missing="04",not_assessed="05","06")),
    family="units",severity=if(classification%in%c("missing","not_assessed")||!is.null(custom))"information" else "warning",
    classification=classification,table_id=table$table_id,mapping_id=mapping$mapping_id,
    measurement=paste(vapply(mapping$value_columns,`[[`,character(1),"original_header"),collapse="; "),
    expression=expression,source_kind=mapping$source$kind,source=mapping$source,
    value_positions=as.list(positions),affected_rows=length(rows),row_numbers=as.list(rows),
    row_locators=as.list(locators),original_values=as.list(rep(expression,length(locators))),
    candidates=as.list(candidates),custom_declaration=custom,reason=reason,
    examples=lapply(utils::head(rows,5L),function(row)list(row_number=row,record_id=table$record_ids[[row]],
      measurement_values=as.list(vapply(positions,function(p)table$data[[p+1L]][[row]],character(1))),unit_expression=expression)))
}

unit_unassessed_mapping <- function(mapping,population,reason,table=NULL){
  counts<-empty_unit_counts();counts$not_assessed<-if(is.null(population))0L else population
  findings<-list()
  if(!is.null(table)&&identical(table$status,"complete")){
    scoped<-unit_scope_rows(table,mapping)
    finding<-unit_validation_finding(table,mapping,"not_assessed","",utils::head(scoped,5L),reason)
    finding$affected_rows<-length(scoped)
  }else {
    finding<-unit_validation_finding(list(table_id=mapping$table$table_id,record_ids=character()),mapping,
      "not_assessed","",integer(),reason)
    finding$affected_rows<-NULL
  }
  # Unevaluated mappings save bounded examples and aggregate coverage only.
  # In particular, a rejected row budget must not create one SQL target per row.
  finding$row_locators<-list();finding$original_values<-list()
  finding$evidence_coverage<-"Unassessed population; at most 5 row examples, no assessed row targets"
  findings<-list(finding)
  list(mapping_id=mapping$mapping_id,table_id=mapping$table$table_id,resource_id=mapping$table$resource_id,
    resource_ids=unique(c(mapping$table$resource_id,mapping$source$binding$table$resource_id,mapping$source$resource_id)),
    status="not_evaluated",reason=reason,population_count=population,evaluated_rows=0L,unclassified_rows=population,
    summary=list(counts=counts),rows=list(),findings=findings,
    checks=list(list(rule_id="UOM-05",family="units",table_id=mapping$table$table_id,mapping_id=mapping$mapping_id,
      applicability="unknown",execution_state="not_evaluated",population_count=population,evaluated_count=0L,reason=reason)))
}

run_unit_family <- function(repo,frozen,limits,cancelled=function()FALSE,progress=function(message)NULL){
  if(cancelled())return(list(status="cancelled",mappings=list(),reason="Cancelled"))
  catalogue<-qudt_catalogue()
  if(!contract_equal(frozen$unit_catalogue,freeze_unit_catalogue())||
     !contract_equal(catalogue$manifest,frozen$unit_catalogue))stop("QUDT catalogue differs from the frozen request")
  prep<-read_validation_tables(repo,frozen$version_id,frozen$config_id,expected_workspace_revision=frozen$workspace_revision,cancelled=cancelled)
  mappings<-unit_source_mappings(frozen$configuration);remaining<-limits$max_output_rows;out<-list()
  for(mapping in mappings){
    if(cancelled())return(list(status="cancelled",mappings=list(),reason="Cancelled; partial unit results discarded"))
    table<-find_prepared_table(prep,mapping$table$table_id)
    context_ok<-!is.null(table)&&table$status=="complete"&&unit_mapping_matches(table,mapping)
    population<-if(!context_ok)NULL else length(unit_scope_rows(table,mapping))*length(mapping$value_columns)
    # A shared external source is resolved once per source row. Coverage and
    # findings still enumerate every affected measurement-row association.
    budget_rows<-if(context_ok&&mapping$source$kind!="value")length(unit_scope_rows(table,mapping)) else population
    issue<-if(is.null(table)||table$status!="complete")"Unit source table is not completely readable" else
      if(!unit_mapping_matches(table,mapping))"Unit source configuration changed; review its association again" else
      if(mapping$confirmation$state!="confirmed")"Unit-source association is a draft or stale; confirm it before assessment" else
      if(mapping$source$kind=="unknown")"Unit is unknown; no expression is available for QUDT comparison" else
      if(!unit_source_complete(mapping$source)||!unit_header_present(mapping))"Unit-source association is incomplete" else
      if(budget_rows>remaining)"Unit assessment exceeds the row budget; this mapping was not assessed" else ""
    if(nzchar(issue)){
      out[[length(out)+1L]]<-unit_unassessed_mapping(mapping,population,issue,if(context_ok)table else NULL);next
    }
    shared<-mapping$source$kind!="value"&&length(mapping$value_columns)>1L
    assessment_mapping<-mapping
    if(shared)assessment_mapping$value_columns<-mapping$value_columns[1L]
    assessed<-tryCatch({
      facts<-unit_vocabulary_evidence(table,assessment_mapping,prep$tables)
      review<-check_unit_vocabulary(table,assessment_mapping,prep$tables,decisions=list(),catalogue=catalogue,cancelled=cancelled)
      list(facts=facts,review=review)
    },ecodata_read_cancelled=function(e)stop(e),error=function(e)list(error=conditionMessage(e)))
    if(!is.null(assessed$error)){
      out[[length(out)+1L]]<-unit_unassessed_mapping(mapping,population,assessed$error,table);next
    }
    remaining<-remaining-budget_rows;counts<-empty_unit_counts();findings<-list();facts<-assessed$facts
    custom<-Filter(function(d)identical(d$action,"custom"),unit_vocabulary_decisions(mapping))
    for(r in assessed$review$expressions){
      if(cancelled())return(list(status="cancelled",mappings=list(),reason="Cancelled; partial unit results discarded"))
      active<-facts$expression==r$expression&facts$source_status==r$source_status
      rows<-sort(unique(facts$row[active]));cells<-sum(active)*if(shared)length(mapping$value_columns) else 1L
      classification<-if(r$source_status=="dimensionless")"dimensionless" else
        if(r$source_status%in%c("unknown","missing"))"missing" else
        if(r$source_status!="available")"not_assessed" else if(r$status=="ambiguous")"ambiguous" else if(r$deprecated)"deprecated" else r$status
      counts[[classification]]<-counts[[classification]]+cells
      declared<-Filter(function(d)identical(d$expression,r$expression),custom)
      annotation<-if(length(declared))declared[[1]]$description else NULL
      if(!is.null(annotation))counts$custom<-counts$custom+cells
      if(!classification%in%c("listed","dimensionless")){
        reason<-switch(classification,not_found="Recorded unit expression was not found in the frozen QUDT catalogue. Suggestions are not corrections.",
          ambiguous="Recorded unit expression has multiple QUDT matches; no interpretation was selected automatically.",
          deprecated="The recorded unit matches a deprecated QUDT entry.",missing="No unit expression is available for QUDT comparison.",
          not_assessed=paste("Unit source could not be assessed:",r$source_status))
        if(shared){
          findings[[length(findings)+1L]]<-unit_validation_finding(table,mapping,classification,r$expression,rows,reason,
            unique(c(r$candidates,r$suggestions)),annotation)
        }else for(position in unique(facts$value_position[active])){
          affected<-mapping;affected$value_columns<-Filter(function(ref)ref$position==position,mapping$value_columns)
          affected_rows<-sort(unique(facts$row[active&facts$value_position==position]))
          findings[[length(findings)+1L]]<-unit_validation_finding(table,affected,classification,r$expression,affected_rows,reason,
            unique(c(r$candidates,r$suggestions)),annotation)
        }
      }
    }
    unassessed<-counts$missing+counts$not_assessed
    out[[length(out)+1L]]<-list(mapping_id=mapping$mapping_id,table_id=table$table_id,resource_id=table$resource_id,
      resource_ids=unique(c(table$resource_id,mapping$source$binding$table$resource_id,mapping$source$resource_id,
        if(!is.null(mapping$source$table_id))unit_linked_table(mapping$source,prep$tables)$resource_id)),
      status=if(unassessed)"completed_with_limitations" else "completed",reason=if(unassessed)"Some unit expressions could not be compared" else "All applicable recorded expressions assessed",
      population_count=population,evaluated_rows=population-unassessed,unclassified_rows=unassessed,
      summary=list(counts=counts,distinct_expressions=length(assessed$review$expressions)),rows=list(),findings=findings,
      checks=list(list(rule_id="UOM-COVERAGE",family="units",table_id=table$table_id,mapping_id=mapping$mapping_id,
        applicability="applicable",execution_state=if(unassessed)"completed_with_limitations" else "completed",
        population_count=population,evaluated_count=population-unassessed,reason="Counts describe measurement-row unit associations; custom is an annotation subset.")))
    progress(paste("QUDT unit association",length(out),"of",length(mappings),"assessed"))
  }
  list(status=if(!length(out))"not_applicable" else if(any(vapply(out,function(m)m$status!="completed",logical(1))))"completed_with_limitations" else "completed",
    mappings=out,catalogue=frozen$unit_catalogue,values_converted=FALSE,consistency_checked=FALSE)
}

invalidate_unit_sources <- function(result,bad){
  for(i in seq_along(result$mappings)){
    m<-result$mappings[[i]]
    if(any(unlist(m$resource_ids)%in%bad)){
      m$status<-"unreadable";m$reason<-"Unit source integrity changed before result commit"
      m$population_count<-NULL;m$evaluated_rows<-0L;m$unclassified_rows<-NULL
      m$summary<-NULL;m$rows<-list();m$findings<-list();m$checks<-list()
      result$mappings[[i]]<-m;result$status<-"completed_with_limitations"
    }
  }
  result
}
