test_that("rusagi operations leave options, working directory, GlobalEnv, and tempdir clean", {
  old_opts <- options()
  old_wd <- getwd()
  old_globals <- setdiff(ls(envir = .GlobalEnv, all.names = TRUE), ".Random.seed")
  old_tmp <- list.files(tempdir())

  out_dir <- tempfile("usg_hyg_")
  dir.create(out_dir, recursive = TRUE)
  on.exit(unlink(out_dir, recursive = TRUE), add = TRUE)

  idx <- usg_build_index(usg_demo_vocab())
  res <- usg_map_terms(
    data.frame(
      source_code = c("DX1", "RX1"),
      source_label = c("HTN", "Paracetamol 500mg"),
      stringsAsFactors = FALSE
    ),
    idx
  )
  res <- usg_review_mappings(res, source_codes = c("DX1", "RX1"), action = "approve")
  usg_write_sssom(res, file.path(out_dir, "m.tsv"))
  usg_write_usagi_csv(res, file.path(out_dir, "u.csv"))
  usg_write_stcm(res, source_vocabulary_id = "LOCAL", path = file.path(out_dir, "s.csv"))
  usg_check_drift(res, idx)
  usg_close_index(idx)
  unlink(out_dir, recursive = TRUE)

  expect_identical(getwd(), old_wd)
  expect_identical(setdiff(ls(envir = .GlobalEnv, all.names = TRUE), ".Random.seed"), old_globals)
  expect_identical(options()[names(old_opts)], old_opts)
  expect_identical(list.files(tempdir()), old_tmp)
})

test_that("usg_launch_app is exported as a function", {
  expect_true(is.function(usg_launch_app))
})
