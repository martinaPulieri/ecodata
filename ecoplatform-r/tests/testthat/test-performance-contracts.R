test_that("plain contract normalization preserves the persisted JSON contract", {
  values<-list(NULL,list(),TRUE,FALSE,NA,NA_integer_,NA_real_,NA_character_,
    integer(),character(),numeric(),logical(),1L,c(1L,NA_integer_,3L),
    c(a="one",b="two"),c("\u00e9","\u202e","\n"),
    list(z=list(c=NA,b=c(TRUE,FALSE),a=c(1,2.5)),a="text"),
    list(a=NULL,b=list(NULL)),setNames(list(),character()),
    c(0,-0,1.1,1e-300,1e300,Inf,-Inf,NaN,.Machine$double.xmin),
    c(1,2,NA_real_,NaN,Inf),c(-2147483647,0,2147483647),-2147483648,Inf,NaN,
    matrix(1:6,nrow=2),as.raw(1:4),data.frame(a=1:2,b=c("x","y")),structure(list(b=1,a="x"),class="legacy-list"))
  for(value in values)expect_identical(copy_plain_contract(value),decode_json(json_text(value)))
  set.seed(1403)
  for(value in as.list(round(runif(100,-2147483647,2147483647))))
    expect_identical(copy_plain_contract(value),decode_json(json_text(value)))
  for(value in list(list(a=1,a=2),setNames(list(1),""),structure(1,class="external"),new.env(),identity))
    expect_error(copy_plain_contract(value))
})

test_that("contract copies retain canonical order and reject hidden nested objects", {
  x<-list(z=list(flag=TRUE,empty=integer()),a=c("A","B"),missing=NA_integer_)
  expect_identical(copy_plain_contract(x),list(a=list("A","B"),missing=NULL,z=list(empty=list(),flag=TRUE)))
  expect_error(copy_plain_contract(list(nested=list(environment=new.env()))),"plain JSON")
})

test_that("sealing a contract preserves hash bytes and canonical decoded values", {
  x<-list(z=c(1L,2L),a="\u00e9",missing=NA_integer_)
  expected<-x;expected$record_hash<-hash_text(json_text(x));expected<-decode_json(json_text(expected))
  expect_identical(seal_contract(x,"record_hash"),expected)
  expect_identical(seal_contract(list(record_hash="old",value=3L),"record_hash"),
    local({x<-list(record_hash="old",value=3L);x$record_hash<-hash_text(json_text(x));decode_json(json_text(x))}))
})

test_that("batched report escaping preserves literal data and invisible characters", {
  expect_identical(report_escape_chars("<>&*|",FALSE),"&lt;&gt;&amp;\\*\\|")
  expect_identical(report_escape_chars(paste0("A",intToUtf8(7L),"\u202eB"),FALSE),"A\\\\u0007\\\\u202eB")
  expect_identical(report_escape_chars("<>`~\u202e",TRUE),"\\u003c\\u003e\\u0060\\u007e\\u202e")
  expect_identical(report_escape_chars("\u00e9\U0001f600",FALSE),"\u00e9\U0001f600")
  expect_identical(report_escape_chars("",FALSE),"")
})
