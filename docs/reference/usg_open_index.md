# Open an Existing Persistent DuckDB Vocabulary Index

Open an Existing Persistent DuckDB Vocabulary Index

## Usage

``` r
usg_open_index(
  index_path,
  read_only = TRUE,
  threads = NULL,
  memory_limit = NULL
)
```

## Arguments

- index_path:

  File path to a `.duckdb` index created by
  [`usg_build_index()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_build_index.md).

- read_only:

  Logical; open in read-only mode. Default `TRUE`.

- threads:

  Optional DuckDB thread count.

- memory_limit:

  Optional DuckDB memory limit string.

## Value

An S3 object of class `"usg_index"`.

## Examples

``` r
tmp <- tempfile(fileext = ".duckdb")
idx <- usg_build_index(usg_demo_vocab(), index_path = tmp)
usg_close_index(idx)
idx2 <- usg_open_index(tmp)
usg_index_info(idx2)
#> $meta
#> $meta$format_version
#> [1] "rusagi_index_v1"
#> 
#> $meta$created_at_utc
#> [1] "2026-11-27T23:48:47Z"
#> 
#> $meta$n_concepts
#> [1] 112
#> 
#> $meta$n_docs
#> [1] 124
#> 
#> $meta$n_tokens
#> [1] 183
#> 
#> $meta$avg_doc_len
#> [1] 2.645161
#> 
#> $meta$n_maps_to
#> [1] 15
#> 
#> $meta$n_trigrams
#> [1] 1085
#> 
#> $meta$has_trigrams
#> [1] TRUE
#> 
#> 
#> $vocabularies
#>    vocabulary_id   domain_id n_concepts n_standard
#> 1         SNOMED   Condition         32         30
#> 2         RxNorm        Drug         29         28
#> 3          LOINC Measurement         20         20
#> 4         SNOMED   Procedure          9          9
#> 5        ICD10CM   Condition          7          0
#> 6           UCUM        Unit          4          4
#> 7            ATC        Drug          3          0
#> 8          Visit       Visit          3          3
#> 9         Gender      Gender          2          2
#> 10       ICD10AM   Condition          2          0
#> 11          SMST        Drug          1          0
#> 
usg_close_index(idx2)
unlink(tmp)
```
