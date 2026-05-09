const { db } = require('../config/firebase');
const { xpForLevel, getLevelFromXP } = require('./xpService');
const { getMaxHp } = require('./hpService');

const starterUser = (uid, email = '', name = '') => ({
  id: uid,
  name: name || email?.split('@')[0] || 'Adventurer',
  email: email || '',
  createdAt: new Date().toISOString(),
  class: 'Adventurer',
  level: 1,
  totalXp: 0,
  xp: 0,
  xpToNextLevel: 500,
  hp: 100,
  maxHp: 100,
  gold: 50,
  streakDays: 0,
  longestStreak: 0,
  lastActiveDate: null,
  weeklyXp: 0,
  stats: {
    strength: 5,
    intelligence: 5,
    discipline: 5,
    creativity: 5,
    social: 5,
  },
  achievements: ['new_hero'],
  title: 'Adventurer',
  avatarUrl: '',
  unlockedFeatures: {},
});

const starterCharacter = (uid) => ({
  userId: uid,
  avatarUrl: '',
  rpmAvatarId: '',
  customization: {
    skinTone: '#F5D0A9',
    hairStyle: 'default',
    hairColor: '#2C1810',
    eyeColor: '#4A90D9',
    bodyType: 'average',
    faceShape: 'oval',
  },
  equippedOutfit: {
    head: null,
    chest: null,
    legs: null,
    feet: null,
    weapon: null,
  },
  uploadedOutfits: [],
});

const ensureUserProfile = async ({ uid, email = '', name = '' }) => {
  const userRef = db.collection('users').doc(uid);
  const doc = await userRef.get();

  if (!doc.exists) {
    const user = starterUser(uid, email, name);
    const batch = db.batch();
    batch.set(userRef, user);
    batch.set(db.collection('characters').doc(uid), starterCharacter(uid));
    batch.set(
      db.collection('inventory').doc(uid).collection('items').doc('sword_wooden'),
      {
        id: 'sword_wooden',
        name: 'Wooden Sword',
        type: 'weapon',
        rarity: 'common',
        slot: 'weapon',
        description: 'Every hero starts somewhere.',
        iconUrl: '',
        statsBonus: { strength: 1 },
        isEquipped: false,
        obtainedAt: new Date().toISOString(),
        source: 'starter',
      },
    );
    await batch.commit();
    return user;
  }

  const user = doc.data();
  const level = getLevelFromXP(user.totalXp || 0);
  return {
    ...user,
    level,
    xpToNextLevel: xpForLevel(level),
    maxHp: getMaxHp(level),
  };
};

module.exports = { ensureUserProfile };
