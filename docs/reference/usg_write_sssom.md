# Write Terminology Mappings in SSSOM TSV Format

Exports a `"usg_mapping_result"` as a Simple Standard for Sharing
Ontological Mappings (SSSOM) TSV file with a YAML `#` metadata header
block containing CURIE prefixes, SKOS predicates, provenance, and
clinician review status.

## Usage

``` r
usg_write_sssom(
  result,
  path,
  mapping_set_id = "https://example.org/mappings/rusagi",
  mapping_set_title = "rusagi OMOP terminology mappings",
  curie_map = NULL,
  include_unmapped = FALSE
)
```

## Arguments

- result:

  A `"usg_mapping_result"` object.

- path:

  Output `.tsv` file path.

- mapping_set_id:

  URI identifying this mapping set.

- mapping_set_title:

  Title string stored in the SSSOM YAML header.

- curie_map:

  Optional named character vector of CURIE prefix expansions.

- include_unmapped:

  Logical; include unmapped or PHI-blocked rows (without leaking blocked
  PHI raw values). Default `FALSE`.

## Value

Invisibly returns the normalized output file path.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
res <- usg_map_terms("HTN", idx)
out_tsv <- tempfile(fileext = ".tsv")
usg_write_sssom(res, out_tsv)
back <- usg_read_sssom(out_tsv)
unlink(out_tsv)
usg_close_index(idx)
```
