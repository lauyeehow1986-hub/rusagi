# Get Started with rusagi

`rusagi` replaces the Java/Lucene OHDSI Usagi tool with a pure-R,
out-of-core DuckDB SQL clinical terminology mapping workbench. It
operates offline using only built-in DuckDB SQL primitives (exact
matching, Okapi BM25, character 3-grams, and Jaro-Winkler reranking)
without external DuckDB extensions.

## 1. Build an Offline Vocabulary Index

In production workflows, pass a directory containing ATHENA
`CONCEPT.csv`, `CONCEPT_SYNONYM.csv`, and `CONCEPT_RELATIONSHIP.csv`
files to
[`usg_build_index()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_build_index.md).
For self-contained demonstrations,
[`usg_demo_vocab()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_demo_vocab.md)
provides a mini OMOP CDM v5.4 corpus:

[`library`](https://rdrr.io/r/base/library.html)`(`[`rusagi`](https://github.com/lauyeehow1986-hub/rusagi)`)`` `` ``idx`` ``<-`` `[`usg_build_index`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_build_index.md)`(`[`usg_demo_vocab`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_demo_vocab.md)`(``)``)`` `[`print`](https://rdrr.io/r/base/print.html)`(``idx``)`` ``#> <usg_index (open) [:memory:]>`` ``#> concepts: 112 | docs: 124 | tokens: 183 | trigrams: 1085 | maps_to: 15`

## 2. Normalize International Terms & Map in Batch

Local hospital codebooks frequently mix clinical shorthand (`HTN`,
`T2DM`, `FBC`), UK/Commonwealth drug names and spellings (`Paracetamol`,
`Salbutamol`, `Haemoglobin`), minor typos (`Hypertnesion`), and
non-standard billing codes (`I10`).
[`usg_match_profile()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_match_profile.md)
configures normalization and Zero-PHI safeguards, and
[`usg_map_terms()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md)
evaluates the full batch inside DuckDB:

`terms`` ``<-`` `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(`` `` source_code ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"DX1"``, ``"DX2"``, ``"DX3"``, ``"RX1"``, ``"RX2"``, ``"LAB1"``, ``"PHI1"``)``,`` `` source_label ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(`` `` ``"HTN"``,`` `` ``"T2DM"``,`` `` ``"Hypertnesion"``,`` `` ``"Paracetamol 500mg"``,`` `` ``"Salbutamol"``,`` `` ``"Haemoglobin A1c"``,`` `` ``"S1234567A"`` `` ``)``,`` `` frequency ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``240L``, ``185L``, ``12L``, ``310L``, ``90L``, ``145L``, ``1L``)``,`` `` domain_hint ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"Condition"``, ``"Condition"``, ``"Condition"``, ``"Drug"``, ``"Drug"``, ``"Measurement"``, ``""``)``,`` `` stringsAsFactors ``=`` ``FALSE`` ``)`` `` ``prof`` ``<-`` `[`usg_match_profile`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_match_profile.md)`(``"sg"``, strip_dosage_noise ``=`` ``TRUE``)`` ``res`` ``<-`` `[`usg_map_terms`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_map_terms.md)`(``terms``, index ``=`` ``idx``, profile ``=`` ``prof``)`` `[`print`](https://rdrr.io/r/base/print.html)`(``res``)`` ``#> <usg_mapping_result preset='sg'>`` ``#> terms: 7 | tier1_auto: 4 | tier2_hitl: 2 | tier3: 0 | phi_blocked: 1`` ``#> source_code source_label concept_id`` ``#> DX1 HTN 320128`` ``#> DX2 T2DM 201826`` ``#> DX3 Hypertnesion 320128`` ``#> RX1 Paracetamol 500mg 1125315`` ``#> RX2 Salbutamol 1154343`` ``#> LAB1 Haemoglobin A1c 3004410`` ``#> PHI1 S1234567A NA`` ``#> concept_name match_score tier`` ``#> Essential hypertension 0.9920 tier1_auto`` ``#> Type 2 diabetes mellitus 0.9920 tier1_auto`` ``#> Essential hypertension 0.8475 tier2_hitl`` ``#> Acetaminophen 0.9920 tier1_auto`` ``#> Albuterol 1.0000 tier1_auto`` ``#> Hemoglobin A1c/Hemoglobin.total in Blood 0.9700 tier2_hitl`` ``#> <NA> 0.0000 phi_blocked`` ``#> mapping_status`` ``#> AUTO_CANDIDATE`` ``#> AUTO_CANDIDATE`` ``#> UNCHECKED`` ``#> AUTO_CANDIDATE`` ``#> AUTO_CANDIDATE`` ``#> UNCHECKED`` ``#> PHI_BLOCKED`

Notice how:

- `HTN` and `T2DM` expand cleanly and hit standard SNOMED concepts at
  Tier 1.
