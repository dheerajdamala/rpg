const cron = require('node-cron');
const { admin, db, rtdb } = require('../config/firebase');
const { logger } = require('../config/logger');
const { getMissedHpPenalty, applyHpChange, isDefeated, getMaxHp, HP_RECOVERY } = require('../services/hpService');
const { getLevelFromXP, xpForLevel, totalXpForLevel } = require('../services/xpService');
const { getWeekKey } = require('../services/weekKey');

// ─── Job 1: Midnight HP Penalty ───────────────────────────────────────────────
// Runs every day at 00:05 UTC
// Checks for incomplete, non-failed tasks whose dueDate is BEFORE today (overdue)

const runMidnightHpPenalty = async () => {
  logger.info('⚙️  [CRON] Running midnight HP penalty check...');

  const now = new Date();
  const todayStart = new Date(now);
  todayStart.setUTCHours(0, 0, 0, 0);

  try {
    // Find all incomplete, non-failed tasks that are past due (dueDate < todayStart)
    const snapshot = await db.collection('tasks')
      .where('completed', '==', false)
      .where('failed', '==', false)
      .where('dueDate', '<', todayStart.toISOString())
      .get();

    if (snapshot.empty) {
      logger.info('[CRON] No overdue tasks found.');
      return;
    }

    // Group tasks by user
    const userTasks = {};
    snapshot.docs.forEach(doc => {
      const task = doc.data();
      if (!userTasks[task.userId]) userTasks[task.userId] = [];
      userTasks[task.userId].push({ ref: doc.ref, ...task });
    });

    logger.info(`[CRON] Processing HP penalties for ${Object.keys(userTasks).length} users...`);

    for (const [uid, tasks] of Object.entries(userTasks)) {
      try {
        const userRef = db.collection('users').doc(uid);
        const userDoc = await userRef.get();

        if (!userDoc.exists) continue;
        const user = userDoc.data();

        let currentHp = user.hp || 100;
        const level = getLevelFromXP(user.totalXp || 0);
        let totalPenalty = 0;
        const batch = db.batch();

        // Apply penalty for each missed task, mark as failed
        for (const task of tasks) {
          const penalty = getMissedHpPenalty(task.difficulty);
          totalPenalty += penalty;
          currentHp = applyHpChange(currentHp, -penalty, level);

          batch.update(task.ref, {
            failed: true,
            failedAt: now.toISOString(),
            failReason: 'midnight_auto_fail',
          });
        }

        const defeated = isDefeated(currentHp);

        batch.update(userRef, {
          hp: currentHp,
          streakDays: 0, // Break streak for missing tasks
          ...(defeated && { defeatedAt: now.toISOString() }),
        });

        await batch.commit();

        // Sync to RTDB
        try {
          await rtdb.ref(`users/${uid}/hp`).set(currentHp);
        } catch (_) {}

        logger.info(
          `[CRON] ${uid} → -${totalPenalty} HP (${tasks.length} missed quests) | HP: ${currentHp}${defeated ? ' 💀 DEFEATED' : ''}`
        );

      } catch (userError) {
        logger.error(`[CRON] Error processing HP for ${uid}: ${userError.message}`);
      }
    }

    logger.info('[CRON] ✅ Midnight HP penalty complete.');
  } catch (error) {
    logger.error(`[CRON] HP penalty job failed: ${error.message}`);
  }
};

// ─── Job 2: Weekly Boss Cleanup ───────────────────────────────────────────────
// Runs every Monday at 00:01
// Resolves last week's boss (distribute rewards or apply XP penalty)

