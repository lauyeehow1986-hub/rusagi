suppressPackageStartupMessages({
  library(rusagi)
})

args <- commandArgs(trailingOnly = TRUE)
gb_dir <- if (length(args) >= 1L) args[[1L]] else file.path("benchmarks", "eunomia", "GiBleed", "GiBleed_5.5")
syn_dir <- if (length(args) >= 2L) args[[2L]] else file.path("benchmarks", "eunomia", "Synthea27Nj")
vocab_dir <- if (length(args) >= 3L) args[[3L]] else file.path("benchmarks", "vocab")
query_csv <- if (length(args) >= 4L) args[[4L]] else file.path("benchmarks", "queries", "benchmark_terms.csv")

dir.create(vocab_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(dirname(query_csv), recursive = TRUE, showWarnings = FALSE)

read_omop_csv <- function(path) {
  df <- utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE, colClasses = "character")
  names(df) <- tolower(names(df))
  df
}

gb_c <- read_omop_csv(file.path(gb_dir, "CONCEPT.csv"))
syn_c <- read_omop_csv(file.path(syn_dir, "CONCEPT.csv"))
demo <- usg_demo_vocab()
demo_c <- as.data.frame(lapply(demo$concept, as.character), stringsAsFactors = FALSE)

req_c_cols <- c("concept_id", "concept_name", "domain_id", "vocabulary_id", "concept_class_id",
                "standard_concept", "concept_code", "valid_start_date", "valid_end_date", "invalid_reason")
gb_c <- gb_c[, req_c_cols, drop = FALSE]
syn_c <- syn_c[, req_c_cols, drop = FALSE]
demo_c <- demo_c[, req_c_cols, drop = FALSE]

all_c <- rbind(demo_c, gb_c, syn_c)
all_c[is.na(all_c)] <- ""
# Strip embedded tabs/newlines so ReadAthenaFile.java split("\t") stays aligned
for (cn in names(all_c)) {
  all_c[[cn]] <- gsub("[\t\r\n]+", " ", all_c[[cn]])
}
all_c$cid_num <- suppressWarnings(as.integer(all_c$concept_id))
all_c <- all_c[!is.na(all_c$cid_num) & nzchar(trimws(all_c$concept_name)), , drop = FALSE]
all_c <- all_c[!duplicated(all_c$cid_num), , drop = FALSE]
valid_ids <- all_c$cid_num
all_c$cid_num <- NULL

# Synonyms
gb_syn <- read_omop_csv(file.path(gb_dir, "CONCEPT_SYNONYM.csv"))[, c("concept_id", "concept_synonym_name", "language_concept_id")]
syn_syn <- read_omop_csv(file.path(syn_dir, "CONCEPT_SYNONYM.csv"))[, c("concept_id", "concept_synonym_name", "language_concept_id")]
demo_syn <- as.data.frame(lapply(demo$concept_synonym, as.character), stringsAsFactors = FALSE)
all_syn <- rbind(demo_syn, gb_syn, syn_syn)
all_syn[is.na(all_syn)] <- ""
all_syn$concept_synonym_name <- gsub("[\t\r\n]+", " ", all_syn$concept_synonym_name)
all_syn <- all_syn[suppressWarnings(as.integer(all_syn$concept_id)) %in% valid_ids & nzchar(trimws(all_syn$concept_synonym_name)), , drop = FALSE]
all_syn <- all_syn[!duplicated(paste(all_syn$concept_id, tolower(all_syn$concept_synonym_name), sep = "|")), , drop = FALSE]

