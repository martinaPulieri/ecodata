# boundary-controls-1.0 is a removal allowlist, not Unicode normalisation.
# Selecting a correction confirms descriptive-text use; mapped/key/type vetoes
# still apply. Context-dependent characters veto the whole cell.
cleaning_control_value<-function(value) {
  blocked<-function(reason)list(cleaned_value=NULL,removed_positions=integer(),removed_codepoints=character(),reason=reason)
  if(!is.character(value)||length(value)!=1L||is.na(value)||!nzchar(value))return(blocked("Missing or empty value; unchanged."))
  if(!validUTF8(enc2utf8(value)))return(blocked("Invalid decoding; check the original file and encoding."))
  chars<-intToUtf8(utf8ToInt(enc2utf8(value)),multiple=TRUE)
  points<-utf8ToInt(enc2utf8(value));allowed<-points%in%c(7L,127L)
  contextual<-grepl("[\\p{Cc}\\p{Cf}]",chars,perl=TRUE)&!allowed
  if(any(points==65533L))return(blocked("Possible decoding loss (U+FFFD); check the original file/encoding. No text is reconstructed."))
  if(any(contextual))return(blocked("Context-dependent control or format character; preserve the entire cell, including tabs, line breaks and joiners."))
  if(!any(allowed))return(blocked("No boundary BEL or DEL correction; unchanged."))
  content<-which(!allowed)
  if(!length(content))return(blocked("Removal would leave an empty value; unchanged."))
  first<-min(content);last<-max(content)
  if(any(allowed[seq.int(first,last)]))return(blocked("Internal BEL or DEL could join or alter text; unchanged."))
  keep<-seq.int(first,last);cleaned<-paste0(chars[keep],collapse="")
  if(grepl("\\A[\\h\\v]*\\z",cleaned,perl=TRUE))return(blocked("Removal would leave a blank value; unchanged."))
  # This probe only vetoes non-descriptive representations. Its whitespace is
  # never used as replacement text; the exact cleaned string above is retained.
  probe<-gsub("\\A[\\h\\v]+|[\\h\\v]+\\z","",cleaned,perl=TRUE)
  if(grepl("\\A[+-]?(?:[0-9]+(?:[.,][0-9]*)?|[.,][0-9]+)(?:[eE][+-]?[0-9]+)?\\z",probe,perl=TRUE)||
    grepl("\\A(?:[0-9]{4}[-/.][0-9Ww].*|[0-9]{1,2}[-/.][0-9]{1,4}(?:[-/.].*)?|[0-9]{1,2}:[0-9]{2}(?::[0-9]{2}(?:[.,][0-9]+)?)?(?:Z|[+-][0-9]{2}:[0-9]{2})?)\\z",probe,perl=TRUE))
    return(blocked("Numeric or date/time representation; descriptive-text cleaning is not applicable."))
  removed<-which(allowed)
  list(cleaned_value=cleaned,removed_positions=removed,removed_codepoints=sprintf("U+%04X",points[removed]),
    reason="Remove only boundary BEL / DEL characters from selected descriptive text; all other characters remain exact.")
}

cleaning_control_findings<-function(repo,validation_id) {
  get_validation_run(repo,validation_id)
  saved<-DBI::dbGetQuery(repo$con,paste("SELECT finding_id,record_json FROM validation_findings WHERE operation_id=?",
    "AND family='structure' AND rule_id IN ('STR-05','STR-06','STR-07') ORDER BY finding_id"),params=list(validation_id))
  result<-data.frame(finding_id=character(),table_id=character(),resource_id=character(),row_number=integer(),
    column_position=integer(),original_header=character(),original_value=character(),target_kind=character(),stringsAsFactors=FALSE)
  result$source_finding_ids<-I(list())
  groups<-list()
  for(i in seq_len(nrow(saved))) {
    r<-decode_json(saved$record_json[i]);h<-r$record_hash;r$record_hash<-NULL
    if(!identical(h,hash_text(json_text(r))))stop("Saved character finding integrity failed")
    if(!r$target$kind%in%c("cell","header"))next
    row<-if(is.null(r$target$row_number))NA_integer_ else as.integer(r$target$row_number)
    key<-paste(r$table_id,r$target$kind,row,r$target$column_position,sep="|")
    if(!is.null(groups[[key]])) {
      if(!identical(groups[[key]]$original_value,r$original_values[[1]]))stop("Saved character findings disagree on the original cell")
      groups[[key]]$source_finding_ids[[1]]<-c(groups[[key]]$source_finding_ids[[1]],saved$finding_id[i]);next
    }
    x<-data.frame(finding_id=saved$finding_id[i],table_id=r$table_id,resource_id=r$resource_id,row_number=row,
      column_position=as.integer(r$target$column_position),original_header=r$column$original_header,
      original_value=r$original_values[[1]],target_kind=r$target$kind,stringsAsFactors=FALSE)
    x$source_finding_ids<-I(list(saved$finding_id[i]));groups[[key]]<-x
  }
  if(length(groups))result<-do.call(rbind,unname(groups))
  result[order(result$table_id,result$row_number,result$column_position,na.last=FALSE),,drop=FALSE]
}

