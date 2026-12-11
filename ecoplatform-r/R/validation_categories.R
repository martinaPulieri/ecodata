# Categories retain source spelling. Comparison keys are diagnostic evidence only.
category_trim <- function(x) gsub("^[\\h\\v]+|[\\h\\v]+$", "", x, perl=TRUE)
category_fold <- function(x) chartr("ABCDEFGHIJKLMNOPQRSTUVWXYZ","abcdefghijklmnopqrstuvwxyz",x)
category_classes <- function() c("allowed","case_variant","whitespace_variant",
  "case_whitespace_variant","unlisted","blank","whitespace_only","not_assessed")

#' Declare a user-supplied categorical dictionary
#' @param values Exact allowed strings, including numeric codes as text.
#' @param source Source/version label supplied by the user.
#' @param reference Optional version/retrieval provenance for an EcoPortal snapshot.
#' @return JSON-compatible immutable dictionary with content hash. No aliases or
#'   missing markers are inferred; empty entries and exact duplicates are refused.
#' @export
new_category_dictionary <- function(values, source, reference=NULL) {
  scalar_text(source,"dictionary source")
  if(!is.character(values)||!length(values)||anyNA(values))stop("Dictionary is empty or contains invalid values")
  values<-enc2utf8(values)
  if(any(!validUTF8(values)))stop("Dictionary requires valid UTF-8")
  if(any(!nzchar(category_trim(values))))stop("Dictionary contains blank entries")
  if(anyDuplicated(values))stop("Dictionary contains duplicate exact values")
  if(length(values)>10000L||sum(nchar(values,type="bytes"))>1024^2)stop("Dictionary exceeds 10,000 entries or 1 MiB")
  payload<-list(contract_version="category-dictionary-1.0",values=unname(as.list(values)),source=source)
  if(!is.null(reference)){
    if(!is.list(reference)||!identical(reference$provider,"EcoPortal")||
      !setequal(names(reference),c("provider","acronym","submission_id","version","retrieved_at","uri","api_base_url","accepted_values")))stop("Invalid EcoPortal provenance")
    ecoportal_acronym(reference$acronym)
    payload$reference<-reference
  }
  c(payload,list(sha256=hash_text(json_text(payload))))
}

validate_category_dictionary <- function(dictionary) {
  if(is.null(dictionary))return(NULL)
  rebuilt<-new_category_dictionary(as.character(unlist(dictionary$values,use.names=FALSE)),dictionary$source,reference=dictionary$reference)
  if(!contract_equal(dictionary,rebuilt))stop("Dictionary integrity mismatch")
  dictionary
}

# TXT format is deliberately explicit: UTF-8, no header, one category per line.
# A final line ending is allowed; internal empty lines are not silently dropped.
category_dictionary_text <- function(text,source) {
  scalar_text(text,"dictionary text",empty=TRUE)
  text<-sub("^\ufeff","",enc2utf8(text))
  text<-gsub("\r\n?","\n",text,perl=TRUE)
  text<-sub("\n$","",text)
  values<-if(nzchar(text))strsplit(text,"\n",fixed=TRUE)[[1]] else character()
  if(grepl("\n$",text))values<-c(values,"")
  new_category_dictionary(values,source)
}

category_dictionary_file <- function(path,source) {
  if(!file.exists(path)||file.info(path)$size>1024^2)stop("Dictionary upload must be at most 1 MiB")
  bytes<-readBin(path,"raw",n=file.info(path)$size)
  if(any(bytes==as.raw(0)))stop("Dictionary upload contains NUL bytes")
  text<-rawToChar(bytes)
  if(!validUTF8(text))stop("Dictionary upload requires UTF-8 text")
  category_dictionary_text(text,source)
}

