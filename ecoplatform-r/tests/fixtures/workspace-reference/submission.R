# Preserved persistence statements from the pre-background Run checks observer.
# Only bindings formerly supplied by browser collection are provided here.
reference_workspace_submission<-function(repo,request){
  ctx<-request$context;families<-request$families;declarations<-request$declarations
  geography<-request$geography;user_duplicates<-request$user_duplicates
  unit_draft<-request$unit_draft;category_draft<-request$category_draft
  ts<-request$tables
  local<-list(request=request$information,submission_id=request$submission_id)
  input<-list(validation_reference_root=request$reference_root)
  workspace_actor<-function(input)request$actor
    metadata<-geographic_draft_metadata(ctx$config,geography,workspace_actor(input))
    duplicate_cfg<-ctx$config;duplicate_cfg$metadata<-metadata
    metadata<-user_duplicate_draft_metadata(duplicate_cfg,user_duplicates,workspace_actor(input))
    replacement_tables<-if("dates"%in%families)vapply(Filter(function(t)t$status=="complete",ts),`[[`,character(1),"table_id") else character()
    saved_date_tables<-vapply(Filter(function(m)!is.null(m$declared_pattern),ctx$config$validation_spec$date_mappings),
      function(m)m$table$table_id,character(1))
    save_dates<-length(declarations)>0L||any(saved_date_tables%in%replacement_tables)
    if(!save_dates){unit_cfg<-ctx$config;unit_cfg$metadata<-metadata
      metadata<-unit_overview_draft_metadata(repo,unit_cfg,unit_draft,workspace_actor(input))
      category_cfg<-ctx$config;category_cfg$metadata<-metadata
      metadata<-category_draft_metadata(repo,category_cfg,category_draft,workspace_actor(input))}
    saved<-if(save_dates)save_date_declarations(repo,local$request,declarations,workspace_actor(input),
      replace_table_ids=replacement_tables,geographic_draft=geography,user_duplicate_draft=user_duplicates,unit_draft=unit_draft,category_draft=category_draft) else ctx$config
    if(!save_dates&&(length(geography$replace_table_ids)||!is.null(user_duplicates)||!is.null(unit_draft)||!is.null(category_draft)))saved<-save_configuration(repo,ctx$version_id,parsers=saved$parsers,
      metadata=metadata,schema=saved$schema,expected_revision=saved$revision,actor_id=workspace_actor(input),
      expected_workspace_revision=ctx$workspace_revision)
    op<-submit_validation_run(repo,ctx$version_id,saved$config_id,workspace_actor(input),local$submission_id,
      ctx$workspace_revision,families=families,reference_root=input$validation_reference_root)

  list(saved=saved,operation=op)
}
