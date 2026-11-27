.eq_to_predicate <- function(eq) {
  switch(
    eq,
    EQUAL = "skos:exactMatch",
    EQUIVALENT = "skos:exactMatch",
    WIDER = "skos:broadMatch",
    NARROWER = "skos:narrowMatch",
    INEXACT = "skos:closeMatch",
    UNMATCHED = "skos:relatedMatch",
    "skos:closeMatch"
  )
}

.lookup_concept_meta <- function(concept_id, result, index = NULL) {
  cid <- as.integer(concept_id)
  if (!is.null(result$candidates) && nrow(result$candidates) > 0L) {
    hits <- result$candidates[result$candidates$concept_id == cid, , drop = FALSE]
    if (nrow(hits) > 0L) {
      return(list(
        concept_id = cid,
        concept_name = as.character(hits$concept_name[[1L]]),
        domain_id = as.character(hits$domain_id[[1L]]),
        vocabulary_id = as.character(hits$vocabulary_id[[1L]]),
        concept_class_id = "",
        standard_concept = as.character(hits$standard_concept[[1L]]),
        concept_code = as.character(hits$concept_code[[1L]])
      ))
    }
  }
  if (!is.null(index)) {
    con <- .ensure_index_con(index)
    df <- DBI::dbGetQuery(con, sprintf(
      "SELECT concept_id, concept_name, domain_id, vocabulary_id, concept_class_id, standard_concept, concept_code FROM usg_concepts WHERE concept_id = %d LIMIT 1;",
      cid
    ))
    if (nrow(df) > 0L) {
      return(as.list(df[1L, , drop = FALSE]))
    }
  }
  stop(sprintf("Concept ID %d not found in candidates or `index`.", cid), call. = FALSE)
}

