const mongoose = require('mongoose');

const AllocatedToolSchema = new mongoose.Schema({
  toolCode: { type: String, default: '' },
  toolName: { type: String, default: '' },
  sectionName: { type: String, default: '', trim: true },
  programFileName: { type: String, default: '', trim: true },
  qty: { type: Number, default: 1 }
}, { _id: false });

const ProductionPlanSchema = new mongoose.Schema({
  orderId: {
    type: String,
    required: true
  },
  machine: {
    type: String,
    required: true
  },
  operator: {
    type: String,
    required: true
  },
  status: {
    type: String,
    enum: ['Scheduled', 'In Progress', 'Completed'],
    default: 'Scheduled'
  },
  startDate: {
    type: Date,
    default: Date.now
  },
  endDate: {
    type: Date
  },
  allocatedTools: [AllocatedToolSchema],
  createdAt: {
    type: Date,
    default: Date.now
  }
});

module.exports = mongoose.model('ProductionPlan', ProductionPlanSchema);

