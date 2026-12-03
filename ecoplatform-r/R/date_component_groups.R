# Proposed bindings only: no date assembly, calendar verdict or confirmation.
date_component_group_evidence <- function(table,positions,infos,sample,profiles) {
  roles<-names(positions);rows<-unlist(sample$row_numbers,use.names=FALSE)
  values<-lapply(positions,function(p)unname(table$data[[p+1L]][rows]))
  blank<-matrix(unlist(lapply(values,function(v)vapply(v,blank_contract_value,logical(1)))),nrow=length(rows),ncol=length(roles))
  structure<-if(length(roles)==3L)"split" else "split-month-year"
  pattern_id<-if(structure=="split")"split-numeric" else "split-month-year"
  pattern<-date_patterns("date-patterns-1.3")$patterns[[pattern_id]]
  shaped<-vapply(seq_along(rows),function(r)date_pattern_match(lapply(values,`[[`,r),pattern),logical(1))
  plausible<-rep(FALSE,length(rows));upper<-c(day=31,month=12,year=9999)
  for(r in which(shaped)) {
    numbers<-vapply(values,function(v)as.integer(v[[r]]),integer(1))
    plausible[[r]]<-all(numbers>=1&numbers<=upper[roles])
  }
  sources<-vapply(roles,function(role)if(role%in%unlist(infos[[positions[[role]]+1L]]$header$roles))"header" else "values",character(1))
  names(sources)<-roles
  contexts<-unique(vapply(roles,function(role)if(sources[[role]]=="header")infos[[positions[[role]]+1L]]$context else "",character(1)))
  contexts<-contexts[nzchar(contexts)]
  ambiguous<-roles[vapply(roles,function(role){
    info<-infos[[positions[[role]]+1L]]
    isTRUE(info$header$ambiguous)||(sources[[role]]=="values"&&length(profiles[[role]]$candidate_roles)>1L)
  },logical(1))]
  keys<-vapply(seq_along(rows),function(r)json_text(lapply(values,`[[`,r)),character(1))
  examples<-lapply(utils::head(which(!duplicated(keys)),3L),function(r)list(row_number=rows[[r]],values=lapply(values,`[[`,r)))
  list(contract_version="date-component-group-1.0",
    group_id=paste0("component-group:",hash_text(json_text(list(table=table$schema,columns=as.list(positions),structure=structure)))),
    table=table$schema,structure=structure,columns=lapply(positions,function(p)column_contract(table$schema,p)),
    pattern_hint=pattern_id,confirmed=FALSE,calendar_assessed=FALSE,scope="sample_only",
    header_context=if(length(contexts))contexts[[1]] else "",role_sources=as.list(sources),
    value_only=all(sources=="values"),ambiguous_roles=unname(as.list(ambiguous)),
    has_value_conflicts=any(vapply(roles,function(role){p<-profiles[[role]]$roles[[role]]
      p$out_of_range_count>0L||p$unsupported_count>0L},logical(1))),
    sample=sample,value_evidence=profiles,header_evidence=lapply(positions,function(p)infos[[p+1L]]$header),
    sample_counts=list(complete_shape=sum(shaped),complete_plausible=sum(plausible),
      incomplete=sum(rowSums(blank)>0L&rowSums(blank)<length(roles))),examples=examples,
    full_group_ids=list(),preferred_full_group_ids=list(),month_year_group_id=NULL,
    reason="Candidate bindings only; numeric values can be identifiers or measures. Column semantics and exact formats require confirmation.")
}

