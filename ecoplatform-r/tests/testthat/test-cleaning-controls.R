test_that("only boundary BEL and DEL are removed without normalising meaningful text", {
  expect_true(exists("cleaning_control_value",mode="function"))
  if(!exists("cleaning_control_value",mode="function"))return()
  expect_identical(cleaning_control_value("São Tomé\u0007")$cleaned_value,"São Tomé")
  expect_identical(cleaning_control_value("\u007fConcentration: 12 µg/L – 20 °C")$cleaned_value,"Concentration: 12 µg/L – 20 °C")
  expect_identical(cleaning_control_value("\u0007 e\u0301 µ μ m² \u007f")$cleaned_value," e\u0301 µ μ m² ")
  expect_equal(cleaning_control_value("\U0001f469\u0007")$removed_positions,2L)
  expect_equal(cleaning_control_value("\u0007São Tomé\u007f")$removed_positions,c(1L,10L))
  for(v in c("North\u0007Sea","\u0007North\u200bSea","\u0007می\u200cرود","\U0001f469\u200d\U0001f52c\u0007",
    "\ufeffSediment","a\u2060b","soft\u00adhyphen","\u202eabc","bad\ufffd\u0007",
    "line\nnext\u0007","tab\tnext\u0007","\u0007 \u007f","\u0007123","\u0007 123 "," 2011-05-17 \u0007","2011-05-17\u0007",
    "2024-05\u0007","12:30\u0007","2024/2025\u0007","05/2024\u0007","ordinary"))
    expect_null(cleaning_control_value(v)$cleaned_value,info=v)
})

test_that("saved controls preview deduplicates findings and preserves every unselected value", {
  expect_true(exists("prepare_control_cleaning",mode="function"))
  if(!exists("prepare_control_cleaning",mode="function"))return()
  repo<-new_test_repo();f<-control_cleaning_fixture(repo,extra=TRUE)
  p<-prepare_control_cleaning(repo,f$v$version_id,f$cfg$config_id,f$table$table_id,f$run)
  expect_equal(p$changes$row_number,c(1L,2L,10L));expect_equal(p$blocked$row_number,3:9)
  expect_match(p$blocked$reason[p$blocked$row_number==5],"Protected",fixed=TRUE)
  selected<-cleaning_select_findings(p,p$changes$finding_id[p$changes$row_number==1L])
  forged<-selected;forged$changes$cleaned_value[1]<-"Wrong";forged$preview_hash<-cleaning_preview_hash(forged)
  expect_error(apply_control_cleaning(repo,forged,"tester","controls-forged"),"context or source changed",fixed=TRUE)
  result<-apply_control_cleaning(repo,selected,"tester","controls-first")
  old<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)$tables[[1]]$data
  new<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]$data
  expect_identical(new$locality[1],"São Tomé");old$locality[1]<-"São Tomé";expect_identical(new,old)
  audit<-get_input(repo,result$version_id)$metadata$cleaning
  expect_equal(audit$kind,"controls");expect_equal(audit$rule_version,"boundary-controls-1.0")
  expect_equal(unlist(audit$changes[[1]]$removed_positions),9L)
  expect_true(verify_input(repo,f$v$version_id)$ok)
  same<-apply_control_cleaning(repo,selected,"tester","controls-first");expect_equal(same$version_id,result$version_id)
  execute_validation_run(repo$root,result$operation_id,"test")
  table<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]
  next_p<-prepare_control_cleaning(repo,result$version_id,result$config_id,table$table_id,result$operation_id)
  expect_equal(next_p$changes$row_number,c(2L,10L))
  again<-apply_control_cleaning(repo,next_p,"tester","controls-second")
  final<-read_validation_tables(repo,again$version_id,again$config_id)$tables[[1]]$data
  expect_identical(final$sampleNotes[10],"e\u0301")
  expect_identical(final$sampleNotes[7:9],old$sampleNotes[7:9])
  expect_identical(final$occurrenceID,old$occurrenceID)
})

