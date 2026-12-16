# Bootstrap 5 supplies keyboard navigation, focus handling and Escape dismissal.
# Browser preview and downloads share the selected saved report evidence.
cleaning_report_dropdown <- function(ns) {
  shiny::div(class="dropdown cleaning-report-dropdown",
    shiny::tags$button(id=ns("report_menu"),type="button",class="btn btn-outline-secondary dropdown-toggle",
      `data-bs-toggle`="dropdown",`aria-expanded`="false",`aria-controls`=ns("report_formats"),"Download report"),
    shiny::tags$ul(id=ns("report_formats"),class="dropdown-menu dropdown-menu-end",`aria-labelledby`=ns("report_menu"),
      shiny::tags$li(shiny::uiOutput(ns("report_browser_link"))),
      shiny::tags$li(shiny::tags$hr(class="dropdown-divider")),
      shiny::tags$li(shiny::downloadLink(ns("report_pdf"),"PDF document (.pdf)",class="dropdown-item")),
      shiny::tags$li(shiny::downloadLink(ns("report_html"),"HTML report (.html)",class="dropdown-item")),
      shiny::tags$li(shiny::downloadLink(ns("report_docx"),"Word document (.docx)",class="dropdown-item"))))
}

cleaning_report_browser_link <- function(session,model_fn,artifact_fn=NULL) {
  url<-session$registerDataObj(session$ns("report_browser"),NULL,function(data,req){
    if(is.null(artifact_fn))return(shiny::isolate(cleaning_report_browser_response(model_fn)))
    pending<-shiny::isolate(artifact_fn("html"))
    promises::then(pending,function(result){
      list(status=200L,headers=list("Content-Type"="text/html; charset=utf-8","Content-Disposition"="inline",
        "Cache-Control"="no-store","X-Content-Type-Options"="nosniff"),
        body=readBin(result$path,"raw",n=file.info(result$path)$size))
    },function(e)list(status=500L,headers=list("Content-Type"="text/plain; charset=utf-8","Cache-Control"="no-store"),
      body=charToRaw(enc2utf8(paste("Unable to show report:",conditionMessage(e))))))
  })
  shiny::tags$a(id=session$ns("report_browser"),href=url,class="dropdown-item",
    target="_blank",rel="noopener noreferrer",
    `aria-label`="View report in browser (opens in a new tab)","View report in browser")
}