const runWeeklyBossResolution = async () => {
  logger.info('⚙️  [CRON] Running weekly boss resolution...');

  const now = new Date();
  const lastWeek = new Date(now);
  lastWeek.setDate(lastWeek.getDate() - 7);
  const lastWeekKey = getWeekKey(lastWeek);
  const bossId = `boss_week_${lastWeekKey}`;

  try {
    const bossRef = db.collection('boss_events').doc(bossId);
    const bossDoc = await bossRef.get();

    if (!bossDoc.exists) {
      logger.info(`[CRON] No boss found for week ${lastWeekKey}`);
      return;
    }

    const boss = bossDoc.data();
    if (boss.resolved) {
      logger.info('[CRON] Boss already resolved.');
      return;
    }

    // Get live HP from RTDB
    let currentHp = boss.currentHp;
    try {
      const snap = await rtdb.ref(`boss_events/${bossId}/hp`).get();
      if (snap.exists()) currentHp = snap.val();
    } catch (_) {}

    const bossDefeated = currentHp <= 0;
    logger.info(`[CRON] Boss "${boss.name}" — HP: ${currentHp}/${boss.hp} → ${bossDefeated ? '✅ DEFEATED' : '❌ SURVIVED'}`);

    const participants = boss.participants || {};
    const participantUids = Object.keys(participants);

    if (bossDefeated) {
      // Distribute rewards proportionally
      const totalDamage = Object.values(participants).reduce((a, b) => a + b, 0) || 1;

      for (const uid of participantUids) {
        try {
          const userRef = db.collection('users').doc(uid);
          const userDoc = await userRef.get();
          if (!userDoc.exists) continue;

          const user = userDoc.data();
          const contribution = participants[uid] / totalDamage;
          const xpReward = Math.round(boss.reward.xp * contribution);
          const goldReward = Math.round(boss.reward.gold * contribution);
          const newTotalXp = (user.totalXp || 0) + xpReward;
          const newLevel = getLevelFromXP(newTotalXp);
          const xpIntoLevel = Math.max(0, newTotalXp - totalXpForLevel(newLevel));
          const newHp = applyHpChange(user.hp || 100, HP_RECOVERY.boss_defeated, newLevel);

          await userRef.update({
            totalXp: newTotalXp,
            xp: xpIntoLevel,
            xpToNextLevel: xpForLevel(newLevel),
            level: newLevel,
            maxHp: getMaxHp(newLevel),
            hp: newHp,
            gold: admin.firestore.FieldValue.increment(goldReward),
            achievements: admin.firestore.FieldValue.arrayUnion(`boss_slayer_${lastWeekKey}`),
          });

          logger.info(`[CRON] Rewarded ${uid}: +${xpReward} XP, +${goldReward}g`);
        } catch (e) {
          logger.error(`[CRON] Failed to reward ${uid}: ${e.message}`);
        }
      }
    } else {
      // Boss survived — penalize all participants
      for (const uid of participantUids) {
        try {
          const userRef = db.collection('users').doc(uid);
          const userDoc = await userRef.get();
          if (!userDoc.exists) continue;

          const user = userDoc.data();
          const penaltyXp = 100;
          const newTotalXp = Math.max(0, (user.totalXp || 0) - penaltyXp);
          const newLevel = getLevelFromXP(newTotalXp);
          const xpIntoLevel = Math.max(0, newTotalXp - totalXpForLevel(newLevel));

          await userRef.update({
            totalXp: newTotalXp,
            xp: xpIntoLevel,
            xpToNextLevel: xpForLevel(newLevel),
            level: newLevel,
            maxHp: getMaxHp(newLevel),
          });
        } catch (e) {
          logger.error(`[CRON] Failed to penalize ${uid}: ${e.message}`);
        }
      }
    }

    // Mark boss as resolved
    await bossRef.update({ resolved: true, bossDefeated, resolvedAt: now.toISOString() });
    logger.info('[CRON] ✅ Weekly boss resolution complete.');
  } catch (error) {
    logger.error(`[CRON] Boss resolution failed: ${error.message}`);
  }
};

// ─── Job 3: Weekly Leaderboard Reset ─────────────────────────────────────────
// Runs every Monday at 00:10
// Purges leaderboard entries older than 4 weeks to keep RTDB lean

const runWeeklyLeaderboardCleanup = async () => {
  logger.info('⚙️  [CRON] Running leaderboard cleanup...');

  const now = new Date();
  const jan1 = new Date(now.getFullYear(), 0, 1);
  const currentWeek = Math.ceil(((now - jan1) / 86400000 + jan1.getDay() + 1) / 7);

  // Remove entries older than 4 weeks
  for (let i = 5; i <= 8; i++) {
    const oldWeek = currentWeek - i;
    if (oldWeek < 1) continue;
    const oldKey = `${now.getFullYear()}_${oldWeek}`;
    try {
      await rtdb.ref(`leaderboard/weekly/${oldKey}`).remove();
      logger.info(`[CRON] Removed old leaderboard: ${oldKey}`);
    } catch (_) {}
  }

  logger.info('[CRON] ✅ Leaderboard cleanup complete.');
};

// ─── Register All Jobs ────────────────────────────────────────────────────────

const startCronJobs = () => {
  // Every day at 00:05
  cron.schedule('5 0 * * *', runMidnightHpPenalty, {
    timezone: 'UTC',
  });

  // Every Monday at 00:01 — boss resolution
  cron.schedule('1 0 * * 1', runWeeklyBossResolution, {
    timezone: 'UTC',
  });

  // Every Monday at 00:10 — leaderboard cleanup
  cron.schedule('10 0 * * 1', runWeeklyLeaderboardCleanup, {
    timezone: 'UTC',
  });

  logger.info('✅ Cron jobs registered: HP penalty (daily), Boss resolution (weekly), Leaderboard cleanup (weekly)');
};

module.exports = { startCronJobs, runMidnightHpPenalty, runWeeklyBossResolution };