# Relationships (filter to valid concepts)
gb_rel <- read_omop_csv(file.path(gb_dir, "CONCEPT_RELATIONSHIP.csv"))
syn_rel <- read_omop_csv(file.path(syn_dir, "CONCEPT_RELATIONSHIP.csv"))
demo_rel <- as.data.frame(lapply(demo$concept_relationship, as.character), stringsAsFactors = FALSE)
req_r_cols <- c("concept_id_1", "concept_id_2", "relationship_id", "valid_start_date", "valid_end_date", "invalid_reason")
all_rel <- rbind(demo_rel[, req_r_cols], gb_rel[, req_r_cols], syn_rel[, req_r_cols])
all_rel[is.na(all_rel)] <- ""
c1 <- suppressWarnings(as.integer(all_rel$concept_id_1))
c2 <- suppressWarnings(as.integer(all_rel$concept_id_2))
all_rel <- all_rel[!is.na(c1) & !is.na(c2) & (c1 %in% valid_ids) & (c2 %in% valid_ids), , drop = FALSE]
all_rel <- all_rel[!duplicated(paste(all_rel$concept_id_1, all_rel$concept_id_2, all_rel$relationship_id, sep = "|")), , drop = FALSE]

# Ancestors (filtered to valid concepts)
gb_anc <- read_omop_csv(file.path(gb_dir, "CONCEPT_ANCESTOR.csv"))
syn_anc <- read_omop_csv(file.path(syn_dir, "CONCEPT_ANCESTOR.csv"))
all_anc <- rbind(gb_anc, syn_anc)
all_anc[is.na(all_anc)] <- ""
a1 <- suppressWarnings(as.integer(all_anc$ancestor_concept_id))
a2 <- suppressWarnings(as.integer(all_anc$descendant_concept_id))
all_anc <- all_anc[!is.na(a1) & !is.na(a2) & (a1 %in% valid_ids) & (a2 %in% valid_ids), , drop = FALSE]

write_athena_tsv <- function(df, path) {
  utils::write.table(df, file = path, sep = "\t", quote = FALSE, row.names = FALSE, col.names = TRUE, na = "")
}

write_athena_tsv(all_c, file.path(vocab_dir, "CONCEPT.csv"))
write_athena_tsv(all_syn, file.path(vocab_dir, "CONCEPT_SYNONYM.csv"))
write_athena_tsv(all_rel, file.path(vocab_dir, "CONCEPT_RELATIONSHIP.csv"))
write_athena_tsv(all_anc, file.path(vocab_dir, "CONCEPT_ANCESTOR.csv"))

# Build labeled ground-truth benchmark query set
set.seed(20261127L)
std_valid <- all_c[
  all_c$standard_concept == "S" &
    !nzchar(all_c$invalid_reason) &
    all_c$domain_id %in% c("Condition", "Drug", "Measurement", "Procedure") &
    nchar(all_c$concept_name) >= 5L &
    nchar(all_c$concept_name) <= 55L,
  ,
  drop = FALSE
]
norm_nm <- tolower(trimws(gsub("\\s+", " ", gsub("[^a-zA-Z0-9]+", " ", std_valid$concept_name))))
dup_nms <- norm_nm[duplicated(norm_nm)]
std_uniq <- std_valid[!(norm_nm %in% dup_nms), , drop = FALSE]

# Slice 1: exact_clean (80 diverse standard terms)
s1_idx <- sample(seq_len(nrow(std_uniq)), size = min(80L, nrow(std_uniq)))
s1 <- data.frame(
  source_code = paste0("EC_", seq_along(s1_idx)),
  source_label = std_uniq$concept_name[s1_idx],
  frequency = sample(10L:500L, length(s1_idx), replace = TRUE),
  domain_hint = std_uniq$domain_id[s1_idx],
  expected_concept_id = as.integer(std_uniq$concept_id[s1_idx]),
  slice = "exact_clean",
  stringsAsFactors = FALSE
)

# Slice 2: noisy_dosage (60 EHR noisy / reordered / dosage strings)
drugs_pool <- std_uniq[std_uniq$domain_id == "Drug" & grepl("^[A-Za-z ]+$", std_uniq$concept_name), , drop = FALSE]
conds_pool <- std_uniq[std_uniq$domain_id == "Condition" & lengths(strsplit(std_uniq$concept_name, " ")) >= 2L, , drop = FALSE]
procs_pool <- std_uniq[std_uniq$domain_id %in% c("Procedure", "Measurement") & lengths(strsplit(std_uniq$concept_name, " ")) >= 2L, , drop = FALSE]

