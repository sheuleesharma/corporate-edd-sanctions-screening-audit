"""
Generate the synthetic Corporate EDD & Sanctions Screening Audit dataset.

This script is infrastructure only. It creates reproducible CSV files and a
portable SQLite database for AML/KYC analysis. All records are synthetic.
"""

from __future__ import annotations

import csv
import math
import random
import sqlite3
from datetime import date, timedelta
from pathlib import Path


SEED = 20260701
AS_OF_DATE = date(2026, 6, 30)
NORMAL_CLIENT_COUNT = 494

PROJECT_ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = PROJECT_ROOT / "data"
DB_PATH = DATA_DIR / "corporate_edd_sanctions_audit.db"

RNG = random.Random(SEED)


SCHEMA = {
    "jurisdictions": [
        ("jurisdiction_code", "TEXT"),
        ("jurisdiction_name", "TEXT"),
        ("region", "TEXT"),
        ("fatf_risk_tier", "TEXT"),
        ("secrecy_score", "INTEGER"),
        ("tax_haven_flag", "INTEGER"),
        ("sanctions_exposure_flag", "INTEGER"),
        ("notes", "TEXT"),
    ],
    "entities": [
        ("entity_id", "TEXT"),
        ("legal_name", "TEXT"),
        ("registration_number", "TEXT"),
        ("jurisdiction_code", "TEXT"),
        ("legal_entity_type", "TEXT"),
        ("entity_role", "TEXT"),
        ("incorporation_date", "TEXT"),
        ("industry", "TEXT"),
        ("employee_count", "INTEGER"),
        ("annual_revenue_usd", "REAL"),
        ("business_description", "TEXT"),
        ("active_flag", "INTEGER"),
    ],
    "corporate_clients": [
        ("client_id", "TEXT"),
        ("entity_id", "TEXT"),
        ("onboarding_date", "TEXT"),
        ("customer_segment", "TEXT"),
        ("expected_monthly_volume_usd", "REAL"),
        ("expected_monthly_txn_count", "INTEGER"),
        ("stated_source_of_funds", "TEXT"),
        ("onboarding_channel", "TEXT"),
        ("initial_risk_rating", "TEXT"),
        ("current_status", "TEXT"),
    ],
    "individuals": [
        ("person_id", "TEXT"),
        ("full_name", "TEXT"),
        ("date_of_birth", "TEXT"),
        ("nationality_code", "TEXT"),
        ("residence_code", "TEXT"),
        ("occupation", "TEXT"),
        ("id_document_ref", "TEXT"),
        ("deceased_flag", "INTEGER"),
    ],
    "ownership_registry": [
        ("ownership_id", "TEXT"),
        ("owned_entity_id", "TEXT"),
        ("owner_type", "TEXT"),
        ("owner_entity_id", "TEXT"),
        ("owner_person_id", "TEXT"),
        ("ownership_percent", "REAL"),
        ("control_type", "TEXT"),
        ("effective_from", "TEXT"),
        ("effective_to", "TEXT"),
        ("source_document", "TEXT"),
    ],
    "kyc_requirements": [
        ("requirement_id", "TEXT"),
        ("legal_entity_type", "TEXT"),
        ("document_type", "TEXT"),
        ("mandatory_flag", "INTEGER"),
        ("refresh_months", "INTEGER"),
    ],
    "kyc_documents": [
        ("document_id", "TEXT"),
        ("client_id", "TEXT"),
        ("document_type", "TEXT"),
        ("document_number", "TEXT"),
        ("issue_date", "TEXT"),
        ("expiry_date", "TEXT"),
        ("verification_status", "TEXT"),
        ("authenticity_score", "REAL"),
        ("red_flag_notes", "TEXT"),
    ],
    "transactions": [
        ("transaction_id", "TEXT"),
        ("client_id", "TEXT"),
        ("transaction_date", "TEXT"),
        ("direction", "TEXT"),
        ("amount_usd", "REAL"),
        ("currency", "TEXT"),
        ("counterparty_name", "TEXT"),
        ("counterparty_jurisdiction_code", "TEXT"),
        ("channel", "TEXT"),
        ("purpose_code", "TEXT"),
        ("transaction_reference", "TEXT"),
    ],
    "sanctions_watchlist": [
        ("sanctions_id", "TEXT"),
        ("subject_type", "TEXT"),
        ("primary_name", "TEXT"),
        ("aliases", "TEXT"),
        ("date_of_birth", "TEXT"),
        ("jurisdiction_code", "TEXT"),
        ("program", "TEXT"),
        ("reason", "TEXT"),
        ("listed_date", "TEXT"),
        ("active_flag", "INTEGER"),
    ],
    "pep_registry": [
        ("pep_id", "TEXT"),
        ("person_id", "TEXT"),
        ("full_name", "TEXT"),
        ("jurisdiction_code", "TEXT"),
        ("pep_type", "TEXT"),
        ("role_title", "TEXT"),
        ("institution", "TEXT"),
        ("start_date", "TEXT"),
        ("end_date", "TEXT"),
        ("risk_level", "TEXT"),
    ],
    "adverse_media": [
        ("media_id", "TEXT"),
        ("subject_type", "TEXT"),
        ("subject_name", "TEXT"),
        ("linked_entity_id", "TEXT"),
        ("linked_person_id", "TEXT"),
        ("risk_category", "TEXT"),
        ("publication_date", "TEXT"),
        ("source_name", "TEXT"),
        ("headline", "TEXT"),
        ("summary", "TEXT"),
        ("credibility_score", "REAL"),
    ],
    "ground_truth_cases": [
        ("case_id", "TEXT"),
        ("typology", "TEXT"),
        ("primary_client_id", "TEXT"),
        ("related_entity_ids", "TEXT"),
        ("related_person_ids", "TEXT"),
        ("expected_red_flags", "TEXT"),
        ("detection_queries", "TEXT"),
        ("explanation", "TEXT"),
    ],
}


rows = {table: [] for table in SCHEMA}
counters: dict[str, int] = {}


def next_id(prefix: str) -> str:
    counters[prefix] = counters.get(prefix, 0) + 1
    return f"{prefix}-{counters[prefix]:05d}"


