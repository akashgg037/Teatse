const express = require('express');
const router = express.Router();
const productionItemController = require('../controllers/productionItemController');

router.get('/', productionItemController.getAllItems);
router.get('/:id', productionItemController.getItemById);
router.post('/', productionItemController.createItem);
router.put('/:id', productionItemController.updateItem);
router.patch('/:id/stock', productionItemController.adjustStock);
router.patch('/:id/spare-stock', productionItemController.adjustSpareStock);
router.post('/:id/fulfill-customer-spare', productionItemController.fulfillCustomerFromSpare);
router.delete('/:id', productionItemController.deleteItem);

module.exports = router;
