const mongoose = require('mongoose');

const MaterialIssueSchema = new mongoose.Schema({
  issueDate: {
    type: Date,
    default: Date.now,
  },
  productionOrderId: {
    type: String,
    default: 'N/A',
  },
  slipNumber: {
    type: String,
    default: 'N/A',
  },
  materialName: {
    type: String,
    required: true,
  },
  grade: {
    type: String,
    default: 'N/A',
  },
  size: {
    type: String,
    default: 'N/A',
  },
  issuedQty: {
    type: Number,
    required: true,
  },
  unit: {
    type: String,
    default: 'Kgs',
  },
  operatorName: {
    type: String,
    default: 'N/A',
  },
  pdfUrl: {
    type: String,
    default: null
  },
  issueType: {
    type: String,
    enum: ['INITIAL', 'SCRAP_REPLACEMENT', 'EXTRA_SPARE'],
    default: 'INITIAL'
  }
}, { timestamps: true });

module.exports = mongoose.model('MaterialIssue', MaterialIssueSchema);
