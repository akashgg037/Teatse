const mongoose = require('mongoose');

const DocumentSchema = new mongoose.Schema({
  name: { type: String, default: '' },
  url: { type: String, default: '' }
}, { _id: false });

const StockHistorySchema = new mongoose.Schema({
  date: { type: Date, default: Date.now },
  changeQty: { type: Number, required: true },
  finalQty: { type: Number, required: true },
  type: { type: String, enum: ['ADD', 'DEDUCT', 'SET', 'INITIAL', 'SALE', 'PRODUCTION', 'SPARE_ADD', 'SPARE_DEDUCT', 'SPARE_TRANSFER'], default: 'SET' },
  reason: { type: String, default: '' },
  updatedBy: { type: String, default: 'Admin' }
}, { _id: false });

const ProductionItemSchema = new mongoose.Schema({
  itemName: {
    type: String,
    required: true,
    trim: true
  },
  itemCode: {
    type: String,
    trim: true,
    default: ''
  },
  projectName: {
    type: String,
    trim: true,
    default: ''
  },
  description: {
    type: String,
    trim: true,
    default: ''
  },
  drawingNo: {
    type: String,
    trim: true,
    default: ''
  },
  grade: {
    type: String,
    trim: true,
    default: ''
  },
  unit: {
    type: String,
    trim: true,
    default: 'PCS'
  },
  hsn: {
    type: String,
    trim: true,
    default: ''
  },
  sellingPrice: {
    type: Number,
    default: 0
  },
  discount: {
    type: Number,
    default: 0
  },
  discountType: {
    type: String,
    enum: ['%', 'flat'],
    default: '%'
  },
  gstType: {
    type: String,
    enum: ['without_gst', 'with_gst'],
    default: 'without_gst'
  },
  gstRate: {
    type: Number,
    default: 18
  },
  totalRate: {
    type: Number,
    default: 0
  },
  stockQty: {
    type: Number,
    default: 0
  },
  spareStockQty: {
    type: Number,
    default: 0
  },
  photos: {
    type: [String],
    default: []
  },
  photo: {
    type: String,
    default: ''
  },
  documents: [DocumentSchema],
  notes: {
    type: String,
    default: ''
  },
  stockHistory: [StockHistorySchema],
  isActive: {
    type: Boolean,
    default: true
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('ProductionItem', ProductionItemSchema);
