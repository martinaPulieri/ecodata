# Small reference definitions are frozen in the UI thread; geometry is not read.
freeze_geography_reference <- function(root=NULL,manifest_path=NULL) {
  if(is.null(root)||!nzchar(trimws(root)))root<-NULL else {
    scalar_text(root,"geographic reference folder")
    root<-gsub("\\","/",root,fixed=TRUE)
    if(grepl("^//|(^|/)(Dropbox|OneDrive[^/]*)(/|$)",root,ignore.case=TRUE))
      stop("Geographic references require a local non-synchronised folder")
    root<-normalizePath(root,winslash="/",mustWork=FALSE)
    if(grepl("^//|(^|/)(Dropbox|OneDrive[^/]*)(/|$)",root,ignore.case=TRUE))
      stop("Geographic references require a local non-synchronised folder")
  }
  if(is.null(manifest_path))manifest_path<-if(!is.null(root)&&file.exists(file.path(root,"geographic-reference-manifest.json")))
    file.path(root,"geographic-reference-manifest.json") else system.file("reference-manifests","geography-natural-earth-1.0.json",package="ecodata",mustWork=TRUE)
  manifest<-tryCatch({
    info<-file.info(manifest_path)
    if(is.na(info$size)||info$size>1024^2)stop("Reference manifest missing or exceeds 1 MiB")
    value<-decode_json(paste(readLines(manifest_path,warn=FALSE),collapse="\n"))
    if(!identical(value$contract_version,"geographic-reference-manifest-1.0"))stop("Unsupported reference manifest")
    value
  },error=function(e)list(unavailable_reason=conditionMessage(e)))
  list(root=root,manifest=manifest,manifest_hash=hash_text(json_text(manifest)))
}

load_frozen_geography_reference <- function(repo,snapshot) {
  if(is.null(snapshot$root))return(NULL)
  if(!is.null(snapshot$manifest$unavailable_reason))stop(snapshot$manifest$unavailable_reason)
  if(!identical(hash_text(json_text(snapshot$manifest)),snapshot$manifest_hash))stop("Frozen reference manifest integrity mismatch")
  path<-tempfile("frozen-geography-",tmpdir=file.path(repo$root,"tmp"),fileext=".json")
  on.exit(unlink(path),add=TRUE)
  writeLines(json_text(snapshot$manifest),path,useBytes=TRUE)
  load_geographic_reference(snapshot$root,path)
}

geography_rule_definitions <- function() list(rules=c(coordinate_rules()$rules,geographic_rules()$rules))

geography_row_outcome <- function(row) {
  outcomes<-vapply(row$checks,`[[`,character(1),"outcome")
  for(state in c("finding","uncertain","not_evaluated"))if(state%in%outcomes)return(state)
  if(all(outcomes=="not_applicable"))"not_applicable" else "pass"
}

# Derive all normalised records from the same nine-rule row payload.
refresh_geography_mapping <- function(m) {
  ids<-sort(names(geography_rule_definitions()$rules))
  if("locality"%in%names(m$mapping$columns))ids<-sort(c(ids,"GEO-10"))
  m$summary<-if(length(m$rows)||identical(m$population_count,0L)||identical(m$population_count,0))
    coordinate_group_summary(m$rows,list(rules=stats::setNames(as.list(ids),ids))) else
      list(rules=stats::setNames(lapply(ids,function(id)list(pass=0L,finding=0L,uncertain=0L,
        not_evaluated=m$population_count,not_applicable=0L)),ids),unique_affected_rows=0L)
  m$checks<-lapply(ids,function(id){counts<-m$summary$rules[[id]]
    evaluated<-sum(unlist(counts[c("pass","finding","uncertain")]))
    blocked<-is.null(m$population_count)||!is.null(counts$not_evaluated)&&counts$not_evaluated==m$population_count&&m$population_count>0
    not_applicable<-!is.null(m$population_count)&&!is.null(counts$not_applicable)&&counts$not_applicable==m$population_count&&m$population_count>0
    reasons<-unique(vapply(m$rows,function(row)row$checks[[id]]$reason,character(1)))
    list(rule_id=id,rule_version=if(id=="GEO-10")"1.1" else "1.0",table_id=m$table_id,group_id=m$group_id,mapping_id=m$mapping_id,
      applicability=if(blocked)"prerequisites_missing" else
      if(not_applicable)"not_applicable" else "applicable",
      execution_state=if(m$status=="cancelled")"cancelled" else if(blocked||not_applicable)"not_started" else "completed",population_count=m$population_count,
      evaluated_count=evaluated,coverage=if(is.null(m$population_count))"unknown" else
        if(!is.null(counts$not_evaluated)&&counts$not_evaluated>0)"limited" else "complete",
      counts=counts,reason=if(length(reasons))paste(reasons,collapse="; ") else
        if(is.null(m$reason))"Saved independent geographic rule outcomes" else m$reason)
  })
  m$findings<-list()
  for(i in seq_along(m$rows)) {
    row<-m$rows[[i]];row$status<-geography_row_outcome(row)
    for(id in names(row$checks))if(row$checks[[id]]$outcome=="finding") {
      check<-row$checks[[id]]
      m$findings[[length(m$findings)+1L]]<-list(rule_id=id,rule_version=check$rule_version,
        table_id=m$table_id,group_id=m$group_id,mapping_id=m$mapping_id,
        severity=check$severity,reason=check$reason,details=check$details,
        row_locators=list(row$row_locator),original_values=list(json_text(c(row$coordinate$original_values,row$original_values))))
    }
    m$rows[[i]]<-row
  }
  m$evaluated_rows<-length(m$rows)
  m$unclassified_rows<-if(is.null(m$population_count))NULL else m$population_count-length(m$rows)
  m
}

