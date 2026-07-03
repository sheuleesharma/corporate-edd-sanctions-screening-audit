# Risk-Scoring Methodology

This methodology explains how the project converts AML red flags into a defensible Low/Medium/High client risk tier.

The scoring logic is implemented in:

```text
sql/06_composite_risk_score.sql
```

## Design Principles

1. The score must be explainable by an AML/KYC analyst.
2. High-severity red flags should dominate the score.
3. The score should combine CDD/EDD, screening, KYC, ownership, and transaction-monitoring evidence.
4. The model should be transparent enough for an interviewer to challenge and audit.

## Risk Tier Thresholds

| Score range | Tier | Interpretation |
|---:|---|---|
| 0-34 | LOW | Routine CDD review is generally sufficient. |
| 35-69 | MEDIUM | Additional review or targeted EDD may be required. |
| 70+ | HIGH | Analyst worklist item for EDD/SAR consideration. |

## Weighted Components

| Risk factor | Points | Why it matters |
|---|---:|---|
| Client jurisdiction risk = HIGH | 15 | High-risk jurisdictions can indicate weak AML controls, secrecy, or sanctions exposure. |
| Client jurisdiction risk = MEDIUM | 6 | Medium-risk jurisdictions increase baseline risk but are not automatically suspicious. |
| Tax-haven/offshore flag | 8 | Offshore structures can be legitimate but may increase opacity. |
| Shell-company indicator | 20 | Very low employees with high revenue can indicate a non-operating entity. |
| Sanctions match | 70 | Sanctions exposure is a critical escalation trigger. |
| PEP exposure | 45 | PEPs create corruption and bribery risk and require EDD. |
| Adverse-media hit | 15 | Negative news can support EDD escalation. |
| Suspected forged KYC document | 40 | Unreliable documents undermine customer identity and CDD evidence. |
| Missing mandatory KYC document | 20 | Missing evidence prevents a defensible risk decision. |
| Expired KYC document | 8 | Document refresh is required. |
| Pending or rejected KYC document | 8 | Verification is incomplete or failed. |
| Transaction velocity spike | 25 | Sudden behavioral change can indicate layering. |
| Transaction value spike | 15 | Large value changes may be inconsistent with expected activity. |
| Structuring/smurfing pattern | 35 | Repeated transactions below a review threshold are a classic AML red flag. |
| High-risk transaction corridor | 12 | Repeated activity with high-risk jurisdictions increases suspicion. |
| Circular ownership | 35 | Circular ownership can conceal control and frustrate UBO resolution. |
| Ownership depth >= 3 | 15 | Deep layers increase opacity. |
| Ownership depth = 2 | 6 | Two-layer ownership is common but still adds complexity. |
| High-risk corporate owner jurisdiction | 15 | A high-risk holding-company jurisdiction can indicate opacity. |
| High-risk individual owner nationality/residence | 10 | Owner-level jurisdiction risk matters for EDD. |
| Nominee control | 12 | Nominee arrangements can hide the true controlling party. |

## Transaction Anomaly Logic

Implemented in:

```text
sql/05_transaction_anomaly_velocity.sql
```

The query groups transactions by client and month, then uses window functions to compare current behavior against the client's own prior activity.

| Flag | Logic |
|---|---|
| Transaction velocity spike | Current month transaction count is at least 2.5x prior 3-month average, at least 2x expected monthly count, and at least 10 transactions. |
| Value spike | Current month total amount is at least 2.5x prior 3-month average and at least 2x expected monthly volume. |
| Structuring flag | Month contains at least 5 transactions between USD 9,000 and USD 9,999.99. |
| High-risk corridor flag | Month contains at least 6 transactions with high-risk counterparty jurisdictions. |

## Why Window Functions Are Used

Window functions let the query compare each client to its own recent baseline. This is more defensible than using one global threshold because normal activity differs across SMEs, trade-finance clients, and corporate clients.

Example:

- A USD 50,000 month may be normal for a large corporate client.
- The same activity may be suspicious for a small client with low expected volume.

## Interpreting The Score

The score is not a legal conclusion. It is an analyst triage tool.

| Output | Analyst use |
|---|---|
| LOW | Maintain standard monitoring unless new information appears. |
| MEDIUM | Review specific red flags and request additional evidence if needed. |
| HIGH | Add to analyst worklist for EDD/SAR consideration. |

## Ground-Truth Validation

The six injected cases all score as HIGH:

| Case | Client | Score | Tier |
|---|---|---:|---|
| GT-001 | CL-GT001 | 149 | HIGH |
| GT-002 | CL-GT002 | 104 | HIGH |
| GT-003 | CL-GT003 | 102 | HIGH |
| GT-004 | CL-GT004 | 98 | HIGH |
| GT-005 | CL-GT005 | 74 | HIGH |
| GT-006 | CL-GT006 | 95 | HIGH |

## Interview Explanation

I treated the risk score as an evidence triage model. Severe events such as sanctions, suspected forged documents, circular ownership, and structuring receive higher weights, while contextual risks such as medium-risk jurisdictions receive smaller weights.
