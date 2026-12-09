const mongoose = require('mongoose');

const OrderHistoryLogSchema = new mongoose.Schema({
  status: { type: String, required: true },
  updatedBy: { type: String, default: 'System' },
  timestamp: { type: Date, default: Date.now },
  remarks: { type: String, default: '' }
});

const OrderHistoryItemSchema = new mongoose.Schema({
  name: { type: String, required: true },
  quantity: { type: Number, required: true },
  rate: { type: Number, required: true },
  materialRequired: { type: String, default: '' },
  hrcRequirement: { type: String, default: '' }
});

const OrderHistorySchema = new mongoose.Schema({
  orderId: {
    type: String,
    required: true,
    unique: true,
    trim: true
  },
  customerName: {
    type: String,
    required: true,
    trim: true
  },
  items: [OrderHistoryItemSchema],
  totalAmount: {
    type: Number,
    default: 0
  },
  status: {
    type: String,
    required: true
  },
  orderDate: {
    type: Date,
    default: Date.now
  },
  completionDate: {
    type: Date
  },
  turnaroundTimeDays: {
    type: Number
  },
  attachmentName: {
    type: String,
    default: ''
  },
  historyLogs: [OrderHistoryLogSchema]
}, {
  timestamps: true
});

module.exports = mongoose.model('OrderHistory', OrderHistorySchema);
