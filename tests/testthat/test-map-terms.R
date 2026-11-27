test_that("usg_map_terms retrieves exact codes, clinical abbreviations, Commonwealth drugs, and typos accurately", {
  idx <- usg_build_index(usg_demo_vocab())
  on.exit(usg_close_index(idx), add = TRUE)

  # wr_extract_terms()-shaped data.frame
  terms <- data.frame(
    source_code = c("59621000", "DX_HTN", "DX_T2DM", "DX_TYPO", "RX_PARA", "RX_SALB", "LAB_HBA1C", "LAB_FBC", "PROC_CXR"),
    source_label = c(
      "High BP",
      "HTN",
      "T2DM",
      "Hypertnesion",
      "Paracetamol 500mg",
      "Salbutamol",
      "Haemoglobin A1c",
      "FBC",
      "CXR"
    ),
    frequency = c(100L, 200L, 150L, 10L, 300L, 80L, 75L, 65L, 40L),
    domain_hint = c("Condition", "Condition", "Condition", "Condition", "Drug", "Drug", "Measurement", "Measurement", "Procedure"),
    stringsAsFactors = FALSE
  )

  res <- usg_map_terms(terms, idx, profile = usg_match_profile("sg"))
  expect_s3_class(res, "usg_mapping_result")
  m <- res$mappings

  expect_equal(m$concept_id[m$source_code == "59621000"], 320128L)
  expect_equal(m$concept_id[m$source_code == "DX_HTN"], 320128L)
  expect_equal(m$concept_id[m$source_code == "DX_T2DM"], 201826L)
  expect_equal(m$concept_id[m$source_code == "DX_TYPO"], 320128L)
  expect_equal(m$concept_id[m$source_code == "RX_PARA"], 1125315L)
  expect_equal(m$concept_id[m$source_code == "RX_SALB"], 1154343L)
  expect_equal(m$concept_id[m$source_code == "LAB_HBA1C"], 3004410L)
  expect_equal(m$concept_id[m$source_code == "LAB_FBC"], 3000905L)
  expect_equal(m$concept_id[m$source_code == "PROC_CXR"], 4058286L)

  expect_equal(m$tier[m$source_code == "DX_HTN"], "tier1_auto")
  expect_true(m$match_score[m$source_code == "RX_PARA"] >= 0.75)

  # Clean drug score with dosage stripping enabled boosts to exact Tier 1
  res_strip <- usg_map_terms(
    data.frame(source_code = "RX_PARA", source_label = "Paracetamol 500mg", domain_hint = "Drug", stringsAsFactors = FALSE),
    idx,
    profile = usg_match_profile("sg", strip_dosage_noise = TRUE)
  )
  expect_equal(res_strip$mappings$concept_id[[1L]], 1125315L)
  expect_equal(res_strip$mappings$tier[[1L]], "tier1_auto")
})

test_that("usg_map_terms resolves non-standard concepts via Maps to and blocks PHI before escalation", {
  idx <- usg_build_index(usg_demo_vocab())
  on.exit(usg_close_index(idx), add = TRUE)

  escalated_labels <- character(0)
  mock_esc <- function(term_row, profile) {
    escalated_labels <<- c(escalated_labels, term_row$source_label[[1L]])
    if (grepl("unusual syndrome", tolower(term_row$source_label[[1L]]))) {
      return(data.frame(
        concept_id = 320128L,
        concept_name = "Essential hypertension",
        domain_id = "Condition",
        vocabulary_id = "SNOMED",
        standard_concept = "S",
        concept_code = "59621000",
        match_score = 0.84,
        stringsAsFactors = FALSE
      ))
    }
    NULL
  }

  terms <- data.frame(
    source_code = c("E11.9", "N02BE01", "UNK1", "S1234567A"),
    source_label = c("Diabetes T2 bill", "Paracetamol ATC", "Very unusual syndrome xyz", "John Doe NRIC"),
    domain_hint = c("Condition", "Drug", "Condition", ""),
    stringsAsFactors = FALSE
  )

  res <- usg_map_terms(terms, idx, escalator = mock_esc)
  m <- res$mappings

  # Non-standard E11.9 (45557113) maps to 201826; N02BE01 (21604254) maps to 1125315
  expect_equal(m$concept_id[m$source_code == "E11.9"], 201826L)
  expect_equal(m$matched_concept_id[m$source_code == "E11.9"], 45557113L)
  expect_equal(m$concept_id[m$source_code == "N02BE01"], 1125315L)

  # Tier-3 escalator invoked ONLY for UNK1, NEVER for PHI S1234567A
  expect_equal(m$concept_id[m$source_code == "UNK1"], 320128L)
  expect_equal(m$match_method[m$source_code == "UNK1"], "escalator")
  expect_equal(m$mapping_status[m$source_code == "S1234567A"], "PHI_BLOCKED")
  expect_true(is.na(m$concept_id[m$source_code == "S1234567A"]))
  expect_false("John Doe NRIC" %in% escalated_labels)
  expect_true("Very unusual syndrome xyz" %in% escalated_labels)
})
