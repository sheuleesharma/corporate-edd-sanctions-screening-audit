# Corporate EDD & Sanctions Screening Audit

An AML/KYC portfolio project that demonstrates corporate Enhanced Due Diligence (EDD), Ultimate Beneficial Ownership (UBO) mapping, sanctions/PEP/adverse-media screening, KYC document review, transaction monitoring, and SAR evidence-packet preparation.

All data is 100% synthetic. No real personal data, customer data, sanctions records, or adverse-media records are used.

## Why This Project Exists

This project is designed for an entry-level AML/KYC or Financial Crime Analyst portfolio. It shows that the analyst can move from raw customer data to an explainable investigation workflow:

1. Identify corporate customers.
2. Resolve ownership layers and UBOs.
3. Screen entities and owners against watchlist-style data.
4. Review KYC document completeness and authenticity.
5. Detect transaction anomalies and high-risk corridors.
6. Score AML risk and prioritize high-risk cases.
7. Compile evidence for EDD/SAR review.

## Folder Structure

| Folder | Purpose |
|---|---|
| `data/` | Synthetic CSVs and the SQLite database. |
| `scripts/` | One seeded Python data-generation script. |
| `sql/` | Commented SQL query suite, the centerpiece of the project. |
| `excel/` | Excel build spec and Power Query-ready SQL output CSVs. |
| `docs/` | Data dictionary, AML primer, risk methodology, SAR packet template, and case example. |
| `phase4_excel/` | Generated Excel starter workbook. |

## Core Deliverables

| Deliverable | Location |
|---|---|
| Synthetic SQLite database | `data/corporate_edd_sanctions_audit.db` |
| Data generation script | `scripts/generate_synthetic_data.py` |
| SQL query suite | `sql/` |
| Excel workbook build spec | `excel/workbook_build_spec.md` |
| Starter Excel workbook | `phase4_excel/corporate_edd_investigation_workbook.xlsx` |
| SAR packet template | `docs/sar_evidence_packet_template.md` |
| Filled SAR-style case example | `docs/sar_evidence_packet_CL-GT001.md` |
| Data dictionary | `docs/data_dictionary.md` |
| Risk methodology | `docs/risk_scoring_methodology.md` |
| AML concept primer | `docs/aml_concept_primer.md` |

## Reproduce the Dataset

From the project root:

```bash
python scripts/generate_synthetic_data.py
```

The script uses a fixed random seed and regenerates:

- CSV files in `data/`
- SQLite database at `data/corporate_edd_sanctions_audit.db`
- Six known injected ground-truth cases documented in `data/ground_truth_cases.csv`

## SQL Query Suite

The SQL files are intended to be read by a reviewer. Each query includes a comment block explaining what it detects and why it matters for AML.

| Query | Purpose |
|---|---|
| `01_ubo_network_traversal.sql` | Recursive CTE for multi-layer UBO resolution. |
| `02_sanctions_screening.sql` | Sanctions screening for client entities and UBOs. |
| `03_adverse_media_screening.sql` | Adverse-media screening for entities and UBOs. |
| `04_kyc_completeness_integrity.sql` | Missing, expired, pending, rejected, and suspected forged KYC documents. |
| `05_transaction_anomaly_velocity.sql` | Window-function transaction monitoring for spikes, structuring, and high-risk corridors. |
| `06_composite_risk_score.sql` | Weighted AML risk score and Low/Medium/High tiering. |
| `07_final_high_risk_alert_list.sql` | Prioritized analyst worklist for EDD/SAR review. |

## Detection Results (Verified)

Six bad-actor cases were deliberately injected into the 500-client synthetic dataset, each modeled on a real FATF money-laundering typology. Running the full SQL suite produces **17 high-risk alerts**, and **all 6 injected cases are detected** in the final alert list (`sql/07_final_high_risk_alert_list.sql`):

| Case | Typology | Client | Risk Score | Alert Rank | Primary Detection |
|---|---|---|---:|---:|---|
| GT-001 | Shell company in a high-risk jurisdiction | Umbra Meridian Consulting Ltd | 149 | 1 | Adverse media + shell indicators + high-risk corridors |
| GT-002 | Circular/layered ownership hiding a UBO | Helix Trade Solutions Pvt Ltd | 104 | 3 | UBO network traversal (circular ownership flag) |
| GT-003 | UBO matching a sanctions entry | Arden Medical Supply LLC | 102 | 4 | UBO traversal + sanctions screening |
| GT-004 | PEP buried in an ownership layer | Westbridge Infrastructure Group | 98 | 5 | UBO traversal + PEP screening |
| GT-006 | Sudden transaction spike / structuring | Pinnacle Retail Distribution Pvt Ltd | 95 | 6 | Window-function transaction monitoring |
| GT-005 | Missing/forged KYC documentation | Cedar Maritime Services Ltd | 74 | 13 | KYC completeness/integrity check |

Detection rate on planted typologies: **6/6 (100%)**. Full case documentation, including expected red flags per case, is in `data/ground_truth_cases.csv`.

To reproduce: open `data/corporate_edd_sanctions_audit.db` in any SQLite client (e.g. DB Browser for SQLite) and run `sql/07_final_high_risk_alert_list.sql`.

## Excel Investigation Layer

The Excel layer is designed as an analyst review tool:

- Power Query imports SQL output CSVs from `excel/power_query_outputs/`
- `XLOOKUP`, `VLOOKUP`, and `COUNTIF` demonstrate Excel cross-reference skills
- Conditional formatting highlights red flags
- Pivot-table build instructions summarize risk by jurisdiction and red-flag type

See `excel/workbook_build_spec.md`.

## Important Disclaimer

This is an educational portfolio project. It is not legal advice, compliance advice, or a real SAR filing system. The SAR packet is a structured evidence-support template showing how an analyst could organize findings for compliance review.
