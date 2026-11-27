# Package index

## Vocabulary Corpus & DuckDB Index

Build, open, inspect, and close local zero-extension DuckDB indexes over
ATHENA or demo OMOP vocabularies.

- [`usg_demo_vocab()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_demo_vocab.md)
  : Built-in Mini OMOP Vocabulary for Offline Testing and Vignettes
- [`usg_build_index()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_build_index.md)
  : Build a Zero-Extension DuckDB OMOP Vocabulary Index
- [`usg_open_index()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_open_index.md)
  : Open an Existing Persistent DuckDB Vocabulary Index
- [`usg_close_index()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_close_index.md)
  : Close a Vocabulary Index Connection
- [`usg_index_info()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_index_info.md)
  : Summarize Vocabulary Breakdown of a DuckDB Index

## Normalization, Batch Mapping & Escalation

Regional clinical normalization, Zero-PHI guards, multi-tier DuckDB SQL
retrieval, and optional Tier-3 escalation.

- [`usg_match_profile()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_match_profile.md)
  : Create a Clinical Normalization and Vocabulary Matching Profile
- [`usg_map_terms()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md)
  : Map Clinical Source Terms to Standard OMOP Concepts
- [`usg_omophub_escalator()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_omophub_escalator.md)
  : Create an Optional Zero-PHI OMOPHub Tier-3 Escalator

## Clinician Review, Drift Audit & Interactive UI

Human-in-the-loop review queues, ATHENA vocabulary drift verification,
and optional Shiny curation workbench.

- [`usg_review_mappings()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_review_mappings.md)
  : Clinician Human-in-the-Loop Mapping Review and 1-to-Many Editing
- [`usg_check_drift()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_check_drift.md)
  : Detect Vocabulary Drift Against a Refreshed OMOP Index
- [`usg_launch_app()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_launch_app.md)
  : Launch Interactive Clinician Review Workbench (Optional Shiny App)

## Standards Interoperability (SSSOM, OMOP STCM, Usagi CSV)

Bidirectional import and export for SSSOM TSV, OMOP CDM v5.4
SOURCE_TO_CONCEPT_MAP, and 17-column Java Usagi CSV.

- [`usg_write_sssom()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_sssom.md)
  : Write Terminology Mappings in SSSOM TSV Format
- [`usg_read_sssom()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_read_sssom.md)
  : Read an SSSOM TSV File Back into a Mapping Result
- [`usg_write_stcm()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_stcm.md)
  : Export Mappings to OMOP CDM v5.4 SOURCE_TO_CONCEPT_MAP
- [`usg_write_usagi_csv()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_usagi_csv.md)
  : Write an OHDSI Java Usagi-Compatible 17-Column CSV
- [`usg_read_usagi_csv()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_read_usagi_csv.md)
  : Import an OHDSI Java Usagi CSV File into a Mapping Result

## Package Overview

- [`rusagi`](https://lauyeehow1986-hub.github.io/rusagi/reference/rusagi-package.md)
  [`rusagi-package`](https://lauyeehow1986-hub.github.io/rusagi/reference/rusagi-package.md)
  : rusagi: Privacy-Preserving Terminology Mapper for 'OMOP'
  Vocabularies