#' Clinician Human-in-the-Loop Mapping Review and 1-to-Many Editing
#'
#' @description
#' Applies structured clinician review actions (`"approve"`, `"reject"`,
#' `"flag"`, `"remap"`, or `"add_mapping"` for 1-to-many compound OMOP targets)
#' to a `"usg_mapping_result"` object and records every action in `audit_log`.
#'
#' @param result A `"usg_mapping_result"` object from `usg_map_terms()`.
#' @param source_codes Character vector of `source_code` values (or
#'   `source_label` values if matching blank codes) to update.
#' @param action Review action: `"approve"` (default), `"reject"`, `"flag"`,
#'   `"remap"`, or `"add_mapping"`.
#' @param concept_id Target OMOP `concept_id` (required for `"remap"` and
#'   `"add_mapping"`).
#' @param index Optional `"usg_index"` object for looking up concept metadata
#'   when remapping to a concept outside `result$candidates`.
#' @param equivalence Mapping equivalence label: `"EQUAL"`, `"EQUIVALENT"`,
#'   `"WIDER"`, `"NARROWER"`, `"INEXACT"`, or `"UNMATCHED"`.
#' @param reviewer Character string naming the reviewing clinician or curator.
#' @param comment Optional audit comment string.
#'
#' @return Updated `"usg_mapping_result"` object.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' res <- usg_map_terms(c("Paracetamol 500mg", "HTN"), idx)
#' res2 <- usg_review_mappings(
#'   res,
#'   source_codes = c("T1", "T2"),
#'   action = "approve",
#'   reviewer = "md_1"
#' )
#' summary(res2)$by_status
#' usg_close_index(idx)
usg_review_mappings <- function(
  result,
  source_codes,
  action = c("approve", "reject", "flag", "remap", "add_mapping"),
  concept_id = NULL,
  index = NULL,
  equivalence = c("EQUAL", "EQUIVALENT", "WIDER", "NARROWER", "INEXACT", "UNMATCHED"),
  reviewer = "clinician",
  comment = ""
) {
  if (!inherits(result, "usg_mapping_result")) {
    stop("`result` must be a 'usg_mapping_result' object.", call. = FALSE)
  }
  action <- match.arg(action)
  eq_missing <- missing(equivalence)
  equivalence <- match.arg(equivalence)

  m <- result$mappings
  keys <- as.character(source_codes)
  idx_rows <- which(m$source_code %in% keys | (!nzchar(m$source_code) & m$source_label %in% keys))
  if (length(idx_rows) == 0L) {
    idx_rows <- which(m$source_label %in% keys)
  }
  if (length(idx_rows) == 0L) {
    stop("None of `source_codes` matched rows in `result$mappings`.", call. = FALSE)
  }

  if (any(m$phi_flag[idx_rows]) && action != "reject") {
    stop("Cannot approve or remap PHI-flagged terms; reject or de-identify source labels first.", call. = FALSE)
  }

  now_utc <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")

  if (action %in% c("remap", "add_mapping")) {
    if (is.null(concept_id) || length(concept_id) != 1L || is.na(concept_id)) {
      stop("`concept_id` is required for `remap` and `add_mapping`.", call. = FALSE)
    }
    meta <- .lookup_concept_meta(concept_id, result, index = index)
    if (eq_missing) equivalence <- "EQUAL"

    if (action == "remap") {
      m$concept_id[idx_rows] <- as.integer(meta$concept_id)
      m$concept_name[idx_rows] <- as.character(meta$concept_name)
      m$domain_id[idx_rows] <- as.character(meta$domain_id)
      m$vocabulary_id[idx_rows] <- as.character(meta$vocabulary_id)
      m$concept_class_id[idx_rows] <- as.character(meta$concept_class_id)
      m$standard_concept[idx_rows] <- as.character(meta$standard_concept)
      m$concept_code[idx_rows] <- as.character(meta$concept_code)
      m$matched_concept_id[idx_rows] <- as.integer(meta$concept_id)
      m$match_score[idx_rows] <- 1.0
      m$match_method[idx_rows] <- "manual_remap"
      m$mapping_status[idx_rows] <- "APPROVED"
      m$equivalence[idx_rows] <- equivalence
      m$predicate_id[idx_rows] <- .eq_to_predicate(equivalence)
      m$mapping_justification[idx_rows] <- "semapv:ManualMappingCuration"
      m$reviewer_id[idx_rows] <- as.character(reviewer)
      m$reviewed_at_utc[idx_rows] <- now_utc
      if (nzchar(comment)) m$comment[idx_rows] <- as.character(comment)
    } else {
      first_i <- idx_rows[[1L]]
      new_row <- m[first_i, , drop = FALSE]
      new_row$mapping_id <- as.integer(max(c(0L, m$mapping_id), na.rm = TRUE) + 1L)
      new_row$concept_id <- as.integer(meta$concept_id)
      new_row$concept_name <- as.character(meta$concept_name)
      new_row$domain_id <- as.character(meta$domain_id)
      new_row$vocabulary_id <- as.character(meta$vocabulary_id)
      new_row$concept_class_id <- as.character(meta$concept_class_id)
      new_row$standard_concept <- as.character(meta$standard_concept)
      new_row$concept_code <- as.character(meta$concept_code)
      new_row$matched_concept_id <- as.integer(meta$concept_id)
      new_row$match_score <- 1.0
      new_row$match_method <- "manual_1_to_many"
      new_row$mapping_status <- "APPROVED"
      new_row$equivalence <- equivalence
      new_row$predicate_id <- .eq_to_predicate(equivalence)
      new_row$mapping_justification <- "semapv:ManualMappingCuration"
      new_row$reviewer_id <- as.character(reviewer)
      new_row$reviewed_at_utc <- now_utc
      if (nzchar(comment)) new_row$comment <- as.character(comment)
      m <- rbind(m, new_row)
    }
  } else {
    new_status <- switch(action, approve = "APPROVED", reject = "REJECTED", flag = "FLAGGED")
    if (eq_missing) {
      equivalence <- if (action == "reject") "UNMATCHED" else m$equivalence[idx_rows]
    }
    m$mapping_status[idx_rows] <- new_status
    m$equivalence[idx_rows] <- equivalence
    m$predicate_id[idx_rows] <- vapply(m$equivalence[idx_rows], .eq_to_predicate, character(1))
    m$mapping_justification[idx_rows] <- "semapv:ManualMappingCuration"
    m$reviewer_id[idx_rows] <- as.character(reviewer)
    m$reviewed_at_utc[idx_rows] <- now_utc
    if (nzchar(comment)) m$comment[idx_rows] <- as.character(comment)
  }

  rownames(m) <- NULL
  result$mappings <- m
  log_row <- data.frame(
    timestamp_utc = now_utc,
    action = paste0("review_", action),
    actor = as.character(reviewer),
    n_terms = length(idx_rows),
    details = sprintf("codes=%s; comment=%s", paste(keys, collapse = ","), as.character(comment)),
    stringsAsFactors = FALSE
  )
  result$audit_log <- rbind(result$audit_log, log_row)
  rownames(result$audit_log) <- NULL
  result
}

