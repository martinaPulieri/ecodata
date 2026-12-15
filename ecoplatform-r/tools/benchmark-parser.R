# Run from ecoplatform-r with the existing R dependencies:
# Rscript --vanilla tools/benchmark-parser.R <evidence-directory>
# Synthetic inputs only. The frozen oracle is the parser from before this stage.
.libPaths(c(Sys.getenv("ECODATA_R_LIBRARY"),.libPaths()))
pkgload::load_all(".",quiet=TRUE)
args<-commandArgs(trailingOnly=TRUE);stopifnot(length(args)==1L)
destination<-normalizePath(args[[1]],winslash="/",mustWork=FALSE)
dir.create(destination,recursive=TRUE,showWarnings=FALSE)
old<-new.env(parent=asNamespace("ecodata"))
sys.source("tests/fixtures/parser-reference/strict-parser.R",envir=old)

measure_pair<-function(label,before,after,bytes) {
  timings<-matrix(NA_real_,nrow=3L,ncol=2L,dimnames=list(NULL,c("before","after")))
  for(i in 1:3){
    cat("Timing",label,"repeat",i,"\n");flush.console()
    if(i%%2L){
      timings[i,"before"]<-system.time({a<-before()})[["elapsed"]]
      timings[i,"after"]<-system.time({b<-after()})[["elapsed"]]
    }else{
      timings[i,"after"]<-system.time({b<-after()})[["elapsed"]]
      timings[i,"before"]<-system.time({a<-before()})[["elapsed"]]
    }
    stopifnot(identical(a,b));rm(a,b)
  }
  result<-list(bytes=bytes,timings=timings,medians=apply(timings,2,median))
  cat("Identical outputs; median seconds:",label,"\n");print(result$medians)
  result
}

parser_case<-function(label,text,rows,encoding="UTF-8",quote='"') {
  parser<-default_parser("sample.csv");parser$encoding<-encoding;parser$quote<-quote
  bytes<-iconv(enc2utf8(text),from="UTF-8",to=encoding,toRaw=TRUE)[[1]]
  options<-list(bytes=bytes,parser=parser,preview_rows=rows,resource_id="benchmark",table_key="table")
  measure_pair(label,function()do.call(old$parse_preview,options),function()do.call(parse_preview,options),length(bytes))
}

# Warm both state machines on a small input before measuring large inputs.
invisible(old$parse_preview(charToRaw("a,b\n1,2\n"),default_parser("x.csv"),10L,"r","t"))
invisible(parse_preview(charToRaw("a,b\n1,2\n"),default_parser("x.csv"),10L,"r","t"))
results<-list()
results$rows<-parser_case("50000 rows x 4 fields",paste0("a,b,c,d\n",strrep("12345,67890,abcde,fghij\n",50000L)),50000L)
saveRDS(results,file.path(destination,"parser-timings.rds"))
results$dense<-parser_case("30000 rows, short dense fields",paste0("a,b,c,d\n",strrep("1,2,3,4\n",30000L)),30000L)
results$wide<-parser_case("80 rows x 1024 fields",paste0(paste(rep("dup",1024L),collapse=","),"\n",
  strrep(paste0(paste(rep("12345",1024L),collapse=","),"\n"),80L)),80L)
saveRDS(results,file.path(destination,"parser-timings.rds"))
results$quoted<-parser_case("6000 quoted Unicode multiline records",paste0("a,b,c\r\n",
  strrep('001,"café\U0001F41F\r\nsecond ""line""",NA\r\n',6000L)),6000L)
results$long<-parser_case("16 records with long quoted fields",paste0("id,note\n",
  strrep(paste0('001,"',strrep("a",50000L),'"\n'),16L)),16L)
results$utf16<-parser_case("10000 UTF16LE records",paste0("id,value\n",strrep("001,café\U0001F41F\n",10000L)),10000L,"UTF-16LE")
saveRDS(results,file.path(destination,"parser-timings.rds"))

prefix<-paste0(strrep('001,"a longer ordinary field with no internal syntax"\r\n',16000L),'002,"unfinished')
results$prefix<-measure_pair("quote-aware detection prefix",function()old$complete_detection_prefix(prefix,'"'),
  function()complete_detection_prefix(prefix,'"'),nchar(prefix,type="bytes"))

path<-tempfile(fileext=".csv")
writeBin(charToRaw(paste0("id,note\n",strrep('001,"a longer ordinary field with no internal syntax"\r\n',26000L))),path)
baseline_detection<-function()testthat::with_mocked_bindings(detect_parser(path),
  lexical_records=old$lexical_records,complete_detection_prefix=old$complete_detection_prefix,.package="ecodata")
results$detection<-measure_pair("complete detection with a truncated 1MiB sample",baseline_detection,function()detect_parser(path),file.info(path)$size)
saveRDS(results,file.path(destination,"parser-timings.rds"))

# Allocation profiling is separate from timings. Only allocations >=1KiB are
# recorded; their sum is allocation traffic, not retained or peak process memory.
profile_allocations<-function(fn,label) {
  if(!isTRUE(capabilities("profmem")))return(list(available=FALSE))
  log<-file.path(destination,paste0("allocation-",label,".log"))
  utils::Rprofmem(log,threshold=1024L)
  on.exit(utils::Rprofmem(NULL))
  invisible(fn());utils::Rprofmem(NULL)
  lines<-readLines(log,warn=FALSE)
  sizes<-suppressWarnings(as.numeric(sub(" .*","",lines)))
  sizes<-sizes[!is.na(sizes)]
  list(available=TRUE,threshold_bytes=1024L,recorded_allocations=length(sizes),
    total_recorded_bytes=sum(sizes),largest_recorded_allocation=max(c(0,sizes)))
}
wide_text<-paste0(paste(rep("h",512L),collapse=","),"\n",
  strrep(paste0(paste(rep("123",512L),collapse=","),"\n"),40L))
options<-list(bytes=charToRaw(wide_text),parser=default_parser("x.csv"),preview_rows=40L,resource_id="r",table_key="t")
allocation<-list(before=profile_allocations(function()do.call(old$parse_preview,options),"before"),
  after=profile_allocations(function()do.call(parse_preview,options),"after"))
print(allocation)
saveRDS(allocation,file.path(destination,"allocations.rds"))
cat("All parser and detector timing repetitions preserved exact outputs.\n")
