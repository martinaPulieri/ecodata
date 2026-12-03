# Header-only clues for future component groups; never assignments or formats.
date_component_header_clues <- function(header) {
  scalar_text(header,"component header",empty=TRUE)
  normalized<-gsub("([A-Z]+)([A-Z][a-z])","\\1 \\2",header,perl=TRUE)
  normalized<-gsub("([a-z0-9])([A-Z])","\\1 \\2",normalized,perl=TRUE)
  normalized<-tolower(normalized)
  normalized<-chartr("\u00e0\u00e1\u00e2\u00e4\u00e8\u00e9\u00ea\u00eb\u00ec\u00ed\u00ee\u00ef\u00f2\u00f3\u00f4\u00f6\u00f9\u00fa\u00fb\u00fc\u00f1\u00e7",
    "aaaaeeeeiiiioooouuuunc",normalized)
  normalized<-trimws(gsub("[^a-z0-9]+"," ",normalized))
  phrases<-c(`day of month`="day",`day of the month`="day",dayofmonth="day",`giorno del mese`="giorno",
    `month of year`="month",`month of the year`="month",monthofyear="month")
  comparison<-normalized
  for(phrase in names(phrases))comparison<-gsub(paste0("(?<![a-z0-9])",phrase,"(?![a-z0-9])"),
    phrases[[phrase]],comparison,perl=TRUE)
  tokens<-if(nzchar(comparison))strsplit(comparison," ",fixed=TRUE)[[1]] else character()
  aliases<-list(day=c("day","days","giorno","giorni","dd","gg","jour","jours","dia","dias"),
    month=c("month","months","mese","mesi","mm","mois","mes","meses"),
    year=c("year","years","anno","anni","yyyy","yy","annee","annees","ano","anos"))
  excluded<-any(tokens%in%c("weekday","yearday","duration","elapsed","since","age","count","counts","total","totals"))||
    grepl("(^| )(day of (the )?(week|year)|week of (the )?year|julian (day|date)|giorno (della settimana|dell anno))( |$)",normalized)
  roles<-if(excluded)character() else names(Filter(function(words)any(tokens%in%words),aliases))
  connectors<-c("of","the","di","del","della","dell","de","du","da","la","el")
  context<-tokens[!tokens%in%c(unlist(aliases,use.names=FALSE),connectors)]
  list(contract_version="date-component-header-1.0",normalized_header=normalized,
    roles=unname(as.list(roles)),context_tokens=unname(as.list(context)),
    ambiguous=length(roles)>1L,excluded=excluded)
}