def iso(day: date) -> str:
    return day.isoformat()


def random_date(start: date, end: date) -> date:
    return start + timedelta(days=RNG.randint(0, (end - start).days))


def weighted_choice(weighted_values):
    total = sum(weight for _, weight in weighted_values)
    pick = RNG.uniform(0, total)
    upto = 0
    for value, weight in weighted_values:
        upto += weight
        if pick <= upto:
            return value
    return weighted_values[-1][0]


def split_percent(parts: int) -> list[float]:
    weights = [RNG.uniform(0.4, 1.8) for _ in range(parts)]
    total = sum(weights)
    shares = [round((weight / total) * 100, 2) for weight in weights]
    shares[-1] = round(100 - sum(shares[:-1]), 2)
    return shares


def jurisdiction_pool(risk_tier: str | None = None) -> list[dict]:
    pool = rows["jurisdictions"]
    if risk_tier:
        pool = [row for row in pool if row["fatf_risk_tier"] == risk_tier]
    return pool


def choose_jurisdiction(risk_tier: str | None = None) -> str:
    return RNG.choice(jurisdiction_pool(risk_tier))["jurisdiction_code"]


def choose_counterparty_jurisdiction() -> str:
    risk = weighted_choice([("LOW", 72), ("MEDIUM", 22), ("HIGH", 6)])
    return choose_jurisdiction(risk)


def random_company_name() -> str:
    roots = [
        "Apex", "Arden", "Beacon", "Bluegate", "Cedar", "Crescent", "Dorian",
        "Eastmark", "Futura", "Harbor", "Ironvale", "Juniper", "Keystone",
        "Lumen", "Meridian", "Northstar", "Orchid", "Pinnacle", "Quartz",
        "Riverton", "Summit", "Talon", "Unity", "Vector", "Westbridge",
    ]
    activities = [
        "Advisory", "Capital", "Commodities", "Consulting", "Distribution",
        "Exports", "Holdings", "Industrial", "Logistics", "Minerals",
        "Services", "Solutions", "Supply", "Technologies", "Trading",
        "Ventures",
    ]
    suffixes = ["Ltd", "LLC", "Pvt Ltd", "Group", "Partners", "S.A."]
    return f"{RNG.choice(roots)} {RNG.choice(activities)} {RNG.choice(suffixes)}"


def random_person_name() -> str:
    first = [
        "Ari", "Bela", "Cato", "Dara", "Elian", "Fara", "Galen", "Hema",
        "Ira", "Jovan", "Kira", "Lena", "Mira", "Nolan", "Oren", "Pia",
        "Ravi", "Sena", "Tara", "Vik", "Yana", "Zubin",
    ]
    last = [
        "Alden", "Basu", "Calder", "Darrow", "Elwood", "Fenn", "Ghosh",
        "Hale", "Ivers", "Jain", "Kade", "Lior", "Malik", "Nair",
        "Orlov", "Patel", "Quill", "Rao", "Sen", "Vale", "West", "Yorin",
    ]
    return f"{RNG.choice(first)} {RNG.choice(last)}"


def add_jurisdictions() -> None:
    data = [
        ("JUR-001", "Asteria", "Northern Markets", "LOW", 2, 0, 0, "Transparent company registry and strong AML supervision."),
        ("JUR-002", "Borealis Union", "Northern Markets", "LOW", 2, 0, 0, "Stable banking sector and reliable beneficial ownership records."),
        ("JUR-003", "Caledon", "Western Markets", "LOW", 3, 0, 0, "Low corruption exposure and cooperative regulator."),
        ("JUR-004", "Deltora", "Western Markets", "LOW", 3, 0, 0, "Moderate trade volume with good registry access."),
        ("JUR-005", "Eastridge", "Eastern Markets", "LOW", 3, 0, 0, "Low sanctions exposure and strong customer due diligence rules."),
        ("JUR-006", "Finovia", "Northern Markets", "LOW", 2, 0, 0, "Mature financial sector and low secrecy risk."),
        ("JUR-007", "Garunda", "Southern Markets", "MEDIUM", 5, 0, 0, "Growing offshore services sector with some transparency gaps."),
        ("JUR-008", "Helios Republic", "Southern Markets", "MEDIUM", 5, 0, 0, "Higher corruption perception and uneven law enforcement."),
        ("JUR-009", "Ionia", "Eastern Markets", "MEDIUM", 4, 0, 0, "Regional trade hub with moderate AML controls."),
        ("JUR-010", "Jandor", "Western Markets", "MEDIUM", 5, 0, 0, "Company records are available but ownership updates can lag."),
        ("JUR-011", "Kestrel Isles", "Offshore Centers", "HIGH", 9, 1, 1, "Secrecy features and elevated sanctions-evasion typology risk."),
        ("JUR-012", "Lydora", "Eastern Markets", "MEDIUM", 4, 0, 0, "Fast-growing payment sector with moderate monitoring risk."),
        ("JUR-013", "Montara", "Southern Markets", "LOW", 3, 0, 0, "Transparent commercial registry and low predicate-crime exposure."),
        ("JUR-014", "Novara", "Western Markets", "MEDIUM", 5, 0, 0, "Complex company structures are common in cross-border trade."),
        ("JUR-015", "Ormond", "Northern Markets", "LOW", 2, 0, 0, "Low secrecy and robust supervision."),
        ("JUR-016", "Port Azure", "Offshore Centers", "HIGH", 8, 1, 0, "Offshore incorporation center with nominee-director services."),
        ("JUR-017", "Quisara", "Eastern Markets", "MEDIUM", 6, 0, 1, "High cash usage and exposure to regional sanctions corridors."),
        ("JUR-018", "Rivermark", "Western Markets", "LOW", 3, 0, 0, "Reliable tax and company record infrastructure."),
        ("JUR-019", "Solandra", "Southern Markets", "MEDIUM", 5, 0, 0, "Moderate risk due to trade-based money laundering exposure."),
        ("JUR-020", "Tarnovia", "Eastern Markets", "HIGH", 7, 0, 1, "Elevated sanctions exposure and weak ownership transparency."),
        ("JUR-021", "Umbra Cay", "Offshore Centers", "HIGH", 10, 1, 1, "High secrecy, nominee ownership, and shell-company typologies."),
        ("JUR-022", "Vespera Freeport", "Offshore Centers", "HIGH", 9, 1, 1, "Free-trade zone with elevated layering and sanctions-evasion risk."),
        ("JUR-023", "Westhaven", "Western Markets", "LOW", 2, 0, 0, "Low-risk jurisdiction with reliable records."),
        ("JUR-024", "Zephyria", "Southern Markets", "MEDIUM", 4, 0, 0, "Medium-risk trade corridor with improving AML controls."),
    ]
    for item in data:
        rows["jurisdictions"].append(
            dict(zip([col for col, _ in SCHEMA["jurisdictions"]], item))
        )


