# Explicit positional roles. These helpers read evidence; they never match QUDT.
unit_pairing_defaults <- function(table,saved=list()){
  saved<-Filter(function(m)unit_mapping_matches(table,m),saved)
  if(!length(saved))return(list(layout="wide",values=numeric(),type_position=NULL,types=character(),mixed=FALSE))
  layout_of<-function(m)if(!is.null(m$setup_layout))m$setup_layout else if(!is.null(m$scope$type_position))"long" else "wide"
  first<-saved[[1]];layout<-layout_of(first)
  first_position<-first$value_columns[[1]]$position
  cohort<-Filter(function(m)identical(layout_of(m),layout)&&identical(as.numeric(m$scope$type_position),as.numeric(first$scope$type_position))&&
    (layout=="wide"||first_position%in%vapply(m$value_columns,`[[`,numeric(1),"position")),saved)
  mixed<-length(cohort)!=length(saved)
  saved<-cohort
  positions<-unique(unlist(lapply(saved,function(m)vapply(m$value_columns,`[[`,numeric(1),"position")),use.names=FALSE))
  types<-unique(unlist(lapply(saved,function(m)m$scope$type_position),use.names=FALSE))
  if(layout=="long")positions<-first_position
  list(layout=layout,values=positions,type_position=if(layout=="long"&&length(types)==1L)types else NULL,
    types=unique(unlist(lapply(saved,function(m)m$scope$type_value),use.names=FALSE)),mixed=mixed)
}

unit_pairing_source <- function(table,position,kind=NULL,unit_position=NULL,saved=list(),hints=NULL){
  candidates<-Filter(function(m)unit_mapping_matches(table,m)&&position%in%vapply(m$value_columns,`[[`,numeric(1),"position"),saved)
  if(is.null(hints))hints<-suggest_unit_sources(table)
  head<-Filter(function(h)h$position==position,hints$headers)
  if(is.null(kind)||kind=="keep"){
    if(length(candidates))return(unit_vocabulary_source(candidates[[1]]))
    kind<-if(length(head))"header" else if(length(hints$unit_columns)==1L&&hints$unit_columns!=position)"column" else
      if(length(hints$metadata)==1L)"metadata" else "unknown"
  }
  contract_enum(kind,unname(unit_source_kinds()),"pairing unit source")
  same<-Filter(function(m)identical(m$source$kind,kind),candidates)
  source<-if(length(same))unit_vocabulary_source(same[[1]]) else switch(kind,
    header=list(kind=kind,expression=if(length(head))head[[1]]$expression else ""),
    column=list(kind=kind,position=if(length(hints$unit_columns)==1L&&hints$unit_columns!=position)hints$unit_columns[[1]] else NULL),
    metadata=if(length(hints$metadata)==1L)list(kind=kind,expression=hints$metadata[[1]]$expression,reference=hints$metadata[[1]]$reference) else list(kind=kind,expression="",reference=""),
    manual=list(kind=kind,expression="",reference=""),dimensionless=list(kind=kind,reference=""),
    unknown=list(kind=kind,reference=""),list(kind=kind))
  if(kind=="column"&&!is.null(unit_position))source$position<-unit_position
  source
}

