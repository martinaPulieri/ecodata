test_that("copied content ignores only designated record IDs and preserves incomplete text", {
  expect_true(exists("find_copied_content",mode="function"))
  if(!exists("find_copied_content",mode="function"))return()
  x<-data.frame(id=c("a","b","c","c","d","e"),taxon=c("Q","Q","P","P","Q","Q"),
    value=c("5","5","7","7","5.0","5"),note=c("","","NA","NA",""," "))
  before<-x
  out<-find_copied_content(x,0L)
  expect_equal(out$groups,list(c(1L,2L)))
  expect_equal(out$summary$copied_groups,1L)
  expect_equal(out$summary$affected_rows,2L)
  expect_identical(x,before)
  expect_error(find_copied_content(x,0:3),"content column")
  expect_error(find_copied_content(x,0L,cancelled=function()TRUE),"cancelled")
})

test_that("broad shared context is not treated as conflicting individual measurements", {
  x<-data.frame(taxon=rep("Q",3),date=rep("2020",3),place=rep("A",3),value=c("5","5","7"))
  expect_error(out<-find_scientific_duplicates(x,"biological_measurement",
    list(taxon=0L,date=1L,location=2L,values=3L),assess_conflicts=FALSE),NA)
  if(!exists("out"))return()
  expect_equal(out$matches,list(c(1L,2L)))
  expect_length(out$conflicts,0L)
  expect_equal(out$summary$unassessed_conflict_groups,1L)
  expect_equal(out$summary$affected_rows,2L)
})

test_that("one Duplicate check checkbox expands to compatible saved families", {
  expect_error(families<-validation_selected_families("duplicate_check"),NA)
  if(exists("families"))expect_setequal(families,c("duplicates","scientific_duplicates"))
  html<-xml2::read_html(as.character(workspace_ui()))
  labels<-xml2::xml_text(xml2::xml_find_all(html,"//input[@name='workspace-validation_families']/following-sibling::span"))
  expect_true("Duplicate check"%in%labels)
  expect_false("Scientific-field duplicate candidates"%in%labels)
  expect_false("Exact repeated rows: all source columns"%in%labels)
})

test_that("record-only declarations allow exact and changed-ID copies without scientific roles", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,value,note\na,5,\nb,5,\nc,7,NA\nc,7,NA\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  expect_error(cfg<-save_scientific_duplicate_declarations(repo,request,list(list(
    table_id=request$preparation$tables[[1]]$table_id,profile="none",record_id_columns=0L)),"tester",TRUE),NA)
  if(!exists("cfg"))return()
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","unified-records",0L,
    families=validation_selected_families("duplicate_check"))
  execute_validation_run(repo$root,op$operation_id,"unified-records-worker")
  s<-get_validation_summary(repo,op$operation_id)
  expect_equal(s$duplicate_counts$repeated_groups,1L)
  expect_equal(s$copied_counts$copied_groups,1L)
  expect_equal(s$copied_counts$unique_content_rows,4L)
  expect_equal(query_validation_details(repo,op$operation_id,"duplicate_check",status="exact")$total,1L)
  copies<-query_validation_details(repo,op$operation_id,"duplicate_check",status="copied_content")$records
  expect_length(copies,1L)
  expect_equal(unlist(copies[[1]]$row_numbers),c(1L,2L))
  expect_equal(copies[[1]]$original_rows[[1]][[1]],"a")
  expect_equal(copies[[1]]$original_rows[[2]][[1]],"b")
  expect_equal(unlist(copies[[1]]$record_id_columns),0L)
  expect_equal(get_validation_run(repo,op$operation_id)$status,"completed")
  expect_true(verify_input(repo,f$v$version_id)$ok)
})

test_that("record IDs cannot silently become scientific context and conflicts require a confirmed unit", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,taxon,date,place,individual,value\na,Q,2020,A,s1,5\nb,Q,2020,A,s1,7\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  declaration<-list(table_id=request$preparation$tables[[1]]$table_id,profile="biological_measurement",
    record_id_columns=0L,columns=list(taxon=1L,date=2L,location=3L,context=0L,values=5L))
  expect_error(save_scientific_duplicate_declarations(repo,request,list(declaration),"tester",TRUE),"Record ID")
  declaration$columns$context<-4L;declaration$assess_conflicts<-TRUE
  cfg<-save_scientific_duplicate_declarations(repo,request,list(declaration),"tester",TRUE)
  expect_true(isTRUE(scientific_duplicate_comparisons(cfg)[[1]]$assess_conflicts))
})

