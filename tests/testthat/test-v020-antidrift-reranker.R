test_that("v0.2.0 SG/Commonwealth normalization expands ward abbreviations and brands", {
  prof <- usg_match_profile("sg", strip_dosage_noise = TRUE, abstain_below = 0.65, strict_code_guard = TRUE)
  expect_identical(prof$abstain_below, 0.65)
  expect_true(isTRUE(prof$strict_code_guard))

  normed <- rusagi:::.usg_normalize_text(
    c("T. Panadol 500mg TDS PRN", "HLD / IHD", "eGFR check", "Glucophage 850mg BD"),
    profile = prof
  )
  expect_true(grepl("acetaminophen", normed[[1L]]))
  expect_true(grepl("hyperlipidemia", normed[[2L]]))
  expect_true(grepl("ischemic heart disease", normed[[2L]]))
  expect_true(grepl("estimated glomerular filtration rate", normed[[3L]]))
  expect_true(grepl("metformin", normed[[4L]]))
})

test_that("v0.2.0 abstain_below, strict_code_guard, and zero-PHI reranker work cleanly", {
  vocab <- usg_demo_vocab()
  # Inject an extra condition with similar text to test strict_code_guard + reranker
  vocab$concepts <- rbind(
    vocab$concepts,
    data.frame(
      concept_id = 999001L,
      concept_name = "Essential hypertension secondary disorder",
      domain_id = "Condition",
      vocabulary_id = "SNOMED",
      concept_class_id = "Clinical Finding",
      standard_concept = "S",
      concept_code = "EX999",
      invalid_reason = "",
      stringsAsFactors = FALSE
    )
  )
  idx <- usg_build_index(vocab)
  on.exit(usg_close_index(idx), add = TRUE)

  # 1. abstain_below = 0.65 abstains unmapped nonsense term (instead of forcing weak match)
  prof_abs <- usg_match_profile("sg", abstain_below = 0.65, strict_code_guard = TRUE)
  terms_abs <- data.frame(
    source_code = c("ZQX1", "9999999", "S1234567A"),
    source_label = c("ZQXWVUT totally unknown string", "Essential hypertension", "Essential hypertension"),
    frequency = c(20L, 15L, 1L),
    domain_hint = c("Measurement", "Condition", "Condition"),
    stringsAsFactors = FALSE
  )

  res_abs <- usg_map_terms(terms_abs, idx, profile = prof_abs)
  m_abs <- res_abs$mappings
  expect_identical(m_abs$mapping_status[[1L]], "UNMAPPED")
  expect_true(is.na(m_abs$concept_id[[1L]]))

  # strict_code_guard prevents unmatched numeric code 9999999 from hitting tier1_auto (>= 0.98)
  expect_true(m_abs$match_score[[2L]] < prof_abs$auto_threshold)
  expect_false(identical(m_abs$tier[[2L]], "tier1_auto"))

  # PHI row blocked
  expect_identical(m_abs$mapping_status[[3L]], "PHI_BLOCKED")

  # 2. reranker hook sees ZERO PHI rows and can promote an alternate standard candidate to rank 1
  seen_codes <- character(0)
  custom_rerank <- function(query_df, candidates_df, profile) {
    seen_codes <<- c(seen_codes, query_df$source_code)
    ti <- query_df$term_index[[1L]]
    rbind(
      candidates_df,
      data.frame(
        term_index = ti,
        source_code = query_df$source_code[[1L]],
        source_label = query_df$source_label[[1L]],
        rank = 1L,
        concept_id = 999001L,
        concept_name = "Essential hypertension secondary disorder",
        domain_id = "Condition",
        vocabulary_id = "SNOMED",
        concept_class_id = "Clinical Finding",
        standard_concept = "S",
        concept_code = "EX999",
        matched_concept_id = 999001L,
        match_score = 0.995,
        match_method = "semantic_rerank",
        stringsAsFactors = FALSE
      )
    )
  }
  prof_rr <- usg_match_profile("sg", strict_code_guard = FALSE)
  res_rr <- usg_map_terms(
    data.frame(
      source_code = c("DX_R1", "S1234567A"),
      source_label = c("Essential hypertension secondary disorder", "Essential hypertension"),
      stringsAsFactors = FALSE
    ),
    idx,
    profile = prof_rr,
    reranker = custom_rerank
  )
  expect_false("S1234567A" %in% seen_codes)
  expect_true("DX_R1" %in% seen_codes)
  expect_identical(res_rr$mappings$concept_id[[1L]], 999001L)
})
