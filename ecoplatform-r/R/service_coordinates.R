# Scoped coverage records retain known populations even when no rows are assessed.
coordinate_blocked_group <- function(group,table,status,reason,rules) {
  population<-if(is.null(table))NULL else table$population_count
  list(group_id=group$group_id,table_id=group$table$table_id,resource_id=group$table$resource_id,
    status=status,reason=reason,mapping=group,population_count=population,evaluated_rows=0L,
    not_evaluated_rows=population,rows=list(),summary=list(rules=stats::setNames(lapply(names(rules$rules),function(id)
      list(pass=0L,finding=0L,uncertain=0L,not_evaluated=population,not_applicable=0L)),names(rules$rules))))
}

coordinate_group_summary <- function(rows,rules) {
  counts<-stats::setNames(lapply(names(rules$rules),function(id){
    values<-vapply(rows,function(r)r$checks[[id]]$outcome,character(1))
    as.list(stats::setNames(vapply(c("pass","finding","uncertain","not_evaluated","not_applicable"),
      function(s)sum(values==s),integer(1)),c("pass","finding","uncertain","not_evaluated","not_applicable")))
  }),names(rules$rules))
  affected<-Filter(function(r)any(vapply(r$checks,function(c)c$outcome=="finding",logical(1))),rows)
  list(rules=counts,unique_affected_rows=length(affected))
}

coordinate_group_prerequisite <- function(input,g,t) {
  if(!identical(g$status,"confirmed"))return("Geographic mapping is stale or unconfirmed")
  if(is.null(t)||t$status!="complete")return(if(is.null(t))"Mapped geographic table is unavailable" else t$reason)
  if(!contract_equal(g$table,t$schema)||!contract_equal(g$parser,t$parser))return("Geographic mapping schema or parser is stale")
  resource<-Filter(function(r)identical(r$resource_id,g$table$resource_id),input$resources)
  if(length(resource)!=1L||!isTRUE(resource[[1]]$integrity_ok)||!identical(resource[[1]]$sha256,g$source_sha256))return("Geographic source integrity mismatch")
  # Reconstruct the structural declaration before reading mapped positions.
  columns<-vapply(g$columns,`[[`,numeric(1),"position")
  tryCatch({geographic_declaration(t,list(group_id=g$group_id,columns=columns,crs=g$crs,
    evidence=g$evidence,environment_values=g$environment_values,missing_markers=g$missing_markers),input$configuration,g$actor_id)
    coordinate_markers(if(is.null(g$missing_markers))list() else g$missing_markers)
    NULL},error=function(e)paste("Invalid geographic declaration:",conditionMessage(e)))
}

