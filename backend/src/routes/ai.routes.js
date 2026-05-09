const express = require('express');
const router = express.Router();
const { aiLimiter } = require('../middleware/rateLimiter');
const {
  suggestTasks,
  analyzeBehavior,
  processOutfit,
} = require('../controllers/ai.controller');

/**
 * All AI routes get a strict rate limit: 5 req/hour per IP
 *
 * POST /api/ai/suggest    — AI-generated quest suggestions based on history + stats
 * POST /api/ai/behavior   — Weekly behavior analysis report (cached 7 days)
 * POST /api/ai/outfit     — Process outfit image (proxied to Python microservice)
 */
router.use(aiLimiter);

router.post('/suggest', suggestTasks);
router.post('/behavior', analyzeBehavior);
router.post('/outfit', processOutfit);

module.exports = router;
