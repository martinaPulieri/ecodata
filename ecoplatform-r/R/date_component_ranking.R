# Rank existing bounded evidence only; ordering never selects or confirms a group.
rank_date_component_groups <- function(result) {
  groups<-result$groups
  result$ranking_contract_version<-"date-component-ranking-1.0"
  result$ranking_incomplete<-isTRUE(result$truncated)
  if(!length(groups))return(result)
  contexts<-unique(vapply(groups,`[[`,character(1),"header_context"))
  multiple_contexts<-sum(nzchar(contexts))>1L
  reasons<-c("Clear component headers supported by aligned sampled values.",
    "Combined header and sampled value clues; component semantics require review.",
    "Header clues retained despite missing or conflicting sampled evidence.",
    "Sampled values only; identifiers or measurements can resemble date components.")
  for(i in seq_along(groups)) {
    g<-groups[[i]]
    sources<-unlist(g$role_sources,use.names=FALSE)
    header_count<-sum(sources=="header")
    header_ambiguous<-any(vapply(g$header_evidence,function(h)isTRUE(h$ambiguous),logical(1)))
    supported<-g$sample_counts$complete_plausible>0L&&!g$has_value_conflicts
    tier<-if(!header_count)4L else if(!supported)3L else
      if(header_count==length(sources)&&!header_ambiguous)1L else 2L
    warnings<-character()
    if(length(g$ambiguous_roles))warnings<-c(warnings,"ambiguous_roles")
    if(g$value_only)warnings<-c(warnings,"values_only")
    if(g$has_value_conflicts)warnings<-c(warnings,"value_conflicts")
    if(g$sample_counts$incomplete>0L)warnings<-c(warnings,"missing_values")
    if(!g$sample$sampled_count||!g$sample_counts$complete_plausible)warnings<-c(warnings,"insufficient_sample")
    if(multiple_contexts)warnings<-c(warnings,"multiple_contexts")
    if(result$ranking_incomplete)warnings<-c(warnings,"incomplete_search")
    g$evidence_tier<-tier
    g$support_ratio<-if(g$sample$sampled_count)g$sample_counts$complete_plausible/g$sample$sampled_count else 0
    g$precision_penalty<-0L
    g$ranking_reason<-reasons[[tier]]
    g$ranking_warnings<-as.list(warnings)
    groups[[i]]<-g
  }
  # Penalise only a partial group's position relative to supported full extensions.
  # Incomplete/conflicting full evidence cannot displace a useful month/year pair.
  ids<-vapply(groups,`[[`,character(1),"group_id")
  for(i in seq_along(groups)) {
    g<-groups[[i]]
    if(g$structure!="split-month-year")next
    full_indices<-match(unlist(g$full_group_ids,use.names=FALSE),ids)
    full_indices<-full_indices[!is.na(full_indices)]
    prefer<-vapply(full_indices,function(j){full<-groups[[j]]
      full$structure=="split"&&identical(full$month_year_group_id,g$group_id)&&
        full$sample_counts$complete_plausible>0L&&!full$has_value_conflicts&&
        full$evidence_tier<=g$evidence_tier},logical(1))
    if(any(prefer)) {
      groups[[i]]$precision_penalty<-1L
      groups[[i]]$ranking_reason<-paste(g$ranking_reason,
        "A supported full-date extension is listed first; month/year remains available.")
    }
  }
  tiers<-vapply(groups,`[[`,integer(1),"evidence_tier")
  penalties<-vapply(groups,`[[`,integer(1),"precision_penalty")
  ratios<-vapply(groups,`[[`,numeric(1),"support_ratio")
  position<-function(role)vapply(groups,function(g)if(is.null(g$columns[[role]]))-1 else g$columns[[role]]$position,numeric(1))
  ordering<-order(tiers,penalties,-ratios,position("day"),position("month"),position("year"),ids)
  # Evidence ties exclude positions and IDs: those establish display order only.
  keys<-paste(tiers,penalties,sprintf("%.17g",ratios),sep=":")
  ranks<-match(keys,unique(keys[ordering]))
  for(i in seq_along(groups)) {
    same_structure<-vapply(groups,function(g)identical(g$structure,groups[[i]]$structure),logical(1))
    competing<-which(ranks==ranks[[i]]&same_structure&seq_along(groups)!=i)
    groups[[i]]$evidence_rank<-ranks[[i]]
    groups[[i]]$competing_group_ids<-as.list(ids[competing[order(ids[competing])]])
    if(length(competing))groups[[i]]$ranking_warnings<-c(groups[[i]]$ranking_warnings,list("tied_evidence"))
    groups[[i]]$display_order<-match(i,ordering)
  }
  result$groups<-groups[ordering]
  result
}
