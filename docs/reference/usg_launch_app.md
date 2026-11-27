# Launch Interactive Clinician Review Workbench (Optional Shiny App)

Opens an interactive `'Shiny'` workbench for reviewing
`"usg_mapping_result"` candidate mappings, approving/rejecting/flagging
HITL queue rows, and exporting SSSOM TSV, OMOP `SOURCE_TO_CONCEPT_MAP`
CSV, or Usagi CSV files. Requires the optional `'shiny'` package.

## Usage

``` r
usg_launch_app(result = NULL, index = NULL, launch.browser = TRUE)
```

## Arguments

- result:

  Optional `"usg_mapping_result"` object to pre-load into the UI.

- index:

  Optional `"usg_index"` object for interactive candidate lookup.

- launch.browser:

  Logical; open system browser automatically. Default `TRUE`.

## Value

Invisibly returns the value from
[`shiny::runApp()`](https://rdrr.io/pkg/shiny/man/runApp.html) (or
starts the interactive Shiny session).

## Examples

``` r
if (FALSE) { # interactive() && requireNamespace("shiny", quietly = TRUE)
idx <- usg_build_index(usg_demo_vocab())
res <- usg_map_terms(c("HTN", "Paracetamol 500mg"), idx)
usg_launch_app(res, idx)
}
```