.extract_drift_input <- function(mappings) {
  if (inherits(mappings, "usg_mapping_result")) {
    df <- mappings$mappings
    return(data.frame(
      source_code = as.character(df$source_code),
      source_label = as.character(df$source_label),
      target_concept_id = suppressWarnings(as.integer(df$concept_id)),
      mapping_status = as.character(df$mapping_status),
      stringsAsFactors = FALSE
    ))
  }
  if (is.character(mappings) && length(mappings) == 1L && file.exists(mappings)) {
    ext <- tolower(tools::file_ext(mappings))
    parsed <- if (ext == "tsv") usg_read_sssom(mappings) else usg_read_usagi_csv(mappings)
    return(.extract_drift_input(parsed))
  }
  if (is.data.frame(mappings)) {
    nms <- names(mappings)
    cid_col <- .pick_col(nms, NULL, c("target_concept_id", "concept_id", "conceptId", "object_id"))
    sc_col <- .pick_col(nms, NULL, c("source_code", "sourceCode", "subject_id"))
    sl_col <- .pick_col(nms, NULL, c("source_code_description", "source_label", "sourceName", "subject_label"))
    st_col <- .pick_col(nms, NULL, c("mapping_status", "mappingStatus"))
    if (is.null(cid_col)) {
      stop("Could not locate target concept ID column in `mappings`.", call. = FALSE)
    }
    raw_ids <- as.character(mappings[[cid_col]])
    raw_ids <- sub("^OMOP:", "", raw_ids)
    return(data.frame(
      source_code = if (!is.null(sc_col)) as.character(mappings[[sc_col]]) else paste0("R", seq_len(nrow(mappings))),
      source_label = if (!is.null(sl_col)) as.character(mappings[[sl_col]]) else rep("", nrow(mappings)),
      target_concept_id = suppressWarnings(as.integer(raw_ids)),
      mapping_status = if (!is.null(st_col)) as.character(mappings[[st_col]]) else rep("APPROVED", nrow(mappings)),
      stringsAsFactors = FALSE
    ))
  }
  stop("`mappings` must be a 'usg_mapping_result', data.frame, SSSOM TSV path, or Usagi CSV path.", call. = FALSE)
}

