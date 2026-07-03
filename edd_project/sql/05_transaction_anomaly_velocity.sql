/*
Query 05: Transaction anomaly and velocity detection.

WHAT IT CHECKS:
This query groups transactions by client and month, then uses window functions
to compare each month with the client's recent history. It flags sudden volume
or value spikes, repeated payments just below 10,000 USD, and frequent payments
to high-risk jurisdictions.

WHY IT MATTERS FOR AML:
Transaction monitoring looks for behavior that does not fit the customer's
expected profile. A sudden velocity spike can indicate layering, while repeated
payments just below a review threshold can indicate structuring or smurfing.

HOW TO READ THE SQL:
The monthly_activity CTE creates one row per client-month. The activity_with_windows
CTE uses LAG and AVG window functions to compare the current month against prior
months for the same client.
*/

WITH monthly_activity AS (
    SELECT
        cc.client_id,
        client_entity.legal_name AS client_name,
        cc.expected_monthly_volume_usd,
        cc.expected_monthly_txn_count,
        SUBSTR(t.transaction_date, 1, 7) AS txn_month,
        COUNT(*) AS txn_count,
        ROUND(SUM(t.amount_usd), 2) AS total_amount_usd,
        ROUND(AVG(t.amount_usd), 2) AS avg_amount_usd,
        SUM(
            CASE
                WHEN t.amount_usd >= 9000
                     AND t.amount_usd < 10000 THEN 1
                ELSE 0
            END
        ) AS structuring_count,
        SUM(
            CASE
                WHEN j.fatf_risk_tier = 'HIGH' THEN 1
                ELSE 0
            END
        ) AS high_risk_counterparty_count,
        SUM(
            CASE
                WHEN t.channel = 'Cash Deposit' THEN 1
                ELSE 0
            END
        ) AS cash_deposit_count,
        SUM(
            CASE
                WHEN t.channel = 'Wire' THEN 1
                ELSE 0
            END
        ) AS wire_count
    FROM corporate_clients cc
    JOIN entities client_entity
        ON client_entity.entity_id = cc.entity_id
    JOIN transactions t
        ON t.client_id = cc.client_id
    JOIN jurisdictions j
        ON j.jurisdiction_code = t.counterparty_jurisdiction_code
    GROUP BY
        cc.client_id,
        client_entity.legal_name,
        cc.expected_monthly_volume_usd,
        cc.expected_monthly_txn_count,
        SUBSTR(t.transaction_date, 1, 7)
),
activity_with_windows AS (
    SELECT
        ma.*,
        LAG(txn_count) OVER (
            PARTITION BY client_id
            ORDER BY txn_month
        ) AS prior_month_txn_count,
        LAG(total_amount_usd) OVER (
            PARTITION BY client_id
            ORDER BY txn_month
        ) AS prior_month_total_amount_usd,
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
flagged_activity AS (
    SELECT
        *,
        CASE
            WHEN avg_txn_count_prior_3m IS NOT NULL
                 AND txn_count >= avg_txn_count_prior_3m * 2.5
                 AND txn_count >= expected_monthly_txn_count * 2
                 AND txn_count >= 10
                THEN 1
            ELSE 0
        END AS transaction_velocity_spike_flag,
        CASE
            WHEN avg_amount_prior_3m IS NOT NULL
                 AND total_amount_usd >= avg_amount_prior_3m * 2.5
                 AND total_amount_usd >= expected_monthly_volume_usd * 2
                THEN 1
            ELSE 0
        END AS value_spike_flag,
        CASE
            WHEN structuring_count >= 5 THEN 1
            ELSE 0
        END AS structuring_flag,
        CASE
            WHEN high_risk_counterparty_count >= 6 THEN 1
            ELSE 0
        END AS high_risk_corridor_flag
    FROM activity_with_windows
)
SELECT
    client_id,
    client_name,
    txn_month,
    txn_count,
    expected_monthly_txn_count,
    prior_month_txn_count,
    ROUND(avg_txn_count_prior_3m, 2) AS avg_txn_count_prior_3m,
    total_amount_usd,
    expected_monthly_volume_usd,
    prior_month_total_amount_usd,
    ROUND(avg_amount_prior_3m, 2) AS avg_amount_prior_3m,
    ROUND(txn_count * 1.0 / NULLIF(avg_txn_count_prior_3m, 0), 2)
        AS txn_count_vs_prior_3m_ratio,
    ROUND(total_amount_usd / NULLIF(avg_amount_prior_3m, 0), 2)
        AS amount_vs_prior_3m_ratio,
    structuring_count,
    high_risk_counterparty_count,
    cash_deposit_count,
    wire_count,
    transaction_velocity_spike_flag,
    value_spike_flag,
    structuring_flag,
    high_risk_corridor_flag,
    TRIM(
        CASE
            WHEN transaction_velocity_spike_flag = 1 THEN 'transaction velocity spike; '
            ELSE ''
        END ||
        CASE
            WHEN value_spike_flag = 1 THEN 'value spike; '
            ELSE ''
        END ||
        CASE
            WHEN structuring_flag = 1 THEN 'possible structuring/smurfing; '
            ELSE ''
        END ||
        CASE
            WHEN high_risk_corridor_flag = 1 THEN 'high-risk counterparty corridor; '
            ELSE ''
        END
    ) AS anomaly_reason
FROM flagged_activity
WHERE transaction_velocity_spike_flag = 1
   OR value_spike_flag = 1
   OR structuring_flag = 1
   OR high_risk_corridor_flag = 1
ORDER BY
    txn_month DESC,
    structuring_flag DESC,
    transaction_velocity_spike_flag DESC,
    client_id;
