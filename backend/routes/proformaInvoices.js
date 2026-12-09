const express = require('express');
const router = express.Router();
const ProformaInvoice = require('../models/ProformaInvoice');
const customerService = require('../services/customerService');

const GlobalSettings = require('../models/GlobalSettings');

// Helper to generate next PI No
async function generatePiInfo() {
  let settings = await GlobalSettings.findOne();
  if (!settings) {
    settings = new GlobalSettings();
    await settings.save();
  }
  let rawPrefix = (settings && settings.proformaPrefix && settings.proformaPrefix.trim().length > 0)
    ? settings.proformaPrefix.trim()
    : `PI-${new Date().getFullYear()}-`;
  rawPrefix = rawPrefix.replace(/\/+\d+$/, '/');
  const prefix = (rawPrefix.endsWith('/') || rawPrefix.endsWith('-')) ? rawPrefix : `${rawPrefix}/`;

  let nextNum = (settings.proformaNextNumber && settings.proformaNextNumber >= 1) ? settings.proformaNextNumber : 1;
  if (nextNum === 1) {
    const highestPI = await ProformaInvoice.findOne().sort({ createdAt: -1 });
    if (highestPI && highestPI.piNo) {
      const match = highestPI.piNo.match(/(\d+)$/);
      if (match) {
        const parsed = parseInt(match[1], 10);
        if (!isNaN(parsed) && parsed >= nextNum) {
          nextNum = parsed + 1;
        }
      }
    }
  }

  let candidateNo = `${prefix}${nextNum.toString().padStart(4, '0')}`;
  let exists = await ProformaInvoice.exists({ piNo: candidateNo });
  while (exists) {
    nextNum++;
    candidateNo = `${prefix}${nextNum.toString().padStart(4, '0')}`;
    exists = await ProformaInvoice.exists({ piNo: candidateNo });
  }

  return { prefix, number: nextNum, piNo: candidateNo };
}

async function generatePiNo() {
  const info = await generatePiInfo();
  return info.piNo;
}

// GET next proforma invoice number preview
router.get('/next-number', async (req, res) => {
  try {
    const info = await generatePiInfo();
    res.json({ success: true, data: info });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET all proforma invoices with search and status filter
router.get('/', async (req, res) => {
  try {
    const { search, status } = req.query;
    const query = {};

    if (status && status !== 'All') {
      query.status = status;
    }

    if (search) {
      query.$or = [
        { piNo: { $regex: search, $options: 'i' } },
        { quoteNo: { $regex: search, $options: 'i' } },
        { partyName: { $regex: search, $options: 'i' } },
        { partyGst: { $regex: search, $options: 'i' } }
      ];
    }

    const invoices = await ProformaInvoice.find(query).sort({ createdAt: -1 });
    res.json({ success: true, data: invoices });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET single proforma invoice by ID
router.get('/:id', async (req, res) => {
  try {
    const invoice = await ProformaInvoice.findById(req.params.id);
    if (!invoice) {
      return res.status(404).json({ success: false, message: 'Proforma Invoice not found' });
    }
    res.json({ success: true, data: invoice });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// POST create proforma invoice
router.post('/', async (req, res) => {
  try {
    let piNo = req.body.piNo;
    if (!piNo) {
      piNo = await generatePiNo();
    }

    // Calculate line items and totals
    const items = req.body.items || [];
    let subTotal = 0;
    let taxAmount = 0;
    let totalAmount = 0;

    const formattedItems = items.map(item => {
      const qty = Number(item.qty) || 0;
      const rate = Number(item.rate) || 0;
      const gstPercent = Number(item.gstPercent) || 18;
      const baseAmount = qty * rate;
      const itemTax = (baseAmount * gstPercent) / 100;
      const lineTotal = baseAmount + itemTax;

      subTotal += baseAmount;
      taxAmount += itemTax;
      totalAmount += lineTotal;

      return {
        ...item,
        qty,
        rate,
        gstPercent,
        taxAmount: itemTax,
        amount: lineTotal
      };
    });

    const finalTotal = req.body.totalAmount !== undefined ? Number(req.body.totalAmount) : totalAmount;
    const advanceAmount = Number(req.body.advanceAmount) || 0;
    const balanceDue = Math.max(0, finalTotal - advanceAmount);

    const proforma = new ProformaInvoice({
      ...req.body,
      piNo,
      items: formattedItems,
      subTotal: req.body.subTotal !== undefined ? Number(req.body.subTotal) : subTotal,
      taxAmount: req.body.taxAmount !== undefined ? Number(req.body.taxAmount) : taxAmount,
      totalAmount: finalTotal,
      advanceAmount,
      balanceDue
    });

    const saved = await proforma.save();

    // Auto-increment next proforma number in GlobalSettings
    try {
      const settings = await GlobalSettings.findOne();
      if (settings && settings.proformaAutoNumbering !== false) {
        const trailingMatch = piNo.match(/(\d+)$/);
        const savedNum = trailingMatch ? parseInt(trailingMatch[1], 10) : 0;
        const currentNext = settings.proformaNextNumber || 1;
        settings.proformaNextNumber = Math.max(currentNext + 1, savedNum + 1);
        await settings.save();
      }
    } catch (_) {}
    if (saved.partyName) {
      await customerService.upsertCustomerByName({
        name: saved.partyName,
        gstin: saved.partyGst,
        address: saved.partyAddress,
        phone: saved.partyMobile,
        email: saved.partyEmail,
        type: 'Customer'
      });
    }
    res.status(201).json({ success: true, data: saved, message: 'Proforma Invoice created successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// PUT update proforma invoice
router.put('/:id', async (req, res) => {
  try {
    const updateData = { ...req.body };
    if (updateData.totalAmount !== undefined || updateData.advanceAmount !== undefined) {
      const existing = await ProformaInvoice.findById(req.params.id);
      const total = updateData.totalAmount !== undefined ? Number(updateData.totalAmount) : (existing ? existing.totalAmount : 0);
      const advance = updateData.advanceAmount !== undefined ? Number(updateData.advanceAmount) : (existing ? existing.advanceAmount : 0);
      updateData.balanceDue = Math.max(0, total - advance);
    }

    const updated = await ProformaInvoice.findByIdAndUpdate(
      req.params.id,
      { $set: updateData },
      { new: true, runValidators: true }
    );
    if (!updated) {
      return res.status(404).json({ success: false, message: 'Proforma Invoice not found' });
    }
    if (updated.partyName) {
      await customerService.upsertCustomerByName({
        name: updated.partyName,
        gstin: updated.partyGst,
        address: updated.partyAddress,
        phone: updated.partyMobile,
        email: updated.partyEmail,
        type: 'Customer'
      });
    }
    res.json({ success: true, data: updated, message: 'Proforma Invoice updated successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// DELETE proforma invoice
router.delete('/:id', async (req, res) => {
  try {
    const deleted = await ProformaInvoice.findByIdAndDelete(req.params.id);
    if (!deleted) {
      return res.status(404).json({ success: false, message: 'Proforma Invoice not found' });
    }
    res.json({ success: true, message: 'Proforma Invoice deleted successfully' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

module.exports = router;
