# A review groups saved proposals by type, table and field. Application retains
# the original per-table plans so the existing correction rules remain authority.
cleaning_review_groups <- function(plans) {
  groups<-list()
  for(kind in names(plans))for(plan in plans[[kind]]) {
    rows<-plan$entries;blocked<-plan$blocked
    columns<-c(sort(unique(rows$column_position)),setdiff(sort(unique(blocked$column_position)),rows$column_position))
    for(column in columns) {
      entries<-rows[rows$column_position==column,,drop=FALSE]
      excluded<-if(is.null(blocked))NULL else blocked[blocked$column_position==column,,drop=FALSE]
      id<-paste(kind,plan$table_id,column,sep="|")
      candidate<-plan;candidate$entries<-entries;candidate$changes<-entries;candidate$blocked<-excluded
      candidate$review_group<-id;candidate$preview_hash<-cleaning_preview_hash(candidate)
      header<-if(nrow(entries))entries$original_header[1] else excluded$original_header[1]
      groups[[id]]<-list(id=id,kind=kind,table_id=plan$table_id,column=column,header=header,plan=plan,candidate=candidate)
    }
  }
  groups
}

cleaning_review_batch <- function(plans) {
  plans<-Filter(function(p)nrow(p$changes)>0L,plans)
  if(!length(plans))return(NULL)
  if(length(plans)==1L)return(plans[[1]])
  reference<-plans[[1]]
  for(plan in plans)for(key in c("version_id","config_id","config_hash","validation_id","workspace_revision"))
    if(!identical(plan[[key]],reference[[key]]))stop("Cleaning review context changed; review it again")
  changes<-lapply(plans,function(plan){
    rows<-plan$changes;rows$table_id<-plan$table_id;rows$kind<-report_or(plan$kind,"whitespace");rows$rule_version<-plan$rule_version;rows
  })
  keys<-unique(unlist(lapply(changes,names)))
  list_columns<-unique(unlist(lapply(changes,function(x)names(x)[vapply(x,is.list,logical(1))])))
  changes<-lapply(changes,function(x){
    for(key in setdiff(keys,names(x)))x[[key]]<-if(key%in%list_columns)I(rep(list(NULL),nrow(x))) else rep(NA,nrow(x))
    x[keys]
  })
  rows<-do.call(rbind,changes);rownames(rows)<-NULL
  if(anyDuplicated(paste(rows$table_id,rows$row_number,rows$column_position,sep="|")))
    stop("Overlapping corrections must be reviewed separately; keep one correction per cell")
  preview<-reference[c("version_id","config_id","config_hash","workspace_revision","validation_id","resources")]
  preview$kind<-"guided";preview$rule_version<-"guided-cleaning-1.0";preview$plans<-unname(plans)
  preview$table_id<-unique(rows$table_id)[1];preview$changes<-rows
  preview$selected_finding_ids<-sort(rows$finding_id,method="radix")
  preview$preview_hash<-cleaning_preview_hash(preview)
  preview
}

cleaning_refresh_preview <- function(repo,prep,preview) {
  if(identical(preview$kind,"guided"))return(cleaning_review_batch(lapply(preview$plans,function(p)cleaning_refresh_preview(repo,prep,p))))
  if(identical(preview$kind,"dates"))return(cleaning_date_preview(prep,preview$table_id,preview$validation_id,
    cleaning_date_findings(repo,preview$validation_id),preview$selected_finding_ids))
  if(identical(preview$kind,"controls"))return(cleaning_control_preview(prep,preview$table_id,preview$validation_id,
    cleaning_control_findings(repo,preview$validation_id),preview$selected_finding_ids))
  cleaning_preview_from_preparation(prep,preview$table_id,preview$columns,preview$validation_id,
    cleaning_whitespace_findings(repo,preview$validation_id),preview$selected_finding_ids)
}
