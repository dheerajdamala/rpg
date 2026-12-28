const { db } = require('../config/firebase');
const { logger } = require('../config/logger');
const { ensureUserProfile } = require('../services/profileService');

// Item shop catalog (expandable)
const SHOP_CATALOG = {
  'helm_iron': {
    id: 'helm_iron', name: 'Iron Helm', type: 'armor', rarity: 'common',
    slot: 'head', description: 'Sturdy iron protection.',
    iconUrl: 'https://placehold.co/512x512/1d2118/e0bd63.png?text=IRON%0AHELM',
    statsBonus: { strength: 2 }, price: 100, unlockLevel: 1,
  },
  'chest_leather': {
    id: 'chest_leather', name: 'Leather Chestplate', type: 'armor', rarity: 'common',
    slot: 'chest', description: 'Light but durable.',
    iconUrl: 'https://placehold.co/512x512/2b1f16/e0bd63.png?text=LEATHER%0ACHEST',
    statsBonus: { discipline: 2 }, price: 150, unlockLevel: 1,
  },
  'boots_swift': {
    id: 'boots_swift', name: 'Swift Boots', type: 'armor', rarity: 'uncommon',
    slot: 'feet', description: '+Speed in the field.',
    iconUrl: 'https://placehold.co/512x512/10231e/38e58c.png?text=SWIFT%0ABOOTS',
    statsBonus: { strength: 1, social: 1 }, price: 200, unlockLevel: 3,
  },
  'sword_iron': {
    id: 'sword_iron', name: 'Iron Sword', type: 'weapon', rarity: 'uncommon',
    slot: 'weapon', description: 'A reliable blade.',
    iconUrl: 'https://icons.iconarchive.com/icons/chanut/role-playing/128/Sword-icon.png',
    statsBonus: { strength: 3 }, price: 250, unlockLevel: 3,
  },
  'tome_wisdom': {
    id: 'tome_wisdom', name: 'Tome of Wisdom', type: 'weapon', rarity: 'rare',
    slot: 'weapon', description: 'Grants ancient knowledge.',
    iconUrl: 'https://placehold.co/512x512/15182d/bba676.png?text=WISDOM%0ATOME',
    statsBonus: { intelligence: 5 }, price: 400, unlockLevel: 5,
  },
  'robe_scholar': {
    id: 'robe_scholar', name: 'Scholar\'s Robe', type: 'armor', rarity: 'rare',
    slot: 'chest', description: 'Favored by academics.',
    iconUrl: 'https://placehold.co/512x512/1e1530/bba676.png?text=SCHOLAR%0AROBE',
    statsBonus: { intelligence: 4, creativity: 2 }, price: 500, unlockLevel: 7,
  },
  'crown_discipline': {
    id: 'crown_discipline', name: 'Crown of Discipline', type: 'armor', rarity: 'epic',
    slot: 'head', description: 'Only the focused may wear this.',
    iconUrl: 'https://placehold.co/512x512/2f2010/e0bd63.png?text=DISCIPLINE%0ACROWN',
    statsBonus: { discipline: 8 }, price: 1000, unlockLevel: 10,
  },
  'sword_fire': {
    id: 'sword_fire', name: 'Flame Sword', type: 'weapon', rarity: 'legendary',
    slot: 'weapon', description: 'Forged in dragon fire.',
    iconUrl: 'https://placehold.co/512x512/300d07/ff9f1c.png?text=FLAME%0ASWORD',
    statsBonus: { strength: 10 }, price: 2000, unlockLevel: 15,
  },
};

// ─── GET /api/inventory ───────────────────────────────────────────────────────

const getInventory = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const snapshot = await db.collection('inventory').doc(uid).collection('items').get();
    const items = snapshot.docs.map(d => d.data());
    res.json({ items, count: items.length });
  } catch (error) {
    next(error);
  }
};

// ─── GET /api/inventory/shop ──────────────────────────────────────────────────

const getShop = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const user = await ensureUserProfile({ uid, email: req.user.email });
    const userLevel = user.level || 1;

    // Filter items user can afford/unlock, mark owned & equipped
    const ownedSnap = await db.collection('inventory').doc(uid).collection('items').get();
    const ownedMap = new Map(ownedSnap.docs.map(d => [d.id, d.data()]));

    const catalogItems = Object.values(SHOP_CATALOG).map(item => {
      const ownedData = ownedMap.get(item.id);
      return {
        ...item,
        owned: Boolean(ownedData),
        isEquipped: Boolean(ownedData?.isEquipped),
        affordable: user.gold >= item.price,
        locked: userLevel < item.unlockLevel,
      };
    });

    // Also include owned starter/reward items not listed in the shop catalog
    for (const [ownedId, ownedData] of ownedMap.entries()) {
      if (!SHOP_CATALOG[ownedId]) {
        catalogItems.unshift({
          id: ownedData.id || ownedId,
          name: ownedData.name || ownedId,
          type: ownedData.type || 'misc',
          rarity: ownedData.rarity || 'common',
          slot: ownedData.slot || ownedData.type || 'weapon',
          description: ownedData.description || 'Special reward item.',
          iconUrl: ownedData.iconUrl || '',
          statsBonus: ownedData.statsBonus || {},
          price: 0,
          unlockLevel: 1,
          owned: true,
          isEquipped: Boolean(ownedData.isEquipped),
          affordable: true,
          locked: false,
        });
      }
    }

    res.json({ items: catalogItems, userGold: user.gold });
  } catch (error) {
    next(error);
  }
};

// ─── POST /api/inventory/purchase ────────────────────────────────────────────

const purchaseItem = async (req, res, next) => {
  try {
    const uid = req.user.uid;
    const { itemId } = req.body;

    if (!itemId || !SHOP_CATALOG[itemId]) {
      return res.status(404).json({ error: 'Item not found in shop.' });
    }

    const item = SHOP_CATALOG[itemId];
    const userRef = db.collection('users').doc(uid);
    const inventoryRef = db.collection('inventory').doc(uid).collection('items').doc(itemId);
    await ensureUserProfile({ uid, email: req.user.email });

    // Atomic transaction prevents double-buy races and negative gold
    const result = await db.runTransaction(async (tx) => {
      const [userDoc, existingItem] = await Promise.all([
        tx.get(userRef),
        tx.get(inventoryRef),
      ]);
      if (!userDoc.exists) {
        return { status: 404, error: 'User profile not found.' };
      }
      const user = userDoc.data();
      const userLevel = user.level || 1;
      if (userLevel < item.unlockLevel) {
        return {
          status: 403,
          error: `Requires Level ${item.unlockLevel}. You are Level ${userLevel}.`,
        };
      }
      if (existingItem.exists) {
        return { status: 409, error: 'You already own this item.' };
      }
      const currentGold = user.gold || 0;
      if (currentGold < item.price) {
        return {
          status: 400,
          error: `Not enough gold. Need ${item.price}g, you have ${currentGold}g.`,
        };
      }

      const remainingGold = currentGold - item.price;
      tx.update(userRef, { gold: remainingGold });
      tx.set(inventoryRef, {
        ...item,
        isEquipped: false,
        obtainedAt: new Date().toISOString(),
        source: 'shop',
      });
      return { status: 200, remainingGold };
    });

    if (result.error) {
      return res.status(result.status).json({ error: result.error });
    }

    logger.info(`${uid} purchased ${item.name} for ${item.price}g`);
    res.json({
      message: `🛒 Purchased ${item.name}!`,
      item,
      remainingGold: result.remainingGold,
    });
  } catch (error) {
    next(error);
  }
};

module.exports = { getInventory, getShop, purchaseItem };
