/*
Query 01: UBO network traversal.

WHAT IT CHECKS:
This query follows direct and indirect ownership links from each corporate client
until it reaches individual owners. It also marks circular ownership links, where
one company in the chain points back to a company already visited.

WHY IT MATTERS FOR AML:
Enhanced Due Diligence requires the analyst to understand who ultimately owns or
controls a corporate customer. Layered ownership, nominee control, and circular
ownership can hide the true UBO and are common red flags in shell-company and
layering typologies.

HOW TO READ THE SQL:
The recursive CTE starts with the direct owners of each client entity. Each
recursive step follows the next corporate owner. The path and visited entity list
make the ownership chain explainable and prevent endless loops.
*/

WITH RECURSIVE ownership_chain AS (
    SELECT
        cc.client_id,
        client_entity.entity_id AS root_entity_id,
        client_entity.legal_name AS client_name,
        client_jur.jurisdiction_name AS client_jurisdiction,
        client_jur.fatf_risk_tier AS client_jurisdiction_risk,
        o.owned_entity_id,
        o.owner_type,
        o.owner_entity_id,
        o.owner_person_id,
        o.ownership_percent AS direct_ownership_percent,
        o.ownership_percent AS effective_ownership_percent,
        o.control_type,
        1 AS ownership_depth,
        client_entity.legal_name || ' -> ' ||
            COALESCE(owner_entity.legal_name, owner_person.full_name) AS ownership_path,
        '|' || client_entity.entity_id || '|' ||
            CASE
                WHEN o.owner_type = 'ENTITY' THEN o.owner_entity_id || '|'
                ELSE ''
            END AS visited_entities,
        0 AS circular_ownership_flag,
        o.control_type AS control_path
    FROM corporate_clients cc
    JOIN entities client_entity
        ON client_entity.entity_id = cc.entity_id
    JOIN jurisdictions client_jur
        ON client_jur.jurisdiction_code = client_entity.jurisdiction_code
    JOIN ownership_registry o
        ON o.owned_entity_id = client_entity.entity_id
    LEFT JOIN entities owner_entity
        ON owner_entity.entity_id = o.owner_entity_id
    LEFT JOIN individuals owner_person
        ON owner_person.person_id = o.owner_person_id
    WHERE COALESCE(o.effective_to, '') = ''

    UNION ALL

    SELECT
        oc.client_id,
        oc.root_entity_id,
        oc.client_name,
        oc.client_jurisdiction,
        oc.client_jurisdiction_risk,
        o.owned_entity_id,
        o.owner_type,
        o.owner_entity_id,
        o.owner_person_id,
        o.ownership_percent AS direct_ownership_percent,
        ROUND(oc.effective_ownership_percent * o.ownership_percent / 100.0, 4)
            AS effective_ownership_percent,
        o.control_type,
        oc.ownership_depth + 1 AS ownership_depth,
        oc.ownership_path || ' -> ' ||
            COALESCE(owner_entity.legal_name, owner_person.full_name) AS ownership_path,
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
        END AS circular_ownership_flag,
        oc.control_path || ' > ' || o.control_type AS control_path
    FROM ownership_chain oc
    JOIN ownership_registry o
        ON o.owned_entity_id = oc.owner_entity_id
    LEFT JOIN entities owner_entity
        ON owner_entity.entity_id = o.owner_entity_id
    LEFT JOIN individuals owner_person
        ON owner_person.person_id = o.owner_person_id
    WHERE oc.owner_type = 'ENTITY'
      AND oc.circular_ownership_flag = 0
      AND oc.ownership_depth < 8
      AND COALESCE(o.effective_to, '') = ''
)
SELECT
    oc.client_id,
    oc.client_name,
    oc.client_jurisdiction,
    oc.client_jurisdiction_risk,
    CASE
        WHEN oc.circular_ownership_flag = 1 THEN 'CIRCULAR_OWNERSHIP_EDGE'
        WHEN oc.owner_type = 'INDIVIDUAL' THEN 'RESOLVED_INDIVIDUAL_OWNER'
        ELSE 'OPEN_CORPORATE_OWNER'
    END AS result_type,
    oc.owner_type,
    COALESCE(oc.owner_person_id, oc.owner_entity_id) AS owner_id,
    COALESCE(owner_person.full_name, owner_entity.legal_name) AS owner_name,
    owner_person.date_of_birth,
    owner_nat.jurisdiction_name AS owner_nationality,
    owner_res.jurisdiction_name AS owner_residence,
    owner_entity.jurisdiction_code AS owner_entity_jurisdiction_code,
    owner_entity_jur.jurisdiction_name AS owner_entity_jurisdiction,
    owner_entity_jur.fatf_risk_tier AS owner_entity_jurisdiction_risk,
    oc.direct_ownership_percent,
    ROUND(oc.effective_ownership_percent, 2) AS effective_ownership_percent,
    oc.ownership_depth,
    oc.control_path,
    oc.ownership_path,
    oc.circular_ownership_flag,
    CASE
        WHEN oc.circular_ownership_flag = 1 THEN 'CIRCULAR_OWNERSHIP_REVIEW'
        WHEN oc.owner_type = 'INDIVIDUAL'
             AND oc.effective_ownership_percent >= 25 THEN 'UBO_25_PERCENT_PLUS'
        WHEN oc.owner_type = 'INDIVIDUAL'
             AND oc.control_type IN ('DIRECTOR_CONTROL', 'NOMINEE', 'TRUST_BENEFICIARY')
            THEN 'CONTROL_RIGHTS_REVIEW'
        WHEN oc.owner_type = 'INDIVIDUAL' THEN 'MINORITY_OWNER'
        ELSE 'CORPORATE_LAYER_REVIEW'
    END AS ubo_relevance
FROM ownership_chain oc
LEFT JOIN individuals owner_person
    ON owner_person.person_id = oc.owner_person_id
LEFT JOIN jurisdictions owner_nat
    ON owner_nat.jurisdiction_code = owner_person.nationality_code
LEFT JOIN jurisdictions owner_res
    ON owner_res.jurisdiction_code = owner_person.residence_code
LEFT JOIN entities owner_entity
    ON owner_entity.entity_id = oc.owner_entity_id
LEFT JOIN jurisdictions owner_entity_jur
    ON owner_entity_jur.jurisdiction_code = owner_entity.jurisdiction_code
WHERE oc.owner_type = 'INDIVIDUAL'
   OR oc.circular_ownership_flag = 1
ORDER BY
    oc.client_id,
    oc.ownership_depth,
    owner_name;
