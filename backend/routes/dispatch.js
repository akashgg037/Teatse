const express = require('express');
const router = express.Router();
const dispatchController = require('../controllers/dispatchController');

router.get('/', dispatchController.getAllDispatches);
router.get('/next-challan-number', dispatchController.getNextChallanNumber);
router.post('/', dispatchController.createDispatch);

module.exports = router;
