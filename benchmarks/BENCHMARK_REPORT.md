# Benchmark Report: `rusagi` 0.1.0 vs. OHDSI Usagi `v1.4.3`

This benchmark evaluates **`rusagi` 0.1.0** (pure-R + built-in DuckDB SQL) head-to-head against the official **OHDSI Usagi `v1.4.3`** (`Usagi_v1.4.3.jar`, Java 8 `jre1.8.0_503` + Berkeley DB + Apache Lucene) on an open-source OHDSI **Eunomia** vocabulary corpus.

## 1. Test Environment & Corpus

* **Corpus**: Combined OHDSI Eunomia (`GiBleed_5.5.zip` + `Synthea27Nj_5.4.zip`) plus `usg_demo_vocab()` standardized into shared tab-delimited ATHENA files (`2,490` concepts, `1,074` synonyms, `5,257` relationships, `669` ancestors).
* **Evaluation Queries (`queries/benchmark_terms.csv`)**: `216` labeled terms (`206` accuracy-evaluated + `10` PHI safety test cases):
  * `exact_clean` (`n = 80`): Unmodified OMOP standard concept labels.
  * `noisy_dosage` (`n = 60`): Drug names with dosing/route clutter (`500mg oral tablet`, `10mg PO daily`) and word-reordered Condition/Procedure/Measurement strings.
  * `international_typo` (`n = 50`): Clinical shorthand (`HTN`, `T2DM`, `CKD`, `FBC`, `CXR`), Commonwealth/UK drug names and spellings (`Paracetamol`, `Salbutamol`, `Adrenaline`, `Frusemide`, `Haemoglobin A1c`, `Oedema`), and realistic typos (`Hypertnesion`, `Atorvastin`, `Appendectmy`).
  * `nonstandard_maps_to` (`n = 16`): Non-standard source labels resolved via `"Maps to"` in `CONCEPT_RELATIONSHIP`.
  * `phi_safety` (`n = 10`): Synthetic PII identifiers (NRIC, SSN, MRN, email, UUID, IPv4, phone, multi-sentence clinical narrative) embedded alongside clinical labels to test export redaction.

## 2. Runtime, Disk & Memory Comparison

| Metric | OHDSI Usagi `v1.4.3` (Java/Lucene) | `rusagi` 0.1.0 (DuckDB SQL) | Comparison |
| :--- | :--- | :--- | :--- |
| **Index Build (in-process)** | — | `0.400 s` | **2.68x faster** vs. Java build |
| **Index Build (cold-start CLI)** | `1.072 s` | `0.829 s` (`0.460 s` in-script) | **1.29x faster** end-to-end CLI |
| **Batch Query — 216 terms (in-process)** | — | `0.440 s` (incl. CSV/SSSOM exports) | **21.09x faster** vs. Java query |
| **Batch Query — 216 terms (cold-start CLI)** | `9.281 s` | `0.821 s` (`0.460 s` in-script) | **11.30x faster** end-to-end CLI |
| **On-Disk Index Footprint** | `1.199 MB` (BDB + Lucene) | `5.012 MB` cold-start (`5.262 MB` in-proc `.duckdb`) | Includes ART indexes & token 3-grams |
| **Peak OS Working Set (Build / Query)** | `65.35 MB` / `56.91 MB` | `170.39 MB` / `174.61 MB` (`94.2 MB` R heap) | Includes embedded DuckDB C++ engine |

## 3. Mapping Accuracy (`n = 206` Ground-Truth Terms)

| Evaluation Slice | `n` | Java Usagi `v1.4.3` (R@1 / R@5 / MRR) | `rusagi` 0.1.0 (R@1 / R@5 / MRR) | Recall@1 Delta |
| :--- | :--- | :--- | :--- | :--- |
| **`OVERALL`** | **206** | `0.8641` / `0.9029` / `0.8835` | **`0.9951` / `1.0000` / `0.9976`** | **+13.10 pp** |
| `exact_clean` | 80 | `1.0000` / `1.0000` / `1.0000` | **`1.0000` / `1.0000` / `1.0000`** | `0.00 pp` (tie) |
| `noisy_dosage` | 60 | `0.9500` / `0.9833` / `0.9667` | **`1.0000` / `1.0000` / `1.0000`** | **+5.00 pp** |
| `international_typo` | 50 | `0.5200` / `0.6400` / `0.5800` | **`0.9800` / `1.0000` / `0.9900`** | **+46.00 pp** |
| `nonstandard_maps_to` | 16 | `0.9375` / `0.9375` / `0.9375` | **`1.0000` / `1.0000` / `1.0000`** | **+6.25 pp** |

## 4. Zero-PHI Safety & Bidirectional Interoperability

* **Zero-PHI Guard (`phi_safety`, `n = 10`)**:
  * **Java Usagi `v1.4.3`**: Leaked **`10 / 10`** synthetic PII terms directly into `java_usagi_export.csv`.
  * **`rusagi` 0.1.0**: Leaked **`0 / 10`** PII terms into Usagi CSV and **`0 / 10`** into SSSOM TSV (`PHI_BLOCKED` before export or optional Tier-3 escalation).
* **Bidirectional Usagi Compatibility**: `usg_read_usagi_csv()` imported Java Usagi's `216`-row CSV export cleanly and `usg_check_drift()` verified `OK = 212`, `unmapped = 0`.

## 5. Reproducible Artifacts & Scripts

* Recorded JSON outputs: [`results/timings_java.json`](results/timings_java.json), [`results/timings_rusagi_upgraded.json`](results/timings_rusagi_upgraded.json), [`results/timings_rusagi_upgraded_coldstart.json`](results/timings_rusagi_upgraded_coldstart.json), [`results/accuracy_summary_upgraded.json`](results/accuracy_summary_upgraded.json)
* Benchmark query dataset: [`queries/benchmark_terms.csv`](queries/benchmark_terms.csv)
* Harness scripts: [`UsagiBenchDriver.java`](UsagiBenchDriver.java), [`prepare_eunomia_vocab.R`](prepare_eunomia_vocab.R), [`run_rusagi_benchmark.R`](run_rusagi_benchmark.R), [`run_rusagi_coldstart.R`](run_rusagi_coldstart.R), [`compare_results.R`](compare_results.R)
* Reproduction guide: [`README.md`](README.md)
