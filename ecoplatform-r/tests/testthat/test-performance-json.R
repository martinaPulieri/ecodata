# Preserve the original encoder as a compatibility oracle. The optimized path
# must match its bytes, not merely decode to an equivalent JSON value.
legacy_contract_json<-function(x){
  canonical<-function(y){
    if(is.list(y)){
      if(!is.null(names(y))){
        if(anyNA(names(y))||any(!nzchar(names(y)))||anyDuplicated(names(y)))stop("JSON keys must be unique and nonempty")
        y<-y[order(names(y),method="radix")]
      }
      y<-lapply(y,canonical)
    }
    if(is.function(y)||is.environment(y)||is.object(y))stop("Metadata must contain plain JSON-compatible values")
    y
  }
  as.character(jsonlite::toJSON(canonical(x),auto_unbox=TRUE,null="null",na="null",digits=NA))
}

test_that("canonical JSON encoding retains every persisted byte", {
  values<-list(NULL,list(),setNames(list(),character()),TRUE,FALSE,NA_integer_,
    c(1L,NA,3L),numeric(),c(0,-0,1e9,1e-300,1e300,1.1,Inf,NaN),
    list(z=list(b="text",a=1L),a=c("one","two")),
    paste(intToUtf8(1:127,multiple=TRUE),collapse=""),"/ <> ` ~ ",
    "\u00e9\u2028\u202e\U0001f600",matrix(1:6,nrow=2),as.raw(1:4),
    data.frame(a=1:2,b=c("x","y")),setNames(list(1L,TRUE),c("\u00e9","line\n")))
  for(value in values){
    normalized<-decode_json(legacy_contract_json(value))
    expect_identical(json_text(normalized),legacy_contract_json(normalized))
    expect_identical(json_text(value),legacy_contract_json(value))
  }
  for(code in 1:255){value<-intToUtf8(code);expect_identical(json_text(value),legacy_contract_json(value))}
  for(value in c("a\"b","a\\b","\n\t\r","",NA_character_))expect_identical(json_text(value),legacy_contract_json(value))
})

test_that("JSON encoding keeps numeric boundaries and nested nulls unchanged", {
  set.seed(1937)
  for(i in 1:100){
    value<-list(z=list(flag=i%%2L==0L,text=paste0("row:",i),missing=NULL),
      a=list(integer=c(i,-i,NA_integer_),numeric=c(runif(3),2^31,-2^31,10^sample(-300:300,1))))
    expect_identical(json_text(value),legacy_contract_json(value))
  }
})
