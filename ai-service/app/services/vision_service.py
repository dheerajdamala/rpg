import os
import json
import google.generativeai as genai
from typing import List, Dict, Any
import logging
from app.services.habit_analyzer import analyze_habits

logger = logging.getLogger(__name__)

# ─── Gemini client setup ──────────────────────────────────────────────────────

def _get_client():
    api_key = os.getenv("GEMINI_API_KEY")
    if not api_key:
        raise RuntimeError("GEMINI_API_KEY environment variable is not set")
    genai.configure(api_key=api_key)
    return genai.GenerativeModel("gemini-1.5-flash")  # fast + free tier

# ─── Task Suggestion ──────────────────────────────────────────────────────────

async def generate_task_suggestions(
    stats: Dict[str, int],
    level: int,
    streak: int,
    rpg_class: str,
    recent_tasks: List[Dict],
) -> List[Dict]:
    """
    Calls Gemini to generate 5 personalised quest suggestions.
    Returns a list of dicts: {title, category, difficulty, description}
    """
    # Summarise completed vs failed tasks
    completed = [t["title"] for t in recent_tasks if t.get("completed")]
    failed    = [t["title"] for t in recent_tasks if not t.get("completed")]

    # Find weakest stat
    weakest = min(stats, key=stats.get) if stats else "discipline"

    prompt = f"""You are an RPG Quest Master AI for a gamified life-management app.

Player profile:
- Class: {rpg_class}
- Level: {level}
- Current streak: {streak} days
- Stats: {json.dumps(stats)}
- Weakest stat: {weakest}
- Recently completed quests: {completed[:10]}
- Recently failed quests: {failed[:5]}

Generate exactly 5 real-life quest suggestions to help this player grow.
Rules:
1. Prioritise improving the weakest stat ({weakest})
2. Match difficulty to level (level 1-5: easy/medium, 6-15: medium/hard, 16+: hard/epic)
3. Make quests specific and actionable (not vague)
4. Vary categories across: fitness, study, social, creative, chore
5. Do NOT repeat recently completed quests

Return ONLY valid JSON — an array of 5 objects with these exact keys:
[
  {{
    "title": "short quest title",
    "category": "fitness|study|social|creative|chore",
    "difficulty": "easy|medium|hard|epic",
    "description": "1-sentence motivational description"
  }}
]"""

    try:
        model = _get_client()
        response = model.generate_content(prompt)
        text = response.text.strip()

        # Strip markdown code fences if present
        if text.startswith("```"):
            text = text.split("```")[1]
            if text.startswith("json"):
                text = text[4:]

        suggestions = json.loads(text)
        return suggestions[:5]  # ensure max 5

    except Exception as e:
        logger.error(f"Gemini task suggestion error: {e}")
        # Structured fallback
        return [
            {"title": f"30-min {weakest} training", "category": "fitness",  "difficulty": "medium", "description": f"Boost your {weakest} stat today."},
            {"title": "Read for 20 minutes",          "category": "study",    "difficulty": "easy",   "description": "Grow your Intelligence."},
            {"title": "Meditate for 10 minutes",      "category": "creative", "difficulty": "easy",   "description": "Clear your mind and gain Creativity."},
            {"title": "Call a friend or family",      "category": "social",   "difficulty": "easy",   "description": "Boost your Social stat."},
            {"title": "Clean and organise your desk", "category": "chore",    "difficulty": "easy",   "description": "Build Discipline with a tidy environment."},
        ]


# ─── Behavior Analysis ────────────────────────────────────────────────────────

