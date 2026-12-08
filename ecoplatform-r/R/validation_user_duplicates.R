# User-defined comparisons operate on source positions, without semantic roles.
user_duplicate_positions <- function(x,width) {
  x<-unlist(x,use.names=FALSE)
  if(is.null(x))return(integer())
  if(!is.numeric(x)||anyNA(x)||any(!is.finite(x)|x<0|x!=floor(x)|x>=width)||anyDuplicated(x))
    stop("Invalid comparison column positions")
  sort(as.integer(x))
}

validate_user_duplicate <- function(d,width) {
  scalar_text(d$comparison_id,"comparison ID");scalar_text(d$name,"comparison name")
  if(!nzchar(trimws(d$name))||nchar(d$name)>160L)stop("Give each comparison a name of at most 160 characters")
  contract_enum(d$mode,c("selected","entire"),"comparison mode")
  contract_enum(d$blank_policy,c("literal","skip"),"blank policy")
  if(width<1L)stop("No source columns available")
  d$columns<-if(d$mode=="entire")seq_len(width)-1L else user_duplicate_positions(d$columns,width)
  if(!length(d$columns))stop("Select at least one comparison column")
  d$name<-trimws(d$name)
  d$display_id_columns<-user_duplicate_positions(d$display_id_columns,width)
  d[c("comparison_id","name","mode","columns","blank_policy","display_id_columns")]
}

find_user_duplicates <- function(data,comparison,cancelled=function()FALSE) {
  if(!is.data.frame(data)||any(!vapply(data,function(v)is.character(v)&&!anyNA(v),logical(1))))
    stop("Comparisons require non-NA decoded character columns")
  d<-validate_user_duplicate(comparison,ncol(data))
  if(cancelled())read_stop("cancelled","User duplicate comparison cancelled")
  n<-nrow(data);any_blank<-all_blank<-rep(FALSE,n)
  if(n) {
    all_blank<-rep(TRUE,n)
    for(p in d$columns){
      if(cancelled())read_stop("cancelled","User duplicate comparison cancelled")
      blank<-!nzchar(trimws(data[[p+1L]]));any_blank<-any_blank|blank;all_blank<-all_blank&blank
    }
  }
  missing<-if(d$blank_policy=="skip")any_blank else all_blank
  eligible<-which(!missing)
  found<-find_exact_repeated_rows(data[eligible,d$columns+1L,drop=FALSE],cancelled)
  groups<-lapply(found$groups,function(rows)eligible[rows])
  s<-found$summary;s$evaluated_rows<-n;s$eligible_rows<-length(eligible)
  s$missing_rows<-sum(missing);s$blank_member_rows<-sum(any_blank[unique(unlist(groups,use.names=FALSE))])
  list(groups=groups,missing_rows=which(missing),summary=s,comparison=d)
}
