#' Launch Interactive Clinician Review Workbench (Optional Shiny App)
#'
#' @description
#' Opens an interactive `'Shiny'` workbench for reviewing `"usg_mapping_result"`
#' candidate mappings, approving/rejecting/flagging HITL queue rows, and
#' exporting SSSOM TSV, OMOP `SOURCE_TO_CONCEPT_MAP` CSV, or Usagi CSV files.
#' Requires the optional `'shiny'` package.
#'
#' @param result Optional `"usg_mapping_result"` object to pre-load into the UI.
#' @param index Optional `"usg_index"` object for interactive candidate lookup.
#' @param launch.browser Logical; open system browser automatically. Default
#'   `TRUE`.
#'
#' @return Invisibly returns the value from `shiny::runApp()` (or starts the
#'   interactive Shiny session).
#' @export
#'
#' @examplesIf interactive() && requireNamespace("shiny", quietly = TRUE)
#' idx <- usg_build_index(usg_demo_vocab())
#' res <- usg_map_terms(c("HTN", "Paracetamol 500mg"), idx)
#' usg_launch_app(res, idx)
usg_launch_app <- function(result = NULL, index = NULL, launch.browser = TRUE) {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    stop("Package 'shiny' is required to run usg_launch_app().", call. = FALSE)
  }
  has_dt <- requireNamespace("DT", quietly = TRUE)
  if (is.null(result)) {
    tmp_idx <- if (is.null(index)) usg_build_index(usg_demo_vocab()) else index
    on.exit(if (is.null(index)) usg_close_index(tmp_idx), add = TRUE)
    result <- usg_map_terms(c("HTN", "T2DM", "Paracetamol 500mg"), tmp_idx)
  }

  ui <- shiny::fluidPage(
    shiny::titlePanel("rusagi: OMOP Terminology Mapping & Clinician Review"),
    shiny::sidebarLayout(
      shiny::sidebarPanel(
        shiny::selectInput("tier_filter", "Filter by Tier", choices = c("ALL", "tier1_auto", "tier2_hitl", "tier3_escalate", "phi_blocked")),
        shiny::textInput("code_input", "Source Code(s) (comma-separated)", value = ""),
        shiny::textInput("reviewer_id", "Reviewer ID", value = "clinician_1"),
        shiny::textInput("comment_txt", "Review Comment", value = ""),
        shiny::actionButton("btn_approve", "Approve", class = "btn-success"),
        shiny::actionButton("btn_flag", "Flag", class = "btn-warning"),
        shiny::actionButton("btn_reject", "Reject", class = "btn-danger"),
        shiny::hr(),
        shiny::downloadButton("dl_sssom", "Download SSSOM TSV"),
        shiny::downloadButton("dl_stcm", "Download OMOP STCM CSV"),
        shiny::downloadButton("dl_usagi", "Download Usagi CSV")
      ),
      shiny::mainPanel(
        shiny::verbatimTextOutput("summary_txt"),
        if (has_dt) DT::dataTableOutput("map_tbl") else shiny::tableOutput("map_tbl")
      )
    )
  )

  server <- function(input, output, session) {
    rv <- shiny::reactiveVal(result)

    apply_action <- function(act) {
      codes <- trimws(unlist(strsplit(input$code_input, ",", fixed = TRUE)))
      codes <- codes[nzchar(codes)]
      if (length(codes) == 0L) return(NULL)
      tryCatch({
        updated <- usg_review_mappings(
          result = rv(),
          source_codes = codes,
          action = act,
          index = index,
          reviewer = input$reviewer_id,
          comment = input$comment_txt
        )
        rv(updated)
      }, error = function(e) {
        shiny::showNotification(e$message, type = "error")
      })
    }

    shiny::observeEvent(input$btn_approve, apply_action("approve"))
    shiny::observeEvent(input$btn_flag, apply_action("flag"))
    shiny::observeEvent(input$btn_reject, apply_action("reject"))

    output$summary_txt <- shiny::renderPrint({
      summary(rv())
    })

    tbl_data <- shiny::reactive({
      m <- rv()$mappings
      if (!identical(input$tier_filter, "ALL")) {
        m <- m[m$tier == input$tier_filter, , drop = FALSE]
      }
      cols <- c("source_code", "source_label", "concept_id", "concept_name", "domain_id", "match_score", "tier", "mapping_status")
      m[, intersect(cols, names(m)), drop = FALSE]
    })

    if (has_dt) {
      output$map_tbl <- DT::renderDataTable(tbl_data(), options = list(pageLength = 15L))
    } else {
      output$map_tbl <- shiny::renderTable(tbl_data())
    }

    output$dl_sssom <- shiny::downloadHandler(
      filename = function() "rusagi_mappings.sssom.tsv",
      content = function(file) usg_write_sssom(rv(), file)
    )
    output$dl_stcm <- shiny::downloadHandler(
      filename = function() "source_to_concept_map.csv",
      content = function(file) usg_write_stcm(rv(), source_vocabulary_id = "LOCAL_VOCAB", path = file, approved_only = FALSE)
    )
    output$dl_usagi <- shiny::downloadHandler(
      filename = function() "rusagi_usagi.csv",
      content = function(file) usg_write_usagi_csv(rv(), file)
    )
  }

  app <- shiny::shinyApp(ui = ui, server = server)
  shiny::runApp(app, launch.browser = isTRUE(launch.browser))
}
