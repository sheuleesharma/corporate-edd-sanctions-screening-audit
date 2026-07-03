# Phase 1 - Design and Data Model

This project uses 100% synthetic data. No real personal data, real sanctions records, or real adverse-media records will be used.

The model is designed for an entry-level AML/KYC analyst portfolio project. It keeps the structure close to real CDD/EDD work: corporate onboarding, layered ownership, UBO resolution, KYC document checks, sanctions/PEP/adverse-media screening, transaction monitoring, and final AML risk scoring.

## Entity-Relationship Overview

```mermaid
erDiagram
    JURISDICTIONS ||--o{ ENTITIES : "registered in"
    JURISDICTIONS ||--o{ INDIVIDUALS : "nationality/residence"
    ENTITIES ||--o| CORPORATE_CLIENTS : "may be onboarded as"
    ENTITIES ||--o{ OWNERSHIP_REGISTRY : "owned entity"
    ENTITIES ||--o{ OWNERSHIP_REGISTRY : "corporate owner"
    INDIVIDUALS ||--o{ OWNERSHIP_REGISTRY : "individual owner"
    CORPORATE_CLIENTS ||--o{ KYC_DOCUMENTS : "has"
    KYC_REQUIREMENTS ||--o{ KYC_DOCUMENTS : "defines expected document type"
    CORPORATE_CLIENTS ||--o{ TRANSACTIONS : "sends/receives"
    JURISDICTIONS ||--o{ TRANSACTIONS : "counterparty jurisdiction"
    SANCTIONS_WATCHLIST }o--o{ ENTITIES : "screen by name"
    SANCTIONS_WATCHLIST }o--o{ INDIVIDUALS : "screen by name/DOB"
    PEP_REGISTRY }o--o{ INDIVIDUALS : "screen by person"
    ADVERSE_MEDIA }o--o{ ENTITIES : "mentions entity"
    ADVERSE_MEDIA }o--o{ INDIVIDUALS : "mentions person"
```

## Table Design

SQLite stores dates as ISO text (`YYYY-MM-DD`) for portability and readability.

### 1. `jurisdictions`

Reference table for country or territory risk.

| Column | Type | Key | Description |
|---|---:|---|---|
| jurisdiction_code | TEXT | PK | Synthetic country/territory code, e.g. `JUR-001`. |
| jurisdiction_name | TEXT |  | Synthetic jurisdiction name. |
| region | TEXT |  | Region grouping for pivot tables. |
| fatf_risk_tier | TEXT |  | `LOW`, `MEDIUM`, or `HIGH` synthetic AML risk tier. |
| secrecy_score | INTEGER |  | 1-10 score for opacity, nominee ownership, or low transparency. |
| tax_haven_flag | INTEGER |  | 1 if the jurisdiction is designed as offshore/tax-haven style. |
| sanctions_exposure_flag | INTEGER |  | 1 if the jurisdiction has elevated sanctions exposure in the synthetic dataset. |
| notes | TEXT |  | Plain-language reason for risk tier. |

Relationship: referenced by entities, individuals, and transactions.

### 2. `entities`

Master legal-entity table. It includes onboarded clients and non-client companies used inside ownership chains.

| Column | Type | Key | Description |
|---|---:|---|---|
| entity_id | TEXT | PK | Unique synthetic legal entity ID. |
| legal_name | TEXT |  | Registered company name. |
| registration_number | TEXT |  | Synthetic company registration number. |
| jurisdiction_code | TEXT | FK | Where the entity is incorporated. |
| legal_entity_type | TEXT |  | `Private Ltd`, `LLC`, `Trust`, `Holding Company`, etc. |
| entity_role | TEXT |  | `CLIENT`, `HOLDING_COMPANY`, `SHELL_COMPANY`, `COUNTERPARTY`, or `OTHER`. |
| incorporation_date | TEXT |  | ISO date of incorporation. |
| industry | TEXT |  | Business sector or trade activity. |
| employee_count | INTEGER |  | Employee count used to spot shell-company features. |
| annual_revenue_usd | REAL |  | Stated annual revenue. |
| business_description | TEXT |  | Short activity description. |
| active_flag | INTEGER |  | 1 if active in the synthetic dataset. |

