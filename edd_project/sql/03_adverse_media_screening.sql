/*
Query 03: Adverse-media screening for clients and resolved UBOs.

WHAT IT CHECKS:
This query looks for synthetic adverse-media records tied to client entities and
resolved UBOs. It prioritizes higher-credibility records and AML-relevant risk
categories such as money laundering, corruption, sanctions evasion, and shell
company activity.

WHY IT MATTERS FOR AML:
Adverse media does not automatically prove wrongdoing, but it is a core EDD input.
Negative news can show predicate-crime exposure, undisclosed shell-company use,
or reputational risk that should be reviewed before onboarding or continuing a
relationship.

HOW TO READ THE SQL:
The recursive CTE resolves UBOs. The screening section then uses two joins:
one for adverse media linked to the client entity, and one for adverse media
linked to a resolved individual owner.
*/

WITH RECURSIVE ownership_chain AS (
    SELECT
        cc.client_id,
        client_entity.entity_id AS root_entity_id,
        client_entity.legal_name AS client_name,
        o.owner_type,
        o.owner_entity_id,
        o.owner_person_id,
        o.ownership_percent AS effective_ownership_percent,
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
        oc.client_name,
        o.owner_type,
        o.owner_entity_id,
        o.owner_person_id,
        ROUND(oc.effective_ownership_percent * o.ownership_percent / 100.0, 4)
            AS effective_ownership_percent,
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
resolved_ubos AS (
    SELECT
        client_id,
        root_entity_id,
        client_name,
        owner_person_id AS person_id,
        MAX(effective_ownership_percent) AS max_effective_ownership_percent
    FROM ownership_chain
    WHERE owner_type = 'INDIVIDUAL'
    GROUP BY
        client_id,
        root_entity_id,
        client_name,
        owner_person_id
),
entity_media AS (
    SELECT
        cc.client_id,
        client_entity.legal_name AS client_name,
        'CLIENT_ENTITY' AS screened_party_type,
        client_entity.entity_id AS screened_party_id,
        client_entity.legal_name AS screened_name,
        am.media_id,
        am.risk_category,
        am.publication_date,
        am.source_name,
        am.headline,
        am.summary,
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
ubo_media AS (
    SELECT
        ru.client_id,
        ru.client_name,
        'RESOLVED_UBO' AS screened_party_type,
        i.person_id AS screened_party_id,
        i.full_name AS screened_name,
        am.media_id,
        am.risk_category,
        am.publication_date,
        am.source_name,
        am.headline,
        am.summary,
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
)
SELECT
    client_id,
    client_name,
    screened_party_type,
    screened_party_id,
    screened_name,
    media_id,
    risk_category,
    publication_date,
    source_name,
    headline,
    summary,
    credibility_score,
    CASE
        WHEN credibility_score >= 0.75
             AND risk_category IN ('Money Laundering', 'Sanctions Evasion', 'Corruption', 'Shell Company')
            THEN 'HIGH_PRIORITY_EDD_REVIEW'
        WHEN credibility_score >= 0.60 THEN 'STANDARD_EDD_REVIEW'
        ELSE 'LOW_CONFIDENCE_CONTEXT'
    END AS review_priority
FROM entity_media
UNION ALL
SELECT
    client_id,
    client_name,
    screened_party_type,
    screened_party_id,
    screened_name,
    media_id,
    risk_category,
    publication_date,
    source_name,
    headline,
    summary,
    credibility_score,
    CASE
        WHEN credibility_score >= 0.75
             AND risk_category IN ('Money Laundering', 'Sanctions Evasion', 'Corruption', 'Shell Company')
            THEN 'HIGH_PRIORITY_EDD_REVIEW'
        WHEN credibility_score >= 0.60 THEN 'STANDARD_EDD_REVIEW'
        ELSE 'LOW_CONFIDENCE_CONTEXT'
    END AS review_priority
FROM ubo_media
ORDER BY
    credibility_score DESC,
    publication_date DESC,
    client_id;
