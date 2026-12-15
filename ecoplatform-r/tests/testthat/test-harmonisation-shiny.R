test_that("workspace removals prune selected datasets and update the count", {
  repo<-new_test_repo();a<-cleaning_fixture(repo);b<-cleaning_fixture(repo)
  shiny::testServer(harmonisation_selection_server,args=list(repo=repo,navigate=function(page)NULL),{
    choices<-lapply(inventory(),function(g)list(dataset_id=g$dataset_id,version_id=g$versions[[1]]$version_id,selected=TRUE))
    session$setInputs(choices=list(choices=choices))
    expect_length(model()$selected,2L)
    set_workspace_state(repo,a$v$version_id,"removed",0L,"remove-first","tester")
    session$elapse(1600);session$flushReact()
    expect_length(model()$display,1L)
    expect_length(model()$selected,1L)
    expect_equal(model()$selected[[1]]$dataset_id,b$v$dataset_id)
    expect_match(output$selection_summary$html,"1 dataset selected",fixed=TRUE)
    expect_match(output$continue_action$html,"Continue with 1 dataset",fixed=TRUE)
    expect_false(a$v$dataset_id%in%vapply(state$choices,`[[`,character(1),"dataset_id"))
    set_workspace_state(repo,b$v$version_id,"removed",0L,"remove-last","tester")
    session$elapse(1600);session$flushReact()
    expect_length(model()$display,0L)
    expect_length(model()$selected,0L)
    expect_false(model()$ready)
    expect_match(output$selection_summary$html,"0 datasets selected",fixed=TRUE)
    expect_match(output$dataset_list$html,"No registered datasets",fixed=TRUE)
    expect_match(output$continue_action$html,"disabled",fixed=TRUE)
    set_workspace_state(repo,a$v$version_id,"active",1L,"restore-first","tester")
    session$elapse(1600);session$flushReact()
    expect_length(model()$display,1L)
    expect_length(model()$selected,0L)
  })
})

test_that("removing a chosen cleaned version leaves its active sibling unselected", {
  repo<-new_test_repo();f<-cleaning_fixture(repo)
  child<-apply_whitespace_cleaning(repo,cleaning_test_preview(repo,f),"tester","remove-chosen-child")
  execute_validation_run(repo$root,child$operation_id,"test")
  shiny::testServer(harmonisation_selection_server,args=list(repo=repo,navigate=function(page)NULL),{
    session$setInputs(choices=list(choices=list(list(dataset_id=f$v$dataset_id,version_id=child$version_id,selected=TRUE))))
    set_workspace_state(repo,child$version_id,"removed",0L,"remove-child","tester")
    session$elapse(1600);session$flushReact()
    expect_length(model()$selected,0L)
    expect_length(model()$display,1L)
    expect_equal(model()$display[[1]]$version$version_id,f$v$version_id)
    expect_false(child$version_id%in%vapply(groups()[[1]]$versions,`[[`,character(1),"version_id"))
  })
})

test_that("Continue saves multiple datasets and opens the separate Harmonisation page", {
  repo<-new_test_repo();a<-cleaning_fixture(repo);b<-cleaning_fixture(repo,'id,value\n001,1\n')
  navigation<-character()
  shiny::testServer(harmonisation_selection_server,args=list(repo=repo,
    navigate=function(page)navigation<<-c(navigation,page)),{
    expect_false(model()$ready)
    groups<-inventory()
    choices<-lapply(groups,function(g)list(dataset_id=g$dataset_id,version_id=g$versions[[1]]$version_id,selected=TRUE))
    # Apply the same conversion as a real browser event, rather than relying on
    # testServer's direct R inputs (which preserve unnamed lists unchanged).
    session$setInputs(choices=shiny:::applyInputHandler("choices",list(choices=choices),NULL))
    expect_equal(length(model()$selected),2L)
    expect_match(output$continue_action$html,"Continue with 2 datasets")
    token<-model()$token
    session$setInputs(continue=list(token=token,request_id=action_request()))
    expect_equal(navigation,"harmonisation")
    expect_length(state$receipt$inputs,2L)
    expect_match(output$selected_inputs$html,"Synthetic|Whitespace cleaning")
    session$setInputs(change=1)
    expect_equal(navigation,c("harmonisation","selection"))
    expect_equal(length(model()$selected),2L)
    session$setInputs(continue=list(token="old-click",request_id=action_request()))
    expect_equal(length(navigation),2L)
    expect_match(state$notice,"changed")
  })
})

