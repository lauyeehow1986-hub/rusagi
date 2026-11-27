# Clinician Human-in-the-Loop Mapping Review and 1-to-Many Editing

Applies structured clinician review actions (`"approve"`, `"reject"`,
`"flag"`, `"remap"`, or `"add_mapping"` for 1-to-many compound OMOP
targets) to a `"usg_mapping_result"` object and records every action in
`audit_log`.

## Usage

``` r
usg_review_mappings(
  result,
  source_codes,
  action = c("approve", "reject", "flag", "remap", "add_mapping"),
  concept_id = NULL,
  index = NULL,
  equivalence = c("EQUAL", "EQUIVALENT", "WIDER", "NARROWER", "INEXACT", "UNMATCHED"),
  reviewer = "clinician",
  comment = ""
)
```

## Arguments

- result:

  A `"usg_mapping_result"` object from
  [`usg_map_terms()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md).

- source_codes:

  Character vector of `source_code` values (or `source_label` values if
  matching blank codes) to update.

- action:

  Review action: `"approve"` (default), `"reject"`, `"flag"`, `"remap"`,
  or `"add_mapping"`.

- concept_id:

  Target OMOP `concept_id` (required for `"remap"` and `"add_mapping"`).

- index:

  Optional `"usg_index"` object for looking up concept metadata when
  remapping to a concept outside `result$candidates`.

- equivalence:

  Mapping equivalence label: `"EQUAL"`, `"EQUIVALENT"`, `"WIDER"`,
  `"NARROWER"`, `"INEXACT"`, or `"UNMATCHED"`.

- reviewer:

  Character string naming the reviewing clinician or curator.

- comment:

  Optional audit comment string.

## Value

Updated `"usg_mapping_result"` object.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
res <- usg_map_terms(c("Paracetamol 500mg", "HTN"), idx)
res2 <- usg_review_mappings(
  res,
  source_codes = c("T1", "T2"),
  action = "approve",
  reviewer = "md_1"
)
summary(res2)$by_status
#> $APPROVED
#> [1] 2
#> 
usg_close_index(idx)
```
