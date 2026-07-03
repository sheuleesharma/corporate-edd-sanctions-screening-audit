# SAR-Style Evidence Packet Example - CL-GT001

This case packet is based entirely on synthetic data generated for this portfolio project. It is not a real SAR and contains no real customer or personal data.

## 1. Case Header

| Field | Entry |
|---|---|
| Case ID | SAR-SUPPORT-CL-GT001 |
| Client ID | CL-GT001 |
| Client legal name | Umbra Meridian Consulting Ltd |
| Legal entity type | LLC |
| Jurisdiction | Umbra Cay |
| Customer segment | Private Investment Vehicle |
| Calculated AML risk tier | HIGH |
| Composite risk score | 149 |
| Review date | 2026-06-30 |
| Analyst | Portfolio analyst |

## 2. Executive Summary

Umbra Meridian Consulting Ltd was escalated for senior analyst EDD review and SAR consideration. The client shows shell-company indicators, nominee ownership/control, incorporation in a high-risk secrecy jurisdiction, adverse media linked to nominee-company activity, missing/expired KYC evidence, and repeated high-risk transaction corridors.

No sanctions or PEP match was identified for this client in the synthetic screening data. The escalation is based on combined EDD and transaction-monitoring red flags rather than a single watchlist hit.

## 3. Customer Profile

| Field | Entry |
|---|---|
| Industry | Consulting |
| Jurisdiction risk | HIGH |
| Expected monthly transaction volume | USD 780,000 |
| Expected monthly transaction count | 18 |
| Initial onboarding risk rating | HIGH |
| Shell-company indicator | Yes - one employee and USD 9.8 million stated annual revenue |

## 4. Ownership and UBO Findings

| Item | Evidence |
|---|---|
| Ownership path | Umbra Meridian Consulting Ltd -> Cobalt Nominee Holdings LLC -> Nolan Quill |
| Resolved UBO | Nolan Quill |
| Effective ownership/control | 100.0% |
| Ownership depth | 2 |
| Control path | NOMINEE > NOMINEE |
| UBO nationality/residence | Umbra Cay / Umbra Cay |
| Circular ownership identified? | No |
| Nominee/control-rights concern? | Yes |

Analyst interpretation:

The company is not owned directly by an operating shareholder. Ownership flows through Cobalt Nominee Holdings LLC and then to Nolan Quill through nominee control. The structure is consistent with opacity and potential concealment of true beneficial ownership, especially because both the client and UBO are linked to the same high-risk jurisdiction.

## 5. Screening Results

| Screening type | Result | Evidence |
|---|---|---|
| Sanctions | No match | `sanctions_match_count = 0` |
| PEP | No match | `pep_match_count = 0` |
| Adverse media | Positive hit | Synthetic adverse-media record from Open Ledger Monitor |

Adverse-media detail:

| Field | Entry |
|---|---|
| Risk category | Shell Company |
| Publication date | 2026-04-22 |
| Source | Open Ledger Monitor |
| Headline | Umbra Meridian Consulting linked to nominee-company network |
| Credibility score | 0.91 |
| Review priority | HIGH_PRIORITY_EDD_REVIEW |

Analyst interpretation:

The adverse-media hit supports the ownership concern. The article is synthetic, but within the project it represents a high-credibility negative-news item linking the client to nominee-company activity.

## 6. KYC / CDD Evidence Review

| Document type | Issue | Priority | Notes |
|---|---|---|---|
| Registered Address Proof | Missing | HIGH | Mandatory CDD evidence is not available |
| Beneficial Ownership Declaration | Pending review | MEDIUM | Verification incomplete |
| Source of Funds Narrative | Expired | MEDIUM | Document requires refresh |
| Tax Registration Certificate | Expired | MEDIUM | Document requires refresh |

Analyst interpretation:

The KYC file is not complete enough to support a low-risk decision. Missing address evidence, pending beneficial-ownership verification, and expired source-of-funds/tax evidence weaken the defensibility of the customer profile.

## 7. Transaction Monitoring Evidence

The transaction anomaly query flagged six consecutive months of high-risk counterparty corridors.

| Period | Transaction count | Total amount USD | High-risk counterparty count | AML concern |
|---|---:|---:|---:|---|
| 2026-01 | 8 | 1,934,541.55 | 8 | All transactions routed to high-risk jurisdictions |
| 2026-02 | 8 | 1,764,199.09 | 8 | All transactions routed to high-risk jurisdictions |
| 2026-03 | 8 | 1,923,753.60 | 8 | All transactions routed to high-risk jurisdictions |
| 2026-04 | 8 | 1,728,853.03 | 8 | All transactions routed to high-risk jurisdictions |
| 2026-05 | 8 | 1,634,561.22 | 8 | All transactions routed to high-risk jurisdictions |
| 2026-06 | 8 | 2,059,722.27 | 8 | All transactions routed to high-risk jurisdictions |

Top high-risk counterparty jurisdictions:

| Jurisdiction | Risk tier | Transaction count | Total amount USD |
|---|---|---:|---:|
| Kestrel Isles | HIGH | 18 | 3,899,652.81 |
| Umbra Cay | HIGH | 13 | 2,918,189.32 |
| Vespera Freeport | HIGH | 9 | 2,202,477.72 |
| Tarnovia | HIGH | 8 | 2,025,310.91 |

Analyst interpretation:

The client does not show a sudden velocity spike or structuring pattern, but the repeated use of high-risk corridors is suspicious when combined with shell-company indicators, nominee ownership, and weak KYC evidence.

## 8. Red-Flag Summary

- [x] Shell-company indicators
- [x] High-risk jurisdiction
- [x] Layered ownership
- [ ] Circular ownership
- [x] Nominee ownership/control
- [ ] Sanctions exposure
- [ ] PEP exposure
- [x] Adverse media
- [x] Missing KYC evidence
- [x] Expired KYC evidence
- [ ] Suspected forged documentation
- [ ] Transaction spike or velocity anomaly
- [ ] Structuring/smurfing
- [x] High-risk transaction corridor

## 9. Recommended Compliance Action

Suggested action:

- [x] Escalate for EDD review
- [x] Consider SAR filing
- [ ] Escalate for sanctions review
- [ ] Escalate for PEP review
- [ ] Exit relationship review

Rationale:

The recommended next step from the final alert query is: Senior analyst EDD review and SAR consideration. The escalation is supported by multiple independent red flags: shell-company features, nominee ownership, high-risk jurisdiction exposure, adverse media, incomplete KYC, and repeated high-risk corridors.

## 10. Evidence Index

| Evidence item | Source |
|---|---|
| Risk score and tier | `sql/06_composite_risk_score.sql` |
| Final alert ranking | `sql/07_final_high_risk_alert_list.sql` |
| UBO path | `sql/01_ubo_network_traversal.sql` |
| Adverse-media hit | `sql/03_adverse_media_screening.sql` |
| KYC issues | `sql/04_kyc_completeness_integrity.sql` |
| Transaction corridor flags | `sql/05_transaction_anomaly_velocity.sql` |

## 11. Interview Explanation

This case shows how I would organize evidence for a suspicious corporate client. I am not saying a SAR must be filed; I am showing the red flags and evidence packet that an analyst would hand to compliance for review.
