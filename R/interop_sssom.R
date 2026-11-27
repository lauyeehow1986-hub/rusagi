#' Write Terminology Mappings in SSSOM TSV Format
#'
#' @description
#' Exports a `"usg_mapping_result"` as a Simple Standard for Sharing Ontological
#' Mappings (SSSOM) TSV file with a YAML `#` metadata header block containing
#' CURIE prefixes, SKOS predicates, provenance, and clinician review status.
#'
#' @param result A `"usg_mapping_result"` object.
#' @param path Output `.tsv` file path.
#' @param mapping_set_id URI identifying this mapping set.
#' @param mapping_set_title Title string stored in the SSSOM YAML header.
#' @param curie_map Optional named character vector of CURIE prefix expansions.
#' @param include_unmapped Logical; include unmapped or PHI-blocked rows
#'   (without leaking blocked PHI raw values). Default `FALSE`.
#'
#' @return Invisibly returns the normalized output file path.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' res <- usg_map_terms("HTN", idx)
#' out_tsv <- tempfile(fileext = ".tsv")
#' usg_write_sssom(res, out_tsv)
#' back <- usg_read_sssom(out_tsv)
#' unlink(out_tsv)
#' usg_close_index(idx)
usg_write_sssom <- function(
  result,
  path,
  mapping_set_id = "https://example.org/mappings/rusagi",
  mapping_set_title = "rusagi OMOP terminology mappings",
  curie_map = NULL,
  include_unmapped = FALSE
) {
  if (!inherits(result, "usg_mapping_result")) {
    stop("`result` must be a 'usg_mapping_result' object.", call. = FALSE)
  }
  if (!is.character(path) || length(path) != 1L || !nzchar(path)) {
    stop("`path` must be a non-empty file path string.", call. = FALSE)
  }
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)

  m <- result$mappings
  not_phi <- !(m$phi_flag %in% TRUE) & (m$mapping_status != "PHI_BLOCKED")
  if (!isTRUE(include_unmapped)) {
    m <- m[!is.na(m$concept_id) & not_phi, , drop = FALSE]
  } else {
    m <- m[not_phi, , drop = FALSE]
  }

  default_curies <- c(
    OMOP = "https://athena.ohdsi.org/search-terms/terms/",
    LOCAL = paste0(sub("/+$", "", mapping_set_id), "/"),
    skos = "http://www.w3.org/2004/02/skos/core#",
    semapv = "https://w3id.org/semapv/vocab/"
  )
  if (!is.null(curie_map)) {
    for (k in names(curie_map)) {
      default_curies[[k]] <- as.character(curie_map[[k]])
    }
  }

  hdr <- c(
    sprintf("#mapping_set_id: %s", mapping_set_id),
    sprintf("#mapping_set_title: \"%s\"", gsub("\"", "\\\\\"", mapping_set_title)),
    "#license: https://creativecommons.org/publicdomain/zero/1.0/",
    sprintf("#mapping_date: \"%s\"", format(Sys.Date(), "%Y-%m-%d")),
    "#curie_map:",
    vapply(names(default_curies), function(k) sprintf("#  %s: %s", k, default_curies[[k]]), character(1))
  )

  safe_str <- function(v) {
    out <- as.character(v)
    out[is.na(out)] <- ""
    gsub("[\t\r\n]+", " ", out)
  }

  if (nrow(m) > 0L) {
    subj_id <- ifelse(grepl(":", m$source_code, fixed = TRUE), safe_str(m$source_code), paste0("LOCAL:", safe_str(m$source_code)))
    obj_id <- ifelse(is.na(m$concept_id), "", paste0("OMOP:", as.character(m$concept_id)))
    tbl_out <- data.frame(
      subject_id = subj_id,
      subject_label = safe_str(m$source_label),
      predicate_id = safe_str(m$predicate_id),
      object_id = obj_id,
      object_label = safe_str(m$concept_name),
      mapping_justification = safe_str(m$mapping_justification),
      confidence = as.numeric(m$match_score),
      author_id = rep("rusagi", nrow(m)),
      mapping_date = ifelse(nzchar(safe_str(m$reviewed_at_utc)), substr(safe_str(m$reviewed_at_utc), 1L, 10L), format(Sys.Date(), "%Y-%m-%d")),
      reviewer_id = safe_str(m$reviewer_id),
      mapping_status = safe_str(m$mapping_status),
      subject_category = safe_str(m$domain_hint),
      object_category = safe_str(m$domain_id),
      comment = safe_str(m$comment),
      stringsAsFactors = FALSE
    )
  } else {
    tbl_out <- data.frame(
      subject_id = character(0), subject_label = character(0), predicate_id = character(0),
      object_id = character(0), object_label = character(0), mapping_justification = character(0),
      confidence = numeric(0), author_id = character(0), mapping_date = character(0),
      reviewer_id = character(0), mapping_status = character(0), subject_category = character(0),
      object_category = character(0), comment = character(0), stringsAsFactors = FALSE
    )
  }

  con_f <- file(path, open = "wt", encoding = "UTF-8")
  on.exit(close(con_f), add = TRUE)
  writeLines(hdr, con = con_f)
  utils::write.table(tbl_out, file = con_f, sep = "\t", quote = FALSE, row.names = FALSE, col.names = TRUE, na = "")
  invisible(normalizePath(path, winslash = "/", mustWork = FALSE))
}

