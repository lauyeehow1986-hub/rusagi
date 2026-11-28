# Map Clinical Source Terms to Standard OMOP Concepts

Performs batched, out-of-core DuckDB vocabulary mapping over source term
extracts (such as
[`rwhiterabbit::wr_extract_terms()`](https://lauyeehow1986-hub.github.io/rwhiterabbit/reference/wr_extract_terms.html)
data frames, generic CSV/TSV files, Java Usagi CSV exports, or character
vectors). Enforces Zero-PHI guards, executes exact code/label matches
followed by Okapi BM25

- character 3-gram + Jaro-Winkler reranking, resolves non-standard
  concepts via `"Maps to"` relationships, routes outputs across three
  governance tiers, and optionally escalates low-confidence non-PHI
  terms via `escalator`.

## Usage

``` r
usg_map_terms(
  terms,
  index,
  profile = usg_match_profile(),
  code_col = NULL,
  label_col = NULL,
  freq_col = NULL,
  domain_col = NULL,
  vocab_col = NULL,
  top_k = 5L,
  resolve_standard = TRUE,
  escalator = NULL,
  reranker = NULL
)
```

## Arguments

- terms:

  Input terms: character vector, `data.frame`, or path to a
  `.csv`/`.tsv` file.

- index:

  A `"usg_index"` object created by
  [`usg_build_index()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_build_index.md)
  or
  [`usg_open_index()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_open_index.md).

- profile:

  A `"usg_match_profile"` object from
  [`usg_match_profile()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_match_profile.md).

- code_col:

  Optional source code column name override.

- label_col:

  Optional source label column name override.

- freq_col:

  Optional source frequency column name override.

- domain_col:

  Optional OMOP domain hint column name override.

- vocab_col:

  Optional source vocabulary hint column name override.

- top_k:

  Integer number of top candidates retained per term. Default `5L`.

- resolve_standard:

  Logical; follow `"Maps to"` links when a matched concept is
  non-standard. Default `TRUE`.

- escalator:

  Optional `function(term_row, profile)` callback (such as
  [`usg_omophub_escalator()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_omophub_escalator.md))
  called strictly for non-PHI Tier-3 terms.

- reranker:

  Optional `function(query_df, candidates_df, profile)` local reranking
  hook (e.g., an air-gapped ONNX/SapBERT cosine reranker) called
  strictly on non-PHI rows after lexical candidate retrieval to return
  updated `candidates_df` scores. Default `NULL`.

## Value

An S3 object of class `"usg_mapping_result"`.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
res <- usg_map_terms(
  terms = data.frame(
    source_code = c("DX1", "RX1", "LAB1"),
    source_label = c("HTN", "Paracetamol 500mg", "Haemoglobin A1c"),
    frequency = c(50L, 30L, 20L),
    domain_hint = c("Condition", "Drug", "Measurement"),
    stringsAsFactors = FALSE
  ),
  index = idx
)
print(res)
#> <usg_mapping_result preset='global'>
#>   terms: 3 | tier1_auto: 1 | tier2_hitl: 2 | tier3: 0 | phi_blocked: 0
#>  source_code      source_label concept_id
#>          DX1               HTN     320128
#>          RX1 Paracetamol 500mg    1125315
#>         LAB1   Haemoglobin A1c    3004410
#>                              concept_name match_score       tier mapping_status
#>                    Essential hypertension      0.9920 tier1_auto AUTO_CANDIDATE
#>                             Acetaminophen      0.8501 tier2_hitl      UNCHECKED
#>  Hemoglobin A1c/Hemoglobin.total in Blood      0.9700 tier2_hitl      UNCHECKED
usg_close_index(idx)
```
