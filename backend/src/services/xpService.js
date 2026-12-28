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

/**
 * Smart effort verifier — stops users from marking trivial chores as "hard"/"epic"
 * for free XP and HP. Returns { difficulty, wasAdjusted, reason }.
 */
const TRIVIAL_PATTERNS = /\b(drink water|hydrate|brush|teeth|wake up|get up|make bed|stretch|blink|breathe|eat|lunch|dinner|breakfast|check email|check phone|reply|text|shower|bath|sleep|nap|sit|stand|rest|log in|open app|take pill|vitamins)\b/i;
const HIGH_EFFORT_PATTERNS = /\b(1\s*h|1\.5\s*h|2\s*h|3\s*h|hour|hours|5k|10k|half marathon|marathon|exam|thesis|ship|launch|deploy|build|finish|complete project|deep work|full body|leg day|sprint|research paper|presentation|interview|demo|milestone|deadline|100\s*push|200\s*push|50\s*pages|chapter)\b/i;
const MEDIUM_EFFORT_PATTERNS = /\b(workout|gym|run|jog|swim|cycle|study|read|practice|code|write|draw|paint|cook|clean room|laundry|groceries|meeting|meditate|yoga|20\s*min|30\s*min|45\s*min|call|volunteer)\b/i;

const DIFF_ORDER = ['easy', 'medium', 'hard', 'epic'];

const assessDifficulty = (title = '', description = '', requested = 'medium') => {
  const safeReq = DIFF_ORDER.includes(requested) ? requested : 'medium';
  const combined = `${title} ${description}`.trim();

  let maxAllowed = 'epic';
  let reason = null;

  if (TRIVIAL_PATTERNS.test(combined) && !HIGH_EFFORT_PATTERNS.test(combined)) {
    maxAllowed = 'easy';
    reason = 'Quick daily habit capped at Easy for fair play.';
  } else if (combined.length < 10 && !HIGH_EFFORT_PATTERNS.test(combined)) {
    maxAllowed = 'medium';
    reason = 'Short title capped at Medium — add details for Hard/Epic.';
  } else if (!HIGH_EFFORT_PATTERNS.test(combined)) {
    if (safeReq === 'epic') {
      maxAllowed = 'hard';
      reason = 'Epic quests require clear milestone scope (e.g. hours, project, exam).';
    } else if (safeReq === 'hard' && !MEDIUM_EFFORT_PATTERNS.test(combined)) {
      maxAllowed = 'medium';
      reason = 'Adjusted to Medium — describe effort/duration to unlock Hard.';
    }
  }

  const reqIdx = DIFF_ORDER.indexOf(safeReq);
  const maxIdx = DIFF_ORDER.indexOf(maxAllowed);
  if (reqIdx > maxIdx) {
    return { difficulty: maxAllowed, wasAdjusted: true, reason };
  }
  return { difficulty: safeReq, wasAdjusted: false, reason: null };
};

/**
 * Balanced HP recovery by quest difficulty (prevents easy-quest HP farming).
 */
const HP_RECOVERY_BY_DIFFICULTY = {
  easy: 0,
  medium: 3,
  hard: 6,
  epic: 10,
};

module.exports = {
  calculateXP,
  xpForLevel,
  totalXpForLevel,
  getLevelFromXP,
  getStatGains,
  calculateGold,
  assessDifficulty,
  HP_RECOVERY_BY_DIFFICULTY,
};
