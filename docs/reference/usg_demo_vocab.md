# Built-in Mini OMOP Vocabulary for Offline Testing and Vignettes

Returns a compact, self-contained Observational Medical Outcomes
Partnership ('OMOP') Common Data Model ('CDM') vocabulary list
(`concept`, `concept_synonym`, `concept_relationship`) covering
conditions, drugs, measurements, procedures, visits, genders, units,
non-standard source codes with `"Maps to"` targets, and sample
deprecated/upgraded concepts for vocabulary drift auditing.

## Usage

``` r
usg_demo_vocab()
```

## Value

A named `list` with three data frames: `concept`, `concept_synonym`, and
`concept_relationship`.

## Examples

``` r
vocab <- usg_demo_vocab()
names(vocab)
#> [1] "concept"              "concept_synonym"      "concept_relationship"
nrow(vocab$concept)
#> [1] 112
```