build_date_component_groups <- function(table,fields=NULL,max_groups=100L,max_combinations=2000L) {
  max_groups<-integer_bound(max_groups,"candidate group limit",1000L)
  max_combinations<-integer_bound(max_combinations,"candidate combination limit",100000L)
  groups<-list();checks<-0L;truncated<-FALSE
  finish<-function()list(contract_version="date-component-groups-1.0",groups=groups,
    combinations_examined=checks,group_limit=max_groups,combination_limit=max_combinations,truncated=truncated,
    limitations=if(truncated)list("Candidate search limit reached; additional assignments remain available for manual review.") else list())
  if(is.null(table$schema)||is.null(table$data)||(!is.null(table$status)&&table$status!="complete"))return(finish())
  count<-length(table$schema$headers)
  if(is.null(fields))fields<-lapply(seq_len(count),function(i)list(position=i-1L,header=table$schema$headers[[i]],
    component_header=date_component_header_clues(table$schema$headers[[i]])))
  if(length(fields)!=count||any(!vapply(seq_len(count),function(i)isTRUE(fields[[i]]$position==i-1L)&&
    identical(fields[[i]]$header,table$schema$headers[[i]]),logical(1))))stop("Field clues do not match table positions/headers")
  cache<-new.env(parent=emptyenv())
  mask<-function(i){key<-paste0("mask",i)
    if(!exists(key,cache,inherits=FALSE))cache[[key]]<-!vapply(table$data[[i]],blank_contract_value,logical(1))
    cache[[key]]}
  profile<-function(i,sample){key<-paste0("profile",i,":",hash_text(json_text(sample$row_numbers)))
    if(!exists(key,cache,inherits=FALSE))cache[[key]]<-assess_date_component_values(table$data[[i]],sample)
    cache[[key]]}
  infos<-lapply(seq_len(count),function(i){
    header<-fields[[i]]$component_header
    if(is.null(header))header<-date_component_header_clues(fields[[i]]$header)
    roles<-as.character(unlist(header$roles,use.names=FALSE))
    if(isTRUE(header$excluded))return(list(header=header,roles=character(),context=""))
    from_header<-length(roles)>0L
    if(!from_header)roles<-as.character(unlist(profile(i,date_component_row_sample(mask(i)))$candidate_roles,use.names=FALSE))
    list(header=header,roles=roles,context=if(from_header)paste(sort(unique(unlist(header$context_tokens,use.names=FALSE))),collapse=" ") else "")
  })
  contexts<-unique(vapply(infos,`[[`,character(1),"context"));contexts<-c(contexts[nzchar(contexts)],"")
  pool<-function(role,context,include_values=FALSE){
    values<-which(vapply(infos,function(info)!length(info$header$roles)&&!isTRUE(info$header$excluded)&&role%in%info$roles,logical(1)))
    exact<-which(vapply(infos,function(info)role%in%unlist(info$header$roles)&&!isTRUE(info$header$excluded)&&info$context==context,logical(1)))
    if(include_values)return(unique(c(values,exact)))
    if(length(exact))return(exact)
    if(nzchar(context)) {
      generic<-which(vapply(infos,function(info)role%in%unlist(info$header$roles)&&!isTRUE(info$header$excluded)&&!nzchar(info$context),logical(1)))
      if(length(generic))return(generic)
    }
    values
  }
  add<-function(positions){
    if(checks>=max_combinations){truncated<<-TRUE;return(NULL)}
    checks<<-checks+1L
    if(anyDuplicated(positions))return(NULL)
    key<-paste(names(positions),positions,sep="=",collapse=",")
    lookup<-paste0("group",key)
    if(exists(lookup,cache,inherits=FALSE))return(cache[[lookup]])
    if(length(groups)>=max_groups){truncated<<-TRUE;return(NULL)}
    nonblank<-Reduce(`|`,lapply(positions,function(p)mask(p+1L)))
    sample<-date_component_row_sample(nonblank)
    profiles<-lapply(positions,function(p)profile(p+1L,sample))
    g<-date_component_group_evidence(table,positions,infos,sample,profiles)
    if(g$value_only&&g$sample_counts$complete_plausible==0L)return(NULL)
    index<-length(groups)+1L;groups[[index]]<<-g;cache[[lookup]]<-index;index
  }
  searches<-lapply(contexts,function(context)list(context=context,include_values=FALSE))
  if(any(vapply(infos,function(info)!length(info$header$roles)&&length(info$roles)>0L,logical(1))))
    searches[[length(searches)+1L]]<-list(context="",include_values=TRUE)
  searched_pools<-character()
  for(search in searches) {
    context<-search$context
    months<-pool("month",context,search$include_values);years<-pool("year",context,search$include_values);days<-pool("day",context,search$include_values)
    pool_key<-json_text(list(month=as.list(months),year=as.list(years),day=as.list(days)))
    if(pool_key%in%searched_pools)next
    searched_pools<-c(searched_pools,pool_key)
    for(m in months) {
      for(y in years) {
        pair<-add(c(month=m-1L,year=y-1L));if(truncated)break
        if(is.null(pair))next
        for(d in days) {
          full<-add(c(day=d-1L,month=m-1L,year=y-1L));if(truncated)break
          if(!is.null(full)) {
            groups[[full]]$month_year_group_id<-groups[[pair]]$group_id
            groups[[pair]]$full_group_ids<-as.list(unique(c(unlist(groups[[pair]]$full_group_ids),groups[[full]]$group_id)))
            if(groups[[full]]$value_evidence$day$roles$day$plausible_count>0L)
              groups[[pair]]$preferred_full_group_ids<-as.list(unique(c(unlist(groups[[pair]]$preferred_full_group_ids),groups[[full]]$group_id)))
          }
        }
        if(truncated)break
      }
      if(truncated)break
    }
    if(truncated)break
  }
  finish()
}
