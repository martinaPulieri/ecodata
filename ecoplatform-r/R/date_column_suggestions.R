# Clues nominate columns only. They never confirm date roles, format or validity.
date_header_clue <- function(header) {
  # Normalize a comparison copy; source headers and positional bindings stay exact.
  normalized<-gsub("([a-z0-9])([A-Z])","\\1 \\2",header,perl=TRUE)
  normalized<-tolower(trimws(gsub("[^[:alnum:]]+"," ",normalized)))
  compact<-gsub(" ","",normalized,fixed=TRUE)
  aliases<-c("dataprelievo","datacampionamento","dataanalisi","dataraccolta",
    "eventdate","samplingdate","collectiondate","analysisdate","observationdate",
    "dateobserved","datecollected","datetime","timestamp")
  tokens<-strsplit(normalized," ",fixed=TRUE)[[1]]
  normalized%in%c("data","datum","year","anno","yyyy")||compact%in%aliases||
    any(tokens%in%c("date","fecha","time"))||
    grepl("^data (di |del |della )?(prelievo|campionamento|analisi|raccolta)( |$)",normalized)
}

date_column_clues <- function(header,values) {
  header_candidate<-date_header_clue(header)
  formats<-infer_date_format(values)
  value_candidate<-formats$recognised_count>0L
  clue<-if(header_candidate&&value_candidate)"header and bounded sample values" else
    if(header_candidate)"header" else "bounded sample values"
  numeric_years<-value_candidate&&identical(unlist(formats$observed_candidates,use.names=FALSE),"year")
  list(header=header_candidate,values=value_candidate,
    evidence=paste0("Unconfirmed candidate from ",clue,
      if(numeric_years)" (year-like numeric values; column semantics require confirmation)" else "",
      "; no role or date pattern confirmed"),formats=formats)
}
