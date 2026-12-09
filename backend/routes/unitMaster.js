const express = require('express');
const router = express.Router();
const unitMasterController = require('../controllers/unitMasterController');

router.get('/',     unitMasterController.getUnits);
router.post('/',    unitMasterController.addUnit);
router.put('/:id',  unitMasterController.updateUnit);
router.put('/:id/default', unitMasterController.toggleDefaultUnit);
router.delete('/:id', unitMasterController.deleteUnit);

module.exports = router;
