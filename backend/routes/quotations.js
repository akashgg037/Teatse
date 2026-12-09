const express = require('express');
const router = express.Router();
const Quotation = require('../models/Quotation');
const GlobalSettings = require('../models/GlobalSettings');

function getFinancialYearString(date = new Date()) {
  const d = new Date(date);
  const year = d.getFullYear();
  const month = d.getMonth() + 1;
  const startYr = month >= 4 ? year : year - 1;
  const endYr = startYr + 1;
  return `${startYr.toString().slice(-2)}-${endYr.toString().slice(-2)}`;
}

// Helper to get or create settings and generate next Quote No
async function getNextQuoteNumberAndPrefix() {
  let settings = await GlobalSettings.findOne();
  if (!settings) {
    settings = new GlobalSettings();
    await settings.save();
  }
  let rawPrefix = (settings.quotationPrefix && settings.quotationPrefix.trim().length > 0)
    ? settings.quotationPrefix.trim()
    : `TH/Q/${getFinancialYearString()}/`;
  rawPrefix = rawPrefix.replace(/\/+\d+$/, '/');
  const prefix = (rawPrefix.endsWith('/') || rawPrefix.endsWith('-')) ? rawPrefix : `${rawPrefix}/`;

  let nextNum = settings.quotationNextNumber && settings.quotationNextNumber >= 1 ? settings.quotationNextNumber : 1;
  if (nextNum === 1) {
    const highestQuote = await Quotation.findOne().sort({ number: -1 });
    if (highestQuote && typeof highestQuote.number === 'number' && highestQuote.number >= nextNum) {
      nextNum = highestQuote.number + 1;
    }
  }

  let candidateNo = `${prefix}${nextNum.toString().padStart(3, '0')}`;
  let exists = await Quotation.exists({ quoteNo: candidateNo });
  while (exists) {
    nextNum++;
    candidateNo = `${prefix}${nextNum.toString().padStart(3, '0')}`;
    exists = await Quotation.exists({ quoteNo: candidateNo });
  }

  return { prefix, number: nextNum, quoteNo: candidateNo, autoIncrement: true };
}

// GET all quotations with search and status filter
router.get('/', async (req, res) => {
  try {
    const { search, status } = req.query;
    const query = {};

    if (status && status !== 'All') {
      query.status = status;
    }

    if (search) {
      query.$or = [
        { quoteNo: { $regex: search, $options: 'i' } },
        { partyName: { $regex: search, $options: 'i' } },
        { partyGst: { $regex: search, $options: 'i' } }
      ];
    }

    const quotations = await Quotation.find(query).sort({ createdAt: -1 });
    res.json({ success: true, data: quotations });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET next quotation number preview
router.get('/next-number', async (req, res) => {
  try {
    const info = await getNextQuoteNumberAndPrefix();
    res.json({ success: true, data: info });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET single quotation by ID
router.get('/:id', async (req, res) => {
  try {
    const quotation = await Quotation.findById(req.params.id);
    if (!quotation) {
      return res.status(404).json({ success: false, message: 'Quotation not found' });
    }
    res.json({ success: true, data: quotation });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// POST create quotation
router.post('/', async (req, res) => {
  try {
    // Generate next number strictly from backend starting from 1 or latest + 1
    const generated = await getNextQuoteNumberAndPrefix();
    const prefix = req.body.prefix || generated.prefix;
    const number = generated.number;
    const quoteNo = `${prefix}${number}`;

    const quotation = new Quotation({
      ...req.body,
      prefix,
      number,
      quoteNo
    });

    const saved = await quotation.save();

    // Auto increment in settings if applicable
    let settings = await GlobalSettings.findOne();
    if (!settings) settings = new GlobalSettings();
    settings.quotationNextNumber = number + 1;
    await settings.save();

    res.status(201).json({ success: true, data: saved, message: 'Quotation created successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// PUT update quotation
router.put('/:id', async (req, res) => {
  try {
    const updated = await Quotation.findByIdAndUpdate(
      req.params.id,
      { $set: req.body },
      { new: true, runValidators: true }
    );
    if (!updated) {
      return res.status(404).json({ success: false, message: 'Quotation not found' });
    }
    res.json({ success: true, data: updated, message: 'Quotation updated successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// DELETE quotation
router.delete('/:id', async (req, res) => {
  try {
    const deleted = await Quotation.findByIdAndDelete(req.params.id);
    if (!deleted) {
      return res.status(404).json({ success: false, message: 'Quotation not found' });
    }
    res.json({ success: true, message: 'Quotation deleted successfully' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

module.exports = router;
