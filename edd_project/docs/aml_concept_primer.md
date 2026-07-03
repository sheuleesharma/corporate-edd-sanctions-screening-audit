# AML Concept Primer

This primer explains the core AML/KYC concepts used in the project. It is intentionally short and interview-focused.

## CDD - Customer Due Diligence

Customer Due Diligence is the baseline process of understanding who the customer is, what they do, who owns or controls them, and whether their expected activity makes sense.

In this project, CDD evidence includes:

- Corporate client profile
- Legal entity details
- KYC documents
- Stated source of funds
- Expected transaction volume and count
- Basic ownership information

## EDD - Enhanced Due Diligence

Enhanced Due Diligence is deeper review for higher-risk customers. EDD is used when the customer has risk factors such as high-risk jurisdiction exposure, complex ownership, PEP exposure, adverse media, sanctions concerns, or unusual transactions.

In this project, EDD is triggered by:

- High composite risk score
- Shell-company indicators
- Layered/circular ownership
- Sanctions or PEP exposure
- Missing or suspicious KYC documents
- High-risk transaction corridors
- Structuring or velocity anomalies

## UBO - Ultimate Beneficial Owner

The Ultimate Beneficial Owner is the natural person who ultimately owns or controls a company.

Why it matters:

- A company can look low-risk while its owner is high-risk.
- Sanctions or PEP exposure may sit behind a holding company.
- Layered ownership can hide the true controlling person.

This project uses a recursive SQL query to follow ownership chains until it reaches individual owners.

## PEP - Politically Exposed Person

A PEP is a person with a prominent public function, or someone closely connected to such a person. PEP status is not proof of wrongdoing, but it increases corruption, bribery, and reputational risk.

In this project, PEP exposure is tested against resolved UBOs, including owners hidden behind intermediate holding companies.

## Sanctions Screening

Sanctions screening checks whether a customer, entity, owner, or related party appears on a sanctions-style watchlist.

In this project:

- The sanctions list is synthetic.
- The query screens both client entities and UBOs.
- Individual matching uses name plus date of birth where available to reduce false positives.

## Adverse Media

Adverse media means negative news or public-source risk information about a customer, owner, or related entity.

Examples:

- Fraud allegations
- Corruption reporting
- Money laundering allegations
- Shell-company networks
- Sanctions evasion reporting

Adverse media does not prove misconduct by itself. It supports EDD review when combined with other red flags.

## SAR - Suspicious Activity Report

A SAR is a formal report submitted by a regulated institution when suspicious activity meets filing criteria. An analyst usually does not decide alone; the analyst compiles evidence and escalates to compliance or the financial intelligence unit process inside the institution.

In this project, the SAR evidence packet is not a legal filing. It is a structured case file showing:

- Why the client was flagged
- What evidence supports the concern
- Which SQL query found each red flag
- What action is recommended for compliance review

## Common Typologies Used In This Project

| Typology | Meaning |
|---|---|
| Shell company | A company with little visible operating activity, often used to hold or move funds. |
| Layering | Moving funds or ownership through layers to make tracing difficult. |
| Structuring/smurfing | Breaking activity into smaller amounts to avoid review thresholds. |
| High-risk corridor | Repeated payments involving higher-risk jurisdictions. |
| Nominee ownership | A person or company appears as owner on paper but may be acting for someone else. |
| Circular ownership | Companies own each other in a loop, making control hard to resolve. |

## Interview Explanation

CDD answers "Who is the customer?" EDD answers "Why is this customer higher risk, and what extra evidence do we need?" The SQL and Excel layers show how those concepts become an investigation workflow.
