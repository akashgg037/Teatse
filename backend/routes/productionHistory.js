const express = require('express');
const router = express.Router();
const productionHistoryController = require('../controllers/productionHistoryController');

router.get('/', productionHistoryController.getProductionHistory);
router.post('/', productionHistoryController.createProductionHistoryLog);

module.exports = router;
