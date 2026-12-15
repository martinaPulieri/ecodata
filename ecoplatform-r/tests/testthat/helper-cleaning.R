cleaning_fixture <- function(repo, text='occurrenceID,locality,scientificName,notes\n001 ,"  North Sea "," Gadus morhua "," line\r\nnext "\n002 ,   ,NA,plain\n',name="occurrences.csv") {
  v <- register_input(write_fixture(text),list(title="Whitespace cleaning example"),repo,original_names=name)
  cfg <- make_config(repo,v$version_id)
  run <- submit_validation_run(repo,v$version_id,cfg$config_id,"tester",new_id(repo,"request"),families="structure")
  execute_validation_run(repo$root,run$operation_id,"cleaning-test")
  table <- read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  list(v=v,cfg=cfg,table=table,run=run$operation_id)
}

cleaning_test_preview <- function(repo,f,columns=1L)prepare_whitespace_cleaning(repo,
  f$v$version_id,f$cfg$config_id,f$table$table_id,columns,validation_id=f$run)

# Exercise the same explicit per-group confirmation used in the browser.
confirm_cleaning_groups <- function(session,state,prefix="") {
  for(id in names(state$review_groups)) {
    do.call(session$setInputs,stats::setNames(list(id),paste0(prefix,"review_group")))
    do.call(session$setInputs,stats::setNames(list(tempfile("confirm-")),paste0(prefix,"confirm_group")))
  }
  groups<-state$review_groups
  bases<-split(groups,vapply(groups,function(g)paste(g$kind,g$table_id,sep="|"),character(1)))
  p<-cleaning_review_batch(lapply(bases,function(batch)cleaning_select_findings(batch[[1]]$plan,
    as.character(unlist(lapply(batch,function(g)state$review_choices[[g$id]]),use.names=FALSE)))))
  list(preview_hash=p$preview_hash)
}
