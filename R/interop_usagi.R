#' Write an OHDSI Java Usagi-Compatible 17-Column CSV
#'
#' @description
#' Exports a `"usg_mapping_result"` using the exact 17 standard columns
#' expected by OHDSI Java Usagi (`sourceCode`, `sourceName`, `sourceFrequency`,
#' `sourceAutoAssignedConceptIds`, `matchScore`, `mappingStatus`, `equivalence`,
#' `statusSetBy`, `statusSetOn`, `conceptId`, `conceptName`, `domainId`,
#' `mappingType`, `comment`, `createdBy`, `createdOn`, `assignedReviewer`),
#' excluding any PHI-blocked rows.
#'
#' @param result A `"usg_mapping_result"` object.
#' @param path Output `.csv` file path.
#'
#' @return Invisibly returns the normalized output file path.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' res <- usg_map_terms("HTN", idx)
#' out_csv <- tempfile(fileext = ".csv")
#' usg_write_usagi_csv(res, out_csv)
#' back <- usg_read_usagi_csv(out_csv)
#' unlink(out_csv)
#' usg_close_index(idx)
usg_write_usagi_csv <- function(result, path) {
  if (!inherits(result, "usg_mapping_result")) {
    stop("`result` must be a 'usg_mapping_result' object.", call. = FALSE)
  }
  if (!is.character(path) || length(path) != 1L || !nzchar(path)) {
    stop("`path` must be a non-empty file path string.", call. = FALSE)
  }
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)

  m <- result$mappings[!m_phi_guard(result$mappings), , drop = FALSE]
  n <- nrow(m)
  today_s <- format(Sys.Date(), "%Y-%m-%d")

  out_df <- data.frame(
    sourceCode = as.character(m$source_code),
    sourceName = as.character(m$source_label),
    sourceFrequency = as.integer(m$source_frequency),
    sourceAutoAssignedConceptIds = ifelse(is.na(m$concept_id), "", as.character(m$concept_id)),
    matchScore = as.numeric(m$match_score),
    mappingStatus = as.character(m$mapping_status),
    equivalence = as.character(m$equivalence),
    statusSetBy = as.character(m$reviewer_id),
    statusSetOn = as.character(m$reviewed_at_utc),
    conceptId = ifelse(is.na(m$concept_id), "", as.character(m$concept_id)),
    conceptName = ifelse(is.na(m$concept_name), "", as.character(m$concept_name)),
    domainId = ifelse(is.na(m$domain_id), "", as.character(m$domain_id)),
    mappingType = ifelse(is.na(m$concept_id), "", rep("MAPS_TO", n)),
    comment = as.character(m$comment),
    createdBy = rep("rusagi", n),
    createdOn = rep(today_s, n),
    assignedReviewer = as.character(m$reviewer_id),
    stringsAsFactors = FALSE
  )

  utils::write.csv(out_df, file = path, row.names = FALSE, na = "")
  invisible(normalizePath(path, winslash = "/", mustWork = FALSE))
}

m_phi_guard <- function(m) {
  isTRUE(m$phi_flag) | (m$phi_flag %in% TRUE) | (m$mapping_status == "PHI_BLOCKED")
}

