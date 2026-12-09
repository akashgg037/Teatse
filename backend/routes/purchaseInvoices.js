const express = require('express');
const router = express.Router();
const PurchaseInvoice = require('../models/PurchaseInvoice');
const RawMaterial = require('../models/RawMaterial');
const customerService = require('../services/customerService');
const GlobalSettings = require('../models/GlobalSettings');

// Helper to generate next Invoice No
async function generatePurchaseInfo() {
  let settings = await GlobalSettings.findOne();
  if (!settings) {
    settings = new GlobalSettings();
    await settings.save();
  }
  let rawPrefix = (settings && settings.purchaseInvoicePrefix && settings.purchaseInvoicePrefix.trim().length > 0)
    ? settings.purchaseInvoicePrefix.trim()
    : `PINV-${new Date().getFullYear()}-`;
  rawPrefix = rawPrefix.replace(/\/+\d+$/, '/');
  const prefix = (rawPrefix.endsWith('/') || rawPrefix.endsWith('-')) ? rawPrefix : `${rawPrefix}/`;

  let nextNum = (settings.purchaseInvoiceNextNumber && settings.purchaseInvoiceNextNumber >= 1) ? settings.purchaseInvoiceNextNumber : 1;
  if (nextNum === 1) {
    const highestPI = await PurchaseInvoice.findOne().sort({ createdAt: -1 });
    if (highestPI && highestPI.invoiceNo) {
      const match = highestPI.invoiceNo.match(/(\d+)$/);
      if (match) {
        const parsed = parseInt(match[1], 10);
        if (!isNaN(parsed) && parsed >= nextNum) {
          nextNum = parsed + 1;
        }
      }
    }
  }

  let candidateNo = `${prefix}${nextNum.toString().padStart(4, '0')}`;
  let exists = await PurchaseInvoice.exists({ invoiceNo: candidateNo });
  while (exists) {
    nextNum++;
    candidateNo = `${prefix}${nextNum.toString().padStart(4, '0')}`;
    exists = await PurchaseInvoice.exists({ invoiceNo: candidateNo });
  }

  return { prefix, number: nextNum, invoiceNo: candidateNo };
}

async function generatePiNo() {
  const info = await generatePurchaseInfo();
  return info.invoiceNo;
}

