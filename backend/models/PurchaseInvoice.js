const mongoose = require('mongoose');

const purchaseItemSchema = new mongoose.Schema({
  description: { type: String, required: true },
  hsn: { type: String, default: '' },
  material: { type: String, default: '' }, // Grade
  drawingNo: { type: String, default: '' }, // Size/Dimension
  shape: { type: String, default: '' },    // Round / Flat
  radius: { type: String, default: '' },   // For Round bars
  width: { type: String, default: '' },    // For Flat bars
  thickness: { type: String, default: '' },// For Flat bars
  size: { type: String, default: '' },     // Generic size (mm)
  pieces: { type: Number, default: 0 },   // Number of pieces (Nos)
  feet: { type: Number, default: 0 },     // Length in feet
  meter: { type: Number, default: 0 },    // Length in meters
  qty: { type: Number, required: true, min: 0 },
  unit: { type: String, default: 'Kgs' },
  rate: { type: Number, required: true, min: 0 },
  discPercent: { type: Number, default: 0 },
  gstPercent: { type: Number, default: 18 },
  taxAmount: { type: Number, default: 0 },
  amount: { type: Number, required: true, min: 0 }
});

const purchaseInvoiceSchema = new mongoose.Schema({
  invoiceNo: { type: String, required: true, unique: true }, // internal sequence PINV-24-001
  supplierInvoiceNo: { type: String, default: '' }, // The literal bill number given by supplier
  poId: { type: mongoose.Schema.Types.Mixed, default: '' },
  partyId: { type: mongoose.Schema.Types.Mixed, default: '' }, // Or Supplier
  partyName: { type: String, required: true },
  partyGst: { type: String, default: '' },
  partyAddress: { type: String, default: '' },
  poNo: { type: String, default: '' },
  poDate: { type: Date },
  invoiceDate: { type: Date, default: Date.now },
  dueDate: { type: Date },
  items: [purchaseItemSchema],
  subTotal: { type: Number, required: true, default: 0 },
  discountAmount: { type: Number, default: 0 },
  taxAmount: { type: Number, default: 0 },
  additionalCharges: { type: Number, default: 0 },
  loadingCharges: { type: Number, default: 0 },
  testingCharges: { type: Number, default: 0 },
  igstPercent: { type: Number, default: 0 },
  igstAmount: { type: Number, default: 0 },
  roundOff: { type: Number, default: 0 },
  totalAmount: { type: Number, required: true, default: 0 },
  advanceAmount: { type: Number, default: 0 },
  balanceDue: { type: Number, default: 0 },
  status: {
    type: String,
    enum: ['Draft', 'Received', 'Partially Paid', 'Paid', 'Cancelled'],
    default: 'Draft'
  },
  paymentTerms: { type: String, default: '' },
  notes: { type: String, default: '' },
  createdBy: { type: String, default: 'Admin' },
  supplierInvoiceFile: { type: String, default: '' },
  syncedToInventory: { type: Boolean, default: false },
  pdfUrl: {
    type: String,
    default: null
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('PurchaseInvoice', purchaseInvoiceSchema);