test_that("omitted findings cannot authorise control cleaning and headers remain excluded", {
  if(!exists("prepare_control_cleaning",mode="function"))return()
  repo<-new_test_repo();f<-control_cleaning_fixture(repo)
  run<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","controls-limited",families="structure",max_output_rows=1L)
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_control_cleaning(repo,f$v$version_id,f$cfg$config_id,f$table$table_id,run$operation_id)
  expect_lte(nrow(p$changes)+nrow(p$blocked),1L)
  v<-register_input(write_fixture('note\a\nplain\n'),list(),repo)
  cfg<-make_config(repo,v$version_id);table<-read_validation_tables(repo,v$version_id,cfg$config_id)$tables[[1]]
  run<-submit_validation_run(repo,v$version_id,cfg$config_id,"tester","header-controls",families="structure")
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_control_cleaning(repo,v$version_id,cfg$config_id,table$table_id,run$operation_id)
  expect_equal(nrow(p$changes),0L);expect_equal(nrow(p$blocked),1L)
  expect_match(p$blocked$reason,"Header",fixed=TRUE)
})

test_that("control Cleaning shows excluded issues and the source-bound direct action", {
  repo<-new_test_repo();f<-control_cleaning_fixture(repo)
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="controls-ui")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,validation_id=function()f$run),{
    session$setInputs(table=f$table$table_id,show_whitespace=TRUE)
    expect_match(output$heading$html,"Invisible and control characters",fixed=TRUE)
    expect_equal(nrow(state$preview$changes),1L)
    expect_match(output$preview_table$html,"U+0007",fixed=TRUE)
    expect_match(output$preview_table$html,"São Tomé",fixed=TRUE)
    session$setInputs(review_group=names(state$review_groups)[vapply(state$review_groups,function(g)nrow(g$candidate$blocked)>0L,logical(1))][1])
    expect_match(output$blocked_controls$html,"unchanged",fixed=TRUE)
    expect_match(output$review_action$html,"Apply confirmed corrections",fixed=TRUE)
  })
})

test_that("control previews escape markup and bound long displayed values", {
  if(!exists("cleaning_control_value_ui",mode="function"))return()
  html<-as.character(cleaning_control_value_ui("<script>alert(1)</script>\u0007",TRUE,24L))
  expect_match(html,"&lt;",fixed=TRUE)
  expect_length(xml2::xml_find_all(xml2::read_html(html),"//script"),0L)
  long<-paste0(paste(rep("é",5000L),collapse=""),"\u0007")
  expect_lt(nchar(as.character(cleaning_control_value_ui(long,TRUE,5001L))),3000L)
  expect_match(cleaning_control_positions_label(long,5001L),"5001",fixed=TRUE)
})

test_that("code fields and direction-mark headers remain protected and labelled", {
  if(!exists("prepare_control_cleaning",mode="function"))return()
  repo<-new_test_repo();f<-cleaning_fixture(repo,'sampleCode,note\nAB-1\a,plain\n')
  p<-prepare_control_cleaning(repo,f$v$version_id,f$cfg$config_id,f$table$table_id,f$run)
  expect_equal(nrow(p$changes),0L)
  expect_match(p$blocked$reason,"Protected",fixed=TRUE)
  html<-as.character(cleaning_control_value_ui("\u202eabc",FALSE))
  expect_match(html,"[U+202E]",fixed=TRUE)
  expect_false(grepl("\u202e",html,fixed=TRUE))
  f<-cleaning_fixture(repo,paste0("\u202eabc\nalpha\u0007\n"))
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="bidi-ui")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,validation_id=function()f$run),{
    session$setInputs(table=f$table$table_id,show_whitespace=TRUE)
    expect_false(grepl("\u202e",output$preview_table$html,fixed=TRUE))
    expect_false(grepl("\u202e",output$blocked_controls$html,fixed=TRUE))
  })
})

test_that("excluded-only Results remain accessible and cannot be applied", {
  local_workspace_tasks()
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,note\n1,North\u200bSea\n')
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id,validation_result=f$run,view="cleaning",`cleaning-table`=f$table$table_id)
    button<-xml2::xml_find_first(xml2::read_html(output$results_clean_action$html),"//button")
    expect_true(is.na(xml2::xml_attr(button,"disabled")))
    expect_equal(nrow(cleaning$state$preview$changes),0L)
    expect_equal(nrow(cleaning$state$candidates$blocked),1L)
    apply<-xml2::xml_find_first(xml2::read_html(output$`cleaning-review_action`$html),"//button")
    expect_false(is.na(xml2::xml_attr(apply,"disabled")))
  })
})

