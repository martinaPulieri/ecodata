# Existing UI tests exercise form/persistence behavior with an immediate task
# scheduler. Pending/stale/disconnect and real-process behavior have dedicated
# tests; services themselves are never replaced by these fixtures.
local_workspace_tasks<-function(.env=parent.frame()){
  testthat::local_mocked_bindings(start_workspace_task=function(repo,kind,request){
    value<-tryCatch({
      result<-run_workspace_task(repo,kind,request)
      if(kind=="submit")start_validation_worker(repo,result$operation$operation_id)
      result
    },error=identity)
    list(is_alive=function()FALSE,ready=function()TRUE,kill=function()NULL,
      get_result=function(){if(inherits(value,"error"))stop(value);value})
  },.package="ecodata",.env=.env)
}
