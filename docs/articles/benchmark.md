# Benchmark: rusagi vs. OHDSI Usagi v1.4.3

## Methodology & Open-Source Corpus

To evaluate `rusagi` (`0.1.0`) fairly against the upstream **OHDSI Usagi
`v1.4.3`** (`Usagi_v1.4.3.jar`, Java 8 `jre1.8.0_503`, Berkeley DB JE +
Apache Lucene), both engines were benchmarked head-to-head on identical
inputs derived from open-source **OHDSI Eunomia** (`GiBleed_5.5.zip` and
`Synthea27Nj_5.4.zip`) standardized into shared tab-delimited ATHENA
files:

- **Shared vocabulary corpus**: `2,490` concepts, `1,074` synonyms,
  `5,257` concept relationships, and `669` ancestors.
- **Evaluation query set (`216` total rows)**:
  - `exact_clean` (`n = 80`): exact OMOP standard concept names across
    Condition, Drug, Measurement, and Procedure domains.
  - `noisy_dosage` (`n = 60`): drug labels with route/strength clutter
    (`500mg oral tablet`, `10mg PO daily`) plus word-reordered non-drug
    strings.
  - `international_typo` (`n = 50`): clinical shorthand (`HTN`, `T2DM`,
    `CKD`, `FBC`, `CXR`), Commonwealth drug names and spellings
    (`Paracetamol`, `Salbutamol`, `Adrenaline`, `Frusemide`,
    `Haemoglobin A1c`, `Oedema`), and realistic typos (`Hypertnesion`,
    `Atorvastin`, `Appendectmy`).
  - `nonstandard_maps_to` (`n = 16`): non-standard source concepts
    requiring `"Maps to"` traversal.
  - `phi_safety` (`n = 10`): synthetic patient identifiers (NRIC, SSN,
    MRN, email, UUID, IPv4, phone number, multi-sentence clinical
    narrative) embedded to verify export redaction.

All reproduction scripts, Java harness (`UsagiBenchDriver.java`), query
CSV, and raw JSON outputs live in
[`benchmarks/`](https://github.com/lauyeehow1986-hub/rusagi/tree/main/benchmarks).

## 1. Speed Comparison (Build & 216-Term Batch Query)

![](benchmark_files/figure-html/speed-chart-1.png)

- **Cold-start CLI**: `rusagi` runs **1.29x faster** at index build
  (`0.829 s` vs. `1.072 s`, `0.460 s` in-script) and **11.30x faster**
  at 216-term batch query + Usagi CSV export (`0.821 s` vs. `9.281 s`,
  `0.460 s` in-script).
- **In-process R session**: `rusagi` builds in **`0.400 s`** (**2.68x
  faster**) and evaluates all `216` terms plus top-5 CSV, SSSOM TSV, and
  Usagi CSV exports in **`0.440 s`** (**21.09x faster**).
- **Disk & OS working set**: `rusagi` stores exact terms, BM25 inverted
  postings, ART indexes, and token-level 3-grams in a single
  **`5.012 MB`** DuckDB file (`5.262 MB` in-process vs. `1.199 MB` for
  Java BDB+Lucene), with `170.39 MB` build / `174.61 MB` query OS
  working set (`94.2 MB` R heap vs. `65.35 MB` / `56.91 MB` Java).

## 2. <Recall@1> Accuracy by Clinical Term Difficulty (`n = 206`)

![](benchmark_files/figure-html/recall1-chart-1.png)

## 3. Ranking Quality: <Recall@5> & Mean Reciprocal Rank (MRR)

![](benchmark_files/figure-html/mrr-r5-chart-1.png)

| Evaluation Slice | `n` | Java Usagi (<R@1> / <R@5> / MRR) | `rusagi` 0.1.0 (<R@1> / <R@5> / MRR) | <Recall@1> Gain |
|:---|:---|:---|:---|:---|
| **`OVERALL`** | **206** | `0.8641` / `0.9029` / `0.8835` | **`0.9951` / `1.0000` / `0.9976`** | **+13.10 pp** |
| `exact_clean` | 80 | `1.0000` / `1.0000` / `1.0000` | **`1.0000` / `1.0000` / `1.0000`** | `0.00 pp` |
| `noisy_dosage` | 60 | `0.9500` / `0.9833` / `0.9667` | **`1.0000` / `1.0000` / `1.0000`** | **+5.00 pp** |
| `international_typo` | 50 | `0.5200` / `0.6400` / `0.5800` | **`0.9800` / `1.0000` / `0.9900`** | **+46.00 pp** |
| `nonstandard_maps_to` | 16 | `0.9375` / `0.9375` / `0.9375` | **`1.0000` / `1.0000` / `1.0000`** | **+6.25 pp** |

## 4. Zero-PHI Privacy Audit & Usagi CSV Interoperability

![](benchmark_files/figure-html/phi-chart-1.png)

- **Zero-PHI Protection**: Whereas Java Usagi `v1.4.3` wrote all
  **`10 / 10`** synthetic PII terms (`S1234567A`, `123-45-6789`,
  `MRN-998877`, email, UUID, IPv4, phone, narrative text) straight to
  its exported CSV, `rusagi` flagged all `10` as `PHI_BLOCKED` and
  leaked **`0 / 10`** to either Usagi CSV or SSSOM TSV exports.
- **Bidirectional Interop Verified**: Reading Java Usagi’s `216`-row CSV
  export via
  [`usg_read_usagi_csv()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_read_usagi_csv.md)
  and running
  [`usg_check_drift()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_check_drift.md)
  against the Eunomia DuckDB index completed cleanly with `OK = 212`,
  `unmapped = 0`.
