test_that("long role selectors feed one review box per type and QUDT sees saved pairs", {
  x<-unit_fixture("measurementType,measurementValue,measurementUnit\nlength,12,mm\nweight,<0.5,g\nlength,15,cm\nlength,16,\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="long-pairing",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id)
    p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("long","1","0","column","2"),paste0(p,c("layout","long_value","type_column","long_kind","long_unit"))))
    expect_equal(nrow(collect_setup()$preview),4)
    expect_equal(collect_setup()$preview$`Original unit`,c("mm","cm","","g"))
    session$setInputs(start=1)
    expect_length(local$items,2)
    expect_equal(vapply(local$items,function(i)i$positions,numeric(1)),c(1,1))
    session$setInputs(confirm=1,next_measure=1);session$setInputs(confirm=2)
    expect_equal(reviewed_count(),2)
    expect_match(output$review_progress$html,"width:100%",fixed=TRUE)
    session$setInputs(save=1)
    saved<-get_configuration(x$repo,utils::tail(list_configurations(x$repo,x$f$v$version_id)$config_id,1))
    maps<-unit_source_mappings(saved)
    expect_true(all(vapply(maps,function(m)identical(m$setup_layout,"long"),logical(1))))
    expect_true(all(vapply(maps,function(m)m$source$position==2,logical(1))))
    op<-submit_validation_run(x$repo,x$f$v$version_id,saved$config_id,"tester","paired-long",0L,families="units")
    execute_validation_run(x$repo$root,op$operation_id,"paired-worker")
    s<-get_validation_summary(x$repo,op$operation_id)
    expect_equal(s$unit_counts$listed,3)
    expect_equal(s$unit_counts$missing,1)
    expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
  })
})

test_that("wide pair rows keep unit fields out of navigation and edits invalidate confirmation", {
  x<-unit_fixture("a,b,unitA,unitB\n1,2,mm,g\n3,4,cm,kg\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="wide-pairing",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("wide",c("0","1"),"column","2","column","3"),
      paste0(p,c("layout","values","wide_kind_0","wide_unit_0","wide_kind_1","wide_unit_1"))))
    session$setInputs(start=1)
    expect_length(measurement_ids(),2)
    expect_equal(vapply(local$items,function(i)i$source$position,numeric(1)),c(2,3))
    session$setInputs(confirm=1);expect_equal(reviewed_count(),1)
    old_prefix<-prefix(current_item())
    session$setInputs(edit_pairings=1);p<-setup_prefix()
    session$setInputs(save=1)
    expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
    do.call(session$setInputs,stats::setNames(list("3"),paste0(p,"wide_unit_0")))
    session$setInputs(start=2)
    expect_equal(reviewed_count(),0)
    expect_equal(collect_item(current_item())$source$position,3)
    expect_false(identical(prefix(current_item()),old_prefix))
    do.call(session$setInputs,stats::setNames(list("2"),paste0(old_prefix,"column_position")))
    expect_equal(collect_item(current_item())$source$position,3)
  })
})

test_that("long layout without a type reopens with its original pairing", {
  x<-unit_fixture("value,unit\n1,mm\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm());m$setup_layout<-"long"
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=saved,token="reopen-pairing",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id)
    expect_equal(collect_setup()$layout,"long")
    session$setInputs(start=1)
    expect_length(local$items,1);expect_equal(reviewed_count(),1)
    expect_equal(collect_item(current_item())$source$position,1)
  })
})

test_that("explicit unit roles retire a previously misclassified unit-field measurement", {
  x<-unit_fixture("value,unit\n12,mm\n")
  maps<-list(new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm()),
    new_unit_source_mapping(x$table,1,list(kind="unknown"),confirmation=unit_confirm()))
  saved<-save_unit_information(x$repo,x$f$v$version_id,maps,1,"tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=saved,token="retire-unit-field",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("long","0","column","1"),paste0(p,c("layout","long_value","long_kind","long_unit"))))
    session$setInputs(start=1,save=1)
    cfg<-get_configuration(x$repo,utils::tail(list_configurations(x$repo,x$f$v$version_id)$config_id,1))
    expect_length(unit_source_mappings(cfg),1)
    expect_equal(unit_source_mappings(cfg)[[1]]$value_columns[[1]]$position,0)
    expect_length(unit_source_mappings(get_configuration(x$repo,saved$config_id)),2)
  })
})