def add_entity(
    legal_name: str,
    jurisdiction_code: str,
    legal_entity_type: str,
    entity_role: str,
    incorporation_date: date | None = None,
    industry: str | None = None,
    employee_count: int | None = None,
    annual_revenue_usd: float | None = None,
    business_description: str | None = None,
    entity_id: str | None = None,
) -> dict:
    entity_id = entity_id or next_id("ENT")
    incorporation_date = incorporation_date or random_date(date(1998, 1, 1), date(2025, 12, 31))
    industry = industry or RNG.choice(INDUSTRIES)
    employee_count = employee_count if employee_count is not None else RNG.randint(3, 550)
    annual_revenue_usd = annual_revenue_usd if annual_revenue_usd is not None else round(RNG.uniform(250_000, 12_000_000), 2)
    business_description = business_description or f"Synthetic {industry.lower()} business activity."
    row = {
        "entity_id": entity_id,
        "legal_name": legal_name,
        "registration_number": f"REG-{jurisdiction_code[-3:]}-{RNG.randint(100000, 999999)}",
        "jurisdiction_code": jurisdiction_code,
        "legal_entity_type": legal_entity_type,
        "entity_role": entity_role,
        "incorporation_date": iso(incorporation_date),
        "industry": industry,
        "employee_count": employee_count,
        "annual_revenue_usd": round(annual_revenue_usd, 2),
        "business_description": business_description,
        "active_flag": 1,
    }
    rows["entities"].append(row)
    return row


def add_client(
    entity: dict,
    client_id: str | None = None,
    segment: str | None = None,
    expected_volume: float | None = None,
    expected_count: int | None = None,
    risk_rating: str | None = None,
    status: str = "ACTIVE",
) -> dict:
    segment = segment or weighted_choice([("SME", 58), ("Corporate", 24), ("Trade Finance", 12), ("Private Investment Vehicle", 6)])
    expected_count = expected_count or {
        "SME": RNG.randint(4, 14),
        "Corporate": RNG.randint(12, 35),
        "Trade Finance": RNG.randint(8, 28),
        "Private Investment Vehicle": RNG.randint(3, 12),
    }[segment]
    expected_volume = expected_volume or round(entity["annual_revenue_usd"] * RNG.uniform(0.03, 0.18) / 12, 2)
    risk_rating = risk_rating or weighted_choice([("LOW", 64), ("MEDIUM", 29), ("HIGH", 7)])
    row = {
        "client_id": client_id or next_id("CL"),
        "entity_id": entity["entity_id"],
        "onboarding_date": iso(random_date(date(2022, 1, 1), date(2026, 3, 31))),
        "customer_segment": segment,
        "expected_monthly_volume_usd": round(expected_volume, 2),
        "expected_monthly_txn_count": expected_count,
        "stated_source_of_funds": RNG.choice(SOURCE_OF_FUNDS),
        "onboarding_channel": weighted_choice([("Relationship Manager", 45), ("Branch", 24), ("Remote Onboarding", 22), ("Introducer", 9)]),
        "initial_risk_rating": risk_rating,
        "current_status": status,
    }
    rows["corporate_clients"].append(row)
    return row


def add_individual(
    full_name: str | None = None,
    person_id: str | None = None,
    dob: date | None = None,
    nationality_code: str | None = None,
    residence_code: str | None = None,
    occupation: str | None = None,
) -> dict:
    person_id = person_id or next_id("PER")
    nationality_code = nationality_code or choose_jurisdiction(weighted_choice([("LOW", 58), ("MEDIUM", 34), ("HIGH", 8)]))
    residence_code = residence_code or choose_jurisdiction(weighted_choice([("LOW", 62), ("MEDIUM", 30), ("HIGH", 8)]))
    row = {
        "person_id": person_id,
        "full_name": full_name or random_person_name(),
        "date_of_birth": iso(dob or random_date(date(1955, 1, 1), date(1997, 12, 31))),
        "nationality_code": nationality_code,
        "residence_code": residence_code,
        "occupation": occupation or RNG.choice(OCCUPATIONS),
        "id_document_ref": f"ID-{RNG.randint(10000000, 99999999)}",
        "deceased_flag": 0,
    }
    rows["individuals"].append(row)
    return row


def add_ownership(
    owned_entity_id: str,
    owner_type: str,
    ownership_percent: float,
    owner_entity_id: str = "",
    owner_person_id: str = "",
    control_type: str = "SHAREHOLDER",
    source_document: str = "Beneficial ownership declaration",
    ownership_id: str | None = None,
) -> dict:
    row = {
        "ownership_id": ownership_id or next_id("OWN"),
        "owned_entity_id": owned_entity_id,
        "owner_type": owner_type,
        "owner_entity_id": owner_entity_id,
        "owner_person_id": owner_person_id,
        "ownership_percent": round(ownership_percent, 2),
        "control_type": control_type,
        "effective_from": iso(random_date(date(2020, 1, 1), date(2025, 12, 31))),
        "effective_to": "",
        "source_document": source_document,
    }
    rows["ownership_registry"].append(row)
    return row


