#' Read pinned validation definitions
#'
#' These catalogues describe checks and patterns; reading them executes none.
#' Existing versions are retained when a new catalogue is introduced.
#' @param version Exact installed catalogue version. Unknown versions fail closed.
#' @return Plain JSON-compatible list, independent of Shiny and SQLite.
#' @export
validation_rules <- function(version = "linkage-dates-1.0") {
  read_validation_catalogue(version, "linkage-dates-1.0")
}

#' @rdname validation_rules
#' @export
date_patterns <- function(version = "date-patterns-0.1") {
  read_validation_catalogue(version, c("date-patterns-0.1", "date-patterns-1.0", "date-patterns-1.1", "date-patterns-1.2", "date-patterns-1.3", "date-patterns-1.4"))
}

read_validation_catalogue <- function(version, supported) {
  scalar_text(version, "catalogue version")
  if (!version %in% supported) stop("Unsupported catalogue version")
  path <- system.file("rules", paste0(version, ".json"), package = "ecodata", mustWork = TRUE)
  result <- decode_json(paste(readLines(path, warn = FALSE), collapse = "\n"))
  if (!identical(result$catalogue_version, version)) stop("Catalogue version mismatch")
  result
}

# Keep the decoded JSON contract without serializing an entire result tree just
# to copy it. Numeric and uncommon atomic representations still use jsonlite's
# exact conversion rules (including its precision and non-finite handling).
copy_plain_contract <- function(x) {
  if(is.null(x))return(NULL)
  if(is.list(x)){
    keys<-names(x)
    if(!is.null(keys)){
      if(anyNA(keys)||any(!nzchar(keys))||anyDuplicated(keys))stop("JSON keys must be unique and nonempty")
      x<-x[order(keys,method="radix")]
    }
    if(!is.null(dim(x)))return(decode_json(json_text(x)))
    if(!length(x))return(if(is.null(keys))list() else structure(list(),names=character()))
    return(lapply(x,copy_plain_contract))
  }
  if(is.function(x)||is.environment(x)||is.object(x))stop("Metadata must contain plain JSON-compatible values")
  attrs<-attributes(x)
  ordinary<-is.null(attrs)||identical(names(attrs),"names")
  if(ordinary&&is.double(x)&&all(!is.finite(x)|(x==trunc(x)&x>= -.Machine$integer.max&x<=.Machine$integer.max))){
    # jsonlite decodes these decimal integer tokens as R integers. Keep all
    # non-integral and out-of-range numbers on its exact conversion path.
    x[!is.finite(x)]<-NA_real_
    x<-as.integer(x)
  }
  if(ordinary&&typeof(x)%in%c("character","integer","logical")){
    if(!length(x))return(list())
    if(length(x)>1L)return(lapply(unname(x),copy_plain_contract))
    if(is.na(x))return(NULL)
    if(is.character(x))return(unname(enc2utf8(x)))
    return(unname(x))
  }
  decode_json(json_text(x))
}

contract_copy <- function(x) copy_plain_contract(x)

# Hash precisely the same canonical bytes as before. Decode those bytes once,
# then insert the digest in canonical order, rather than re-encoding the tree.
seal_contract <- function(x,field) {
  text<-json_text(x)
  result<-decode_json(text)
  result[[field]]<-hash_text(text)
  result[order(names(result),method="radix")]
}
catalogue_snapshot <- function(x) list(version = x$catalogue_version, sha256 = hash_text(json_text(x)), snapshot = x)
contract_equal <- function(x, y) identical(json_text(x), json_text(y))

contract_texts <- function(x, name, empty = FALSE) {
  if (!is.character(x) || anyNA(x) || (!empty && (!length(x) || any(!nzchar(x))))) stop("Invalid ", name)
  x
}

contract_count <- function(x, name) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || !is.finite(x) || x < 0 || x != floor(x) || x > .Machine$integer.max) stop("Invalid ", name)
  x
}

# External state labels must be explicit scalars; match.arg(NULL, ...) would
# invent the first state, and partial matching would conceal malformed input.
contract_enum <- function(value, choices, name) {
  scalar_text(value, name)
  if (!value %in% choices) stop("Invalid ", name)
  value
}

contract_fields <- function(value, fields, name) {
  if (!is.list(value) || is.null(names(value)) || anyDuplicated(names(value)) ||
      !setequal(names(value), fields)) stop("Invalid ", name, " fields")
  invisible(value)
}
