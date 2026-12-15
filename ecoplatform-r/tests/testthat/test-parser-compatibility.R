test_that("event scheduling includes syntax successors and exact cancellation positions", {
  chars<-strsplit(paste0(strrep("a",4095),',"x"\r\nz'),"",fixed=TRUE)[[1]]
  special<-c(",","\r","\n",'"')
  expect_identical(lexical_event_positions(chars,1L,length(chars),special,TRUE),c(1L,4096:4102))
  expect_identical(lexical_event_positions(chars,4097L,4102L,special,FALSE),4097:4102)
  plain<-rep("a",70000L)
  expect_identical(lexical_event_positions(plain,65537L,70000L,special,TRUE),c(65537L,69632L))
  expect_identical(lexical_event_positions(plain,65537L,70000L,special,FALSE),65537L)
})

test_that("all short structural strings retain strict lexer output and errors", {
  old<-reference_strict_parser();alphabet<-c("a",",",'"',"\r","\n")
  corpus<-""
  for(size in 1:5)corpus<-c(corpus,apply(expand.grid(rep(list(alphabet),size),stringsAsFactors=FALSE),1,paste0,collapse=""))
  options<-list(list(quote='"',limit=Inf,max_cells=Inf,record_separator=NULL),
    list(quote="",limit=2L,max_cells=4L,record_separator=NULL),
    list(quote='"',limit=1L,max_cells=2L,record_separator="\r\n"))
  failures<-list()
  for(option in options)for(text in corpus){
    parser<-default_parser("sample.csv");parser$quote<-option$quote
    args<-c(list(text=text,parser=parser),option[setdiff(names(option),"quote")])
    a<-parser_compatibility_result(old$lexical_records,args)
    b<-parser_compatibility_result(lexical_records,args)
    if(!identical(a,b)){failures[[length(failures)+1L]]<-list(text=text,option=option,old=a,new=b);break}
  }
  expect_true(length(failures)==0L,info=paste(capture.output(str(utils::head(failures,1))),collapse="\n"))
  expect_equal(length(corpus),3906L)
})

test_that("generated previews preserve Unicode values, limits and malformed diagnostics", {
  old<-reference_strict_parser();set.seed(20261210)
  symbols<-c("a",",",'"',"\r","\n","\t","|",";","é","\U0001F41F"," ")
  corpus<-c('id,value\n001,"a,b"\n002,"a""b"',
    'id,value\r\n001,"é\U0001F41F\r\nnext"\r\nbad,one,extra',
    'id,id\n01,NA\n1,\n',"\ufeffid,value\n001,é\n",
    replicate(1500L,paste0(sample(symbols,sample(0:120,1),replace=TRUE),collapse="")))
  failures<-list()
  for(i in seq_along(corpus))for(header in c(TRUE,FALSE)){
    parser<-default_parser("sample.csv");parser$delimiter<-c(",",";","\t","|")[(i-1L)%%4L+1L]
    if(i%%3L==0L)parser$quote<-""
    args<-list(bytes=charToRaw(enc2utf8(corpus[[i]])),parser=parser,preview_rows=1L+(i%%3L),
      resource_id="resource",table_key="table",header=header,max_cells=c(1L,5L,Inf)[(i-1L)%%3L+1L])
    a<-parser_compatibility_result(old$parse_preview,args);b<-parser_compatibility_result(parse_preview,args)
    if(!identical(a,b)){failures[[length(failures)+1L]]<-list(index=i,header=header,text=corpus[[i]],old=a,new=b);break}
  }
  expect_true(length(failures)==0L,info=paste(capture.output(str(utils::head(failures,1))),collapse="\n"))
})

test_that("chunk boundaries preserve callback order, CRLF skips and early errors", {
  old<-reference_strict_parser()
  corpus<-c(paste0(strrep("a",4094),"\r\nx,y\n"),
    paste0(strrep("a",65534),"\r\nx,y\n"),
    paste0('"',strrep("a",65534),'"x,after\n'),
    paste0('"',strrep("a",65533),'""',strrep("b",5000),'",end\r\n'),
    paste0(strrep("\U0001F41F",4095),',"é"\r\n'),
    paste0('"',strrep("a",9000),'"\n'),
    paste0("x,y\n",strrep("a",70000),',"unclosed'))
  for(text in corpus)for(cancel_at in c(1L,2L,Inf)){
    a<-parser_trace_result(old$lexical_records,text,cancel_at=cancel_at)
    b<-parser_trace_result(lexical_records,text,cancel_at=cancel_at)
    expect_identical(b,a)
  }
  for(limit in c(1L,2L))for(cells in c(0L,1L,4L,Inf)){
    text<-paste0("a,b\r\nx,y\r\n",strrep("z",70000),'"invalid')
    expect_identical(parser_trace_result(lexical_records,text,limit,cells),
      parser_trace_result(old$lexical_records,text,limit,cells))
  }
})

