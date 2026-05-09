from pydantic import BaseModel, Field
from typing import Optional, List, Dict, Any
from enum import Enum


class Difficulty(str, Enum):
    easy = "easy"
    medium = "medium"
    hard = "hard"
    epic = "epic"


class Category(str, Enum):
    fitness = "fitness"
    study = "study"
    social = "social"
    creative = "creative"
    chore = "chore"


# ─── Task Suggestion ──────────────────────────────────────────────────────────

class RecentTask(BaseModel):
    title: str
    category: str
    difficulty: str
    completed: bool


class SuggestRequest(BaseModel):
    userId: str
    stats: Dict[str, int] = Field(default_factory=dict)
    level: int = 1
    streakDays: int = 0
    rpg_class: str = Field(default="Adventurer", alias="class")
    recentTasks: List[RecentTask] = Field(default_factory=list)

    model_config = {"populate_by_name": True}


class SuggestedTask(BaseModel):
    title: str
    category: Category
    difficulty: Difficulty
    description: str


class SuggestResponse(BaseModel):
    suggestions: List[SuggestedTask]


# ─── Behavior Analysis ────────────────────────────────────────────────────────

class TaskData(BaseModel):
    title: str
    category: str
    difficulty: str
    completed: bool
    failed: Optional[bool] = False
    createdAt: str


class BehaviorRequest(BaseModel):
    userId: str
    stats: Dict[str, int] = Field(default_factory=dict)
    level: int = 1
    streakDays: int = 0
    longestStreak: int = 0
    tasks: List[TaskData] = Field(default_factory=list)


class BehaviorResponse(BaseModel):
    report: str


# ─── Outfit Processing ────────────────────────────────────────────────────────

class OutfitRequest(BaseModel):
    imageBase64: str
    userId: str


class OutfitResponse(BaseModel):
    outfitId: str
    description: str
    imageUrl: Optional[str] = ""
    textureUrl: Optional[str] = ""
    tags: List[str] = Field(default_factory=list)
