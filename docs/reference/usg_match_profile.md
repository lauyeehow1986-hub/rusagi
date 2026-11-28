# Create a Clinical Normalization and Vocabulary Matching Profile

Configures regional OMOP vocabulary preferences, clinical abbreviation
expansion, Commonwealth-to-US spelling and INN drug normalization,
optional dosage/route noise removal, three-tier confidence thresholds,
and Zero-PHI safeguards for
[`usg_map_terms()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md).

## Usage

``` r
usg_match_profile(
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
  abstain_below = 0,
  strict_code_guard = FALSE,
  phi_action = c("block", "redact_and_map")
)
```

## Arguments

- preset:

  Regional preset name: `"global"` (default), `"us"`, `"sg"`, `"uk"`,
  `"eu"`, `"au"`, or `"ca"`.

- target_domains:

  Optional character vector of preferred OMOP `domain_id` values (e.g.,
  `c("Condition", "Drug", "Measurement")`).

- target_vocabularies:

  Optional character vector of preferred OMOP `vocabulary_id` values.
  Defaults to standard clinical vocabularies suited for `preset`.

- standard_only:

  Logical; prefer/resolve to standard concepts
  (`standard_concept = 'S'`). Default `TRUE`.

- expand_abbreviations:

  Logical; expand common clinical shorthand such as `HTN`, `T2DM`,
  `CKD`, `FBC`, `CXR`, and `ECG`. Default `TRUE`.

- normalize_commonwealth:

  Logical; map UK/Commonwealth drug names and spellings (`paracetamol`
  -\> `acetaminophen`, `salbutamol` -\> `albuterol`, `haemoglobin` -\>
  `hemoglobin`, `oedema` -\> `edema`) to standard RxNorm/SNOMED forms.
  Default `TRUE`.

- strip_dosage_noise:

  Logical; strip strength and dosage-form tokens such as `500mg`,
  `tablet`, or `oral` when normalizing query labels. Default `FALSE`.

- custom_synonyms:

  Optional named character vector of custom regex or literal normalized
  replacements (`c(pattern = "replacement")`).

- auto_threshold:

  Confidence score in `(0, 1]` at or above which mappings route to
  `"tier1_auto"`. Default `0.98`.

- review_threshold:

  Confidence score in `[0, auto_threshold]` at or above which mappings
  route to `"tier2_hitl"` (and below which non-PHI terms route to
  `"tier3_escalate"`). Default `0.75`.

- block_phi:

  Logical; enforce Zero-PHI guard before matching and refuse external
  escalation on flagged terms. Default `TRUE`.

- abstain_below:

  Optional minimum lexical confidence threshold in
  `[0, review_threshold]` below which non-exact candidates abstain
  cleanly as `"UNMAPPED"` instead of emitting low-confidence fuzzy
  matches. Default `0.0` (disabled).

- strict_code_guard:

  Logical; prevent unmatched coded terms (e.g., 5+ digit SNOMED/RxNorm
  or hyphenated LOINC codes missing from local vocab) from
  auto-approving to `"tier1_auto"` via lexical text heuristics alone.
  Default `FALSE`.

- phi_action:

  How detected PHI tokens in source codes/labels are handled when
  `block_phi = TRUE`: `"block"` (default; fail closed as `PHI_BLOCKED`)
  or `"redact_and_map"` (strip detected inline PII tokens locally, keep
  external escalation/reranker disabled for that row, and map any
  remaining clinical phrase strictly inside the air-gapped index;
  pure-PHI or \>200-char notes still fail closed as `PHI_BLOCKED`).

## Value

An S3 object of class `"usg_match_profile"`.

## Examples

``` r
prof <- usg_match_profile("sg", strip_dosage_noise = TRUE)
print(prof)
#> <usg_match_profile preset='sg'>
#>   standard_only: TRUE | abbreviations: TRUE | commonwealth: TRUE | strip_dosage: TRUE
#>   tiers: auto >= 0.98 | hitl >= 0.75 | block_phi: TRUE (block)
#>   vocabularies: SNOMED, RxNorm, RxNorm Extension, LOINC, UCUM, ICD10AM, SMST, SDD
```
