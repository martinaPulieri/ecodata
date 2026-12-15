test_that("reading dropdowns group suggestions and retain every manual option", {
  local_workspace_tasks()
  expect_true(exists("parser_dropdown_choices",mode="function"))
  if(!exists("parser_dropdown_choices",mode="function"))return()
  d<-list(encoding=list(status="compatible",candidates=list("windows-1252","latin1")),
    delimiter=list(status="incompatible",value=",",suggested=";",candidates=list(list(value=";",consistent=TRUE))),
    decimal_mark=list(status="mixed",counts=list(comma=9L,dot=1L,ambiguous=0L)))
  encoding<-parser_dropdown_choices("encoding",d)
  expect_named(encoding,c("Suggested encodings","Other encodings"))
  expect_equal(unname(unlist(encoding[[1]])),c("windows-1252","latin1"))
  expect_setequal(unname(unlist(encoding)),c("UTF-8","windows-1252","latin1","UTF-16LE","UTF-16BE"))
  expect_equal(unname(unlist(parser_dropdown_choices("delimiter",d)[[1]])),";")
  expect_equal(unname(unlist(parser_dropdown_choices("decimal_mark",d)[[1]])),c(",","."))
  expect_equal(length(unlist(parser_dropdown_choices("quote",d))),2L)
  expect_equal(length(unique(unlist(encoding))),5L)
  unsupported<-list(encoding=list(status="unsupported",value="UTF-32LE"),parser=default_parser("sample.csv"),
    message="UTF-32 BOM detected; this encoding is not supported.")
  expect_match(as.character(parser_dropdown_help("encoding",unsupported,unsupported$parser)),"UTF-32",fixed=TRUE)
})

test_that("parser form uses grouped suggestions without a separate suggestion box", {
  local_workspace_tasks()
  repo<-new_test_repo();path<-tempfile(fileext=".txt")
  writeBin(iconv('name;value\ncaf\u00e9;"1,5"\nplain;"2,6"\n',from="UTF-8",to="windows-1252",toRaw=TRUE)[[1]],path)
  v<-register_uploaded_inputs(repo,data.frame(name="legacy.txt",size=file.info(path)$size,type="",datapath=path),"Dropdown","tester")
  rid<-v$resource_ids[1]
  shiny::testServer(workspace_server,args=list(repo=repo),{
    session$setInputs(resource=rid,config=v$config_id)
    html<-output$parser_form$html;doc<-xml2::read_html(html)
    encoding<-xml2::xml_find_first(doc,"//select[contains(@id,'encoding')]")
    expect_equal(xml2::xml_attr(xml2::xml_find_all(encoding,"./optgroup"),"label"),c("Suggested encodings","Other encodings"))
    expect_equal(xml2::xml_attr(xml2::xml_find_first(encoding,".//option[@selected]"),"value"),"UTF-8")
    expect_length(xml2::xml_find_all(doc,"//table|//*[contains(@class,'alert') and contains(.,'Automatic detection')]"),0L)
    session$setInputs(form_context=current_context()$token,encoding="latin1",delimiter=";",decimal_mark=".",quote='"',detect=1)
    doc<-xml2::read_html(output$parser_form$html)
    expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//select[contains(@id,'encoding')]//option[@selected]"),"value"),"latin1")
    expect_equal(xml2::xml_attr(xml2::xml_find_first(doc,"//select[contains(@id,'decimal_mark')]//option[@selected]"),"value"),".")
    expect_equal(nrow(list_configurations(repo,v$version_id)),1L)
  })
})
