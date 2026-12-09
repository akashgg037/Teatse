const mongoose = require('mongoose');

const PurchaseOrderSchema = new mongoose.Schema({
  poId: { type: String, required: true, unique: true },
  supplier: { type: String, required: true },
  invoiceNo: { type: String },
  invoiceDate: { type: Date },
  items: [
    {
      name: { type: String, required: true },
      materialCode: { type: String },
      hsn: { type: String },
      category: { type: String, default: '' },
      grade: { type: String, default: '' },
      shape: { type: String, default: '' },
      radius: { type: String, default: '' },
      diameter: { type: String, default: '' },
      length: { type: String, default: '' },
      width: { type: String, default: '' },
      thickness: { type: String, default: '' },
      pieces: { type: Number, default: 0 },
      weightKg: { type: Number, default: 0 },
      feet: { type: Number, default: 0 },
      meter: { type: Number, default: 0 },
      unit: { type: String, default: 'KGS' },
      qty: { type: Number, required: true },
      rate: { type: Number, required: true },
      amount: { type: Number },
      gstPercent: { type: Number, default: 0 },
      taxAmount: { type: Number, default: 0 },
      batchNumber: { type: String, default: '' },
      heatNumber: { type: String, default: '' },
      mtcNumber: { type: String, default: '' },
      hardness: { type: String, default: '' },
      dimension: { type: String, default: '' },
      size: { type: String, default: '' },
    }
  ],
  igstPercent: { type: Number, default: 0 },
  igstAmount: { type: Number, default: 0 },
  loadingCharges: { type: Number, default: 0 },
  testingCharges: { type: Number, default: 0 },
  taxableAmount: { type: Number, default: 0 },
  totalAmount: { type: Number, default: 0 },
  paymentTerms: { type: String, default: '' },
  modeOfDispatch: { type: String, default: '' },
  invoiceFile: { type: String, default: '' },
  status: { type: String, default: 'received' },
  syncedToInventory: { type: Boolean, default: false },
  pdfUrl: {
    type: String,
    default: null
  }
}, { timestamps: true });

module.exports = mongoose.model('PurchaseOrder', PurchaseOrderSchema);
