# Derived resources keep the same parser and decoded field values. Enclosure and
# record terminators may be reserialized; original source bytes are never edited.
cleaning_table_bytes <- function(table, data) {
  parser <- table$parser
  quote <- parser$quote
  field <- function(values) {
    if(anyNA(values))stop("Lexical source contains unexpected missing values")
    if(nzchar(quote))paste0(quote,gsub(quote,paste0(quote,quote),values,fixed=TRUE),quote)
    else {
      if(any(grepl(parser$delimiter,values,fixed=TRUE))||any(grepl("[\r\n]",values)))
        stop("Values cannot be represented with the confirmed unquoted parser")
      values
    }
  }
  columns <- lapply(data,field)
  records <- if(nrow(data))do.call(paste,c(columns,sep=parser$delimiter)) else character()
  if(isTRUE(table$header_present))records <- c(paste(field(names(data)),collapse=parser$delimiter),records)
  separator <- if(is.null(table$record_separator))"\n" else table$record_separator
  text <- paste0(paste(records,collapse=separator),separator)
  bytes <- suppressWarnings(iconv(list(charToRaw(enc2utf8(text))),from="UTF-8",to=parser$encoding,sub=NA,toRaw=TRUE)[[1]])
  if(is.null(bytes))stop("Cleaned values cannot be represented in the source encoding")
  check <- read_full_table(bytes,table$schema$version_id,table$resource_id,table$member,parser,
    list(max_table_bytes=200*1024^2,max_rows=1000000L,max_cells=5000000L),function()FALSE,
    header=table$header_present,record_separator=table$record_separator)
  if(check$status!="complete"||!identical(check$data,data))stop("Cleaned output failed exact decoded-value verification")
  bytes
}

# Remap structural identities and source hashes throughout the frozen payload.
# Header/value strings are not rewritten. Existing approval provenance is kept,
# with the derivation recorded separately in the new version's audit manifest.
cleaning_remap_configuration <- function(configuration,old_resources,new_resources,new_version) {
  ids <- stats::setNames(new_resources$resource_id,old_resources$resource_id)
  hashes <- stats::setNames(new_resources$sha256,old_resources$sha256)
  old_version <- configuration$version_id
  remap_text <- function(text) {
    if(startsWith(text,"descriptor-date:"))return(paste0("descriptor-date:",remap_text(substring(text,17L))))
    if(identical(text,old_version))return(new_version)
    for(id in names(ids))if(identical(text,id)||startsWith(text,paste0(id,":")))
      return(paste0(ids[[id]],substring(text,nchar(id)+1L)))
    text
  }
  walk <- function(x,key="") {
    if(is.list(x)) {
      result <- lapply(seq_along(x),function(i)walk(x[[i]],if(is.null(names(x)))key else names(x)[i]))
      if(!is.null(names(x)))names(result)<-vapply(names(x),remap_text,character(1))
      return(result)
    }
    if(is.character(x)) {
      if(key%in%c("headers","original_header","original_value","cleaned_value","evidence","comment"))return(x)
      if(key%in%c("source_sha256","resource_sha256")&&length(x)==1L&&x%in%names(hashes))return(unname(hashes[[x]]))
      return(vapply(x,remap_text,character(1),USE.NAMES=FALSE))
    }
    x
  }
  payload <- configuration[setdiff(names(configuration),c("config_id","version_id","revision","parent_config_id","context_hash","actor_id","created_at"))]
  result <- walk(payload)
  if(!is.null(result$validation_spec))validate_validation_spec(result$validation_spec,new_version,new_resources$resource_id)
  result
}

# Safe bounded reconstruction retains descriptor/EML and non-table members as
# identical uncompressed bytes. Member names are checked before any file write.
cleaning_archive <- function(path,replacements,destination,workdir) {
  if(!requireNamespace("zip",quietly=TRUE))stop("The zip package is required to clean archive tables")
  entries <- utils::unzip(path,list=TRUE)
  check_archive_entries(entries)
  dir.create(workdir,recursive=TRUE,showWarnings=FALSE)
  total <- 0
  files <- entries$Name[!grepl("/$",entries$Name)]
  for(member in files) {
    bytes <- if(member%in%names(replacements))replacements[[member]] else read_member(path,member,200*1024^2)
    total <- total+length(bytes)
    if(total>200*1024^2)stop("Cleaned archive exceeds expanded byte quota")
    target <- file.path(workdir,member)
    dir.create(dirname(target),recursive=TRUE,showWarnings=FALSE)
    writeBin(bytes,target)
  }
  zip::zipr(destination,files=files,root=workdir,mode="mirror",include_directories=TRUE)
  check_archive_entries(utils::unzip(destination,list=TRUE))
  for(member in files) {
    expected <- if(member%in%names(replacements))replacements[[member]] else read_member(path,member,200*1024^2)
    if(!identical(read_member(destination,member,200*1024^2),expected))stop("Archive output verification failed")
  }
  invisible(destination)
}

cleaning_history <- function(repo,version_id) {
  dataset <- get_input(repo,version_id)$version$dataset_id
  rows <- DBI::dbGetQuery(repo$con,"SELECT version_id, parent_version_id, metadata_json, created_at FROM dataset_versions WHERE dataset_id=? ORDER BY rowid",params=list(dataset))
  result <- data.frame(version_id=character(),parent_version_id=character(),round=integer(),changes=integer(),actor=character(),created_at=character())
  for(i in seq_len(nrow(rows))) {
    audit <- decode_json(rows$metadata_json[i])$cleaning
    if(!is.null(audit))result<-rbind(result,data.frame(version_id=rows$version_id[i],parent_version_id=rows$parent_version_id[i],
      round=audit$round,changes=audit$change_count,actor=audit$actor_id,created_at=rows$created_at[i]))
  }
  result
}
