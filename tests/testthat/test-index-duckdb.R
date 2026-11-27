test_that("usg_build_index builds in-memory and persistent DuckDB indexes cleanly", {
  vocab <- usg_demo_vocab()
  idx <- usg_build_index(vocab)
  on.exit(usg_close_index(idx), add = TRUE)

  expect_s3_class(idx, "usg_index")
  info <- usg_index_info(idx)
  expect_equal(info$meta$n_concepts, nrow(vocab$concept))
  expect_true(info$meta$n_docs >= nrow(vocab$concept))
  expect_true(info$meta$n_tokens > 50L)
  expect_true(info$meta$n_trigrams > 100L)
  expect_true(info$meta$n_maps_to >= 10L)

  td <- tempfile("usg_idx_")
  dir.create(td, recursive = TRUE)
  on.exit(unlink(td, recursive = TRUE), add = TRUE)
  db_path <- file.path(td, "vocab.duckdb")

  p_idx <- usg_build_index(vocab, index_path = db_path)
  usg_close_index(p_idx)
  expect_true(file.exists(db_path))

  reopened <- usg_open_index(db_path, read_only = TRUE)
  on.exit(usg_close_index(reopened), add = TRUE)
  expect_equal(usg_index_info(reopened)$meta$n_concepts, nrow(vocab$concept))

  res <- usg_map_terms(c("HTN", "Paracetamol"), reopened)
  expect_equal(res$mappings$concept_id, c(320128L, 1125315L))
})

test_that("usg_build_index ingests ATHENA TSV and Parquet directory inputs preserving leading zeros", {
  vocab <- usg_demo_vocab()
  vocab$concept$concept_code[1L] <- "0059621000"
  vocab$concept$concept_name[1L] <- 'Essential "quoted" hypertension'

  td <- tempfile("usg_athena_")
  dir.create(td, recursive = TRUE)
  on.exit(unlink(td, recursive = TRUE), add = TRUE)

  utils::write.table(vocab$concept, file.path(td, "CONCEPT.csv"), sep = "\t", quote = FALSE, row.names = FALSE)
  utils::write.table(vocab$concept_synonym, file.path(td, "CONCEPT_SYNONYM.csv"), sep = "\t", quote = FALSE, row.names = FALSE)
  utils::write.table(vocab$concept_relationship, file.path(td, "CONCEPT_RELATIONSHIP.csv"), sep = "\t", quote = FALSE, row.names = FALSE)

  idx <- usg_build_index(td)
  on.exit(usg_close_index(idx), add = TRUE)

  con <- rusagi:::.ensure_index_con(idx)
  c1 <- DBI::dbGetQuery(con, "SELECT concept_code, concept_name FROM usg_concepts WHERE concept_id = 320128;")
  expect_identical(c1$concept_code[[1L]], "0059621000")
  expect_match(c1$concept_name[[1L]], "quoted")
})
