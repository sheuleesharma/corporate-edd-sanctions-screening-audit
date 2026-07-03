# Excel Investigation Layer

This folder contains the Excel-facing layer for the AML/KYC portfolio project.

## Folder Contents

| Path | Purpose |
|---|---|
| `workbook_build_spec.md` | Step-by-step instructions for building the analyst workbook in Excel. |
| `power_query_outputs/` | CSV exports of the SQL query suite, designed for Power Query import. |

The starter workbook generated for this phase is saved in:

```text
phase4_excel/corporate_edd_investigation_workbook.xlsx
```

## Analyst Workflow

1. Refresh SQL output CSVs from the SQLite database.
2. Load the CSVs into Excel using Power Query.
3. Use formulas to cross-reference clients, scores, sanctions, PEP exposure, and document issues.
4. Review the conditional-formatting red-flag matrix.
5. Use pivot tables and dashboard views to summarize high-risk clients by jurisdiction, risk tier, and red-flag type.

## Synthetic Data Notice

All data in this project is synthetic and created for portfolio demonstration only.
