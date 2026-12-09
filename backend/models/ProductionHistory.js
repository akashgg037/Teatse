const mongoose = require('mongoose');

const ProductionHistorySchema = new mongoose.Schema({
  orderId: {
    type: String,
    required: true,
    trim: true,
    index: true
  },
  itemName: {
    type: String,
    required: true,
    trim: true
  },
  customerName: {
    type: String,
    default: '',
    trim: true
  },
  setupNumber: {
    type: Number,
    default: 1
  },
  setupName: {
    type: String,
    default: '',
    trim: true
  },
  operatorName: {
    type: String,
    required: true,
    trim: true,
    index: true
  },
  assignedBy: {
    type: String,
    default: ''
  },
  originalProgrammer: {
    type: String,
    default: ''
  },
  machineName: {
    type: String,
    default: ''
  },
  goodQty: {
    type: Number,
    default: 0
  },
  scrapQty: {
    type: Number,
    default: 0
  },
  durationSeconds: {
    type: Number,
    default: 0
  },
  startTime: {
    type: Date,
    default: null
  },
  endTime: {
    type: Date,
    default: null
  },
  actionType: {
    type: String,
    enum: [
      'SETUP_EXECUTION',
      'WORK_TRANSFER',
      'SHIFT_HANDOVER',
      'COMPLETION',
      'SCRAPPED',
      'TRANSFER_CHECKPOINT',
      'RAW_MATERIAL_RE_REQUEST',
      'REPLACEMENT_MATERIAL_ISSUED',
      'EXTRA_MATERIAL_REQUESTED',
      'EXTRA_MATERIAL_ISSUED',
      'EXTRA_MATERIAL_REQUEST_CANCELLED'
    ],
    default: 'SETUP_EXECUTION'
  },
  remarks: {
    type: String,
    default: ''
  },
  timestamp: {
    type: Date,
    default: Date.now,
    index: true
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('ProductionHistory', ProductionHistorySchema);