def add_kyc_requirements() -> None:
    base_docs = [
        ("Certificate of Incorporation", 1, 120),
        ("Beneficial Ownership Declaration", 1, 12),
        ("Registered Address Proof", 1, 24),
        ("Tax Registration Certificate", 1, 60),
        ("Board Resolution and Signatory Mandate", 1, 36),
        ("Source of Funds Narrative", 1, 12),
    ]
    legal_types = ["Private Ltd", "LLC", "LLP", "Partnership", "Trust", "Holding Company"]
    for legal_type in legal_types:
        for doc_type, mandatory, refresh_months in base_docs:
            rows["kyc_requirements"].append(
                {
                    "requirement_id": next_id("REQ"),
                    "legal_entity_type": legal_type,
                    "document_type": doc_type,
                    "mandatory_flag": mandatory,
                    "refresh_months": refresh_months,
                }
            )
        if legal_type == "Trust":
            rows["kyc_requirements"].append(
                {
                    "requirement_id": next_id("REQ"),
                    "legal_entity_type": legal_type,
                    "document_type": "Trust Deed",
                    "mandatory_flag": 1,
                    "refresh_months": 60,
                }
            )


def requirements_for(legal_type: str) -> list[dict]:
    return [row for row in rows["kyc_requirements"] if row["legal_entity_type"] == legal_type]


def add_kyc_documents(
    client: dict,
    legal_type: str,
    missing_docs: set[str] | None = None,
    forged_docs: set[str] | None = None,
    expired_docs: set[str] | None = None,
) -> None:
    missing_docs = missing_docs or set()
    forged_docs = forged_docs or set()
    expired_docs = expired_docs or set()
    for requirement in requirements_for(legal_type):
        doc_type = requirement["document_type"]
        if doc_type in missing_docs or (RNG.random() < 0.025 and requirement["mandatory_flag"]):
            continue

        issue_date = random_date(date(2020, 1, 1), date(2026, 5, 31))
        expiry_date = issue_date + timedelta(days=30 * int(requirement["refresh_months"]))
        if doc_type in expired_docs:
            expiry_date = random_date(date(2023, 1, 1), date(2026, 1, 31))

        if doc_type in forged_docs:
            status = "SUSPECTED_FORGED"
            authenticity = round(RNG.uniform(0.18, 0.34), 2)
            notes = "Document-security features inconsistent with registry extract."
        elif expiry_date < AS_OF_DATE:
            status = "EXPIRED"
            authenticity = round(RNG.uniform(0.75, 0.95), 2)
            notes = "Document requires refresh."
        else:
            status = weighted_choice([("VERIFIED", 88), ("PENDING", 7), ("REJECTED", 2), ("SUSPECTED_FORGED", 3)])
            authenticity = round(RNG.uniform(0.78, 0.99), 2)
            notes = "" if status == "VERIFIED" else "Requires analyst review."
            if status == "SUSPECTED_FORGED":
                authenticity = round(RNG.uniform(0.25, 0.52), 2)
                notes = "Potential mismatch between document number and registry format."

        rows["kyc_documents"].append(
            {
                "document_id": next_id("DOC"),
                "client_id": client["client_id"],
                "document_type": doc_type,
                "document_number": f"DOC-{RNG.randint(100000, 999999)}",
                "issue_date": iso(issue_date),
                "expiry_date": iso(expiry_date),
                "verification_status": status,
                "authenticity_score": authenticity,
                "red_flag_notes": notes,
            }
        )


def add_transactions(client: dict, months: list[date] | None = None) -> None:
    months = months or [date(2026, month, 1) for month in range(1, 7)]
    expected_count = max(1, int(client["expected_monthly_txn_count"]))
    expected_volume = max(1_000, float(client["expected_monthly_volume_usd"]))
    avg_amount = max(150, expected_volume / expected_count)
    for month_start in months:
        count = max(1, int(RNG.gauss(expected_count, max(1, expected_count * 0.28))))
        for _ in range(count):
            amount = RNG.lognormvariate(math.log(avg_amount), 0.75)
            amount = min(max(amount, 75), 1_800_000)
            txn_date = month_start + timedelta(days=RNG.randint(0, 27))
            add_transaction(
                client["client_id"],
                txn_date,
                amount,
                counterparty_jurisdiction=choose_counterparty_jurisdiction(),
            )


def add_transaction(
    client_id: str,
    txn_date: date,
    amount_usd: float,
    counterparty_jurisdiction: str,
    direction: str | None = None,
    channel: str | None = None,
    purpose_code: str | None = None,
    counterparty_name: str | None = None,
) -> None:
    channel = channel or weighted_choice([("Wire", 54), ("ACH", 18), ("Trade Payment", 14), ("Cash Deposit", 7), ("Crypto Exchange", 3), ("Cheque", 4)])
    purpose_code = purpose_code or weighted_choice([("Invoice Payment", 38), ("Consulting Fee", 13), ("Import/Export", 18), ("Loan Repayment", 8), ("Capital Injection", 6), ("Service Fee", 12), ("Other", 5)])
    rows["transactions"].append(
        {
            "transaction_id": next_id("TXN"),
            "client_id": client_id,
            "transaction_date": iso(txn_date),
            "direction": direction or weighted_choice([("INBOUND", 48), ("OUTBOUND", 52)]),
            "amount_usd": round(amount_usd, 2),
            "currency": weighted_choice([("USD", 72), ("EUR", 9), ("GBP", 7), ("SGD", 5), ("AED", 4), ("INR", 3)]),
            "counterparty_name": counterparty_name or random_company_name(),
            "counterparty_jurisdiction_code": counterparty_jurisdiction,
            "channel": channel,
            "purpose_code": purpose_code,
            "transaction_reference": f"PAY-{RNG.randint(1000000, 9999999)}",
        }
    )


