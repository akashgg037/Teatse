const express = require('express');
const router = express.Router();
const DeliveryChallan = require('../models/DeliveryChallan');
const GlobalSettings = require('../models/GlobalSettings');

function getFinancialYearString(date = new Date()) {
  const d = new Date(date);
  const year = d.getFullYear();
  const month = d.getMonth() + 1;
  const startYr = month >= 4 ? year : year - 1;
  const endYr = startYr + 1;
  return `${startYr.toString().slice(-2)}-${endYr.toString().slice(-2)}`;
}

// Helper to generate next Sales Delivery Challan Number
async function getNextChallanNumber() {
  const settings = await GlobalSettings.findOne();
  const fy = getFinancialYearString();
  let rawPrefix = (settings && settings.challanPrefix && settings.challanPrefix.trim().length > 0)
    ? settings.challanPrefix.trim()
    : `TH/DC/${fy}/`;
  
  // Clean prefix if user accidentally saved trailing numbers (e.g. 'TH/DC/26-27/265' -> 'TH/DC/26-27/')
  rawPrefix = rawPrefix.replace(/\/+\d+$/, '/');
  const prefix = (rawPrefix.endsWith('/') || rawPrefix.endsWith('-')) ? rawPrefix : `${rawPrefix}/`;

  let nextNum = (settings && typeof settings.challanNextNumber === 'number' && settings.challanNextNumber >= 1)
    ? settings.challanNextNumber
    : 1;

  // If nextNum is at default 1, detect highest number in DB so sequence doesn't reset to 1
  if (nextNum === 1) {
    const highestChallan = await DeliveryChallan.findOne().sort({ createdAt: -1 });
    if (highestChallan && highestChallan.challanNo) {
      const match = highestChallan.challanNo.match(/(\d+)$/);
      if (match) {
        const parsed = parseInt(match[1], 10);
        if (!isNaN(parsed) && parsed >= nextNum) {
          nextNum = parsed + 1;
        }
      }
    }
  }

  // Ensure candidate number doesn't collide with existing records
  let candidateNo = `${prefix}${nextNum.toString().padStart(3, '0')}`;
  let exists = await DeliveryChallan.exists({ challanNo: candidateNo });
  while (exists) {
    nextNum++;
    candidateNo = `${prefix}${nextNum.toString().padStart(3, '0')}`;
    exists = await DeliveryChallan.exists({ challanNo: candidateNo });
  }
    
  return { prefix, number: nextNum, challanNo: candidateNo };
}

// GET all delivery challans with search
router.get('/', async (req, res) => {
  try {
    const { search } = req.query;
    const query = {};

    if (search) {
      query.$or = [
        { challanNo: { $regex: search, $options: 'i' } },
        { partyName: { $regex: search, $options: 'i' } },
        { orderNo: { $regex: search, $options: 'i' } },
        { poNo: { $regex: search, $options: 'i' } }
      ];
    }

    const challans = await DeliveryChallan.find(query).sort({ createdAt: -1 });
    res.json({ success: true, data: challans });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET next delivery challan number preview
router.get('/next', async (req, res) => {
  try {
    const info = await getNextChallanNumber();
    res.json({ success: true, data: info });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET single delivery challan by ID
router.get('/:id', async (req, res) => {
  try {
    const challan = await DeliveryChallan.findById(req.params.id);
    if (!challan) {
      return res.status(404).json({ success: false, message: 'Delivery Challan not found' });
    }
    res.json({ success: true, data: challan });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// POST create delivery challan
router.post('/', async (req, res) => {
  try {
    let { challanNo } = req.body;
    
    // Auto generate if not provided
    if (!challanNo) {
      const generated = await getNextChallanNumber();
      challanNo = generated.challanNo;
    }

    const challan = new DeliveryChallan({
      ...req.body,
      challanNo
    });

    const saved = await challan.save();

    // Auto-increment next challan number in GlobalSettings
    try {
      const settings = await GlobalSettings.findOne();
      if (settings && settings.challanAutoNumbering !== false) {
        const trailingMatch = challanNo.match(/(\d+)$/);
        const savedNum = trailingMatch ? parseInt(trailingMatch[1], 10) : 0;
        const currentNext = settings.challanNextNumber || 1;
        settings.challanNextNumber = Math.max(currentNext + 1, savedNum + 1);
        await settings.save();
      }
    } catch (_) {}

    res.status(201).json({ success: true, data: saved, message: 'Delivery Challan created successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// PUT update delivery challan
router.put('/:id', async (req, res) => {
  try {
    const updated = await DeliveryChallan.findByIdAndUpdate(
      req.params.id,
      { $set: req.body },
      { new: true, runValidators: true }
    );
    if (!updated) {
      return res.status(404).json({ success: false, message: 'Delivery Challan not found' });
    }
    res.json({ success: true, data: updated, message: 'Delivery Challan updated successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// DELETE delivery challan
router.delete('/:id', async (req, res) => {
  try {
    const deleted = await DeliveryChallan.findByIdAndDelete(req.params.id);
    if (!deleted) {
      return res.status(404).json({ success: false, message: 'Delivery Challan not found' });
    }
    res.json({ success: true, message: 'Delivery Challan deleted successfully' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

module.exports = router;