#' Import an OHDSI Java Usagi CSV File into a Mapping Result
#'
#' @param path Path to an existing 17-column Usagi `.csv` export.
#'
#' @return An S3 object of class `"usg_mapping_result"`.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' res <- usg_map_terms("HTN", idx)
#' out_csv <- tempfile(fileext = ".csv")
#' usg_write_usagi_csv(res, out_csv)
#' back <- usg_read_usagi_csv(out_csv)
#' nrow(back$mappings)
#' unlink(out_csv)
#' usg_close_index(idx)
usg_read_usagi_csv <- function(path) {
  if (!is.character(path) || length(path) != 1L || !file.exists(path)) {
    stop(sprintf("Usagi CSV file not found: %s", as.character(path)), call. = FALSE)
  }
  raw <- utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE)
  if (!all(c("sourceCode", "sourceName") %in% names(raw))) {
    stop("Input CSV does not contain required Usagi columns (`sourceCode`, `sourceName`).", call. = FALSE)
  }
  n <- nrow(raw)
  cids <- if ("conceptId" %in% names(raw)) suppressWarnings(as.integer(raw$conceptId)) else rep(NA_integer_, n)
  sc <- if ("matchScore" %in% names(raw)) suppressWarnings(as.numeric(raw$matchScore)) else rep(0.0, n)
  sc[is.na(sc)] <- 0.0
  eq <- if ("equivalence" %in% names(raw)) as.character(raw$equivalence) else rep("UNMATCHED", n)
  eq[!nzchar(eq) | is.na(eq)] <- "UNMATCHED"
  preds <- vapply(eq, .eq_to_predicate, character(1))
  st <- if ("mappingStatus" %in% names(raw)) as.character(raw$mappingStatus) else rep("UNCHECKED", n)
  st[!nzchar(st) | is.na(st)] <- "UNCHECKED"

  mappings_df <- data.frame(
    mapping_id = seq_len(n),
    term_index = seq_len(n),
    source_code = as.character(raw$sourceCode),
    source_label = as.character(raw$sourceName),
    norm_query = .usg_clean_text(raw$sourceName),
    source_frequency = if ("sourceFrequency" %in% names(raw)) {
      fq <- suppressWarnings(as.integer(raw$sourceFrequency)); fq[is.na(fq)] <- 1L; fq
    } else rep(1L, n),
    domain_hint = rep("", n),
    vocabulary_hint = rep("", n),
    phi_flag = rep(FALSE, n),
    phi_reason = rep("", n),
    concept_id = cids,
    concept_name = if ("conceptName" %in% names(raw)) as.character(raw$conceptName) else rep("", n),
    domain_id = if ("domainId" %in% names(raw)) as.character(raw$domainId) else rep("", n),
    vocabulary_id = rep("", n),
    concept_class_id = rep("", n),
    standard_concept = ifelse(is.na(cids), "", "S"),
    concept_code = rep("", n),
    matched_concept_id = cids,
    match_score = sc,
    match_method = rep("usagi_csv_import", n),
    tier = ifelse(is.na(cids), "tier3_escalate", ifelse(sc >= 0.98, "tier1_auto", ifelse(sc >= 0.75, "tier2_hitl", "tier3_escalate"))),
    mapping_status = st,
    equivalence = eq,
    predicate_id = preds,
    mapping_justification = rep("semapv:ManualMappingCuration", n),
    reviewer_id = if ("statusSetBy" %in% names(raw)) as.character(raw$statusSetBy) else rep("", n),
    reviewed_at_utc = if ("statusSetOn" %in% names(raw)) as.character(raw$statusSetOn) else rep("", n),
    comment = if ("comment" %in% names(raw)) as.character(raw$comment) else rep("", n),
    stringsAsFactors = FALSE
  )

  # Preserve any ADD_INFO:* metadata columns cleanly
  add_cols <- names(raw)[grepl("^ADD_INFO:", names(raw))]
  extra_info <- if (length(add_cols) > 0L) raw[, add_cols, drop = FALSE] else NULL

  cand_df <- data.frame(
    term_index = integer(0), source_code = character(0), source_label = character(0),
    rank = integer(0), concept_id = integer(0), concept_name = character(0),
    domain_id = character(0), vocabulary_id = character(0), standard_concept = character(0),
    concept_code = character(0), matched_concept_id = integer(0),
    match_score = numeric(0), match_method = character(0),
    stringsAsFactors = FALSE
  )

  structure(
    list(
      mappings = mappings_df,
      candidates = cand_df,
      audit_log = data.frame(
        timestamp_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
        action = "read_usagi_csv",
        actor = "rusagi",
        n_terms = n,
        details = sprintf("imported from %s", basename(path)),
        stringsAsFactors = FALSE
      ),
      meta = list(
        package = "rusagi",
        format_version = "rusagi_mapping_v1",
        mapped_at_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
        preset = "imported",
        add_info = extra_info,
        auto_threshold = 0.98,
        review_threshold = 0.75
      )
    ),
    class = "usg_mapping_result"
  )
}
