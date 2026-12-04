# Strict in-memory decoding. Never substitute undecodable bytes or trim a genuine
# error. Only verified incomplete Unicode suffixes at a sample boundary may wait.
parser_explicit_fields <- function(config,rid,settings,previous=NULL) {
  saved<-config$parsers[[rid]]
  confirmed<-any(vapply(clarification_receipts(config),function(r)
    identical(r$type,"parser")&&identical(r$resource_id,rid)&&isTRUE(r$approved)&&
      contract_equal(r$applied_value,saved),logical(1)))
  if(confirmed)return(names(saved))
  base<-if(is.null(previous))saved else previous$parser
  changed<-names(settings)[!vapply(names(settings),function(k)identical(settings[[k]],base[[k]]),logical(1))]
  unique(c(if(is.null(previous))character() else unlist(previous$manual_fields,use.names=FALSE),changed))
}

decode_detection_sample <- function(bytes, encoding, truncated) {
  for(tail in seq.int(0L,if(truncated)3L else 0L)) {
    if(tail&&!is_incomplete_unicode_tail(bytes,tail,encoding))next
    candidate<-if(tail)utils::head(bytes,-tail) else bytes
    decoded<-suppressWarnings(iconv(list(candidate),from=encoding,to="UTF-8",sub=NA,toRaw=TRUE)[[1]])
    if(!is.null(decoded)&&!any(decoded==as.raw(0))&&validUTF8(rawToChar(decoded)))
      return(list(bytes=decoded,trimmed=tail))
  }
  NULL
}

detect_sample_encoding <- function(bytes,truncated,manual=NULL) {
  prefix<-function(x)length(bytes)>=length(x)&&identical(bytes[seq_along(x)],as.raw(x))
  if(prefix(c(255,254,0,0))||prefix(c(0,0,254,255)))return(list(decoded=NULL,
    evidence=list(status="unsupported",method="bom",value=if(prefix(c(255,254,0,0)))"UTF-32LE" else "UTF-32BE"),
    message="UTF-32 BOM detected; this encoding is not supported."))
  bom<-if(prefix(c(255,254)))"UTF-16LE" else if(prefix(c(254,255)))"UTF-16BE" else if(prefix(c(239,187,191)))"UTF-8" else NULL
  if(!is.null(manual)) {
    decoded<-if(!is.null(bom)&&manual!=bom)NULL else decode_detection_sample(bytes,manual,truncated)
    alternatives<-if(is.null(decoded))detect_sample_encoding(bytes,truncated)$evidence else NULL
    return(list(decoded=decoded,evidence=list(status=if(is.null(decoded))"incompatible" else "manual",
      method="explicit_setting",value=manual,candidates=alternatives$candidates,
      candidate_status=alternatives$status),message=if(is.null(decoded))
        paste("Selected encoding",manual,"cannot decode this sample. Choose a compatible encoding and detect again.") else
        paste("Using manually selected encoding",manual,"for sample analysis.")))
  }
  encoding<-if(is.null(bom))"UTF-8" else bom
  decoded<-decode_detection_sample(bytes,encoding,truncated)
  if(!is.null(decoded))return(list(decoded=decoded,evidence=list(status="detected",
    method=if(is.null(bom))"valid_utf8" else "bom",value=encoding,trimmed_tail_bytes=decoded$trimmed),
    message="Encoding identified from the bounded sample."))
  if(!is.null(bom))return(list(decoded=NULL,evidence=list(status="identified_but_invalid",method="bom",value=bom),
    message="A BOM identifies the encoding, but the bounded sample does not decode cleanly."))
  candidates<-lapply(c("windows-1252","latin1"),function(e)decode_detection_sample(bytes,e,truncated))
  names(candidates)<-c("windows-1252","latin1")
  candidates<-Filter(Negate(is.null),candidates)
  if(!length(candidates))return(list(decoded=NULL,evidence=list(status="unresolved",method="none",candidates=list()),
    message="The sample cannot be decoded as supported text; review encoding and possible NUL bytes."))
  same<-all(vapply(candidates,function(c)identical(c$bytes,candidates[[1]]$bytes),logical(1)))
  list(decoded=if(same)candidates[[1]] else NULL,evidence=list(status=if(same)"compatible" else "ambiguous",
    method="legacy_candidates",candidates=as.list(names(candidates)),identical_decoding=same),
    message=if(same)paste("Compatible encodings:",paste(names(candidates),collapse=", "),
      "produce identical sample text. Select an encoding explicitly; it has not been applied.") else
      "Legacy encoding candidates produce different text. Select the intended encoding before separator analysis.")
}

# Representation evidence only. Integers and labels supply no decimal convention;
# grouped/thousands-ambiguous strings never manufacture a confident suggestion.
detect_decimal_evidence <- function(records) {
  counts<-list(dot=0L,comma=0L,ambiguous=0L,integer=0L,text=0L,blank=0L)
  examples<-list(dot=list(),comma=list(),ambiguous=list())
  for(row in seq_along(records))for(column in seq_along(records[[row]])) {
    original<-records[[row]][[column]]
    value<-gsub("^[\\h\\v]+|[\\h\\v]+$","",original,perl=TRUE)
    numeric<-function(mark)grepl(paste0("^[+-]?(?:[0-9]+(?:",mark,"[0-9]*)?|",mark,"[0-9]+)(?:[eE][+-]?[0-9]+)?$"),value,perl=TRUE)
    group<-if(!nzchar(value))"blank" else if(grepl("^[+-]?[0-9]+(?:[eE][+-]?[0-9]+)?$",value,perl=TRUE))"integer" else
      if(grepl("^[+-]?[1-9][0-9]{0,2}(?:,[0-9]{3})+$|^[+-]?[1-9][0-9]{0,2}(?:\\.[0-9]{3})+$",value,perl=TRUE)||
        (grepl("^[+-]?[0-9.,]+$",value)&&grepl(",",value,fixed=TRUE)&&grepl(".",value,fixed=TRUE)))"ambiguous" else
      if(numeric("\\.")&&grepl(".",value,fixed=TRUE))"dot" else
      if(numeric(",")&&grepl(",",value,fixed=TRUE))"comma" else "text"
    counts[[group]]<-counts[[group]]+1L
    if(group%in%names(examples)&&length(examples[[group]])<3L)examples[[group]][[length(examples[[group]])+1L]]<-
      list(row_number=row,column_position=column-1L,original_value=original)
  }
  status<-if(counts$dot>0L&&counts$comma>0L)"mixed" else if(counts$ambiguous>0L)"ambiguous" else
    if(counts$dot+counts$comma>0L)"detected" else "unresolved"
  list(status=status,value=if(status=="detected")if(counts$dot>0L)"." else "," else NULL,
    counts=counts,examples=examples,scope="sample_only")
}
