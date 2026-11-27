test_that("usg_review_mappings supports approve, flag, reject, remap, and 1-to-many add_mapping", {
  idx <- usg_build_index(usg_demo_vocab())
  on.exit(usg_close_index(idx), add = TRUE)

  res <- usg_map_terms(
    data.frame(
      source_code = c("C1", "C2", "PHI1"),
      source_label = c("HTN", "Asthma", "S1234567A"),
      stringsAsFactors = FALSE
    ),
    idx
  )

  res <- usg_review_mappings(res, source_codes = "C1", action = "approve", equivalence = "EQUAL", reviewer = "dr_a", comment = "exact")
  res <- usg_review_mappings(res, source_codes = "C1", action = "add_mapping", concept_id = 313217L, index = idx, equivalence = "NARROWER", reviewer = "dr_a", comment = "secondary")
  res <- usg_review_mappings(res, source_codes = "C2", action = "remap", concept_id = 255573L, index = idx, reviewer = "dr_b")

  expect_error(usg_review_mappings(res, source_codes = "PHI1", action = "approve"), "PHI")

  m <- res$mappings
  expect_equal(sum(m$source_code == "C1"), 2L)
  expect_true(313217L %in% m$concept_id[m$source_code == "C1"])
  expect_equal(m$concept_id[m$source_code == "C2"], 255573L)
  expect_equal(m$mapping_status[m$source_code == "C2"], "APPROVED")
  expect_true(nrow(res$audit_log) >= 4L)
})

test_that("usg_check_drift classifies OK, DEPRECATED, UPGRADED, NON_STANDARD, and MISSING concepts", {
  idx <- usg_build_index(usg_demo_vocab())
  on.exit(usg_close_index(idx), add = TRUE)

  stcm <- data.frame(
    source_code = c("S_OK", "S_DEP", "S_DEP_NOREP", "S_UPG", "S_NONSTD", "S_MISS"),
    target_concept_id = c(320128L, 9900001L, 9900003L, 9900002L, 45591027L, 88888888L),
    stringsAsFactors = FALSE
  )

  drift <- usg_check_drift(stcm, idx)
  expect_s3_class(drift, "usg_drift_report")
  expect_true(drift$summary$has_drift)
  expect_equal(drift$summary$ok, 1L)
  expect_equal(drift$summary$deprecated, 2L)
  expect_equal(drift$summary$upgraded, 1L)
  expect_equal(drift$summary$non_standard, 1L)
  expect_equal(drift$summary$missing, 1L)

  det <- drift$details
  expect_equal(det$replacement_concept_id[det$source_code == "S_DEP"], 201826L)
  expect_equal(det$replacement_concept_id[det$source_code == "S_UPG"], 197320L)
  expect_equal(det$replacement_concept_id[det$source_code == "S_NONSTD"], 320128L)
  expect_true(is.na(det$replacement_concept_id[det$source_code == "S_DEP_NOREP"]))
})
