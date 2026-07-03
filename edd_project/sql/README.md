# SQL Query Suite

The SQL files are the centerpiece of the Corporate EDD & Sanctions Screening Audit project.

Each query is standalone SQLite and can be opened in DB Browser for SQLite, Power Query, or any SQLite client connected to:

```text
data/corporate_edd_sanctions_audit.db
```

## Query Order

| File | Purpose |
|---|---|
| `01_ubo_network_traversal.sql` | Resolves direct and indirect UBOs with a recursive CTE and flags circular ownership. |
| `02_sanctions_screening.sql` | Screens client entities and resolved UBOs against the synthetic sanctions watchlist. |
| `03_adverse_media_screening.sql` | Finds adverse-media records for client entities and resolved UBOs. |
| `04_kyc_completeness_integrity.sql` | Flags missing, expired, rejected, pending, and suspected forged KYC documents. |
| `05_transaction_anomaly_velocity.sql` | Uses window functions to detect transaction spikes, structuring, and high-risk corridors. |
| `06_composite_risk_score.sql` | Combines red flags into a weighted Low/Medium/High AML risk score. |
| `07_final_high_risk_alert_list.sql` | Produces the prioritized analyst worklist for EDD/SAR review. |

## Validation Snapshot

The queries were tested against the generated SQLite database.

| Query | Rows returned |
|---|---:|
| UBO traversal | 1,339 |
| Sanctions screening | 4 |
| Adverse-media screening | 81 |
| KYC completeness/integrity | 1,798 |
| Transaction anomaly/velocity | 70 |
| Composite risk score | 500 |
| Final high-risk alert list | 17 |

The six injected ground-truth cases are detected by the expected queries, and all six appear in the final alert list.
