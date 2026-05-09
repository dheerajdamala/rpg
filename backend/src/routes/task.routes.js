const express = require('express');
const router = express.Router();
const {
  getTasks,
  createTask,
  completeTask,
  failTask,
  deleteTask,
  getAiSuggestions,
  generateWeeklyBoss,
} = require('../controllers/task.controller');

/**
 * GET  /api/tasks               — List tasks (filter: today | week | all)
 * POST /api/tasks               — Create a new quest
 */
router.get('/', getTasks);
router.post('/', createTask);

/**
 * GET /api/tasks/suggestions    — AI-generated task suggestions (cached 24h)
 */
router.get('/suggestions', getAiSuggestions);

/**
 * POST /api/tasks/generate-boss — Generate this week's boss event
 */
router.post('/generate-boss', generateWeeklyBoss);

/**
 * PATCH /api/tasks/:id/complete — Mark quest complete → XP + HP + stat engine
 * PATCH /api/tasks/:id/fail     — Mark quest failed  → HP penalty + streak reset
 * DELETE /api/tasks/:id         — Abandon a quest
 */
router.patch('/:id/complete', completeTask);
router.patch('/:id/fail', failTask);
router.delete('/:id', deleteTask);

module.exports = router;
