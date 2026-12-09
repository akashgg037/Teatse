const express = require('express');
const router = express.Router();
const QualityInspection = require('../models/QualityInspection');

// Get all quality inspections
router.get('/', async (req, res) => {
  try {
    const inspections = await QualityInspection.find();
    res.json(inspections);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
});

function getFinancialYearString(date = new Date()) {
  const d = new Date(date);
  const year = d.getFullYear();
  const month = d.getMonth() + 1;
  const startYr = month >= 4 ? year : year - 1;
  const endYr = startYr + 1;
  return `${startYr.toString().slice(-2)}-${endYr.toString().slice(-2)}`;
}

// Create quality inspection entry
router.post('/', async (req, res) => {
  try {
    console.log('Received QC data:', req.body);
    if (!req.body.qcNo && req.body.orderId) {
      const fy = getFinancialYearString(req.body.checkedAt || new Date());
      req.body.qcNo = `QC/${fy}/${req.body.orderId}/01`;
    }
    const inspection = await QualityInspection.create(req.body);
    console.log('Saved QC data successfully:', inspection._id);
    res.status(201).json(inspection);
  } catch (error) {
    console.error('Error saving QC data:', error);
    res.status(500).json({ message: error.message });
  }
});

module.exports = router;