def add_normal_ownership(entity: dict) -> None:
    structure = weighted_choice([("DIRECT", 66), ("HOLDING", 25), ("LAYERED", 9)])
    if structure == "DIRECT":
        owners = [add_individual() for _ in range(RNG.randint(1, 4))]
        for owner, percent in zip(owners, split_percent(len(owners))):
            add_ownership(entity["entity_id"], "INDIVIDUAL", percent, owner_person_id=owner["person_id"])
        return

    holding = add_entity(
        random_company_name(),
        choose_jurisdiction(weighted_choice([("LOW", 45), ("MEDIUM", 38), ("HIGH", 17)])),
        "Holding Company",
        "HOLDING_COMPANY",
        employee_count=RNG.randint(1, 35),
        annual_revenue_usd=round(entity["annual_revenue_usd"] * RNG.uniform(0.6, 2.2), 2),
        business_description="Synthetic holding-company ownership vehicle.",
    )
    holding_percent = RNG.uniform(55, 100)
    add_ownership(entity["entity_id"], "ENTITY", holding_percent, owner_entity_id=holding["entity_id"], control_type="VOTING_RIGHTS")
    if holding_percent < 100:
        direct_owner = add_individual()
        add_ownership(entity["entity_id"], "INDIVIDUAL", 100 - holding_percent, owner_person_id=direct_owner["person_id"])

    if structure == "LAYERED":
        parent = add_entity(
            random_company_name(),
            choose_jurisdiction(weighted_choice([("LOW", 35), ("MEDIUM", 40), ("HIGH", 25)])),
            "Holding Company",
            "HOLDING_COMPANY",
            employee_count=RNG.randint(1, 18),
            annual_revenue_usd=round(entity["annual_revenue_usd"] * RNG.uniform(0.8, 3.0), 2),
            business_description="Synthetic parent holding vehicle.",
        )
        add_ownership(holding["entity_id"], "ENTITY", RNG.uniform(60, 100), owner_entity_id=parent["entity_id"], control_type="VOTING_RIGHTS")
        holding = parent

    owners = [add_individual() for _ in range(RNG.randint(1, 3))]
    for owner, percent in zip(owners, split_percent(len(owners))):
        add_ownership(holding["entity_id"], "INDIVIDUAL", percent, owner_person_id=owner["person_id"])


def add_normal_clients() -> None:
    for _ in range(NORMAL_CLIENT_COUNT):
        risk = weighted_choice([("LOW", 74), ("MEDIUM", 21), ("HIGH", 5)])
        segment = weighted_choice([("SME", 58), ("Corporate", 24), ("Trade Finance", 12), ("Private Investment Vehicle", 6)])
        legal_type = weighted_choice([("Private Ltd", 44), ("LLC", 26), ("LLP", 13), ("Partnership", 10), ("Trust", 7)])
        revenue = {
            "SME": RNG.uniform(300_000, 6_000_000),
            "Corporate": RNG.uniform(6_000_000, 120_000_000),
            "Trade Finance": RNG.uniform(2_000_000, 55_000_000),
            "Private Investment Vehicle": RNG.uniform(800_000, 30_000_000),
        }[segment]
        employees = {
            "SME": RNG.randint(3, 85),
            "Corporate": RNG.randint(80, 1400),
            "Trade Finance": RNG.randint(8, 260),
            "Private Investment Vehicle": RNG.randint(1, 45),
        }[segment]
        entity = add_entity(
            random_company_name(),
            choose_jurisdiction(risk),
            legal_type,
            "CLIENT",
            industry=RNG.choice(INDUSTRIES),
            employee_count=employees,
            annual_revenue_usd=revenue,
        )
        client = add_client(entity, segment=segment, risk_rating=risk)
        add_normal_ownership(entity)
        add_kyc_documents(client, legal_type)
        add_transactions(client)


def add_sanctions_decoys() -> None:
    programs = ["Synthetic SDN", "Synthetic Sectoral Measures", "Synthetic Corruption Program", "Synthetic Illicit Finance Program"]
    reasons = ["Sanctions evasion", "Corruption", "Illicit finance", "Arms trafficking support", "Money laundering network"]
    for _ in range(24):
        subject_type = weighted_choice([("INDIVIDUAL", 65), ("ENTITY", 35)])
        name = random_person_name() if subject_type == "INDIVIDUAL" else random_company_name()
        rows["sanctions_watchlist"].append(
            {
                "sanctions_id": next_id("SAN"),
                "subject_type": subject_type,
                "primary_name": name,
                "aliases": f"{name} Alias",
                "date_of_birth": iso(random_date(date(1958, 1, 1), date(1990, 12, 31))) if subject_type == "INDIVIDUAL" else "",
                "jurisdiction_code": choose_jurisdiction(weighted_choice([("MEDIUM", 35), ("HIGH", 65)])),
                "program": RNG.choice(programs),
                "reason": RNG.choice(reasons),
                "listed_date": iso(random_date(date(2019, 1, 1), date(2026, 1, 31))),
                "active_flag": 1,
            }
        )


def add_pep_decoys() -> None:
    roles = ["Deputy Minister", "State Procurement Director", "Port Authority Chair", "Central Bank Advisor", "Energy Commission Member"]
    for _ in range(22):
        name = random_person_name()
        start = random_date(date(2012, 1, 1), date(2024, 1, 1))
        rows["pep_registry"].append(
            {
                "pep_id": next_id("PEP"),
                "person_id": "",
                "full_name": name,
                "jurisdiction_code": choose_jurisdiction(weighted_choice([("LOW", 20), ("MEDIUM", 45), ("HIGH", 35)])),
                "pep_type": weighted_choice([("FOREIGN", 58), ("DOMESTIC", 22), ("INTERNATIONAL_ORG", 8), ("FAMILY_ASSOCIATE", 12)]),
                "role_title": RNG.choice(roles),
                "institution": f"Synthetic {RNG.choice(['Finance', 'Trade', 'Energy', 'Transport', 'Interior'])} Ministry",
                "start_date": iso(start),
                "end_date": "" if RNG.random() < 0.72 else iso(start + timedelta(days=RNG.randint(700, 2200))),
                "risk_level": weighted_choice([("MEDIUM", 60), ("HIGH", 40)]),
            }
        )


