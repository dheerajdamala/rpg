const { db } = require('../config/firebase');
const { logger } = require('../config/logger');
const axios = require('axios');

const buildOutfitStats = (tags = []) => {
  const joined = tags.join(' ').toLowerCase();
  if (joined.includes('sport') || joined.includes('shoe')) return { STR: 2, DIS: 1 };
  if (joined.includes('formal')) return { SOC: 2, DIS: 1 };
  if (joined.includes('street')) return { SOC: 1, CRE: 2 };
  if (joined.includes('traditional') || joined.includes('fantasy')) return { CRE: 2, INT: 1 };
  return { CRE: 1, SOC: 1 };
};

const statKey = (key) => ({
  STR: 'strength',
  INT: 'intelligence',
  DIS: 'discipline',
  CRE: 'creativity',
  SOC: 'social',
}[key] || key);

// ─── GET /api/character ───────────────────────────────────────────────────────

const getCharacter = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const doc = await db.collection('characters').doc(uid).get();

    if (!doc.exists) {
      return res.status(404).json({ error: 'Character not found. Please register first.' });
    }

    res.json(doc.data());
  } catch (error) {
    next(error);
  }
};

// ─── PATCH /api/character/avatar ─────────────────────────────────────────────

const updateAvatar = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const { avatarUrl, rpmAvatarId } = req.body;

    if (!avatarUrl) {
      return res.status(400).json({ error: 'avatarUrl is required.' });
    }

    // Update both character doc and user profile
    const batch = db.batch();
    batch.update(db.collection('characters').doc(uid), {
      avatarUrl,
      ...(rpmAvatarId && { rpmAvatarId }),
    });
    batch.update(db.collection('users').doc(uid), { avatarUrl });

    await batch.commit();
    logger.info(`Avatar updated for ${uid}`);
    res.json({ message: 'Avatar updated!', avatarUrl });
  } catch (error) {
    next(error);
  }
};

// ─── PATCH /api/character/customization ──────────────────────────────────────

const updateCustomization = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const ALLOWED = ['skinTone', 'hairStyle', 'hairColor', 'eyeColor', 'bodyType', 'faceShape'];
    const updates = {};

    for (const key of ALLOWED) {
      if (req.body[key] !== undefined) {
        updates[`customization.${key}`] = req.body[key];
      }
    }

    if (Object.keys(updates).length === 0) {
      return res.status(400).json({ error: 'No valid customization fields provided.' });
    }

    await db.collection('characters').doc(uid).update(updates);
    res.json({ message: 'Customization saved!', updated: updates });
  } catch (error) {
    next(error);
  }
};

// ─── PATCH /api/character/equip ───────────────────────────────────────────────

const equipItem = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const { slot, itemId } = req.body; // slot: head | chest | legs | feet | weapon

    const VALID_SLOTS = ['head', 'chest', 'legs', 'feet', 'weapon'];
    if (!VALID_SLOTS.includes(slot)) {
      return res.status(400).json({ error: `Invalid slot. Use: ${VALID_SLOTS.join(', ')}` });
    }

    // Verify item is in user's inventory
    let itemData = null;
    if (itemId !== null) {
      const itemDoc = await db.collection('inventory').doc(uid).collection('items').doc(itemId).get();
      if (!itemDoc.exists) {
        return res.status(404).json({ error: 'Item not in your inventory.' });
      }
      itemData = itemDoc.data();
    }

    const charRef = db.collection('characters').doc(uid);
    const charDoc = await charRef.get();
    if (!charDoc.exists) {
      return res.status(404).json({ error: 'Character not found. Please register first.' });
    }
    const previousItemId = charDoc.data()?.equippedOutfit?.[slot] || null;
    const invCol = db.collection('inventory').doc(uid).collection('items');

    const batch = db.batch();
    batch.update(charRef, { [`equippedOutfit.${slot}`]: itemId || null });
    if (previousItemId && previousItemId !== itemId) {
      const prevRef = invCol.doc(previousItemId);
      const prevDoc = await prevRef.get();
      if (prevDoc.exists) {
        batch.update(prevRef, { isEquipped: false });
      }
    }
    if (itemId) {
      batch.update(invCol.doc(itemId), { isEquipped: true });
    }

    // Recompute stat bonuses cleanly when swapping items
    if (previousItemId !== itemId) {
      const userRef = db.collection('users').doc(uid);
      const userDoc = await userRef.get();
      if (userDoc.exists) {
        const stats = { ...(userDoc.data()?.stats || {}) };
        if (previousItemId) {
          const prevDoc = await invCol.doc(previousItemId).get();
          const prevBonus = prevDoc.exists ? (prevDoc.data()?.statsBonus || {}) : {};
          Object.entries(prevBonus).forEach(([key, value]) => {
            const normalized = statKey(key);
            stats[normalized] = Math.max(0, (stats[normalized] || 0) - Number(value || 0));
          });
        }
        const nextBonus = itemData?.statsBonus || {};
        Object.entries(nextBonus).forEach(([key, value]) => {
          const normalized = statKey(key);
          stats[normalized] = (stats[normalized] || 0) + Number(value || 0);
        });
        batch.update(userRef, { stats });
      }
    }

    await batch.commit();

    logger.info(`${uid} equipped ${itemId} in slot ${slot}`);
    res.json({ message: `Equipped ${itemId || 'nothing'} in ${slot} slot.` });
  } catch (error) {
    next(error);
  }
};

