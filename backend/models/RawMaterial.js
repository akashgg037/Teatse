const mongoose = require('mongoose');

const RawMaterialSchema = new mongoose.Schema({
  name: {
    type: String,
    required: true,
    trim: true
  },
  code: {
    type: String,
    required: true,
    unique: true,
    trim: true
  },
  category: { type: String, trim: true, default: '' },
  grade: { type: String, trim: true, default: '' },
  shape: { type: String, trim: true, default: '' },
  radius: { type: String, trim: true, default: '' },
  diameter: { type: String, trim: true, default: '' },
  length: { type: String, trim: true, default: '' },
  width: { type: String, trim: true, default: '' },
  thickness: { type: String, trim: true, default: '' },
  pieces: { type: Number, default: 0 },
  weightKg: { type: Number, default: 0 },
  feet: { type: Number, default: 0 },
  meter: { type: Number, default: 0 },
  lastPurchaseRate: { type: Number, default: 0 },
  invoiceNo: { type: String, trim: true, default: '' },
  invoiceDate: { type: Date },
  invoiceFile: { type: String, trim: true, default: '' },
  batchNumber: { type: String, trim: true, default: '' },
  heatNumber: { type: String, trim: true, default: '' },
  mtcNumber: { type: String, trim: true, default: '' },
  stock: {
    type: Number,
    required: true,
    default: 0
  },
  unit: {
    type: String,
    required: true,
    default: 'KGS'
  },
  minAlert: {
    type: Number,
    required: true,
    default: 100
  },
  supplier: {
    type: String,
    trim: true
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('RawMaterial', RawMaterialSchema);
