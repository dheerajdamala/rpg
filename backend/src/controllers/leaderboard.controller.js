const { rtdb, db } = require('../config/firebase');
const { logger } = require('../config/logger');

// ─── Helper ───────────────────────────────────────────────────────────────────

const getWeekKey = () => {
  const now = new Date();
  const jan1 = new Date(now.getFullYear(), 0, 1);
  const week = Math.ceil(((now - jan1) / 86400000 + jan1.getDay() + 1) / 7);
  return `${now.getFullYear()}_${week}`;
};

// ─── GET /api/leaderboard/weekly ──────────────────────────────────────────────

const getWeeklyLeaderboard = async (req, res, next) => {
  try {
    const weekKey = getWeekKey();
    const snap = await rtdb.ref(`leaderboard/weekly/${weekKey}`)
      .orderByChild('xpEarned')
      .limitToLast(50)
      .get();

    if (!snap.exists()) {
      return res.json({ leaderboard: [], week: weekKey });
    }

    // Convert object → sorted array (RTDB returns in ascending order, reverse for descending)
    const entries = [];
    snap.forEach(child => {
      entries.push({ uid: child.key, ...child.val() });
    });
    entries.reverse(); // highest XP first

    // Add rank position
    const ranked = entries.map((entry, index) => ({
      rank: index + 1,
      ...entry,
    }));

    res.json({ leaderboard: ranked, week: weekKey });
  } catch (error) {
    next(error);
  }
};

// ─── GET /api/leaderboard/alltime ─────────────────────────────────────────────

const getAllTimeLeaderboard = async (req, res, next) => {
  try {
    const snapshot = await db.collection('users')
      .orderBy('totalXp', 'desc')
      .limit(50)
      .get();

    const entries = snapshot.docs.map((doc, index) => {
      const user = doc.data();
      return {
        rank: index + 1,
        uid: doc.id,
        name: user.name,
        level: user.level || 1,
        totalXp: user.totalXp || 0,
        class: user.class || 'Adventurer',
        avatarUrl: user.avatarUrl || '',
        title: user.title || 'Adventurer',
      };
    });

    res.json({ leaderboard: entries });
  } catch (error) {
    next(error);
  }
};

// ─── GET /api/leaderboard/boss ────────────────────────────────────────────────

const getBossLeaderboard = async (req, res, next) => {
  try {
    const weekKey = getWeekKey();
    const bossId = `boss_week_${weekKey}`;
    const bossDoc = await db.collection('boss_events').doc(bossId).get();

    if (!bossDoc.exists) {
      return res.json({ boss: null, message: 'No active boss this week.' });
    }

    const boss = bossDoc.data();

    // Sort participants by damage dealt
    const participants = boss.participants || {};
    const sorted = Object.entries(participants)
      .map(([uid, damage]) => ({ uid, damage }))
      .sort((a, b) => b.damage - a.damage);

    // Get live HP from RTDB
    let liveHp = boss.hp;
    try {
      const snap = await rtdb.ref(`boss_events/${bossId}/hp`).get();
      if (snap.exists()) liveHp = snap.val();
    } catch (_) {}

    res.json({
      boss: {
        ...boss,
        currentHp: liveHp,
        percentHp: Math.round((liveHp / boss.hp) * 100),
      },
      topDamageDealer: sorted.slice(0, 10),
    });
  } catch (error) {
    next(error);
  }
};

// ─── GET /api/leaderboard/me/rank ─────────────────────────────────────────────

const getMyRank = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const weekKey = getWeekKey();

    // All-time rank (approximate via XP comparison)
    const userDoc = await db.collection('users').doc(uid).get();
    const user = userDoc.data();

    const higherXpCount = await db.collection('users')
      .where('totalXp', '>', user.totalXp || 0)
      .count()
      .get();

    const allTimeRank = higherXpCount.data().count + 1;

    // Weekly rank
    let weeklyRank = null;
    try {
      const weeklySnap = await rtdb.ref(`leaderboard/weekly/${weekKey}/${uid}`).get();
      const weeklyData = weeklySnap.exists() ? weeklySnap.val() : { xpEarned: 0 };

      const allWeeklySnap = await rtdb.ref(`leaderboard/weekly/${weekKey}`)
        .orderByChild('xpEarned')
        .get();

      let rank = 0;
      let total = 0;
      allWeeklySnap.forEach(child => {
        total++;
        if (child.val().xpEarned > (weeklyData.xpEarned || 0)) rank++;
      });
      weeklyRank = { rank: rank + 1, total };
    } catch (_) {}

    res.json({
      allTimeRank,
      weeklyRank,
      totalXp: user.totalXp || 0,
      level: user.level || 1,
    });
  } catch (error) {
    next(error);
  }
};

module.exports = { getWeeklyLeaderboard, getAllTimeLeaderboard, getBossLeaderboard, getMyRank };
