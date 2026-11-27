# Close a Vocabulary Index Connection

Close a Vocabulary Index Connection

## Usage

``` r
usg_close_index(index)
```

## Arguments

- index:

  A `"usg_index"` object.

## Value

Invisibly returns `NULL`.

## Examples

``` r
idx <- usg_build_index(usg_demo_vocab())
usg_close_index(idx)
```
