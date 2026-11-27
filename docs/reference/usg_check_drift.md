# Detect Vocabulary Drift Against a Refreshed OMOP Index

Audits existing terminology mappings against a target `"usg_index"` (for
instance after an ATHENA or Singapore SS 719:2025 vocabulary refresh) to
detect deprecated (`invalid_reason = 'D'`), upgraded (`'U'`), downgraded
non-standard, or missing concept IDs, and surfaces recommended standard
replacements via `"Maps to"` relationships.

## Usage

``` r
usg_check_drift(mappings, index)
```

## Arguments

- mappings:

  A `"usg_mapping_result"`, a `data.frame` (STCM / SSSOM / Usagi), or a
  file path to an SSSOM TSV or Usagi CSV.

- index:

  A target `"usg_index"` representing the refreshed vocabulary.

## Value

An S3 object of class `"usg_drift_report"` containing `summary` and
`details`.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
legacy_stcm <- data.frame(
  source_code = c("DX_OK", "DX_DEP", "DX_UPG", "DX_NONSTD", "DX_MISS"),
  target_concept_id = c(320128L, 9900001L, 9900002L, 45591027L, 7777777L),
  stringsAsFactors = FALSE
)
drift <- usg_check_drift(legacy_stcm, idx)
print(drift)
#> <usg_drift_report>
#>   total: 5 | ok: 1 | deprecated: 1 | upgraded: 1 | non_standard: 1 | missing: 1 | unmapped: 0
#>  source_code target_concept_id drift_status replacement_concept_id
#>       DX_DEP           9900001   DEPRECATED                 201826
#>       DX_UPG           9900002     UPGRADED                 197320
#>    DX_NONSTD          45591027 NON_STANDARD                 320128
#>      DX_MISS           7777777      MISSING                     NA
#>      replacement_concept_name
#>      Type 2 diabetes mellitus
#>  Acute renal failure syndrome
#>        Essential hypertension
#>                          <NA>
usg_close_index(idx)
```
