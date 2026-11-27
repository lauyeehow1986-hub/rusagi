# rusagi

Privacy-preserving, pure-R and ‘DuckDB’ clinical terminology mapper
replacing the ‘OHDSI’ ‘Usagi’ tool for ‘OMOP’ Common Data Model (‘CDM’)
extract, transform, and load preparation.

**Documentation:** <https://lauyeehow1986-hub.github.io/rusagi/>\
**Source & Benchmark Scripts:**
<https://github.com/lauyeehow1986-hub/rusagi>

## Key Capabilities

- **Zero-extension ‘DuckDB’ ‘SQL’ Retrieval Engine**: Indexes local
  ‘ATHENA’ `CONCEPT`, `CONCEPT_SYNONYM`, and `CONCEPT_RELATIONSHIP`
  tables (`CSV`, `TSV`, or `Parquet`) using built-in ‘DuckDB’ ‘SQL’
  primitives — exact label lookup, Okapi ‘BM25’ full-text scoring,
  token-level character 3-gram fallback, and Jaro-Winkler reranking
  ([`usg_build_index()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_build_index.md),
  [`usg_map_terms()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md)).
- **International Clinical Normalization & Zero-‘PHI’ Guard**: Regional
  presets (`"global"`, `"us"`, `"sg"`, `"uk"`, `"eu"`, `"au"`, `"ca"`)
  expand clinical shorthand (`HTN`, `T2DM`, `CKD`, `FBC`, `CXR`),
  normalize Commonwealth-to-US drug names and spellings (`Paracetamol`
  -\> `Acetaminophen`, `Salbutamol` -\> `Albuterol`, `Haemoglobin` -\>
  `Hemoglobin`), strip dosage noise, and block protected health
  information (`PHI_BLOCKED`) before export or optional Tier-3
  escalation
  ([`usg_match_profile()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_match_profile.md),
  [`usg_omophub_escalator()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_omophub_escalator.md)).
- **Clinician Review & Drift Auditing**: Three-tier review workflow
  (`auto_approved`, `needs_review`, `phi_blocked`), interactive review
  queues
  ([`usg_review_mappings()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_review_mappings.md),
  [`usg_launch_app()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_launch_app.md)),
  and vocabulary drift verification across ‘ATHENA’ updates
  ([`usg_check_drift()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_check_drift.md)).
- **Standards Interoperability**: Bidirectional ‘SSSOM’ ‘TSV’
  ([`usg_write_sssom()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_sssom.md),
  [`usg_read_sssom()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_read_sssom.md)),
  ‘OMOP’ ‘CDM’ v5.4 `SOURCE_TO_CONCEPT_MAP`
  ([`usg_write_stcm()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_stcm.md)),
  and 17-column ‘Java’ ‘Usagi’ ‘CSV’
  ([`usg_write_usagi_csv()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_usagi_csv.md),
  [`usg_read_usagi_csv()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_read_usagi_csv.md)).

## Installation

Install the development version from ‘GitHub’:

