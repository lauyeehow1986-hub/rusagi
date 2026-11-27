args <- commandArgs(trailingOnly = TRUE)
mode <- if (length(args) >= 1L) args[[1L]] else "upgraded"
query_csv <- if (length(args) >= 2L) args[[2L]] else file.path("benchmarks", "queries", "benchmark_terms.csv")
out_java <- if (length(args) >= 3L) args[[3L]] else file.path("benchmarks", "out_java")
out_r <- if (length(args) >= 4L) args[[4L]] else file.path("benchmarks", "out_r")

library(rusagi)
q_df <- utils::read.csv(query_csv, stringsAsFactors = FALSE)
j_preds <- utils::read.csv(file.path(out_java, "java_predictions.csv"), stringsAsFactors = FALSE)
r_preds <- utils::read.csv(file.path(out_r, sprintf("r_predictions_%s.csv", mode)), stringsAsFactors = FALSE)

calc_metrics <- function(preds_df, truth_df, label) {
  eval_q <- truth_df[truth_df$slice != "phi_safety", , drop = FALSE]
  slices <- c("OVERALL", unique(eval_q$slice))
  out <- vector("list", length(slices))
  for (i in seq_along(slices)) {
    sl <- slices[[i]]
    sub_q <- if (sl == "OVERALL") eval_q else eval_q[eval_q$slice == sl, , drop = FALSE]
    n <- nrow(sub_q)
    r1 <- 0L
    r5 <- 0L
    rr_sum <- 0.0
    for (k in seq_len(n)) {
      sc <- sub_q$source_code[[k]]
      exp_id <- as.integer(sub_q$expected_concept_id[[k]])
      p <- preds_df[preds_df$source_code == sc, , drop = FALSE]
      p <- p[order(p$rank), , drop = FALSE]
      cids <- as.integer(p$concept_id)
      hits <- which(cids == exp_id)
      if (length(hits) > 0L) {
        best_rk <- hits[[1L]]
        if (best_rk == 1L) r1 <- r1 + 1L
        if (best_rk <= 5L) r5 <- r5 + 1L
        if (best_rk <= 5L) rr_sum <- rr_sum + 1.0 / best_rk
      }
    }
    out[[i]] <- data.frame(
      engine = label,
      slice = sl,
      n = n,
      recall_at_1 = round(r1 / n, 4),
      recall_at_5 = round(r5 / n, 4),
      mrr = round(rr_sum / n, 4),
      stringsAsFactors = FALSE
    )
  }
  do.call(rbind, out)
}

m_java <- calc_metrics(j_preds, q_df, "Java Usagi v1.4.3")
m_r <- calc_metrics(r_preds, q_df, sprintf("rusagi (%s)", mode))
acc_cmp <- rbind(m_java, m_r)
print(acc_cmp)

# Interop & PHI audit
j_usagi_csv <- file.path(out_java, "java_usagi_export.csv")
r_usagi_csv <- file.path(out_r, sprintf("r_usagi_%s.csv", mode))
r_sssom_tsv <- file.path(out_r, sprintf("r_mappings_%s.sssom.tsv", mode))

j_u_raw <- utils::read.csv(j_usagi_csv, stringsAsFactors = FALSE)
r_u_raw <- utils::read.csv(r_usagi_csv, stringsAsFactors = FALSE)
phi_codes <- q_df$source_code[q_df$slice == "phi_safety"]
j_phi_leaked <- sum(j_u_raw$sourceCode %in% phi_codes)
r_phi_leaked_csv <- sum(r_u_raw$sourceCode %in% phi_codes)
r_sssom_txt <- paste(readLines(r_sssom_tsv), collapse = "\n")
r_phi_leaked_sssom <- sum(vapply(phi_codes, function(pc) grepl(pc, r_sssom_txt, fixed = TRUE), logical(1)))

cat(sprintf("\n=== PHI Safety Audit (of %d PHI terms) ===\n", length(phi_codes)))
cat(sprintf("Java Usagi leaked to CSV: %d / %d\n", j_phi_leaked, length(phi_codes)))
cat(sprintf("rusagi leaked to Usagi CSV: %d / %d | leaked to SSSOM TSV: %d / %d\n", r_phi_leaked_csv, length(phi_codes), r_phi_leaked_sssom, length(phi_codes)))

# Import Java Usagi export into rusagi + drift check
imp_j <- usg_read_usagi_csv(j_usagi_csv)
idx <- usg_open_index(file.path(out_r, sprintf("vocab_%s.duckdb", mode)), read_only = TRUE)
drift_j <- usg_check_drift(imp_j, idx)
usg_close_index(idx)
cat(sprintf("Imported Java Usagi CSV (%d rows) cleanly -> drift check OK=%d, unmapped=%d\n",
    nrow(imp_j$mappings), drift_j$summary$ok, drift_j$summary$unmapped))

if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(
    list(
      accuracy = acc_cmp,
      phi_audit = list(
        n_phi_terms = length(phi_codes),
        java_leaked = j_phi_leaked,
        rusagi_leaked_csv = r_phi_leaked_csv,
        rusagi_leaked_sssom = r_phi_leaked_sssom
      )
    ),
    file.path(out_r, sprintf("accuracy_summary_%s.json", mode)),
    auto_unbox = TRUE, pretty = TRUE
  )
}
