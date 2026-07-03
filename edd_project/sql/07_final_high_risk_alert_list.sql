/*
Query 07: Final high-risk alert list.

WHAT IT CHECKS:
This query creates the analyst worklist by combining the weighted risk score with
mandatory escalation triggers such as sanctions matches, PEP exposure, suspected
forged KYC documents, circular ownership, and structuring activity.

WHY IT MATTERS FOR AML:
Analysts need a prioritized queue, not isolated red flags spread across different
tables. This query turns the investigation outputs into a practical EDD/SAR review
list with the reason each client was flagged.

HOW TO READ THE SQL:
Most CTEs create one red-flag summary per client. The scored CTE calculates the
same weighted score used in Query 06. The final SELECT ranks clients and writes a
plain-language red-flag summary.
*/

WITH RECURSIVE ownership_chain AS (
    SELECT
        cc.client_id,
        client_entity.entity_id AS root_entity_id,
        o.owner_type,
        o.owner_entity_id,
        o.owner_person_id,
        o.ownership_percent AS effective_ownership_percent,
        o.control_type,
        1 AS ownership_depth,
        '|' || client_entity.entity_id || '|' ||
            CASE
                WHEN o.owner_type = 'ENTITY' THEN o.owner_entity_id || '|'
                ELSE ''
            END AS visited_entities,
        0 AS circular_ownership_flag
    FROM corporate_clients cc
    JOIN entities client_entity
        ON client_entity.entity_id = cc.entity_id
    JOIN ownership_registry o
        ON o.owned_entity_id = client_entity.entity_id
    WHERE COALESCE(o.effective_to, '') = ''

    UNION ALL

    SELECT
        oc.client_id,
        oc.root_entity_id,
        o.owner_type,
        o.owner_entity_id,
        o.owner_person_id,
        ROUND(oc.effective_ownership_percent * o.ownership_percent / 100.0, 4)
            AS effective_ownership_percent,
        o.control_type,
        oc.ownership_depth + 1 AS ownership_depth,
        oc.visited_entities ||
            CASE
                WHEN o.owner_type = 'ENTITY' THEN o.owner_entity_id || '|'
                ELSE ''
            END AS visited_entities,
        CASE
            WHEN o.owner_type = 'ENTITY'
                 AND INSTR(oc.visited_entities, '|' || o.owner_entity_id || '|') > 0
                THEN 1
            ELSE 0
        END AS circular_ownership_flag
    FROM ownership_chain oc
    JOIN ownership_registry o
        ON o.owned_entity_id = oc.owner_entity_id
    WHERE oc.owner_type = 'ENTITY'
      AND oc.circular_ownership_flag = 0
      AND oc.ownership_depth < 8
      AND COALESCE(o.effective_to, '') = ''
),
ownership_summary AS (
    SELECT
        oc.client_id,
        MAX(oc.ownership_depth) AS max_ownership_depth,
        MAX(oc.circular_ownership_flag) AS circular_ownership_flag,
        COUNT(DISTINCT CASE WHEN oc.owner_type = 'INDIVIDUAL' THEN oc.owner_person_id END)
            AS resolved_individual_owner_count,
        SUM(
            CASE
                WHEN oc.owner_type = 'ENTITY'
                     AND owner_entity_jur.fatf_risk_tier = 'HIGH' THEN 1
                ELSE 0
            END
        ) AS high_risk_owner_entity_count,
        SUM(
            CASE
                WHEN oc.owner_type = 'INDIVIDUAL'
                     AND (
                         owner_nat.fatf_risk_tier = 'HIGH'
                         OR owner_res.fatf_risk_tier = 'HIGH'
                     ) THEN 1
                ELSE 0
            END
        ) AS high_risk_individual_owner_count,
        SUM(CASE WHEN oc.control_type = 'NOMINEE' THEN 1 ELSE 0 END)
            AS nominee_control_count
    FROM ownership_chain oc
    LEFT JOIN entities owner_entity
        ON owner_entity.entity_id = oc.owner_entity_id
    LEFT JOIN jurisdictions owner_entity_jur
        ON owner_entity_jur.jurisdiction_code = owner_entity.jurisdiction_code
    LEFT JOIN individuals owner_person
        ON owner_person.person_id = oc.owner_person_id
    LEFT JOIN jurisdictions owner_nat
        ON owner_nat.jurisdiction_code = owner_person.nationality_code
    LEFT JOIN jurisdictions owner_res
        ON owner_res.jurisdiction_code = owner_person.residence_code
    GROUP BY oc.client_id
),
resolved_ubos AS (
    SELECT
        client_id,
        owner_person_id AS person_id,
        MAX(effective_ownership_percent) AS max_effective_ownership_percent
    FROM ownership_chain
    WHERE owner_type = 'INDIVIDUAL'
    GROUP BY
        client_id,
        owner_person_id
),
sanctions_summary AS (
    SELECT
        ru.client_id,
        COUNT(DISTINCT sw.sanctions_id) AS sanctions_match_count
    FROM resolved_ubos ru
    JOIN individuals i
        ON i.person_id = ru.person_id
    JOIN sanctions_watchlist sw
        ON sw.subject_type = 'INDIVIDUAL'
       AND sw.active_flag = 1
       AND (
            (
                LOWER(i.full_name) = LOWER(sw.primary_name)
                AND (sw.date_of_birth = '' OR i.date_of_birth = sw.date_of_birth)
            )
            OR LOWER('|' || sw.aliases || '|') LIKE '%|' || LOWER(i.full_name) || '|%'
       )
    GROUP BY ru.client_id
),
pep_summary AS (
    SELECT
        ru.client_id,
        COUNT(DISTINCT pep.pep_id) AS pep_match_count
    FROM resolved_ubos ru
    JOIN individuals i
        ON i.person_id = ru.person_id
    JOIN pep_registry pep
        ON pep.person_id = i.person_id
        OR (
            COALESCE(pep.person_id, '') = ''
            AND LOWER(pep.full_name) = LOWER(i.full_name)
            AND pep.jurisdiction_code = i.nationality_code
        )
    GROUP BY ru.client_id
),
kyc_required AS (
    SELECT
        cc.client_id,
        req.document_type,
        kd.document_id,
        kd.expiry_date,
        kd.verification_status,
        kd.authenticity_score
    FROM corporate_clients cc
    JOIN entities client_entity
        ON client_entity.entity_id = cc.entity_id
    JOIN kyc_requirements req
        ON req.legal_entity_type = client_entity.legal_entity_type
       AND req.mandatory_flag = 1
    LEFT JOIN kyc_documents kd
        ON kd.client_id = cc.client_id
       AND kd.document_type = req.document_type
),
kyc_summary AS (
    SELECT
        client_id,
        SUM(CASE WHEN document_id IS NULL THEN 1 ELSE 0 END) AS missing_doc_count,
        SUM(
            CASE
                WHEN document_id IS NOT NULL
                     AND (
                         verification_status = 'SUSPECTED_FORGED'
                         OR authenticity_score < 0.60
                     ) THEN 1
                ELSE 0
            END
        ) AS forged_doc_count,
        SUM(
            CASE
                WHEN document_id IS NOT NULL
                     AND COALESCE(expiry_date, '') <> ''
                     AND expiry_date < '2026-06-30' THEN 1
                ELSE 0
            END
        ) AS expired_doc_count,
        SUM(
            CASE
                WHEN verification_status IN ('PENDING', 'REJECTED') THEN 1
                ELSE 0
            END
        ) AS pending_or_rejected_doc_count
    FROM kyc_required
    GROUP BY client_id
),
monthly_activity AS (
    SELECT
        cc.client_id,
        cc.expected_monthly_volume_usd,
        cc.expected_monthly_txn_count,
        SUBSTR(t.transaction_date, 1, 7) AS txn_month,
        COUNT(*) AS txn_count,
        SUM(t.amount_usd) AS total_amount_usd,
        SUM(CASE WHEN t.amount_usd >= 9000 AND t.amount_usd < 10000 THEN 1 ELSE 0 END)
            AS structuring_count,
        SUM(CASE WHEN j.fatf_risk_tier = 'HIGH' THEN 1 ELSE 0 END)
            AS high_risk_counterparty_count
    FROM corporate_clients cc
    JOIN transactions t
        ON t.client_id = cc.client_id
    JOIN jurisdictions j
        ON j.jurisdiction_code = t.counterparty_jurisdiction_code
    GROUP BY
        cc.client_id,
        cc.expected_monthly_volume_usd,
        cc.expected_monthly_txn_count,
        SUBSTR(t.transaction_date, 1, 7)
),
activity_with_windows AS (
    SELECT
        ma.*,
        AVG(txn_count) OVER (
            PARTITION BY client_id
            ORDER BY txn_month
            ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING
        ) AS avg_txn_count_prior_3m,
        AVG(total_amount_usd) OVER (
            PARTITION BY client_id
            ORDER BY txn_month
            ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING
        ) AS avg_amount_prior_3m
    FROM monthly_activity ma
),
transaction_summary AS (
    SELECT
        client_id,
        SUM(
            CASE
                WHEN avg_txn_count_prior_3m IS NOT NULL
                     AND txn_count >= avg_txn_count_prior_3m * 2.5
                     AND txn_count >= expected_monthly_txn_count * 2
                     AND txn_count >= 10 THEN 1
                ELSE 0
            END
        ) AS transaction_velocity_spike_months,
        SUM(
            CASE
                WHEN avg_amount_prior_3m IS NOT NULL
                     AND total_amount_usd >= avg_amount_prior_3m * 2.5
                     AND total_amount_usd >= expected_monthly_volume_usd * 2 THEN 1
                ELSE 0
            END
        ) AS value_spike_months,
        SUM(CASE WHEN structuring_count >= 5 THEN 1 ELSE 0 END)
            AS structuring_months,
        SUM(CASE WHEN high_risk_counterparty_count >= 6 THEN 1 ELSE 0 END)
            AS high_risk_corridor_months
    FROM activity_with_windows
    GROUP BY client_id
),
adverse_entity AS (
    SELECT
        cc.client_id,
        am.media_id,
        am.credibility_score
    FROM corporate_clients cc
    JOIN entities client_entity
        ON client_entity.entity_id = cc.entity_id
    JOIN adverse_media am
        ON am.subject_type = 'ENTITY'
       AND (
            am.linked_entity_id = client_entity.entity_id
            OR LOWER(am.subject_name) = LOWER(client_entity.legal_name)
       )
),
adverse_ubo AS (
    SELECT
        ru.client_id,
        am.media_id,
        am.credibility_score
    FROM resolved_ubos ru
    JOIN individuals i
        ON i.person_id = ru.person_id
    JOIN adverse_media am
        ON am.subject_type = 'INDIVIDUAL'
       AND (
            am.linked_person_id = i.person_id
            OR LOWER(am.subject_name) = LOWER(i.full_name)
       )
),
adverse_summary AS (
    SELECT
        client_id,
        COUNT(DISTINCT media_id) AS adverse_media_count,
        MAX(credibility_score) AS max_adverse_media_credibility
    FROM (
        SELECT * FROM adverse_entity
        UNION ALL
        SELECT * FROM adverse_ubo
    )
    GROUP BY client_id
),
risk_inputs AS (
    SELECT
        cc.client_id,
        client_entity.legal_name AS client_name,
        jur.jurisdiction_name,
        jur.fatf_risk_tier AS client_jurisdiction_risk,
        jur.tax_haven_flag,
        jur.secrecy_score,
        client_entity.legal_entity_type,
        client_entity.industry,
        client_entity.employee_count,
        client_entity.annual_revenue_usd,
        cc.customer_segment,
        cc.initial_risk_rating,
        CASE
            WHEN client_entity.employee_count <= 2
                 AND client_entity.annual_revenue_usd >= 1000000
                THEN 1
            ELSE 0
        END AS shell_company_indicator_flag,
        COALESCE(os.max_ownership_depth, 0) AS max_ownership_depth,
        COALESCE(os.circular_ownership_flag, 0) AS circular_ownership_flag,
        COALESCE(os.resolved_individual_owner_count, 0) AS resolved_individual_owner_count,
        COALESCE(os.high_risk_owner_entity_count, 0) AS high_risk_owner_entity_count,
        COALESCE(os.high_risk_individual_owner_count, 0) AS high_risk_individual_owner_count,
        COALESCE(os.nominee_control_count, 0) AS nominee_control_count,
        COALESCE(ss.sanctions_match_count, 0) AS sanctions_match_count,
        COALESCE(ps.pep_match_count, 0) AS pep_match_count,
        COALESCE(ks.missing_doc_count, 0) AS missing_doc_count,
        COALESCE(ks.forged_doc_count, 0) AS forged_doc_count,
        COALESCE(ks.expired_doc_count, 0) AS expired_doc_count,
        COALESCE(ks.pending_or_rejected_doc_count, 0) AS pending_or_rejected_doc_count,
        COALESCE(ts.transaction_velocity_spike_months, 0) AS transaction_velocity_spike_months,
        COALESCE(ts.value_spike_months, 0) AS value_spike_months,
        COALESCE(ts.structuring_months, 0) AS structuring_months,
        COALESCE(ts.high_risk_corridor_months, 0) AS high_risk_corridor_months,
        COALESCE(ads.adverse_media_count, 0) AS adverse_media_count,
        COALESCE(ads.max_adverse_media_credibility, 0) AS max_adverse_media_credibility
    FROM corporate_clients cc
    JOIN entities client_entity
        ON client_entity.entity_id = cc.entity_id
    JOIN jurisdictions jur
        ON jur.jurisdiction_code = client_entity.jurisdiction_code
    LEFT JOIN ownership_summary os
        ON os.client_id = cc.client_id
    LEFT JOIN sanctions_summary ss
        ON ss.client_id = cc.client_id
    LEFT JOIN pep_summary ps
        ON ps.client_id = cc.client_id
    LEFT JOIN kyc_summary ks
        ON ks.client_id = cc.client_id
    LEFT JOIN transaction_summary ts
        ON ts.client_id = cc.client_id
    LEFT JOIN adverse_summary ads
        ON ads.client_id = cc.client_id
),
scored AS (
    SELECT
        *,
        (
            CASE
                WHEN client_jurisdiction_risk = 'HIGH' THEN 15
                WHEN client_jurisdiction_risk = 'MEDIUM' THEN 6
                ELSE 0
            END
            + CASE WHEN tax_haven_flag = 1 THEN 8 ELSE 0 END
            + CASE WHEN shell_company_indicator_flag = 1 THEN 20 ELSE 0 END
            + CASE WHEN sanctions_match_count > 0 THEN 70 ELSE 0 END
            + CASE WHEN pep_match_count > 0 THEN 45 ELSE 0 END
            + CASE WHEN adverse_media_count > 0 THEN 15 ELSE 0 END
            + CASE WHEN forged_doc_count > 0 THEN 40 ELSE 0 END
            + CASE WHEN missing_doc_count > 0 THEN 20 ELSE 0 END
            + CASE WHEN expired_doc_count > 0 THEN 8 ELSE 0 END
            + CASE WHEN pending_or_rejected_doc_count > 0 THEN 8 ELSE 0 END
            + CASE WHEN transaction_velocity_spike_months > 0 THEN 25 ELSE 0 END
            + CASE WHEN value_spike_months > 0 THEN 15 ELSE 0 END
            + CASE WHEN structuring_months > 0 THEN 35 ELSE 0 END
            + CASE WHEN high_risk_corridor_months > 0 THEN 12 ELSE 0 END
            + CASE WHEN circular_ownership_flag = 1 THEN 35 ELSE 0 END
            + CASE
                WHEN max_ownership_depth >= 3 THEN 15
                WHEN max_ownership_depth = 2 THEN 6
                ELSE 0
            END
            + CASE WHEN high_risk_owner_entity_count > 0 THEN 15 ELSE 0 END
            + CASE WHEN high_risk_individual_owner_count > 0 THEN 10 ELSE 0 END
            + CASE WHEN nominee_control_count > 0 THEN 12 ELSE 0 END
        ) AS composite_risk_score
    FROM risk_inputs
),
high_risk_alerts AS (
    SELECT
        *,
        CASE
            WHEN composite_risk_score >= 70 THEN 'HIGH'
            WHEN composite_risk_score >= 35 THEN 'MEDIUM'
            ELSE 'LOW'
        END AS calculated_risk_tier,
        CASE
            WHEN sanctions_match_count > 0
                 OR pep_match_count > 0
                 OR forged_doc_count > 0
                 OR circular_ownership_flag = 1
                 OR structuring_months > 0
                 OR (
                     shell_company_indicator_flag = 1
                     AND (
                         adverse_media_count > 0
                         OR high_risk_corridor_months > 0
                         OR client_jurisdiction_risk = 'HIGH'
                     )
                 )
                THEN 1
            ELSE 0
        END AS mandatory_escalation_flag
    FROM scored
    WHERE composite_risk_score >= 70
)
SELECT
    ROW_NUMBER() OVER (
        ORDER BY
            composite_risk_score DESC,
            mandatory_escalation_flag DESC,
            sanctions_match_count DESC,
            pep_match_count DESC,
            client_id
    ) AS alert_rank,
    client_id,
    client_name,
    calculated_risk_tier,
    composite_risk_score,
    mandatory_escalation_flag,
    jurisdiction_name,
    client_jurisdiction_risk,
    legal_entity_type,
    industry,
    customer_segment,
    TRIM(
        CASE WHEN sanctions_match_count > 0 THEN 'sanctions match; ' ELSE '' END ||
        CASE WHEN pep_match_count > 0 THEN 'PEP exposure; ' ELSE '' END ||
        CASE WHEN circular_ownership_flag = 1 THEN 'circular ownership; ' ELSE '' END ||
        CASE WHEN max_ownership_depth >= 3 THEN 'deep ownership chain; ' ELSE '' END ||
        CASE WHEN high_risk_owner_entity_count > 0 THEN 'high-risk owner jurisdiction; ' ELSE '' END ||
        CASE WHEN nominee_control_count > 0 THEN 'nominee control; ' ELSE '' END ||
        CASE WHEN shell_company_indicator_flag = 1 THEN 'shell-company indicators; ' ELSE '' END ||
        CASE WHEN forged_doc_count > 0 THEN 'suspected forged KYC document; ' ELSE '' END ||
        CASE WHEN missing_doc_count > 0 THEN 'missing mandatory KYC documents; ' ELSE '' END ||
        CASE WHEN expired_doc_count > 0 THEN 'expired KYC documents; ' ELSE '' END ||
        CASE WHEN adverse_media_count > 0 THEN 'adverse media; ' ELSE '' END ||
        CASE WHEN transaction_velocity_spike_months > 0 THEN 'transaction velocity spike; ' ELSE '' END ||
        CASE WHEN value_spike_months > 0 THEN 'transaction value spike; ' ELSE '' END ||
        CASE WHEN structuring_months > 0 THEN 'possible structuring/smurfing; ' ELSE '' END ||
        CASE WHEN high_risk_corridor_months > 0 THEN 'high-risk transaction corridor; ' ELSE '' END
    ) AS red_flag_summary,
    CASE
        WHEN sanctions_match_count > 0
            THEN 'Immediate sanctions escalation and relationship hold review'
        WHEN pep_match_count > 0
            THEN 'EDD review for PEP exposure and source-of-wealth/source-of-funds evidence'
        WHEN shell_company_indicator_flag = 1
             OR high_risk_corridor_months > 0
            THEN 'Senior analyst EDD review and SAR consideration'
        WHEN forged_doc_count > 0 OR missing_doc_count > 0
            THEN 'EDD document remediation and authenticity review'
        WHEN structuring_months > 0 OR transaction_velocity_spike_months > 0
            THEN 'Transaction-monitoring case review and SAR consideration'
        WHEN circular_ownership_flag = 1 OR max_ownership_depth >= 3
            THEN 'UBO clarification and ownership evidence request'
        ELSE 'Senior analyst EDD review'
    END AS recommended_next_step,
    sanctions_match_count,
    pep_match_count,
    adverse_media_count,
    max_adverse_media_credibility,
    missing_doc_count,
    forged_doc_count,
    expired_doc_count,
    pending_or_rejected_doc_count,
    max_ownership_depth,
    circular_ownership_flag,
    resolved_individual_owner_count,
    high_risk_owner_entity_count,
    high_risk_individual_owner_count,
    nominee_control_count,
    shell_company_indicator_flag,
    transaction_velocity_spike_months,
    value_spike_months,
    structuring_months,
    high_risk_corridor_months
FROM high_risk_alerts
ORDER BY
    alert_rank;
