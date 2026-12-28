const { v4: uuidv4 } = require('uuid');
const { db, rtdb } = require('../config/firebase');
const { logger } = require('../config/logger');
const {
  calculateXP, calculateGold, getStatGains,
  getLevelFromXP, xpForLevel,
} = require('../services/xpService');
const {
  getMissedHpPenalty, applyHpChange, isDefeated, HP_RECOVERY, getMaxHp,
} = require('../services/hpService');
const { updateStreak } = require('../services/streakService');
const { checkLevelRewards, checkStreakRewards } = require('../services/rewardService');
const { ensureUserProfile } = require('../services/profileService');

// ─── Helpers ─────────────────────────────────────────────────────────────────

const getWeekKey = () => {
  const now = new Date();
  const jan1 = new Date(now.getFullYear(), 0, 1);
  const week = Math.ceil(((now - jan1) / 86400000 + jan1.getDay() + 1) / 7);
  return `${now.getFullYear()}_${week}`;
};

// ─── GET /api/tasks ───────────────────────────────────────────────────────────

const getTasks = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const { filter = 'all' } = req.query; // today | week | all

    let query = db.collection('tasks').where('userId', '==', uid);

    if (filter === 'today') {
      const today = new Date();
      today.setHours(0, 0, 0, 0);
      const tomorrow = new Date(today);
      tomorrow.setDate(tomorrow.getDate() + 1);
      query = query
        .where('dueDate', '>=', today.toISOString())
        .where('dueDate', '<', tomorrow.toISOString());
    } else if (filter === 'week') {
      const monday = new Date();
      monday.setDate(monday.getDate() - monday.getDay() + 1);
      monday.setHours(0, 0, 0, 0);
      query = query.where('dueDate', '>=', monday.toISOString());
    }

    const snapshot = await query.get();
    const tasks = snapshot.docs
      .map(d => d.data())
      .sort((a, b) => String(a.dueDate || '').localeCompare(String(b.dueDate || '')));
    res.json({ tasks, count: tasks.length });
  } catch (error) {
    next(error);
  }
};

// ─── POST /api/tasks ──────────────────────────────────────────────────────────

const createTask = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const {
      title, description = '', category = 'chore',
      difficulty = 'medium', dueDate, isRecurring = false,
      recurringPattern = null, isWeeklyBoss = false,
    } = req.body;

    if (!title) {
      return res.status(400).json({ error: 'Task title is required.' });
    }

    const validCategories = ['fitness', 'study', 'social', 'creative', 'chore'];
    const validDifficulties = ['easy', 'medium', 'hard', 'epic'];

    if (!validCategories.includes(category)) {
      return res.status(400).json({ error: `Invalid category. Use: ${validCategories.join(', ')}` });
    }
    if (!validDifficulties.includes(difficulty)) {
      return res.status(400).json({ error: `Invalid difficulty. Use: ${validDifficulties.join(', ')}` });
    }

    const user = await ensureUserProfile({ uid, email: req.user.email });
    const xpReward = calculateXP(difficulty, category, user.streakDays || 0);
    const goldReward = calculateGold(difficulty);
    const hpPenalty = getMissedHpPenalty(difficulty);

    const taskId = uuidv4();
    const task = {
      id: taskId,
      userId: uid,
      title,
      description,
      category,
      difficulty,
      xpReward,
      goldReward,
      hpPenalty,
      statAffected: getStatGains(category).primary,
      statBonus: 2,
      dueDate: dueDate || new Date().toISOString(),
      isRecurring,
      recurringPattern,
      completed: false,
      completedAt: null,
      failed: false,
      failedAt: null,
      createdAt: new Date().toISOString(),
      isWeeklyBoss,
      bossData: null,
    };

    await db.collection('tasks').doc(taskId).set(task);
    logger.info(`Quest created: "${title}" [${difficulty}/${category}] for ${uid}`);
    res.status(201).json({ message: 'Quest created!', task });
  } catch (error) {
    next(error);
  }
};

// ─── PATCH /api/tasks/:id/complete ───────────────────────────────────────────

