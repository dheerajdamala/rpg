from fastapi import APIRouter, HTTPException
from app.models.schemas import SuggestRequest, SuggestResponse, SuggestedTask
from app.services.vision_service import generate_task_suggestions
import logging

router = APIRouter(prefix="/ai/tasks", tags=["Task Suggestions"])
logger = logging.getLogger(__name__)


@router.post("/suggest", response_model=SuggestResponse)
async def suggest_tasks(request: SuggestRequest):
    """
    Generate 5 personalised quest suggestions based on user stats,
    level, streak, and recent task history.
    """
    try:
        recent = [t.model_dump() for t in request.recentTasks]
        raw_suggestions = await generate_task_suggestions(
            stats=request.stats,
            level=request.level,
            streak=request.streakDays,
            rpg_class=request.rpg_class,
            recent_tasks=recent,
        )

        suggestions = []
        for s in raw_suggestions:
            try:
                suggestions.append(SuggestedTask(
                    title=s["title"],
                    category=s["category"],
                    difficulty=s["difficulty"],
                    description=s.get("description", ""),
                ))
            except Exception:
                continue  # skip malformed entries

        if not suggestions:
            raise HTTPException(status_code=500, detail="Failed to generate suggestions")

        return SuggestResponse(suggestions=suggestions)

    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Suggest endpoint error: {e}")
        raise HTTPException(status_code=500, detail=str(e))
