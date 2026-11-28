.pick_col <- function(df_names, override, candidates) {
  if (!is.null(override)) {
    if (!(override %in% df_names)) {
      stop(sprintf("Column '%s' not found in input data.", override), call. = FALSE)
    }
    return(override)
  }
  low <- tolower(df_names)
  for (cand in tolower(candidates)) {
    hit <- which(low == cand)
    if (length(hit) > 0L) {
      return(df_names[[hit[[1L]]]])
    }
  }
  NULL
}

.extract_query_df <- function(terms, code_col, label_col, freq_col, domain_col, vocab_col) {
  if (is.character(terms) && length(terms) == 1L && file.exists(terms)) {
    ext <- tolower(tools::file_ext(terms))
    if (ext == "tsv") {
      terms <- utils::read.delim(terms, stringsAsFactors = FALSE, check.names = FALSE)
    } else {
      terms <- utils::read.csv(terms, stringsAsFactors = FALSE, check.names = FALSE)
    }
  } else if (is.character(terms)) {
    terms <- data.frame(
      source_code = paste0("T", seq_along(terms)),
      source_label = as.character(terms),
      frequency = rep(1L, length(terms)),
      domain_hint = rep("", length(terms)),
      stringsAsFactors = FALSE
    )
  }
  if (!is.data.frame(terms) || nrow(terms) == 0L) {
    stop("`terms` must be a non-empty character vector, data.frame, or CSV/TSV file path.", call. = FALSE)
  }

  nms <- names(terms)
  c_col <- .pick_col(nms, code_col, c("source_code", "sourceCode", "code", "id"))
  l_col <- .pick_col(nms, label_col, c("source_label", "sourceName", "label", "term", "name", "concept_name", "description"))
  if (is.null(l_col) && is.null(c_col)) {
    stop("Could not detect a source label or code column in `terms`. Pass `label_col` / `code_col`.", call. = FALSE)
  }
  f_col <- .pick_col(nms, freq_col, c("frequency", "sourceFrequency", "freq", "count", "n"))
  d_col <- .pick_col(nms, domain_col, c("domain_hint", "domainId", "domain_id", "domain"))
  v_col <- .pick_col(nms, vocab_col, c("vocabulary_hint", "source_vocabulary_id", "vocabulary_id", "vocabulary"))

  labels <- if (!is.null(l_col)) as.character(terms[[l_col]]) else as.character(terms[[c_col]])
  codes <- if (!is.null(c_col)) as.character(terms[[c_col]]) else paste0("T", seq_len(nrow(terms)))
  labels[is.na(labels)] <- ""
  codes[is.na(codes)] <- ""
  blank_code <- !nzchar(codes)
  if (any(blank_code)) {
    codes[blank_code] <- paste0("T", which(blank_code))
  }

  freqs <- if (!is.null(f_col)) suppressWarnings(as.integer(terms[[f_col]])) else rep(1L, nrow(terms))
  freqs[is.na(freqs)] <- 1L
  doms <- if (!is.null(d_col)) as.character(terms[[d_col]]) else rep("", nrow(terms))
  doms[is.na(doms)] <- ""
  vocs <- if (!is.null(v_col)) as.character(terms[[v_col]]) else rep("", nrow(terms))
  vocs[is.na(vocs)] <- ""

  data.frame(
    term_index = seq_len(nrow(terms)),
    source_code = codes,
    source_label = labels,
    source_frequency = freqs,
    domain_hint = doms,
    vocabulary_hint = vocs,
    stringsAsFactors = FALSE
  )
}

#' Create an Optional Zero-PHI OMOPHub Tier-3 Escalator
#'
#' @description
#' Builds an optional escalation callback compatible with `usg_map_terms()`'s
#' `escalator` argument to query the OMOPHub REST API for non-PHI terms whose
#' local confidence falls below `review_threshold`. Refuses to transmit any
#' PHI-flagged term and fails softly with `message()` when offline, lacking an
#' API key, or when `'httr2'` is unavailable.
#'
#' @param api_key OMOPHub API key. Defaults to `Sys.getenv("OMOPHUB_API_KEY")`.
#' @param base_url OMOPHub REST base URL. Default `"https://api.omophub.com/v1"`.
#' @param vocab_ids Optional character vector restricting OMOPHub vocabularies.
#' @param timeout_sec Numeric request timeout in seconds. Default `10`.
#'
#' @return A `function(term_row, profile)` suitable for `usg_map_terms()`.
#' @export
#'
#' @examples
#' esc <- usg_omophub_escalator(api_key = "")
#' is.function(esc)
usg_omophub_escalator <- function(
  api_key = Sys.getenv("OMOPHUB_API_KEY"),
  base_url = "https://api.omophub.com/v1",
  vocab_ids = NULL,
  timeout_sec = 10
) {
  function(term_row, profile) {
    if (isTRUE(term_row$phi_flag)) {
      stop("Refusing external escalation for PHI-flagged term.", call. = FALSE)
    }
    if (!requireNamespace("httr2", quietly = TRUE)) {
      message("Package 'httr2' is required for live OMOPHub escalation; returning NULL.")
      return(NULL)
    }
    if (!is.character(api_key) || length(api_key) != 1L || !nzchar(api_key)) {
      message("OMOPHUB_API_KEY is not set; skipping remote escalation.")
      return(NULL)
    }
    query_txt <- as.character(term_row$norm_query[[1L]])
    if (!nzchar(query_txt)) {
      query_txt <- as.character(term_row$source_label[[1L]])
    }
    if (!nzchar(query_txt)) {
      return(NULL)
    }

    url <- paste0(sub("/+$", "", base_url), "/concepts/search")
    req <- httr2::request(url)
    req <- httr2::req_headers(req, Authorization = paste("Bearer", api_key))
    req <- httr2::req_url_query(req, query = query_txt, page_size = 5L)
    if (!is.null(vocab_ids) && length(vocab_ids) > 0L) {
      req <- httr2::req_url_query(req, vocabulary_ids = paste(vocab_ids, collapse = ","))
    }
    req <- httr2::req_timeout(req, seconds = timeout_sec)

    resp_df <- tryCatch({
      resp <- httr2::req_perform(req)
      parsed <- httr2::resp_body_json(resp, simplifyVector = TRUE)
      items <- parsed$concepts %||% parsed$data %||% parsed
      if (!is.data.frame(items) || nrow(items) == 0L) {
        return(NULL)
      }
      n_hit <- min(5L, nrow(items))
      data.frame(
        concept_id = as.integer(items$concept_id[seq_len(n_hit)]),
        concept_name = as.character(items$concept_name[seq_len(n_hit)]),
        domain_id = as.character(items$domain_id[seq_len(n_hit)]),
        vocabulary_id = as.character(items$vocabulary_id[seq_len(n_hit)]),
        concept_class_id = if ("concept_class_id" %in% names(items)) as.character(items$concept_class_id[seq_len(n_hit)]) else rep("", n_hit),
        standard_concept = if ("standard_concept" %in% names(items)) as.character(items$standard_concept[seq_len(n_hit)]) else rep("S", n_hit),
        concept_code = if ("concept_code" %in% names(items)) as.character(items$concept_code[seq_len(n_hit)]) else rep("", n_hit),
        match_score = round(seq(0.88, by = -0.05, length.out = n_hit), 4),
        stringsAsFactors = FALSE
      )
    }, error = function(e) {
      message(sprintf("OMOPHub escalation failed gracefully: %s", e$message))
      NULL
    })
    resp_df
  }
}