def add_adverse_media_decoys() -> None:
    categories = ["Fraud", "Corruption", "Money Laundering", "Sanctions Evasion", "Shell Company", "Tax Evasion"]
    sources = ["Synthetic Financial Times", "Global Registry Review", "Open Ledger Monitor", "Cross-Border Risk Bulletin"]
    client_entities = [row for row in rows["entities"] if row["entity_role"] == "CLIENT"]
    for _ in range(70):
        entity = RNG.choice(client_entities)
        category = RNG.choice(categories)
        rows["adverse_media"].append(
            {
                "media_id": next_id("MED"),
                "subject_type": "ENTITY",
                "subject_name": entity["legal_name"],
                "linked_entity_id": entity["entity_id"],
                "linked_person_id": "",
                "risk_category": category,
                "publication_date": iso(random_date(date(2024, 1, 1), date(2026, 5, 31))),
                "source_name": RNG.choice(sources),
                "headline": f"{category} questions raised around {entity['legal_name']}",
                "summary": "Synthetic adverse-media item for EDD review; not a real news record.",
                "credibility_score": round(RNG.uniform(0.45, 0.92), 2),
            }
        )


def add_ground_truth(case_id: str, typology: str, primary_client_id: str, entities: list[str], people: list[str], flags: str, queries: str, explanation: str) -> None:
    rows["ground_truth_cases"].append(
        {
            "case_id": case_id,
            "typology": typology,
            "primary_client_id": primary_client_id,
            "related_entity_ids": "|".join(entities),
            "related_person_ids": "|".join(people),
            "expected_red_flags": flags,
            "detection_queries": queries,
            "explanation": explanation,
        }
    )


def inject_gt001_shell_company() -> None:
    entity = add_entity(
        "Umbra Meridian Consulting Ltd",
        "JUR-021",
        "LLC",
        "CLIENT",
        incorporation_date=date(2025, 11, 17),
        industry="Consulting",
        employee_count=1,
        annual_revenue_usd=9_800_000,
        business_description="Broad consulting and intermediary services with limited operating detail.",
        entity_id="ENT-GT001",
    )
    client = add_client(entity, client_id="CL-GT001", segment="Private Investment Vehicle", expected_volume=780_000, expected_count=18, risk_rating="HIGH")
    holding = add_entity(
        "Cobalt Nominee Holdings LLC",
        "JUR-021",
        "Holding Company",
        "SHELL_COMPANY",
        incorporation_date=date(2025, 9, 5),
        industry="Holding Company",
        employee_count=0,
        annual_revenue_usd=50_000,
        business_description="Nominee holding vehicle with no visible operating footprint.",
        entity_id="ENT-GT001-HOLD",
    )
    nominee = add_individual("Nolan Quill", "PER-GT001-NOM", date(1972, 4, 19), "JUR-021", "JUR-021", "Nominee Director")
    add_ownership(entity["entity_id"], "ENTITY", 100, owner_entity_id=holding["entity_id"], control_type="NOMINEE")
    add_ownership(holding["entity_id"], "INDIVIDUAL", 100, owner_person_id=nominee["person_id"], control_type="NOMINEE")
    add_kyc_documents(client, "LLC")
    high_risk_jurs = ["JUR-011", "JUR-020", "JUR-021", "JUR-022"]
    for month in range(1, 7):
        for _ in range(8):
            add_transaction(
                client["client_id"],
                date(2026, month, RNG.randint(1, 27)),
                RNG.uniform(65_000, 420_000),
                RNG.choice(high_risk_jurs),
                channel="Wire",
                purpose_code=RNG.choice(["Consulting Fee", "Service Fee", "Other"]),
            )
    rows["adverse_media"].append(
        {
            "media_id": next_id("MED"),
            "subject_type": "ENTITY",
            "subject_name": entity["legal_name"],
            "linked_entity_id": entity["entity_id"],
            "linked_person_id": "",
            "risk_category": "Shell Company",
            "publication_date": "2026-04-22",
            "source_name": "Open Ledger Monitor",
            "headline": "Umbra Meridian Consulting linked to nominee-company network",
            "summary": "Synthetic adverse-media record describing shell-company indicators and nominee ownership.",
            "credibility_score": 0.91,
        }
    )
    add_ground_truth(
        "GT-001",
        "Shell company in high-risk jurisdiction",
        client["client_id"],
        [entity["entity_id"], holding["entity_id"]],
        [nominee["person_id"]],
        "High-risk jurisdiction|low employees|nominee owner|adverse media|high-risk corridors",
        "adverse_media_screening|transaction_anomaly_velocity|composite_risk_score|final_high_risk_alerts",
        "Client has shell-company indicators: offshore secrecy jurisdiction, one employee, vague business purpose, nominee ownership, and high-risk wire activity.",
    )


def inject_gt002_layered_circular_ownership() -> None:
    client_entity = add_entity("Helix Trade Solutions Pvt Ltd", "JUR-014", "Private Ltd", "CLIENT", industry="Import/Export", employee_count=22, annual_revenue_usd=4_600_000, entity_id="ENT-GT002")
    client = add_client(client_entity, client_id="CL-GT002", segment="Trade Finance", expected_volume=310_000, expected_count=16, risk_rating="MEDIUM")
    h1 = add_entity("Helix Regional Holdings LLC", "JUR-016", "Holding Company", "HOLDING_COMPANY", employee_count=2, annual_revenue_usd=1_200_000, entity_id="ENT-GT002-H1")
    h2 = add_entity("Blue Spiral Investments Ltd", "JUR-022", "Holding Company", "HOLDING_COMPANY", employee_count=1, annual_revenue_usd=950_000, entity_id="ENT-GT002-H2")
    ubo = add_individual("Mira Sen", "PER-GT002-UBO", date(1968, 9, 12), "JUR-022", "JUR-016", "Private Investor")
    minor = add_individual("Cato Fenn", "PER-GT002-MIN", date(1985, 1, 30), "JUR-014", "JUR-014", "Director")
    add_ownership(client_entity["entity_id"], "ENTITY", 85, owner_entity_id=h1["entity_id"], control_type="VOTING_RIGHTS")
    add_ownership(client_entity["entity_id"], "INDIVIDUAL", 15, owner_person_id=minor["person_id"])
    add_ownership(h1["entity_id"], "ENTITY", 75, owner_entity_id=h2["entity_id"], control_type="VOTING_RIGHTS")
    add_ownership(h1["entity_id"], "INDIVIDUAL", 25, owner_person_id=ubo["person_id"])
    add_ownership(h2["entity_id"], "INDIVIDUAL", 60, owner_person_id=ubo["person_id"])
    add_ownership(h2["entity_id"], "ENTITY", 30, owner_entity_id=h1["entity_id"], control_type="VOTING_RIGHTS")
    add_ownership(h2["entity_id"], "INDIVIDUAL", 10, owner_person_id=minor["person_id"])
    add_kyc_documents(client, "Private Ltd")
    add_transactions(client)
    add_ground_truth(
        "GT-002",
        "Circular/layered ownership hiding a UBO",
        client["client_id"],
        [client_entity["entity_id"], h1["entity_id"], h2["entity_id"]],
        [ubo["person_id"], minor["person_id"]],
        "Multi-layer ownership|circular ownership edge|indirect UBO control|offshore holding company",
        "ubo_network_traversal|composite_risk_score|final_high_risk_alerts",
        "Client ownership passes through two holding companies, with a circular link between them and an individual who controls the chain indirectly.",
    )


