# Write an OHDSI Java Usagi-Compatible 17-Column CSV

Exports a `"usg_mapping_result"` using the exact 17 standard columns
expected by OHDSI Java Usagi (`sourceCode`, `sourceName`,
`sourceFrequency`, `sourceAutoAssignedConceptIds`, `matchScore`,
`mappingStatus`, `equivalence`, `statusSetBy`, `statusSetOn`,
`conceptId`, `conceptName`, `domainId`, `mappingType`, `comment`,
`createdBy`, `createdOn`, `assignedReviewer`), excluding any PHI-blocked
rows.

## Usage

``` r
usg_write_usagi_csv(result, path)
```

## Arguments

- result:

  A `"usg_mapping_result"` object.

- path:

  Output `.csv` file path.

## Value

Invisibly returns the normalized output file path.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
res <- usg_map_terms("HTN", idx)
out_csv <- tempfile(fileext = ".csv")
usg_write_usagi_csv(res, out_csv)
back <- usg_read_usagi_csv(out_csv)
unlink(out_csv)
usg_close_index(idx)
```
