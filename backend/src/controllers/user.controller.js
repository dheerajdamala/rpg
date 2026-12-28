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
    const ALLOWED_CLASSES = ['Adventurer', 'Knight', 'Barbarian', 'Mage', 'Rogue'];
    const updates = {};

    if (req.body.name !== undefined) {
      const cleanName = String(req.body.name).trim();
      if (cleanName.length < 2 || cleanName.length > 30) {
        return res.status(400).json({ error: 'Hero name must be 2–30 characters.' });
      }
      updates.name = cleanName;
    }

    if (req.body.class !== undefined) {
      const cleanClass = String(req.body.class).trim();
      if (!ALLOWED_CLASSES.includes(cleanClass)) {
        return res.status(400).json({ error: `Invalid class. Use: ${ALLOWED_CLASSES.join(', ')}` });
      }
      updates.class = cleanClass;
    }

    if (req.body.avatarUrl !== undefined) {
      const avatarUrl = String(req.body.avatarUrl || '');
      if (avatarUrl.length > 600000) {
        return res.status(400).json({ error: 'Profile image is too large. Please pick a smaller photo.' });
      }
      updates.avatarUrl = avatarUrl;
    }

    if (req.body.settings !== undefined && typeof req.body.settings === 'object') {
      updates.settings = req.body.settings;
    }

    if (Object.keys(updates).length === 0) {
      return res.status(400).json({ error: 'No valid fields to update.' });
    }

    await ensureUserProfile({ uid, email: req.user.email });
    await db.collection('users').doc(uid).update(updates);

    // Keep leaderboard profile name/avatar synced
    if (updates.name || updates.avatarUrl !== undefined) {
      try {
        const weekKey = getWeekKey();
        const lbRef = rtdb.ref(`leaderboard/weekly/${weekKey}/${uid}`);
        const snap = await lbRef.get();
        if (snap.exists()) {
          await lbRef.update({
            ...(updates.name && { name: updates.name }),
            ...(updates.avatarUrl !== undefined && { avatarUrl: updates.avatarUrl }),
          });
        }
      } catch (_) {}
    }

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