#' Inventory and assess a categorical column without changing values
#' @param values Decoded non-NA character values in source-row order.
#' @param dictionary NULL for inventory only, or new_category_dictionary().
#' @param cancelled Cooperative cancellation callback.
#' @param consistency Selected case, whitespace or similar_labels diagnostics.
#' @return Counts and one record per exact original string, with proportions,
#'   bounded row examples, exact membership and diagnostic candidates. Case
#'   diagnostics fold ASCII letters only; Unicode accents remain distinct.
#' @export
profile_categories <- function(values,dictionary=NULL,cancelled=function()FALSE,consistency=c("case","whitespace")) {
  if(!is.character(values)||anyNA(values)||any(!validUTF8(values)))stop("Categories require decoded non-NA UTF-8 strings")
  validate_category_dictionary(dictionary)
  consistency<-category_consistency(consistency)
  if(cancelled())read_stop("cancelled","Categorical assessment cancelled")
  originals<-unique(enc2utf8(values));groups<-match(values,originals)
  counts<-tabulate(groups,nbins=length(originals))
  # First five source rows per value; avoid scanning the whole column per category.
  examples<-vector("list",length(originals))
  for(batch in validation_row_batches(length(values))) {
    if(cancelled())read_stop("cancelled","Categorical assessment cancelled")
    for(row in batch){g<-groups[[row]];if(length(examples[[g]])<5L)examples[[g]]<-c(examples[[g]],row)}
  }
  allowed<-if(is.null(dictionary))character() else as.character(unlist(dictionary$values,use.names=FALSE))
  exact<-originals%in%allowed
  # Indexed lookups keep high-cardinality inventories linear in assessed rows.
  reference<-if(is.null(dictionary))originals else allowed
  index<-function(keys,positions=seq_along(reference),repeated_only=is.null(dictionary)){
    category_reference_index(keys,positions,repeated_only)
  }
  case_selected<-"case"%in%consistency;space_selected<-"whitespace"%in%consistency
  formatting<-case_selected||space_selected
  spaced_reference<-if(formatting)category_space(reference) else character()
  trim_index<-if(space_selected)index(spaced_reference) else NULL
  fold_index<-if(case_selected)index(category_fold(reference)) else NULL
  both_index<-if(case_selected&&space_selected)index(category_fold(spaced_reference)) else NULL
  # Existence evidence is independent of bounded candidate examples. One original
  # per distinct case form prevents a long whitespace group hiding a case variant.
  case_positions<-if(case_selected)which(!duplicated(spaced_reference)) else integer()
  case_form_index<-if(case_selected)index(category_fold(spaced_reference[case_positions]),case_positions) else NULL
  space_positions<-if(space_selected)which(spaced_reference!=reference) else integer()
  space_form_index<-if(space_selected)index(category_fold(spaced_reference[space_positions]),space_positions,FALSE) else NULL
  similar_index<-if("similar_labels"%in%consistency)category_similarity_index(reference) else NULL
  representatives<-if(is.null(dictionary))category_group_comparisons(originals,counts,consistency,cancelled) else integer(length(originals))
  observed_index<-list2env(if(length(originals))stats::setNames(as.list(seq_along(originals)),paste0("key:",originals)) else list(),
    envir=new.env(hash=TRUE,parent=emptyenv()))
  lookup<-function(idx,key,exclude=NULL){
    if(is.null(idx))return(character())
    v<-get0(paste0("key:",key),envir=idx,inherits=FALSE)
    if(is.null(v))character() else utils::head(setdiff(reference[v],exclude),5L)
  }
  summary<-stats::setNames(as.list(rep(0L,length(category_classes()))),category_classes())
  diagnostic_counts<-stats::setNames(as.list(rep(0L,length(category_diagnostic_labels()))),names(category_diagnostic_labels()))
  inventory<-lapply(seq_along(originals),function(i){
    if((i-1L)%%1000L==0L&&cancelled())read_stop("cancelled","Categorical assessment cancelled")
    value<-originals[[i]];trimmed<-category_trim(value)
    spaced<-if(formatting)category_space(value) else value
    whitespace<-!identical(spaced,value)
    case_matches<-if(case_selected)lookup(fold_index,category_fold(value),value) else character()
    trim_matches<-if(space_selected)lookup(trim_index,spaced,value) else character()
    both_matches<-if(case_selected&&space_selected)lookup(both_index,category_fold(spaced),value) else character()
    candidates<-character()
    classification<-if(!nzchar(value))"blank" else if(!nzchar(trimmed))"whitespace_only" else
      if(is.null(dictionary))"not_assessed" else if(exact[[i]])"allowed" else {
        if("whitespace"%in%consistency&&length(trim_matches)){candidates<-trim_matches;"whitespace_variant"} else
        if("case"%in%consistency&&length(case_matches)){candidates<-case_matches;"case_variant"} else
        if(all(c("case","whitespace")%in%consistency)&&length(both_matches)){candidates<-both_matches;"case_whitespace_variant"} else "unlisted"
      }
    has_case<-case_selected&&(length(case_matches)>0L||
      any(category_space(lookup(case_form_index,category_fold(spaced)))!=spaced))
    has_space<-space_selected&&(whitespace||length(trim_matches)>0L||
      length(lookup(space_form_index,category_fold(spaced)))>0L)
    representative<-representatives[[i]]
    comparison_basis<-if(!is.null(dictionary))"saved_dictionary" else
      if(representative>0L)"prevalent_observed" else "observed_related"
    if(representative>0L){
      comparison<-originals[[representative]]
      # A common spelling is evidence, not another relational warning. Keep
      # intrinsic whitespace problems even when that malformed spelling is common.
      has_case<-case_selected&&representative!=i&&category_space(comparison)!=spaced
      has_space<-space_selected&&(whitespace||category_space(comparison)!=comparison)
    }
    diagnostics<-character();diagnostic_candidates<-character()
    if(!classification%in%c("allowed","blank","whitespace_only")){
      if(has_case&&has_space)diagnostics<-"case_whitespace_variant" else
        if(has_case)diagnostics<-"case_variant" else if(has_space)diagnostics<-"whitespace_variant"
      diagnostic_candidates<-unique(c(if(has_case)case_matches,if(has_space)trim_matches,
        if(has_case&&has_space)both_matches))
      if(representative>0L&&representative!=i&&(has_case||has_space))
        diagnostic_candidates<-originals[[representative]]
      if(is.null(dictionary)&&representative==0L&&(has_case||has_space)&&length(diagnostic_candidates))
        comparison_basis<-"ambiguous_observed"
      if("similar_labels"%in%consistency){
        similar<-category_similar_labels(value,reference,similar_index)
        if(length(similar)){
          diagnostics<-c(diagnostics,"similar_label")
          diagnostic_candidates<-unique(c(diagnostic_candidates,similar))
        }
      }
    }
    for(key in diagnostics)diagnostic_counts[[key]]<<-diagnostic_counts[[key]]+counts[[i]]
    if(!length(diagnostics))diagnostic_candidates<-character()
    comparison_values<-category_comparison_records(diagnostic_candidates,observed_index,counts,examples,comparison_basis)
    summary[[classification]]<<-summary[[classification]]+counts[[i]]
    list(original_value=value,count=counts[[i]],proportion=counts[[i]]/length(values),
      example_rows=as.list(examples[[i]]),classification=classification,
      case_diagnostic=has_case,whitespace_diagnostic=has_space,
      diagnostics=as.list(diagnostics),diagnostic_candidates=as.list(utils::head(diagnostic_candidates,5L)),
      comparison_values=comparison_values,comparison_basis=comparison_basis,
      comparison_only=is.null(dictionary)&&representative==i&&classification=="not_assessed"&&!length(diagnostics),
      candidates=as.list(candidates))
  })
  list(counts=summary,assessed_rows=length(values),distinct_values=length(originals),
    membership_assessed=!is.null(dictionary),diagnostic_counts=diagnostic_counts,consistency=as.list(consistency),inventory=inventory)
}

