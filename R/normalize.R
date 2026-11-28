#' Create a Clinical Normalization and Vocabulary Matching Profile
#'
#' @description
#' Configures regional OMOP vocabulary preferences, clinical abbreviation
#' expansion, Commonwealth-to-US spelling and INN drug normalization, optional
#' dosage/route noise removal, three-tier confidence thresholds, and Zero-PHI
#' safeguards for `usg_map_terms()`.
#'
#' @param preset Regional preset name: `"global"` (default), `"us"`, `"sg"`,
#'   `"uk"`, `"eu"`, `"au"`, or `"ca"`.
#' @param target_domains Optional character vector of preferred OMOP
#'   `domain_id` values (e.g., `c("Condition", "Drug", "Measurement")`).
#' @param target_vocabularies Optional character vector of preferred OMOP
#'   `vocabulary_id` values. Defaults to standard clinical vocabularies suited
#'   for `preset`.
#' @param standard_only Logical; prefer/resolve to standard concepts
#'   (`standard_concept = 'S'`). Default `TRUE`.
#' @param expand_abbreviations Logical; expand common clinical shorthand such
#'   as `HTN`, `T2DM`, `CKD`, `FBC`, `CXR`, and `ECG`. Default `TRUE`.
#' @param normalize_commonwealth Logical; map UK/Commonwealth drug names and
#'   spellings (`paracetamol` -> `acetaminophen`, `salbutamol` -> `albuterol`,
#'   `haemoglobin` -> `hemoglobin`, `oedema` -> `edema`) to standard RxNorm/SNOMED
#'   forms. Default `TRUE`.
#' @param strip_dosage_noise Logical; strip strength and dosage-form tokens such
#'   as `500mg`, `tablet`, or `oral` when normalizing query labels. Default
#'   `FALSE`.
#' @param custom_synonyms Optional named character vector of custom regex or
#'   literal normalized replacements (`c(pattern = "replacement")`).
#' @param auto_threshold Confidence score in `(0, 1]` at or above which
#'   mappings route to `"tier1_auto"`. Default `0.98`.
#' @param review_threshold Confidence score in `[0, auto_threshold]` at or above
#'   which mappings route to `"tier2_hitl"` (and below which non-PHI terms route
#'   to `"tier3_escalate"`). Default `0.75`.
#' @param block_phi Logical; enforce Zero-PHI guard before matching and refuse
#'   external escalation on flagged terms. Default `TRUE`.
#' @param abstain_below Optional minimum lexical confidence threshold in
#'   `[0, review_threshold]` below which non-exact candidates abstain cleanly as
#'   `"UNMAPPED"` instead of emitting low-confidence fuzzy matches. Default
#'   `0.0` (disabled).
#' @param strict_code_guard Logical; prevent unmatched coded terms (e.g., 5+
#'   digit SNOMED/RxNorm or hyphenated LOINC codes missing from local vocab)
#'   from auto-approving to `"tier1_auto"` via lexical text heuristics alone.
#'   Default `FALSE`.
#' @param phi_action How detected PHI tokens in source codes/labels are handled
#'   when `block_phi = TRUE`: `"block"` (default; fail closed as `PHI_BLOCKED`)
#'   or `"redact_and_map"` (strip detected inline PII tokens locally, keep
#'   external escalation/reranker disabled for that row, and map any remaining
#'   clinical phrase strictly inside the air-gapped index; pure-PHI or >200-char
#'   notes still fail closed as `PHI_BLOCKED`).
#'
#' @return An S3 object of class `"usg_match_profile"`.
#' @export
#'
#' @examples
#' prof <- usg_match_profile("sg", strip_dosage_noise = TRUE)
#' print(prof)
usg_match_profile <- function(
  preset = c("global", "us", "sg", "uk", "eu", "au", "ca"),
  target_domains = NULL,
  target_vocabularies = NULL,
  standard_only = TRUE,
  expand_abbreviations = TRUE,
  normalize_commonwealth = TRUE,
  strip_dosage_noise = FALSE,
  custom_synonyms = NULL,
  auto_threshold = 0.98,
  review_threshold = 0.75,
  block_phi = TRUE,
  abstain_below = 0.0,
  strict_code_guard = FALSE,
  phi_action = c("block", "redact_and_map")
) {
  preset <- match.arg(preset)
  phi_action <- match.arg(phi_action)

  if (!is.numeric(auto_threshold) || length(auto_threshold) != 1L ||
      is.na(auto_threshold) || auto_threshold <= 0 || auto_threshold > 1) {
    stop("`auto_threshold` must be a numeric scalar in (0, 1].", call. = FALSE)
  }
  if (!is.numeric(review_threshold) || length(review_threshold) != 1L ||
      is.na(review_threshold) || review_threshold < 0 || review_threshold > auto_threshold) {
    stop("`review_threshold` must be in [0, auto_threshold].", call. = FALSE)
  }
  if (!is.numeric(abstain_below) || length(abstain_below) != 1L ||
      is.na(abstain_below) || abstain_below < 0 || abstain_below > review_threshold) {
    stop("`abstain_below` must be a numeric scalar in [0, review_threshold].", call. = FALSE)
  }

  default_vocabs <- switch(
    preset,
    global = c("SNOMED", "RxNorm", "RxNorm Extension", "LOINC", "UCUM", "Visit", "Gender"),
    us = c("SNOMED", "RxNorm", "LOINC", "UCUM", "ICD10CM", "CPT4", "CVX"),
    sg = c("SNOMED", "RxNorm", "RxNorm Extension", "LOINC", "UCUM", "ICD10AM", "SMST", "SDD"),
    uk = c("SNOMED", "RxNorm", "RxNorm Extension", "LOINC", "UCUM", "dm+d", "Read"),
    eu = c("SNOMED", "RxNorm", "RxNorm Extension", "LOINC", "UCUM", "ATC", "ICD10"),
    au = c("SNOMED", "RxNorm", "RxNorm Extension", "LOINC", "UCUM", "ICD10AM", "AMT"),
    ca = c("SNOMED", "RxNorm", "RxNorm Extension", "LOINC", "UCUM", "ICD10CA")
  )
  if (is.null(target_vocabularies)) {
    target_vocabularies <- default_vocabs
  } else {
    target_vocabularies <- as.character(target_vocabularies)
  }

  if (!is.null(target_domains)) {
    target_domains <- as.character(target_domains)
  }
  if (!is.null(custom_synonyms)) {
    if (!is.character(custom_synonyms) || is.null(names(custom_synonyms))) {
      stop("`custom_synonyms` must be a named character vector.", call. = FALSE)
    }
  }

  structure(
    list(
      preset = preset,
      target_domains = target_domains,
      target_vocabularies = target_vocabularies,
      standard_only = isTRUE(standard_only),
      expand_abbreviations = isTRUE(expand_abbreviations),
      normalize_commonwealth = isTRUE(normalize_commonwealth),
      strip_dosage_noise = isTRUE(strip_dosage_noise),
      custom_synonyms = custom_synonyms,
      auto_threshold = as.numeric(auto_threshold),
      review_threshold = as.numeric(review_threshold),
      block_phi = isTRUE(block_phi),
      abstain_below = as.numeric(abstain_below),
      strict_code_guard = isTRUE(strict_code_guard),
      phi_action = as.character(phi_action)
    ),
    class = "usg_match_profile"
  )
}

