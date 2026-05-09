const { db, rtdb } = require('../config/firebase');
const { getLevelFromXP, xpForLevel, totalXpForLevel } = require('./xpService');
const { logger } = require('../config/logger');

/**
 * Update user's XP and level in Firestore + RTDB (real-time)
 */
const updateUserXP = async (uid, xpGained, goldGained = 0) => {
  const userRef = db.collection('users').doc(uid);

  return db.runTransaction(async (transaction) => {
    const userDoc = await transaction.get(userRef);
    if (!userDoc.exists) throw new Error('User not found');

    const user = userDoc.data();
    const oldTotalXp = user.totalXp || 0;
    const newTotalXp = oldTotalXp + xpGained;
    const newLevel = getLevelFromXP(newTotalXp);
    const oldLevel = user.level || 1;

    // XP within current level
    const xpAtCurrentLevel = totalXpForLevel(newLevel);
    const xpIntoLevel = newTotalXp - xpAtCurrentLevel;
    const xpToNextLevel = xpForLevel(newLevel);

    const updates = {
      totalXp: newTotalXp,
      xp: xpIntoLevel,
      xpToNextLevel,
      level: newLevel,
      gold: (user.gold || 0) + goldGained,
    };

    transaction.update(userRef, updates);

    // Sync to RTDB for real-time display
    await rtdb.ref(`users/${uid}`).update({
      xp: xpIntoLevel,
      totalXp: newTotalXp,
      level: newLevel,
      xpToNextLevel,
    });

    // Update weekly leaderboard in RTDB
    const now = new Date();
    const weekKey = `${now.getFullYear()}_W${getWeekNumber(now)}`;
    await rtdb.ref(`leaderboard/weekly/${weekKey}/${uid}`).update({
      name: user.name,
      level: newLevel,
      xpEarned: (user.weeklyXp || 0) + xpGained,
      avatarUrl: user.avatarUrl || '',
    });

    // Track weekly XP separately
    transaction.update(userRef, { weeklyXp: (user.weeklyXp || 0) + xpGained });

    const leveledUp = newLevel > oldLevel;
    logger.info(`XP Update: uid=${uid} +${xpGained}XP | level ${oldLevel}→${newLevel}`);

    return { newLevel, newTotalXp, xpIntoLevel, xpToNextLevel, leveledUp, xpGained };
  });
};

const getWeekNumber = (date) => {
  const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
  const dayNum = d.getUTCDay() || 7;
  d.setUTCDate(d.getUTCDate() + 4 - dayNum);
  const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
  return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
};

module.exports = { updateUserXP };