#' Read an SSSOM TSV File Back into a Mapping Result
#'
#' @param path Path to an existing SSSOM `.tsv` file.
#'
#' @return An S3 object of class `"usg_mapping_result"`.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' res <- usg_map_terms("HTN", idx)
#' out_tsv <- tempfile(fileext = ".tsv")
#' usg_write_sssom(res, out_tsv)
#' back <- usg_read_sssom(out_tsv)
#' nrow(back$mappings)
#' unlink(out_tsv)
#' usg_close_index(idx)
usg_read_sssom <- function(path) {
  if (!is.character(path) || length(path) != 1L || !file.exists(path)) {
    stop(sprintf("SSSOM TSV file not found: %s", as.character(path)), call. = FALSE)
  }
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  hdr_lines <- lines[grepl("^#", lines)]
  body_lines <- lines[!grepl("^#", lines) & nzchar(trimws(lines))]
  if (length(body_lines) == 0L) {
    stop("SSSOM TSV contains no tabular body.", call. = FALSE)
  }

  meta_title <- ""
  for (hl in hdr_lines) {
    if (grepl("^#mapping_set_title:", hl)) {
      meta_title <- gsub("^#mapping_set_title:\\s*\"?|\"?$", "", hl)
    }
  }

  tsv_df <- utils::read.delim(text = paste(body_lines, collapse = "\n"), sep = "\t", quote = "", stringsAsFactors = FALSE, check.names = FALSE)
  n <- nrow(tsv_df)
  src_codes <- sub("^LOCAL:", "", as.character(tsv_df$subject_id))
  cids <- suppressWarnings(as.integer(sub("^OMOP:", "", as.character(tsv_df$object_id))))
  preds <- as.character(tsv_df$predicate_id)
  eqs <- ifelse(preds == "skos:exactMatch", "EQUAL",
    ifelse(preds == "skos:broadMatch", "WIDER",
      ifelse(preds == "skos:narrowMatch", "NARROWER",
        ifelse(is.na(cids), "UNMATCHED", "INEXACT"))))
  confs <- if ("confidence" %in% names(tsv_df)) suppressWarnings(as.numeric(tsv_df$confidence)) else rep(1.0, n)
  confs[is.na(confs)] <- 0.0

  mappings_df <- data.frame(
    mapping_id = seq_len(n),
    term_index = seq_len(n),
    source_code = src_codes,
    source_label = if ("subject_label" %in% names(tsv_df)) as.character(tsv_df$subject_label) else src_codes,
    norm_query = .usg_clean_text(if ("subject_label" %in% names(tsv_df)) tsv_df$subject_label else src_codes),
    source_frequency = rep(1L, n),
    domain_hint = if ("subject_category" %in% names(tsv_df)) as.character(tsv_df$subject_category) else rep("", n),
    vocabulary_hint = rep("", n),
    phi_flag = rep(FALSE, n),
    phi_reason = rep("", n),
    concept_id = cids,
    concept_name = if ("object_label" %in% names(tsv_df)) as.character(tsv_df$object_label) else rep("", n),
    domain_id = if ("object_category" %in% names(tsv_df)) as.character(tsv_df$object_category) else rep("", n),
    vocabulary_id = rep("", n),
    concept_class_id = rep("", n),
    standard_concept = ifelse(is.na(cids), "", "S"),
    concept_code = rep("", n),
    matched_concept_id = cids,
    match_score = confs,
    match_method = rep("sssom_import", n),
    tier = ifelse(is.na(cids), "tier3_escalate", ifelse(confs >= 0.98, "tier1_auto", ifelse(confs >= 0.75, "tier2_hitl", "tier3_escalate"))),
    mapping_status = if ("mapping_status" %in% names(tsv_df)) as.character(tsv_df$mapping_status) else rep("UNCHECKED", n),
    equivalence = eqs,
    predicate_id = preds,
    mapping_justification = if ("mapping_justification" %in% names(tsv_df)) as.character(tsv_df$mapping_justification) else rep("semapv:LexicalMatching", n),
    reviewer_id = if ("reviewer_id" %in% names(tsv_df)) as.character(tsv_df$reviewer_id) else rep("", n),
    reviewed_at_utc = if ("mapping_date" %in% names(tsv_df)) as.character(tsv_df$mapping_date) else rep("", n),
    comment = if ("comment" %in% names(tsv_df)) as.character(tsv_df$comment) else rep("", n),
    stringsAsFactors = FALSE
  )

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
        action = "read_sssom",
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
        title = meta_title,
        auto_threshold = 0.98,
        review_threshold = 0.75
      )
    ),
    class = "usg_mapping_result"
  )
}

