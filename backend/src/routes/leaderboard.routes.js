const express = require('express');
const router = express.Router();
const {
  getWeeklyLeaderboard,
  getAllTimeLeaderboard,
  getBossLeaderboard,
  getMyRank,
} = require('../controllers/leaderboard.controller');

/**
 * GET /api/leaderboard/weekly   — Top 50 players this week (Firebase RTDB, live XP)
 * GET /api/leaderboard/alltime  — Top 50 all-time (Firestore total XP)
 * GET /api/leaderboard/boss     — Active weekly boss + top damage dealers
 * GET /api/leaderboard/me/rank  — Current user's rank (weekly + all-time)
 */
router.get('/weekly', getWeeklyLeaderboard);
router.get('/alltime', getAllTimeLeaderboard);
router.get('/boss', getBossLeaderboard);
router.get('/me/rank', getMyRank);

module.exports = router;
