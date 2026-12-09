const express = require('express');
const router = express.Router();
const ProductionPlan = require('../models/ProductionPlan');

// Get all production plans
router.get('/', async (req, res) => {
  try {
    const plans = await ProductionPlan.find();
    res.json(plans);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
});

// Create production plan
router.post('/', async (req, res) => {
  try {
    const plan = await ProductionPlan.create(req.body);
    res.status(201).json(plan);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
});

module.exports = router;