- `Paracetamol 500mg` and `Salbutamol` normalize to `Acetaminophen` and
  `Albuterol` (RxNorm standard concepts).
- `Hypertnesion` is recovered via character 3-gram + Jaro-Winkler
  matching.
- `S1234567A` triggers the Zero-PHI guard (`PHI_BLOCKED`) and is never
  sent to any external escalation hook or written into exports.

## 3. Clinician HITL Review & Standards Exports

Review and approve candidate mappings via
[`usg_review_mappings()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_review_mappings.md),
then export to SSSOM TSV, OMOP `SOURCE_TO_CONCEPT_MAP`, and 17-column
Usagi CSV inside a temporary directory:

`res_rev`` ``<-`` `[`usg_review_mappings`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_review_mappings.md)`(`` `` ``res``,`` `` source_codes ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"DX1"``, ``"DX2"``, ``"DX3"``, ``"RX1"``, ``"RX2"``, ``"LAB1"``)``,`` `` action ``=`` ``"approve"``,`` `` reviewer ``=`` ``"dr_tan"``,`` `` comment ``=`` ``"Verified against ICD10/RxNorm standards"`` ``)`` `` ``out_dir`` ``<-`` `[`tempfile`](https://rdrr.io/r/base/tempfile.html)`(``"usg_vig_"``)`` `[`dir.create`](https://rdrr.io/r/base/files2.html)`(``out_dir``, recursive ``=`` ``TRUE``)`` `` ``sssom_path`` ``<-`` `[`file.path`](https://rdrr.io/r/base/file.path.html)`(``out_dir``, ``"mappings.sssom.tsv"``)`` ``stcm_path`` ``<-`` `[`file.path`](https://rdrr.io/r/base/file.path.html)`(``out_dir``, ``"source_to_concept_map.csv"``)`` ``usagi_path`` ``<-`` `[`file.path`](https://rdrr.io/r/base/file.path.html)`(``out_dir``, ``"usagi_compat.csv"``)`` `` `[`usg_write_sssom`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_sssom.md)`(``res_rev``, ``sssom_path``)`` ``stcm`` ``<-`` `[`usg_write_stcm`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_stcm.md)`(``res_rev``, source_vocabulary_id ``=`` ``"HOSP_SG_LOCAL"``, path ``=`` ``stcm_path``)`` `[`usg_write_usagi_csv`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_write_usagi_csv.md)`(``res_rev``, ``usagi_path``)`` `` `[`nrow`](https://rdrr.io/r/base/nrow.html)`(``stcm``)`` ``#> [1] 6`` `[`head`](https://rdrr.io/r/utils/head.html)`(``stcm``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"source_code"``, ``"target_concept_id"``, ``"target_vocabulary_id"``)``]``)`` ``#> source_code target_concept_id target_vocabulary_id`` ``#> 1 DX1 320128 SNOMED`` ``#> 2 DX2 201826 SNOMED`` ``#> 3 DX3 320128 SNOMED`` ``#> 4 RX1 1125315 RxNorm`` ``#> 5 RX2 1154343 RxNorm`` ``#> 6 LAB1 3004410 LOINC`` `` `[`unlink`](https://rdrr.io/r/base/unlink.html)`(``out_dir``, recursive ``=`` ``TRUE``)`

## 4. Audit Vocabulary Drift on Refresh

[`usg_check_drift()`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_check_drift.md)
compares existing mappings against a refreshed index to flag deprecated
(`D`), upgraded (`U`), non-standard, or missing concept IDs and surfaces
replacement `"Maps to"` targets:

`legacy`` ``<-`` `[`data.frame`](https://rdrr.io/r/base/data.frame.html)`(`` `` source_code ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"OLD1"``, ``"OLD2"``, ``"NONSTD1"``, ``"OK1"``)``,`` `` target_concept_id ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``9900001L``, ``9900002L``, ``45591027L``, ``320128L``)``,`` `` stringsAsFactors ``=`` ``FALSE`` ``)`` ``drift`` ``<-`` `[`usg_check_drift`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_check_drift.md)`(``legacy``, ``idx``)`` `[`print`](https://rdrr.io/r/base/print.html)`(``drift``)`` ``#> <usg_drift_report>`` ``#> total: 4 | ok: 1 | deprecated: 1 | upgraded: 1 | non_standard: 1 | missing: 0 | unmapped: 0`` ``#> source_code target_concept_id drift_status replacement_concept_id`` ``#> OLD1 9900001 DEPRECATED 201826`` ``#> OLD2 9900002 UPGRADED 197320`` ``#> NONSTD1 45591027 NON_STANDARD 320128`` ``#> replacement_concept_name`` ``#> Type 2 diabetes mellitus`` ``#> Acute renal failure syndrome`` ``#> Essential hypertension`` `` `[`usg_close_index`](https://lauyeehow1986-hub.github.io/rusagi/reference/usg_close_index.md)`(``idx``)`