test_that("switching into character cleaning rejects the previous type's action", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,note,place\n1,coast\a," shore "\n')
  ctx<-list(version_id=f$v$version_id,resource_id=f$v$resource_ids[1],config=f$cfg,workspace_revision=0L,workspace_state="active",token="control-kind")
  shiny::testServer(cleaning_server,args=list(repo=repo,current_context=function()ctx,validation_id=function()f$run),{
    session$setInputs(table=f$table$table_id)
    old<-list(preview_hash=state$preview$preview_hash)
    session$setInputs(review_group=names(state$review_groups)[vapply(state$review_groups,function(g)g$kind=="controls",logical(1))][1])
    expect_equal(state$preview$kind,"controls")
    session$setInputs(apply=old)
    expect_match(state$notice,"review",ignore.case=TRUE)
    expect_equal(nrow(list_inputs(repo)),1L)
  })
})

test_that("confirmed coordinate and geographic code roles veto textual damaged values", {
  repo<-new_test_repo();f<-geography_execution_fixture(repo,'lat,lon,tag,habitat,u\n12 mg\a,2,AA\a,land\a,100\n')
  table<-read_validation_tables(repo,f$v$version_id,f$cfg$config_id)$tables[[1]]
  run<-submit_validation_run(repo,f$v$version_id,f$cfg$config_id,"tester","controls-coordinates",families="structure")
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_control_cleaning(repo,f$v$version_id,f$cfg$config_id,table$table_id,run$operation_id)
  expect_equal(p$changes$column_position,3L)
  expect_equal(p$blocked$column_position,c(0L,2L))
  expect_match(p$blocked$reason[1],"coordinate",fixed=TRUE)
  expect_match(p$blocked$reason[2],"reference",fixed=TRUE)
})

test_that("confirmed measurement roles respect row scope and survive a cleaning round", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,note,kind\n1,12 mg\a,oxygen\a\n2,north\a,comment\n')
  m<-new_unit_source_mapping(f$table,1L,list(kind="value"),scope=list(rows=c(1L,1L),type_position=2L,type_value="oxygen\a"),confirmation=unit_confirm())
  cfg<-save_configuration(repo,f$v$version_id,metadata=list(unit_information=list(mappings=list(m))),expected_revision=f$cfg$revision,actor_id="tester")
  run<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","controls-measurements",families="structure")
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_control_cleaning(repo,f$v$version_id,cfg$config_id,f$table$table_id,run$operation_id)
  expect_equal(p$changes$row_number,2L);expect_equal(p$blocked$column_position,c(1L,2L))
  expect_match(p$blocked$reason[1],"measurement",fixed=TRUE)
  expect_match(p$blocked$reason[2],"reference",fixed=TRUE)
  result<-apply_control_cleaning(repo,p,"tester","controls-measurement-round")
  execute_validation_run(repo$root,result$operation_id,"test")
  t<-read_validation_tables(repo,result$version_id,result$config_id)$tables[[1]]
  again<-prepare_control_cleaning(repo,result$version_id,result$config_id,t$table_id,result$operation_id)
  expect_equal(nrow(again$changes),0L);expect_equal(again$blocked$column_position,c(1L,2L))
  expect_identical(t$data$note,c("12 mg\a","north"))
  expect_identical(t$data$kind,c("oxygen\a","comment"))
})

test_that("confirmed unit lookup references remain protected", {
  repo<-new_test_repo();f<-cleaning_fixture(repo,'id,measurement,tag,label\n1,12 mg,mg\a,milligram\n')
  m<-new_unit_source_mapping(f$table,1L,list(kind="lookup",position=2L,table_id=f$table$table_id,key_position=2L,unit_position=3L),confirmation=unit_confirm())
  cfg<-save_configuration(repo,f$v$version_id,metadata=list(unit_information=list(mappings=list(m))),expected_revision=f$cfg$revision,actor_id="tester")
  run<-submit_validation_run(repo,f$v$version_id,cfg$config_id,"tester","controls-unit-reference",families="structure")
  execute_validation_run(repo$root,run$operation_id,"test")
  p<-prepare_control_cleaning(repo,f$v$version_id,cfg$config_id,f$table$table_id,run$operation_id)
  expect_equal(nrow(p$changes),0L)
  expect_match(p$blocked$reason,"reference",fixed=TRUE)
})
