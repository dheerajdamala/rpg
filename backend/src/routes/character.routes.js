const express = require('express');
const router = express.Router();
const {
  getCharacter,
  updateAvatar,
  updateCustomization,
  equipItem,
  equipUploadedOutfit,
  uploadOutfit,
} = require('../controllers/character.controller');

/**
 * GET  /api/character                  — Full character doc (avatar + outfit + customization)
 * PATCH /api/character/avatar          — Update Ready Player Me avatar URL
 * PATCH /api/character/customization   — Update skin tone, hair, body type, etc.
 * PATCH /api/character/equip           — Equip an inventory item to a slot
 * POST  /api/character/upload-outfit   — Upload clothing image → AI processing (Level 15+)
 */
router.get('/', getCharacter);
router.patch('/avatar', updateAvatar);
router.patch('/customization', updateCustomization);
router.patch('/equip', equipItem);
router.patch('/equip-uploaded-outfit', equipUploadedOutfit);
router.post('/upload-outfit', uploadOutfit);

module.exports = router;