#' Evaluate confirmed coordinate groups without Shiny or database writes
#' @param repo Open repository handle.
#' @param version_id,config_id Exact active source and saved configuration.
#' @param cancelled Cooperative function returning one nonmissing logical flag.
#' @param max_output_rows Maximum row/group records across all groups, at most one million.
#' @param expected_workspace_revision Optional displayed membership revision.
#' @param progress Optional callback receiving batch progress messages.
#' @return Frozen coordinate-evaluation-1.0 context and independently assessed
#'   groups, per-rule outcomes and coverage. No operations or results are saved.
#'   No spatial overlays, uncertainty assessment or calendar checks are run.
#' @export
run_coordinate_validation <- function(repo,version_id,config_id,cancelled=function()FALSE,
  max_output_rows=100000L,expected_workspace_revision=NULL,progress=function(message)NULL) {
  if(!is.function(cancelled))stop("cancelled must be a function")
  stopped<-FALSE
  cancel<-function(){if(stopped)return(TRUE);flag<-cancelled()
    if(!is.logical(flag)||length(flag)!=1L||is.na(flag))stop("Invalid cancellation flag")
    stopped<<-flag;flag}
  budget<-integer_bound(max_output_rows,"max_output_rows",1000000L)
  input<-read_validation_tables(repo,version_id,config_id,cancelled=cancel,
    expected_workspace_revision=expected_workspace_revision)
  rules<-coordinate_rules();groups<-geographic_groups(input$configuration)
  context<-list(version_id=version_id,config_id=config_id,config_hash=input$config_hash,
    workspace_revision=input$workspace_revision,resources=input$resources,
    rules=catalogue_snapshot(rules),mappings=groups,limits=list(max_output_rows=budget))
  context$context_hash<-hash_text(json_text(context))
  output<-list(contract_version="coordinate-evaluation-1.0",context=context,groups=list(),
    calendar_validation=FALSE,spatial_validation=FALSE)
  for(g in groups) {
    t<-find_prepared_table(input,g$table$table_id)
    reason<-coordinate_group_prerequisite(input,g,t)
    result<-if(!is.null(reason))coordinate_blocked_group(g,t,"not_evaluated",reason,rules) else
      if(cancel())coordinate_blocked_group(g,t,"cancelled","Coordinate checks cancelled; partial output discarded",rules) else
        if(t$population_count>budget)coordinate_blocked_group(g,t,"limited","Coordinate output-row quota reached",rules) else NULL
    if(is.null(result)) {
      rows<-vector("list",t$population_count)
      markers<-coordinate_markers(if(is.null(g$missing_markers))list() else g$missing_markers)
      assessment_cache<-new.env(parent=emptyenv())
      cached<-0L
      for(batch in validation_row_batches(t$population_count)) {
       if(cancel())break
       for(i in batch) {
        if((i-1L)%%128L==0L&&cancel())break
        value<-function(role)t$data[[g$columns[[role]]$position+1L]][[i]]
        crs<-switch(g$crs$mode,unknown=NULL,table=g$crs$value,column=value("crs"))
        projected<-all(c("x","y")%in%names(g$columns))
        pair<-if(projected)list(x=value("x"),y=value("y")) else list(latitude=value("latitude"),longitude=value("longitude"))
        key<-hash_text(json_text(list(pair=pair,crs=crs)))
        if(exists(key,envir=assessment_cache,inherits=FALSE))record<-get(key,envir=assessment_cache) else {
          record<-if(projected)projected_coordinate_assessment(pair$x,pair$y,crs,t$parser$decimal_mark,markers) else
            coordinate_pair_assessment(pair$latitude,pair$longitude,crs,t$parser$decimal_mark,markers,rules)
          if(cached<1000L){assign(key,record,envir=assessment_cache);cached<-cached+1L}
        }
        record$row_number<-i;record$row_locator<-row_locator(t$table_id,i)
        record$table_id<-t$table_id;record$group_id<-g$group_id
        rows[[i]]<-record
       }
       if(stopped)break
       progress(paste("Coordinates:",max(batch),"/",t$population_count,"rows assessed for",g$group_id))
      }
      if(stopped)result<-coordinate_blocked_group(g,t,"cancelled","Coordinate checks cancelled; partial output discarded",rules) else {
        limited<-any(vapply(rows,function(r)any(vapply(r$checks,function(c)c$outcome=="not_evaluated",logical(1))),logical(1)))
        result<-list(group_id=g$group_id,table_id=t$table_id,resource_id=t$resource_id,
          status=if(limited)"completed_with_limitations" else "completed",reason="Coordinate checks assessed; spatial checks deferred",
          mapping=g,population_count=t$population_count,evaluated_rows=length(rows),not_evaluated_rows=0L,
          rows=rows,summary=coordinate_group_summary(rows,rules))
        budget<-budget-length(rows)
      }
    }
    output$groups[[length(output$groups)+1L]]<-result
  }
  # Recheck immutable source bytes after evaluation, scoped to each resource.
  verified<-verify_input(repo,version_id)$resources
  bad<-verified$resource_id[is.na(verified$ok)|!verified$ok]
  for(i in seq_along(output$groups))if(output$groups[[i]]$resource_id%in%bad) {
    old<-output$groups[[i]];g<-old$mapping
    output$groups[[i]]<-coordinate_blocked_group(g,NULL,"not_evaluated","Source integrity changed during coordinate checks",rules)
  }
  assert_workspace_active(repo,version_id,input$workspace_revision)
  if(cancel())for(i in seq_along(output$groups)) {
    old<-output$groups[[i]]
    output$groups[[i]]<-coordinate_blocked_group(old$mapping,find_prepared_table(input,old$table_id),"cancelled",
      "Coordinate checks cancelled; partial output discarded",rules)
  }
  output$status<-if(stopped)"cancelled" else if(!length(groups)||
    any(vapply(output$groups,function(g)g$status!="completed",logical(1))))"completed_with_limitations" else "completed"
  output$reason<-if(!length(groups))"No confirmed geographic groups; confirm fields first" else "Coordinate checks only"
  contract_copy(output)
}
