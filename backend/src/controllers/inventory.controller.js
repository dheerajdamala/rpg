const { db } = require('../config/firebase');
const { logger } = require('../config/logger');
const { ensureUserProfile } = require('../services/profileService');

// Expanded 24-item RPG catalog across all 5 slots & 5 rarities.
// `modelPart` maps directly to real toggleable 3D gear nodes inside our KayKit hero GLBs.
const SHOP_CATALOG = {
  // ── WEAPONS (8) ────────────────────────────────────────────────────────────
  sword_iron: {
    id: 'sword_iron', name: 'Iron Broadsword', type: 'weapon', rarity: 'uncommon',
    slot: 'weapon', modelPart: '1H_Sword',
    description: 'Balanced steel blade forged for frontline knights.',
    statsBonus: { strength: 3 }, price: 180, unlockLevel: 1,
  },
  greatsword_steel: {
    id: 'greatsword_steel', name: 'Claymore of Resolve', type: 'weapon', rarity: 'rare',
    slot: 'weapon', modelPart: '2H_Sword',
    description: 'Heavy two-handed greatsword favoring relentless focus.',
    statsBonus: { strength: 6, discipline: 2 }, price: 420, unlockLevel: 4,
  },
  axe_raider: {
    id: 'axe_raider', name: 'Raider Handaxe', type: 'weapon', rarity: 'common',
    slot: 'weapon', modelPart: '1H_Axe',
    description: 'Brutal iron axe built for quick morning victories.',
    statsBonus: { strength: 2 }, price: 110, unlockLevel: 1,
  },
  axe_warlord: {
    id: 'axe_warlord', name: 'Warlord Greataxe', type: 'weapon', rarity: 'epic',
    slot: 'weapon', modelPart: '2H_Axe',
    description: 'Massive crescent blade feared in weekly raids.',
    statsBonus: { strength: 9, discipline: 3 }, price: 950, unlockLevel: 8,
  },
  wand_apprentice: {
    id: 'wand_apprentice', name: 'Oak Arcanist Wand', type: 'weapon', rarity: 'common',
    slot: 'weapon', modelPart: '1H_Wand',
    description: 'Channels study streaks into crisp focus.',
    statsBonus: { intelligence: 2, creativity: 1 }, price: 120, unlockLevel: 1,
  },
  tome_wisdom: {
    id: 'tome_wisdom', name: 'Tome of Wisdom', type: 'weapon', rarity: 'rare',
    slot: 'weapon', modelPart: 'Spellbook',
    description: 'Ancient grimoire bound in gold filigree.',
    statsBonus: { intelligence: 5, creativity: 2 }, price: 380, unlockLevel: 3,
  },
  staff_archmage: {
    id: 'staff_archmage', name: 'Staff of Clarity', type: 'weapon', rarity: 'epic',
    slot: 'weapon', modelPart: '2H_Staff',
    description: 'Carried by scholars who conquer deep work.',
    statsBonus: { intelligence: 8, discipline: 4 }, price: 920, unlockLevel: 9,
  },
  crossbow_scout: {
    id: 'crossbow_scout', name: 'Shadow Crossbow', type: 'weapon', rarity: 'rare',
    slot: 'weapon', modelPart: '2H_Crossbow',
    description: 'Pinpoint precision for ambitious deadlines.',
    statsBonus: { discipline: 5, creativity: 3 }, price: 460, unlockLevel: 5,
  },
  dagger_shadow: {
    id: 'dagger_shadow', name: 'Nightblade Dagger', type: 'weapon', rarity: 'uncommon',
    slot: 'weapon', modelPart: 'Knife',
    description: 'Swift blade for nimble task execution.',
    statsBonus: { discipline: 2, social: 2 }, price: 220, unlockLevel: 2,
  },
  sword_fire: {
    id: 'sword_fire', name: 'Flame Sword', type: 'weapon', rarity: 'legendary',
    slot: 'weapon', modelPart: '2H_Sword',
    description: 'Forged in dragon fire. Peak raid damage.',
    statsBonus: { strength: 12, discipline: 5 }, price: 2000, unlockLevel: 12,
  },

  // ── HEADGEAR (4) ───────────────────────────────────────────────────────────
  helm_iron: {
    id: 'helm_iron', name: 'Iron Helm', type: 'armor', rarity: 'common',
    slot: 'head', modelPart: 'Knight_Helmet',
    description: 'Sturdy hammered steel protection.',
    statsBonus: { strength: 2, discipline: 1 }, price: 100, unlockLevel: 1,
  },
  hat_mage: {
    id: 'hat_mage', name: 'Starlight Brim Hat', type: 'armor', rarity: 'uncommon',
    slot: 'head', modelPart: 'Mage_Hat',
    description: 'Woven for quiet, uninterrupted focus.',
    statsBonus: { intelligence: 3, creativity: 1 }, price: 240, unlockLevel: 2,
  },
  helm_barbarian: {
    id: 'helm_barbarian', name: 'Horned Warhelm', type: 'armor', rarity: 'rare',
    slot: 'head', modelPart: 'Barbarian_Hat',
    description: 'Spurs courage through tough gym sessions.',
    statsBonus: { strength: 4, discipline: 2 }, price: 450, unlockLevel: 5,
  },
  crown_discipline: {
    id: 'crown_discipline', name: 'Crown of Discipline', type: 'armor', rarity: 'epic',
    slot: 'head', modelPart: 'Knight_Helmet',
    description: 'Only heroes with iron habits may wear this.',
    statsBonus: { discipline: 8, social: 3 }, price: 1000, unlockLevel: 10,
  },

  // ── CHEST / CAPES (4) ──────────────────────────────────────────────────────
  chest_leather: {
    id: 'chest_leather', name: 'Leather Brigandine', type: 'armor', rarity: 'common',
    slot: 'chest', modelPart: 'Knight_Cape',
    description: 'Light, durable daily adventurer armor.',
    statsBonus: { discipline: 2 }, price: 150, unlockLevel: 1,
  },
  robe_scholar: {
    id: 'robe_scholar', name: "Scholar's Cloak", type: 'armor', rarity: 'rare',
    slot: 'chest', modelPart: 'Mage_Cape',
    description: 'Favored by dedicated readers and builders.',
    statsBonus: { intelligence: 4, creativity: 3 }, price: 480, unlockLevel: 6,
  },
  cape_vanguard: {
    id: 'cape_vanguard', name: 'Crimson Vanguard Cape', type: 'armor', rarity: 'epic',
    slot: 'chest', modelPart: 'Knight_Cape',
    description: 'Signals unwavering streak mastery.',
    statsBonus: { strength: 4, social: 4, discipline: 3 }, price: 880, unlockLevel: 8,
  },
  aegis_plate: {
    id: 'aegis_plate', name: 'Sovereign Mantle', type: 'armor', rarity: 'legendary',
    slot: 'chest', modelPart: 'Knight_Cape',
    description: 'Gilded battle mantle of top leaderboard champions.',
    statsBonus: { strength: 6, discipline: 6, social: 6 }, price: 2200, unlockLevel: 14,
  },

  // ── OFFHAND / LEGS (3) ─────────────────────────────────────────────────────
  shield_round: {
    id: 'shield_round', name: 'Oak Round Shield', type: 'armor', rarity: 'common',
    slot: 'legs', modelPart: 'Round_Shield',
    description: 'Deflects distractions and protects HP.',
    statsBonus: { discipline: 2, strength: 1 }, price: 130, unlockLevel: 1,
  },
  shield_badge: {
    id: 'shield_badge', name: 'Crested Heater Shield', type: 'armor', rarity: 'rare',
    slot: 'legs', modelPart: 'Badge_Shield',
    description: 'Emblazoned kite shield earned by steady raiders.',
    statsBonus: { discipline: 4, social: 2 }, price: 390, unlockLevel: 4,
  },
  shield_spike: {
    id: 'shield_spike', name: 'Obsidian Spike Shield', type: 'armor', rarity: 'epic',
    slot: 'legs', modelPart: 'Spike_Shield',
    description: 'Turns every missed temptation back into resolve.',
    statsBonus: { strength: 5, discipline: 5 }, price: 850, unlockLevel: 9,
  },

  // ── FEET / BOOTS (3) ───────────────────────────────────────────────────────
  boots_scout: {
    id: 'boots_scout', name: 'Trailblazer Boots', type: 'armor', rarity: 'common',
    slot: 'feet', modelPart: '',
    description: 'Sturdy boots for daily walks and errands.',
    statsBonus: { strength: 1, discipline: 1 }, price: 90, unlockLevel: 1,
  },
  boots_swift: {
    id: 'boots_swift', name: 'Swift Ranger Boots', type: 'armor', rarity: 'uncommon',
    slot: 'feet', modelPart: '',
    description: 'Lightweight emerald leather for rapid momentum.',
    statsBonus: { strength: 2, social: 2 }, price: 210, unlockLevel: 3,
  },
  greaves_titan: {
    id: 'greaves_titan', name: 'Titan Greaves', type: 'armor', rarity: 'legendary',
    slot: 'feet', modelPart: '',
    description: 'Unshakable footing through every epic quest.',
    statsBonus: { strength: 7, discipline: 7 }, price: 1850, unlockLevel: 13,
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

    const ownedSnap = await db.collection('inventory').doc(uid).collection('items').get();
    const ownedMap = new Map(ownedSnap.docs.map(d => [d.id, d.data()]));

    const catalogItems = Object.values(SHOP_CATALOG).map(item => {
      const ownedData = ownedMap.get(item.id);
      return {
        ...item,
        iconUrl: '',
        owned: Boolean(ownedData),
        isEquipped: Boolean(ownedData?.isEquipped),
        affordable: (user.gold || 0) >= item.price,
        locked: userLevel < item.unlockLevel,
      };
    });

    // Include starter/reward items not listed in the shop catalog
    for (const [ownedId, ownedData] of ownedMap.entries()) {
      if (!SHOP_CATALOG[ownedId]) {
        catalogItems.unshift({
          id: ownedData.id || ownedId,
          name: ownedData.name || ownedId,
          type: ownedData.type || 'weapon',
          rarity: ownedData.rarity || 'common',
          slot: ownedData.slot || 'weapon',
          modelPart: ownedData.modelPart || '1H_Sword',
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

    res.json({ items: catalogItems, userGold: user.gold || 0 });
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
      message: `Purchased ${item.name}!`,
      item,
      remainingGold: result.remainingGold,
    });
  } catch (error) {
    next(error);
  }
};

module.exports = { getInventory, getShop, purchaseItem, SHOP_CATALOG };
