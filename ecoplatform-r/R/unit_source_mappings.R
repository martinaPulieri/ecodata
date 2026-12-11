# Unit-source associations describe evidence, not unit validity or conversions.
unit_source_kinds <- function()c("Inside the header"="header","In another column"="column",
  "In metadata"="metadata","Inside each value"="value","As a dictionary code"="lookup",
  "User-supplied declaration"="manual","Unit unknown"="unknown","Explicitly dimensionless"="dimensionless")

unit_positions <- function(x,table,label="value columns") {
  x<-unlist(x,use.names=FALSE)
  if(!is.numeric(x)||!length(x)||anyNA(x)||anyDuplicated(x))stop("Select distinct ",label)
  lapply(x,function(p)column_contract(table$schema,p))
}

#' Describe the source and scope of a measurement's unit information
#' @param table Completely read table from read_validation_tables().
#' @param value_positions Zero-based value-column positions.
#' @param source Tagged source list; kind is header, column, metadata, value,
#'   lookup, manual, unknown or dimensionless. Expressions retain original text.
#' @param scope Optional rows (inclusive logical data-row range) and exact
#'   type_position/type_value condition. NULL applies to every data row.
#' @param evidence Supporting description of this association.
#' @param confirmation List with state (suggested/confirmed), actor_id, evidence.
#' @param mapping_id Optional stable ID for additional declarations.
#' @return JSON-compatible association with positional and reading provenance.
#' @export
new_unit_source_mapping <- function(table,value_positions,source,scope=NULL,evidence="Unit-source association",
  confirmation=list(state="suggested",actor_id="system",evidence="Unconfirmed proposal"),mapping_id=NULL) {
  if(is.null(table$schema)||!identical(table$status,"complete"))stop("Select a completely readable table")
  validate_table_contract(table$schema)
  refs<-unit_positions(value_positions,table)
  strict<-identical(confirmation$state,"confirmed")
  if(!is.list(source))stop("Unit source must be structured")
  kind<-contract_enum(source$kind,unname(unit_source_kinds()),"unit source")
  allowed<-c("kind","expression","position","reference","table_id","key_position","unit_position","row","binding","resource_id","resource_sha256","locator","excerpt")
  if(any(!names(source)%in%allowed)||anyDuplicated(names(source)))stop("Unknown unit source fields")
  if(kind%in%c("header","manual"))scalar_text(if(is.null(source$expression)&&!strict)"" else source$expression,"unit expression",empty=!strict)
  if(kind=="metadata"&&is.null(source$table_id))scalar_text(if(is.null(source$expression)&&!strict)"" else source$expression,"unit expression",empty=!strict)
  # Retain older saved notes, but do not require a supporting-note field.
  if(!is.null(source$reference))scalar_text(source$reference,"unit source reference",empty=TRUE)
  if(!is.null(source$resource_id)){
    scalar_text(source$resource_id,"metadata resource")
    scalar_text(if(is.null(source$locator)&&!strict)"" else source$locator,"metadata locator",empty=!strict)
    scalar_text(if(is.null(source$excerpt)&&!strict)"" else source$excerpt,"metadata excerpt",empty=!strict)
  }
  if(kind%in%c("column","lookup")&&(strict||!is.null(source$position)))column_contract(table$schema,source$position)
  if(kind=="column"&&!is.null(source$position)&&source$position%in%unlist(value_positions))stop("Unit and value columns must be distinct")
  if(strict&&kind=="header"&&!is.null(source$expression)&&nzchar(source$expression)&&any(!vapply(refs,function(r)grepl(source$expression,r$original_header,fixed=TRUE),logical(1))))
    stop("Unit expression is absent from the original header: ",paste(vapply(refs,`[[`,character(1),"original_header"),collapse="; "),
      ". Enter the literal header fragment; choose its QUDT interpretation separately.")
  if(kind=="lookup"){
    if(strict||!is.null(source$table_id))scalar_text(source$table_id,"dictionary table")
    if(strict||!is.null(source$key_position))contract_count(source$key_position,"dictionary key position")
    if(strict||!is.null(source$unit_position))contract_count(source$unit_position,"dictionary unit position")
    if(!is.null(source$key_position)&&!is.null(source$unit_position)&&source$key_position==source$unit_position)stop("Select distinct dictionary code and unit columns")
  }
  if(kind=="metadata"&&!is.null(source$table_id)){
    scalar_text(source$table_id,"metadata table")
    integer_bound(source$row,"metadata row",.Machine$integer.max)
    if(strict||!is.null(source$unit_position))contract_count(source$unit_position,"metadata unit position")
  }
  if(is.null(scope))scope<-list()
  if(!is.list(scope)||any(!names(scope)%in%c("rows","type_position","type_value")))stop("Invalid unit scope")
  if(!is.null(scope$rows)){
    rows<-unlist(scope$rows,use.names=FALSE)
    if(!is.numeric(rows)||length(rows)!=2L||anyNA(rows)||any(rows<1)||any(rows!=floor(rows))||rows[1]>rows[2])stop("Invalid unit row scope")
    scope$rows<-as.list(rows)
  }
  if(!is.null(scope$type_position)){
    column_contract(table$schema,scope$type_position);scalar_text(scope$type_value,"measurement type",empty=TRUE)
  }else if(!is.null(scope$type_value))stop("Select a measurement-type column")
  contract_enum(confirmation$state,c("suggested","confirmed","stale"),"unit confirmation state")
  scalar_text(confirmation$actor_id,"confirmation actor");scalar_text(confirmation$evidence,"confirmation evidence")
  scalar_text(evidence,"unit association evidence")
  if(is.null(mapping_id))mapping_id<-paste0("unit-",substr(hash_text(json_text(list(table=table$table_id,
    values=as.list(value_positions),scope=scope,kind=kind))),1,20))
  scalar_text(mapping_id,"unit mapping ID")
  contract_copy(list(contract_version="unit-source-mapping-1.0",mapping_id=mapping_id,table=table$schema,
    value_columns=refs,reading_hash=duplicate_reading_hash(table),source=source,scope=scope,
    evidence=evidence,confirmation=confirmation,proposal_version="unit-source-proposals-1.0"))
}

unit_source_complete <- function(source) {
  text<-function(key)!is.null(source[[key]])&&is.character(source[[key]])&&length(source[[key]])==1L&&nzchar(trimws(source[[key]]))
  present<-function(key)!is.null(source[[key]])
  switch(source$kind,header=text("expression"),manual=text("expression"),
    metadata=if(is.null(source$table_id))text("expression") else present("row")&&present("unit_position"),
    column=present("position"),lookup=present("position")&&text("table_id")&&present("key_position")&&present("unit_position"),
    dimensionless=TRUE,value=TRUE,unknown=TRUE,FALSE)
}

unit_mapping_matches <- function(table,mapping) {
  contract_equal(table$schema,mapping$table)&&identical(duplicate_reading_hash(table),mapping$reading_hash)
}

unit_source_mappings <- function(config,table_id=NULL) {
  mappings<-config$metadata$unit_information$mappings
  if(is.null(mappings))mappings<-list()
  if(is.null(table_id))mappings else Filter(function(m)identical(m$table$table_id,table_id),mappings)
}

unit_scope_rows <- function(table,mapping) {
  rows<-seq_len(nrow(table$data));scope<-mapping$scope
  if(!is.null(scope$rows))rows<-rows[rows>=scope$rows[[1]]&rows<=scope$rows[[2]]]
  if(!is.null(scope$type_position))rows<-rows[table$data[[scope$type_position+1]][rows]==scope$type_value]
  rows
}
