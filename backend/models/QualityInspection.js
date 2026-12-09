const mongoose = require('mongoose');

const QualityInspectionSchema = new mongoose.Schema({
  orderId: {
    type: String,
    required: true
  },
  qcNo: {
    type: String,
    default: ''
  },
  productName: {
    type: String,
    default: ''
  },
  inspector: {
    type: String,
    default: 'QC Inspector'
  },
  status: {
    type: String,
    enum: ['Passed', 'Failed'],
    required: true
  },
  parameters: [{
    parameterName: { type: String, required: true },
    checked: { type: Boolean, default: false },
    value: { type: String }
  }],
  rejections: {
    type: Number,
    default: 0
  },
  remarks: {
    type: String
  },
  checkedAt: {
    type: Date,
    default: Date.now
  }
});

module.exports = mongoose.model('QualityInspection', QualityInspectionSchema);
