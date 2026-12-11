test_that("preserved check selections remount on a new configuration context", {
  for(families in list("geography",c("duplicate_check","duplicates"))){
    shiny::testServer(function(input,output,session){
      context<-shiny::reactiveVal(list(token="first"))
      active<-validation_information_section(input,shiny::reactive(context()),families)
    },{
      session$setInputs(validation_families=families[[1]])
      expect_true(active())
      context(list(token="second"));session$flushReact()
      expect_true(active())
      session$setInputs(validation_families=character())
      context(list(token="third"));session$flushReact()
      expect_false(active())
    })
  }
})