test_that("changed setup pairings from stale saved sources require fresh confirmation", {
  x<-unit_fixture("value,unitA,unitB\n1,mm,cm\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm())
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  parsers<-saved$parsers;parsers[[1]]$decimal_mark<-","
  cfg<-save_configuration(x$repo,x$f$v$version_id,parsers=parsers,expected_revision=2,actor_id="tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=cfg,token="stale-pairing",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("wide","0","column","2"),paste0(p,c("layout","values","wide_kind_0","wide_unit_0"))))
    session$setInputs(start=1)
    expect_equal(reviewed_count(),0)
    session$setInputs(confirm=1,save=1)
    latest<-get_configuration(x$repo,utils::tail(list_configurations(x$repo,x$f$v$version_id)$config_id,1))
    expect_equal(latest$revision,4)
    expect_equal(unit_source_mappings(latest)[[1]]$source$position,2)
  })
})

test_that("review edits cannot save a unit column as another selected measurement", {
  x<-unit_fixture("a,b\n1,2\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="role-collision",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id,values=c("0","1"));session$setInputs(start=1)
    p<-prefix(current_item());do.call(session$setInputs,stats::setNames(list("column","1"),paste0(p,c("kind","column_position"))))
    session$setInputs(save=1)
    expect_equal(nrow(list_configurations(x$repo,x$f$v$version_id)),1)
    expect_match(local$notice,"unit column",ignore.case=TRUE)
  })
})

test_that("wide to long replacement preserves untouched shared fields and original revisions", {
  x<-unit_fixture("a,b,type,unit\n1,2,length,mm\n3,4,weight,g\n")
  m<-new_unit_source_mapping(x$table,c(0,1),list(kind="manual",expression="mm",reference="Original protocol"),confirmation=unit_confirm())
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=saved,token="scope-transition",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("long","0","2","column","3"),paste0(p,c("layout","long_value","type_column","long_kind","long_unit"))))
    session$setInputs(start=1,confirm=1,next_measure=1);session$setInputs(confirm=2,save=1)
    latest<-get_configuration(x$repo,utils::tail(list_configurations(x$repo,x$f$v$version_id)$config_id,1))
    maps<-unit_source_mappings(latest)
    expect_length(maps,3)
    result<-resolve_unit_sources(x$table,maps,x$preparation$tables)
    expect_equal(result$records$unit_expression[result$records$value_position==0],c("mm","g"))
    expect_equal(result$records$unit_expression[result$records$value_position==1],c("mm","mm"))
    expect_true(all(lengths(result$evidence)==1L))
    expect_length(unit_source_mappings(get_configuration(x$repo,saved$config_id)),1)
  })
})

test_that("changing the type role uses the new column even when type labels overlap", {
  x<-unit_fixture("typeA,typeB,value,unit\nlength,weight,1,mm\nweight,length,2,g\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="type-role-change",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("long","2","0","column","3"),paste0(p,c("layout","long_value","type_column","long_kind","long_unit"))))
    session$setInputs(start=1,confirm=1)
    session$setInputs(edit_pairings=1);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("1"),paste0(p,"type_column")))
    session$setInputs(start=2)
    expect_true(all(vapply(local$items,function(i)i$scope$type_position==1,logical(1))))
    length_item<-Filter(function(i)i$scope$type_value=="length",local$items)[[1]]
    m<-mapping_for(length_item)
    expect_equal(resolve_unit_sources(x$table,list(m))$records$row_number,2)
    expect_equal(reviewed_count(),0)
  })
})

test_that("invalid pairing edits and reversion do not revive confirmation", {
  x<-unit_fixture("value,unit\n1,mm\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="invalid-revert",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("wide","0","column","1"),paste0(p,c("layout","values","wide_kind_0","wide_unit_0"))))
    session$setInputs(start=1,confirm=1)
    session$setInputs(edit_pairings=1);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list(""),paste0(p,"wide_unit_0")))
    expect_equal(reviewed_count(),0)
    do.call(session$setInputs,stats::setNames(list("1"),paste0(p,"wide_unit_0")))
    session$setInputs(start=2)
    expect_equal(reviewed_count(),0)
  })
})

test_that("abandoned setup supersessions cannot remove a field omitted from the final plan", {
  x<-unit_fixture("a,b,type,unit\n1,2,length,mm\n3,4,weight,g\n")
  a<-new_unit_source_mapping(x$table,0,list(kind="manual",expression="mm",reference="A"),confirmation=unit_confirm());a$setup_layout<-"wide"
  b<-new_unit_source_mapping(x$table,1,list(kind="manual",expression="g",reference="B"),confirmation=unit_confirm());b$setup_layout<-"wide"
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(a,b),1,"tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=saved,token="abandoned-setup",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("long","0","2","column","3"),paste0(p,c("layout","long_value","type_column","long_kind","long_unit"))))
    session$setInputs(start=1,edit_pairings=1);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("wide","1","manual"),paste0(p,c("layout","values","wide_kind_1"))))
    session$setInputs(start=2,save=1)
    cfg<-get_configuration(x$repo,utils::tail(list_configurations(x$repo,x$f$v$version_id)$config_id,1))
    kept<-unit_source_mappings(cfg)
    expect_length(kept,2)
    expect_true(any(vapply(kept,function(m)identical(m$mapping_id,a$mapping_id),logical(1))))
    expect_equal(Filter(function(m)identical(m$mapping_id,b$mapping_id),kept)[[1]]$source$expression,"g")
  })
})

