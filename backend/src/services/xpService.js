/**
 * XP ENGINE — Core formula for all XP calculations
 */

const XP_TABLE = {
  easy:   50,
  medium: 150,
  hard:   300,
  epic:   600,
};

const CATEGORY_MULTIPLIER = {
  fitness:  1.2,
  study:    1.3,
  social:   1.1,
  creative: 1.2,
  chore:    1.0,
};

const STAT_MAP = {
  fitness:  { primary: 'strength',     secondary: 'discipline' },
  study:    { primary: 'intelligence', secondary: 'discipline' },
  creative: { primary: 'creativity',   secondary: 'intelligence' },
  social:   { primary: 'social',       secondary: 'creativity' },
  chore:    { primary: 'discipline',   secondary: 'strength' },
};

/**
 * Calculate XP earned from completing a task
 * @param {string} difficulty - easy | medium | hard | epic
 * @param {string} category   - fitness | study | social | creative | chore
 * @param {number} streak     - current streak in days
 * @returns {number} finalXP
 */
const calculateXP = (difficulty, category, streak = 0) => {
  const baseXP = XP_TABLE[difficulty] || 50;
  const categoryMult = CATEGORY_MULTIPLIER[category] || 1.0;
  const streakBonus = 1.0 + (Math.min(streak, 30) * 0.01); // Max +30%
  return Math.round(baseXP * categoryMult * streakBonus);
};

/**
 * Calculate XP required to reach a given level
 * Formula: 500 * N^1.5
 * @param {number} level
 * @returns {number} xpRequired
 */
const xpForLevel = (level) => {
  return Math.round(500 * Math.pow(level, 1.5));
};

/**
 * Calculate total XP needed from level 1 to given level
 */
const totalXpForLevel = (level) => {
  let total = 0;
  for (let i = 1; i < level; i++) {
    total += xpForLevel(i);
  }
  return total;
};

/**
 * Determine level from total accumulated XP
 * @param {number} totalXp
 * @returns {number} level
 */
const getLevelFromXP = (totalXp) => {
  let level = 1;
  let accumulated = 0;
  while (true) {
    const needed = xpForLevel(level);
    if (accumulated + needed > totalXp) break;
    accumulated += needed;
    level++;
    if (level > 100) break; // cap at level 100
  }
  return level;
};

/**
 * Get stat bonuses from completing a task
 * @param {string} category
 * @returns {{ primary: string, secondary: string, primaryGain: number, secondaryGain: number }}
 */
const getStatGains = (category) => {
  const map = STAT_MAP[category] || STAT_MAP.chore;
  return {
    primary: map.primary,
    secondary: map.secondary,
    primaryGain: 2,
    secondaryGain: 1,
  };
};

/**
 * Gold reward for task
 */
const calculateGold = (difficulty) => {
  const goldTable = { easy: 10, medium: 25, hard: 50, epic: 100 };
  return goldTable[difficulty] || 10;
};

module.exports = {
  calculateXP,
  xpForLevel,
  totalXpForLevel,
  getLevelFromXP,
  getStatGains,
  calculateGold,
};
