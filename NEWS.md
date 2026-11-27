# rusagi 0.1.0

* Initial release of **rusagi**, a pure-R, zero-Java terminology mapping engine replacing OHDSI Usagi for OMOP Common Data Model (CDM) ETL workflows.

## Core Capabilities

* **Zero-extension DuckDB SQL retrieval engine (`usg_build_index()`, `usg_map_terms()`)**: Indexes local ATHENA `CONCEPT`, `CONCEPT_SYNONYM`, and `CONCEPT_RELATIONSHIP` files (`CSV`, `TSV`, `Parquet`) or data frames into a built-in DuckDB Okapi BM25 inverted index and character 3-gram fallback with Jaro-Winkler reranking and `"Maps to"` standard-concept resolution.
* **International clinical normalization (`usg_match_profile()`)**: Regional presets (`"global"`, `"us"`, `"sg"`, `"uk"`, `"eu"`, `"au"`, `"ca"`) expanding clinical abbreviations (`HTN`, `T2DM`, `CKD`, `FBC`, `CXR`) and normalizing Commonwealth-to-US drug names and spellings (`paracetamol`/`acetaminophen`, `salbutamol`/`albuterol`, `haemoglobin`/`hemoglobin`).
* **Privacy & governance**: Deterministic Zero-PHI guard blocking patient identifiers and free-text notes prior to optional Tier-3 `omophub` escalation (`usg_omophub_escalator()`), 3-tier clinician review queues (`usg_review_mappings()`, `usg_launch_app()`), and vocabulary drift auditing (`usg_check_drift()`).
* **Standards interoperability**: Bidirectional **SSSOM TSV** (`usg_write_sssom()`, `usg_read_sssom()`), **OMOP CDM v5.4 `SOURCE_TO_CONCEPT_MAP`** (`usg_write_stcm()`), and **17-column Java Usagi CSV** (`usg_write_usagi_csv()`, `usg_read_usagi_csv()`).
