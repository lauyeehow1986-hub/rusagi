# Read an SSSOM TSV File Back into a Mapping Result

Read an SSSOM TSV File Back into a Mapping Result

## Usage

``` r
usg_read_sssom(path)
```

## Arguments

- path:

  Path to an existing SSSOM `.tsv` file.

## Value

An S3 object of class `"usg_mapping_result"`.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
res <- usg_map_terms("HTN", idx)
out_tsv <- tempfile(fileext = ".tsv")
usg_write_sssom(res, out_tsv)
back <- usg_read_sssom(out_tsv)
nrow(back$mappings)
#> [1] 1
unlink(out_tsv)
usg_close_index(idx)
```
