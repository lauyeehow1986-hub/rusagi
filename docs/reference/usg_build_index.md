# Build a Zero-Extension DuckDB OMOP Vocabulary Index

Indexes OMOP `CONCEPT`, optional `CONCEPT_SYNONYM`, and optional
`CONCEPT_RELATIONSHIP` tables (from data frames, directories of ATHENA
`CSV`/`TSV`/`Parquet` files, or
[`usg_demo_vocab()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_demo_vocab.md))
into a self-contained DuckDB database with inverted Okapi BM25 postings,
IDF weights, optional character 3-grams, and `"Maps to"` standard
concept links. Uses only built-in DuckDB SQL functions (zero external
DuckDB extensions required).

## Usage

``` r
usg_build_index(
  vocab,
  index_path = NULL,
  overwrite = TRUE,
  include_synonyms = TRUE,
  include_non_standard = TRUE,
  build_trigrams = TRUE,
  memory_limit = NULL,
  threads = NULL
)
```

## Arguments

- vocab:

  Vocabulary source: a `list` with `concept` (and optional
  `concept_synonym`, `concept_relationship`), a directory containing
  ATHENA vocabulary files, or a named character vector of file paths.

- index_path:

  Optional file path for a persistent `.duckdb` index. When `NULL`
  (default), builds an ephemeral in-memory index.

- overwrite:

  Logical; overwrite an existing file at `index_path`. Default `TRUE`.

- include_synonyms:

  Logical; index `CONCEPT_SYNONYM` names alongside canonical
  `concept_name` entries. Default `TRUE`.

- include_non_standard:

  Logical; include non-standard concepts in searchable postings
  (canonical concepts remain in `usg_concepts` for drift and `"Maps to"`
  checks regardless). Default `TRUE`.

- build_trigrams:

  Logical; build character 3-gram inverted index for typo recovery.
  Default `TRUE`.

- memory_limit:

  Optional DuckDB memory limit string (e.g., `"2GB"`).

- threads:

  Optional DuckDB thread count. Automatically capped at `2` when CRAN
  check environment limits are active.

## Value

An S3 object of class `"usg_index"`.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
print(idx)
#> <usg_index (open) [:memory:]>
#>   concepts: 112 | docs: 124 | tokens: 183 | trigrams: 1085 | maps_to: 15
usg_index_info(idx)
#> $meta
#> $meta$format_version
#> [1] "rusagi_index_v1"
#> 
#> $meta$created_at_utc
#> [1] "2026-11-28T18:05:46Z"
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
usg_close_index(idx)
```
