# Changelog

## rusagi 0.2.1

- **Optional local inline PII redaction mode
  (`phi_action = c("block", "redact_and_map")`)**: While
  `phi_action = "block"` remains the strict default (`PHI_BLOCKED`),
  `usg_match_profile(..., phi_action = "redact_and_map")` now strips
  inline PII tokens (Singapore NRIC/FIN, US SSN, email, UUID, IPv4,
  phone, MRN/ACC/PAT IDs) locally via `.usg_redact_phi_text()` and maps
  any remaining clinical phrase strictly inside the local DuckDB index
  (e.g., `"S1234567A HTN"` -\> `"HTN"` -\> `320128` Essential
  hypertension). Pure-PHI inputs and `>200`-character notes continue to
  fail closed as `PHI_BLOCKED`, and `phi_flag == TRUE` rows remain
  permanently blocked from both `escalator` and `reranker`.

## rusagi 0.2.0

- **Expanded Singapore / Commonwealth normalization & dosage-noise
  stripping**: Added ward/formulary generic-brand rules (`panadol` -\>
  `acetaminophen`, `glucophage` -\> `metformin`, `lipitor` -\>
  `atorvastatin`, `norvasc` -\> `amlodipine`, `ventolin` -\>
  `albuterol`, `lasix` -\> `furosemide`, `plavix` -\> `clopidogrel`,
  `augmentin` -\> `amoxicillin clavulanate`), clinical abbreviations
  (`nstemi`, `stemi`, `cva`, `dvt`, `esrd`/`esrf`, `hld`, `ihd`, `cad`,
  `pci`, `cabg`, `egfr`, `ft4`, `tsh`, `lft`), and dosing suffix
  stripping (`od`, `bd`, `bid`, `tid`, `tds`, `qds`, `qid`, `prn`, `on`,
  `om`, `sr`, `er`, `mr`, `cr`, `xr`, `neb`, `puff`, leading `"T. "`) in
  `usg_match_profile(..., strip_dosage_noise = TRUE)`.
- **Anti-drift abstention & strict coded-term guardrails**: Added
  `abstain_below` (cleanly abstains low-confidence lexical guesses as
  `"UNMAPPED"` / `"abstained"`) and `strict_code_guard` (prevents
  unmatched numeric SNOMED/RxNorm/LOINC codes from auto-approving to
  `"tier1_auto"`).
- **Pluggable Zero-PHI local `reranker` hook**: Added `reranker = NULL`
  to
  [`usg_map_terms()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md)
  for custom local semantic/ONNX reranking strictly on non-PHI rows
  without adding heavy runtime dependencies.

## rusagi 0.1.0

- Initial release of **rusagi**, a pure-R, zero-Java terminology mapping
  engine replacing OHDSI Usagi for OMOP Common Data Model (CDM) ETL
  workflows.

### Core Capabilities

- **Zero-extension DuckDB SQL retrieval engine
  ([`usg_build_index()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_build_index.md),
  [`usg_map_terms()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md))**:
  Indexes local ATHENA `CONCEPT`, `CONCEPT_SYNONYM`, and
  `CONCEPT_RELATIONSHIP` files (`CSV`, `TSV`, `Parquet`) or data frames
  into a built-in DuckDB Okapi BM25 inverted index and character 3-gram
  fallback with Jaro-Winkler reranking and `"Maps to"` standard-concept
  resolution.
- **International clinical normalization
  ([`usg_match_profile()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_match_profile.md))**:
  Regional presets (`"global"`, `"us"`, `"sg"`, `"uk"`, `"eu"`, `"au"`,
  `"ca"`) expanding clinical abbreviations (`HTN`, `T2DM`, `CKD`, `FBC`,
  `CXR`) and normalizing Commonwealth-to-US drug names and spellings
  (`paracetamol`/`acetaminophen`, `salbutamol`/`albuterol`,
  `haemoglobin`/`hemoglobin`).
- **Privacy & governance**: Deterministic Zero-PHI guard blocking
  patient identifiers and free-text notes prior to optional Tier-3
  `omophub` escalation
  ([`usg_omophub_escalator()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_omophub_escalator.md)),
  3-tier clinician review queues
  ([`usg_review_mappings()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_review_mappings.md),
  [`usg_launch_app()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_launch_app.md)),
  and vocabulary drift auditing
  ([`usg_check_drift()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_check_drift.md)).
- **Standards interoperability**: Bidirectional **SSSOM TSV**
  ([`usg_write_sssom()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_sssom.md),
  [`usg_read_sssom()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_read_sssom.md)),
  **OMOP CDM v5.4 `SOURCE_TO_CONCEPT_MAP`**
  ([`usg_write_stcm()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_stcm.md)),
  and **17-column Java Usagi CSV**
  ([`usg_write_usagi_csv()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_usagi_csv.md),
  [`usg_read_usagi_csv()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_read_usagi_csv.md)).