Relationship: one entity can become one corporate client; entities can own other entities.

### 3. `corporate_clients`

Customer-onboarding profile for entities that are actual bank/financial-institution clients.

| Column | Type | Key | Description |
|---|---:|---|---|
| client_id | TEXT | PK | Unique corporate client ID. |
| entity_id | TEXT | FK, unique | Links the client to its legal entity record. |
| onboarding_date | TEXT |  | Date the relationship started. |
| customer_segment | TEXT |  | `SME`, `Corporate`, `Trade Finance`, etc. |
| expected_monthly_volume_usd | REAL |  | Stated expected monthly transaction value. |
| expected_monthly_txn_count | INTEGER |  | Stated expected monthly transaction count. |
| stated_source_of_funds | TEXT |  | Declared source of funds. |
| onboarding_channel | TEXT |  | Branch, relationship manager, remote onboarding, introducer. |
| initial_risk_rating | TEXT |  | `LOW`, `MEDIUM`, or `HIGH` at onboarding. |
| current_status | TEXT |  | `ACTIVE`, `REVIEW`, or `EXITED`. |

Relationship: each client has KYC documents and transactions.

### 4. `individuals`

Synthetic natural persons who can be UBOs, directors, signatories, PEPs, or sanctioned persons.

| Column | Type | Key | Description |
|---|---:|---|---|
| person_id | TEXT | PK | Unique synthetic person ID. |
| full_name | TEXT |  | Synthetic full name. |
| date_of_birth | TEXT |  | ISO date of birth. |
| nationality_code | TEXT | FK | Synthetic nationality jurisdiction. |
| residence_code | TEXT | FK | Synthetic residence jurisdiction. |
| occupation | TEXT |  | Profession or role. |
| id_document_ref | TEXT |  | Synthetic identity-document reference. |
| deceased_flag | INTEGER |  | 1 if marked deceased, useful for impossible ownership checks. |

Relationship: individuals can own entities and can appear on PEP, sanctions, or adverse-media lists.

### 5. `ownership_registry`

Ownership edges used for UBO mapping. This table supports multi-layer corporate ownership chains and circular ownership tests.

| Column | Type | Key | Description |
|---|---:|---|---|
| ownership_id | TEXT | PK | Unique ownership edge ID. |
| owned_entity_id | TEXT | FK | Entity being owned. |
| owner_type | TEXT |  | `ENTITY` or `INDIVIDUAL`. |
| owner_entity_id | TEXT | FK nullable | Corporate owner if `owner_type = ENTITY`. |
| owner_person_id | TEXT | FK nullable | Individual owner if `owner_type = INDIVIDUAL`. |
| ownership_percent | REAL |  | Direct ownership percentage. |
| control_type | TEXT |  | `SHAREHOLDER`, `VOTING_RIGHTS`, `NOMINEE`, `DIRECTOR_CONTROL`, or `TRUST_BENEFICIARY`. |
| effective_from | TEXT |  | Start date of ownership. |
| effective_to | TEXT nullable | End date if ownership ended. |
| source_document | TEXT |  | KYC document or registry source used to support the ownership claim. |

Relationship: recursive SQL will traverse from a client entity through corporate owners until individual UBOs are found.

### 6. `kyc_requirements`

Checklist of documents expected for each client/entity type.

| Column | Type | Key | Description |
|---|---:|---|---|
| requirement_id | TEXT | PK | Unique requirement ID. |
| legal_entity_type | TEXT |  | Entity type the requirement applies to. |
| document_type | TEXT |  | Required document name. |
| mandatory_flag | INTEGER |  | 1 if required for KYC completeness. |
| refresh_months | INTEGER |  | How often the document should be refreshed. |

Relationship: compared with `kyc_documents` to detect missing KYC evidence.

### 7. `kyc_documents`

Documents collected during CDD/EDD.