#' Export Mappings to OMOP CDM v5.4 SOURCE_TO_CONCEPT_MAP
#'
#' @description
#' Converts a `"usg_mapping_result"` into an OMOP CDM v5.4 compliant
#' `SOURCE_TO_CONCEPT_MAP` data frame and optionally writes it to a `.csv` file
#' and/or directly into a live `DBIConnection` database table.
#'
#' @param result A `"usg_mapping_result"` object.
#' @param source_vocabulary_id Character string naming the local
#'   `source_vocabulary_id` (e.g., `"HOSP_DX_LOCAL"`).
#' @param path Optional `.csv` output path.
#' @param con Optional live `DBIConnection` to write `table_name`.
#' @param table_name Target database table name when `con` is supplied. Default
#'   `"source_to_concept_map"`.
#' @param approved_only Logical; export only `mapping_status == "APPROVED"`
#'   rows (`TRUE`, default) or all mapped non-rejected/non-PHI rows (`FALSE`).
#' @param valid_start_date Character date string `"YYYY-MM-DD"`. Default
#'   `"1970-01-01"`.
#' @param valid_end_date Character date string `"YYYY-MM-DD"`. Default
#'   `"2099-12-31"`.
#' @param overwrite Logical; overwrite `table_name` in `con`. Default `TRUE`.
#'
#' @return Invisibly returns the `SOURCE_TO_CONCEPT_MAP` `data.frame`.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' res <- usg_map_terms(data.frame(source_code = "DX1", source_label = "HTN"), idx)
#' res <- usg_review_mappings(res, "DX1", action = "approve")
#' stcm <- usg_write_stcm(res, source_vocabulary_id = "LOCAL_DX")
#' stcm
#' usg_close_index(idx)
usg_write_stcm <- function(
  result,
  source_vocabulary_id,
  path = NULL,
  con = NULL,
  table_name = "source_to_concept_map",
  approved_only = TRUE,
  valid_start_date = "1970-01-01",
  valid_end_date = "2099-12-31",
  overwrite = TRUE
) {
  if (!inherits(result, "usg_mapping_result")) {
    stop("`result` must be a 'usg_mapping_result' object.", call. = FALSE)
  }
  if (!is.character(source_vocabulary_id) || length(source_vocabulary_id) != 1L || !nzchar(source_vocabulary_id)) {
    stop("`source_vocabulary_id` must be a non-empty character string.", call. = FALSE)
  }

  m <- result$mappings
  keep <- !is.na(m$concept_id) & !m$phi_flag & m$mapping_status != "PHI_BLOCKED"
  if (isTRUE(approved_only)) {
    keep <- keep & (m$mapping_status == "APPROVED")
  } else {
    keep <- keep & (m$mapping_status != "REJECTED")
  }
  sub <- m[keep, , drop = FALSE]

  stcm <- data.frame(
    source_code = as.character(sub$source_code),
    source_concept_id = rep(0L, nrow(sub)),
    source_vocabulary_id = rep(as.character(source_vocabulary_id), nrow(sub)),
    source_code_description = substr(as.character(sub$source_label), 1L, 255L),
    target_concept_id = as.integer(sub$concept_id),
    target_vocabulary_id = as.character(sub$vocabulary_id),
    valid_start_date = rep(as.character(valid_start_date), nrow(sub)),
    valid_end_date = rep(as.character(valid_end_date), nrow(sub)),
    invalid_reason = rep(NA_character_, nrow(sub)),
    stringsAsFactors = FALSE
  )
  rownames(stcm) <- NULL

  if (!is.null(path) && nzchar(path)) {
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    utils::write.csv(stcm, file = path, row.names = FALSE, na = "")
  }
  if (!is.null(con)) {
    if (!inherits(con, "DBIConnection")) {
      stop("`con` must be a valid DBIConnection object.", call. = FALSE)
    }
    DBI::dbWriteTable(con, name = table_name, value = stcm, overwrite = isTRUE(overwrite))
  }
  invisible(stcm)
}
