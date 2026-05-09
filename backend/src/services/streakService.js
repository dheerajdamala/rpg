const { db } = require('../config/firebase');
const { logger } = require('../config/logger');

const STREAK_MILESTONES = [3, 7, 14, 30, 60, 100];

/**
 * Update user streak after completing all daily tasks
 */
const updateStreak = async (uid) => {
  const userRef = db.collection('users').doc(uid);

  return db.runTransaction(async (transaction) => {
    const userDoc = await transaction.get(userRef);
    if (!userDoc.exists) throw new Error('User not found');

    const user = userDoc.data();
    const today = new Date().toISOString().split('T')[0]; // YYYY-MM-DD
    const lastActive = user.lastActiveDate;

    let newStreak = user.streakDays || 0;
    let hitMilestone = false;

    if (lastActive === today) {
      // Already counted today
      return { streak: newStreak, hitMilestone: false };
    }

    const yesterday = new Date();
    yesterday.setDate(yesterday.getDate() - 1);
    const yesterdayStr = yesterday.toISOString().split('T')[0];

    if (lastActive === yesterdayStr) {
      newStreak += 1; // Consecutive day
    } else {
      newStreak = 1; // Streak broken — reset
    }

    hitMilestone = STREAK_MILESTONES.includes(newStreak);

    transaction.update(userRef, {
      streakDays: newStreak,
      lastActiveDate: today,
      longestStreak: Math.max(user.longestStreak || 0, newStreak),
    });

    if (hitMilestone) {
      logger.info(`🔥 Streak milestone: uid=${uid} hit ${newStreak} days!`);
    }

    return { streak: newStreak, hitMilestone, milestone: hitMilestone ? newStreak : null };
  });
};

/**
 * Break streak if user missed a day (called by cron job)
 */
const checkAndBreakStreak = async (uid) => {
  const userRef = db.collection('users').doc(uid);
  const userDoc = await userRef.get();
  if (!userDoc.exists) return;

  const user = userDoc.data();
  const today = new Date().toISOString().split('T')[0];
  const yesterday = new Date();
  yesterday.setDate(yesterday.getDate() - 1);
  const yesterdayStr = yesterday.toISOString().split('T')[0];

  // If last active was not today or yesterday — streak broken
  if (user.lastActiveDate !== today && user.lastActiveDate !== yesterdayStr) {
    await userRef.update({ streakDays: 0 });
    logger.info(`💔 Streak broken: uid=${uid}`);
    return true;
  }
  return false;
};

module.exports = { updateStreak, checkAndBreakStreak };