const completeTask = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const { id } = req.params;

    const taskRef = db.collection('tasks').doc(id);
    const taskDoc = await taskRef.get();

    if (!taskDoc.exists) {
      return res.status(404).json({ error: 'Quest not found.' });
    }

    const task = taskDoc.data();
    if (task.userId !== uid) {
      return res.status(403).json({ error: 'Not your quest.' });
    }
    if (task.completed || task.failed) {
      return res.status(409).json({ error: 'Quest already resolved.' });
    }

    const userRef = db.collection('users').doc(uid);
    const user = await ensureUserProfile({ uid, email: req.user.email });

    // Streak update (async — reads/writes Firestore inside a transaction)
    const streakResult = await updateStreak(uid);
    const newStreak = streakResult.streak;
    const milestoneBonusHp = streakResult.hitMilestone;
    const streakBroken = false; // streak only breaks on fail/midnight job

    // XP calculation
    const xpEarned = calculateXP(task.difficulty, task.category, newStreak);
    const goldEarned = calculateGold(task.difficulty);
    const statGains = getStatGains(task.category);

    const newTotalXp = (user.totalXp || 0) + xpEarned;
    const oldLevel = getLevelFromXP(user.totalXp || 0);
    const newLevel = getLevelFromXP(newTotalXp);
    const leveledUp = newLevel > oldLevel;

    // HP recovery
    const newMaxHp = getMaxHp(newLevel);
    let hpChange = HP_RECOVERY.task_complete;
    if (milestoneBonusHp) hpChange += HP_RECOVERY.streak_milestone;
    const newHp = applyHpChange(user.hp || 100, hpChange, newLevel);

    // Stat updates
    const newStats = { ...user.stats };
    newStats[statGains.primary] = (newStats[statGains.primary] || 0) + statGains.primaryGain;
    newStats[statGains.secondary] = (newStats[statGains.secondary] || 0) + statGains.secondaryGain;

    // Reward check — level-up rewards + streak milestone rewards
    const levelRewards = newLevel > (user.level || 1)
      ? await checkLevelRewards(uid, user.level || 1, newLevel)
      : [];
    const streakReward = milestoneBonusHp
      ? await checkStreakRewards(uid, newStreak)
      : null;
    const newRewards = [
      ...levelRewards.map(r => r.message),
      ...(streakReward ? [streakReward.message] : []),
    ];

    // Batch write
    const batch = db.batch();

    batch.update(taskRef, {
      completed: true,
      completedAt: new Date().toISOString(),
    });

    batch.update(userRef, {
      totalXp: newTotalXp,
      xp: newTotalXp,
      xpToNextLevel: xpForLevel(newLevel),
      level: newLevel,
      hp: newHp,
      maxHp: newMaxHp,
      gold: (user.gold || 0) + goldEarned,
      streakDays: newStreak,
      longestStreak: Math.max(user.longestStreak || 0, newStreak),
      lastActiveDate: new Date().toDateString(),
      stats: newStats,
      ...(newRewards.length > 0 && {
        achievements: [...(user.achievements || []), ...newRewards],
      }),
    });

    await batch.commit();

    // Write to Firebase Realtime DB for live leaderboard
    const weekKey = getWeekKey();
    try {
      await rtdb.ref(`users/${uid}/xp`).set(newTotalXp);
      await rtdb.ref(`users/${uid}/hp`).set(newHp);
      await rtdb.ref(`leaderboard/weekly/${weekKey}/${uid}`).set({
        name: user.name,
        xpEarned: (user.weeklyXp || 0) + xpEarned,
        level: newLevel,
        avatarUrl: user.avatarUrl || '',
      });
    } catch (_) { /* RTDB optional, don't block */ }

    logger.info(`Quest completed: ${id} by ${uid} | +${xpEarned} XP | Level ${newLevel}`);

    res.json({
      message: '⚔️ Quest complete! XP earned!',
      xpEarned,
      goldEarned,
      newLevel,
      leveledUp,
      newHp,
      newStreak,
      streakBroken,
      statGains,
      newRewards,
    });
  } catch (error) {
    next(error);
  }
};

// ─── PATCH /api/tasks/:id/fail ────────────────────────────────────────────────

const failTask = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const { id } = req.params;

    const taskRef = db.collection('tasks').doc(id);
    const taskDoc = await taskRef.get();

    if (!taskDoc.exists) {
      return res.status(404).json({ error: 'Quest not found.' });
    }

    const task = taskDoc.data();
    if (task.userId !== uid) {
      return res.status(403).json({ error: 'Not your quest.' });
    }
    if (task.failed || task.completed) {
      return res.status(409).json({ error: 'Quest already resolved.' });
    }

    const userRef = db.collection('users').doc(uid);
    const user = await ensureUserProfile({ uid, email: req.user.email });

    const hpPenalty = getMissedHpPenalty(task.difficulty);
    const newHp = applyHpChange(user.hp || 100, -hpPenalty, user.level || 1);
    const defeated = isDefeated(newHp);

    const batch = db.batch();

    batch.update(taskRef, {
      failed: true,
      failedAt: new Date().toISOString(),
    });

    batch.update(userRef, {
      hp: newHp,
      streakDays: 0, // Failing a task breaks the streak
      lastActiveDate: user.lastActiveDate,
    });

    await batch.commit();

    // RTDB update
    try {
      await rtdb.ref(`users/${uid}/hp`).set(newHp);
    } catch (_) {}

    logger.info(`Quest failed: ${id} by ${uid} | -${hpPenalty} HP | HP: ${newHp}`);

    res.json({
      message: defeated
        ? '💀 You have been defeated! Complete the recovery quest to continue.'
        : `❌ Quest failed. -${hpPenalty} HP`,
      hpLost: hpPenalty,
      newHp,
      defeated,
    });
  } catch (error) {
    next(error);
  }
};

