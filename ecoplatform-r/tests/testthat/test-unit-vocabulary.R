test_that("offline QUDT recognises symbols and multilingual labels without editing expressions", {
  c<-qudt_catalogue()
  for(expr in c("mm","Millimetro","millimetre")){
    r<-match_qudt_unit(expr,c)
    expect_equal(r$status,"listed")
    expect_equal(r$candidates,"http://qudt.org/vocab/unit/MilliM")
    expect_equal(r$expression,expr)
  }
  expect_equal(match_qudt_unit("\u00b0C",c)$candidates,"http://qudt.org/vocab/unit/DEG_C")
  expect_equal(match_qudt_unit("unit:MilliM",c)$status,"listed")
  expect_equal(match_qudt_unit("https://qudt.org/vocab/unit/MilliM",c)$status,"listed")
  expect_gt(nrow(c$units),2000)
  expect_true(all(c("language","kind","text","uri")%in%names(c$terms)))
  expect_equal(match_qudt_unit("",c)$status,"missing")
  expect_equal(match_qudt_unit("local_scale_A_984",c)$status,"not_found")
  expect_true(any(search_qudt_units("millimetre",c)$uri=="http://qudt.org/vocab/unit/MilliM"))
})

test_that("case changes and fuzzy matches are suggestions and collisions remain ambiguous", {
  c<-list(manifest=list(version="test"),
    units=data.frame(uri=c("u:a","u:b","u:c"),label=c("Alpha","Beta","Gamma"),symbol=c("mL","x","x"),deprecated=c(FALSE,FALSE,TRUE),replacement=c("","","u:b")),
    terms=data.frame(uri=c("u:a","u:b","u:c","u:a"),text=c("mL","x","x","Millilitre"),kind=c("symbol","symbol","symbol","label"),language=c("","","","en")))
  r<-match_qudt_unit("ml",c)
  expect_equal(r$status,"not_found");expect_true("u:a"%in%r$suggestions)
  expect_equal(match_qudt_unit("x",c)$status,"ambiguous")
  expect_equal(match_qudt_unit("x",c)$candidates,c("u:b","u:c"))
  expect_equal(match_qudt_unit("Millilitr",c)$status,"not_found")
  expect_true("u:a"%in%match_qudt_unit("Millilitr",c)$suggestions)
  expect_true(match_qudt_unit("u:c",c)$deprecated)
})

test_that("vocabulary checks include every scoped row and keep missing evidence separate", {
  x<-unit_fixture("type,value,unit\na,1,mm\na,2,mm\na,3,mm\na,4,mm\na,5,mm\na,6,local_scale_A_984\nb,7,cm\na,8,\n")
  m<-new_unit_source_mapping(x$table,1,list(kind="column",position=2),scope=list(type_position=0,type_value="a"))
  before<-serialize(x$table,NULL)
  r<-check_unit_vocabulary(x$table,m)
  expect_equal(r$coverage$rows,7)
  expect_equal(vapply(r$expressions,`[[`,numeric(1),"rows"),c(5,1,1))
  expect_equal(vapply(r$expressions,`[[`,character(1),"status"),c("listed","not_found","missing"))
  expect_identical(serialize(x$table,NULL),before)
  expect_false(r$values_converted)
  expect_false(r$consistency_checked)
})

test_that("legacy interpretations stay separate from original data and source changes invalidate their use", {
  x<-unit_fixture("value,unit\n<0.5 mg/L,local_scale_A_984\n")
  m<-new_unit_source_mapping(x$table,0,list(kind="column",position=1),confirmation=unit_confirm())
  r<-check_unit_vocabulary(x$table,m,decisions=list(list(expression="local_scale_A_984",action="custom",description="Protocol A: one score point")))
  expect_equal(r$expressions[[1]]$classification,"custom")
  expect_equal(r$expressions[[1]]$status,"not_found")
  m$vocabulary_review<-r
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  kept<-unit_source_mappings(saved)[[1]]
  expect_equal(kept$vocabulary_review$expressions[[1]]$classification,"custom")
  expect_true(verify_input(x$repo,x$f$v$version_id)$ok)
  expect_equal(read_validation_tables(x$repo,x$f$v$version_id,saved$config_id)$tables[[1]]$data[[1]],"<0.5 mg/L")
  expect_error(check_unit_vocabulary(x$table,m,decisions=list(list(expression="local_scale_A_984",action="custom",description=""))),"description")
  expect_error(check_unit_vocabulary(x$table,m,decisions=list(list(expression="local_scale_A_984",action="select",uri="https://example.org/unit"))),"QUDT")
  stale<-m;stale$source<-list(kind="manual",expression="mm",reference="Changed protocol")
  changed<-save_unit_information(x$repo,x$f$v$version_id,list(stale),2,"tester")
  expect_equal(unit_vocabulary_decisions(unit_source_mappings(changed)[[1]]),list())
})

test_that("header drafts save without claiming a unit absent from their original header", {
  x<-unit_fixture("Oxygen (mg/l)\n0.5\n")
  draft<-new_unit_source_mapping(x$table,0,list(kind="header",expression="mg/L"))
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(draft),1,"tester")
  expect_equal(unit_source_mappings(saved)[[1]]$confirmation$state,"suggested")
  expect_error(new_unit_source_mapping(x$table,0,list(kind="header",expression="mg/L"),confirmation=unit_confirm()),"Oxygen.*mg/l")
})

test_that("service-bound metadata decisions reopen against the same source evidence", {
  x<-unit_fixture("field,unit\nvalue,local_scale_A_984\n")
  source<-list(kind="metadata",table_id=x$table$table_id,row=1,unit_position=1,reference="Registered dictionary")
  m<-new_unit_source_mapping(x$table,0,source,confirmation=unit_confirm())
  m$vocabulary_review<-check_unit_vocabulary(x$table,m,x$preparation$tables,
    list(list(expression="local_scale_A_984",action="custom",description="Protocol scale")))
  saved<-save_unit_information(x$repo,x$f$v$version_id,list(m),1,"tester")
  original<-unit_source_mappings(saved)[[1]]
  projected<-new_unit_source_mapping(x$table,0,source,confirmation=unit_confirm())
  r<-project_unit_vocabulary_review(x$table,original,projected,x$preparation$tables)
  expect_equal(r$expressions[[1]]$classification,"custom")
})
