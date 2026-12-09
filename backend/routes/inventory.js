const express = require('express');
const router = express.Router();
const inventoryController = require('../controllers/inventoryController');

router.get('/raw',             inventoryController.getRawMaterials);
router.post('/raw',            inventoryController.addRawMaterial);       // add / update material manually
router.put('/raw',             inventoryController.addRawMaterial);
router.put('/raw/:id',         (req, res, next) => { req.body.code = req.body.code || req.params.id; return inventoryController.addRawMaterial(req, res, next); });
router.post('/raw/check-duplicate', inventoryController.checkDuplicate);
router.post('/raw/adjust',     inventoryController.adjustRawMaterialStock);
router.delete('/raw/:id',      inventoryController.deleteRawMaterial);


// Purchase Orders
router.post('/purchase',       inventoryController.createPurchaseOrder);
router.post('/purchase/approve/:poId', inventoryController.approvePurchaseOrder);
router.get('/purchases',       inventoryController.getPurchaseOrders);
router.delete('/purchase/:id', inventoryController.deletePurchaseOrder);

// Sync rawmaterials from all POs (admin utility)
router.post('/sync',           inventoryController.syncRawMaterialsFromPOs);

// Issue raw material + toolkit when production slip is released
router.post('/issue',          inventoryController.issueForProduction);
router.post('/issue/return',   inventoryController.returnFromProduction);
router.post('/issue/return-material', inventoryController.returnMaterialFromProduction);
router.get('/issue/history',   inventoryController.getMaterialIssueHistory);

module.exports = router;
