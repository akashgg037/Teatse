const express = require('express');
const router = express.Router();
const itemMasterController = require('../controllers/itemMasterController');

router.route('/')
  .get(itemMasterController.getAllItems)
  .post(itemMasterController.createItem);

router.post('/sync', itemMasterController.syncItemsFromOrdersAndCustomers);

router.route('/:id')
  .get(itemMasterController.getItemById)
  .put(itemMasterController.updateItem)
  .delete(itemMasterController.deleteItem);

module.exports = router;
