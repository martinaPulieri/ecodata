# Bootstrap 5 supplies keyboard navigation, focus handling and Escape dismissal.
# Each item is a real Shiny download link, not an action that rewrites datasets.
cleaning_report_dropdown <- function(ns) {
  shiny::div(class="dropdown cleaning-report-dropdown",
    shiny::tags$button(id=ns("report_menu"),type="button",class="btn btn-outline-secondary dropdown-toggle",
      `data-bs-toggle`="dropdown",`aria-expanded`="false",`aria-controls`=ns("report_formats"),"Download report"),
    shiny::tags$ul(id=ns("report_formats"),class="dropdown-menu dropdown-menu-end",`aria-labelledby`=ns("report_menu"),
      shiny::tags$li(shiny::downloadLink(ns("report_pdf"),"PDF document (.pdf)",class="dropdown-item")),
      shiny::tags$li(shiny::downloadLink(ns("report_html"),"HTML report (.html)",class="dropdown-item")),
      shiny::tags$li(shiny::downloadLink(ns("report_docx"),"Word document (.docx)",class="dropdown-item"))))
}
