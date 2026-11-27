args <- commandArgs(trailingOnly = TRUE)
phase <- if (length(args) >= 1L) args[[1L]] else "query"
mode <- if (length(args) >= 2L) args[[2L]] else "upgraded"
vocab_dir <- if (length(args) >= 3L) args[[3L]] else file.path("benchmarks", "vocab")
query_csv <- if (length(args) >= 4L) args[[4L]] else file.path("benchmarks", "queries", "benchmark_terms.csv")
out_dir <- if (length(args) >= 5L) args[[5L]] else file.path("benchmarks", "out_r")

dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
idx_path <- file.path(out_dir, sprintf("vocab_%s_cold.duckdb", mode))

library(rusagi)
if (phase == "build") {
  t0 <- proc.time()[["elapsed"]]
  idx <- usg_build_index(vocab_dir, index_path = idx_path, overwrite = TRUE)
  usg_close_index(idx)
  t1 <- proc.time()[["elapsed"]]
  cat(sprintf("rusagi_build_in_script_sec=%.3f\n", t1 - t0))
} else {
  t0 <- proc.time()[["elapsed"]]
  idx <- usg_open_index(idx_path, read_only = TRUE)
  res <- usg_map_terms(
    terms = query_csv,
    index = idx,
    profile = usg_match_profile("global", strip_dosage_noise = TRUE),
    top_k = 5L
  )
  usg_write_usagi_csv(res, file.path(out_dir, sprintf("r_usagi_%s_cold.csv", mode)))
  usg_close_index(idx)
  t1 <- proc.time()[["elapsed"]]
  cat(sprintf("rusagi_query_in_script_sec=%.3f\n", t1 - t0))
}
