test_that("highlighting whitespace does not insert line breaks into original values", {
  visible<-xml2::read_html(as.character(shiny::tags$table(shiny::tags$tbody(shiny::tags$tr(
    shiny::tags$td(cleaning_original_value_ui("  North Sea ",TRUE)))))),options=c("RECOVER","NONET"))
  expect_identical(xml2::xml_text(xml2::xml_find_first(visible,"//code")),"··North·Sea·")
  plain<-xml2::read_html(as.character(cleaning_original_value_ui("  North Sea ",FALSE)),options=c("RECOVER","NONET"))
  expect_identical(xml2::xml_text(xml2::xml_find_first(plain,"//code")),"  North Sea ")
})

test_that("highlighted source values cannot become executable markup", {
  doc<-xml2::read_html(as.character(cleaning_original_value_ui(" <script>alert(1)</script> ",TRUE)))
  expect_length(xml2::xml_find_all(doc,"//script"),0L)
  expect_identical(xml2::xml_text(xml2::xml_find_first(doc,"//code")),"·<script>alert(1)</script>·")
})
