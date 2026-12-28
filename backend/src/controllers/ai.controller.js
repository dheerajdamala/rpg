const axios = require('axios');
const { db } = require('../config/firebase');
const { logger } = require('../config/logger');
const { ensureUserProfile } = require('../services/profileService');

const AI_URL = process.env.AI_SERVICE_URL || 'http://localhost:8001';
const AI_TIMEOUT = 20000;

const buildOutfitStats = (tags = []) => {
  const joined = tags.join(' ').toLowerCase();
  if (joined.includes('sport') || joined.includes('shoe')) return { STR: 2, DIS: 1 };
  if (joined.includes('formal')) return { SOC: 2, DIS: 1 };
  if (joined.includes('street')) return { SOC: 1, CRE: 2 };
  if (joined.includes('traditional') || joined.includes('fantasy')) return { CRE: 2, INT: 1 };
  return { CRE: 1, SOC: 1 };
};

// ─── POST /api/ai/suggest ─────────────────────────────────────────────────────

const suggestTasks = async (req, res, next) => {
  try {
    const uid = req.user.uid;

    const user = await ensureUserProfile({ uid, email: req.user.email });

    // Get last 30 days of task history
    const thirtyDaysAgo = new Date();
    thirtyDaysAgo.setDate(thirtyDaysAgo.getDate() - 30);

    const taskSnap = await db.collection('tasks')
      .where('userId', '==', uid)
      .where('createdAt', '>=', thirtyDaysAgo.toISOString())
      .limit(100)
      .get();

    const recentTasks = taskSnap.docs.map(d => ({
      title: d.data().title,
      category: d.data().category,
      difficulty: d.data().difficulty,
      completed: d.data().completed,
    }));

    const payload = {
      userId: uid,
      stats: user.stats,
      level: user.level || 1,
      streakDays: user.streakDays || 0,
      class: user.class || 'Adventurer',
      recentTasks,
    };

    const response = await axios.post(`${AI_URL}/ai/tasks/suggest`, payload, {
      timeout: AI_TIMEOUT,
    });

    const suggestions = response.data.suggestions || [];

    // Cache for 24h
    await db.collection('users').doc(uid).update({
      aiSuggestions: suggestions,
      aiSuggestionsAt: new Date().toISOString(),
    });

    logger.info(`AI task suggestions generated for ${uid}`);
    res.json({ suggestions });
  } catch (error) {
    if (error.code === 'ECONNREFUSED' || error.code === 'ENOTFOUND') {
      logger.warn('AI service unreachable, returning fallback suggestions');
      return res.json({
        suggestions: [
          { title: '30-minute workout', category: 'fitness', difficulty: 'medium', description: 'Boost your Strength stat.' },
          { title: 'Read for 20 minutes', category: 'study', difficulty: 'easy', description: 'Grow your Intelligence.' },
          { title: 'Meditate for 10 minutes', category: 'creative', difficulty: 'easy', description: 'Improve Creativity.' },
          { title: 'Call a friend', category: 'social', difficulty: 'easy', description: 'Level up your Social stat.' },
          { title: 'Tidy your workspace', category: 'chore', difficulty: 'easy', description: 'Build Discipline.' },
        ],
        fallback: true,
      });
    }
    next(error);
  }
};

// ─── POST /api/ai/behavior ────────────────────────────────────────────────────

const analyzeBehavior = async (req, res, next) => {
  try {
    const uid = req.user.uid;

    // Check weekly report cache
    const user = await ensureUserProfile({ uid, email: req.user.email });

    if (user.behaviorReport && user.behaviorReportAt) {
      const age = Date.now() - new Date(user.behaviorReportAt).getTime();
      if (age < 7 * 24 * 60 * 60 * 1000) { // 7 day cache
        return res.json({ report: user.behaviorReport, cached: true });
      }
    }

    // Fetch 30-day task data
    const thirtyDaysAgo = new Date();
    thirtyDaysAgo.setDate(thirtyDaysAgo.getDate() - 30);

    const taskSnap = await db.collection('tasks')
      .where('userId', '==', uid)
      .where('createdAt', '>=', thirtyDaysAgo.toISOString())
      .get();

    const tasks = taskSnap.docs.map(d => d.data());

    const response = await axios.post(`${AI_URL}/ai/behavior/analyze`, {
      userId: uid,
      stats: user.stats,
      level: user.level || 1,
      streakDays: user.streakDays || 0,
      longestStreak: user.longestStreak || 0,
      tasks,
    }, { timeout: AI_TIMEOUT });

    const report = response.data.report || '';

    // Cache report
    await db.collection('users').doc(uid).update({
      behaviorReport: report,
      behaviorReportAt: new Date().toISOString(),
    });

    logger.info(`Behavior analysis generated for ${uid}`);
    res.json({ report, cached: false });
  } catch (error) {
    if (error.code === 'ECONNREFUSED' || error.code === 'ENOTFOUND' || error.code === 'ECONNABORTED') {
      return res.status(503).json({ error: 'AI service unavailable. Please try again later.' });
    }
    next(error);
  }
};

// ─── POST /api/ai/outfit ──────────────────────────────────────────────────────

const processOutfit = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const { imageBase64 } = req.body;

    if (!imageBase64) {
      return res.status(400).json({ error: 'imageBase64 is required.' });
    }

    const response = await axios.post(`${AI_URL}/ai/outfit/extract`, {
      imageBase64,
      userId: uid,
    }, { timeout: 30000 });

    const tags = response.data.tags || [];
    res.json({
      ...response.data,
      outfit_type: tags[0] || 'Uploaded Outfit',
      stat_boosts: buildOutfitStats(tags),
    });
  } catch (error) {
    if (error.code === 'ECONNREFUSED' || error.code === 'ENOTFOUND' || error.code === 'ECONNABORTED') {
      return res.status(503).json({ error: 'AI service unavailable.' });
    }
    next(error);
  }
};

module.exports = { suggestTasks, analyzeBehavior, processOutfit };
