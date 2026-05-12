"""
Generate realistic SaaS subscription seed data for dbt demo project.
Produces: customers.csv, subscriptions.csv, events.csv
"""

import csv
import random
from datetime import date, timedelta
from pathlib import Path

random.seed(42)

SEEDS_DIR = Path(__file__).parent / "seeds"
SEEDS_DIR.mkdir(exist_ok=True)

# ── helpers ──────────────────────────────────────────────────────────────────

def rand_date(start: date, end: date) -> date:
    delta = (end - start).days
    return start + timedelta(days=random.randint(0, delta))

def fmt(d: date) -> str:
    return d.strftime("%Y-%m-%d")

# ── customers (200) ──────────────────────────────────────────────────────────

INDUSTRIES = ["SaaS", "Fintech", "Healthcare", "Retail", "Media"]
TIERS = ["SMB", "Mid-Market", "Enterprise"]
REGIONS = ["North", "South", "East", "West"]
CSM_OWNERS = ["Alice Johnson", "Bob Martinez", "Carol Chen", "David Kim", "Eva Patel"]

COMPANY_PREFIXES = [
    "Apex", "Blue", "Cloud", "Delta", "Echo", "Forge", "Globe", "Helix",
    "Ion", "Jet", "Kite", "Lux", "Mosaic", "Nova", "Orbit", "Prism",
    "Quest", "Ridge", "Slate", "Terra", "Unity", "Vault", "Wave", "Xenon",
    "Yield", "Zenith",
]
COMPANY_SUFFIXES = [
    "Analytics", "Data", "Digital", "Dynamics", "Enterprises", "Group",
    "Hub", "Labs", "Logic", "Networks", "Solutions", "Systems", "Tech",
    "Works",
]

def company_name(i: int) -> str:
    return f"{COMPANY_PREFIXES[i % len(COMPANY_PREFIXES)]} {COMPANY_SUFFIXES[i % len(COMPANY_SUFFIXES)]}"

SIGNUP_START = date(2022, 1, 1)
SIGNUP_END   = date(2024, 1, 1)

customers = []
for i in range(1, 201):
    cid = f"C{i:03d}"
    industry = random.choice(INDUSTRIES)
    tier = random.choices(TIERS, weights=[0.5, 0.35, 0.15])[0]
    signup = rand_date(SIGNUP_START, SIGNUP_END)
    customers.append({
        "customer_id":        cid,
        "company_name":       company_name(i - 1),
        "industry":           industry,
        "employee_count_tier": tier,
        "signup_date":        fmt(signup),
        "csm_owner":          random.choice(CSM_OWNERS),
        "region":             random.choice(REGIONS),
        "_signup_date_obj":   signup,   # temp, stripped before write
    })

with open(SEEDS_DIR / "customers.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=[
        "customer_id", "company_name", "industry",
        "employee_count_tier", "signup_date", "csm_owner", "region"
    ])
    w.writeheader()
    for c in customers:
        row = {k: v for k, v in c.items() if not k.startswith("_")}
        w.writerow(row)

print(f"customers.csv: {len(customers)} rows")

# ── subscriptions (250) ───────────────────────────────────────────────────────

PLAN_MRR = {"Starter": 50, "Growth": 200, "Business": 800, "Enterprise": 2500}
PLANS = list(PLAN_MRR.keys())

TODAY = date(2026, 5, 12)

subscriptions = []
sub_id = 1

# Track which customers have active subscriptions (for event generation)
active_customers = set()

# First pass: give every customer at least one subscription
for cust in customers:
    cid = cust["customer_id"]
    signup = cust["_signup_date_obj"]

    # Determine plan based on tier
    tier = cust["employee_count_tier"]
    if tier == "SMB":
        plan = random.choices(["Starter", "Growth"], weights=[0.65, 0.35])[0]
    elif tier == "Mid-Market":
        plan = random.choices(["Growth", "Business"], weights=[0.55, 0.45])[0]
    else:
        plan = random.choices(["Business", "Enterprise"], weights=[0.40, 0.60])[0]

    start = signup + timedelta(days=random.randint(0, 14))

    # ~25% churn
    roll = random.random()
    if roll < 0.25:
        months_active = random.randint(3, 18)
        end = start + timedelta(days=months_active * 30)
        if end > TODAY:
            end = TODAY - timedelta(days=random.randint(1, 60))
        status = "churned"
        payment_status = random.choices(
            ["current", "past_due", "failed"], weights=[0.4, 0.35, 0.25]
        )[0]
    else:
        end = None
        status = "active"
        payment_status = random.choices(
            ["current", "past_due"], weights=[0.88, 0.12]
        )[0]
        active_customers.add(cid)

    subscriptions.append({
        "subscription_id":  f"S{sub_id:04d}",
        "customer_id":      cid,
        "plan_tier":        plan,
        "mrr":              PLAN_MRR[plan],
        "start_date":       fmt(start),
        "end_date":         fmt(end) if end else "",
        "status":           status,
        "payment_status":   payment_status,
        "_start_obj":       start,
        "_end_obj":         end,
        "_plan":            plan,
    })
    sub_id += 1

