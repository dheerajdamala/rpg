const { db } = require('../config/firebase');
const { logger } = require('../config/logger');

/**
 * All available rewards and unlock conditions
 */
const REWARDS_CATALOG = {
  // Level unlocks
  level_5:  { type: 'item', itemId: 'chest_rare_01', message: 'Rare Chest unlocked at Level 5!' },
  level_10: { type: 'class', message: 'Class Specialization unlocked at Level 10!' },
  level_15: { type: 'feature', feature: 'outfit_ai', message: 'AI Outfit Creator unlocked at Level 15!' },
  level_20: { type: 'feature', feature: 'guild', message: 'Guild System unlocked at Level 20!' },

  // Streak rewards
  streak_7:  { type: 'gold', amount: 100, title: 'Consistent', message: '7-day streak! +100 Gold' },
  streak_14: { type: 'item', itemId: 'armor_silver_01', message: '14-day streak! Silver Armor unlocked!' },
  streak_30: { type: 'cosmetic', itemId: 'skin_legendary_flame', message: '30-day streak! Legendary Flame Skin!' },

  // Achievement rewards
  first_quest:  { type: 'item', itemId: 'sword_wooden', message: 'First Quest Complete! Wooden Sword earned!' },
  boss_slayer:  { type: 'item', itemId: 'sword_fire', message: 'Boss Slayer! Flame Sword earned!' },
};

/**
 * Check and grant level-up rewards
 */
const checkLevelRewards = async (uid, oldLevel, newLevel) => {
  const granted = [];

  for (let lvl = oldLevel + 1; lvl <= newLevel; lvl++) {
    const rewardKey = `level_${lvl}`;
    const reward = REWARDS_CATALOG[rewardKey];
    if (reward) {
      await grantReward(uid, rewardKey, reward);
      granted.push(reward);
    }
  }

  return granted;
};

/**
 * Check and grant streak milestone rewards
 */
const checkStreakRewards = async (uid, streak) => {
  const rewardKey = `streak_${streak}`;
  const reward = REWARDS_CATALOG[rewardKey];
  if (reward) {
    await grantReward(uid, rewardKey, reward);
    return reward;
  }
  return null;
};

/**
 * Grant achievement reward
 */
const grantAchievement = async (uid, achievementId) => {
  const reward = REWARDS_CATALOG[achievementId];
  if (!reward) return null;

  const userRef = db.collection('users').doc(uid);
  const userDoc = await userRef.get();
  const achievements = userDoc.data()?.achievements || [];

  if (!achievements.includes(achievementId)) {
    await grantReward(uid, achievementId, reward);
    await userRef.update({
      achievements: [...achievements, achievementId],
    });
    return reward;
  }
  return null;
};

/**
 * Internal: apply reward to user
 */
const grantReward = async (uid, rewardKey, reward) => {
  const userRef = db.collection('users').doc(uid);

  if (reward.type === 'item' || reward.type === 'cosmetic') {
    await db.collection('inventory').doc(uid).collection('items').doc(reward.itemId).set({
      id: reward.itemId,
      obtainedAt: new Date().toISOString(),
      source: rewardKey,
      isEquipped: false,
    });
  }

  if (reward.type === 'gold') {
    const userDoc = await userRef.get();
    await userRef.update({ gold: (userDoc.data()?.gold || 0) + reward.amount });
  }

  if (reward.type === 'feature') {
    await userRef.update({
      [`unlockedFeatures.${reward.feature}`]: true,
    });
  }

  if (reward.title) {
    await userRef.update({ title: reward.title });
  }

  logger.info(`🎁 Reward granted: uid=${uid} | reward=${rewardKey}`);
};

module.exports = { checkLevelRewards, checkStreakRewards, grantAchievement };
