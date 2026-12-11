# Offline vocabulary comparison; literal source text is never rewritten.
qudt_catalogue <- local({
  cached<-NULL
  function(){
    if(!is.null(cached))return(cached)
    root<-system.file("qudt",package="ecodata")
    manifest<-jsonlite::fromJSON(file.path(root,"manifest.json"))
    path<-file.path(root,"catalogue.json")
    if(!identical(digest::digest(file=path,algo="sha256"),manifest$catalogue_sha256))stop("QUDT catalogue integrity check failed")
    c<-jsonlite::fromJSON(path)
    if(nrow(c$units)!=manifest$units||nrow(c$terms)!=manifest$terms)stop("Incomplete QUDT catalogue")
    c$manifest<-manifest
    c$symbol_index<-split(c$terms$uri[c$terms$kind%in%c("symbol","alt_symbol")],c$terms$text[c$terms$kind%in%c("symbol","alt_symbol")])
    labels<-c$terms[c$terms$kind%in%c("label","alt_label"),,drop=FALSE]
    c$label_index<-split(labels$uri,tolower(labels$text))
    cached<<-c;c
  }
})

qudt_unit_rows <- function(uris,catalogue)catalogue$units[match(uris,catalogue$units$uri,nomatch=0L),,drop=FALSE]

search_qudt_units <- function(query,catalogue=qudt_catalogue(),limit=30L){
  query<-trimws(query)
  if(!nzchar(query))return(catalogue$units[FALSE,,drop=FALSE])
  terms<-catalogue$terms
  ids<-unique(c(catalogue$units$uri[grepl(tolower(query),tolower(catalogue$units$uri),fixed=TRUE)],
    terms$uri[grepl(tolower(query),tolower(terms$text),fixed=TRUE)]))
  qudt_unit_rows(utils::head(ids,limit),catalogue)
}

match_qudt_unit <- function(expression,catalogue=qudt_catalogue()){
  raw<-if(is.null(expression)||is.na(expression))"" else as.character(expression)
  result<-list(expression=raw,status="not_found",method="none",candidates=character(),suggestions=character(),deprecated=FALSE)
  if(!nzchar(trimws(raw))){result$status<-"missing";return(result)}
  id<-sub("^https://qudt.org/","http://qudt.org/",raw)
  id<-sub("^unit:","http://qudt.org/vocab/unit/",id)
  ids<-catalogue$units$uri[catalogue$units$uri==id];method<-"identifier"
  if(!length(ids)){
    ids<-if(!is.null(catalogue$symbol_index))catalogue$symbol_index[[raw]] else
      catalogue$terms$uri[catalogue$terms$text==raw&catalogue$terms$kind%in%c("symbol","alt_symbol")]
    method<-"exact symbol / documented alternative"
  }
  if(!length(ids)){
    # Labels are words; short symbols are never case-folded for recognition.
    labels<-catalogue$terms[catalogue$terms$kind%in%c("label","alt_label"),,drop=FALSE]
    ids<-labels$uri[labels$text==raw]
    if(!length(ids)&&nchar(raw)>2L)ids<-if(!is.null(catalogue$label_index))catalogue$label_index[[tolower(raw)]] else labels$uri[tolower(labels$text)==tolower(raw)]
    method<-"label / alternative label"
  }
  ids<-unique(ids)
  if(length(ids)){
    result$status<-if(length(ids)==1L)"listed" else "ambiguous"
    result$method<-method;result$candidates<-ids
    result$deprecated<-any(qudt_unit_rows(ids,catalogue)$deprecated)
    return(result)
  }
  terms<-catalogue$terms
  # Whitespace/case variants are suggestions, never automatic corrections.
  similar<-terms$uri[tolower(trimws(terms$text))==tolower(trimws(raw))]
  if(nchar(raw)>=4L&&nchar(raw)<=100L){
    pool<-terms[abs(nchar(terms$text)-nchar(raw))<=2L,,drop=FALSE]
    distances<-as.numeric(utils::adist(tolower(raw),tolower(pool$text)))
    threshold<-if(nchar(raw)>=9L)2L else 1L
    good<-which(distances<=threshold)
    if(length(good))similar<-c(similar,pool$uri[good[order(distances[good],pool$uri[good])]])
  }
  result$suggestions<-utils::head(unique(similar),8L);result
}
