test_that("v0.2.1 phi_action = 'redact_and_map' scrubs NRIC, maps locally, and blocks pure-PHI or notes", {
  idx <- usg_build_index(usg_demo_vocab())
  on.exit(usg_close_index(idx), add = TRUE)

  long_note <- paste(rep("patient presented with chest pain", 8L), collapse = " ")
  terms <- data.frame(
    source_code = c("S1234567A", "SG_PURE", "SG_LONG"),
    source_label = c("S1234567A HTN", "S1234567A", long_note),
    frequency = c(5L, 2L, 1L),
    domain_hint = c("Condition", "Condition", "Condition"),
    stringsAsFactors = FALSE
  )

  # 1. Default phi_action = "block" fails closed on S1234567A HTN
  prof_blk <- usg_match_profile("sg")
  expect_identical(prof_blk$phi_action, "block")
  res_blk <- usg_map_terms(terms[1, , drop = FALSE], idx, profile = prof_blk)
  expect_identical(res_blk$mappings$mapping_status[[1L]], "PHI_BLOCKED")
  expect_true(is.na(res_blk$mappings$concept_id[[1L]]))

  # 2. Optional phi_action = "redact_and_map" scrubs S1234567A and maps remaining HTN -> 320128 locally
  called_esc <- FALSE
  called_rr <- FALSE
  esc_fn <- function(row, prof) {
    called_esc <<- TRUE
    NULL
  }
  rr_fn <- function(qdf, cdf, prof) {
    called_rr <<- TRUE
    cdf
  }

  prof_red <- usg_match_profile("sg", phi_action = "redact_and_map")
  expect_identical(prof_red$phi_action, "redact_and_map")
  res_red <- usg_map_terms(terms, idx, profile = prof_red, escalator = esc_fn, reranker = rr_fn)
  mdf <- res_red$mappings

  # S1234567A HTN mapped to Essential hypertension (320128) with scrubbed source_label/code
  expect_identical(mdf$concept_id[[1L]], 320128L)
  expect_identical(mdf$source_label[[1L]], "HTN")
  expect_identical(mdf$source_code[[1L]], "REDACTED_1")
  expect_true(isTRUE(mdf$phi_flag[[1L]]))
  expect_true(grepl("Redacted PHI", mdf$comment[[1L]]))

  # Pure NRIC & >200-char clinical note still fail closed as PHI_BLOCKED
  expect_identical(mdf$mapping_status[[2L]], "PHI_BLOCKED")
  expect_identical(mdf$mapping_status[[3L]], "PHI_BLOCKED")

  # External escalator and reranker are NEVER invoked on PHI-flagged rows
  expect_false(called_esc)
  expect_false(called_rr)

  # Raw NRIC string appears nowhere in mappings, candidates, STCM, or SSSOM exports
  all_txt <- paste(unlist(mdf), collapse = " ")
  expect_false(grepl("S1234567A", all_txt, fixed = TRUE))
  expect_false(grepl("S1234567A", paste(unlist(res_red$candidates), collapse = " "), fixed = TRUE))

  stcm <- usg_write_stcm(res_red, source_vocabulary_id = "LOCAL_SG")
  expect_false(grepl("S1234567A", paste(unlist(stcm), collapse = " "), fixed = TRUE))

  tf_sssom <- tempfile(fileext = ".sssom.tsv")
  on.exit(unlink(tf_sssom), add = TRUE)
  usg_write_sssom(res_red, tf_sssom)
  expect_false(grepl("S1234567A", paste(readLines(tf_sssom, warn = FALSE), collapse = "\n"), fixed = TRUE))
})
