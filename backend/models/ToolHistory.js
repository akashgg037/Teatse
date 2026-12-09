const mongoose = require('mongoose');

const ToolHistorySchema = new mongoose.Schema({
  toolId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Tool',
    required: true
  },
  toolCode: {
    type: String,
    required: true
  },
  action: {
    type: String,
    required: true
  },
  operatorId: {
    type: String,
    default: 'N/A'
  },
  orderId: {
    type: String,
    default: 'N/A'
  },
  notes: {
    type: String
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('ToolHistory', ToolHistorySchema);