cleaning_control_preview<-function(preparation,table_id,validation_id,findings,finding_ids=NULL) {
  tables<-Filter(function(t)identical(t$table_id,table_id),preparation$tables)
  if(length(tables)!=1L||!identical(tables[[1]]$status,"complete")||isTRUE(tables[[1]]$settings_pending))stop("Select a complete table with confirmed reading settings")
  table<-tables[[1]];rows<-findings[findings$table_id==table_id,,drop=FALSE]
  choices<-whitespace_columns(table,preparation$configuration)
  code_fields<-grepl("code$|^code$|identifier$|uuid$|guid$",tolower(gsub("[^a-zA-Z0-9]","",choices$header)))
  choices$reason[code_fields]<-"Protected identifier or reference"
  # Saved semantic roles outrank the descriptive-text assertion, even when a
  # malformed numeric value happens to look like ordinary text. Precompute row
  # masks once so scoped associations do not rescan all rows per finding.
  for(g in geographic_groups(preparation$configuration,table_id))if(identical(g$status,"confirmed")&&contract_equal(g$table,table$schema)) {
    geo_numeric<-vapply(g$columns[intersect(names(g$columns),c("latitude","longitude","x","y","uncertainty"))],`[[`,numeric(1),"position")
    geo_reference<-vapply(g$columns[intersect(names(g$columns),c("country_code","crs"))],`[[`,numeric(1),"position")
    choices$reason[choices$position%in%geo_numeric]<-"Confirmed numeric coordinate field"
    choices$reason[choices$position%in%geo_reference]<-"Protected geographic reference/code"
  }
  measurement_rows<-list();reference_rows<-list()
  for(m in unit_source_mappings(preparation$configuration))if(identical(m$confirmation$state,"confirmed")) {
    if(identical(m$source$kind,"lookup")&&identical(m$source$table_id,table_id))
      choices$reason[choices$position%in%m$source$key_position]<-"Protected unit dictionary reference/key"
    if(!identical(m$table$table_id,table_id)||!unit_mapping_matches(table,m))next
    scope_rows<-unit_scope_rows(table,m)
    for(position in vapply(m$value_columns,`[[`,numeric(1),"position")) {
      key<-as.character(position)
      if(is.null(measurement_rows[[key]]))measurement_rows[[key]]<-rep(FALSE,nrow(table$data))
      measurement_rows[[key]][scope_rows]<-TRUE
    }
    if(!is.null(m$scope$type_position))choices$reason[choices$position%in%m$scope$type_position]<-"Protected measurement-type reference"
    if(identical(m$source$kind,"lookup")&&!is.null(m$source$position)) {
      key<-as.character(m$source$position)
      if(is.null(reference_rows[[key]]))reference_rows[[key]]<-rep(FALSE,nrow(table$data))
      reference_rows[[key]][scope_rows]<-TRUE
    }
  }
  rows$cleaned_value<-rep(NA_character_,nrow(rows));rows$reason<-rep("",nrow(rows))
  rows$removed_positions<-I(rep(list(integer()),nrow(rows)));rows$removed_codepoints<-I(rep(list(character()),nrow(rows)))
  for(i in seq_len(nrow(rows))) {
    p<-rows$column_position[i];r<-rows$row_number[i];header<-rows$target_kind[i]=="header"
    if(p<0L||p>=ncol(table$data)||(!header&&(is.na(r)||r<1L||r>nrow(table$data))))stop("Saved character position is outside the source")
    current<-if(header)table$schema$headers[[p+1L]] else table$data[[p+1L]][r]
    if(!identical(current,rows$original_value[i]))stop("Source differs from saved character Results")
    a<-cleaning_control_value(current)
    if(header){a$cleaned_value<-NULL;a$reason<-"Header names are protected; no automatic renaming."} else
    if(!choices$reason[p+1L]%in%c("Single-line text","Multiline text excluded")) {
      a$cleaned_value<-NULL;a$reason<-paste(choices$reason[p+1L],"; unchanged.")
    } else if(isTRUE(reference_rows[[as.character(p)]][r])) {
      a$cleaned_value<-NULL;a$reason<-"Protected unit lookup reference; unchanged."
    } else if(isTRUE(measurement_rows[[as.character(p)]][r])) {
      a$cleaned_value<-NULL;a$reason<-"Confirmed measurement field; descriptive-text cleaning is not applicable."
    }
    rows$reason[i]<-a$reason
    if(!is.null(a$cleaned_value)) {
      rows$cleaned_value[i]<-a$cleaned_value;rows$removed_positions[[i]]<-a$removed_positions;rows$removed_codepoints[[i]]<-a$removed_codepoints
    }
  }
  blocked<-rows[is.na(rows$cleaned_value),,drop=FALSE];changes<-rows[!is.na(rows$cleaned_value),,drop=FALSE]
  changes$row_locator<-table$record_ids[changes$row_number]
  changes$status<-rep("Boundary control characters removed",nrow(changes))
  preview<-list(kind="controls",rule_version="boundary-controls-1.0",columns=sort(unique(as.integer(changes$column_position))),
    entries=changes,changes=changes,blocked=blocked,version_id=preparation$version_id,config_id=preparation$config_id,
    config_hash=preparation$config_hash,workspace_revision=preparation$workspace_revision,table_id=table_id,
    validation_id=validation_id,resources=preparation$resources,
    text_confirmation="Applying selected corrections confirms descriptive-text use for those exact cells; saved numeric and reference roles take priority.")
  cleaning_select_findings(preview,finding_ids)
}

