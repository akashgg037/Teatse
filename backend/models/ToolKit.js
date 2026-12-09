const mongoose = require('mongoose');

const ToolItemSchema = new mongoose.Schema({
  toolId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Tool'
  },
  toolCode: {
    type: String,
    required: true,
    trim: true,
    uppercase: true
  },
  name: {
    type: String,
    trim: true
  },
  requiredQty: {
    type: Number,
    default: 1
  }
}, { _id: false });

const ToolKitSchema = new mongoose.Schema({
  productId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Product'
  },
  productName: {
    type: String,
    required: true,
    trim: true
  },
  tools: [ToolItemSchema]
}, {
  timestamps: true
});

module.exports = mongoose.model('ToolKit', ToolKitSchema);
