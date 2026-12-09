const express = require('express');
const router = express.Router();
const itemRequirementController = require('../controllers/itemRequirementController');

router.route('/')
  .get(itemRequirementController.getAllItemRequirements)
  .post(itemRequirementController.createItemRequirement);

router.get('/by-name/:name', itemRequirementController.getItemRequirementByName);
router.get('/by-code/:code', itemRequirementController.getItemRequirementByCode);

router.route('/:id')
  .get(itemRequirementController.getItemRequirementById)
  .put(itemRequirementController.updateItemRequirement)
  .delete(itemRequirementController.deleteItemRequirement);

module.exports = router;