// GET next purchase invoice number preview
router.get('/next-number', async (req, res) => {
  try {
    const info = await generatePurchaseInfo();
    res.json({ success: true, data: info });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

async function updateRawMaterialStockFromInvoice(invoice) {
  if (!invoice || !Array.isArray(invoice.items)) return;
  for (const item of invoice.items) {
    const rawName = (item.description || item.name || '').trim();
    if (!rawName) continue;

    const query = {
      name: { $regex: `^${rawName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, $options: 'i' }
    };

    try {
      const candidates = await RawMaterial.find(query);
      let existing = null;

      for (const cand of candidates) {
        const inputGrade = (item.material || item.grade || '').trim().toLowerCase();
        const candGrade = (cand.grade || '').trim().toLowerCase();
        const gradeMatch = !inputGrade || !candGrade || candGrade.includes(inputGrade) || inputGrade.includes(candGrade);

        const inputSize = (item.size || item.drawingNo || '').trim().toLowerCase();
        const candSize = (cand.diameter || cand.size || '').trim().toLowerCase();
        const sizeMatch = !inputSize || !candSize || candSize.startsWith(inputSize) || inputSize.startsWith(candSize);

        if (gradeMatch && sizeMatch) {
          existing = cand;
          break;
        }
      }

      const parseNum = (val) => {
        if (typeof val === 'number') return isNaN(val) ? 0 : val;
        if (!val) return 0;
        const s = String(val).replace(/[^\d\.-]/g, '');
        return parseFloat(s) || 0;
      };

      const qty = parseNum(item.qty || item.quantity || item.pieces);
      const rate = parseNum(item.rate);
      const pieces = parseNum(item.pieces);
      const feet = parseNum(item.feet);
      const meter = parseNum(item.meter);

      const updateObj = {
        supplier: invoice.partyName || 'Not Specified',
        grade: item.material || item.grade || '',
        shape: item.shape || '',
        diameter: item.size || item.drawingNo || '',
        width: item.width || '',
        thickness: item.thickness || '',
        lastPurchaseRate: rate,
      };

      if (existing) {
        await RawMaterial.findOneAndUpdate(
          { _id: existing._id },
          {
            $inc: {
              stock: qty,
              pieces: pieces,
              feet: feet,
              meter: meter,
            },
            $set: updateObj
          },
          { new: true }
        );
      } else {
        const code = `RM-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
        await RawMaterial.create({
          code,
          name: rawName,
          unit: item.unit || 'Nos',
          stock: qty,
          pieces: pieces,
          feet: feet,
          meter: meter,
          minAlert: 0,
          ...updateObj,
        });
      }
    } catch (err) {
      console.error('Error updating raw material stock from purchase invoice:', err.message);
    }
  }

  try {
    invoice.syncedToInventory = true;
    await invoice.save();
  } catch (_) {}
}

// GET all purchaseInvoice invoices with search and status filter
router.get('/', async (req, res) => {
  try {
    const { search, status } = req.query;
    const query = {};

    if (status && status !== 'All') {
      query.status = status;
    }

    if (search) {
      query.$or = [
        { invoiceNo: { $regex: search, $options: 'i' } },
        { quoteNo: { $regex: search, $options: 'i' } },
        { partyName: { $regex: search, $options: 'i' } },
        { partyGst: { $regex: search, $options: 'i' } }
      ];
    }

    const invoices = await PurchaseInvoice.find(query).sort({ createdAt: -1 });
    res.json({ success: true, data: invoices });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET single purchaseInvoice invoice by ID
router.get('/:id', async (req, res) => {
  try {
    const invoice = await PurchaseInvoice.findById(req.params.id);
    if (!invoice) {
      return res.status(404).json({ success: false, message: 'Proforma Invoice not found' });
    }
    res.json({ success: true, data: invoice });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// POST create purchaseInvoice invoice
router.post('/', async (req, res) => {
  try {
    let invoiceNo = req.body.invoiceNo;
    if (!invoiceNo) {
      invoiceNo = await generatePiNo();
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

    const purchaseInvoice = new PurchaseInvoice({
      ...req.body,
      invoiceNo,
      items: formattedItems,
      subTotal: req.body.subTotal !== undefined ? Number(req.body.subTotal) : subTotal,
      taxAmount: req.body.taxAmount !== undefined ? Number(req.body.taxAmount) : taxAmount,
      totalAmount: finalTotal,
      advanceAmount,
      balanceDue
    });

    const saved = await purchaseInvoice.save();

    // Auto-increment next purchase invoice number in GlobalSettings
    try {
      const settings = await GlobalSettings.findOne();
      if (settings && settings.purchaseInvoiceAutoNumbering !== false) {
        const trailingMatch = invoiceNo.match(/(\d+)$/);
        const savedNum = trailingMatch ? parseInt(trailingMatch[1], 10) : 0;
        const currentNext = settings.purchaseInvoiceNextNumber || 1;
        settings.purchaseInvoiceNextNumber = Math.max(currentNext + 1, savedNum + 1);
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
        type: 'Supplier'
      });
    }

    // Auto-update RawMaterial inventory stock
    await updateRawMaterialStockFromInvoice(saved);

    res.status(201).json({ success: true, data: saved, message: 'Purchase Invoice created successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// PUT update purchaseInvoice invoice
router.put('/:id', async (req, res) => {
  try {
    const updateData = { ...req.body };
    if (updateData.totalAmount !== undefined || updateData.advanceAmount !== undefined) {
      const existing = await PurchaseInvoice.findById(req.params.id);
      const total = updateData.totalAmount !== undefined ? Number(updateData.totalAmount) : (existing ? existing.totalAmount : 0);
      const advance = updateData.advanceAmount !== undefined ? Number(updateData.advanceAmount) : (existing ? existing.advanceAmount : 0);
      updateData.balanceDue = Math.max(0, total - advance);
    }

    const updated = await PurchaseInvoice.findByIdAndUpdate(
      req.params.id,
      { $set: updateData },
      { new: true, runValidators: true }
    );
    if (!updated) {
      return res.status(404).json({ success: false, message: 'Purchase Invoice not found' });
    }
    if (updated.partyName) {
      await customerService.upsertCustomerByName({
        name: updated.partyName,
        gstin: updated.partyGst,
        address: updated.partyAddress,
        phone: updated.partyMobile,
        email: updated.partyEmail,
        type: 'Supplier'
      });
    }

    // Auto-update RawMaterial inventory stock
    await updateRawMaterialStockFromInvoice(updated);

    res.json({ success: true, data: updated, message: 'Purchase Invoice updated successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// DELETE purchaseInvoice invoice
router.delete('/:id', async (req, res) => {
  try {
    const deleted = await PurchaseInvoice.findByIdAndDelete(req.params.id);
    if (!deleted) {
      return res.status(404).json({ success: false, message: 'Proforma Invoice not found' });
    }
    res.json({ success: true, message: 'Proforma Invoice deleted successfully' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

module.exports = router;
