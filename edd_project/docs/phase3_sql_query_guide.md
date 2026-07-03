# Phase 3 - SQL Query Suite Guide

The SQL suite turns the synthetic data into an AML investigation workflow. It starts with UBO mapping, then screens the customer and owners, then checks KYC evidence and transactions, and finally produces a ranked analyst worklist.

## Files Built

| File | What it produces |
|---|---|
| `sql/01_ubo_network_traversal.sql` | Ownership paths from client to resolved UBOs, including circular ownership flags. |
| `sql/02_sanctions_screening.sql` | Sanctions matches for client entities and resolved UBOs. |
| `sql/03_adverse_media_screening.sql` | Adverse-media hits for companies and UBOs. |
| `sql/04_kyc_completeness_integrity.sql` | Missing, expired, pending, rejected, or suspected forged documents. |
| `sql/05_transaction_anomaly_velocity.sql` | Monthly transaction anomalies, structuring, and risky counterparty corridors. |
| `sql/06_composite_risk_score.sql` | One weighted risk score per client. |
| `sql/07_final_high_risk_alert_list.sql` | The prioritized EDD/SAR worklist. |

## Plain-English SQL Concepts

### Joins

A join connects evidence from different tables. For example, a corporate client record stores `entity_id`, and the `entities` table stores the company name, jurisdiction, industry, and employee count. Joining those tables lets the analyst see the client profile and the legal-entity profile together.

In AML terms, joins recreate the case file: customer details, ownership records, documents, transactions, sanctions hits, PEP hits, and adverse media are separate evidence sources that must be brought together before making a risk decision.

### CTEs

A CTE is a named temporary result inside a query. It makes a long investigation easier to read because each step gets a clear name, such as `resolved_ubos`, `kyc_summary`, or `transaction_summary`.

For an interview, explain CTEs as working notes inside the SQL: first calculate one red-flag category, then use that result in the next step, then combine all evidence at the end.

### Recursive CTEs

The UBO query uses a recursive CTE because ownership can have several layers. A client may be owned by a holding company, which is owned by another company, which is finally owned by an individual.

The recursion starts at the client company and follows each ownership link. It keeps an ownership path so the analyst can explain the chain, and it keeps a visited-entity list so circular ownership does not create an infinite loop.

### Window Functions

The transaction-monitoring query uses window functions like `LAG` and `AVG ... ROWS BETWEEN`. These compare a client-month against that same client's previous months.

That matters because AML monitoring is behavioral. A 50,000 USD month may be normal for one client and suspicious for another. The query checks whether activity changed sharply compared with the customer's own recent baseline.

## Ground-Truth Detection

| Ground-truth case | Expected detection |
|---|---|
| GT-001 shell company in high-risk jurisdiction | Adverse media, shell indicators, high-risk corridors, final alert list. |
| GT-002 circular/layered ownership | Recursive UBO traversal, circular ownership flag, final alert list. |
| GT-003 sanctioned UBO | UBO sanctions screening, final alert list. |
| GT-004 PEP buried in ownership layer | Recursive UBO traversal plus PEP risk scoring, final alert list. |
| GT-005 missing/forged KYC docs | KYC completeness/integrity query, final alert list. |
| GT-006 transaction spike/structuring | Window-function transaction anomaly query, final alert list. |

## How To Explain This In An Interview

I wrote the SQL suite as an analyst workflow, not just isolated queries. The recursive CTE resolves who ultimately owns the client, the screening queries check those parties against sanctions, PEP, and adverse-media risk, and the KYC and transaction queries test whether the customer's documents and behavior match expectations.

The final query converts all red flags into a prioritized worklist. That shows I can move from raw data to an explainable AML decision: which clients need EDD, why they were flagged, and what the next compliance step should be.