test_that("archive member visits cannot reuse cached source inputs or reviewer provenance", {
  x<-unit_fixture("length_mm\n12\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="header",expression="mm"),confirmation=unit_confirm())
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=saved,token="member-visits",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id,values="0");session$setInputs(start=1)
    old_prefix<-prefix(current_item())
    do.call(session$setInputs,stats::setNames(list("m"),paste0(old_prefix,"header_expression")))
    prep<-local$preparation;other<-x$table;other$table_id<-paste0(x$table$resource_id,":other")
    other$schema<-new_validation_table(other$version_id,other$resource_id,c("length_mm"),"other")
    prep$tables<-c(prep$tables,list(other));local$preparation<-prep
    session$setInputs(table=other$table_id);session$setInputs(start=2)
    session$setInputs(table=x$table$table_id);session$setInputs(start=3)
    expect_false(identical(prefix(current_item()),old_prefix))
    expect_equal(collect_item(current_item())$source$expression,"mm")
    expect_equal(reviewed_count(),1)
  })
})

test_that("clearing a restored measurement-type subset selects all types", {
  x<-unit_fixture("type,value,unit\nlength,1,mm\nweight,2,g\n,3,kg\n")
  m<-new_unit_source_mapping(x$table,1,list(kind="column",position=2),scope=list(type_position=0,type_value="length"),confirmation=unit_confirm());m$setup_layout<-"long"
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=saved,token="clear-type-subset",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list(list(values=character())),paste0(p,"type_keys_0_selection")))
    session$setInputs(start=1)
    expect_length(local$items,3)
    expect_setequal(vapply(local$items,function(i)i$scope$type_value,character(1)),c("length","weight",""))
  })
})

test_that("pairing selectors render their bound roles and explicit empty-selection state", {
  x<-unit_fixture("type,value,unit\nlength,1,mm\n,2,g\n")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=x$f$cfg,token="render-pairing",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id)
    expect_match(output$field_selection$html,"Dataset layout",fixed=TRUE)
    expect_match(output$wide_values$html,"values_selection",fixed=TRUE)
    p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list("long","1","0","column","2"),paste0(p,c("layout","long_value","type_column","long_kind","long_unit"))))
    expect_match(output$type_selection$html,"(blank measurement type)",fixed=TRUE)
    expect_match(output$type_selection$html,"type_keys_0_selection",fixed=TRUE)
    expect_match(output$pairing_preview,"mm",fixed=TRUE)
  })
})

test_that("changing type columns does not reinterpret an old ordinal type subset", {
  x<-unit_fixture("typeA,typeB,value,unit\nlength,weight,1,mm\nweight,length,2,g\n")
  m<-new_unit_source_mapping(x$table,2,list(kind="column",position=3),scope=list(type_position=0,type_value="length"),confirmation=unit_confirm());m$setup_layout<-"long"
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=saved,token="type-key-binding",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list(list(values="1"),"1"),paste0(p,c("type_keys_0_selection","type_column"))))
    expect_length(collect_setup()$measurements,2)
  })
})

test_that("reviewing a type subset preserves saved associations for unselected types", {
  x<-unit_fixture("type,value,unit\nlength,1,mm\nweight,2,g\n")
  maps<-lapply(c("length","weight"),function(type){m<-new_unit_source_mapping(x$table,1,list(kind="column",position=2),
    scope=list(type_position=0,type_value=type),confirmation=unit_confirm());m$setup_layout<-"long";m})
  saved<-save_unit_information(x$repo,x$f$v$version_id,maps,1,"tester")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,config=saved,token="preserve-types",workspace_revision=0L))
  shiny::testServer(unit_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx())),{
    session$setInputs(prepare=1,table=x$table$table_id);p<-setup_prefix()
    do.call(session$setInputs,stats::setNames(list(list(values="1"),list(values="1")),paste0(p,c("type_keys_selection","type_keys_0_selection"))))
    session$setInputs(start=1,save=1)
    latest<-get_configuration(x$repo,utils::tail(list_configurations(x$repo,x$f$v$version_id)$config_id,1))
    expect_length(local$items,1)
    expect_length(unit_source_mappings(latest),2)
    expect_setequal(vapply(unit_source_mappings(latest),function(m)m$scope$type_value,character(1)),c("length","weight"))
  })
})