const equipUploadedOutfit = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const { outfitId } = req.body;
    if (!outfitId) {
      return res.status(400).json({ error: 'outfitId is required.' });
    }

    const charRef = db.collection('characters').doc(uid);
    const userRef = db.collection('users').doc(uid);
    const [charDoc, userDoc] = await Promise.all([charRef.get(), userRef.get()]);
    if (!charDoc.exists || !userDoc.exists) {
      return res.status(404).json({ error: 'Character or user profile not found.' });
    }
    const outfits = charDoc.data()?.uploadedOutfits || [];
    const char = charDoc.data() || {};
    const outfit = outfits.find(o => o.id === outfitId);
    if (!outfit) {
      return res.status(404).json({ error: 'Uploaded outfit not found.' });
    }

    const stats = { ...(userDoc.data()?.stats || {}) };
    const previous = outfits.find(o => o.id === char.equippedUploadedOutfit);
    Object.entries(previous?.statBoosts || {}).forEach(([key, value]) => {
      const normalized = statKey(key);
      stats[normalized] = Math.max(0, (stats[normalized] || 0) - Number(value || 0));
    });
    Object.entries(outfit.statBoosts || {}).forEach(([key, value]) => {
      const normalized = statKey(key);
      stats[normalized] = (stats[normalized] || 0) + Number(value || 0);
    });

    const batch = db.batch();
    batch.update(charRef, { equippedUploadedOutfit: outfitId });
    batch.update(userRef, { stats });
    await batch.commit();

    res.json({ message: 'Uploaded outfit equipped.', outfit, stats });
  } catch (error) {
    next(error);
  }
};

// ─── POST /api/character/upload-outfit ───────────────────────────────────────

const uploadOutfit = async (req, res, next) => {
  try {
    const uid = req.user.uid;

    const { imageBase64, imageName } = req.body;
    if (!imageBase64) {
      return res.status(400).json({ error: 'imageBase64 is required.' });
    }
    if (String(imageBase64).length > 8 * 1024 * 1024) {
      return res.status(413).json({ error: 'Image is too large. Please retake with lower resolution.' });
    }

    const AI_URL = process.env.AI_SERVICE_URL || 'http://localhost:8001';

    // Forward to AI microservice
    const aiResponse = await axios.post(`${AI_URL}/ai/outfit/extract`, {
      imageBase64,
      userId: uid,
    }, { timeout: 30000 });

    const { outfitId, description, imageUrl, textureUrl, tags = [] } = aiResponse.data;

    // Save to character's uploadedOutfits array
    const charRef = db.collection('characters').doc(uid);
    const charDoc = await charRef.get();
    if (!charDoc.exists) {
      return res.status(404).json({ error: 'Character not found. Please register first.' });
    }
    const existingOutfits = charDoc.data()?.uploadedOutfits || [];

    const newOutfit = {
      id: outfitId,
      name: imageName || `Outfit ${existingOutfits.length + 1}`,
      imageUrl: imageUrl || '',
      aiDescription: description || '',
      appliedTextureUrl: textureUrl || '',
      tags,
      statBoosts: buildOutfitStats(tags),
      createdAt: new Date().toISOString(),
    };

    await charRef.update({
      uploadedOutfits: [...existingOutfits, newOutfit],
    });

    logger.info(`Outfit uploaded for ${uid}: ${outfitId}`);
    res.status(201).json({ message: 'Outfit processed!', outfit: newOutfit });
  } catch (error) {
    if (error.code === 'ECONNREFUSED' || error.code === 'ENOTFOUND' || error.code === 'ECONNABORTED') {
      return res.status(503).json({ error: 'AI service unavailable. Please try again later.' });
    }
    next(error);
  }
};

module.exports = {
  getCharacter,
  updateAvatar,
  updateCustomization,
  equipItem,
  equipUploadedOutfit,
  uploadOutfit,
};