# Second pass: add 50 upgrade/downgrade records for active customers
active_list = [c for c in customers if c["customer_id"] in active_customers]
upgrade_candidates = random.sample(active_list, min(50, len(active_list)))

for cust in upgrade_candidates:
    cid = cust["customer_id"]
    # Find their original sub
    orig = next(s for s in subscriptions if s["customer_id"] == cid)
    orig_plan = orig["_plan"]
    orig_start = orig["_start_obj"]

    # Determine upgrade or downgrade
    plan_idx = PLANS.index(orig_plan)
    if plan_idx < len(PLANS) - 1 and random.random() < 0.75:
        new_plan = PLANS[plan_idx + 1]
        new_status = "upgraded"
    elif plan_idx > 0:
        new_plan = PLANS[plan_idx - 1]
        new_status = "downgraded"
    else:
        new_plan = PLANS[min(plan_idx + 1, len(PLANS) - 1)]
        new_status = "upgraded"

    # Close out original sub
    transition_date = orig_start + timedelta(days=random.randint(90, 365))
    if transition_date > TODAY:
        continue
    orig["end_date"] = fmt(transition_date)
    orig["status"] = new_status
    orig["_end_obj"] = transition_date

    # New sub from transition date
    new_start = transition_date + timedelta(days=1)
    subscriptions.append({
        "subscription_id": f"S{sub_id:04d}",
        "customer_id":     cid,
        "plan_tier":       new_plan,
        "mrr":             PLAN_MRR[new_plan],
        "start_date":      fmt(new_start),
        "end_date":        "",
        "status":          "active",
        "payment_status":  "current",
        "_start_obj":      new_start,
        "_end_obj":        None,
        "_plan":           new_plan,
    })
    sub_id += 1

# Trim to 250-ish (keep all if under)
subscriptions = subscriptions[:250]

with open(SEEDS_DIR / "subscriptions.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=[
        "subscription_id", "customer_id", "plan_tier", "mrr",
        "start_date", "end_date", "status", "payment_status"
    ])
    w.writeheader()
    for s in subscriptions:
        row = {k: v for k, v in s.items() if not k.startswith("_")}
        w.writerow(row)

print(f"subscriptions.csv: {len(subscriptions)} rows")

# ── events (1000) ─────────────────────────────────────────────────────────────

EVENT_TYPES = ["login", "feature_used", "support_ticket", "payment_failed", "api_call"]
EVENT_WEIGHTS = [0.30, 0.30, 0.12, 0.08, 0.20]

EVENT_DETAILS = {
    "login":          ["web_app", "mobile_app", "sso", "api_token"],
    "feature_used":   ["dashboard", "export_csv", "create_report", "share_link",
                       "bulk_upload", "api_endpoint", "webhook_config"],
    "support_ticket": ["billing_question", "feature_request", "bug_report",
                       "onboarding_help", "integration_issue"],
    "payment_failed": ["card_declined", "expired_card", "insufficient_funds", "bank_error"],
    "api_call":       ["GET /reports", "POST /data", "GET /users", "PUT /settings",
                       "DELETE /export"],
}

EVENT_START = date(2022, 1, 1)
EVENT_END   = date(2026, 5, 1)

events = []
event_id = 1

# Active customers get more events; churned less
all_cids = [c["customer_id"] for c in customers]
weights = [5 if cid in active_customers else 1 for cid in all_cids]

for _ in range(1000):
    cid = random.choices(all_cids, weights=weights)[0]
    etype = random.choices(EVENT_TYPES, weights=EVENT_WEIGHTS)[0]
    edate = rand_date(EVENT_START, EVENT_END)
    detail = random.choice(EVENT_DETAILS[etype])

    events.append({
        "event_id":     f"E{event_id:05d}",
        "customer_id":  cid,
        "event_date":   fmt(edate),
        "event_type":   etype,
        "event_detail": detail,
    })
    event_id += 1

with open(SEEDS_DIR / "events.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=[
        "event_id", "customer_id", "event_date", "event_type", "event_detail"
    ])
    w.writeheader()
    w.writerows(events)

print(f"events.csv: {len(events)} rows")
print("Done.")