// ─── DELETE /api/tasks/:id ────────────────────────────────────────────────────

const deleteTask = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const { id } = req.params;

    const taskRef = db.collection('tasks').doc(id);
    const taskDoc = await taskRef.get();

    if (!taskDoc.exists) {
      return res.status(404).json({ error: 'Quest not found.' });
    }
    if (taskDoc.data().userId !== uid) {
      return res.status(403).json({ error: 'Not your quest.' });
    }

    await taskRef.delete();
    res.json({ message: 'Quest abandoned.' });
  } catch (error) {
    next(error);
  }
};

// ─── GET /api/tasks/suggestions ──────────────────────────────────────────────

const getAiSuggestions = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    // Check if cached suggestions exist (stored in user doc)
    const user = await ensureUserProfile({ uid, email: req.user.email });

    // Return cached if fresh (within 24h)
    if (user.aiSuggestions && user.aiSuggestionsAt) {
      const cacheAge = Date.now() - new Date(user.aiSuggestionsAt).getTime();
      if (cacheAge < 24 * 60 * 60 * 1000) {
        return res.json({ suggestions: user.aiSuggestions, cached: true });
      }
    }

    // Proxy to AI microservice
    const axios = require('axios');
    const AI_URL = process.env.AI_SERVICE_URL || 'http://localhost:8001';
    const response = await axios.post(`${AI_URL}/ai/tasks/suggest`, {
      userId: uid,
      stats: user.stats,
      level: user.level,
      streakDays: user.streakDays,
    }, { timeout: 15000 });

    const suggestions = response.data.suggestions || [];

    // Cache in Firestore
    await db.collection('users').doc(uid).update({
      aiSuggestions: suggestions,
      aiSuggestionsAt: new Date().toISOString(),
    });

    res.json({ suggestions, cached: false });
  } catch (error) {
    // If AI service is down, return generic suggestions
    if (error.code === 'ECONNREFUSED' || error.code === 'ENOTFOUND') {
      return res.json({
        suggestions: [
          { title: '30-minute workout', category: 'fitness', difficulty: 'medium' },
          { title: 'Read for 20 minutes', category: 'study', difficulty: 'easy' },
          { title: 'Clean your workspace', category: 'chore', difficulty: 'easy' },
        ],
        cached: false,
        fallback: true,
      });
    }
    next(error);
  }
};

// ─── POST /api/tasks/generate-boss ───────────────────────────────────────────

const generateWeeklyBoss = async (req, res, next) => {
  try {
    const uid = req.user.uid;

    // Count participants (users active this week)
    const weekKey = getWeekKey();
    const [year, week] = weekKey.split('_');

    let participantCount = 10; // default estimate
    try {
      const snap = await rtdb.ref(`leaderboard/weekly/${weekKey}`).get();
      if (snap.exists()) {
        participantCount = Object.keys(snap.val()).length;
      }
    } catch (_) {}

    const bossHp = 50 * Math.max(participantCount, 1);
    const bossId = `boss_week_${weekKey}`;

    const bosses = [
      { name: 'The Procrastination Dragon', desc: 'Complete 20 tasks this week' },
      { name: 'The Distraction Demon',      desc: 'Stay focused: complete 3 study tasks' },
      { name: 'The Laziness Lich',          desc: 'Do a workout every day for 5 days' },
      { name: 'The Chaos Hydra',            desc: 'Complete tasks in all 5 categories' },
    ];

    const boss = bosses[parseInt(week) % bosses.length];

    const bossDoc = await db.collection('boss_events').doc(bossId).get();
    if (bossDoc.exists) {
      return res.json({ message: 'Boss already exists this week.', boss: bossDoc.data() });
    }

    const endsAt = new Date();
    endsAt.setDate(endsAt.getDate() + (7 - endsAt.getDay())); // next Sunday
    endsAt.setHours(23, 59, 59, 999);

    const bossData = {
      id: bossId,
      name: boss.name,
      description: boss.desc,
      hp: bossHp,
      currentHp: bossHp,
      week: parseInt(week),
      year: parseInt(year),
      reward: { xp: 1000, gold: 500, item: 'inv_sword_fire' },
      participants: {},
      endsAt: endsAt.toISOString(),
      createdBy: uid,
    };

    await db.collection('boss_events').doc(bossId).set(bossData);

    // Mirror to RTDB for live HP tracking
    try {
      await rtdb.ref(`boss_events/${bossId}/hp`).set(bossHp);
    } catch (_) {}

    logger.info(`Weekly boss generated: ${boss.name} [${bossHp} HP]`);
    res.status(201).json({ message: '🐉 Boss event created!', boss: bossData });
  } catch (error) {
    next(error);
  }
};

module.exports = {
  getTasks,
  createTask,
  completeTask,
  failTask,
  deleteTask,
  getAiSuggestions,
  generateWeeklyBoss,
};
