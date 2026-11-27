args <- commandArgs(trailingOnly = TRUE)
mode <- if (length(args) >= 1L) args[[1L]] else "upgraded"
vocab_dir <- if (length(args) >= 2L) args[[2L]] else file.path("benchmarks", "vocab")
query_csv <- if (length(args) >= 3L) args[[3L]] else file.path("benchmarks", "queries", "benchmark_terms.csv")
out_dir <- if (length(args) >= 4L) args[[4L]] else file.path("benchmarks", "out_r")

dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
library(rusagi)

idx_path <- file.path(out_dir, sprintf("vocab_%s.duckdb", mode))
if (file.exists(idx_path)) unlink(idx_path)
if (file.exists(paste0(idx_path, ".wal"))) unlink(paste0(idx_path, ".wal"))

gc(reset = TRUE)
t0 <- proc.time()[["elapsed"]]
idx <- usg_build_index(vocab_dir, index_path = idx_path, overwrite = TRUE)
t1 <- proc.time()[["elapsed"]]
usg_close_index(idx)

idx_size_mb <- round(file.info(idx_path)$size / (1024^2), 3)

t2 <- proc.time()[["elapsed"]]
idx_q <- usg_open_index(idx_path, read_only = TRUE)
res <- usg_map_terms(
  terms = query_csv,
  index = idx_q,
  profile = usg_match_profile("global", strip_dosage_noise = TRUE),
  top_k = 5L
)
t3 <- proc.time()[["elapsed"]]

# Export predictions (top-5), SSSOM, and Usagi CSV
utils::write.csv(res$candidates, file.path(out_dir, sprintf("r_predictions_%s.csv", mode)), row.names = FALSE, na = "")
usg_write_sssom(res, file.path(out_dir, sprintf("r_mappings_%s.sssom.tsv", mode)))
usg_write_usagi_csv(res, file.path(out_dir, sprintf("r_usagi_%s.csv", mode)))
t4 <- proc.time()[["elapsed"]]
usg_close_index(idx_q)

mem_info <- gc()
peak_r_mb <- round(sum(mem_info[, 6L]), 2)

timings <- list(
  mode = mode,
  index_build_sec = round(t1 - t0, 3),
  index_disk_mb = idx_size_mb,
  query_in_process_sec = round(t3 - t2, 3),
  query_plus_exports_sec = round(t4 - t2, 3),
  peak_r_heap_mb = peak_r_mb,
  n_concepts = idx$meta$n_concepts,
  n_docs = idx$meta$n_docs,
  n_queries = nrow(res$mappings),
  phi_blocked = sum(res$mappings$phi_flag)
)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(timings, file.path(out_dir, sprintf("timings_rusagi_%s.json", mode)), auto_unbox = TRUE, pretty = TRUE)
}
print(timings)