| Column | Type | Key | Description |
|---|---:|---|---|
| document_id | TEXT | PK | Unique document ID. |
| client_id | TEXT | FK | Corporate client the document belongs to. |
| document_type | TEXT |  | Incorporation certificate, BO declaration, proof of address, tax registration, etc. |
| document_number | TEXT |  | Synthetic document reference. |
| issue_date | TEXT |  | ISO issue date. |
| expiry_date | TEXT nullable | ISO expiry date where applicable. |
| verification_status | TEXT |  | `VERIFIED`, `PENDING`, `EXPIRED`, `REJECTED`, or `SUSPECTED_FORGED`. |
| authenticity_score | REAL |  | 0-1 score; low scores support forged-document red flags. |
| red_flag_notes | TEXT |  | Analyst-readable reason for concern. |

Relationship: used for KYC completeness and integrity checks.

### 8. `transactions`

Synthetic payments used for transaction monitoring.

| Column | Type | Key | Description |
|---|---:|---|---|
| transaction_id | TEXT | PK | Unique transaction ID. |
| client_id | TEXT | FK | Client sending or receiving funds. |
| transaction_date | TEXT |  | ISO transaction date. |
| direction | TEXT |  | `INBOUND` or `OUTBOUND`. |
| amount_usd | REAL |  | Transaction value normalized to USD. |
| currency | TEXT |  | Original currency code. |
| counterparty_name | TEXT |  | Synthetic counterparty name. |
| counterparty_jurisdiction_code | TEXT | FK | Counterparty jurisdiction. |
| channel | TEXT |  | Wire, cash deposit, trade payment, crypto exchange, etc. |
| purpose_code | TEXT |  | Invoice payment, consulting fee, import/export, loan repayment, etc. |
| transaction_reference | TEXT |  | Synthetic payment reference. |

Relationship: analyzed with window functions for velocity, spikes, high-risk corridors, and structuring.

### 9. `sanctions_watchlist`

Synthetic sanctions list used for screening entities and UBOs.

| Column | Type | Key | Description |
|---|---:|---|---|
| sanctions_id | TEXT | PK | Unique watchlist entry ID. |
| subject_type | TEXT |  | `ENTITY` or `INDIVIDUAL`. |
| primary_name | TEXT |  | Main listed name. |
| aliases | TEXT |  | Pipe-separated aliases for simple matching. |
| date_of_birth | TEXT nullable | DOB for individual matching. |
| jurisdiction_code | TEXT nullable | Associated jurisdiction. |
| program | TEXT |  | Synthetic sanctions program/category. |
| reason | TEXT |  | Sanctions reason, e.g. sanctions evasion, corruption, illicit finance. |
| listed_date | TEXT |  | ISO date listed. |
| active_flag | INTEGER |  | 1 if active. |

Relationship: matched to `entities` and resolved UBOs from `individuals`.

### 10. `pep_registry`

Synthetic PEP list.

| Column | Type | Key | Description |
|---|---:|---|---|
| pep_id | TEXT | PK | Unique PEP record ID. |
| person_id | TEXT nullable | FK if the PEP is already in `individuals`. |
| full_name | TEXT |  | PEP name for name-based screening. |
| jurisdiction_code | TEXT | FK | Country/territory connected to the role. |
| pep_type | TEXT |  | `DOMESTIC`, `FOREIGN`, `INTERNATIONAL_ORG`, or `FAMILY_ASSOCIATE`. |
| role_title | TEXT |  | Political/public role. |
| institution | TEXT |  | Government body or public institution. |
| start_date | TEXT |  | Role start date. |
| end_date | TEXT nullable | Role end date if no longer active. |
| risk_level | TEXT |  | `MEDIUM` or `HIGH`. |

Relationship: matched to individual owners, including indirect owners buried in ownership layers.

### 11. `adverse_media`

Synthetic negative-news records for entity/person screening.

