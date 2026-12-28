/**
 * Shared week-key helper used by tasks, users, leaderboard, levels, and cron jobs.
 * Format: "YYYY_W" (matches existing RTDB/Firestore boss & leaderboard keys).
 */
const getWeekKey = (date = new Date()) => {
  const jan1 = new Date(date.getFullYear(), 0, 1);
  const week = Math.ceil(((date - jan1) / 86400000 + jan1.getDay() + 1) / 7);
  return `${date.getFullYear()}_${week}`;
};

module.exports = { getWeekKey };
