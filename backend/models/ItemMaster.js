const mongoose = require('mongoose');

const DocumentSchema = new mongoose.Schema({
  name: { type: String, default: '' },
  url: { type: String, default: '' }
}, { _id: false });

const ItemMasterSchema = new mongoose.Schema({
  name: {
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
  customerName: {
    type: String,
    trim: true,
    default: ''
  },
  productName: {
    type: String,
    trim: true,
    default: ''
  },
  grade: {
    type: String,
    trim: true,
    default: ''
  },
  hrcRequirement: {
    type: String,
    trim: true,
    default: ''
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
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('ItemMaster', ItemMasterSchema);
