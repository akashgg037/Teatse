const express = require('express');
const router = express.Router();
const CreditNote = require('../models/CreditNote');
const GlobalSettings = require('../models/GlobalSettings');

// Helper to generate next Credit Note No
async function getNextCreditNoteNumber() {
  const settings = await GlobalSettings.findOne();
  let rawPrefix = (settings && settings.creditNotePrefix && settings.creditNotePrefix.trim().length > 0)
    ? settings.creditNotePrefix.trim()
    : 'CN-';
  rawPrefix = rawPrefix.replace(/\/+\d+$/, '/');
  const prefix = (rawPrefix.endsWith('/') || rawPrefix.endsWith('-')) ? rawPrefix : `${rawPrefix}-`;

  let nextNum = (settings && typeof settings.creditNoteNextNumber === 'number' && settings.creditNoteNextNumber >= 1)
    ? settings.creditNoteNextNumber
    : 1;

  if (nextNum === 1) {
    const highestNote = await CreditNote.findOne().sort({ createdAt: -1 });
    if (highestNote && highestNote.creditNoteNo) {
      const match = highestNote.creditNoteNo.match(/(\d+)$/);
      if (match) {
        const numPart = parseInt(match[1], 10);
        if (!isNaN(numPart) && numPart >= nextNum) {
          nextNum = numPart + 1;
        }
      }
    }
  }

  let candidateNo = `${prefix}${nextNum.toString().padStart(4, '0')}`;
  let exists = await CreditNote.exists({ creditNoteNo: candidateNo });
  while (exists) {
    nextNum++;
    candidateNo = `${prefix}${nextNum.toString().padStart(4, '0')}`;
    exists = await CreditNote.exists({ creditNoteNo: candidateNo });
  }

  return { prefix, number: nextNum, creditNoteNo: candidateNo };
}

// GET all credit notes with search
router.get('/', async (req, res) => {
  try {
    const { search, status } = req.query;
    const query = {};

    if (status && status !== 'All') {
      query.status = status;
    }

    if (search) {
      query.$or = [
        { creditNoteNo: { $regex: search, $options: 'i' } },
        { partyName: { $regex: search, $options: 'i' } },
        { originalInvoiceNo: { $regex: search, $options: 'i' } }
      ];
    }

    const notes = await CreditNote.find(query).sort({ createdAt: -1 });
    res.json({ success: true, data: notes });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET next credit note number preview
router.get('/next', async (req, res) => {
  try {
    const info = await getNextCreditNoteNumber();
    res.json({ success: true, data: info });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET single credit note by ID
router.get('/:id', async (req, res) => {
  try {
    const note = await CreditNote.findById(req.params.id);
    if (!note) {
      return res.status(404).json({ success: false, message: 'Credit Note not found' });
    }
    res.json({ success: true, data: note });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// POST create credit note
router.post('/', async (req, res) => {
  try {
    let { creditNoteNo } = req.body;
    
    // Auto generate if not provided
    if (!creditNoteNo) {
      const generated = await getNextCreditNoteNumber();
      creditNoteNo = generated.creditNoteNo;
    }

    const note = new CreditNote({
      ...req.body,
      creditNoteNo
    });

    const saved = await note.save();

    // Auto-increment next credit note number in GlobalSettings
    try {
      const settings = await GlobalSettings.findOne();
      if (settings && settings.creditNoteAutoNumbering !== false) {
        const trailingMatch = creditNoteNo.match(/(\d+)$/);
        const savedNum = trailingMatch ? parseInt(trailingMatch[1], 10) : 0;
        const currentNext = settings.creditNoteNextNumber || 1;
        settings.creditNoteNextNumber = Math.max(currentNext + 1, savedNum + 1);
        await settings.save();
      }
    } catch (_) {}
    res.status(201).json({ success: true, data: saved, message: 'Credit Note created successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// PUT update credit note
router.put('/:id', async (req, res) => {
  try {
    const updated = await CreditNote.findByIdAndUpdate(
      req.params.id,
      { $set: req.body },
      { new: true, runValidators: true }
    );
    if (!updated) {
      return res.status(404).json({ success: false, message: 'Credit Note not found' });
    }
    res.json({ success: true, data: updated, message: 'Credit Note updated successfully' });
  } catch (error) {
    res.status(400).json({ success: false, message: error.message });
  }
});

// DELETE credit note
router.delete('/:id', async (req, res) => {
  try {
    const deleted = await CreditNote.findByIdAndDelete(req.params.id);
    if (!deleted) {
      return res.status(404).json({ success: false, message: 'Credit Note not found' });
    }
    res.json({ success: true, message: 'Credit Note deleted successfully' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

module.exports = router;