test_that("copied evidence shares whole-group budgets and counts overlapping groups once", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,value\na,5\na,5\nb,5\nc,7\nd,7\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_scientific_duplicate_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    profile="none",record_id_columns=0L)),"tester",TRUE)
  op<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","copied-budget",0L,families="duplicates",max_output_rows=4L)
  execute_validation_run(repo$root,op$operation_id,"copied-budget-worker")
  s<-get_validation_summary(repo,op$operation_id)
  expect_equal(s$duplicate_counts$repeated_groups,1L)
  expect_equal(s$copied_counts$copied_groups,2L);expect_equal(s$copied_counts$unique_content_rows,5L)
  expect_equal(s$copied_counts$saved_groups,1L);expect_equal(s$copied_counts$omitted_groups,1L)
  expect_equal(s$copied_counts$omitted_members,3L)
  r<-query_validation_details(repo,op$operation_id,"duplicate_check",status="copied_content")$records[[1]]
  expect_equal(unlist(r$row_numbers),4:5)
  sealed<-r$record_hash;r$record_hash<-NULL;expect_identical(sealed,hash_text(json_text(r)))
  expect_equal(get_validation_run(repo,op$operation_id)$status,"completed_with_limitations")
  frozen<-get_validation_run(repo,op$operation_id)$frozen
  frozen$duplicate_rules<-catalogue_snapshot(read_validation_catalogue("exact-duplicates-1.0","exact-duplicates-1.0"))
  legacy<-run_duplicate_family(repo,frozen,list(max_output_rows=20L),function()FALSE)
  expect_length(legacy$mappings[[1]]$findings,1L)
  expect_equal(legacy$mappings[[1]]$findings[[1]]$rule_id,"DUP-01")
  parsers<-cfg$parsers;parsers[[1]]$decimal_mark<-",";stale<-save_configuration(repo,f$v$version_id,parsers=parsers,actor_id="tester",expected_revision=cfg$revision)
  op2<-submit_validation_run(repo,f$v$version_id,stale$config_id,"tester","copied-stale",0L,families="duplicates")
  execute_validation_run(repo$root,op2$operation_id,"copied-stale-worker")
  expect_equal(query_validation_details(repo,op2$operation_id,"duplicate_check",status="copied_content")$total,0L)
  checks<-query_validation_details(repo,op2$operation_id,"checks")$records
  expect_equal(Filter(function(c)c$rule_id=="DUP-05",checks)[[1]]$execution_state,"not_started")
})

test_that("saved IDs can be cleared and hidden conflict settings do not block record-only mode", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,date,place,value\na,2020,A,5\nb,2020,A,5\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  cfg<-save_scientific_duplicate_declarations(repo,request,list(list(table_id=request$preparation$tables[[1]]$table_id,
    profile="none",record_id_columns=0L)),"tester",TRUE)
  request<-prepare_date_information(repo,f$v$version_id,cfg$config_id)
  shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
    session$setInputs(resource=f$v$resource_ids[1],config=cfg$config_id)
    session$setInputs(form_context=current_context()$token)
    date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
    t<-request$preparation$tables[[1]]
    session$setInputs(validation_families="duplicate_check",sd_table=t$table_id)
    p<-scientific_duplicate_input_prefix(current_context()$token,t$table_id)
    expect_match(output$scientific_duplicate_fields$html,'value="0" selected',fixed=TRUE)
    do.call(session$setInputs,stats::setNames(list("0"),paste0(p,"record_ids")))
    do.call(session$setInputs,stats::setNames(list(NULL),paste0(p,"record_ids")))
    html<-xml2::read_html(output$scientific_duplicate_fields$html)
    selected<-xml2::xml_find_all(html,paste0("//select[@id='",session$ns(paste0(p,"record_ids")),"']/option[@selected]"))
    expect_length(selected,0L)
    do.call(session$setInputs,stats::setNames(list("environmental_measurement",TRUE),paste0(p,c("profile","assess_conflicts"))))
    do.call(session$setInputs,stats::setNames(list("none"),paste0(p,"profile")))
    do.call(session$setInputs,stats::setNames(list(TRUE),paste0(p,"confirmed")))
    expect_error(draft<-state$scientific_duplicate_collect(),NA)
    expect_false(draft$declarations[[1]]$assess_conflicts)
    expect_length(draft$declarations[[1]]$record_id_columns,0L)
  })
})

test_that("combined Shiny control saves record IDs and invalidates edited approval", {
  repo<-new_test_repo();f<-full_fixture(repo,write_fixture('id,value\n<script>a,5\nb,5\n'))
  request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id)
  testthat::with_mocked_bindings({
    shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
      session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
      session$setInputs(form_context=current_context()$token)
      date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
      t<-request$preparation$tables[[1]]
      session$setInputs(validation_families="duplicate_check",sd_table=t$table_id)
      p<-scientific_duplicate_input_prefix(current_context()$token,t$table_id)
      do.call(session$setInputs,stats::setNames(list("none","0"),paste0(p,c("profile","record_ids"))))
      do.call(session$setInputs,stats::setNames(list(TRUE),paste0(p,"confirmed")))
      click<-list(token=current_context()$token,request_id=date_information$local$request_id)
      session$setInputs(date_run=click)
      id<-date_information$local$operation
      expect_false(is.null(id));if(is.null(id))stop(state$notice)
      run<-get_validation_run(repo,id)
      expect_setequal(unlist(run$request$families),c("duplicates","scientific_duplicates"))
      session$setInputs(config=run$frozen$config_id,validation_result=id,validation_detail="duplicate_check",
        validation_filter="copied_content",validation_page=1,validation_page_size="25")
      expect_match(output$validation_details,"Copied content with different IDs",fixed=TRUE)
      expect_match(output$validation_details,"&lt;script&gt;a",fixed=TRUE)
      expect_equal(length(xml2::xml_find_all(xml2::read_html(output$validation_details),"//script")),0L)
      expect_match(output$validation_summary$html,"Unique rows across exact and copied content",fixed=TRUE)
    })
  },start_validation_worker=function(repo,id)execute_validation_run(repo$root,id,"unified-shiny-worker"),.package="ecodata")
})
