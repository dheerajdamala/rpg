const express = require('express');
const router = express.Router();
const { getMe, updateMe, getStats } = require('../controllers/user.controller');

/**
 * GET /api/users/me
 * Full profile with computed level, XP, HP
 */
router.get('/me', getMe);

/**
 * PATCH /api/users/me
 * Update name, settings, avatarUrl
 */
router.patch('/me', updateMe);

/**
 * GET /api/users/me/stats
 * Detailed stat breakdown + streak + weekly XP
 */
router.get('/me/stats', getStats);

module.exports = router;
