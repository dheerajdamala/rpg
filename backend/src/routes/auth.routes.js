const express = require('express');
const router = express.Router();
const { db } = require('../config/firebase');
const { logger } = require('../config/logger');
const { verifyToken } = require('../middleware/auth');

/**
 * POST /api/auth/register
 * Called after Firebase signup to create user game profile
 */
router.post('/register', verifyToken, async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const email = req.user.email || req.body.email || '';
    const name = String(req.body.name || '').trim() || email.split('@')[0] || 'Adventurer';

    const userRef = db.collection('users').doc(uid);
    const existing = await userRef.get();
    if (existing.exists) {
      return res.status(409).json({ error: 'User profile already exists' });
    }

    const newUser = {
      id: uid,
      name,
      email: email || '',
      createdAt: new Date().toISOString(),
      class: 'Adventurer',
      level: 1,
      totalXp: 0,
      xp: 0,
      xpToNextLevel: 500,
      hp: 100,
      maxHp: 100,
      gold: 50, // Starting gold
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
    };

    await userRef.set(newUser);

    // Create character doc
    await db.collection('characters').doc(uid).set({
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
        head: null, chest: null, legs: null, feet: null, weapon: null,
      },
      uploadedOutfits: [],
    });

    // Grant starter sword
    await db.collection('inventory').doc(uid).collection('items').doc('sword_wooden').set({
      id: 'sword_wooden',
      name: 'Wooden Sword',
      type: 'weapon',
      slot: 'weapon',
      rarity: 'common',
      description: 'Every hero starts somewhere.',
      iconUrl: '',
      statsBonus: { strength: 1 },
      isEquipped: false,
      obtainedAt: new Date().toISOString(),
      source: 'starter',
    });

    logger.info(`New hero registered: ${uid} (${name})`);
    res.status(201).json({ message: 'Hero profile created!', user: newUser });
  } catch (error) {
    next(error);
  }
});

module.exports = router;