#' @export
print.usg_match_profile <- function(x, ...) {
  cat(sprintf("<usg_match_profile preset='%s'>\n", x$preset))
  cat(sprintf(
    "  standard_only: %s | abbreviations: %s | commonwealth: %s | strip_dosage: %s\n",
    as.character(x$standard_only),
    as.character(x$expand_abbreviations),
    as.character(x$normalize_commonwealth),
    as.character(x$strip_dosage_noise)
  ))
  cat(sprintf(
    "  tiers: auto >= %.2f | hitl >= %.2f | block_phi: %s (%s)\n",
    x$auto_threshold,
    x$review_threshold,
    as.character(x$block_phi),
    as.character(x$phi_action %||% "block")
  ))
  cat(sprintf("  vocabularies: %s\n", paste(x$target_vocabularies, collapse = ", ")))
  invisible(x)
}

.usg_clean_text <- function(x) {
  out <- as.character(x)
  out[is.na(out)] <- ""
  out <- tolower(out)
  out <- gsub("[^a-z0-9]+", " ", out)
  out <- gsub("\\s+", " ", out)
  trimws(out)
}

.usg_commonwealth_rules <- function() {
  c(
    "\\bparacetamol\\b" = "acetaminophen",
    "\\badrenaline\\b" = "epinephrine",
    "\\bnoradrenaline\\b" = "norepinephrine",
    "\\bsalbutamol\\b" = "albuterol",
    "\\bfrusemide\\b" = "furosemide",
    "\\blignocaine\\b" = "lidocaine",
    "\\bglyceryl trinitrate\\b" = "nitroglycerin",
    "\\bgtn\\b" = "nitroglycerin",
    "\\bpethidine\\b" = "meperidine",
    "\\bamoxycillin\\b" = "amoxicillin",
    "\\bhaemoglobin\\b" = "hemoglobin",
    "\\banaemia\\b" = "anemia",
    "\\boedema\\b" = "edema",
    "\\bdiarrhoea\\b" = "diarrhea",
    "\\boesophagus\\b" = "esophagus",
    "\\bpaediatric\\b" = "pediatric",
    "\\bleukaemia\\b" = "leukemia",
    "\\bhaemorrhage\\b" = "hemorrhage",
    "\\bischaemia\\b" = "ischemia",
    "\\bischaemic\\b" = "ischemic",
    "\\bdyspnoea\\b" = "dyspnea",
    "\\bapnoea\\b" = "apnea",
    "\\bhyperglycaemia\\b" = "hyperglycemia",
    "\\bhypoglycaemia\\b" = "hypoglycemia",
    "\\bsulphate\\b" = "sulfate",
    "\\btumour\\b" = "tumor",
    "\\bfoetal\\b" = "fetal",
    "\\bpanadol\\b" = "acetaminophen",
    "\\bglucophage\\b" = "metformin",
    "\\blipitor\\b" = "atorvastatin",
    "\\bnorvasc\\b" = "amlodipine",
    "\\bventolin\\b" = "albuterol",
    "\\blasix\\b" = "furosemide",
    "\\bplavix\\b" = "clopidogrel",
    "\\baugmentin\\b" = "amoxicillin clavulanate"
  )
}

