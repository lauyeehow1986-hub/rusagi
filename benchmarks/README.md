# Reproducing the `rusagi` vs. OHDSI Usagi `v1.4.3` Benchmark

This folder contains the portable benchmark harness comparing **`rusagi` 0.1.0** against **OHDSI Usagi `v1.4.3`**. Large third-party binaries and vocabulary archives (`.jar`, `.zip`, ATHENA CSVs, and `.duckdb` index files) are excluded from git via `.gitignore` and downloaded on demand from official OHDSI releases.

## 1. Prerequisites

1. **R (`>= 4.1.0`)** with `rusagi` installed (and `jsonlite` for writing JSON summaries).
2. **Java 8 (JDK + JRE 1.8)** (`javac` and `java`) for compiling and running `UsagiBenchDriver.java`.
3. Download official OHDSI artifacts into `benchmarks/`:
   * **OHDSI Usagi `v1.4.3`** (`Usagi_v1.4.3.jar`) into `benchmarks/usagi_java/Usagi_v1.4.3.jar`:
     <https://github.com/OHDSI/Usagi/releases/tag/v1.4.3>
   * **OHDSI Eunomia Datasets** (`GiBleed_5.5.zip` and `Synthea27Nj_5.4.zip`) extracted under `benchmarks/eunomia/`:
     <https://github.com/OHDSI/EunomiaDatasets/releases>

## 2. Build Shared ATHENA Corpus & Query Set

Run from the `rusagi` repository root:

```bash
Rscript benchmarks/prepare_eunomia_vocab.R \
  benchmarks/eunomia/GiBleed/GiBleed_5.5 \
  benchmarks/eunomia/Synthea27Nj \
  benchmarks/vocab \
  benchmarks/queries/benchmark_terms.csv
```

## 3. Run Java Usagi `v1.4.3` Benchmark

```bash
javac -cp benchmarks/usagi_java/Usagi_v1.4.3.jar benchmarks/UsagiBenchDriver.java
java -cp "benchmarks;benchmarks/usagi_java/Usagi_v1.4.3.jar" UsagiBenchDriver \
  build benchmarks/vocab benchmarks/out_java/index
java -cp "benchmarks;benchmarks/usagi_java/Usagi_v1.4.3.jar" UsagiBenchDriver \
  query benchmarks/out_java/index benchmarks/queries/benchmark_terms.csv \
  benchmarks/out_java/java_predictions.csv benchmarks/out_java/java_usagi_export.csv
```

## 4. Run `rusagi` Benchmark & Compare Results

```bash
Rscript benchmarks/run_rusagi_benchmark.R upgraded benchmarks/vocab benchmarks/queries/benchmark_terms.csv benchmarks/out_r
Rscript benchmarks/run_rusagi_coldstart.R build upgraded benchmarks/vocab benchmarks/queries/benchmark_terms.csv benchmarks/out_r
Rscript benchmarks/run_rusagi_coldstart.R query upgraded benchmarks/vocab benchmarks/queries/benchmark_terms.csv benchmarks/out_r
Rscript benchmarks/compare_results.R upgraded benchmarks/queries/benchmark_terms.csv benchmarks/out_java benchmarks/out_r
```

Recorded results from our Windows 11 x64 evaluation are saved under [`results/`](results) and summarized in [`BENCHMARK_REPORT.md`](BENCHMARK_REPORT.md).
