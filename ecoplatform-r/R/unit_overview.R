# Source proposals only. Vocabulary comparison belongs to the validation worker.
unit_overview_plan <- function(table,config){
  if(!identical(table$status,"complete"))stop("Select a completely readable table")
  headers<-unlist(table$schema$headers,use.names=FALSE)
  all_saved<-unit_source_mappings(config,table$table_id)
  saved<-Filter(function(m)unit_mapping_matches(table,m),all_saved)
  stale<-Filter(function(m)!unit_mapping_matches(table,m)||identical(m$confirmation$state,"stale"),all_saved)
  hints<-suggest_unit_sources(table)
  saved_unit_columns<-unlist(lapply(saved,function(m)if(m$source$kind=="column")m$source$position else NULL),use.names=FALSE)
  saved_values<-unlist(lapply(saved,function(m)vapply(m$value_columns,`[[`,numeric(1),"position")),use.names=FALSE)
  unit_columns<-sort(unique(c(setdiff(hints$unit_columns,setdiff(saved_values,saved_unit_columns)),saved_unit_columns)))
  column_candidates<-unit_column_candidates(headers,unit_columns,table$declaration$fields)
  normal<-tolower(trimws(headers))
  context<-which(grepl("^(?:_?id|code|cod(?:[ _].*)?|replica|replicate|stazione|station|laguna|lagoon|type|measurementtype|organismquantitytype|date(?:[ _].*)?|data[ _].*|latitude|longitude|lat|lon|easting|northing|x|y|gauss[ _]boaga.*)$",normal,perl=TRUE))-1L
  canonical<-gsub("[^[:alnum:]]","",tolower(gsub("\\([^()]*\\)|\\[[^][]*\\]","",headers)))
  context<-unique(c(context,which(grepl("(?:[_[:space:]]id|[[:lower:][:digit:]]ID|[[:lower:][:digit:]]Id)$",headers,perl=TRUE))-1L))
  context<-unique(c(context,which(canonical%in%c("stationid","stationcode","sampleid","samplecode","recordid","eventid","eventdate","occurrenceid","organismid","measurementid","locationid","decimallatitude","decimallongitude","latitudedecimal","longitudedecimal"))-1L,
    unlist(lapply(saved,function(m)m$scope$type_position),use.names=FALSE)))
  dates<-Filter(function(m)identical(m$table$table_id,table$table_id),config$validation_spec$date_mappings)
  context<-unique(c(context,unlist(lapply(dates,function(m)vapply(m$columns,`[[`,numeric(1),"position")),use.names=FALSE),
    unlist(lapply(geographic_groups(config,table$table_id),function(g)vapply(g$columns,`[[`,numeric(1),"position")),use.names=FALSE),
    unlist(lapply(Filter(function(m)identical(m$table$table_id,table$table_id),category_mappings(config)),function(m)m$column$position),use.names=FALSE)))
  all_rows<-lapply(seq_along(headers)-1L,function(position){
    originals<-Filter(function(m)position%in%vapply(m$value_columns,`[[`,numeric(1),"position"),saved)
    expressions<-unit_header_expressions(headers[[position+1L]])
    # A final short token can follow descriptive parentheses, as in depth (...)(m).
    final<-if(length(expressions))utils::tail(expressions,1) else NULL
    header_unit<-if(!is.null(final)&&nchar(final)<=24L)final else NULL
    ambiguous_header<-length(expressions)>1L&&any(nchar(utils::head(expressions,-1))<=24L)
    candidates<-setdiff(column_candidates[[position+1L]],position)
    ambiguous<-ambiguous_header||(!is.null(header_unit)&&length(candidates)>0L)||length(candidates)>1L
    source<-if(length(originals))unit_vocabulary_source(originals[[1]]) else if(ambiguous)list(kind=NULL) else
      if(!is.null(header_unit))list(kind="header",expression=header_unit) else
        if(length(candidates)==1L&&!position%in%unit_columns)list(kind="column",position=candidates[[1]]) else list(kind="unknown",reference="")
    numeric_values<-unit_numeric_measurement(table$data[[position+1L]])
    populated<-length(unit_measurement_values(table$data[[position+1L]]))>0L
    selected<-length(originals)>0L||(!position%in%unit_columns&&!position%in%context&&populated&&(!is.null(header_unit)||numeric_values))
    list(position=position,header=headers[[position+1L]],detected=header_unit,source=source,saved=originals,selected=selected)
  })
  names(all_rows)<-as.character(seq_along(headers)-1L)
  rows<-Filter(function(r)r$selected,all_rows)
  expressions<-stats::setNames(lapply(unit_columns,function(p){
    values<-table$data[[p+1L]];keys<-unique(values)
    data.frame(expression=keys,rows=vapply(keys,function(k)sum(values==k),numeric(1)),stringsAsFactors=FALSE)
  }),as.character(unit_columns))
  list(table_id=table$table_id,rows=unname(rows),all_rows=all_rows,positions=unname(vapply(rows,`[[`,numeric(1),"position")),
    unit_columns=unit_columns,unit_expressions=expressions,context_positions=context,stale_saved=stale)
}

