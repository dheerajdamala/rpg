const express = require('express');
const router = express.Router();
const {
  getInventory,
  getShop,
  purchaseItem,
} = require('../controllers/inventory.controller');

/**
 * GET  /api/inventory           — All items owned by the user
 * GET  /api/inventory/shop      — Full shop catalog with lock/afford state
 * POST /api/inventory/purchase  — Buy an item with gold
 */
router.get('/', getInventory);
router.get('/shop', getShop);
router.post('/purchase', purchaseItem);

module.exports = router;
