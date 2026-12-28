const { db, rtdb } = require('../config/firebase');
const { getLevelFromXP, xpForLevel, totalXpForLevel } = require('./xpService');
const { logger } = require('../config/logger');
const { getWeekKey } = require('./weekKey');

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
    const weekKey = getWeekKey();
    const currentWeeklyXp = user.weeklyXpKey === weekKey ? (user.weeklyXp || 0) : 0;
    const newWeeklyXp = currentWeeklyXp + xpGained;
    await rtdb.ref(`leaderboard/weekly/${weekKey}/${uid}`).update({
      name: user.name,
      level: newLevel,
      xpEarned: newWeeklyXp,
      avatarUrl: user.avatarUrl || '',
    });

    // Track weekly XP separately
    transaction.update(userRef, { weeklyXp: newWeeklyXp, weeklyXpKey: weekKey });

    const leveledUp = newLevel > oldLevel;
    logger.info(`XP Update: uid=${uid} +${xpGained}XP | level ${oldLevel}→${newLevel}`);

    return { newLevel, newTotalXp, xpIntoLevel, xpToNextLevel, leveledUp, xpGained };
  });
};

module.exports = { updateUserXP };
