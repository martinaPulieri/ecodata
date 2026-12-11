# Century resolution is explicit mapping metadata, never a source correction.
validate_century_policy <- function(policy=NULL) {
  if(is.null(policy))return(NULL)
  if(!is.list(policy)||is.null(names(policy))||anyDuplicated(names(policy)))stop("Invalid century policy")
  mode<-contract_enum(policy$mode,c("unspecified","fixed","cutoff"),"century policy mode")
  fields<-switch(mode,unspecified="mode",fixed=c("mode","century"),cutoff=c("mode","cutoff"))
  if(!setequal(names(policy),fields))stop("Invalid century policy fields")
  if(mode=="fixed") {
    value<-policy$century
    if(!is.numeric(value)||length(value)!=1L||is.na(value)||!is.finite(value)||
      value<0||value>9900||value%%100!=0)stop("Invalid century: use a multiple of 100 between 0 and 9900")
    return(list(mode=mode,century=as.numeric(value)))
  }
  if(mode=="cutoff") {
    value<-policy$cutoff
    if(!is.numeric(value)||length(value)!=1L||is.na(value)||!is.finite(value)||
      value<0||value>98||value!=floor(value))stop("Invalid century cutoff: use a whole number from 0 to 98")
    return(list(mode=mode,cutoff=as.numeric(value)))
  }
  list(mode=mode)
}

date_pattern_has_short_year <- function(pattern) {
  !is.null(pattern$widths$year)&&identical(as.numeric(unlist(pattern$widths$year)),2)
}

century_policy_label <- function(policy=NULL) {
  policy<-validate_century_policy(policy)
  if(is.null(policy)||policy$mode=="unspecified")return("Unspecified")
  if(policy$mode=="fixed")return(sprintf("Fixed century: %04d–%04d",policy$century,policy$century+99))
  sprintf("Cutoff: 00–%02d → 2000–%04d; %02d–99 → %04d–1999",
    policy$cutoff,2000+policy$cutoff,policy$cutoff+1,1901+policy$cutoff)
}

resolve_calendar_year <- function(original,policy) {
  year<-as.integer(original)
  interpreted<-if(policy$mode=="fixed")policy$century+year else
    if(year<=policy$cutoff)2000+year else 1900+year
  list(original_year=original,interpreted_year=interpreted,policy=policy)
}
