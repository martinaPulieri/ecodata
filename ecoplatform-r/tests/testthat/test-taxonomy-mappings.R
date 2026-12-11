test_that("taxonomy mappings bind original headers and explicit precision", {
  x<-unit_fixture("id,name,genus\n1,Quercus robur,Quercus\n")
  m<-new_taxonomy_mapping(x$table,"names","values",1,genus_position=2,confirmed=TRUE)
  expect_equal(m$precision,"mixed");expect_false(m$compare_spellings)
  expect_equal(m$table$headers,x$table$schema$headers)
  expect_true(taxonomy_mapping_matches(x$table,m))
  expect_error(new_taxonomy_mapping(x$table,"names","values",c(0,1)),"one")
  expect_error(new_taxonomy_mapping(x$table,"names","headers",1,rank_position=2),"headers")
  expect_error(new_taxonomy_mapping(x$table,"names","values",99),"position|outside")
  expect_error(new_taxonomy_mapping(x$table,"names","values",1,genus_position=1),"different")
  expect_length(taxonomy_mappings(x$f$cfg),0)
  m2<-m;m2$table$headers[[2]]<-"other";expect_false(taxonomy_mapping_matches(x$table,m2))
  t<-x$table;t$schema<-new_validation_table(t$schema$version_id,t$schema$resource_id,c("same","same",""))
  h<-new_taxonomy_mapping(t,"headers","headers",c(0,1,2),confirmed=TRUE)
  expect_equal(unlist(h$name_positions),0:2)
  expect_equal(h$table$headers,list("same","same",""))
  t$header_present<-FALSE;expect_error(new_taxonomy_mapping(t,"headers","headers",0),"header")
})

test_that("taxonomy drafts are confirmed source bound and stale on parser change", {
  x<-unit_fixture("id,name\n1,Quercus robur\n")
  draft<-list(config_id=x$f$cfg$config_id,config_hash=x$f$cfg$context_hash,
    workspace_revision=x$preparation$workspace_revision,preparation=x$preparation,
    mappings=list(new_taxonomy_mapping(x$table,"names","values",1,confirmed=TRUE)))
  metadata<-taxonomy_draft_metadata(x$repo,x$f$cfg,draft,"tester")
  cfg<-save_configuration(x$repo,x$f$v$version_id,parsers=x$f$cfg$parsers,metadata=metadata,
    expected_revision=1,actor_id="tester")
  expect_equal(taxonomy_mappings(cfg)[[1]]$actor_id,"tester")
  expect_error(taxonomy_draft_metadata(x$repo,cfg,draft,"tester"),"context")
  draft$mappings[[1]]$confirmed<-FALSE
  expect_error(taxonomy_draft_metadata(x$repo,x$f$cfg,draft,"tester"),"confirm")
  p<-cfg$parsers;p[[1]]$decimal_mark<-","
  changed<-save_configuration(x$repo,x$f$v$version_id,parsers=p,metadata=cfg$metadata,
    expected_revision=2,actor_id="tester")
  expect_equal(taxonomy_mappings(changed)[[1]]$state,"stale")
})