unit_overview_mappings <- function(table,plan,positions,edits=list(),actor_id,metadata_sources=list(),acknowledge_stale=FALSE){
  if(length(plan$stale_saved)&&!isTRUE(acknowledge_stale))stop("Saved unit associations are outdated; review and explicitly reset them before running checks")
  if(!length(positions))return(list())
  unit_positions(positions,table)
  result<-list();keys<-character();origins<-list()
  for(position in positions){
    r<-plan$all_rows[[as.character(position)]];if(is.null(r))stop("Measurement column changed; reload unit information")
    source<-edits[[as.character(position)]];if(is.null(source))source<-r$source
    if(is.null(source$kind)||!nzchar(source$kind))stop("Choose the unit source for ",r$header)
    if(source$kind=="column"&&is.null(source$position))stop("Choose a unit column for ",r$header)
    original<-r$saved
    sources<-if(length(original))lapply(original,unit_vocabulary_source) else list(source)
    sources[[1]]<-source
    for(i in seq_along(sources)){
      old<-if(length(original))original[[i]] else NULL
      unchanged<-!is.null(old)&&contract_equal(unit_vocabulary_source(old),sources[[i]])
      if(unchanged){
        # Retain identity, scope, evidence and linked-source bindings. The save
        # service checks these bindings before it may rebind any source.
        m<-old;m$value_columns<-Filter(function(ref)ref$position==position,old$value_columns)
        if(!identical(m$confirmation$state,"confirmed")){
          m$confirmation<-list(state="confirmed",actor_id=actor_id,evidence="Outdated association reviewed against current source through Run checks")
          m$base_config_id<-NULL
        }
        key<-paste0("saved:",old$mapping_id)
      }else{
        m<-new_unit_source_mapping(table,position,sources[[i]],scope=if(is.null(old))list() else old$scope,
          confirmation=list(state="confirmed",actor_id=actor_id,evidence="Association reviewed in the group overview through Run checks"))
        if(!is.null(old)&&!is.null(old$setup_layout))m$setup_layout<-old$setup_layout
        key<-paste0("new:",if(!is.null(old))old$mapping_id else "",hash_text(json_text(list(source=m$source,scope=m$scope))))
      }
      result[[length(result)+1L]]<-m;keys<-c(keys,key);origins[[length(result)]]<-list(old=old,unchanged=unchanged)
    }
  }
  unit_pairing_validate_roles(lapply(result,function(m)list(table_id=table$table_id,
    positions=lapply(m$value_columns,`[[`,"position"),source=m$source,scope=m$scope)))
  lapply(unique(keys),function(key){
    indices<-which(keys==key);group<-result[indices];m<-group[[1]];origin<-origins[[indices[[1]]]]
    values<-unlist(lapply(group,`[[`,"value_columns"),recursive=FALSE)
    if(isTRUE(origin$unchanged)){
      positions<-vapply(values,`[[`,numeric(1),"position")
      m$value_columns<-Filter(function(ref)ref$position%in%positions,origin$old$value_columns)
      if(!contract_equal(m$value_columns,origin$old$value_columns)){
        m$vocabulary_review<-project_unit_custom_annotations(table,origin$old,m,metadata_sources)
      }
    }else{
      m$value_columns<-values
      m$mapping_id<-paste0("unit-overview-",substr(hash_text(json_text(list(table$table_id,m$value_columns,m$source,m$scope))),1,20))
    }
    m
  })
}

unit_overview_draft_metadata <- function(repo,cfg,draft,actor_id){
  if(is.null(draft))return(cfg$metadata)
  if(!identical(draft$config_id,cfg$config_id)||!identical(draft$config_hash,cfg$context_hash))stop("Unit overview context changed; load it again")
  validate_cached_information(repo,draft$preparation,cfg$version_id,cfg$config_id,draft$workspace_revision)
  unit_information_metadata(repo,cfg,draft$mappings,actor_id,replace_table_ids=draft$replace_table_ids)
}
