/*
Query 04: KYC completeness and document-integrity check.

WHAT IT CHECKS:
This query compares each client file against the required KYC document checklist
for its legal-entity type. It flags missing mandatory documents, expired documents,
rejected or pending documents, and suspected forged documents.

WHY IT MATTERS FOR AML:
CDD and EDD decisions are only defensible when the customer file is complete and
the evidence is reliable. Missing beneficial-ownership declarations, expired
registry evidence, or suspected forged documents can prevent accurate UBO mapping
and may require escalation.

HOW TO READ THE SQL:
The required_docs CTE creates one expected document row per client. The LEFT JOIN
to kyc_documents keeps the row even when the document is missing, which is how the
query finds gaps.
*/

WITH required_docs AS (
    SELECT
        cc.client_id,
        client_entity.legal_name AS client_name,
        client_entity.legal_entity_type,
        req.document_type,
        req.mandatory_flag,
        req.refresh_months
    FROM corporate_clients cc
    JOIN entities client_entity
        ON client_entity.entity_id = cc.entity_id
    JOIN kyc_requirements req
        ON req.legal_entity_type = client_entity.legal_entity_type
    WHERE req.mandatory_flag = 1
),
document_assessment AS (
    SELECT
        rd.client_id,
        rd.client_name,
        rd.legal_entity_type,
        rd.document_type,
        kd.document_id,
        kd.document_number,
        kd.issue_date,
        kd.expiry_date,
        kd.verification_status,
        kd.authenticity_score,
        kd.red_flag_notes,
        CASE
            WHEN kd.document_id IS NULL THEN 'MISSING'
            WHEN kd.verification_status = 'SUSPECTED_FORGED'
                 OR kd.authenticity_score < 0.60 THEN 'SUSPECTED_FORGED'
            WHEN kd.verification_status = 'REJECTED' THEN 'REJECTED'
            WHEN COALESCE(kd.expiry_date, '') <> ''
                 AND kd.expiry_date < '2026-06-30' THEN 'EXPIRED'
            WHEN kd.verification_status = 'EXPIRED' THEN 'EXPIRED'
            WHEN kd.verification_status = 'PENDING' THEN 'PENDING_REVIEW'
            ELSE 'OK'
        END AS problem_type
    FROM required_docs rd
    LEFT JOIN kyc_documents kd
        ON kd.client_id = rd.client_id
       AND kd.document_type = rd.document_type
)
SELECT
    client_id,
    client_name,
    legal_entity_type,
    document_type,
    COALESCE(document_id, 'NO_DOCUMENT') AS document_id,
    document_number,
    issue_date,
    expiry_date,
    verification_status,
    authenticity_score,
    problem_type,
    CASE
        WHEN problem_type = 'SUSPECTED_FORGED'
            THEN 'HIGH - authenticity concern affects reliability of the KYC file'
        WHEN problem_type = 'MISSING'
            THEN 'HIGH - mandatory CDD evidence is not available'
        WHEN problem_type = 'REJECTED'
            THEN 'HIGH - submitted evidence was not accepted'
        WHEN problem_type = 'EXPIRED'
            THEN 'MEDIUM - document refresh is required'
        WHEN problem_type = 'PENDING_REVIEW'
            THEN 'MEDIUM - verification is incomplete'
        ELSE 'LOW'
    END AS aml_review_priority,
    red_flag_notes
FROM document_assessment
WHERE problem_type <> 'OK'
ORDER BY
    CASE
        WHEN problem_type IN ('SUSPECTED_FORGED', 'MISSING', 'REJECTED') THEN 1
        WHEN problem_type IN ('EXPIRED', 'PENDING_REVIEW') THEN 2
        ELSE 3
    END,
    client_id,
    document_type;