def inject_gt003_sanctioned_ubo() -> None:
    entity = add_entity("Arden Medical Supply LLC", "JUR-009", "LLC", "CLIENT", industry="Medical Supplies", employee_count=47, annual_revenue_usd=7_200_000, entity_id="ENT-GT003")
    client = add_client(entity, client_id="CL-GT003", segment="Corporate", expected_volume=420_000, expected_count=22, risk_rating="MEDIUM")
    sanctioned = add_individual("Darian Vale", "PER-GT003-SANC", date(1971, 6, 3), "JUR-020", "JUR-009", "Beneficial Owner")
    partner = add_individual("Lena Rao", "PER-GT003-PART", date(1982, 12, 8), "JUR-009", "JUR-009", "Operations Director")
    add_ownership(entity["entity_id"], "INDIVIDUAL", 55, owner_person_id=sanctioned["person_id"])
    add_ownership(entity["entity_id"], "INDIVIDUAL", 45, owner_person_id=partner["person_id"])
    add_kyc_documents(client, "LLC")
    add_transactions(client)
    rows["sanctions_watchlist"].append(
        {
            "sanctions_id": "SAN-GT003",
            "subject_type": "INDIVIDUAL",
            "primary_name": sanctioned["full_name"],
            "aliases": "D. Vale|Darian M Vale",
            "date_of_birth": sanctioned["date_of_birth"],
            "jurisdiction_code": sanctioned["nationality_code"],
            "program": "Synthetic Illicit Finance Program",
            "reason": "Sanctions evasion and illicit procurement network",
            "listed_date": "2025-08-14",
            "active_flag": 1,
        }
    )
    add_ground_truth(
        "GT-003",
        "UBO matching a sanctions entry",
        client["client_id"],
        [entity["entity_id"]],
        [sanctioned["person_id"], partner["person_id"]],
        "Resolved UBO exact name and DOB match to active sanctions watchlist",
        "ubo_network_traversal|sanctions_screening|composite_risk_score|final_high_risk_alerts",
        "A 55 percent individual UBO has an exact synthetic sanctions match by name and date of birth.",
    )


def inject_gt004_pep_buried_in_layer() -> None:
    entity = add_entity("Westbridge Infrastructure Group", "JUR-012", "Private Ltd", "CLIENT", industry="Infrastructure", employee_count=180, annual_revenue_usd=38_000_000, entity_id="ENT-GT004")
    client = add_client(entity, client_id="CL-GT004", segment="Corporate", expected_volume=1_050_000, expected_count=24, risk_rating="MEDIUM")
    holding = add_entity("Westbridge Strategic Holdings LLC", "JUR-016", "Holding Company", "HOLDING_COMPANY", employee_count=4, annual_revenue_usd=3_000_000, entity_id="ENT-GT004-HOLD")
    pep = add_individual("Sena Malik", "PER-GT004-PEP", date(1964, 2, 26), "JUR-020", "JUR-016", "Former Public Official")
    other = add_individual("Oren Kade", "PER-GT004-OTH", date(1978, 8, 4), "JUR-012", "JUR-012", "Investor")
    add_ownership(entity["entity_id"], "ENTITY", 90, owner_entity_id=holding["entity_id"], control_type="VOTING_RIGHTS")
    add_ownership(entity["entity_id"], "INDIVIDUAL", 10, owner_person_id=other["person_id"])
    add_ownership(holding["entity_id"], "INDIVIDUAL", 35, owner_person_id=pep["person_id"], control_type="DIRECTOR_CONTROL")
    add_ownership(holding["entity_id"], "INDIVIDUAL", 65, owner_person_id=other["person_id"])
    add_kyc_documents(client, "Private Ltd")
    add_transactions(client)
    rows["pep_registry"].append(
        {
            "pep_id": "PEP-GT004",
            "person_id": pep["person_id"],
            "full_name": pep["full_name"],
            "jurisdiction_code": pep["nationality_code"],
            "pep_type": "FOREIGN",
            "role_title": "Former Deputy Minister of Transport",
            "institution": "Synthetic Transport Ministry",
            "start_date": "2016-05-01",
            "end_date": "2024-11-30",
            "risk_level": "HIGH",
        }
    )
    add_ground_truth(
        "GT-004",
        "PEP buried in an ownership layer",
        client["client_id"],
        [entity["entity_id"], holding["entity_id"]],
        [pep["person_id"], other["person_id"]],
        "Foreign PEP controls intermediate holding company; indirect exposure over 25 percent",
        "ubo_network_traversal|pep_screening|composite_risk_score|final_high_risk_alerts",
        "A foreign PEP is not a direct shareholder of the client, but controls an intermediate holding company that owns 90 percent of the client.",
    )


