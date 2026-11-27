test_that("SSSOM TSV and Java Usagi 17-column CSV round-trip cleanly without leaking PHI", {
  idx <- usg_build_index(usg_demo_vocab())
  on.exit(usg_close_index(idx), add = TRUE)

  terms <- data.frame(
    source_code = c("DX1", "RX1", "S7654321Z"),
    source_label = c("HTN", "Paracetamol 500mg", "Patient PHI"),
    frequency = c(50L, 40L, 1L),
    domain_hint = c("Condition", "Drug", ""),
    stringsAsFactors = FALSE
  )
  res <- usg_map_terms(terms, idx)
  res <- usg_review_mappings(res, source_codes = c("DX1", "RX1"), action = "approve", reviewer = "clin_1", comment = "ok")

  td <- tempfile("usg_interop_")
  dir.create(td, recursive = TRUE)
  on.exit(unlink(td, recursive = TRUE), add = TRUE)

  sssom_f <- file.path(td, "map.sssom.tsv")
  usg_write_sssom(res, sssom_f)
  raw_txt <- paste(readLines(sssom_f), collapse = "\n")
  expect_match(raw_txt, "^#mapping_set_id:")
  expect_false(grepl("S7654321Z", raw_txt, fixed = TRUE))

  back_s <- usg_read_sssom(sssom_f)
  expect_s3_class(back_s, "usg_mapping_result")
  expect_equal(back_s$mappings$concept_id, c(320128L, 1125315L))
  expect_equal(back_s$mappings$mapping_status, c("APPROVED", "APPROVED"))

  usagi_f <- file.path(td, "map_usagi.csv")
  usg_write_usagi_csv(res, usagi_f)
  u_raw <- utils::read.csv(usagi_f, stringsAsFactors = FALSE, check.names = FALSE)
  expect_equal(ncol(u_raw), 17L)
  expect_false("S7654321Z" %in% u_raw$sourceCode)

  back_u <- usg_read_usagi_csv(usagi_f)
  expect_equal(back_u$mappings$concept_id, c(320128L, 1125315L))
  expect_equal(back_u$mappings$source_code, c("DX1", "RX1"))
})

test_that("usg_write_stcm writes OMOP CDM v5.4 CSV and DuckDB DBI table respecting approved_only", {
  idx <- usg_build_index(usg_demo_vocab())
  on.exit(usg_close_index(idx), add = TRUE)

  res <- usg_map_terms(
    data.frame(
      source_code = c("DX1", "RX1"),
      source_label = c("HTN", "Paracetamol 500mg"),
      stringsAsFactors = FALSE
    ),
    idx
  )
  res <- usg_review_mappings(res, source_codes = "DX1", action = "approve", reviewer = "clin_1")

  td <- tempfile("usg_stcm_")
  dir.create(td, recursive = TRUE)
  on.exit(unlink(td, recursive = TRUE), add = TRUE)
  stcm_csv <- file.path(td, "stcm.csv")

  con <- rusagi:::.open_duckdb_usg()
  on.exit(rusagi:::.close_duckdb_usg(con), add = TRUE)

  stcm_app <- usg_write_stcm(res, source_vocabulary_id = "LOCAL_SG", path = stcm_csv, con = con, approved_only = TRUE)
  expect_equal(nrow(stcm_app), 1L)
  expect_equal(stcm_app$target_concept_id[[1L]], 320128L)
  expect_equal(stcm_app$source_vocabulary_id[[1L]], "LOCAL_SG")
  expect_true(file.exists(stcm_csv))
  db_tbl <- DBI::dbGetQuery(con, "SELECT * FROM source_to_concept_map;")
  expect_equal(nrow(db_tbl), 1L)

  stcm_all <- usg_write_stcm(res, source_vocabulary_id = "LOCAL_SG", approved_only = FALSE)
  expect_equal(nrow(stcm_all), 2L)
})
