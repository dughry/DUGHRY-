# DUGHRY geographic catalogue — source audit

## Candidate structured source

The open-admin-data Egypt administrative divisions repository publishes bilingual JSON data under CC-BY-4.0. Its README reports 27 governorates, 365 districts and 5,716 shiyakhas, with coordinates and a nested hierarchy. It identifies the source lineage as UN OCHA COD-AB / HDX and provides a machine-readable citation.

Repository: https://github.com/open-admin-data/egypt-administrative-divisions
Country page: https://openadmindata.org/eg/
Dataset files: data/hierarchy.json, data/all-governorate.json, data/all-district.json, data/all-shiyakha.json
License: CC-BY-4.0; attribution must be retained.

## Important validation discrepancy

The open dataset's current README reports 42 Cairo districts. The Egyptian Information and Decision Support Center's 2023 administrative-division table reports 38 Cairo districts. The IDSC source also distinguishes districts, towns/cities, rural local units and satellite villages. Therefore the open dataset is a strong import candidate, not a final official truth without reconciliation.

IDSC 2023 table: https://idsc.gov.eg/upload/DocumentLibraryIssues/AttachmentA/10172/القطاعي16%20يناير%202025%20final_compressed.pdf

## DUGHRY implementation rule

- Preserve all 27 governorates and the approved launch availability independently from the full geography catalogue.
- Do not call every subdivision a "markaz": Cairo uses districts/neighbourhoods, while other governorates have different administrative structures.
- Preserve parent IDs, Arabic and English names, administrative level, and coordinates where available.
- Reconcile conflicting names/counts with the latest CAPMAS/IDSC administrative records before calling the catalogue complete.
- Keep the catalogue as structured data, not a hard-coded list embedded in UI widgets.
- Attribution for CC-BY-4.0 source data must ship with the app/repository if that data is imported.