test_that("wide records and encoded inputs retain exact values and field-count conditions", {
  old<-reference_strict_parser()
  for(width in c(1L,63L,64L,65L,257L,2048L)){
    text<-paste0(paste(rep("dup",width),collapse=","),"\n",
      paste(rep('"é""\U0001F41F"',width),collapse=","),"\r\n",
      paste(rep("NA",width+1L),collapse=","))
    for(encoding in c("UTF-8","UTF-16LE","UTF-16BE")){
      parser<-default_parser("sample.csv");parser$encoding<-encoding
      bytes<-iconv(enc2utf8(text),from="UTF-8",to=encoding,toRaw=TRUE)[[1]]
      args<-list(bytes=bytes,parser=parser,preview_rows=1L,resource_id="r",table_key="t")
      expect_identical(parser_compatibility_result(parse_preview,args),parser_compatibility_result(old$parse_preview,args))
    }
  }
  for(bytes in list(raw(),as.raw(c(0xff,0xff)),charToRaw("a\nb\n"),as.raw(c(97,0,98)))){
    args<-list(bytes=bytes,parser=default_parser("sample.csv"),preview_rows=2L,resource_id="r",table_key="t")
    expect_identical(parser_compatibility_result(parse_preview,args),parser_compatibility_result(old$parse_preview,args))
  }
})

test_that("sample-prefix quote scanning remains identical at chunk boundaries", {
  old<-reference_strict_parser();set.seed(31210)
  corpus<-c("",'a,b\r\n"one\r\ntwo",x\r\n"unfinished',
    paste0(strrep("é",65535),'""\r\nnext'),
    paste0('"',strrep("a",65534),'""b"\nend'),
    replicate(1000L,paste0(sample(c("a",'"',"\r","\n","é","\U0001F41F"),sample(0:100,1),replace=TRUE),collapse="")))
  bad<-list()
  for(quote in c('"',""))for(i in seq_along(corpus)){
    a<-old$complete_detection_prefix(corpus[[i]],quote)
    b<-complete_detection_prefix(corpus[[i]],quote)
    if(!identical(a,b)){bad[[length(bad)+1L]]<-list(index=i,quote=quote);break}
  }
  expect_length(bad,0L)
})

test_that("later cancellation checkpoints preserve quoted and CRLF boundary order", {
  old<-reference_strict_parser()
  texts<-c(paste0(strrep("a",65534),"\r\n",strrep("b",65534),"\r\ntail"),
    paste0('"',strrep("a",131071),'",tail\n'))
  for(text in texts)for(cancel_at in c(3L,16L,17L,31L,32L,Inf))
    expect_identical(parser_trace_result(lexical_records,text,cancel_at=cancel_at),
      parser_trace_result(old$lexical_records,text,cancel_at=cancel_at))
})

test_that("reusing a wide field buffer cannot overwrite earlier rows or pad narrow ones", {
  old<-reference_strict_parser()
  text<-paste0(paste(rep("first",2048),collapse=","),"\nsmall\n",
    paste(rep('"é"',65),collapse=","),"\n\n",paste(rep("last",2048),collapse=","))
  a<-parser_trace_result(old$lexical_records,text)
  b<-parser_trace_result(lexical_records,text)
  expect_identical(b,a)
  expect_identical(b$result$value[[1]],rep("first",2048))
  expect_identical(b$result$value[[2]],"small")
  expect_identical(b$result$value[[4]],"")
  expect_identical(b$result$value[[5]],rep("last",2048))
})

test_that("legacy single-byte encodings preserve lexical text and diagnostics", {
  old<-reference_strict_parser()
  for(encoding in c("latin1","windows-1252"))for(quote in c('"',"")){
    parser<-default_parser("sample.csv");parser$encoding<-encoding;parser$quote<-quote
    bytes<-iconv('id,value\n001,"café"\n002,NA\n',from="UTF-8",to=encoding,toRaw=TRUE)[[1]]
    args<-list(bytes=bytes,parser=parser,preview_rows=10L,resource_id="r",table_key="t")
    expect_identical(parser_compatibility_result(parse_preview,args),parser_compatibility_result(old$parse_preview,args))
  }
})