async def analyze_behavior(
    stats: Dict[str, int],
    level: int,
    streak: int,
    longest_streak: int,
    tasks: List[Dict],
) -> str:
    """
    Generates a weekly behaviour report as markdown text.
    Uses pre-computed habit insights to give Gemini richer context.
    """
    # Pre-compute pattern analysis
    habits = analyze_habits(tasks)

    prompt = f"""You are an RPG Life Coach AI. Analyse this player's last 30-day performance and write a concise personal weekly report.

Player stats: {json.dumps(stats)}
Level: {level} | Streak: {streak} days (longest: {longest_streak})

Completion data:
- Overall rate: {habits['completion_rate']}% ({habits['completed_count']}/{habits['total_tasks']} quests)
- Momentum: {habits['momentum']} (last 7 days: {habits['last_7_days_completed']} vs prior 7: {habits['prior_7_days_completed']})
- Peak performance day: {habits['peak_day']}
- Best category: {habits['best_category']} | Worst: {habits['worst_category']}
- Neglected areas: {habits['neglected_categories']}
- Category completion rates: {json.dumps(habits['category_rates'])}
- Difficulty skew: {habits['difficulty_skew']}

Write a motivating markdown report with exactly these sections:
## 📊 Performance Summary
## 🏆 What You Crushed
## ⚠️ Areas to Improve  
## 🎯 Your 3 Focus Goals for Next Week

Rules:
- Under 300 words total
- Use RPG/quest language (quests, stats, hero, etc.)
- Be specific (reference actual categories and numbers)
- Be encouraging but brutally honest about weak areas
- Make goals specific and actionable"""

    try:
        model = _get_client()
        response = model.generate_content(prompt)
        return response.text.strip()
    except Exception as e:
        logger.error(f"Gemini behavior analysis error: {e}")
        best = habits.get("best_category", "discipline")
        worst = habits.get("worst_category", "social")
        rate = habits["completion_rate"]
        return f"""## 📊 Performance Summary
You completed **{habits['completed_count']}/{habits['total_tasks']}** quests this period — a **{rate}% completion rate**.
Momentum is **{habits['momentum']}**. Your peak day was **{habits['peak_day']}**.

## 🏆 What You Crushed
Your **{best}** quests showed strong dedication. Keep that energy!

## ⚠️ Areas to Improve
**{worst}** is your weakest area. Neglected categories: {", ".join(habits["neglected_categories"]) or "none — great balance!"}.
Difficulty skew is **{habits["difficulty_skew"]}** — {"push yourself harder!" if habits["difficulty_skew"] == "too_easy" else "great challenge level!"}.

## 🎯 Your 3 Focus Goals for Next Week
1. Complete at least 2 **{worst}** quests to balance your stats
2. Maintain your {streak}-day streak — it's your biggest multiplier!
3. Target **{min(rate + 10, 100)}%** completion rate this week

*Keep going, Hero! Every quest brings you closer to greatness!* ⚔️"""



# ─── Outfit Vision ────────────────────────────────────────────────────────────

async def analyze_outfit_image(image_base64: str) -> Dict:
    """
    Uses Gemini Vision to describe a clothing item from a base64 image.
    Returns structured description dict.
    """
    import base64

    prompt = """Analyse this clothing item image and return ONLY valid JSON with:
{
  "description": "brief overall description",
  "type": "top|bottom|dress|outerwear|shoes|accessory|full_outfit",
  "colors": ["primary color", "secondary color"],
  "style": "casual|formal|sporty|streetwear|traditional|fantasy",
  "fabric_hints": "likely fabric type",
  "tags": ["tag1", "tag2", "tag3"]
}"""

    try:
        model = _get_client()
        raw_b64 = image_base64
        mime_type = "image/jpeg"
        if "," in raw_b64 and raw_b64.startswith("data:"):
            header, raw_b64 = raw_b64.split(",", 1)
            if "png" in header:
                mime_type = "image/png"
            elif "webp" in header:
                mime_type = "image/webp"
        image_bytes = base64.b64decode(raw_b64)
        image_data = {
            "mime_type": mime_type,
            "data": image_bytes,
        }
        response = model.generate_content([prompt, image_data])
        text = response.text.strip()

        if text.startswith("```"):
            text = text.split("```")[1]
            if text.startswith("json"):
                text = text[4:]

        return json.loads(text)
    except Exception as e:
        logger.error(f"Gemini vision error: {e}")
        return {
            "description": "A stylish clothing item",
            "type": "top",
            "colors": ["unknown"],
            "style": "casual",
            "fabric_hints": "unknown",
            "tags": ["clothing", "upload"],
        }
