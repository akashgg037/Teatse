const express = require('express');
const router = express.Router();
const DebitNote = require('../models/DebitNote');
const GlobalSettings = require('../models/GlobalSettings');

// Helper to generate next Debit Note No
async function getNextDebitNoteNumber() {
  const settings = await GlobalSettings.findOne();
  let rawPrefix = (settings && settings.debitNotePrefix && settings.debitNotePrefix.trim().length > 0)
    ? settings.debitNotePrefix.trim()
    : 'DN-';
  rawPrefix = rawPrefix.replace(/\/+\d+$/, '/');
  const prefix = (rawPrefix.endsWith('/') || rawPrefix.endsWith('-')) ? rawPrefix : `${rawPrefix}-`;

  let nextNum = (settings && typeof settings.debitNoteNextNumber === 'number' && settings.debitNoteNextNumber >= 1)
    ? settings.debitNoteNextNumber
    : 1;

  if (nextNum === 1) {
    const highestNote = await DebitNote.findOne().sort({ createdAt: -1 });
    if (highestNote && highestNote.debitNoteNo) {
      const match = highestNote.debitNoteNo.match(/(\d+)$/);
      if (match) {
        const numPart = parseInt(match[1], 10);
        if (!isNaN(numPart) && numPart >= nextNum) {
          nextNum = numPart + 1;
        }
      }
    }
  }

  let candidateNo = `${prefix}${nextNum.toString().padStart(4, '0')}`;
  let exists = await DebitNote.exists({ debitNoteNo: candidateNo });
  while (exists) {
    nextNum++;
    candidateNo = `${prefix}${nextNum.toString().padStart(4, '0')}`;
    exists = await DebitNote.exists({ debitNoteNo: candidateNo });
  }

  return { prefix, number: nextNum, debitNoteNo: candidateNo };
}

// GET all debit notes with search
router.get('/', async (req, res) => {
  try {
    const { search, status } = req.query;
    const query = {};

    if (status && status !== 'All') {
      query.status = status;
    }

    if (search) {
      query.$or = [
        { debitNoteNo: { $regex: search, $options: 'i' } },
        { partyName: { $regex: search, $options: 'i' } },
        { originalInvoiceNo: { $regex: search, $options: 'i' } }
      ];
    }

    const notes = await DebitNote.find(query).sort({ createdAt: -1 });
    res.json({ success: true, data: notes });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET next debit note number preview
router.get('/next', async (req, res) => {
  try {
    const info = await getNextDebitNoteNumber();
    res.json({ success: true, data: info });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET single debit note by ID
router.get('/:id', async (req, res) => {
  try {
    const note = await DebitNote.findById(req.params.id);
    if (!note) {
      return res.status(404).json({ success: false, message: 'Debit Note not found' });
    }
    res.json({ success: true, data: note });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

const RawMaterial = require('../models/RawMaterial');
const customerService = require('../services/customerService');

async function deductRawMaterialStockFromDebitNote(note) {
  if (!note || !Array.isArray(note.items)) return;
  for (const item of note.items) {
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
      const pieces = parseNum(item.pieces || item.nos);
      const feet = parseNum(item.feet);
      const meter = parseNum(item.meter);

      if (existing) {
        await RawMaterial.findOneAndUpdate(
          { _id: existing._id },
          {
            $inc: {
              stock: -qty,
              pieces: -pieces,
              feet: -feet,
              meter: -meter,
            }
          },
          { new: true }
        );
      }
    } catch (err) {
      console.error('Error deducting raw material stock from debit note:', err.message);
    }
  }
}

// POST create debit note
router.post('/', async (req, res) => {
  try {
    let { debitNoteNo } = req.body;
    
    // Auto generate if not provided
    if (!debitNoteNo) {
      const generated = await getNextDebitNoteNumber();
      debitNoteNo = generated.debitNoteNo;
    }

    const note = new DebitNote({
      ...req.body,
      debitNoteNo
    });

    const saved = await note.save();

    // Auto-increment next debit note number in GlobalSettings
    try {
      const settings = await GlobalSettings.findOne();
      if (settings && settings.debitNoteAutoNumbering !== false) {
        const trailingMatch = debitNoteNo.match(/(\d+)$/);
        const savedNum = trailingMatch ? parseInt(trailingMatch[1], 10) : 0;
        const currentNext = settings.debitNoteNextNumber || 1;
        settings.debitNoteNextNumber = Math.max(currentNext + 1, savedNum + 1);
        await settings.save();
      }
    } catch (_) {}

    // Auto upsert supplier party
    if (saved.partyName) {
      try {
        await customerService.upsertCustomerByName({
          name: saved.partyName,
          gstin: saved.partyGst || '',
          address: saved.partyAddress || '',
          phone: saved.partyMobile || '',
          type: 'Supplier'
        });
      } catch (err) {
        console.error('Error upserting supplier from Debit Note:', err.message);
      }
    }

    // Auto-deduct inventory stock for purchase return
    await deductRawMaterialStockFromDebitNote(saved);

    res.status(201).json({ success: true, data: saved, message: 'Debit Note created successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// PUT update debit note
router.put('/:id', async (req, res) => {
  try {
    const updated = await DebitNote.findByIdAndUpdate(
      req.params.id,
      { $set: req.body },
      { new: true, runValidators: true }
    );
    if (!updated) {
      return res.status(404).json({ success: false, message: 'Debit Note not found' });
    }

    // Auto-deduct inventory stock
    await deductRawMaterialStockFromDebitNote(updated);

    res.json({ success: true, data: updated, message: 'Debit Note updated successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// DELETE debit note
router.delete('/:id', async (req, res) => {
  try {
    const deleted = await DebitNote.findByIdAndDelete(req.params.id);
    if (!deleted) {
      return res.status(404).json({ success: false, message: 'Debit Note not found' });
    }
    res.json({ success: true, message: 'Debit Note deleted successfully' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

module.exports = router;
