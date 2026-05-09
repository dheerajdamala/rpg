/**
 * HP ENGINE — Health penalty and recovery system
 */

const HP_PENALTY = {
  easy:   5,
  medium: 15,
  hard:   25,
  epic:   40,
};

const HP_RECOVERY = {
  task_complete:     5,   // Any task completed
  full_day_complete: 20,  // All daily tasks done
  streak_milestone:  30,  // Hit a streak milestone (7, 14, 30 days)
  boss_defeated:     25,  // Weekly boss beaten
};

/**
 * Max HP scales with level: base 100, +10 per 5 levels (max 200)
 */
const getMaxHp = (level) => {
  const bonus = Math.floor(level / 5) * 10;
  return Math.min(100 + bonus, 200);
};

/**
 * HP penalty for missing a task
 */
const getMissedHpPenalty = (difficulty) => {
  return HP_PENALTY[difficulty] || 15;
};

/**
 * Apply HP change with clamping to [0, maxHp]
 */
const applyHpChange = (currentHp, change, level) => {
  const maxHp = getMaxHp(level);
  return Math.max(0, Math.min(currentHp + change, maxHp));
};

/**
 * Check if user is in "Defeated" state (HP = 0)
 */
const isDefeated = (hp) => hp <= 0;

/**
 * Check if user is in danger zone
 */
const isDanger = (hp, level) => {
  const maxHp = getMaxHp(level);
  return hp / maxHp <= 0.3; // Below 30%
};

module.exports = {
  getMaxHp,
  getMissedHpPenalty,
  applyHpChange,
  isDefeated,
  isDanger,
  HP_RECOVERY,
};
