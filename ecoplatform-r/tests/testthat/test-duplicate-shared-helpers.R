test_that("generic comparison helpers preserve positional and saved-context contracts",{
  t<-list(parser=list(delimiter=","),header_present=TRUE,record_separator="\n")
  expect_identical(duplicate_reading_hash(t),hash_text(json_text(t)))
  changed<-t;changed$parser$delimiter<-";"
  expect_false(identical(duplicate_reading_hash(t),duplicate_reading_hash(changed)))
  expect_equal(duplicate_column_range(5,"1","3")$selected,1:3)
  expect_equal(duplicate_column_range(5,"1","3",2L)$excluded,2L)
  expect_error(duplicate_column_range(5,"3","1"),"before")
})
test_that("generic result formatting works for current and historical members",{
  r<-list(headers=list("id","value"),comparison=list(columns=list(values=1L)),
    original_rows=list(list("a","0"),list("b","0")),row_numbers=list(1L,2L))
  expect_match(duplicate_member_values_display(r),'value="0"',fixed=TRUE)
  expect_match(duplicate_column_display(r,1L),"[2] value",fixed=TRUE)
  expect_equal(duplicate_precision_label(list(contract_version="user-duplicate-group-1.0")),"Exact selected values")
  expect_equal(duplicate_precision_label(list(family="scientific_duplicates")),"Not recorded (historical run)")
})
