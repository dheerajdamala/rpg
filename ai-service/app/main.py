from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from contextlib import asynccontextmanager
import logging
import os

from app.routers import suggestions, outfit

# ─── Logging ─────────────────────────────────────────────────────────────────

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s — %(message)s",
)
logger = logging.getLogger(__name__)

# ─── Lifespan ─────────────────────────────────────────────────────────────────

@asynccontextmanager
async def lifespan(app: FastAPI):
    logger.info("🤖 Real Life RPG — AI Microservice starting...")
    gemini_key = os.getenv("GEMINI_API_KEY", "")
    if not gemini_key:
        logger.warning("⚠️  GEMINI_API_KEY not set — AI features will use fallbacks")
    else:
        logger.info("✅ Gemini API key loaded")
    yield
    logger.info("AI Microservice shutting down.")

# ─── App ─────────────────────────────────────────────────────────────────────

app = FastAPI(
    title="Real Life RPG — AI Microservice",
    description="Gemini-powered quest suggestions, behavior analysis, and outfit vision",
    version="1.0.0",
    lifespan=lifespan,
)

# CORS — only allow Node backend in production
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000", os.getenv("NODE_BACKEND_URL", "*")],
    allow_credentials=True,
    allow_methods=["POST", "GET"],
    allow_headers=["*"],
)

# ─── Routers ─────────────────────────────────────────────────────────────────

app.include_router(suggestions.router)
app.include_router(outfit.router)

# ─── Health ──────────────────────────────────────────────────────────────────

@app.get("/health")
async def health():
    return {
        "status": "ok",
        "service": "Real Life RPG AI",
        "version": "1.0.0",
        "gemini_configured": bool(os.getenv("GEMINI_API_KEY")),
    }