.usg_abbreviation_rules <- function() {
  c(
    "\\bhtn\\b" = "essential hypertension",
    "\\bt2dm\\b" = "type 2 diabetes mellitus",
    "\\bt1dm\\b" = "type 1 diabetes mellitus",
    "\\bckd\\b" = "chronic kidney disease",
    "\\baki\\b" = "acute kidney injury",
    "\\barf\\b" = "acute renal failure",
    "\\bchf\\b" = "congestive heart failure",
    "\\bhf\\b" = "heart failure",
    "\\bami\\b" = "acute myocardial infarction",
    "\\bnstemi\\b" = "non st elevation myocardial infarction",
    "\\bstemi\\b" = "st elevation myocardial infarction",
    "\\bafib\\b" = "atrial fibrillation",
    "\\bcopd\\b" = "chronic obstructive pulmonary disease",
    "\\buti\\b" = "urinary tract infection",
    "\\bgerd\\b" = "gastroesophageal reflux disease",
    "\\bgord\\b" = "gastroesophageal reflux disease",
    "\\bcva\\b" = "cerebrovascular accident",
    "\\bdvt\\b" = "deep venous thrombosis",
    "\\besrd\\b" = "end stage renal disease",
    "\\besrf\\b" = "end stage renal disease",
    "\\bhld\\b" = "hyperlipidemia",
    "\\bihd\\b" = "ischemic heart disease",
    "\\bcad\\b" = "coronary artery disease",
    "\\bpci\\b" = "percutaneous coronary intervention",
    "\\bcabg\\b" = "coronary artery bypass graft",
    "\\bsob\\b" = "shortness of breath",
    "\\bcxr\\b" = "chest x ray",
    "\\becg\\b" = "electrocardiogram",
    "\\bekg\\b" = "electrocardiogram",
    "\\bfbc\\b" = "complete blood count",
    "\\bcbc\\b" = "complete blood count",
    "\\bhba1c\\b" = "hemoglobin a1c",
    "\\begfr\\b" = "estimated glomerular filtration rate",
    "\\bft4\\b" = "free thyroxine",
    "\\btsh\\b" = "thyroid stimulating hormone",
    "\\blft\\b" = "liver function test",
    "\\bcrp\\b" = "c reactive protein",
    "\\bsbp\\b" = "systolic blood pressure",
    "\\bdbp\\b" = "diastolic blood pressure",
    "\\bhr\\b" = "heart rate",
    "\\bbmi\\b" = "body mass index"
  )
}

