# rusagi: Privacy-Preserving Terminology Mapper for 'OMOP' Vocabularies

Maps local clinical and administrative source codes to Observational
Health Data Sciences and Informatics ('OHDSI') Observational Medical
Outcomes Partnership ('OMOP') Common Data Model ('CDM') standard
vocabularies without requiring Java or external database extensions.
Powered by a built-in out-of-core 'DuckDB' and 'DBI' SQL Best Matching
25 (BM25), character trigram, and Jaro-Winkler similarity engine,
usg_build_index() and usg_map_terms() index 'ATHENA' comma-separated
values (CSV), tab-separated values (TSV), and 'Parquet' vocabulary files
while applying international clinical abbreviation expansion,
Commonwealth-to-US spelling normalization, and non-standard-to-standard
concept resolution. Built-in governance enforces zero personally
identifiable information (PII) checks before optional 'OMOPHub'
Application Programming Interface (API) escalation, three-tier clinician
review queues, and vocabulary drift detection via usg_check_drift().
Exports and imports Simple Standard for Sharing Ontological Mappings
(SSSOM) TSV files via usg_write_sssom(), 'OMOP' SOURCE_TO_CONCEPT_MAP
tables via usg_write_stcm(), 'Usagi'-compatible CSV files, and an
optional 'Shiny' review workbench.

## See also

Useful links:

- <https://github.com/lauyeehow1986-hub/rusagi>

- <https://lauyeehow1986-hub.github.io/rusagi/>

- Report bugs at <https://github.com/lauyeehow1986-hub/rusagi/issues>

## Author

**Maintainer**: Yee How Lau <lauyeehow1986@gmail.com> \[copyright
holder\]
