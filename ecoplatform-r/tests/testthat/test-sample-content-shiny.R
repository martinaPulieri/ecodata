test_that("automatic sample setup derives content and ignores hidden custom range state", {
  repo<-new_test_repo();path<-tempfile(fileext=".csv")
  utils::write.table(sample_data(),path,sep=",",quote=TRUE,row.names=FALSE)
  f<-full_fixture(repo,path);request<-prepare_date_information(repo,f$v$version_id,f$cfg$config_id,families="duplicate_check")
  shiny::testServer(workspace_server,args=list(repo=repo,duplicate_settings=workspace_scientific_duplicates),{
    session$setInputs(resource=f$v$resource_ids[1],config=f$cfg$config_id)
    session$setInputs(form_context=current_context()$token,validation_families="duplicate_check")
    date_information$local$request<-request;date_information$local$status<-"ready";session$flushReact()
    session$setInputs(sd_table=request$preparation$tables[[1]]$table_id)
    p<-scientific_duplicate_input_prefix(current_context()$token,input$sd_table)
    vals<-list(profile="abundance",layout="wide",coordinate_type="projected",replica_presence="columns",
      date="1",location="2",replica="3",unit="4",easting="5",northing="6",record_ids="0",
      constant_crs="Gauss Boaga",constant_unit="",assess_conflicts=TRUE,confirmed=FALSE)
    do.call(session$setInputs,stats::setNames(vals,paste0(p,names(vals))))
    expect_match(output$scientific_duplicate_fields$html,"Sample context + all remaining content",fixed=TRUE)
    # Build an unacknowledged custom update, then switch to automatic mode.
    custom<-list(content_mode="selected_fields",values="7",range_first="7",range_last="8",range_apply=1)
    do.call(session$setInputs,stats::setNames(custom,paste0(p,names(custom))))
    do.call(session$setInputs,stats::setNames(list("all_remaining"),paste0(p,"content_mode")))
    expect_false(grepl("Taxon abundance columns",output$scientific_duplicate_fields$html,fixed=TRUE))
    expect_match(output$sample_content_preview$html,"4 remaining content columns",fixed=TRUE)
    expect_match(output$sample_content_preview$html,"unused",fixed=TRUE)
    do.call(session$setInputs,stats::setNames(list(TRUE),paste0(p,"confirmed")))
    d<-state$scientific_duplicate_collect()$declarations[[1]]
    expect_equal(d$content_mode,"all_remaining")
    expect_equal(d$columns$values,7:10)
    expect_equal(d$record_id_columns,0)
    expect_equal(nrow(list_configurations(repo,f$v$version_id)),1L)
    do.call(session$setInputs,stats::setNames(list("selected_fields"),paste0(p,"content_mode")))
    expect_error(state$scientific_duplicate_collect(),"confirm|updating|changed",ignore.case=TRUE)
  })
})