| Column | Type | Key | Description |
|---|---:|---|---|
| media_id | TEXT | PK | Unique adverse-media record ID. |
| subject_type | TEXT |  | `ENTITY` or `INDIVIDUAL`. |
| subject_name | TEXT |  | Name mentioned in the media item. |
| linked_entity_id | TEXT nullable | FK if the item is tied to an entity in the dataset. |
| linked_person_id | TEXT nullable | FK if the item is tied to a person in the dataset. |
| risk_category | TEXT |  | Fraud, corruption, money laundering, sanctions evasion, shell company, etc. |
| publication_date | TEXT |  | ISO date of publication. |
| source_name | TEXT |  | Synthetic source/publication name. |
| headline | TEXT |  | Synthetic headline. |
| summary | TEXT |  | Short analyst-readable summary. |
| credibility_score | REAL |  | 0-1 score for source reliability. |

Relationship: matched directly to clients, entities, and UBOs for EDD escalation.

### 12. `ground_truth_cases`

Validation-only table/file documenting injected bad actors. This should be visible to the project reviewer, but not used by analyst queries to decide risk.

| Column | Type | Key | Description |
|---|---:|---|---|
| case_id | TEXT | PK | Injected typology ID. |
| typology | TEXT |  | AML typology injected. |
| primary_client_id | TEXT | FK | Main client involved. |
| related_entity_ids | TEXT |  | Pipe-separated entity IDs. |
| related_person_ids | TEXT |  | Pipe-separated person IDs. |
| expected_red_flags | TEXT |  | Red flags the SQL suite should detect. |
| detection_queries | TEXT |  | Query names expected to surface the case. |
| explanation | TEXT |  | Plain-language description of the injected case. |

Relationship: used after running the query suite to prove the detections worked.

## Injected Bad-Actor Typologies

These cases will be seeded in Phase 2 so the SQL queries have known targets to detect.

| Case ID | Typology | What will be injected | Expected detection |
|---|---|---|---|
| GT-001 | Shell company in high-risk jurisdiction | A client incorporated in a synthetic high-risk offshore jurisdiction, very low employees, vague consulting/trading activity, high revenue, and high-risk counterparties. | Jurisdiction risk, shell indicators, adverse media, high-risk transaction corridors. |
| GT-002 | Circular/layered ownership hiding a UBO | A client owned through several holding companies, including a circular ownership link and one individual who ultimately controls the chain. | Recursive UBO traversal, cycle handling, opacity score. |
| GT-003 | UBO matching sanctions entry | A resolved individual UBO whose name/DOB/nationality matches an active synthetic sanctions record. | UBO sanctions screening and high-risk alert list. |
| GT-004 | PEP buried in ownership layer | A foreign PEP does not directly own the client, but controls an intermediate holding company in the ownership chain. | Recursive UBO traversal plus PEP screening. |
| GT-005 | Missing/forged KYC documentation | A client with missing beneficial-ownership declaration, expired registration evidence, and one suspected forged document with low authenticity score. | KYC completeness and integrity query. |
| GT-006 | Sudden spike and structuring/smurfing | A client with normal baseline activity followed by repeated payments just below an internal review threshold and a sharp month-over-month velocity spike. | Window-function transaction anomaly query and risk score. |

## Planned Relationships for Phase 3 SQL

- `corporate_clients -> entities`: identifies the legal entity behind each customer.
- `entities -> ownership_registry -> individuals/entities`: resolves direct and indirect beneficial owners.
- `ownership_registry recursive CTE`: follows ownership layers until individual UBOs are found.
- `individuals/entities -> sanctions_watchlist`: screens clients and UBOs against synthetic sanctions records.
- `individuals -> pep_registry`: detects PEP exposure, including indirect exposure.
- `corporate_clients -> kyc_documents`: checks document completeness, expiry, and suspected forgery.
- `corporate_clients -> transactions`: detects velocity, spikes, structuring, and risky corridors.
- All red flags feed the final composite risk score.

## How To Explain This In An Interview

I designed the database around the actual AML workflow: first identify the corporate customer, then map who owns or controls it, then screen those parties, then review documents and transactions. The `ownership_registry` is the key table because it stores ownership as links between entities and people, which lets a recursive SQL query trace multi-layer ownership until it finds the real UBO.

The project also includes known injected red-flag cases. That means the investigation tool can be tested like a forensic method: we know the ground truth, run the SQL queries, and confirm whether the evidence correctly identifies the suspicious cases.