`# install.packages("remotes")`` ``remotes``::`[`install_github`](https://remotes.r-lib.org/reference/install_github.html)`(``"lauyeehow1986-hub/rusagi"``)`` `` ``# Or using pak:`` ``# pak::pak("lauyeehow1986-hub/rusagi")`

Optional suggested packages enable interactive curation (`shiny`, `DT`)
and live Tier-3 vocabulary escalation via ‘REST’ (`httr2`, `jsonlite`):

[`install.packages`](https://rdrr.io/r/utils/install.packages.html)`(`[`c`](https://rdrr.io/r/base/c.html)`(``"shiny"``, ``"DT"``, ``"httr2"``, ``"jsonlite"``)``)`

## Benchmark vs. OHDSI Usagi (`v1.4.3`)

Evaluated head-to-head against official **‘OHDSI’ ‘Usagi’ `v1.4.3`**
(`Usagi_v1.4.3.jar`, ‘Java’ 8 + ‘Berkeley DB’ + ‘Lucene’) on a shared
open-source **‘OHDSI’ ‘Eunomia’** ‘ATHENA’ corpus (`2,490` concepts,
`1,074` synonyms, `5,257` relationships) across `216` labeled queries
(`206` accuracy terms + `10` synthetic ‘PHI’ cases):

| Metric | OHDSI Usagi `v1.4.3` | `rusagi` 0.1.0 | Result |
|:---|:---|:---|:---|
| **Index build time** | `1.072 s` | **`0.400 s`** in-process / **`0.829 s`** cold-start CLI | **1.29x - 2.68x faster** |
| **Batch query time (`216` terms)** | `9.281 s` | **`0.440 s`** in-process / **`0.821 s`** cold-start CLI | **11.30x - 21.09x faster** |
| **Overall <Recall@1> / <Recall@5> / MRR (`n = 206`)** | `0.8641` / `0.9029` / `0.8835` | **`0.9951` / `1.0000` / `0.9976`** | **+13.10 pp <Recall@1>** |
| **International, shorthand & typos (`n = 50`)** | `0.5200` <R@1> (`0.5800` MRR) | **`0.9800` <R@1> (`0.9900` MRR)** | **+46.00 pp <Recall@1>** |
| **Noisy dosage & reordered strings (`n = 60`)** | `0.9500` <R@1> (`0.9667` MRR) | **`1.0000` <R@1> (`1.0000` MRR)** | **+5.00 pp <Recall@1>** |
| **Zero-‘PHI’ safety (`10` PII rows)** | **`10 / 10` leaked to CSV** | **`0 / 10` leaked** (CSV & SSSOM TSV) | **Full export blocking** |
| **Usagi CSV interop** | 17-col CSV output | Imported 216 rows (`OK = 212`, `unmapped = 0`) | **Drop-in bidirectional interop** |

Read the full reproducible analysis and charts at
<https://lauyeehow1986-hub.github.io/rusagi/articles/benchmark.html>
(benchmark harness scripts at
<https://github.com/lauyeehow1986-hub/rusagi/tree/main/benchmarks>).

## Quick Start

[`library`](https://rdrr.io/r/base/library.html)`(`[`rusagi`](https://github.com/lauyeehow1986-hub/rusagi)`)`` `` ``# Build an offline index from the bundled demo vocabulary (or an ATHENA folder)`` ``idx`` ``<-`` `[`usg_build_index`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_build_index.md)`(`[`usg_demo_vocab`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_demo_vocab.md)`(``)``)`` `` ``# Map mixed abbreviations, Commonwealth terms, noisy dosages, and a synthetic ID`` ``terms`` ``<-`` `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(`` `` source_code ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"DX1"``, ``"RX1"``, ``"LAB1"``, ``"PHI1"``)``,`` `` source_label ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"HTN"``, ``"Paracetamol 500mg"``, ``"Haemoglobin A1c"``, ``"S1234567A"``)``,`` `` frequency ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``240L``, ``310L``, ``145L``, ``1L``)``,`` `` domain_hint ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"Condition"``, ``"Drug"``, ``"Measurement"``, ``""``)``,`` `` stringsAsFactors ``=`` ``FALSE`` ``)`` `` ``res`` ``<-`` `[`usg_map_terms`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md)`(`` `` ``terms``,`` `` index ``=`` ``idx``,`` `` profile ``=`` `[`usg_match_profile`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_match_profile.md)`(``"sg"``, strip_dosage_noise ``=`` ``TRUE``)`` ``)`` `[`print`](https://rdrr.io/r/base/print.html)`(``res``)`` `` ``# Export standards-compliant mappings inside a temporary directory`` ``out_dir`` ``<-`` `[`tempfile`](https://rdrr.io/r/base/tempfile.html)`(``"rusagi_demo_"``)`` `[`dir.create`](https://rdrr.io/r/base/files2.html)`(``out_dir``)`` `[`usg_write_sssom`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_sssom.md)`(``res``, `[`file.path`](https://rdrr.io/r/base/file.path.html)`(``out_dir``, ``"mappings.sssom.tsv"``)``)`` `[`usg_write_usagi_csv`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_usagi_csv.md)`(``res``, `[`file.path`](https://rdrr.io/r/base/file.path.html)`(``out_dir``, ``"usagi_compat.csv"``)``)`` `[`unlink`](https://rdrr.io/r/base/unlink.html)`(``out_dir``, recursive ``=`` ``TRUE``)`` `[`usg_close_index`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_close_index.md)`(``idx``)`

## OHDSI Pure-R Toolchain Family

| Package | Replaces | Role in OMOP ETL Workflow | Status |
|:---|:---|:---|:---|
| **`rwhiterabbit`** | OHDSI WhiteRabbit (Java) | Privacy-preserving source data profiling & synthetic data | **Available** (<https://lauyeehow1986-hub.github.io/rwhiterabbit/>) |
| **`rusagi`** | OHDSI Usagi (Java/Lucene) | Pure-R + DuckDB terminology mapper & SSSOM workbench | **Available** (<https://lauyeehow1986-hub.github.io/rusagi/>) |
| **`rrabbit`** | OHDSI Rabbit-in-a-Hat (Java) | Declarative OMOP ETL compiler, DuckDB dry-run & doc generator | **Available** (<https://lauyeehow1986-hub.github.io/rrabbit/>) |
