const { db, rtdb } = require('../config/firebase');
const { logger } = require('../config/logger');
const { xpForLevel, getLevelFromXP, totalXpForLevel } = require('../services/xpService');
const { getMaxHp } = require('../services/hpService');
const { ensureUserProfile } = require('../services/profileService');
const { getWeekKey } = require('../services/weekKey');

/**
 * GET /api/users/me
 * Returns full profile + computed stats
 */
const getMe = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const user = await ensureUserProfile({ uid, email: req.user.email });
    const totalXp = user.totalXp || 0;
    const level = getLevelFromXP(totalXp);
    const xpIntoLevel = Math.max(0, totalXp - totalXpForLevel(level));
    const xpToNextLevel = xpForLevel(level);
    const maxHp = getMaxHp(level);
    const weekKey = getWeekKey();
    const weeklyXp = user.weeklyXpKey === weekKey ? (user.weeklyXp || 0) : 0;

    res.json({
      ...user,
      level,
      totalXp,
      xp: xpIntoLevel,
      xpToNextLevel,
      maxHp,
      weeklyXp,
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
    const { stats, totalXp, streakDays, longestStreak, gold, achievements } = user;
    const computedLevel = getLevelFromXP(totalXp || 0);
    const xpIntoLevel = Math.max(0, (totalXp || 0) - totalXpForLevel(computedLevel));
    const maxHp = getMaxHp(computedLevel);

    // Fetch weekly XP from RTDB for leaderboard ranking (fallback to Firestore)
    const weekKey = getWeekKey();
    let weeklyXp = user.weeklyXpKey === weekKey ? (user.weeklyXp || 0) : 0;
    try {
      const snap = await rtdb.ref(`leaderboard/weekly/${weekKey}/${uid}`).get();
      if (snap.exists()) {
        weeklyXp = Math.max(weeklyXp, snap.val().xpEarned || 0);
      }
    } catch (_) { /* RTDB optional */ }

    // Fetch quest summary counts
    let activeQuests = 0;
    let completedQuests = 0;
    let failedQuests = 0;
    try {
      const taskSnap = await db.collection('tasks').where('userId', '==', uid).get();
      taskSnap.forEach(doc => {
        const t = doc.data();
        if (t.completed) completedQuests++;
        else if (t.failed) failedQuests++;
        else activeQuests++;
      });
    } catch (_) {}

    res.json({
      level: computedLevel,
      totalXp: totalXp || 0,
      xp: xpIntoLevel,
      xpToNextLevel: xpForLevel(computedLevel),
      maxHp,
      streakDays: streakDays || 0,
      longestStreak: longestStreak || 0,
      gold: gold || 0,
      weeklyXp,
      activeQuests,
      completedQuests,
      failedQuests,
      achievements: achievements || [],
      stats: stats || {},
    });
  } catch (error) {
    next(error);
  }
};

module.exports = { getMe, updateMe, getStats };
