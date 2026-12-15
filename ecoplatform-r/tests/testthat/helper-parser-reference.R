reference_strict_parser<-local({
  reference<-NULL
  function(){
    if(is.null(reference)){
      reference<<-new.env(parent=asNamespace("ecodata"))
      sys.source(testthat::test_path("..","fixtures","parser-reference","strict-parser.R"),envir=reference)
    }
    reference
  }
})

parser_compatibility_result<-function(fn,args)tryCatch(list(value=do.call(fn,args)),error=function(e)
  list(error_class=class(e),message=conditionMessage(e),details=as.list(e)[setdiff(names(e),"call")]))

parser_trace_result<-function(fn,text,limit=Inf,cells=Inf,cancel_at=Inf,separator=NULL){
  events<-list();calls<-0L
  result<-parser_compatibility_result(fn,list(text=text,parser=default_parser("sample.csv"),
    limit=limit,max_cells=cells,record_separator=separator,
    cancelled=function(){calls<<-calls+1L;events[[length(events)+1L]]<<-list(cancel=calls);calls>=cancel_at},
    record_complete=function(fields,index,start,end){events[[length(events)+1L]]<<-
      list(fields=fields,index=index,start=start,end=end)}))
  list(result=result,events=events,calls=calls)
}