def inject_gt005_kyc_integrity_failure() -> None:
    entity = add_entity("Cedar Maritime Services Ltd", "JUR-019", "Private Ltd", "CLIENT", industry="Shipping Services", employee_count=14, annual_revenue_usd=5_400_000, entity_id="ENT-GT005")
    client = add_client(entity, client_id="CL-GT005", segment="Trade Finance", expected_volume=390_000, expected_count=13, risk_rating="MEDIUM")
    owner = add_individual("Hema Darrow", "PER-GT005-OWN", date(1976, 3, 7), "JUR-019", "JUR-019", "Shipping Broker")
    add_ownership(entity["entity_id"], "INDIVIDUAL", 100, owner_person_id=owner["person_id"])
    add_kyc_documents(
        client,
        "Private Ltd",
        missing_docs={"Beneficial Ownership Declaration", "Source of Funds Narrative"},
        forged_docs={"Certificate of Incorporation"},
        expired_docs={"Registered Address Proof"},
    )
    add_transactions(client)
    add_ground_truth(
        "GT-005",
        "Missing/forged KYC documentation",
        client["client_id"],
        [entity["entity_id"]],
        [owner["person_id"]],
        "Missing BO declaration|missing source of funds|expired address proof|suspected forged incorporation document",
        "kyc_completeness_integrity|composite_risk_score|final_high_risk_alerts",
        "Client file lacks core CDD evidence and includes one document with a low authenticity score, creating an EDD escalation trigger.",
    )


def inject_gt006_transaction_spike_structuring() -> None:
    entity = add_entity("Pinnacle Retail Distribution Pvt Ltd", "JUR-003", "Private Ltd", "CLIENT", industry="Wholesale Distribution", employee_count=31, annual_revenue_usd=2_800_000, entity_id="ENT-GT006")
    client = add_client(entity, client_id="CL-GT006", segment="SME", expected_volume=28_000, expected_count=4, risk_rating="LOW")
    owner = add_individual("Vik Jain", "PER-GT006-OWN", date(1988, 10, 10), "JUR-003", "JUR-003", "Retail Distributor")
    add_ownership(entity["entity_id"], "INDIVIDUAL", 100, owner_person_id=owner["person_id"])
    add_kyc_documents(client, "Private Ltd")

    for month in range(1, 5):
        for _ in range(4):
            add_transaction(client["client_id"], date(2026, month, RNG.randint(1, 27)), RNG.uniform(2_000, 6_500), "JUR-003", channel="ACH", purpose_code="Invoice Payment")
    for _ in range(10):
        add_transaction(client["client_id"], date(2026, 5, RNG.randint(1, 27)), RNG.uniform(3_000, 8_500), choose_counterparty_jurisdiction(), channel="Wire", purpose_code="Invoice Payment")
    for _ in range(36):
        add_transaction(
            client["client_id"],
            date(2026, 6, RNG.randint(1, 27)),
            RNG.uniform(9_200, 9_950),
            weighted_choice([("JUR-016", 35), ("JUR-021", 35), ("JUR-022", 30)]),
            direction=weighted_choice([("INBOUND", 50), ("OUTBOUND", 50)]),
            channel=weighted_choice([("Cash Deposit", 55), ("Wire", 45)]),
            purpose_code=weighted_choice([("Service Fee", 45), ("Other", 35), ("Consulting Fee", 20)]),
        )
    add_ground_truth(
        "GT-006",
        "Sudden transaction spike / structuring",
        client["client_id"],
        [entity["entity_id"]],
        [owner["person_id"]],
        "June transaction-count spike|repeated amounts below 10000|cash/wire activity|high-risk counterparties",
        "transaction_anomaly_velocity|composite_risk_score|final_high_risk_alerts",
        "Client shows normal low-volume activity followed by many payments just below a review threshold, consistent with structuring/smurfing typology.",
    )


def inject_bad_actor_cases() -> None:
    inject_gt001_shell_company()
    inject_gt002_layered_circular_ownership()
    inject_gt003_sanctioned_ubo()
    inject_gt004_pep_buried_in_layer()
    inject_gt005_kyc_integrity_failure()
    inject_gt006_transaction_spike_structuring()


def write_csvs() -> None:
    DATA_DIR.mkdir(exist_ok=True)
    for table, columns in SCHEMA.items():
        path = DATA_DIR / f"{table}.csv"
        with path.open("w", newline="", encoding="utf-8") as file:
            writer = csv.DictWriter(file, fieldnames=[col for col, _ in columns])
            writer.writeheader()
            writer.writerows(rows[table])


def write_sqlite() -> None:
    if DB_PATH.exists():
        DB_PATH.unlink()
    conn = sqlite3.connect(DB_PATH)
    try:
        for table, columns in SCHEMA.items():
            column_defs = []
            for index, (name, col_type) in enumerate(columns):
                suffix = " PRIMARY KEY" if index == 0 else ""
                column_defs.append(f"{name} {col_type}{suffix}")
            conn.execute(f"CREATE TABLE {table} ({', '.join(column_defs)})")

            names = [name for name, _ in columns]
            placeholders = ", ".join(["?"] * len(names))
            conn.executemany(
                f"INSERT INTO {table} ({', '.join(names)}) VALUES ({placeholders})",
                [[row.get(name, "") for name in names] for row in rows[table]],
            )
        conn.commit()
    finally:
        conn.close()


def print_summary() -> None:
    print(f"Seed: {SEED}")
    print(f"CSV folder: {DATA_DIR}")
    print(f"SQLite database: {DB_PATH}")
    for table in SCHEMA:
        print(f"{table}: {len(rows[table])}")


INDUSTRIES = [
    "Agriculture", "Consulting", "Construction", "E-commerce", "Import/Export",
    "Infrastructure", "Logistics", "Manufacturing", "Medical Supplies",
    "Mining Services", "Payment Services", "Real Estate", "Shipping Services",
    "Technology Services", "Wholesale Distribution",
]

SOURCE_OF_FUNDS = [
    "Operating revenue", "Shareholder capital", "Trade receivables",
    "Investment income", "Service contracts", "Asset sale proceeds",
]

OCCUPATIONS = [
    "Director", "Investor", "Consultant", "Importer", "Exporter",
    "Operations Manager", "Finance Manager", "Shipping Broker",
    "Real Estate Developer", "Technology Founder", "Trust Beneficiary",
]


def main() -> None:
    add_jurisdictions()
    add_kyc_requirements()
    add_sanctions_decoys()
    add_pep_decoys()
    add_normal_clients()
    add_adverse_media_decoys()
    inject_bad_actor_cases()
    write_csvs()
    write_sqlite()
    print_summary()


if __name__ == "__main__":
    main()
