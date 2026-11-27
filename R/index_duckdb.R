.open_duckdb_usg <- function(dbdir = ":memory:", read_only = FALSE, threads = NULL, memory_limit = NULL) {
  ephem_dir <- tempfile("usg_duckdb_")
  ext_dir <- file.path(ephem_dir, "extensions")
  sec_dir <- file.path(ephem_dir, "stored_secrets")
  tmp_dir <- file.path(ephem_dir, "tmp")
  dir.create(ext_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(sec_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(tmp_dir, recursive = TRUE, showWarnings = FALSE)

  cfg <- list(
    extension_directory = normalizePath(ext_dir, winslash = "/", mustWork = FALSE),
    secret_directory = normalizePath(sec_dir, winslash = "/", mustWork = FALSE),
    temp_directory = normalizePath(tmp_dir, winslash = "/", mustWork = FALSE)
  )
  in_cran_check <- nzchar(Sys.getenv("_R_CHECK_LIMIT_CORES_")) ||
    nzchar(Sys.getenv("_R_CHECK_PACKAGE_NAME_")) ||
    identical(Sys.getenv("NOT_CRAN"), "false")
  if (!is.null(threads)) {
    cfg$threads <- as.character(as.integer(threads))
  } else if (in_cran_check) {
    cfg$threads <- "2"
  }
  if (!is.null(memory_limit) && nzchar(memory_limit)) {
    cfg$memory_limit <- as.character(memory_limit)
  }

  con <- DBI::dbConnect(duckdb::duckdb(config = cfg), dbdir = dbdir, read_only = isTRUE(read_only))
  attr(con, "usg_ephemeral_dir") <- ephem_dir
  con
}

.close_duckdb_usg <- function(con) {
  if (is.null(con)) {
    return(invisible(NULL))
  }
  ephem_dir <- attr(con, "usg_ephemeral_dir")
  try(DBI::dbDisconnect(con, shutdown = TRUE), silent = TRUE)
  if (!is.null(ephem_dir) && dir.exists(ephem_dir)) {
    unlink(ephem_dir, recursive = TRUE)
  }
  invisible(NULL)
}

.quote_usg_ident <- function(x) {
  paste0("\"", gsub("\"", "\"\"", as.character(x), fixed = TRUE), "\"")
}

.esc_usg_sql <- function(x) {
  gsub("'", "''", as.character(x), fixed = TRUE)
}

.ensure_index_con <- function(index) {
  if (!inherits(index, "usg_index")) {
    stop("`index` must be an object created by usg_build_index() or usg_open_index().", call. = FALSE)
  }
  if (isTRUE(index$state$closed) || is.null(index$state$con)) {
    if (!isTRUE(index$ephemeral) && !is.null(index$index_path) && file.exists(index$index_path)) {
      index$state$con <- .open_duckdb_usg(
        dbdir = index$index_path,
        read_only = isTRUE(index$read_only),
        threads = index$threads,
        memory_limit = index$memory_limit
      )
      index$state$closed <- FALSE
    } else {
      stop("`index` connection is closed and cannot be reopened (ephemeral in-memory index).", call. = FALSE)
    }
  }
  index$state$con
}

.read_vocab_source_duckdb <- function(con, src, target_view) {
  q_view <- .quote_usg_ident(target_view)
  if (is.data.frame(src)) {
    reg_nm <- paste0("_usg_reg_", target_view)
    duckdb::duckdb_register(con, reg_nm, src, overwrite = TRUE)
    DBI::dbExecute(con, sprintf("CREATE OR REPLACE TEMP VIEW %s AS SELECT * FROM %s;", q_view, .quote_usg_ident(reg_nm)))
    return(invisible(reg_nm))
  }
  if (!is.character(src) || length(src) != 1L || !file.exists(src)) {
    stop(sprintf("Vocabulary source file not found: %s", as.character(src)), call. = FALSE)
  }
  ext <- tolower(tools::file_ext(src))
  norm_p <- normalizePath(src, winslash = "/", mustWork = TRUE)
  esc_p <- .esc_usg_sql(norm_p)
  if (ext == "parquet") {
    DBI::dbExecute(con, sprintf("CREATE OR REPLACE TEMP VIEW %s AS SELECT * FROM read_parquet('%s');", q_view, esc_p))
  } else {
    first_line <- tryCatch(readLines(src, n = 1L, warn = FALSE), error = function(e) "")
    is_tsv <- ext == "tsv" || (length(first_line) > 0L && grepl("\t", first_line[[1L]], fixed = TRUE))
    if (is_tsv) {
      sql <- sprintf(
        "CREATE OR REPLACE TEMP VIEW %s AS SELECT * FROM read_csv_auto('%s', delim = '\\t', quote = '', header = true, strict_mode = false, all_varchar = true);",
        q_view, esc_p
      )
    } else {
      sql <- sprintf(
        "CREATE OR REPLACE TEMP VIEW %s AS SELECT * FROM read_csv_auto('%s', header = true, strict_mode = false, all_varchar = true);",
        q_view, esc_p
      )
    }
    DBI::dbExecute(con, sql)
  }
  invisible(NULL)
}

.resolve_vocab_inputs <- function(vocab) {
  if (is.list(vocab) && !is.data.frame(vocab) && "concept" %in% names(vocab)) {
    return(list(
      concept = vocab$concept,
      concept_synonym = vocab$concept_synonym,
      concept_relationship = vocab$concept_relationship
    ))
  }
  if (is.character(vocab) && length(vocab) == 1L && dir.exists(vocab)) {
    files <- list.files(vocab, full.names = TRUE, recursive = FALSE)
    find_tbl <- function(stem) {
      pat <- sprintf("^%s\\.(csv|tsv|txt|parquet)$", stem)
      hits <- files[grepl(pat, basename(files), ignore.case = TRUE)]
      if (length(hits) > 0L) hits[[1L]] else NULL
    }
    con_file <- find_tbl("concept")
    if (is.null(con_file)) {
      stop(sprintf("No CONCEPT.(csv|tsv|txt|parquet) file found in directory: %s", vocab), call. = FALSE)
    }
    return(list(
      concept = con_file,
      concept_synonym = find_tbl("concept_synonym"),
      concept_relationship = find_tbl("concept_relationship")
    ))
  }
  if (is.character(vocab) && !is.null(names(vocab)) && "concept" %in% names(vocab)) {
    return(list(
      concept = vocab[["concept"]],
      concept_synonym = if ("concept_synonym" %in% names(vocab)) vocab[["concept_synonym"]] else NULL,
      concept_relationship = if ("concept_relationship" %in% names(vocab)) vocab[["concept_relationship"]] else NULL
    ))
  }
  stop(
    "`vocab` must be a list(concept=..., ...), a directory of ATHENA files, or a named character vector of file paths.",
    call. = FALSE
  )
}

#' Build a Zero-Extension DuckDB OMOP Vocabulary Index
#'
#' @description
#' Indexes OMOP `CONCEPT`, optional `CONCEPT_SYNONYM`, and optional
#' `CONCEPT_RELATIONSHIP` tables (from data frames, directories of ATHENA
#' `CSV`/`TSV`/`Parquet` files, or `usg_demo_vocab()`) into a self-contained
#' DuckDB database with inverted Okapi BM25 postings, IDF weights, optional
#' character 3-grams, and `"Maps to"` standard concept links. Uses only built-in
#' DuckDB SQL functions (zero external DuckDB extensions required).
#'
#' @param vocab Vocabulary source: a `list` with `concept` (and optional
#'   `concept_synonym`, `concept_relationship`), a directory containing ATHENA
#'   vocabulary files, or a named character vector of file paths.
#' @param index_path Optional file path for a persistent `.duckdb` index. When
#'   `NULL` (default), builds an ephemeral in-memory index.
#' @param overwrite Logical; overwrite an existing file at `index_path`.
#'   Default `TRUE`.
#' @param include_synonyms Logical; index `CONCEPT_SYNONYM` names alongside
#'   canonical `concept_name` entries. Default `TRUE`.
#' @param include_non_standard Logical; include non-standard concepts in
#'   searchable postings (canonical concepts remain in `usg_concepts` for drift
#'   and `"Maps to"` checks regardless). Default `TRUE`.
#' @param build_trigrams Logical; build character 3-gram inverted index for typo
#'   recovery. Default `TRUE`.
#' @param memory_limit Optional DuckDB memory limit string (e.g., `"2GB"`).
#' @param threads Optional DuckDB thread count. Automatically capped at `2` when
#'   CRAN check environment limits are active.
#'
#' @return An S3 object of class `"usg_index"`.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' print(idx)
#' usg_index_info(idx)
#' usg_close_index(idx)
usg_build_index <- function(
  vocab,
  index_path = NULL,
  overwrite = TRUE,
  include_synonyms = TRUE,
  include_non_standard = TRUE,
  build_trigrams = TRUE,
  memory_limit = NULL,
  threads = NULL
) {
  resolved <- .resolve_vocab_inputs(vocab)
  ephemeral <- is.null(index_path) || !nzchar(index_path)
  dbdir <- ":memory:"
  if (!ephemeral) {
    dir.create(dirname(index_path), recursive = TRUE, showWarnings = FALSE)
    if (file.exists(index_path)) {
      if (isTRUE(overwrite)) {
        unlink(index_path)
        unlink(paste0(index_path, ".wal"))
      } else {
        stop(sprintf("Index file already exists and `overwrite = FALSE`: %s", index_path), call. = FALSE)
      }
    }
    dbdir <- normalizePath(index_path, winslash = "/", mustWork = FALSE)
  }

  con <- .open_duckdb_usg(dbdir = dbdir, read_only = FALSE, threads = threads, memory_limit = memory_limit)
  ok <- FALSE
  on.exit(if (!ok) .close_duckdb_usg(con), add = TRUE)

  .read_vocab_source_duckdb(con, resolved$concept, "_stg_concept")
  con_cols <- tolower(DBI::dbGetQuery(con, "DESCRIBE _stg_concept;")$column_name)
  has_col <- function(nm) nm %in% con_cols
  sel_or <- function(nm, default_expr, cast_type = "VARCHAR") {
    if (has_col(nm)) {
      sprintf("COALESCE(CAST(%s AS %s), %s)", .quote_usg_ident(nm), cast_type, default_expr)
    } else {
      default_expr
    }
  }

  sql_concepts <- sprintf("
    CREATE TABLE usg_concepts AS
    SELECT
      TRY_CAST(concept_id AS BIGINT) AS concept_id,
      CAST(concept_name AS VARCHAR) AS concept_name,
      %s AS domain_id,
      %s AS vocabulary_id,
      %s AS concept_class_id,
      %s AS standard_concept,
      %s AS concept_code,
      %s AS valid_start_date,
      %s AS valid_end_date,
      %s AS invalid_reason,
      lower(trim(%s)) AS norm_code,
      trim(regexp_replace(lower(CAST(concept_name AS VARCHAR)), '[^a-z0-9]+', ' ', 'g')) AS norm_name
    FROM _stg_concept
    WHERE TRY_CAST(concept_id AS BIGINT) IS NOT NULL
      AND concept_name IS NOT NULL
      AND length(trim(CAST(concept_name AS VARCHAR))) > 0;
  ",
    sel_or("domain_id", "'Unknown'"),
    sel_or("vocabulary_id", "'Unknown'"),
    sel_or("concept_class_id", "''"),
    sel_or("standard_concept", "''"),
    sel_or("concept_code", "''"),
    sel_or("valid_start_date", "'1970-01-01'"),
    sel_or("valid_end_date", "'2099-12-31'"),
    sel_or("invalid_reason", "''"),
    sel_or("concept_code", "''")
  )
  DBI::dbExecute(con, sql_concepts)

  # Build Maps to table
  if (!is.null(resolved$concept_relationship)) {
    .read_vocab_source_duckdb(con, resolved$concept_relationship, "_stg_rel")
    rel_cols <- tolower(DBI::dbGetQuery(con, "DESCRIBE _stg_rel;")$column_name)
    rel_inv <- if ("invalid_reason" %in% rel_cols) "AND COALESCE(CAST(r.invalid_reason AS VARCHAR), '') = ''" else ""
    sql_maps <- sprintf("
      CREATE TABLE usg_maps_to AS
      SELECT DISTINCT
        TRY_CAST(r.concept_id_1 AS BIGINT) AS source_concept_id,
        TRY_CAST(r.concept_id_2 AS BIGINT) AS target_concept_id,
        c.concept_name AS target_concept_name,
        c.domain_id AS target_domain_id,
        c.vocabulary_id AS target_vocabulary_id,
        c.concept_class_id AS target_concept_class_id,
        c.standard_concept AS target_standard_concept,
        c.concept_code AS target_concept_code
      FROM _stg_rel r
      INNER JOIN usg_concepts c
        ON TRY_CAST(r.concept_id_2 AS BIGINT) = c.concept_id
      WHERE CAST(r.relationship_id AS VARCHAR) = 'Maps to'
        AND COALESCE(c.invalid_reason, '') = ''
        %s;
    ", rel_inv)
    DBI::dbExecute(con, sql_maps)
  } else {
    DBI::dbExecute(con, "
      CREATE TABLE usg_maps_to (
        source_concept_id BIGINT,
        target_concept_id BIGINT,
        target_concept_name VARCHAR,
        target_domain_id VARCHAR,
        target_vocabulary_id VARCHAR,
        target_concept_class_id VARCHAR,
        target_standard_concept VARCHAR,
        target_concept_code VARCHAR
      );
    ")
  }

  # Build usg_docs combining canonical names and optional synonyms
  std_filter <- if (isTRUE(include_non_standard)) "" else "AND standard_concept = 'S'"
  sql_docs_base <- sprintf("
    CREATE TEMP TABLE _usg_docs_raw AS
    SELECT
      concept_id,
      concept_name AS doc_text,
      norm_name AS norm_text,
      domain_id,
      vocabulary_id,
      standard_concept,
      invalid_reason,
      FALSE AS is_synonym
    FROM usg_concepts
    WHERE length(norm_name) > 0 %s
  ", std_filter)
  DBI::dbExecute(con, sql_docs_base)

  if (isTRUE(include_synonyms) && !is.null(resolved$concept_synonym)) {
    .read_vocab_source_duckdb(con, resolved$concept_synonym, "_stg_syn")
    syn_filter <- if (isTRUE(include_non_standard)) "" else "AND c.standard_concept = 'S'"
    sql_syn <- sprintf("
      INSERT INTO _usg_docs_raw
      SELECT
        c.concept_id,
        CAST(s.concept_synonym_name AS VARCHAR) AS doc_text,
        trim(regexp_replace(lower(CAST(s.concept_synonym_name AS VARCHAR)), '[^a-z0-9]+', ' ', 'g')) AS norm_text,
        c.domain_id,
        c.vocabulary_id,
        c.standard_concept,
        c.invalid_reason,
        TRUE AS is_synonym
      FROM _stg_syn s
      INNER JOIN usg_concepts c
        ON TRY_CAST(s.concept_id AS BIGINT) = c.concept_id
      WHERE s.concept_synonym_name IS NOT NULL
        AND length(trim(CAST(s.concept_synonym_name AS VARCHAR))) > 0
        %s;
    ", syn_filter)
    DBI::dbExecute(con, sql_syn)
  }

  DBI::dbExecute(con, "
    CREATE TABLE usg_docs AS
    SELECT
      ROW_NUMBER() OVER () AS doc_id,
      concept_id,
      doc_text,
      norm_text,
      CASE WHEN length(trim(norm_text)) = 0 THEN 0 ELSE CAST(len(string_split(trim(regexp_replace(norm_text, ' +', ' ', 'g')), ' ')) AS INTEGER) END AS doc_len,
      domain_id,
      vocabulary_id,
      standard_concept,
      invalid_reason,
      is_synonym
    FROM _usg_docs_raw
    WHERE length(norm_text) > 0;
  ")

  DBI::dbExecute(con, "
    CREATE TABLE usg_postings AS
    WITH raw_toks AS (
      SELECT doc_id, UNNEST(string_split(norm_text, ' ')) AS token
      FROM usg_docs
      WHERE length(norm_text) > 0
    )
    SELECT
      token,
      doc_id,
      CAST(COUNT(*) AS INTEGER) AS tf
    FROM raw_toks
    WHERE length(token) > 0
    GROUP BY token, doc_id;
  ")

  DBI::dbExecute(con, "
    CREATE TABLE usg_idf AS
    WITH stats AS (SELECT GREATEST(CAST(COUNT(*) AS DOUBLE), 1.0) AS n_docs FROM usg_docs)
    SELECT
      p.token,
      CAST(COUNT(*) AS BIGINT) AS df,
      ln(1.0 + (s.n_docs - CAST(COUNT(*) AS DOUBLE) + 0.5) / (CAST(COUNT(*) AS DOUBLE) + 0.5)) AS idf
    FROM usg_postings p, stats s
    GROUP BY p.token, s.n_docs;
  ")

  if (isTRUE(build_trigrams)) {
    DBI::dbExecute(con, "
      CREATE TABLE usg_trigrams AS
      WITH vocab_toks AS (
        SELECT token, CAST(GREATEST(length(token) - 2, 1) AS INTEGER) AS tok_n_tri
        FROM usg_idf
        WHERE length(token) >= 3
      )
      SELECT DISTINCT
        substr(token, pos, 3) AS trigram,
        token,
        tok_n_tri
      FROM vocab_toks,
      UNNEST(range(1, GREATEST(length(token) - 1, 1))) AS _t(pos);
    ")
  } else {
    DBI::dbExecute(con, "CREATE TABLE usg_trigrams (trigram VARCHAR, token VARCHAR, tok_n_tri INTEGER);")
  }

  try(DBI::dbExecute(con, "CREATE INDEX idx_usg_post_tok ON usg_postings(token);"), silent = TRUE)
  try(DBI::dbExecute(con, "CREATE INDEX idx_usg_idf_tok ON usg_idf(token);"), silent = TRUE)
  try(DBI::dbExecute(con, "CREATE INDEX idx_usg_tri_tri ON usg_trigrams(trigram);"), silent = TRUE)
  try(DBI::dbExecute(con, "CREATE INDEX idx_usg_concepts_id ON usg_concepts(concept_id);"), silent = TRUE)
  try(DBI::dbExecute(con, "CREATE INDEX idx_usg_concepts_code ON usg_concepts(norm_code);"), silent = TRUE)
  try(DBI::dbExecute(con, "CREATE INDEX idx_usg_docs_norm ON usg_docs(norm_text);"), silent = TRUE)
  if (!ephemeral) {
    try(DBI::dbExecute(con, "CHECKPOINT;"), silent = TRUE)
  }

  counts <- DBI::dbGetQuery(con, "
    SELECT
      (SELECT COUNT(*) FROM usg_concepts) AS n_concepts,
      (SELECT COUNT(*) FROM usg_docs) AS n_docs,
      (SELECT COUNT(*) FROM usg_idf) AS n_tokens,
      (SELECT COALESCE(AVG(CAST(doc_len AS DOUBLE)), 1.0) FROM usg_docs) AS avg_doc_len,
      (SELECT COUNT(*) FROM usg_maps_to) AS n_maps_to,
      (SELECT COUNT(*) FROM usg_trigrams) AS n_trigrams;
  ")

  meta_df <- data.frame(
    format_version = "rusagi_index_v1",
    created_at_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    n_concepts = as.integer(counts$n_concepts[[1L]]),
    n_docs = as.integer(counts$n_docs[[1L]]),
    n_tokens = as.integer(counts$n_tokens[[1L]]),
    avg_doc_len = as.numeric(counts$avg_doc_len[[1L]]),
    n_maps_to = as.integer(counts$n_maps_to[[1L]]),
    n_trigrams = as.integer(counts$n_trigrams[[1L]]),
    has_trigrams = isTRUE(build_trigrams),
    stringsAsFactors = FALSE
  )
  DBI::dbWriteTable(con, "usg_meta", meta_df, overwrite = TRUE)

  state <- new.env(parent = emptyenv())
  state$con <- con
  state$closed <- FALSE

  ok <- TRUE
  structure(
    list(
      index_path = if (ephemeral) NULL else dbdir,
      ephemeral = ephemeral,
      read_only = FALSE,
      threads = threads,
      memory_limit = memory_limit,
      meta = as.list(meta_df[1L, , drop = FALSE]),
      state = state
    ),
    class = "usg_index"
  )
}

#' Open an Existing Persistent DuckDB Vocabulary Index
#'
#' @param index_path File path to a `.duckdb` index created by `usg_build_index()`.
#' @param read_only Logical; open in read-only mode. Default `TRUE`.
#' @param threads Optional DuckDB thread count.
#' @param memory_limit Optional DuckDB memory limit string.
#'
#' @return An S3 object of class `"usg_index"`.
#' @export
#'
#' @examples
#' tmp <- tempfile(fileext = ".duckdb")
#' idx <- usg_build_index(usg_demo_vocab(), index_path = tmp)
#' usg_close_index(idx)
#' idx2 <- usg_open_index(tmp)
#' usg_index_info(idx2)
#' usg_close_index(idx2)
#' unlink(tmp)
usg_open_index <- function(index_path, read_only = TRUE, threads = NULL, memory_limit = NULL) {
  if (!is.character(index_path) || length(index_path) != 1L || !file.exists(index_path)) {
    stop(sprintf("Index file not found: %s", as.character(index_path)), call. = FALSE)
  }
  norm_p <- normalizePath(index_path, winslash = "/", mustWork = TRUE)
  con <- .open_duckdb_usg(dbdir = norm_p, read_only = isTRUE(read_only), threads = threads, memory_limit = memory_limit)
  ok <- FALSE
  on.exit(if (!ok) .close_duckdb_usg(con), add = TRUE)

  if (!("usg_meta" %in% DBI::dbListTables(con))) {
    stop("Database does not appear to be a valid rusagi index (missing `usg_meta`).", call. = FALSE)
  }
  meta_df <- DBI::dbGetQuery(con, "SELECT * FROM usg_meta LIMIT 1;")

  state <- new.env(parent = emptyenv())
  state$con <- con
  state$closed <- FALSE

  ok <- TRUE
  structure(
    list(
      index_path = norm_p,
      ephemeral = FALSE,
      read_only = isTRUE(read_only),
      threads = threads,
      memory_limit = memory_limit,
      meta = as.list(meta_df[1L, , drop = FALSE]),
      state = state
    ),
    class = "usg_index"
  )
}

#' Close a Vocabulary Index Connection
#'
#' @param index A `"usg_index"` object.
#'
#' @return Invisibly returns `NULL`.
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' usg_close_index(idx)
usg_close_index <- function(index) {
  if (!inherits(index, "usg_index")) {
    stop("`index` must be a 'usg_index' object.", call. = FALSE)
  }
  if (!is.null(index$state$con)) {
    .close_duckdb_usg(index$state$con)
    index$state$con <- NULL
  }
  index$state$closed <- TRUE
  invisible(NULL)
}

#' Summarize Vocabulary Breakdown of a DuckDB Index
#'
#' @param index A `"usg_index"` object.
#'
#' @return A `list` containing `meta` and `vocabularies` (per-vocabulary and
#'   per-domain concept counts).
#' @export
#'
#' @examples
#' idx <- usg_build_index(usg_demo_vocab())
#' info <- usg_index_info(idx)
#' info$meta$n_concepts
#' usg_close_index(idx)
usg_index_info <- function(index) {
  con <- .ensure_index_con(index)
  voc <- DBI::dbGetQuery(con, "
    SELECT
      vocabulary_id,
      domain_id,
      COUNT(*) AS n_concepts,
      SUM(CASE WHEN standard_concept = 'S' THEN 1 ELSE 0 END) AS n_standard
    FROM usg_concepts
    GROUP BY vocabulary_id, domain_id
    ORDER BY n_concepts DESC, vocabulary_id, domain_id;
  ")
  list(meta = index$meta, vocabularies = voc)
}

#' @export
print.usg_index <- function(x, ...) {
  loc <- if (isTRUE(x$ephemeral)) ":memory:" else x$index_path
  status <- if (isTRUE(x$state$closed)) "closed" else "open"
  cat(sprintf("<usg_index (%s) [%s]>\n", status, loc))
  cat(sprintf(
    "  concepts: %d | docs: %d | tokens: %d | trigrams: %d | maps_to: %d\n",
    x$meta$n_concepts,
    x$meta$n_docs,
    x$meta$n_tokens,
    x$meta$n_trigrams,
    x$meta$n_maps_to
  ))
  invisible(x)
}
