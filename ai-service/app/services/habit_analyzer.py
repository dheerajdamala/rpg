"""
Habit Analyzer — Derives insights from task completion patterns.
Used by behavior/analyze endpoint to enrich the AI prompt context.
"""

from typing import List, Dict, Any
from collections import defaultdict
from datetime import datetime, timedelta


def analyze_habits(tasks: List[Dict]) -> Dict[str, Any]:
    """
    Pure Python analysis of task history.
    Returns structured insights consumed by the AI prompt.
    """
    if not tasks:
        return _empty_analysis()

    total = len(tasks)
    completed = [t for t in tasks if t.get("completed")]
    failed = [t for t in tasks if t.get("failed")]
    resolved = len(completed) + len(failed)

    completion_rate = round(len(completed) / resolved * 100) if resolved else 0

    # ── Category breakdown ──────────────────────────────────────────────────
    cat_completed: Dict[str, int] = defaultdict(int)
    cat_failed: Dict[str, int] = defaultdict(int)
    diff_counts: Dict[str, int] = defaultdict(int)

    for t in completed:
        cat_completed[t.get("category", "unknown")] += 1
    for t in failed:
        cat_failed[t.get("category", "unknown")] += 1
    for t in tasks:
        diff_counts[t.get("difficulty", "medium")] += 1

    # ── Most & least active categories ─────────────────────────────────────
    all_cats = set(list(cat_completed.keys()) + list(cat_failed.keys()))
    cat_rates = {}
    for cat in all_cats:
        done = cat_completed.get(cat, 0)
        total_cat = done + cat_failed.get(cat, 0)
        cat_rates[cat] = round(done / total_cat * 100) if total_cat else 0

    best_category = max(cat_rates, key=cat_rates.get) if cat_rates else None
    worst_category = min(cat_rates, key=cat_rates.get) if cat_rates else None
    neglected_categories = [c for c, r in cat_rates.items() if r < 40]

    # ── Day-of-week patterns ─────────────────────────────────────────────────
    day_counts: Dict[str, int] = defaultdict(int)
    for t in completed:
        try:
            dt = datetime.fromisoformat(t["createdAt"].replace("Z", "+00:00"))
            day_counts[dt.strftime("%A")] += 1
        except Exception:
            pass

    peak_day = max(day_counts, key=day_counts.get) if day_counts else "Unknown"

    # ── Difficulty skew ──────────────────────────────────────────────────────
    easy_pct = round(diff_counts.get("easy", 0) / total * 100) if total else 0
    hard_pct = round((diff_counts.get("hard", 0) + diff_counts.get("epic", 0)) / total * 100) if total else 0
    difficulty_skew = "too_easy" if easy_pct > 60 else ("challenging" if hard_pct > 30 else "balanced")

    # ── Recent momentum (last 7 days vs prior 7 days) ────────────────────────
    now = datetime.utcnow()
    last7_completed = 0
    prior7_completed = 0
    for t in completed:
        try:
            dt = datetime.fromisoformat(t["createdAt"].replace("Z", "+00:00")).replace(tzinfo=None)
            days_ago = (now - dt).days
            if days_ago <= 7:
                last7_completed += 1
            elif days_ago <= 14:
                prior7_completed += 1
        except Exception:
            pass

    momentum = "improving" if last7_completed > prior7_completed else (
        "declining" if last7_completed < prior7_completed else "steady"
    )

    return {
        "total_tasks": total,
        "completed_count": len(completed),
        "failed_count": len(failed),
        "completion_rate": completion_rate,
        "best_category": best_category,
        "worst_category": worst_category,
        "neglected_categories": neglected_categories,
        "category_rates": cat_rates,
        "peak_day": peak_day,
        "difficulty_skew": difficulty_skew,
        "momentum": momentum,
        "last_7_days_completed": last7_completed,
        "prior_7_days_completed": prior7_completed,
    }


def _empty_analysis() -> Dict[str, Any]:
    return {
        "total_tasks": 0,
        "completed_count": 0,
        "failed_count": 0,
        "completion_rate": 0,
        "best_category": None,
        "worst_category": None,
        "neglected_categories": [],
        "category_rates": {},
        "peak_day": "Unknown",
        "difficulty_skew": "balanced",
        "momentum": "steady",
        "last_7_days_completed": 0,
        "prior_7_days_completed": 0,
    }
