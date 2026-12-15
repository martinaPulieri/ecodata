geographic_invalidate_reference <- function(reference,bad) {
  if(is.null(reference))return(NULL)
  for(role in bad)reference$available[[role]]<-FALSE
  reference
}

#' Evaluate geographic consistency for confirmed groups without database writes
#' @param repo Open repository handle.
#' @param version_id,config_id Exact active source and saved configuration.
#' @param reference Explicit prepared/verified local reference; NULL reports
#'   unavailable references while independent uncertainty checks still run.
#' @param cancelled Cooperative cancellation function.
#' @param max_output_rows Maximum row/group records, default 100000.
#' @param expected_workspace_revision Optional displayed membership revision.
#' @param progress Optional callback receiving batch progress messages.
#' @return geographic-consistency-evaluation-1.0 with frozen source/configuration,
#'   coordinate/reference/rule context and independent per-group rule coverage.
#'   Locality mappings add independent GEO-10 coverage. No configurations,
#'   operations or results are persisted by this service. Dataset coordinate
#'   conversion, Darwin Core mapping and calendar checks remain out of scope.
#' @export
run_geographic_consistency <- function(repo,version_id,config_id,reference=NULL,cancelled=function()FALSE,
  max_output_rows=100000L,expected_workspace_revision=NULL,progress=function(message)NULL) {
  if(!is.function(cancelled))stop("cancelled must be a function")
  stopped<-FALSE
  cancel<-function(){if(stopped)return(TRUE);flag<-cancelled()
    if(!is.logical(flag)||length(flag)!=1L||is.na(flag))stop("Invalid cancellation flag")
    stopped<<-flag;flag}
  coordinates<-run_coordinate_validation(repo,version_id,config_id,cancelled=cancel,
    max_output_rows=max_output_rows,expected_workspace_revision=expected_workspace_revision,progress=progress)
  input<-read_validation_tables(repo,version_id,config_id,cancelled=cancel,
    expected_workspace_revision=coordinates$context$workspace_revision)
  rules<-geographic_rules()
  if(!is.null(reference))reference<-geographic_invalidate_reference(reference,geographic_reference_files_ok(reference))
  snapshot<-if(is.null(reference))NULL else reference$manifest
  if(!is.null(snapshot)) {
    snapshot$availability<-reference$available
    snapshot$load_errors<-if(is.null(reference$errors))list() else reference$errors
  }
  context<-list(coordinate_context=coordinates$context,reference=snapshot,rules=catalogue_snapshot(rules),locality_rules=catalogue_snapshot(datum_catalogue()),
    locality_policy=catalogue_snapshot(geographic_locality_rules()),
    version_id=version_id,config_id=config_id,config_hash=input$config_hash)
  context$context_hash<-hash_text(json_text(context))
  result<-list(contract_version="geographic-consistency-evaluation-1.0",context=context,groups=list(),calendar_validation=FALSE)
  assessment_cache<-new.env(parent=emptyenv())
  cached<-0L
  for(cg in coordinates$groups) {
    g<-cg$mapping;t<-find_prepared_table(input,cg$table_id)
    group_rules<-rules
    if("locality"%in%names(g$columns))group_rules$rules<-c(group_rules$rules,datum_catalogue()$rules)
    if(!cg$status%in%c("completed","completed_with_limitations")||is.null(t)||t$status!="complete") {
      result$groups[[length(result$groups)+1L]]<-coordinate_blocked_group(g,t,
        if(cg$status=="cancelled")"cancelled" else "not_evaluated",cg$reason,group_rules)
      next
    }
    settings<-geographic_spatial_settings(g)
    rows<-vector("list",length(cg$rows))
    for(batch in validation_row_batches(length(cg$rows))) {
     if(cancel())break
     for(i in batch) {
      if((i-1L)%%128L==0L&&cancel())break
      values<-list()
      for(role in intersect(c("country","country_code","environment","uncertainty","locality"),names(g$columns)))
        values[[role]]<-t$data[[g$columns[[role]]$position+1L]][[i]]
      # Repeated sampling stations reuse only scientific assessment, never row
      # identities or source/group evidence. Cache lifetime is one frozen call.
      coordinate<-cg$rows[[i]]
      key<-hash_text(json_text(list(original_coordinates=coordinate$original_values,crs=coordinate$crs,
        components=coordinate$components,range_check=coordinate$checks[["GEO-04"]],values=values,
        environment_values=g$environment_values,settings=settings,locality=g$locality,decimal_mark=t$parser$decimal_mark)))
      if(exists(key,envir=assessment_cache,inherits=FALSE))row<-get(key,envir=assessment_cache) else {
        ordinary<-values;ordinary$locality<-NULL
        row<-check_geographic_consistency(coordinate,ordinary,reference,g$environment_values,
          settings$territorial_expectation,settings$country_context,settings$spatial_margins,t$parser$decimal_mark)
        row$original_values<-values
        if(identical(coordinate$kind,"projected")&&row$checks[["GEO-05"]]$outcome=="pass") {
          country<-if(!is.null(values$country_code)&&nzchar(values$country_code))values$country_code else values$country
          row$checks[["GEO-06"]]<-if(row$checks[["GEO-08"]]$outcome=="finding")coordinate_assessment("GEO-06","not_evaluated","invalid_coordinate_uncertainty") else
            geographic_place_assessment(coordinate,country,reference,"country",row$margin_m$country,settings$country_context)
        }
        if("locality"%in%names(g$columns))row$checks[["GEO-10"]]<-
          if(is.null(values$locality)||!nzchar(coordinate_trim(values$locality)))coordinate_assessment("GEO-10","not_applicable","locality_not_supplied") else
            if(row$checks[["GEO-08"]]$outcome=="finding")coordinate_assessment("GEO-10","not_evaluated","invalid_coordinate_uncertainty") else
              geographic_locality_assessment(coordinate,values$locality,reference,geographic_locality_settings(g),
                row$uncertainty_m,settings$country_context)
        if(!is.null(row$checks[["GEO-10"]])) {
          row$evidence$locality<-row$checks[["GEO-10"]]$details
          row$margin_m$locality<-row$checks[["GEO-10"]]$details$margin_m
          row$limitations<-as.list(unique(c(unlist(row$limitations),unlist(row$checks[["GEO-10"]]$details$limitations))))
        }
        if(cached<1000L){assign(key,row,envir=assessment_cache);cached<-cached+1L}
      }
      row$coordinate<-cg$rows[[i]]
      row$row_number<-i;row$row_locator<-cg$rows[[i]]$row_locator;row$table_id<-cg$table_id;row$group_id<-g$group_id
      rows[[i]]<-row
     }
     if(stopped)break
     progress(paste("Geographic consistency:",max(batch),"/",length(cg$rows),"rows assessed for",g$group_id))
    }
    if(stopped)out<-coordinate_blocked_group(g,t,"cancelled","Geographic checks cancelled; partial output discarded",rules) else {
      limited<-cg$status=="completed_with_limitations"||
        any(vapply(rows,function(r)any(vapply(r$checks,function(c)c$outcome%in%c("not_evaluated","uncertain"),logical(1))),logical(1)))
      out<-list(group_id=g$group_id,table_id=cg$table_id,resource_id=cg$resource_id,mapping=g,
        status=if(limited)"completed_with_limitations" else "completed",population_count=cg$population_count,
        evaluated_rows=length(rows),not_evaluated_rows=0L,rows=rows,summary=coordinate_group_summary(rows,group_rules))
    }
    result$groups[[length(result$groups)+1L]]<-out
  }
  bad_reference<-if(is.null(reference))character() else geographic_reference_files_ok(reference)
  verified<-verify_input(repo,version_id)$resources
  bad_source<-verified$resource_id[is.na(verified$ok)|!verified$ok]
  for(i in seq_along(result$groups)) {
    out<-result$groups[[i]]
    if(out$resource_id%in%bad_source)out<-coordinate_blocked_group(out$mapping,NULL,"not_evaluated","Source integrity changed during geographic checks",list(rules=out$summary$rules)) else
      if(length(bad_reference)&&length(out$rows)) {
        out$rows<-lapply(out$rows,function(r){for(id in intersect(geographic_reference_rule_ids(r,bad_reference),names(r$checks)))if(geographic_reference_dependent(r$checks[[id]]))
          r$checks[[id]]<-coordinate_assessment(id,"not_evaluated","Reference integrity changed during geographic checks")
          if("GEO-10"%in%geographic_reference_rule_ids(r,bad_reference)) {
            r$evidence$locality<-NULL;r$margin_m$locality<-NULL
          }
          r})
        out$summary<-coordinate_group_summary(out$rows,list(rules=out$summary$rules));out$status<-"completed_with_limitations"
      }
    result$groups[[i]]<-out
  }
  assert_workspace_active(repo,version_id,input$workspace_revision)
  if(cancel())for(i in seq_along(result$groups)) {
    g<-result$groups[[i]]$mapping
    result$groups[[i]]<-coordinate_blocked_group(g,find_prepared_table(input,g$table$table_id),"cancelled",
      "Geographic checks cancelled; all partial output discarded",rules)
  }
  result$status<-if(stopped)"cancelled" else if(!length(result$groups)||
    any(vapply(result$groups,function(g)g$status!="completed",logical(1))))"completed_with_limitations" else "completed"
  contract_copy(result)
}