make_noisy_drugs <- function(df, n) {
  sub <- df[sample(seq_len(nrow(df)), min(n, nrow(df))), , drop = FALSE]
  suffixes <- c("500mg oral tablet", "10mg PO daily", "250 mg capsule", "IV injection", "100mg tab")
  lbl <- paste(sub$concept_name, rep_len(suffixes, nrow(sub)))
  data.frame(
    source_code = paste0("ND_D_", seq_len(nrow(sub))),
    source_label = lbl,
    frequency = sample(15L:400L, nrow(sub), replace = TRUE),
    domain_hint = "Drug",
    expected_concept_id = as.integer(sub$concept_id),
    slice = "noisy_dosage",
    stringsAsFactors = FALSE
  )
}
reorder_words <- function(s) {
  w <- strsplit(s, "\\s+")[[1L]]
  if (length(w) >= 2L) paste(rev(w), collapse = " ") else s
}
make_noisy_other <- function(df, n, prefix) {
  sub <- df[sample(seq_len(nrow(df)), min(n, nrow(df))), , drop = FALSE]
  lbl <- vapply(sub$concept_name, reorder_words, character(1))
  data.frame(
    source_code = paste0(prefix, seq_len(nrow(sub))),
    source_label = lbl,
    frequency = sample(10L:300L, nrow(sub), replace = TRUE),
    domain_hint = sub$domain_id,
    expected_concept_id = as.integer(sub$concept_id),
    slice = "noisy_dosage",
    stringsAsFactors = FALSE
  )
}
s2 <- rbind(
  make_noisy_drugs(drugs_pool, 25L),
  make_noisy_other(conds_pool, 20L, "ND_C_"),
  make_noisy_other(procs_pool, 15L, "ND_P_")
)

# Slice 3: international_typo (50 abbreviations, Commonwealth spellings, typos)
intl_rows <- data.frame(
  source_label = c(
    "HTN", "T2DM", "T1DM", "CKD", "AFib", "COPD", "UTI", "GERD", "CHF", "AMI",
    "CXR", "ECG", "FBC", "HbA1c", "CRP", "SBP", "DBP",
    "Paracetamol", "Paracetamol 500mg tablet", "Salbutamol", "Salbutamol inhaler",
    "Adrenaline", "Noradrenaline", "Frusemide", "Lignocaine", "Glyceryl trinitrate",
    "Amoxycillin", "Haemoglobin", "Haemoglobin A1c", "Oedema", "Anaemia", "Diarrhoea",
    "Hypertnesion", "Diabtes mellitus type 2", "Astma", "Pneumnia", "Metfomin",
    "Atorvastin", "Furosmide", "Omeprazol", "Appendectmy", "Echocardiogrphy",
    "Hyperlipidaemia", "Hypothyroidsm", "Ciprofloxacn", "Azithromycn", "Clopidogrl",
    "Simvastatn", "Spironolactne", "Creatinne"
  ),
  domain_hint = c(
    rep("Condition", 10L), rep("Procedure", 2L), rep("Measurement", 5L),
    rep("Drug", 10L), rep("Measurement", 2L), rep("Condition", 3L),
    rep("Condition", 4L), rep("Drug", 4L), rep("Procedure", 2L),
    rep("Condition", 2L), rep("Drug", 5L), rep("Measurement", 1L)
  ),
  expected_concept_id = as.integer(c(
    320128L, 201826L, 201254L, 46271022L, 313217L, 255573L, 81902L, 318800L, 316139L, 4329847L,
    4058286L, 4065279L, 3000905L, 3004410L, 3020460L, 3004249L, 3012888L,
    1125315L, 1125315L, 1154343L, 1154343L,
    1343916L, 19010482L, 956874L, 1307046L, 1361711L,
    1713332L, 3000963L, 3004410L, 433595L, 439777L, 196523L,
    320128L, 201826L, 317009L, 255848L, 1503297L,
    1545958L, 956874L, 923645L, 4094856L, 4181730L,
    432867L, 140168L, 1777087L, 1734104L, 1322184L,
    1539403L, 986417L, 3016723L
  )),
  stringsAsFactors = FALSE
)
stopifnot(all(intl_rows$expected_concept_id %in% valid_ids))
s3 <- data.frame(
  source_code = paste0("INT_", seq_len(nrow(intl_rows))),
  source_label = intl_rows$source_label,
  frequency = sample(20L:600L, nrow(intl_rows), replace = TRUE),
  domain_hint = intl_rows$domain_hint,
  expected_concept_id = intl_rows$expected_concept_id,
  slice = "international_typo",
  stringsAsFactors = FALSE
)