test_that("pending versions are visible but block Continue without silently excluding the dataset", {
  repo<-new_test_repo();a<-cleaning_fixture(repo)
  child<-apply_whitespace_cleaning(repo,cleaning_test_preview(repo,a),"tester","pending-child")
  navigation<-NULL
  shiny::testServer(harmonisation_selection_server,args=list(repo=repo,navigate=function(page)navigation<<-page),{
    session$setInputs(choices=list(choices=list(list(dataset_id=a$v$dataset_id,version_id=child$version_id,selected=TRUE))))
    expect_false(model()$ready)
    expect_equal(length(model()$selected),1L)
    session$setInputs(continue=list(token=model()$token,request_id=action_request()))
    expect_null(navigation)
    expect_null(latest_harmonisation_selection(repo,"local-reviewer"))
    expect_match(output$dataset_list$html,"Cleaning round 1")
  })
})

test_that("returning to an earlier dataset set creates a new latest receipt", {
  repo<-new_test_repo();cleaning_fixture(repo);cleaning_fixture(repo)
  shiny::testServer(harmonisation_selection_server,args=list(repo=repo,navigate=function(page)NULL),{
    both<-lapply(inventory(),function(g)list(dataset_id=g$dataset_id,version_id=g$versions[[1]]$version_id,selected=TRUE))
    session$setInputs(choices=list(choices=both))
    session$setInputs(continue=list(token=model()$token,request_id=action_request()))
    first<-state$receipt$selection_id
    one<-both;one[[2]]$selected<-FALSE
    session$setInputs(choices=list(choices=one))
    session$setInputs(continue=list(token=model()$token,request_id=action_request()))
    expect_length(latest_harmonisation_selection(repo,"local-reviewer")$inputs,1L)
    session$setInputs(choices=list(choices=both))
    session$setInputs(continue=list(token=model()$token,request_id=action_request()))
    expect_length(latest_harmonisation_selection(repo,"local-reviewer")$inputs,2L)
    expect_false(identical(state$receipt$selection_id,first))
  })
})

test_that("a new Continue after successful handoff checks source integrity again", {
  repo<-new_test_repo();f<-cleaning_fixture(repo);navigation<-character()
  shiny::testServer(harmonisation_selection_server,args=list(repo=repo,navigate=function(page)navigation<<-c(navigation,page)),{
    g<-inventory()[[1]]
    session$setInputs(choices=list(choices=list(list(dataset_id=g$dataset_id,version_id=g$versions[[1]]$version_id,selected=TRUE))))
    session$setInputs(continue=list(token=model()$token,request_id=action_request()))
    receipt<-state$receipt$selection_id
    writeBin(charToRaw("corrupt"),get_input(repo,f$v$version_id)$resources$owned_path[1])
    session$setInputs(continue=list(token=model()$token,request_id=action_request()))
    expect_equal(navigation,"harmonisation")
    expect_match(state$notice,"integrity")
    expect_equal(state$receipt$selection_id,receipt)
  })
})

test_that("saved selection restores exact versions and escapes source names", {
  repo<-new_test_repo();f<-cleaning_fixture(repo)
  g<-harmonisation_inventory(repo)[[1]]
  receipt<-save_harmonisation_selection(repo,list(g$versions[[1]]),"local-reviewer","restore-choice")
  shiny::testServer(harmonisation_selection_server,args=list(repo=repo,navigate=function(page)NULL),{
    expect_equal(model()$selected[[1]]$version_id,f$v$version_id)
    expect_equal(state$receipt$selection_id,receipt$selection_id)
    expect_match(output$continue_action$html,"Continue with 1 dataset")
  })
})

test_that("dataset selection is the final workflow tab and Harmonisation contains selected inputs", {
  doc<-xml2::read_html(as.character(workspace_ui()))
  tabs<-xml2::xml_find_all(doc,"//*[@id='workspace-view']/li/a")
  expect_equal(xml2::xml_text(tabs),c("Configuration","Validation","Results","Cleaning","Dataset selection","History"))
  panel<-xml2::xml_find_first(doc,"//*[@data-value='harmonisation' and contains(@class,'tab-pane')]")
  expect_length(xml2::xml_find_all(panel,".//*[@id='workspace-handoff-selected_inputs']"),1L)
  expect_length(xml2::xml_find_all(panel,".//*[@id='workspace-handoff-change']"),1L)
})
