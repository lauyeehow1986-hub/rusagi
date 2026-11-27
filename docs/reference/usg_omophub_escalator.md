# Create an Optional Zero-PHI OMOPHub Tier-3 Escalator

Builds an optional escalation callback compatible with
[`usg_map_terms()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md)'s
`escalator` argument to query the OMOPHub REST API for non-PHI terms
whose local confidence falls below `review_threshold`. Refuses to
transmit any PHI-flagged term and fails softly with
[`message()`](https://rdrr.io/r/base/message.html) when offline, lacking
an API key, or when `'httr2'` is unavailable.

## Usage

``` r
usg_omophub_escalator(
  api_key = Sys.getenv("OMOPHUB_API_KEY"),
  base_url = "https://api.omophub.com/v1",
  vocab_ids = NULL,
  timeout_sec = 10
)
```

## Arguments

- api_key:

  OMOPHub API key. Defaults to `Sys.getenv("OMOPHUB_API_KEY")`.

- base_url:

  OMOPHub REST base URL. Default `"https://api.omophub.com/v1"`.

- vocab_ids:

  Optional character vector restricting OMOPHub vocabularies.

- timeout_sec:

  Numeric request timeout in seconds. Default `10`.

## Value

A `function(term_row, profile)` suitable for
[`usg_map_terms()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md).

## Examples

``` r
esc <- usg_omophub_escalator(api_key = "")
is.function(esc)
#> [1] TRUE
```
