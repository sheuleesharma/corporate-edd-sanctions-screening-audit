# Phase 2 - Synthetic Data and SQLite Build Notes

All Phase 2 records are synthetic and reproducible from one seeded Python script:

```bash
python scripts/generate_synthetic_data.py
```

The script uses only Python standard-library modules. It writes CSV files and the SQLite database into `data/`.

## Generated Outputs

| Output | Purpose |
|---|---|
| `data/jurisdictions.csv` | Synthetic jurisdiction risk reference data. |
| `data/entities.csv` | Legal entities, including clients, holding companies, shell vehicles, and counterparties. |
| `data/corporate_clients.csv` | The 500 onboarded corporate client profiles. |
| `data/individuals.csv` | Synthetic natural persons used as UBOs, directors, signatories, PEPs, and watchlist subjects. |
| `data/ownership_registry.csv` | Ownership edges used for multi-layer UBO traversal. |
| `data/kyc_requirements.csv` | Expected CDD/KYC document checklist by legal-entity type. |
| `data/kyc_documents.csv` | Collected KYC documents, including missing, expired, pending, rejected, and suspected forged evidence. |
| `data/transactions.csv` | Synthetic payments for transaction monitoring and anomaly detection. |
| `data/sanctions_watchlist.csv` | Synthetic sanctions entries for entity and UBO screening. |
| `data/pep_registry.csv` | Synthetic PEP records for ownership-layer screening. |
| `data/adverse_media.csv` | Synthetic negative-news records for EDD review. |
| `data/ground_truth_cases.csv` | Validation file documenting the injected bad-actor typologies. |
| `data/corporate_edd_sanctions_audit.db` | Portable SQLite database containing the same tables. |

## Validation Summary

- Corporate clients: 500
- Entities: 708
- Individuals: 1,335
- Ownership records: 1,547
- KYC documents: 2,977
- Transactions: 39,105
- Sanctions watchlist records: 25
- PEP records: 23
- Adverse-media records: 71
- Ground-truth cases: 6

## Injected Ground-Truth Cases

| Case | Client | Typology |
|---|---|---|
| GT-001 | CL-GT001 | Shell company in high-risk jurisdiction |
| GT-002 | CL-GT002 | Circular/layered ownership hiding a UBO |
| GT-003 | CL-GT003 | UBO matching a sanctions entry |
| GT-004 | CL-GT004 | PEP buried in an ownership layer |
| GT-005 | CL-GT005 | Missing/forged KYC documentation |
| GT-006 | CL-GT006 | Sudden transaction spike / structuring |

## How To Explain This In An Interview

I created a fully synthetic but realistic AML dataset with normal customers and a documented set of suspicious cases. The `ground_truth_cases` file is important because it lets me validate the investigation workflow: if the SQL queries are working, they should detect the seeded red flags without relying on the ground-truth table itself.

The Python script is only infrastructure, not the main showcased skill. The main analyst work happens in SQLite and Excel, while Python simply makes the project reproducible for GitHub.
