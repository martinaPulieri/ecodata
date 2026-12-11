# Syntactic evidence only. No semantic unit dictionary or case conversion.
unit_generic_column_aliases <- function()c("unit","units","measurementunit","unita","unitadimisura","unitofmeasurement","uom")

unit_column_names <- function(headers)gsub("[^[:alnum:]]","",tolower(gsub("\\([^()]*\\)|\\[[^][]*\\]","",headers)))

unit_named_column_positions <- function(headers){
  names<-unit_column_names(headers);measurements<-sub("values?$","",names)
  candidates<-which(grepl("units?$",names)&!names%in%unit_generic_column_aliases())
  candidates[vapply(candidates,function(i){root<-sub("units?$","",names[[i]])
    nzchar(root)&&any(measurements[-i]==root)},logical(1))]-1L
}

# Named unit columns belong to their matching measurement, not every number.
unit_column_candidates <- function(headers,positions,declared=list()){
  names<-unit_column_names(headers)
  unit_names<-names[positions+1L]
  declared_positions<-function(term)vapply(Filter(function(f)identical(f$state,"declared")&&grepl(paste0("/",term,"$"),f$term),declared),function(f)as.numeric(f$position),numeric(1))
  quantity<-unit_names=="organismquantitytype"|positions%in%declared_positions("organismQuantityType")
  generic<-(unit_names%in%unit_generic_column_aliases()|positions%in%declared_positions("measurementUnit"))&!quantity
  targeted<-!generic&(grepl("units?$",unit_names)|quantity)
  roots<-sub("units?$","",unit_names)
  roots[quantity]<-"organismquantity"
  lapply(names,function(name){
    root<-sub("values?$","",name)
    related<-positions[targeted&roots==root&nzchar(root)]
    if(length(related))related else positions[generic]
  })
}

unit_measurement_values <- function(values){
  # Missing markers affect role inference only; original values stay literal.
  values<-values[!is.na(values)]
  values<-values[!toupper(trimws(values))%in%c("","NA","N/A","NAN","NULL")]
  values
}

unit_numeric_measurement <- function(values){
  sample<-utils::head(unit_measurement_values(values),50L)
  length(sample)>0L&&all(grepl("^\\s*[<>\u2264\u2265]?=?\\s*[+-]?(?:[0-9]+(?:[.,][0-9]+)?|[.,][0-9]+)(?:[eE][+-]?[0-9]+)?\\s*$",sample,perl=TRUE))
}

unit_header_expressions <- function(header) {
  matches<-regmatches(header,gregexpr("\\([^()]+\\)|\\[[^][]+\\]",header,perl=TRUE))[[1]]
  expressions<-if(length(matches))substring(matches,2,nchar(matches)-1L) else character()
  if(!length(expressions)&&grepl("_[[:alpha:]\u00b5\u03bc\u00b0%][[:alnum:]\u00b5\u03bc\u00b0%/^\u00b2\u00b3\u00b7.-]{0,15}$",header,perl=TRUE))
    expressions<-sub("^.*_","",header)
  unique(expressions[nzchar(trimws(expressions))])
}

unit_inline_parts <- function(text) {
  scalar_text(text,"original measurement",empty=TRUE)
  match<-regexec("^\\s*([<>\u2264\u2265]=?\\s*)?([+-]?(?:[0-9]+(?:[.,][0-9]+)?|[.,][0-9]+)(?:[eE][+-]?[0-9]+)?)\\s*(.*?)\\s*$",text,perl=TRUE)
  bits<-regmatches(text,match)[[1]]
  if(!length(bits))return(list(original=text,value_expression=text,qualifier="",unit_expression="",status=if(nzchar(trimws(text)))"ambiguous" else "missing"))
  expression<-bits[[4]]
  status<-if(!nzchar(expression))"missing" else if(!grepl("^[[:alpha:]\u00b5\u03bc\u00b0%]",expression,perl=TRUE)||grepl("\\b(or|and)\\b|[=<>\u2264\u2265;]",expression,perl=TRUE))"ambiguous" else "available"
  list(original=text,value_expression=paste0(bits[[2]],bits[[3]]),qualifier=trimws(bits[[2]]),unit_expression=expression,status=status)
}

#' Suggest candidate unit locations without confirming measurement roles
#' @param table Readable source table.
#' @param metadata_sources Optional already registered metadata tables.
#' @return Unconfirmed header, column, inline and descriptor evidence candidates.
#' @export
suggest_unit_sources <- function(table,metadata_sources=list()) {
  headers<-unlist(table$schema$headers,use.names=FALSE)
  normal<-gsub("[^[:alnum:]]","",tolower(headers))
  aliases<-c(unit_generic_column_aliases(),"organismquantitytype")
  positions<-sort(unique(c(which(normal%in%aliases)-1L,unit_named_column_positions(headers))))
  declared<-Filter(function(f)grepl("/(measurementUnit|organismQuantityType)$",f$term)&&identical(f$state,"declared"),table$declaration$fields)
  positions<-sort(unique(c(positions,vapply(declared,function(f)f$position,numeric(1)))))
  defaults<-Filter(function(f)grepl("/measurementUnit$",f$term)&&!is.null(f$default),table$declaration$fields)
  metadata<-lapply(defaults,function(f)list(expression=f$default,reference=paste(table$declaration$descriptor_member,
    "\u00b7 declared",f$term,"default \u00b7 descriptor SHA256",table$declaration$descriptor_sha256),source="descriptor",confirmed=FALSE))
  fragments<-list();inline<-list()
  for(i in seq_along(headers)){
    for(expression in unit_header_expressions(headers[[i]]))fragments[[length(fragments)+1L]]<-list(position=i-1L,
      original_header=headers[[i]],expression=expression,source="header",confirmed=FALSE)
    sample<-utils::head(table$data[[i]],50L)
    parts<-lapply(sample,unit_inline_parts)
    units<-unique(vapply(Filter(function(p)p$status=="available",parts),`[[`,character(1),"unit_expression"))
    if(length(units))inline[[length(inline)+1L]]<-list(position=i-1L,expressions=as.list(units),sampled_rows=length(sample))
  }
  list(headers=fragments,unit_columns=positions,inline=inline,metadata=metadata,metadata_tables=lapply(metadata_sources,`[[`,"schema"),
    confirmed=FALSE,version="unit-source-proposals-1.0",sample_limit=50L)
}