#' Detect Vocabulary Drift Against a Refreshed OMOP Index
#'
#' @description
#' Audits existing terminology mappings against a target `"usg_index"` (for
#' instance after an ATHENA or Singapore SS 719:2025 vocabulary refresh) to
#' detect deprecated (`invalid_reason = 'D'`), upgraded (`'U'`), downgraded
#' non-standard, or missing concept IDs, and surfaces recommended standard
#' replacements via `"Maps to"` relationships.
#'
#' @param mappings A `"usg_mapping_result"`, a `data.frame` (STCM / SSSOM /
#'   Usagi), or a file path to an SSSOM TSV or Usagi CSV.
#' @param index A target `"usg_index"` representing the refreshed vocabulary.
#'
#' @return An S3 object of class `"usg_drift_report"` containing `summary` and
#'   `details`.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' legacy_stcm <- data.frame(
#'   source_code = c("DX_OK", "DX_DEP", "DX_UPG", "DX_NONSTD", "DX_MISS"),
#'   target_concept_id = c(320128L, 9900001L, 9900002L, 45591027L, 7777777L),
#'   stringsAsFactors = FALSE
#' )
#' drift <- usg_check_drift(legacy_stcm, idx)
#' print(drift)
#' usg_close_index(idx)
usg_check_drift <- function(mappings, index) {
  con <- .ensure_index_con(index)
  in_df <- .extract_drift_input(mappings)
  if (nrow(in_df) == 0L) {
    stop("`mappings` contains zero rows.", call. = FALSE)
  }
  in_df$row_idx <- seq_len(nrow(in_df))
  duckdb::duckdb_register(con, "_usg_drift_in", in_df, overwrite = TRUE)

  sql <- "
    SELECT
      m.row_idx,
      m.source_code,
      m.source_label,
      m.target_concept_id,
      m.mapping_status,
      c.concept_name AS target_concept_name,
      c.standard_concept,
      c.invalid_reason,
      CASE
        WHEN m.target_concept_id IS NULL THEN 'UNMAPPED'
        WHEN c.concept_id IS NULL THEN 'MISSING'
        WHEN COALESCE(c.invalid_reason, '') = 'D' THEN 'DEPRECATED'
        WHEN COALESCE(c.invalid_reason, '') = 'U' THEN 'UPGRADED'
        WHEN COALESCE(c.standard_concept, '') <> 'S' THEN 'NON_STANDARD'
        ELSE 'OK'
      END AS drift_status,
      mt.target_concept_id AS replacement_concept_id,
      mt.target_concept_name AS replacement_concept_name,
      mt.target_vocabulary_id AS replacement_vocabulary_id
    FROM _usg_drift_in m
    LEFT JOIN usg_concepts c ON m.target_concept_id = c.concept_id
    LEFT JOIN usg_maps_to mt ON c.concept_id = mt.source_concept_id
    ORDER BY m.row_idx;
  "
  det <- DBI::dbGetQuery(con, sql)
  det$row_idx <- NULL
  det$replacement_concept_id <- as.integer(det$replacement_concept_id)

  sum_list <- list(
    total = nrow(det),
    ok = sum(det$drift_status == "OK"),
    deprecated = sum(det$drift_status == "DEPRECATED"),
    upgraded = sum(det$drift_status == "UPGRADED"),
    non_standard = sum(det$drift_status == "NON_STANDARD"),
    missing = sum(det$drift_status == "MISSING"),
    unmapped = sum(det$drift_status == "UNMAPPED"),
    has_drift = any(det$drift_status %in% c("DEPRECATED", "UPGRADED", "NON_STANDARD", "MISSING"))
  )

  structure(
    list(summary = sum_list, details = det),
    class = "usg_drift_report"
  )
}

#' @export
print.usg_drift_report <- function(x, ...) {
  s <- x$summary
  cat("<usg_drift_report>\n")
  cat(sprintf(
    "  total: %d | ok: %d | deprecated: %d | upgraded: %d | non_standard: %d | missing: %d | unmapped: %d\n",
    s$total, s$ok, s$deprecated, s$upgraded, s$non_standard, s$missing, s$unmapped
  ))
  drifted <- x$details[x$details$drift_status != "OK", , drop = FALSE]
  if (nrow(drifted) > 0L) {
    cols <- intersect(c("source_code", "target_concept_id", "drift_status", "replacement_concept_id", "replacement_concept_name"), names(drifted))
    print(utils::head(drifted[, cols, drop = FALSE], 10L), row.names = FALSE)
  }
  invisible(x)
}
