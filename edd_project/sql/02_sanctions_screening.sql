/*
Query 02: Sanctions screening for clients and resolved UBOs.

WHAT IT CHECKS:
This query screens both the client legal entity and the resolved individual UBOs
against the synthetic sanctions watchlist. Individual screening uses name plus
date of birth where available, because DOB reduces false positives.

WHY IT MATTERS FOR AML:
Banks and financial institutions must identify customers or beneficial owners who
appear on sanctions lists. A sanctioned UBO can make a corporate relationship
prohibited or require immediate escalation, even if the client company itself is
not directly listed.

HOW TO READ THE SQL:
The first CTE resolves UBOs through ownership layers. The final result combines
entity-level matches and UBO-level matches using UNION ALL.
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
        MAX(effective_ownership_percent) AS max_effective_ownership_percent,
        MIN(ownership_depth) AS shortest_ownership_depth
    FROM ownership_chain
    WHERE owner_type = 'INDIVIDUAL'
    GROUP BY
        client_id,
        root_entity_id,
        client_name,
        owner_person_id
),
client_entity_matches AS (
    SELECT
        cc.client_id,
        client_entity.legal_name AS client_name,
        'CLIENT_ENTITY' AS screened_party_type,
        client_entity.entity_id AS screened_party_id,
        client_entity.legal_name AS screened_name,
        NULL AS date_of_birth,
        sw.sanctions_id,
        sw.program,
        sw.reason,
        sw.listed_date,
        CASE
            WHEN LOWER(client_entity.legal_name) = LOWER(sw.primary_name)
                THEN 'EXACT_ENTITY_NAME'
            ELSE 'ENTITY_ALIAS_NAME'
        END AS match_type,
        1.00 AS match_confidence
    FROM corporate_clients cc
    JOIN entities client_entity
        ON client_entity.entity_id = cc.entity_id
    JOIN sanctions_watchlist sw
        ON sw.subject_type = 'ENTITY'
       AND sw.active_flag = 1
       AND (
            LOWER(client_entity.legal_name) = LOWER(sw.primary_name)
            OR LOWER('|' || sw.aliases || '|') LIKE '%|' || LOWER(client_entity.legal_name) || '|%'
       )
),
ubo_matches AS (
    SELECT
        ru.client_id,
        ru.client_name,
        'RESOLVED_UBO' AS screened_party_type,
        i.person_id AS screened_party_id,
        i.full_name AS screened_name,
        i.date_of_birth,
        sw.sanctions_id,
        sw.program,
        sw.reason,
        sw.listed_date,
        CASE
            WHEN LOWER(i.full_name) = LOWER(sw.primary_name)
                 AND i.date_of_birth = sw.date_of_birth
                THEN 'EXACT_NAME_AND_DOB'
            WHEN LOWER(i.full_name) = LOWER(sw.primary_name)
                THEN 'EXACT_NAME_ONLY'
            ELSE 'ALIAS_NAME'
        END AS match_type,
        CASE
            WHEN LOWER(i.full_name) = LOWER(sw.primary_name)
                 AND i.date_of_birth = sw.date_of_birth
                THEN 1.00
            WHEN LOWER(i.full_name) = LOWER(sw.primary_name)
                THEN 0.85
            ELSE 0.70
        END AS match_confidence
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
)
SELECT *
FROM client_entity_matches
UNION ALL
SELECT *
FROM ubo_matches
ORDER BY
    client_id,
    match_confidence DESC,
    screened_party_type;
