# Phase 4 - Excel Investigation Workbook Build Spec

The Excel workbook is the analyst-facing layer. SQL does the heavy detection work; Excel turns the SQL outputs into a review queue, red-flag matrix, formulas, and dashboard summaries that are easy to inspect in an interview.

## Source Files

Power Query should import the files in:

```text
excel/power_query_outputs/
```

| CSV file | Excel table name | Purpose |
|---|---|---|
| `final_high_risk_alert_list.csv` | `tblFinalAlerts` | Analyst worklist for EDD/SAR review. |
| `composite_risk_score.csv` | `tblRiskScore` | One weighted AML risk score per client. |
| `ubo_network_traversal.csv` | `tblUBONetwork` | Direct and indirect UBO ownership paths. |
| `sanctions_screening.csv` | `tblSanctionsHits` | Sanctions hits for clients and UBOs. |
| `adverse_media_screening.csv` | `tblAdverseMedia` | Negative-news records for EDD review. |
| `kyc_completeness_integrity.csv` | `tblKYCFlags` | Missing, expired, rejected, pending, and suspected forged documents. |
| `transaction_anomaly_velocity.csv` | `tblTxnAnomalies` | Velocity spikes, structuring, and high-risk corridors. |

## Power Query Build Steps

1. Open Excel and create a blank workbook.
2. Go to `Data > Get Data > From File > From Folder`.
3. Select `excel/power_query_outputs/`.
4. Choose `Transform Data`.
5. Filter to one CSV at a time, or duplicate the folder query into the seven source queries listed above.
6. For each query:
   - Promote first row as headers.
   - Set data types: IDs and names as Text, scores/counts as Whole Number or Decimal Number, dates as Date.
   - Rename the query using the table names above.
   - Load each query to a worksheet table.
7. Set query refresh behavior:
   - `Refresh data when opening the file`.
   - `Refresh all` after rerunning SQL exports.

## Workbook Sheet Design

### 1. `Control`

Purpose: explain scope, refresh steps, and synthetic-data disclaimer.

Recommended fields:

| Cell | Label | Value |
|---|---|---|
| B3 | As-of date | `2026-06-30` |
| B4 | Dataset type | `100% synthetic` |
| B5 | SQL source | `data/corporate_edd_sanctions_audit.db` |
| B6 | Power Query folder | `excel/power_query_outputs/` |

### 2. `Dashboard`

Purpose: executive-style summary for the investigation.

Recommended summary cards:

| Metric | Formula idea |
|---|---|
| Total clients | `=COUNTA(tblRiskScore[client_id])` |
| High-risk clients | `=COUNTIF(tblRiskScore[calculated_risk_tier],"HIGH")` |
| Sanctions alerts | `=COUNTIF(tblRiskScore[sanctions_match_count],">0")` |
| PEP exposure alerts | `=COUNTIF(tblRiskScore[pep_match_count],">0")` |
| KYC failure alerts | `=COUNTIF(tblRiskScore[forged_doc_count],">0")+COUNTIF(tblRiskScore[missing_doc_count],">0")` |
| Transaction anomaly clients | `=COUNTIF(tblRiskScore[structuring_months],">0")+COUNTIF(tblRiskScore[transaction_velocity_spike_months],">0")` |

Recommended charts:

- Bar chart: high-risk clients by jurisdiction.
- Column chart: alert count by risk category.
- Donut chart: Low/Medium/High calculated risk tiers.

### 3. `Red Flag Matrix`

Purpose: the analyst's triage table.

Base source: `tblFinalAlerts`.

Recommended columns:

