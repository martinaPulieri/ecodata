test_that("wide Shiny setup collects replicas and invalidates changes before saving", {
  repo<-new_test_repo();path<-tempfile(fileext=".csv")
  utils::write.table(wide_data(),path,sep=",",quote=TRUE,row.names=FALSE)
  f<-full_fixture(repo,path);request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    session$setInputs(form_context=current_context()$token,validation_families="duplicate_check")
    date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
    session$setInputs(sd_table=request$preparation$tables[[1]]$table_id)
    p<-scientific_duplicate_input_prefix(current_context()$token,input$sd_table)
    vals<-list(profile="abundance",layout="wide",content_mode="selected_fields",coordinate_type="projected",replica_presence="columns",
      date="1",location="2",replica="3",unit="4",easting="5",northing="6",values=c("7","8"),
      record_ids="0",constant_crs="Gauss Boaga",constant_unit="",assess_conflicts=TRUE,confirmed=FALSE)
    do.call(session$setInputs,stats::setNames(vals,paste0(p,names(vals))))
    html<-output$scientific_duplicate_fields$html
    expect_match(html,"Taxon abundance columns",fixed=TRUE)
    expect_match(html,"Replica fields",fixed=TRUE)
    expect_match(html,"Projected X",fixed=TRUE)
    expect_false(grepl("Scientific name (one column)",html,fixed=TRUE))
    do.call(session$setInputs,stats::setNames(list(TRUE),paste0(p,"confirmed")))
    draft<-state$scientific_duplicate_collect()
    expect_equal(draft$declarations[[1]]$layout,"wide")
    expect_equal(draft$declarations[[1]]$columns$replica,3)
    do.call(session$setInputs,stats::setNames(list("2"),paste0(p,"replica")))
    expect_error(state$scientific_duplicate_collect(),"confirm|changed",ignore.case=TRUE)
    expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
    expect_equal(nrow(list_validation_runs(repo)),0L)
  })
})
test_that("wide conflict display prioritizes differing taxon columns beyond the first twenty", {
  headers<-c("id","date","place","replica","unit",paste0("Taxon",seq_len(30)))
  comp<-list(layout="wide",record_id_columns=list(0L),columns=list(date=1L,location=2L,replica=3L,unit=4L,values=5:34))
  record<-list(comparison=comp,headers=as.list(headers),differing_columns=list(34L),row_numbers=list(1L,2L),
    original_rows=list(as.list(rep("1",35)),as.list(rep("2",35))))
  expect_match(scientific_duplicate_original_display(record),"Taxon30",fixed=TRUE)
  expect_match(scientific_duplicate_original_display(record),"id=",fixed=TRUE)
})
