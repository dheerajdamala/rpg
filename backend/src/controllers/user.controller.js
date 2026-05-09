const { db, rtdb } = require('../config/firebase');
const { logger } = require('../config/logger');
const { xpForLevel, getLevelFromXP } = require('../services/xpService');
const { getMaxHp } = require('../services/hpService');
const { ensureUserProfile } = require('../services/profileService');

/**
 * GET /api/users/me
 * Returns full profile + computed stats
 */
const getMe = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const user = await ensureUserProfile({ uid, email: req.user.email });
    const level = getLevelFromXP(user.totalXp || 0);
    const xpToNextLevel = xpForLevel(level);
    const maxHp = getMaxHp(level);

    res.json({
      ...user,
      level,
      xpToNextLevel,
      maxHp,
    });
  } catch (error) {
    next(error);
  }
};

/**
 * PATCH /api/users/me
 * Update user settings (name, notifications, theme, etc.)
 */
const updateMe = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const ALLOWED_FIELDS = ['name', 'settings', 'avatarUrl'];
    const updates = {};

    for (const field of ALLOWED_FIELDS) {
      if (req.body[field] !== undefined) {
        updates[field] = req.body[field];
      }
    }

    if (Object.keys(updates).length === 0) {
      return res.status(400).json({ error: 'No valid fields to update.' });
    }

    await db.collection('users').doc(uid).update(updates);
    logger.info(`User ${uid} updated profile fields: ${Object.keys(updates).join(', ')}`);
    res.json({ message: 'Profile updated.', updated: updates });
  } catch (error) {
    next(error);
  }
};

/**
 * GET /api/users/me/stats
 * Returns detailed stat breakdown
 */
const getStats = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const user = await ensureUserProfile({ uid, email: req.user.email });
    const { stats, level, totalXp, streakDays, longestStreak, gold, achievements } = user;
    const computedLevel = getLevelFromXP(totalXp || 0);
    const maxHp = getMaxHp(computedLevel);

    // Fetch weekly XP from RTDB for leaderboard ranking
    let weeklyXp = 0;
    try {
      const weekKey = getWeekKey();
      const snap = await rtdb.ref(`leaderboard/weekly/${weekKey}/${uid}`).get();
      if (snap.exists()) {
        weeklyXp = snap.val().xpEarned || 0;
      }
    } catch (_) { /* RTDB optional */ }

    res.json({
      level: computedLevel,
      totalXp: totalXp || 0,
      xpToNextLevel: xpForLevel(computedLevel),
      maxHp,
      streakDays: streakDays || 0,
      longestStreak: longestStreak || 0,
      gold: gold || 0,
      weeklyXp,
      achievements: achievements || [],
      stats: stats || {},
    });
  } catch (error) {
    next(error);
  }
};

// Helper: current ISO week key e.g. "2026_18"
const getWeekKey = () => {
  const now = new Date();
  const jan1 = new Date(now.getFullYear(), 0, 1);
  const week = Math.ceil(((now - jan1) / 86400000 + jan1.getDay() + 1) / 7);
  return `${now.getFullYear()}_${week}`;
};

module.exports = { getMe, updateMe, getStats };