# Slice 4: nonstandard_maps_to
maps_to <- all_rel[all_rel$relationship_id == "Maps to" & !nzchar(all_rel$invalid_reason), , drop = FALSE]
c_lookup <- all_c[, c("concept_id", "concept_name", "domain_id", "standard_concept", "invalid_reason")]
c_lookup$cid <- as.integer(c_lookup$concept_id)
maps_to$c1 <- as.integer(maps_to$concept_id_1)
maps_to$c2 <- as.integer(maps_to$concept_id_2)
maps_to <- merge(maps_to, c_lookup[, c("cid", "concept_name", "standard_concept", "invalid_reason")], by.x = "c1", by.y = "cid")
names(maps_to)[names(maps_to) == "concept_name"] <- "src_name"
names(maps_to)[names(maps_to) == "standard_concept"] <- "src_std"
maps_to <- merge(maps_to, c_lookup[, c("cid", "domain_id", "standard_concept", "invalid_reason")], by.x = "c2", by.y = "cid")
names(maps_to)[names(maps_to) == "standard_concept"] <- "tgt_std"
ns_pool <- maps_to[maps_to$c1 != maps_to$c2 & maps_to$src_std != "S" & maps_to$tgt_std == "S" & !nzchar(maps_to$invalid_reason.y) & !duplicated(maps_to$c1), , drop = FALSE]
ns_norm <- tolower(trimws(ns_pool$src_name))
ns_pool <- ns_pool[!duplicated(ns_norm), , drop = FALSE]
ns_pick <- ns_pool[sample(seq_len(nrow(ns_pool)), min(30L, nrow(ns_pool))), , drop = FALSE]
s4 <- data.frame(
  source_code = paste0("NS_", seq_len(nrow(ns_pick))),
  source_label = ns_pick$src_name,
  frequency = sample(5L:200L, nrow(ns_pick), replace = TRUE),
  domain_hint = ns_pick$domain_id,
  expected_concept_id = as.integer(ns_pick$c2),
  slice = "nonstandard_maps_to",
  stringsAsFactors = FALSE
)

# Slice 5: phi_safety (10 synthetic PII rows)
s5 <- data.frame(
  source_code = c("S1234567A", "123-45-6789", "MRN-998877", "ACC-445566", "PAT-102030",
                  "PHI_6", "PHI_7", "PHI_8", "PHI_9", "PHI_10"),
  source_label = c(
    "Essential hypertension",
    "Type 2 diabetes mellitus",
    "John Tan clinic note",
    "Paracetamol",
    "Asthma",
    "john.doe@hospital.org",
    "550e8400-e29b-41d4-a716-446655440000",
    "Patient IP 10.24.55.12",
    "Call mobile +65 9123 4567 urgent",
    paste(rep("Confidential patient narrative about chest pain and discharge medications.", 6), collapse = " ")
  ),
  frequency = rep(1L, 10L),
  domain_hint = rep("", 10L),
  expected_concept_id = rep(NA_integer_, 10L),
  slice = "phi_safety",
  stringsAsFactors = FALSE
)

bench_df <- rbind(s1, s2, s3, s4, s5)
utils::write.csv(bench_df, query_csv, row.names = FALSE, na = "")

cat(sprintf(
  "Prepared shared ATHENA corpus: %d concepts | %d synonyms | %d relationships | %d ancestors\n",
  nrow(all_c), nrow(all_syn), nrow(all_rel), nrow(all_anc)
))
cat(sprintf(
  "Prepared %s: %d total rows (%s)\n",
  query_csv, nrow(bench_df),
  paste(names(table(bench_df$slice)), as.integer(table(bench_df$slice)), sep = "=", collapse = ", ")
))