run_geography_family <- function(repo,frozen,limits,cancelled,progress=function(message)NULL) {
  progress("Verifying pinned references and preparing geographic geometry")
  reference_error<-NULL
  reference<-tryCatch(load_frozen_geography_reference(repo,frozen$geographic_reference),
    error=function(e){reference_error<<-conditionMessage(e);NULL})
  progress("Assessing coordinate and geographic consistency rules")
  evaluation<-run_geographic_consistency(repo,frozen$version_id,frozen$config_id,reference=reference,
    cancelled=cancelled,max_output_rows=limits$max_output_rows,expected_workspace_revision=frozen$workspace_revision,progress=progress)
  mappings<-lapply(evaluation$groups,function(m){
    if(is.null(m$reason))m$reason<-"Geographic rules assessed independently; see per-rule coverage"
    m$mapping_id<-paste(m$table_id,m$group_id,sep=":geography:")
    m$rows<-lapply(m$rows,function(row){
      row$checks<-c(row$coordinate$checks,row$checks)
      row$checks<-row$checks[sort(names(row$checks))]
      row$mapping_id<-m$mapping_id;row
    })
    refresh_geography_mapping(m)
  })
  list(contract_version="geography-family-1.0",status=evaluation$status,context=evaluation$context,
    reference_error=reference_error,reference_files=if(is.null(reference))list() else reference$verification_files,
    mappings=mappings,reason=if(!length(mappings))"No confirmed geographic groups; confirm geographic fields first" else
      "Geographic rules assessed independently; see per-rule coverage and skipped checks")
}

invalidate_geography_references <- function(result,bad) {
  if(!length(bad))return(result)
  for(i in seq_along(result$mappings)) {
    m<-result$mappings[[i]]
    m$rows<-lapply(m$rows,function(row){ids<-geographic_reference_rule_ids(row,bad)
      for(id in intersect(ids,names(row$checks)))if(geographic_reference_dependent(row$checks[[id]]))
      row$checks[[id]]<-coordinate_assessment(id,"not_evaluated","Reference integrity changed before result commit")
      if("GEO-06"%in%ids)row$evidence$country<-NULL
      if("GEO-07"%in%ids)row$evidence$environment<-NULL
      if("GEO-10"%in%ids){row$evidence$locality<-NULL;row$margin_m$locality<-NULL}
      row})
    if(length(m$rows))m$status<-"completed_with_limitations"
    result$mappings[[i]]<-refresh_geography_mapping(m)
  }
  if(!is.null(result$context$reference)) {
    for(role in bad)result$context$reference$availability[[role]]<-FALSE
    result$context$reference$commit_integrity_limitations<-as.list(bad)
    result$context$context_hash<-NULL
    result$context$context_hash<-hash_text(json_text(result$context))
  }
  result$status<-"completed_with_limitations";result
}