`%||%` <- function(x, y) if (is.null(x)) y else x

#' Map Clinical Source Terms to Standard OMOP Concepts
#'
#' @description
#' Performs batched, out-of-core DuckDB vocabulary mapping over source term
#' extracts (such as `rwhiterabbit::wr_extract_terms()` data frames, generic
#' CSV/TSV files, Java Usagi CSV exports, or character vectors). Enforces
#' Zero-PHI guards, executes exact code/label matches followed by Okapi BM25
#' + character 3-gram + Jaro-Winkler reranking, resolves non-standard concepts
#' via `"Maps to"` relationships, routes outputs across three governance tiers,
#' and optionally escalates low-confidence non-PHI terms via `escalator`.
#'
#' @param terms Input terms: character vector, `data.frame`, or path to a
#'   `.csv`/`.tsv` file.
#' @param index A `"usg_index"` object created by `usg_build_index()` or
#'   `usg_open_index()`.
#' @param profile A `"usg_match_profile"` object from `usg_match_profile()`.
#' @param code_col Optional source code column name override.
#' @param label_col Optional source label column name override.
#' @param freq_col Optional source frequency column name override.
#' @param domain_col Optional OMOP domain hint column name override.
#' @param vocab_col Optional source vocabulary hint column name override.
#' @param top_k Integer number of top candidates retained per term. Default `5L`.
#' @param resolve_standard Logical; follow `"Maps to"` links when a matched
#'   concept is non-standard. Default `TRUE`.
#' @param escalator Optional `function(term_row, profile)` callback (such as
#'   `usg_omophub_escalator()`) called strictly for non-PHI Tier-3 terms.
#' @param reranker Optional `function(query_df, candidates_df, profile)` local
#'   reranking hook (e.g., an air-gapped ONNX/SapBERT cosine reranker) called
#'   strictly on non-PHI rows after lexical candidate retrieval to return
#'   updated `candidates_df` scores. Default `NULL`.
#'
#' @return An S3 object of class `"usg_mapping_result"`.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' res <- usg_map_terms(
#'   terms = data.frame(
#'     source_code = c("DX1", "RX1", "LAB1"),
#'     source_label = c("HTN", "Paracetamol 500mg", "Haemoglobin A1c"),
#'     frequency = c(50L, 30L, 20L),
#'     domain_hint = c("Condition", "Drug", "Measurement"),
#'     stringsAsFactors = FALSE
#'   ),
#'   index = idx
#' )
#' print(res)
#' usg_close_index(idx)
usg_map_terms <- function(
  terms,
  index,
  profile = usg_match_profile(),
  code_col = NULL,
  label_col = NULL,
  freq_col = NULL,
  domain_col = NULL,
  vocab_col = NULL,
  top_k = 5L,
  resolve_standard = TRUE,
  escalator = NULL,
  reranker = NULL
) {
  con <- .ensure_index_con(index)
  if (!inherits(profile, "usg_match_profile")) {
    stop("`profile` must be created with usg_match_profile().", call. = FALSE)
  }
  top_k <- as.integer(top_k)
  if (is.na(top_k) || top_k < 1L) {
    stop("`top_k` must be a positive integer.", call. = FALSE)
  }

  q_df <- .extract_query_df(terms, code_col, label_col, freq_col, domain_col, vocab_col)
  phi <- .usg_detect_phi_terms(q_df$source_code, q_df$source_label)
  q_df$phi_flag <- phi$phi_flag
  q_df$phi_reason <- phi$phi_reason

  phi_act <- profile$phi_action %||% "block"
  if (isTRUE(profile$block_phi) && identical(phi_act, "redact_and_map") && any(q_df$phi_flag)) {
    idx_phi <- which(q_df$phi_flag)
    q_df$source_label[idx_phi] <- .usg_redact_phi_text(q_df$source_label[idx_phi])
    q_df$source_code[idx_phi] <- .usg_redact_phi_text(q_df$source_code[idx_phi])
    blank_phi_code <- idx_phi[!nzchar(q_df$source_code[idx_phi])]
    if (length(blank_phi_code) > 0L) {
      q_df$source_code[blank_phi_code] <- paste0("REDACTED_", q_df$term_index[blank_phi_code])
    }
  }

  q_df$norm_code <- tolower(trimws(q_df$source_code))
  q_df$clean_query <- .usg_clean_text(q_df$source_label)
  q_df$norm_query <- .usg_normalize_text(q_df$source_label, profile = profile)

  q_df$phi_blocked <- if (!isTRUE(profile$block_phi)) {
    rep(FALSE, nrow(q_df))
  } else if (identical(phi_act, "redact_and_map")) {
    q_df$phi_flag & !nzchar(q_df$clean_query)
  } else {
    q_df$phi_flag
  }

  active <- q_df[!q_df$phi_blocked, , drop = FALSE]
  cand_parts <- list()

  if (nrow(active) > 0L) {
    duckdb::duckdb_register(con, "_usg_q", active, overwrite = TRUE)

    # 1. Exact code match
    exact_code_sql <- "
      SELECT
        q.term_index,
        c.concept_id AS matched_concept_id,
        c.domain_id,
        c.vocabulary_id,
        c.standard_concept,
        1.0::DOUBLE AS raw_score,
        'exact_code'::VARCHAR AS match_method,
        FALSE AS is_synonym
      FROM _usg_q q
      INNER JOIN usg_concepts c
        ON q.norm_code = c.norm_code
      WHERE length(q.norm_code) > 0
        AND COALESCE(c.invalid_reason, '') = ''
        AND (length(q.vocabulary_hint) = 0 OR lower(q.vocabulary_hint) = lower(c.vocabulary_id));
    "
    ec_df <- DBI::dbGetQuery(con, exact_code_sql)
    if (nrow(ec_df) > 0L) cand_parts[["exact_code"]] <- ec_df

    # 2. Exact clean label match (1.000 / 0.996) + normalized label match (0.992 / 0.990)
    exact_lbl_sql <- "
      SELECT
        q.term_index,
        d.concept_id AS matched_concept_id,
        d.domain_id,
        d.vocabulary_id,
        d.standard_concept,
        CASE WHEN d.is_synonym THEN 0.996 ELSE 1.0::DOUBLE END AS raw_score,
        'exact_label'::VARCHAR AS match_method,
        d.is_synonym
      FROM _usg_q q
      INNER JOIN usg_docs d
        ON q.clean_query = d.norm_text
      WHERE length(q.clean_query) > 0
        AND COALESCE(d.invalid_reason, '') = ''
      UNION ALL
      SELECT
        q.term_index,
        d.concept_id AS matched_concept_id,
        d.domain_id,
        d.vocabulary_id,
        d.standard_concept,
        CASE WHEN d.is_synonym THEN 0.990 ELSE 0.992::DOUBLE END AS raw_score,
        'exact_norm_label'::VARCHAR AS match_method,
        d.is_synonym
      FROM _usg_q q
      INNER JOIN usg_docs d
        ON q.norm_query = d.norm_text
      WHERE length(q.norm_query) > 0
        AND q.norm_query <> q.clean_query
        AND COALESCE(d.invalid_reason, '') = '';
    "
    el_df <- DBI::dbGetQuery(con, exact_lbl_sql)
    if (nrow(el_df) > 0L) cand_parts[["exact_label"]] <- el_df

    # 3. Tokenize queries in R for vectorized BM25
    tok_split <- strsplit(active$norm_query, " ", fixed = TRUE)
    tok_rows <- lapply(seq_len(nrow(active)), function(i) {
      tk <- unique(tok_split[[i]][nzchar(tok_split[[i]])])
      if (length(tk) == 0L) return(NULL)
      data.frame(
        term_index = rep(active$term_index[[i]], length(tk)),
        token = tk,
        stringsAsFactors = FALSE
      )
    })
    tok_df <- do.call(rbind, tok_rows)

    n_docs_total <- max(1.0, as.numeric(index$meta$n_docs))
    avg_dl <- max(1.0, as.numeric(index$meta$avg_doc_len))
    oov_idf <- log(1.0 + (n_docs_total + 0.5) / 1.5)

    if (!is.null(tok_df) && nrow(tok_df) > 0L) {
      duckdb::duckdb_register(con, "_usg_q_toks", tok_df, overwrite = TRUE)

      bm25_sql <- sprintf("
        WITH q_max AS (
          SELECT
            qt.term_index,
            GREATEST(SUM(COALESCE(i.idf, %.6f)), 0.01) AS total_q_idf,
            CAST(COUNT(*) AS DOUBLE) AS q_tok_n
          FROM _usg_q_toks qt
          LEFT JOIN usg_idf i ON qt.token = i.token
          GROUP BY qt.term_index
        ),
        doc_hits AS (
          SELECT
            qt.term_index,
            p.doc_id,
            SUM(i.idf * (CAST(p.tf AS DOUBLE) * 2.2) / (CAST(p.tf AS DOUBLE) + 1.2 * (0.25 + 0.75 * CAST(d.doc_len AS DOUBLE) / %.6f))) AS bm25_sum,
            SUM(i.idf) AS hit_idf,
            CAST(COUNT(*) AS DOUBLE) AS hit_n
          FROM _usg_q_toks qt
          INNER JOIN usg_postings p ON qt.token = p.token
          INNER JOIN usg_idf i ON qt.token = i.token
          INNER JOIN usg_docs d ON p.doc_id = d.doc_id
          WHERE COALESCE(d.invalid_reason, '') = ''
          GROUP BY qt.term_index, p.doc_id
        ),
        ranked AS (
          SELECT
            dh.term_index,
            d.concept_id AS matched_concept_id,
            d.domain_id,
            d.vocabulary_id,
            d.standard_concept,
            d.is_synonym,
            LEAST(1.0, dh.bm25_sum / qm.total_q_idf) AS bm25_norm,
            LEAST(1.0, dh.hit_idf / qm.total_q_idf) AS tok_cov,
            LEAST(1.0, dh.hit_n / GREATEST(CAST(d.doc_len AS DOUBLE), 1.0)) AS doc_prec,
            jaro_winkler_similarity(q.norm_query, d.norm_text) AS jw_sim,
            ROW_NUMBER() OVER (PARTITION BY dh.term_index ORDER BY dh.bm25_sum DESC, dh.hit_idf DESC) AS rn
          FROM doc_hits dh
          INNER JOIN q_max qm ON dh.term_index = qm.term_index
          INNER JOIN _usg_q q ON dh.term_index = q.term_index
          INNER JOIN usg_docs d ON dh.doc_id = d.doc_id
        )
        SELECT
          term_index,
          matched_concept_id,
          domain_id,
          vocabulary_id,
          standard_concept,
          LEAST(0.97, 0.42 * bm25_norm + 0.28 * tok_cov + 0.18 * jw_sim + 0.12 * doc_prec) AS raw_score,
          'bm25'::VARCHAR AS match_method,
          is_synonym
        FROM ranked
        WHERE rn <= 30;
      ", oov_idf, avg_dl)
      bm25_df <- DBI::dbGetQuery(con, bm25_sql)
      if (nrow(bm25_df) > 0L) cand_parts[["bm25"]] <- bm25_df

      # 4. Word-level character 3-gram typo recovery on weak/unmatched queries
      if (isTRUE(index$meta$has_trigrams)) {
        strong_terms <- integer(0)
        if (length(cand_parts) > 0L) {
          all_tmp <- do.call(rbind, cand_parts)
          strong_terms <- unique(all_tmp$term_index[all_tmp$raw_score >= 0.75])
        }
        oov_q <- DBI::dbGetQuery(con, "
          SELECT DISTINCT qt.term_index, qt.token
          FROM _usg_q_toks qt
          LEFT JOIN usg_idf i ON qt.token = i.token
          WHERE i.token IS NULL AND length(qt.token) >= 3;
        ")
        need_oov <- oov_q[!(oov_q$term_index %in% strong_terms), , drop = FALSE]
        if (nrow(need_oov) > 0L) {
          q_toks_u <- unique(need_oov$token)
          tri_rows <- lapply(q_toks_u, function(tk) {
            n_ch <- nchar(tk)
            tris <- unique(vapply(seq_len(n_ch - 2L), function(k) substr(tk, k, k + 2L), character(1)))
            data.frame(
              q_token = rep(tk, length(tris)),
              trigram = tris,
              q_n_tri = rep(length(tris), length(tris)),
              stringsAsFactors = FALSE
            )
          })
          tri_df <- do.call(rbind, tri_rows)
          duckdb::duckdb_register(con, "_usg_q_tris", tri_df, overwrite = TRUE)

          tri_sql <- "
            WITH q_max AS (
              SELECT
                qt.term_index,
                GREATEST(SUM(COALESCE(i.idf, %.6f)), 0.01) AS total_q_idf
              FROM _usg_q_toks qt
              LEFT JOIN usg_idf i ON qt.token = i.token
              GROUP BY qt.term_index
            ),
            tok_cand AS (
              SELECT
                qt.q_token,
                t.token AS vocab_token,
                CAST(COUNT(DISTINCT qt.trigram) AS DOUBLE) / GREATEST(MAX(CAST(t.tok_n_tri AS DOUBLE)), MAX(CAST(qt.q_n_tri AS DOUBLE)), 1.0) AS tri_jac,
                jaro_winkler_similarity(qt.q_token, t.token) AS tok_jw
              FROM _usg_q_tris qt
              INNER JOIN usg_trigrams t ON qt.trigram = t.trigram
              GROUP BY qt.q_token, t.token
              HAVING jaro_winkler_similarity(qt.q_token, t.token) >= 0.72
            ),
            top_tok AS (
              SELECT
                q_token,
                vocab_token,
                tok_jw,
                ROW_NUMBER() OVER (PARTITION BY q_token ORDER BY tok_jw DESC, tri_jac DESC) AS trn
              FROM tok_cand
            ),
            expanded_q AS (
              SELECT DISTINCT
                qt.term_index,
                COALESCE(tt.vocab_token, qt.token) AS eff_token,
                COALESCE(tt.tok_jw, 1.0) AS tok_weight
              FROM _usg_q_toks qt
              LEFT JOIN top_tok tt ON qt.token = tt.q_token AND tt.trn = 1
              WHERE qt.term_index IN (SELECT DISTINCT term_index FROM _usg_q_tris INNER JOIN _usg_q_toks ON q_token = token)
            ),
            doc_tri_hits AS (
              SELECT
                eq.term_index,
                p.doc_id,
                SUM(i.idf * eq.tok_weight) AS hit_idf,
                CAST(COUNT(*) AS DOUBLE) AS hit_n
              FROM expanded_q eq
              INNER JOIN usg_postings p ON eq.eff_token = p.token
              INNER JOIN usg_idf i ON eq.eff_token = i.token
              INNER JOIN usg_docs d ON p.doc_id = d.doc_id
              WHERE COALESCE(d.invalid_reason, '') = ''
              GROUP BY eq.term_index, p.doc_id
            ),
            tri_ranked AS (
              SELECT
                dh.term_index,
                d.concept_id AS matched_concept_id,
                d.domain_id,
                d.vocabulary_id,
                d.standard_concept,
                d.is_synonym,
                LEAST(0.95, 0.55 * jaro_winkler_similarity(q.norm_query, d.norm_text) + 0.45 * LEAST(1.0, dh.hit_idf / GREATEST(qm.total_q_idf, 0.01))) AS raw_score,
                ROW_NUMBER() OVER (PARTITION BY dh.term_index ORDER BY raw_score DESC) AS rn
              FROM doc_tri_hits dh
              INNER JOIN q_max qm ON dh.term_index = qm.term_index
              INNER JOIN _usg_q q ON dh.term_index = q.term_index
              INNER JOIN usg_docs d ON dh.doc_id = d.doc_id
            )
            SELECT
              term_index,
              matched_concept_id,
              domain_id,
              vocabulary_id,
              standard_concept,
              raw_score,
              'trigram'::VARCHAR AS match_method,
              is_synonym
            FROM tri_ranked
            WHERE rn <= 20;
          "
          # Filter expanded_q inside need_oov only via clean register
          duckdb::duckdb_register(con, "_usg_need_oov", data.frame(term_index = unique(need_oov$term_index)), overwrite = TRUE)
          tri_sql <- sprintf(tri_sql, oov_idf)
          tri_sql <- sub(
            "WHERE qt\\.term_index IN \\(SELECT DISTINCT term_index FROM _usg_q_tris INNER JOIN _usg_q_toks ON q_token = token\\)",
            "INNER JOIN _usg_need_oov no ON qt.term_index = no.term_index",
            tri_sql
          )
          tr_df <- DBI::dbGetQuery(con, tri_sql)
          if (nrow(tr_df) > 0L) cand_parts[["trigram"]] <- tr_df
        }
      }
    }
  }

  # Combine candidates & resolve Maps to + compute domain/vocab/standard bonuses
  empty_cands <- data.frame(
    term_index = integer(0), source_code = character(0), source_label = character(0),
    rank = integer(0), concept_id = integer(0), concept_name = character(0),
    domain_id = character(0), vocabulary_id = character(0), standard_concept = character(0),
    concept_code = character(0), matched_concept_id = integer(0),
    match_score = numeric(0), match_method = character(0),
    stringsAsFactors = FALSE
  )

  if (length(cand_parts) > 0L) {
    raw_cands <- do.call(rbind, cand_parts)
    # Merge query hints
    raw_cands <- merge(raw_cands, active[, c("term_index", "source_code", "source_label", "domain_hint", "vocabulary_hint")], by = "term_index", all.x = TRUE)
    duckdb::duckdb_register(con, "_usg_raw_cands", raw_cands, overwrite = TRUE)

    resolve_flag <- isTRUE(resolve_standard)
    sql_resolve <- sprintf("
      WITH resolved AS (
        SELECT
          rc.term_index,
          rc.source_code,
          rc.source_label,
          rc.domain_hint,
          rc.vocabulary_hint,
          rc.matched_concept_id,
          rc.raw_score,
          rc.match_method,
          rc.is_synonym,
          COALESCE(CASE WHEN %s AND c.standard_concept <> 'S' THEN mt.target_concept_id ELSE NULL END, c.concept_id) AS concept_id,
          COALESCE(CASE WHEN %s AND c.standard_concept <> 'S' THEN mt.target_concept_name ELSE NULL END, c.concept_name) AS concept_name,
          COALESCE(CASE WHEN %s AND c.standard_concept <> 'S' THEN mt.target_domain_id ELSE NULL END, c.domain_id) AS domain_id,
          COALESCE(CASE WHEN %s AND c.standard_concept <> 'S' THEN mt.target_vocabulary_id ELSE NULL END, c.vocabulary_id) AS vocabulary_id,
          COALESCE(CASE WHEN %s AND c.standard_concept <> 'S' THEN mt.target_concept_class_id ELSE NULL END, c.concept_class_id) AS concept_class_id,
          COALESCE(CASE WHEN %s AND c.standard_concept <> 'S' THEN mt.target_standard_concept ELSE NULL END, c.standard_concept) AS standard_concept,
          COALESCE(CASE WHEN %s AND c.standard_concept <> 'S' THEN mt.target_concept_code ELSE NULL END, c.concept_code) AS concept_code
        FROM _usg_raw_cands rc
        INNER JOIN usg_concepts c ON rc.matched_concept_id = c.concept_id
        LEFT JOIN usg_maps_to mt ON c.concept_id = mt.source_concept_id
      )
      SELECT
        term_index,
        source_code,
        source_label,
        concept_id,
        concept_name,
        domain_id,
        vocabulary_id,
        concept_class_id,
        standard_concept,
        concept_code,
        matched_concept_id,
        match_method,
        CASE
          WHEN raw_score >= 0.99 THEN
            CASE
              WHEN length(domain_hint) > 0 AND lower(domain_hint) <> lower(domain_id) THEN 0.85
              WHEN %s AND standard_concept <> 'S' THEN 0.90
              ELSE LEAST(1.0, raw_score)
            END
          ELSE LEAST(0.97, GREATEST(0.0,
            raw_score +
            CASE
              WHEN length(domain_hint) > 0 AND lower(domain_hint) = lower(domain_id) THEN 0.06
              WHEN length(domain_hint) > 0 AND lower(domain_hint) <> lower(domain_id) THEN -0.14
              ELSE 0.0
            END +
            CASE WHEN standard_concept = 'S' THEN 0.03 ELSE -0.02 END -
            CASE WHEN is_synonym THEN 0.01 ELSE 0.0 END
          ))
        END AS adj_score
      FROM resolved;
    ",
      if (resolve_flag) "TRUE" else "FALSE",
      if (resolve_flag) "TRUE" else "FALSE",
      if (resolve_flag) "TRUE" else "FALSE",
      if (resolve_flag) "TRUE" else "FALSE",
      if (resolve_flag) "TRUE" else "FALSE",
      if (resolve_flag) "TRUE" else "FALSE",
      if (resolve_flag) "TRUE" else "FALSE",
      if (isTRUE(profile$standard_only)) "TRUE" else "FALSE"
    )
    res_all <- DBI::dbGetQuery(con, sql_resolve)
    if (nrow(res_all) > 0L) {
      # Apply target_domains / target_vocabularies preference boost cleanly in R
      if (!is.null(profile$target_domains) && length(profile$target_domains) > 0L) {
        in_dom <- res_all$domain_id %in% profile$target_domains
        res_all$adj_score[!in_dom & res_all$adj_score < 0.99] <- pmax(0, res_all$adj_score[!in_dom & res_all$adj_score < 0.99] - 0.05)
      }
      if (!is.null(profile$target_vocabularies) && length(profile$target_vocabularies) > 0L) {
        in_voc <- res_all$vocabulary_id %in% profile$target_vocabularies
        res_all$adj_score[in_voc & res_all$adj_score < 0.99] <- pmin(0.97, res_all$adj_score[in_voc & res_all$adj_score < 0.99] + 0.02)
      }
      # Sort & keep best row per (term_index, concept_id)
      ord <- order(res_all$term_index, -res_all$adj_score, res_all$concept_id)
      res_all <- res_all[ord, , drop = FALSE]
      dedup <- !duplicated(paste(res_all$term_index, res_all$concept_id, sep = "|"))
      res_all <- res_all[dedup, , drop = FALSE]
      # Keep top_k per term_index
      rk <- stats::ave(seq_len(nrow(res_all)), res_all$term_index, FUN = seq_along)
      res_all$rank <- as.integer(rk)
      res_all <- res_all[res_all$rank <= top_k, , drop = FALSE]
      res_all$match_score <- round(as.numeric(res_all$adj_score), 4)
      cand_df <- res_all[, c(
        "term_index", "source_code", "source_label", "rank", "concept_id",
        "concept_name", "domain_id", "vocabulary_id", "concept_class_id",
        "standard_concept", "concept_code", "matched_concept_id",
        "match_score", "match_method"
      ), drop = FALSE]
    } else {
      cand_df <- empty_cands
    }
  } else {
    cand_df <- empty_cands
  }

  # Optional pluggable local neural/semantic reranker (Zero-PHI guarded)
  if (!is.null(reranker)) {
    if (!is.function(reranker)) {
      stop("`reranker` must be a function(query_df, candidates_df, profile).", call. = FALSE)
    }
    safe_q <- q_df[!q_df$phi_flag, , drop = FALSE]
    safe_idx <- safe_q$term_index
    safe_cands <- cand_df[cand_df$term_index %in% safe_idx, , drop = FALSE]
    if (nrow(safe_q) > 0L) {
      rr_df <- tryCatch(reranker(safe_q, safe_cands, profile), error = function(e) {
        message(sprintf("Reranker failed gracefully: %s", e$message))
        NULL
      })
      req_rr <- c("term_index", "concept_id", "match_score")
      if (is.data.frame(rr_df) && nrow(rr_df) > 0L && all(req_rr %in% names(rr_df))) {
        rr_df <- rr_df[rr_df$term_index %in% safe_idx, , drop = FALSE]
        if (nrow(rr_df) > 0L) {
          cand_cols <- names(cand_df)
          keep_other <- cand_df[!(cand_df$term_index %in% unique(rr_df$term_index)), , drop = FALSE]
          for (col_m in setdiff(cand_cols, names(rr_df))) {
            rr_df[[col_m]] <- if (grepl("id$|rank$|term_index$", col_m)) NA_integer_ else ""
          }
          cand_df <- rbind(keep_other, rr_df[, cand_cols, drop = FALSE])
          ord <- order(cand_df$term_index, -as.numeric(cand_df$match_score), cand_df$concept_id)
          cand_df <- cand_df[ord, , drop = FALSE]
          dedup <- !duplicated(paste(cand_df$term_index, cand_df$concept_id, sep = "|"))
          cand_df <- cand_df[dedup, , drop = FALSE]
          cand_df$rank <- as.integer(stats::ave(seq_len(nrow(cand_df)), cand_df$term_index, FUN = seq_along))
          cand_df <- cand_df[cand_df$rank <= top_k, , drop = FALSE]
        }
      }
    }
  }

  # Optional Tier-3 Zero-PHI escalation
  if (!is.null(escalator)) {
    if (!is.function(escalator)) {
      stop("`escalator` must be a function(term_row, profile).", call. = FALSE)
    }
    esc_adds <- list()
    for (i in seq_len(nrow(q_df))) {
      row_i <- q_df[i, , drop = FALSE]
      if (isTRUE(row_i$phi_flag) && isTRUE(profile$block_phi)) {
        next
      }
      if (isTRUE(row_i$phi_flag)) {
        next
      }
      cur_c <- cand_df[cand_df$term_index == row_i$term_index, , drop = FALSE]
      top_sc <- if (nrow(cur_c) > 0L) max(cur_c$match_score, na.rm = TRUE) else 0
      if (top_sc < profile$review_threshold) {
        esc_res <- tryCatch(escalator(row_i, profile), error = function(e) {
          message(sprintf("Escalator error for '%s': %s", row_i$source_code, e$message))
          NULL
        })
        if (is.data.frame(esc_res) && nrow(esc_res) > 0L) {
          esc_norm <- data.frame(
            term_index = rep(row_i$term_index, nrow(esc_res)),
            source_code = rep(row_i$source_code, nrow(esc_res)),
            source_label = rep(row_i$source_label, nrow(esc_res)),
            rank = seq_len(nrow(esc_res)),
            concept_id = as.integer(esc_res$concept_id),
            concept_name = as.character(esc_res$concept_name),
            domain_id = as.character(esc_res$domain_id),
            vocabulary_id = as.character(esc_res$vocabulary_id),
            concept_class_id = if ("concept_class_id" %in% names(esc_res)) as.character(esc_res$concept_class_id) else rep("", nrow(esc_res)),
            standard_concept = if ("standard_concept" %in% names(esc_res)) as.character(esc_res$standard_concept) else rep("S", nrow(esc_res)),
            concept_code = if ("concept_code" %in% names(esc_res)) as.character(esc_res$concept_code) else rep("", nrow(esc_res)),
            matched_concept_id = as.integer(esc_res$concept_id),
            match_score = round(as.numeric(esc_res$match_score), 4),
            match_method = rep("escalator", nrow(esc_res)),
            stringsAsFactors = FALSE
          )
          esc_adds[[length(esc_adds) + 1L]] <- esc_norm
        }
      }
    }
    if (length(esc_adds) > 0L) {
      cand_df <- rbind(cand_df, do.call(rbind, esc_adds))
      ord <- order(cand_df$term_index, -cand_df$match_score, cand_df$concept_id)
      cand_df <- cand_df[ord, , drop = FALSE]
      dedup <- !duplicated(paste(cand_df$term_index, cand_df$concept_id, sep = "|"))
      cand_df <- cand_df[dedup, , drop = FALSE]
      cand_df$rank <- as.integer(stats::ave(seq_len(nrow(cand_df)), cand_df$term_index, FUN = seq_along))
      cand_df <- cand_df[cand_df$rank <= top_k, , drop = FALSE]
    }
  }
  rownames(cand_df) <- NULL

  # Enforce strict_code_guard: coded identifiers missing exact_code match cannot auto-approve
  if (isTRUE(profile$strict_code_guard) && nrow(cand_df) > 0L) {
    is_coded_term <- grepl("^([0-9]{5,}|[0-9]+-[0-9])$", trimws(cand_df$source_code))
    not_exact <- !(cand_df$match_method %in% c("exact_code", "escalator"))
    guard_idx <- is_coded_term & not_exact & cand_df$match_score >= profile$auto_threshold
    if (any(guard_idx)) {
      cand_df$match_score[guard_idx] <- round(max(0.0, profile$auto_threshold - 0.01), 4)
      ord <- order(cand_df$term_index, -cand_df$match_score, cand_df$concept_id)
      cand_df <- cand_df[ord, , drop = FALSE]
      cand_df$rank <- as.integer(stats::ave(seq_len(nrow(cand_df)), cand_df$term_index, FUN = seq_along))
    }
  }

  # Assemble primary mapping row per term
  top1 <- cand_df[cand_df$rank == 1L, , drop = FALSE]
  map_rows <- vector("list", nrow(q_df))
  for (i in seq_len(nrow(q_df))) {
    qi <- q_df[i, , drop = FALSE]
    is_blocked <- isTRUE(qi$phi_blocked)
    hit <- top1[top1$term_index == qi$term_index, , drop = FALSE]
    is_abstained <- FALSE
    if (!is_blocked && nrow(hit) > 0L && (profile$abstain_below %||% 0.0) > 0.0) {
      if ((hit$match_method[[1L]] %in% c("bm25", "trigram")) && as.numeric(hit$match_score[[1L]]) < profile$abstain_below) {
        is_abstained <- TRUE
      }
    }
    if (is_blocked || nrow(hit) == 0L || is_abstained) {
      sc <- if (is_abstained) round(as.numeric(hit$match_score[[1L]]), 4) else 0.0
      tier <- if (is_blocked) "phi_blocked" else "tier3_escalate"
      st <- if (is_blocked) "PHI_BLOCKED" else "UNMAPPED"
      map_rows[[i]] <- data.frame(
        mapping_id = i,
        term_index = qi$term_index,
        source_code = qi$source_code,
        source_label = qi$source_label,
        norm_query = qi$norm_query,
        source_frequency = qi$source_frequency,
        domain_hint = qi$domain_hint,
        vocabulary_hint = qi$vocabulary_hint,
        phi_flag = qi$phi_flag,
        phi_reason = qi$phi_reason,
        concept_id = NA_integer_,
        concept_name = NA_character_,
        domain_id = NA_character_,
        vocabulary_id = NA_character_,
        concept_class_id = NA_character_,
        standard_concept = NA_character_,
        concept_code = NA_character_,
        matched_concept_id = NA_integer_,
        match_score = sc,
        match_method = if (is_blocked) "phi_blocked" else if (is_abstained) "abstained" else "unmapped",
        tier = tier,
        mapping_status = st,
        equivalence = "UNMATCHED",
        predicate_id = "skos:relatedMatch",
        mapping_justification = "semapv:LexicalMatching",
        reviewer_id = "",
        reviewed_at_utc = "",
        comment = if (is_blocked) paste0("Blocked PHI: ", qi$phi_reason) else if (is_abstained) sprintf("Abstained below %.2f threshold", profile$abstain_below) else "",
        stringsAsFactors = FALSE
      )
    } else {
      sc <- as.numeric(hit$match_score[[1L]])
      tier <- if (sc >= profile$auto_threshold) {
        "tier1_auto"
      } else if (sc >= profile$review_threshold) {
        "tier2_hitl"
      } else {
        "tier3_escalate"
      }
      st <- if (tier == "tier1_auto") "AUTO_CANDIDATE" else "UNCHECKED"
      eq <- if (sc >= profile$auto_threshold) "EQUAL" else "INEXACT"
      pred <- if (sc >= profile$auto_threshold) "skos:exactMatch" else if (sc >= profile$review_threshold) "skos:closeMatch" else "skos:relatedMatch"
      map_rows[[i]] <- data.frame(
        mapping_id = i,
        term_index = qi$term_index,
        source_code = qi$source_code,
        source_label = qi$source_label,
        norm_query = qi$norm_query,
        source_frequency = qi$source_frequency,
        domain_hint = qi$domain_hint,
        vocabulary_hint = qi$vocabulary_hint,
        phi_flag = qi$phi_flag,
        phi_reason = qi$phi_reason,
        concept_id = as.integer(hit$concept_id[[1L]]),
        concept_name = as.character(hit$concept_name[[1L]]),
        domain_id = as.character(hit$domain_id[[1L]]),
        vocabulary_id = as.character(hit$vocabulary_id[[1L]]),
        concept_class_id = if ("concept_class_id" %in% names(hit)) as.character(hit$concept_class_id[[1L]]) else "",
        standard_concept = as.character(hit$standard_concept[[1L]]),
        concept_code = as.character(hit$concept_code[[1L]]),
        matched_concept_id = as.integer(hit$matched_concept_id[[1L]]),
        match_score = sc,
        match_method = as.character(hit$match_method[[1L]]),
        tier = tier,
        mapping_status = st,
        equivalence = eq,
        predicate_id = pred,
        mapping_justification = if (identical(hit$match_method[[1L]], "escalator")) "semapv:SemanticSimilarityThresholdMatching" else "semapv:LexicalMatching",
        reviewer_id = "",
        reviewed_at_utc = "",
        comment = if (isTRUE(qi$phi_flag)) paste0("Redacted PHI before local map: ", qi$phi_reason) else "",
        stringsAsFactors = FALSE
      )
    }
  }
  mappings_df <- do.call(rbind, map_rows)
  rownames(mappings_df) <- NULL

  # Remove helper columns from candidates export
  if (!("concept_class_id" %in% names(cand_df))) {
    cand_df$concept_class_id <- character(nrow(cand_df))
  }
  cand_df <- cand_df[, c(
    "term_index", "source_code", "source_label", "rank", "concept_id",
    "concept_name", "domain_id", "vocabulary_id", "standard_concept",
    "concept_code", "matched_concept_id", "match_score", "match_method"
  ), drop = FALSE]

  audit_log <- data.frame(
    timestamp_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    action = "map_terms",
    actor = "rusagi",
    n_terms = nrow(q_df),
    details = sprintf(
      "tier1=%d; tier2=%d; tier3=%d; phi_blocked=%d",
      sum(mappings_df$tier == "tier1_auto"),
      sum(mappings_df$tier == "tier2_hitl"),
      sum(mappings_df$tier == "tier3_escalate"),
      sum(mappings_df$tier == "phi_blocked")
    ),
    stringsAsFactors = FALSE
  )

  structure(
    list(
      mappings = mappings_df,
      candidates = cand_df,
      audit_log = audit_log,
      meta = list(
        package = "rusagi",
        format_version = "rusagi_mapping_v1",
        mapped_at_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
        preset = profile$preset,
        auto_threshold = profile$auto_threshold,
        review_threshold = profile$review_threshold
      )
    ),
    class = "usg_mapping_result"
  )
}

#' @export
print.usg_mapping_result <- function(x, ...) {
  m <- x$mappings
  cat(sprintf("<usg_mapping_result preset='%s'>\n", x$meta$preset))
  cat(sprintf(
    "  terms: %d | tier1_auto: %d | tier2_hitl: %d | tier3: %d | phi_blocked: %d\n",
    nrow(m),
    sum(m$tier == "tier1_auto", na.rm = TRUE),
    sum(m$tier == "tier2_hitl", na.rm = TRUE),
    sum(m$tier == "tier3_escalate", na.rm = TRUE),
    sum(m$tier == "phi_blocked", na.rm = TRUE)
  ))
  if (nrow(m) > 0L) {
    prev_cols <- intersect(c("source_code", "source_label", "concept_id", "concept_name", "match_score", "tier", "mapping_status"), names(m))
    print(utils::head(m[, prev_cols, drop = FALSE], 10L), row.names = FALSE)
  }
  invisible(x)
}

#' @export
summary.usg_mapping_result <- function(object, ...) {
  m <- object$mappings
  list(
    n_mappings = nrow(m),
    n_unique_terms = length(unique(m$term_index)),
    by_tier = as.list(table(m$tier)),
    by_status = as.list(table(m$mapping_status)),
    mean_score = if (nrow(m) > 0L) round(mean(m$match_score, na.rm = TRUE), 4) else NA_real_,
    phi_blocked = sum(m$phi_flag, na.rm = TRUE)
  )
}
