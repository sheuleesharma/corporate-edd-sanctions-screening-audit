# SAR Evidence Packet Template

This template is for educational portfolio use only. It is not a legal SAR form and does not replace a regulated institution's SAR filing process. Its purpose is to show how an AML analyst can organize evidence for compliance review.

## 1. Case Header

| Field | Entry |
|---|---|
| Case ID |  |
| Client ID |  |
| Client legal name |  |
| Legal entity type |  |
| Jurisdiction |  |
| Customer segment |  |
| Calculated AML risk tier |  |
| Composite risk score |  |
| Review date |  |
| Analyst |  |

## 2. Executive Summary

Briefly describe why the case is being escalated.

Suggested format:

> The client was escalated for EDD/SAR consideration due to [primary red flags]. Evidence includes [ownership risk], [screening result], [KYC issue], and [transaction-monitoring issue].

## 3. Customer Profile

| Field | Entry |
|---|---|
| Industry |  |
| Stated source of funds |  |
| Expected monthly transaction volume |  |
| Expected monthly transaction count |  |
| Initial onboarding risk rating |  |
| Current status |  |

## 4. Ownership and UBO Findings

| Item | Evidence |
|---|---|
| Ownership path |  |
| Resolved UBO(s) |  |
| Effective ownership/control |  |
| High-risk ownership features |  |
| Circular ownership identified? |  |
| Nominee/control-rights concern? |  |

Analyst interpretation:

-

## 5. Screening Results

| Screening type | Result | Evidence |
|---|---|---|
| Sanctions |  |  |
| PEP |  |  |
| Adverse media |  |  |

Analyst interpretation:

-

## 6. KYC / CDD Evidence Review

| Document type | Issue | Priority | Notes |
|---|---|---|---|
|  |  |  |  |

Analyst interpretation:

-

## 7. Transaction Monitoring Evidence

| Period | Transaction count | Total amount USD | Key pattern | AML concern |
|---|---:|---:|---|---|
|  |  |  |  |  |

Analyst interpretation:

-

## 8. Red-Flag Summary

Check all that apply:

- [ ] Shell-company indicators
- [ ] High-risk jurisdiction
- [ ] Layered ownership
- [ ] Circular ownership
- [ ] Nominee ownership/control
- [ ] Sanctions exposure
- [ ] PEP exposure
- [ ] Adverse media
- [ ] Missing KYC evidence
- [ ] Expired KYC evidence
- [ ] Suspected forged documentation
- [ ] Transaction spike or velocity anomaly
- [ ] Structuring/smurfing
- [ ] High-risk transaction corridor

## 9. Recommended Compliance Action

Suggested action:

- [ ] No further action
- [ ] Request additional KYC documents
- [ ] Escalate for EDD review
- [ ] Escalate for sanctions review
- [ ] Escalate for PEP review
- [ ] Consider SAR filing
- [ ] Exit relationship review

Rationale:

-

## 10. Evidence Index

| Evidence item | Source |
|---|---|
| Risk score | `sql/06_composite_risk_score.sql` |
| Final alert | `sql/07_final_high_risk_alert_list.sql` |
| UBO evidence | `sql/01_ubo_network_traversal.sql` |
| Sanctions evidence | `sql/02_sanctions_screening.sql` |
| Adverse-media evidence | `sql/03_adverse_media_screening.sql` |
| KYC evidence | `sql/04_kyc_completeness_integrity.sql` |
| Transaction evidence | `sql/05_transaction_anomaly_velocity.sql` |

## 11. Interview Explanation

I would explain this packet as the case file an analyst prepares before compliance decides whether to file a SAR. It does not make the legal filing decision by itself; it organizes the factual evidence, red flags, and recommended next step.