| Column | Formula or source |
|---|---|
| Client ID | From `tblFinalAlerts[client_id]` |
| Client Name | From `tblFinalAlerts[client_name]` |
| Risk Score | From `tblFinalAlerts[composite_risk_score]` |
| Risk Tier | From `tblFinalAlerts[calculated_risk_tier]` |
| Sanctions | `=--([@sanctions_match_count]>0)` |
| PEP | `=--([@pep_match_count]>0)` |
| Adverse Media | `=--([@adverse_media_count]>0)` |
| KYC Gap | `=--(OR([@missing_doc_count]>0,[@forged_doc_count]>0,[@expired_doc_count]>0))` |
| UBO Complexity | `=--(OR([@circular_ownership_flag]=1,[@max_ownership_depth]>=3,[@nominee_control_count]>0))` |
| Transaction Monitoring | `=--(OR([@structuring_months]>0,[@transaction_velocity_spike_months]>0,[@high_risk_corridor_months]>0))` |
| Review Status | Data validation list: `Not Started, In Review, Escalated, Closed` |
| Analyst Notes | Free text |

Conditional formatting:

- Risk Score >= 100: dark red fill, white bold font.
- Risk Score 70-99: light red fill.
- Any red-flag indicator equal to 1: red fill.
- Mandatory escalation flag equal to 1: orange fill.
- Review Status = `Escalated`: purple fill.

### 4. `Formula Checks`

Purpose: visibly demonstrate Excel lookup skills.

Use formulas against the Power Query tables:

```excel
=XLOOKUP(A2,tblRiskScore[client_id],tblRiskScore[composite_risk_score],"Not found")
=XLOOKUP(A2,tblRiskScore[client_id],tblRiskScore[calculated_risk_tier],"Not found")
=COUNTIF(tblSanctionsHits[client_id],A2)
=COUNTIF(tblAdverseMedia[client_id],A2)
=COUNTIF(tblKYCFlags[client_id],A2)
=VLOOKUP(A2,tblFinalAlerts[[client_id]:[recommended_next_step]],MATCH("recommended_next_step",tblFinalAlerts[#Headers],0),FALSE)
```

How to explain it: XLOOKUP retrieves the risk score and tier from the SQL risk table; COUNTIF counts supporting evidence records; VLOOKUP shows the older lookup method still used in many Excel-heavy analyst teams.

### 5. `Pivot - Jurisdiction Risk`

Purpose: summarize high-risk clients by jurisdiction and risk tier.

Pivot source: `tblRiskScore`.

Rows:

- `jurisdiction_name`
- `client_jurisdiction_risk`

Values:

- Count of `client_id`
- Average of `composite_risk_score`
- Sum of `sanctions_match_count`
- Sum of `pep_match_count`

Filters:

- `calculated_risk_tier`
- `customer_segment`

### 6. `Pivot - Red Flags`

Purpose: summarize which red flags drive the alert population.

Pivot source: `tblFinalAlerts`.

Rows:

- `calculated_risk_tier`
- `jurisdiction_name`

Values:

- Count of `client_id`
- Sum of `sanctions_match_count`
- Sum of `pep_match_count`
- Sum of `missing_doc_count`
- Sum of `forged_doc_count`
- Sum of `structuring_months`
- Sum of `circular_ownership_flag`

### 7. Raw SQL Output Sheets

Purpose: keep the workbook auditable.

Recommended sheets:

- `Risk Score`
- `Final Alerts`
- `UBO Network`
- `Sanctions Hits`
- `Adverse Media`
- `KYC Flags`
- `Txn Anomalies`

Do not hide these sheets in the portfolio version. Interviewers should be able to trace dashboard numbers back to the SQL outputs.

## Refresh Workflow

1. Run `scripts/generate_synthetic_data.py` only if rebuilding the synthetic dataset.
2. Run the SQL query suite and export refreshed CSVs into `excel/power_query_outputs/`.
3. Open Excel.
4. Select `Data > Refresh All`.
5. Review the `Dashboard`, `Red Flag Matrix`, and pivot sheets.

## Interview Note

I used SQL for detection and Excel for investigation review. Power Query imports the SQL outputs, lookup formulas cross-reference evidence, conditional formatting highlights red flags, and pivot tables summarize risk by jurisdiction and red-flag type.
