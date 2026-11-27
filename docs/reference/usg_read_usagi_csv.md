# Import an OHDSI Java Usagi CSV File into a Mapping Result

Import an OHDSI Java Usagi CSV File into a Mapping Result

## Usage

``` r
usg_read_usagi_csv(path)
```

## Arguments

- path:

  Path to an existing 17-column Usagi `.csv` export.

## Value

An S3 object of class `"usg_mapping_result"`.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
res <- usg_map_terms("HTN", idx)
out_csv <- tempfile(fileext = ".csv")
usg_write_usagi_csv(res, out_csv)
back <- usg_read_usagi_csv(out_csv)
nrow(back$mappings)
#> [1] 1
unlink(out_csv)
usg_close_index(idx)
```
