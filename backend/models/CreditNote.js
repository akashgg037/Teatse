const mongoose = require('mongoose');

const creditNoteItemSchema = new mongoose.Schema({
  description: { type: String, required: true },
  hsn: { type: String, default: '' },
  material: { type: String, default: '' },
  drawingNo: { type: String, default: '' },
  qty: { type: Number, required: true, min: 0 },
  unit: { type: String, default: 'PCS' },
  rate: { type: Number, required: true, min: 0 },
  discPercent: { type: Number, default: 0 },
  gstPercent: { type: Number, default: 18 },
  taxAmount: { type: Number, default: 0 },
  amount: { type: Number, required: true, min: 0 }
});

const creditNoteSchema = new mongoose.Schema({
  creditNoteNo: { type: String, required: true, unique: true },
  creditNoteDate: { type: Date, default: Date.now },
  originalInvoiceNo: { type: String, default: '' },
  originalInvoiceDate: { type: Date },
  linkedInvoiceId: { type: mongoose.Schema.Types.Mixed, default: '' },
  
  
  partyId: { type: mongoose.Schema.Types.Mixed, default: '' },
  partyName: { type: String, required: true },
  partyGst: { type: String, default: '' },
  partyPan: { type: String, default: '' },
  partyAddress: { type: String, default: '' },
  shippingAddress: { type: String, default: '' },
  placeOfSupply: { type: String, default: '' },
  partyMobile: { type: String, default: '' },
  partyEmail: { type: String, default: '' },
  
  items: [creditNoteItemSchema],
  
  subTotal: { type: Number, required: true, default: 0 },
  discountAmount: { type: Number, default: 0 },
  taxAmount: { type: Number, default: 0 },
  additionalCharges: { type: Number, default: 0 },
  roundOff: { type: Number, default: 0 },
  totalAmount: { type: Number, required: true, default: 0 },
  
  status: {
    type: String,
    enum: ['Draft', 'Issued', 'Cancelled'],
    default: 'Draft'
  },
  
  bankName: { type: String, default: '' },
  bankAccountNo: { type: String, default: '' },
  bankIfsc: { type: String, default: '' },
  bankBranch: { type: String, default: '' },
  
  notes: { type: String, default: '' },
  signatureData: { type: String, default: '' },
  signatoryName: { type: String, default: '' },
  signatoryTitle: { type: String, default: '' },
  createdBy: { type: String, default: 'Admin' },
  pdfUrl: {
    type: String,
    default: null
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('CreditNote', creditNoteSchema);
