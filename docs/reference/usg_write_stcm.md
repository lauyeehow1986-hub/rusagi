# Export Mappings to OMOP CDM v5.4 SOURCE_TO_CONCEPT_MAP

Converts a `"usg_mapping_result"` into an OMOP CDM v5.4 compliant
`SOURCE_TO_CONCEPT_MAP` data frame and optionally writes it to a `.csv`
file and/or directly into a live `DBIConnection` database table.

## Usage

``` r
usg_write_stcm(
  result,
  source_vocabulary_id,
  path = NULL,
  con = NULL,
  table_name = "source_to_concept_map",
  approved_only = TRUE,
  valid_start_date = "1970-01-01",
  valid_end_date = "2099-12-31",
  overwrite = TRUE
)
```

## Arguments

- result:

  A `"usg_mapping_result"` object.

- source_vocabulary_id:

  Character string naming the local `source_vocabulary_id` (e.g.,
  `"HOSP_DX_LOCAL"`).

- path:

  Optional `.csv` output path.

- con:

  Optional live `DBIConnection` to write `table_name`.

- table_name:

  Target database table name when `con` is supplied. Default
  `"source_to_concept_map"`.

- approved_only:

  Logical; export only `mapping_status == "APPROVED"` rows (`TRUE`,
  default) or all mapped non-rejected/non-PHI rows (`FALSE`).

- valid_start_date:

  Character date string `"YYYY-MM-DD"`. Default `"1970-01-01"`.

- valid_end_date:

  Character date string `"YYYY-MM-DD"`. Default `"2099-12-31"`.

- overwrite:

  Logical; overwrite `table_name` in `con`. Default `TRUE`.

## Value

Invisibly returns the `SOURCE_TO_CONCEPT_MAP` `data.frame`.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
res <- usg_map_terms(data.frame(source_code = "DX1", source_label = "HTN"), idx)
res <- usg_review_mappings(res, "DX1", action = "approve")
stcm <- usg_write_stcm(res, source_vocabulary_id = "LOCAL_DX")
stcm
#>   source_code source_concept_id source_vocabulary_id source_code_description
#> 1         DX1                 0             LOCAL_DX                     HTN
#>   target_concept_id target_vocabulary_id valid_start_date valid_end_date
#> 1            320128               SNOMED       1970-01-01     2099-12-31
#>   invalid_reason
#> 1           <NA>
usg_close_index(idx)
```