prepare_control_cleaning<-function(repo,version_id,config_id,table_id,validation_id,expected_workspace_revision=NULL,finding_ids=NULL) {
  cleaning_validate_context(repo,version_id,config_id,validation_id,expected_workspace_revision)
  prep<-read_validation_tables(repo,version_id,config_id,expected_workspace_revision=expected_workspace_revision)
  cleaning_control_preview(prep,table_id,validation_id,cleaning_control_findings(repo,validation_id),finding_ids)
}

apply_control_cleaning<-function(repo,preview,actor_id,request_id,progress=function(stage)NULL) {
  if(!identical(preview$kind,"controls"))stop("A saved control-character cleaning preview is required")
  apply_whitespace_cleaning(repo,preview,actor_id,request_id,progress)
}

# All labels are escaped; directional format controls are represented as tokens
# so their display cannot reorder surrounding UI. This never changes the value.
cleaning_control_value_ui<-function(value,show_symbols=TRUE,removed_positions=integer()) {
  points<-utf8ToInt(enc2utf8(value));chars<-intToUtf8(points,multiple=TRUE)
  special<-grepl("[\\p{Cc}\\p{Cf}]",chars,perl=TRUE)|points==65533L
  labels<-c(`7`="BEL",`127`="DEL",`9`="TAB",`10`="LF",`13`="CR",`8203`="ZWSP",`65279`="FEFF",`65533`="REPLACEMENT")
  visible<-if(length(chars)>256L)c(seq_len(128L),seq.int(length(chars)-127L,length(chars))) else seq_along(chars)
  pieces<-character();run<-character()
  flush<-function(){if(length(run)){pieces<<-c(pieces,as.character(shiny::tags$span(paste0(run,collapse=""))));run<<-character()}}
  for(j in seq_along(visible)) {
    i<-visible[j]
    if(j==129L&&length(chars)>256L){flush();pieces<-c(pieces,as.character(shiny::tags$span(" [display shortened; original retained] ")))}
    text<-chars[i]
    token<-special[i]&&(isTRUE(show_symbols)||points[i]%in%c(1564L,8206L,8207L,8234L:8238L,8294L:8297L))
    if(token) {
      label<-unname(labels[as.character(points[i])]);if(is.na(label))label<-sprintf("U+%04X",points[i]);text<-paste0("[",label,"]")
    }
    if(token||i%in%removed_positions){flush();pieces<-c(pieces,as.character(if(i%in%removed_positions)shiny::tags$mark(text) else shiny::tags$span(text)))} else run<-c(run,text)
  }
  flush()
  shiny::HTML(paste0("<code>",paste0(pieces,collapse=""),"</code>"))
}

cleaning_control_positions_label<-function(value,positions=NULL) {
  points<-utf8ToInt(enc2utf8(value))
  if(is.null(positions))positions<-which(grepl("[\\p{Cc}\\p{Cf}]",intToUtf8(points,multiple=TRUE),perl=TRUE)|points==65533L)
  visible<-utils::head(positions,64L)
  paste0(paste(sprintf("U+%04X · position %d",points[visible],visible),collapse="; "),if(length(positions)>64L)"; further positions omitted from display" else "")
}