unit_pairing_plan <- function(table,layout,values,type_position=NULL,types=NULL,pairs=list(),saved=list(),metadata_sources=list()){
  contract_enum(layout,c("wide","long"),"dataset layout")
  if(layout=="long"&&length(values)!=1L)stop("Choose exactly one value column for a long dataset")
  unit_positions(values,table)
  if(layout=="wide")type_position<-NULL
  if(!is.null(type_position)){
    column_contract(table$schema,type_position)
    if(type_position%in%values)stop("Value and measurement-type roles must be distinct")
  }
  if(!is.null(type_position)){
    available<-unique(table$data[[type_position+1L]])
    if(!length(types))types<-available
    if(anyNA(types)||any(!types%in%available)||anyDuplicated(types))stop("Select measurement types from this table")
    groups<-lapply(types,function(v)list(scope=list(type_position=type_position,type_value=v),
      suffix=paste0("-type-",type_position,"-",substr(hash_text(v),1,10)),label=if(nzchar(v))v else "(blank measurement type)"))
  }else groups<-list(list(scope=list(),suffix="",label=NULL))
  if(!length(groups))stop("No measurement types are available; select no type column to review an empty value field")
  if(length(values)*length(groups)>200L)stop("Select at most 200 measurement fields/groups per review")
  measurements<-list();preview<-list()
  hints<-suggest_unit_sources(table)
  for(position in values)for(group in groups){
    pair<-Filter(function(p)identical(as.numeric(p$position),as.numeric(position)),pairs)
    if(length(pair)>1L)stop("Select one pairing per value column")
    pair<-if(length(pair))pair[[1]] else list(position=position,kind="keep")
    matching<-Filter(function(m)position%in%vapply(m$value_columns,`[[`,numeric(1),"position")&&unit_pairing_same_group(m$scope,group$scope),saved)
    if(identical(pair$kind,"column")&&is.null(pair$unit_position))stop("Select the unit column for each column-based pairing")
    source<-unit_pairing_source(table,position,pair$kind,pair$unit_position,matching,hints)
    if(source$kind=="column"){
      if(is.null(source$position))stop("Select the unit column for each column-based pairing")
      column_contract(table$schema,source$position)
      if(source$position%in%values)stop("An assigned unit column cannot also be a measurement value column")
      if(!is.null(type_position)&&source$position==type_position)stop("Unit and measurement-type roles must be distinct")
    }
    id<-paste0(table$table_id,"-",position,group$suffix)
    label<-if(is.null(group$label))table$schema$headers[[position+1L]] else paste(group$label,"\u00b7",table$schema$headers[[position+1L]])
    measurements[[length(measurements)+1L]]<-list(id=id,position=position,scope=group$scope,label=label,
      source=source,preserve=is.null(pair$kind)||pair$kind=="keep",layout=layout)
    # Preview is bounded independently of full-table QUDT execution.
    if(length(preview)<100L){
      preview_scope<-if(length(matching))matching[[1]]$scope else group$scope
      mapping<-new_unit_source_mapping(table,position,source,preview_scope)
      rows<-utils::head(unit_scope_rows(table,mapping),min(5L,100L-length(preview)))
      for(row in rows){
        fact<-tryCatch(unit_source_at(table,row,position,mapping,c(list(table),Filter(function(t)!identical(t$table_id,table$table_id),metadata_sources))),
          error=function(e)list(unit_expression="",status=conditionMessage(e)))
        preview[[length(preview)+1L]]<-data.frame(Measurement=label,`Value column`=position+1L,
          `Data row`=row,`Original value`=table$data[[position+1L]][[row]],
          `Original unit`=fact$unit_expression,`Unit source`=source$kind,Status=fact$status,
          check.names=FALSE,stringsAsFactors=FALSE)
      }
    }
  }
  list(layout=layout,values=values,type_position=type_position,measurements=measurements,
    preview=if(length(preview))do.call(rbind,preview) else data.frame(Information="No applicable data rows"))
}

unit_pairing_identity <- function(spec)hash_text(json_text(list(source=spec$source,scope=spec$scope,position=spec$position)))

unit_pairing_same_group <- function(a,b)identical(as.numeric(a$type_position),as.numeric(b$type_position))&&identical(a$type_value,b$type_value)

unit_pairing_validate_roles <- function(roles){
  for(table in unique(vapply(roles,`[[`,character(1),"table_id"))){
    current<-Filter(function(r)identical(r$table_id,table),roles)
    values<-unique(unlist(lapply(current,`[[`,"positions"),use.names=FALSE))
    units<-unique(unlist(lapply(current,function(r)if(identical(r$source$kind,"column"))r$source$position else NULL),use.names=FALSE))
    types<-unique(unlist(lapply(current,function(r)r$scope$type_position),use.names=FALSE))
    if(length(intersect(values,units)))stop("An assigned unit column cannot also be a measurement value field. Edit the pairings to assign distinct roles.")
    if(length(intersect(values,types))||length(intersect(units,types)))stop("Value, unit and measurement-type columns must have distinct roles")
  }
  invisible(TRUE)
}