.usg_normalize_text <- function(x, profile = usg_match_profile()) {
  out <- .usg_clean_text(x)
  if (length(out) == 0L) {
    return(out)
  }

  if (isTRUE(profile$strip_dosage_noise)) {
    out <- gsub("^t\\s+", "", out)
    out <- gsub("\\b[0-9]+(\\.[0-9]+)?(\\s+)?(mg|mcg|ug|g|kg|ml|l|iu|meq|mmol)\\b", " ", out)
    out <- gsub("\\b(oral|iv|im|sc|po|pr|sl|topical|tablet|tab|tabs|capsule|cap|caps|syrup|inj|injection|solution|susp|suspension|inhaler|cream|ointment|od|bd|bid|tid|tds|qds|qid|prn|on|om|sr|er|mr|cr|xr|neb|nebulizer|patch|puff|puffs)\\b", " ", out)
    out <- trimws(gsub("\\s+", " ", out))
  }

  if (isTRUE(profile$normalize_commonwealth)) {
    cw <- .usg_commonwealth_rules()
    for (pat in names(cw)) {
      out <- gsub(pat, cw[[pat]], out)
    }
  }

  if (isTRUE(profile$expand_abbreviations)) {
    abbr <- .usg_abbreviation_rules()
    for (pat in names(abbr)) {
      out <- gsub(pat, abbr[[pat]], out)
    }
  }

  if (!is.null(profile$custom_synonyms)) {
    cs <- profile$custom_synonyms
    for (pat in names(cs)) {
      key_clean <- .usg_clean_text(pat)
      val_clean <- .usg_clean_text(cs[[pat]])
      if (nzchar(key_clean)) {
        escaped <- gsub("([.|()\\^{}+$*?\\[\\]\\\\])", "\\\\\\1", key_clean)
        out <- gsub(paste0("\\b", escaped, "\\b"), val_clean, out)
      }
    }
  }

  out <- trimws(gsub("\\s+", " ", out))
  out
}

.usg_phi_patterns <- function() {
  list(
    SG_NRIC_FIN = "\\b[STFGMstfgm][0-9]{7}[A-Za-z]\\b",
    US_SSN = "\\b[0-9]{3}-[0-9]{2}-[0-9]{4}\\b",
    EMAIL = "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}",
    UUID_GUID = "\\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\\b",
    IPV4 = "\\b([0-9]{1,3}\\.){3}[0-9]{1,3}\\b",
    PHONE = "(\\+[0-9]{1,3}[\\s-][0-9]{4,}|\\([0-9]{3}\\)[\\s-]?[0-9]{3}-[0-9]{4}|\\b(tel|phone|mobile)[\\s:]+[+]?[0-9][0-9\\s-]{6,}[0-9])",
    PATIENT_ID = "\\b(MRN|ACC|PAT|NRIC)[-_:]?[0-9]{4,}\\b"
  )
}

.usg_redact_phi_text <- function(x) {
  out <- as.character(x)
  out[is.na(out)] <- ""
  too_long <- nchar(out) > 200L
  out[too_long] <- ""
  pats <- .usg_phi_patterns()
  for (pat in pats) {
    out[!too_long] <- gsub(pat, " ", out[!too_long], perl = TRUE)
  }
  out <- trimws(gsub("\\s+", " ", out))
  out
}

.usg_detect_phi_terms <- function(codes, labels) {
  codes_c <- as.character(codes)
  codes_c[is.na(codes_c)] <- ""
  labels_c <- as.character(labels)
  labels_c[is.na(labels_c)] <- ""

  n <- max(length(codes_c), length(labels_c))
  if (n == 0L) {
    return(data.frame(phi_flag = logical(0), phi_reason = character(0), stringsAsFactors = FALSE))
  }
  codes_c <- rep_len(codes_c, n)
  labels_c <- rep_len(labels_c, n)

  patterns <- .usg_phi_patterns()

  phi_flag <- logical(n)
  phi_reason <- character(n)

  for (nm in names(patterns)) {
    hit <- grepl(patterns[[nm]], codes_c, perl = TRUE) | grepl(patterns[[nm]], labels_c, perl = TRUE)
    if (any(hit)) {
      phi_flag[hit] <- TRUE
      phi_reason[hit] <- ifelse(nzchar(phi_reason[hit]), paste(phi_reason[hit], nm, sep = ";"), nm)
    }
  }

  free_text_hit <- nchar(labels_c) > 200L
  if (any(free_text_hit)) {
    phi_flag[free_text_hit] <- TRUE
    phi_reason[free_text_hit] <- ifelse(
      nzchar(phi_reason[free_text_hit]),
      paste(phi_reason[free_text_hit], "FREE_TEXT", sep = ";"),
      "FREE_TEXT"
    )
  }

  data.frame(phi_flag = phi_flag, phi_reason = phi_reason, stringsAsFactors = FALSE)
}
