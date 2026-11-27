# Summarize Vocabulary Breakdown of a DuckDB Index

Summarize Vocabulary Breakdown of a DuckDB Index

## Usage

``` r
usg_index_info(index)
```

## Arguments

- index:

  A `"usg_index"` object.

## Value

A `list` containing `meta` and `vocabularies` (per-vocabulary and
per-domain concept counts).

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
info <- usg_index_info(idx)
info$meta$n_concepts
#> [1] 112
usg_close_index(idx)
```