category_reason <- function(record,membership) {
  main<-switch(record$classification,allowed="Exact match to the supplied dictionary.",
    case_variant="Not an exact dictionary member; possible ASCII case variant.",
    whitespace_variant="Not an exact dictionary member; possible surrounding-whitespace variant.",
    case_whitespace_variant="Not an exact dictionary member; possible case and surrounding-whitespace variant.",
    unlisted="Value is not listed in the supplied dictionary. Rarity alone does not establish an error.",
    blank="Empty source value; reported separately without inferring a missingness policy.",
    whitespace_only="Source value contains only whitespace; reported separately from empty values.",
    not_assessed="No dictionary supplied: category membership was not assessed.")
  diagnostics<-category_record_diagnostics(record)
  if(length(diagnostics))main<-paste(main,paste(unname(category_diagnostic_labels()[diagnostics]),collapse="; "),
    "Consistency diagnostics require review; they do not establish invalid membership or a preferred spelling.")
  if("whitespace_variant"%in%diagnostics||"case_whitespace_variant"%in%diagnostics)
    main<-paste(main,"Whitespace comparison includes surrounding spaces and repeated internal whitespace.")
  if("similar_label"%in%diagnostics)main<-paste(main,"The label adds one whole word to another label; this may be intentional.")
  if(identical(record$comparison_basis,"prevalent_observed")&&length(record$diagnostics))main<-paste(main,
    "Compared with the unique most frequent eligible spelling; surrounding/repeated whitespace is excluded from reference selection when that check is enabled. Frequency does not confirm correctness or membership.")
  if(identical(record$comparison_basis,"ambiguous_observed"))main<-paste(main,
    "No unique most frequent eligible spelling exists; the comparison is ambiguous.")
  if(length(record$diagnostic_candidates))main<-paste(main,"Comparison values (up to five):",
    paste(vapply(record$diagnostic_candidates,json_text,character(1)),collapse=", "))
  if(length(record$candidates))main<-paste(main,"Possible dictionary values:",
    paste(vapply(record$candidates,json_text,character(1)),collapse=", "),". Suggestions do not change membership.")
  paste(main,"Original values are unchanged.")
}
