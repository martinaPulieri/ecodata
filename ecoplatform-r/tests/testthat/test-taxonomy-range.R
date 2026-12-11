test_that("reapplying an unchanged range and clearing an empty selection can be confirmed", {
  x<-unit_fixture("id,Quercus robur,Pinus pinea\n1,0,0\n")
  req<-prepare_date_information(x$repo,x$f$v$version_id,x$f$cfg$config_id,families="taxonomy")
  ctx<-shiny::reactiveVal(list(version_id=x$f$v$version_id,resource_id=x$table$resource_id,
    config=x$f$cfg,resource=list(original_name="headers.csv"),token="tax-range",workspace_revision=0L))
  shiny::testServer(taxonomy_information_server,args=list(repo=x$repo,current_context=shiny::reactive(ctx()),
    prepared_request=shiny::reactive(req),enabled=shiny::reactive(TRUE)),{
    session$setInputs(table=x$table$table_id,source_mode="headers",name_columns=c("1","2"),metadata_columns="0",
      precision="mixed",compare_spellings=FALSE,range_first="0",range_last="2")
    session$setInputs(apply_range=list(signature=signature(),nonce=1))
    session$setInputs(confirm=list(signature=signature(),nonce=1))
    expect_equal(unlist(collect()$mappings[[1]]$name_positions),c(1,2))
    session$setInputs(name_columns=character())
    session$setInputs(clear=list(signature=signature(),nonce=2))
    session$setInputs(name_columns="1")
    session$setInputs(confirm=list(signature=signature(),nonce=2))
    expect_equal(unlist(collect()$mappings[[1]]$name_positions),1)
    expect_equal(input$metadata_columns,"0")
  })
})
