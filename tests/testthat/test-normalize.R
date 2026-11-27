test_that("regional presets and match profiles initialize with expected defaults", {
  presets <- c("global", "us", "sg", "uk", "eu", "au", "ca")
  for (pr in presets) {
    p <- usg_match_profile(pr)
    expect_s3_class(p, "usg_match_profile")
    expect_equal(p$preset, pr)
    expect_true(length(p$target_vocabularies) >= 5L)
  }
  expect_true("SMST" %in% usg_match_profile("sg")$target_vocabularies)
  expect_true("dm+d" %in% usg_match_profile("uk")$target_vocabularies)
  expect_true("ICD10CM" %in% usg_match_profile("us")$target_vocabularies)
  expect_error(usg_match_profile(auto_threshold = 1.5), "auto_threshold")
  expect_error(usg_match_profile(review_threshold = 0.99, auto_threshold = 0.95), "review_threshold")
})

test_that("clinical abbreviation, Commonwealth drug, spelling, dosage, and custom normalizations work", {
  p <- usg_match_profile("sg", custom_synonyms = c("panadol" = "acetaminophen"))
  normed <- rusagi:::.usg_normalize_text(
    c("HTN", "T2DM", "FBC", "Paracetamol", "Salbutamol", "Haemoglobin", "Oedema", "Panadol"),
    p
  )
  expect_equal(normed[[1L]], "essential hypertension")
  expect_equal(normed[[2L]], "type 2 diabetes mellitus")
  expect_equal(normed[[3L]], "complete blood count")
  expect_equal(normed[[4L]], "acetaminophen")
  expect_equal(normed[[5L]], "albuterol")
  expect_equal(normed[[6L]], "hemoglobin")
  expect_equal(normed[[7L]], "edema")
  expect_equal(normed[[8L]], "acetaminophen")

  p_nodose <- usg_match_profile("global", strip_dosage_noise = TRUE)
  expect_equal(
    rusagi:::.usg_normalize_text("Paracetamol 500mg oral tablet", p_nodose),
    "acetaminophen"
  )

  p_raw <- usg_match_profile("global", expand_abbreviations = FALSE, normalize_commonwealth = FALSE)
  expect_equal(rusagi:::.usg_normalize_text("Paracetamol HTN", p_raw), "paracetamol htn")
})

test_that("Zero-PHI guard detects sensitive IDs without false positives on clinical terms", {
  codes <- c("S1234567A", "123-45-6789", "MRN-998877", "550e8400-e29b-41d4-a716-446655440000", "59621000", "I10", "RX001")
  labels <- c(
    "Patient NRIC",
    "SSN field",
    "john.doe@clinic.org",
    "UUID",
    "Essential hypertension 500mg",
    "Paracetamol 500 mg tablet",
    paste(rep("Detailed history word", 30), collapse = " ")
  )
  phi <- rusagi:::.usg_detect_phi_terms(codes, labels)
  expect_identical(phi$phi_flag, c(TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, TRUE))
  expect_match(phi$phi_reason[[1L]], "SG_NRIC_FIN")
  expect_match(phi$phi_reason[[2L]], "US_SSN")
  expect_match(phi$phi_reason[[3L]], "PATIENT_ID")
  expect_match(phi$phi_reason[[3L]], "EMAIL")
  expect_match(phi$phi_reason[[4L]], "UUID_GUID")
  expect_match(phi$phi_reason[[7L]], "FREE_TEXT")
})
