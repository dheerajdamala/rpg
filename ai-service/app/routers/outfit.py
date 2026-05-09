import uuid
from fastapi import APIRouter, HTTPException
from app.models.schemas import OutfitRequest, OutfitResponse, BehaviorRequest, BehaviorResponse
from app.services.vision_service import analyze_outfit_image, analyze_behavior
import logging

router = APIRouter(prefix="/ai", tags=["Outfit & Behavior"])
logger = logging.getLogger(__name__)


@router.post("/outfit/extract", response_model=OutfitResponse)
async def extract_outfit(request: OutfitRequest):
    """
    Accepts a base64 clothing image.
    Uses Gemini Vision to describe the outfit and return structured metadata.
    """
    if not request.imageBase64:
        raise HTTPException(status_code=400, detail="imageBase64 is required")

    try:
        outfit_data = await analyze_outfit_image(request.imageBase64)

        outfit_id = f"outfit_{uuid.uuid4().hex[:8]}"
        description = outfit_data.get("description", "Uploaded outfit")
        tags = outfit_data.get("tags", [])

        return OutfitResponse(
            outfitId=outfit_id,
            description=description,
            imageUrl="",       # Firebase Storage URL set by Node backend after upload
            textureUrl="",     # Optional: texture generation pipeline
            tags=tags,
        )

    except Exception as e:
        logger.error(f"Outfit extraction error: {e}")
        raise HTTPException(status_code=500, detail=f"Outfit processing failed: {str(e)}")


@router.post("/behavior/analyze", response_model=BehaviorResponse)
async def analyze_user_behavior(request: BehaviorRequest):
    """
    Accepts 30-day task history + user profile.
    Returns a personalised markdown behaviour report from Gemini.
    """
    try:
        tasks_raw = [t.model_dump() for t in request.tasks]
        report = await analyze_behavior(
            stats=request.stats,
            level=request.level,
            streak=request.streakDays,
            longest_streak=request.longestStreak,
            tasks=tasks_raw,
        )
        return BehaviorResponse(report=report)

    except Exception as e:
        logger.error(f"Behavior analysis error: {e}")
        raise HTTPException(status_code=500, detail=str(e))
