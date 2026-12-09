const mongoose = require('mongoose');

function getFinancialYearString(date = new Date()) {
  const d = new Date(date);
  const year = d.getFullYear();
  const month = d.getMonth() + 1;
  const startYr = month >= 4 ? year : year - 1;
  const endYr = startYr + 1;
  return `${startYr.toString().slice(-2)}-${endYr.toString().slice(-2)}`;
}

const quotationItemSchema = new mongoose.Schema({
  description: { type: String, required: true },
  subDescription: { type: String, default: '' },
  hsn: { type: String, default: '' },
  material: { type: String, default: '' },
  drawingNo: { type: String, default: '' },
  qty: { type: Number, required: true, default: 1, min: 0 },
  unit: { type: String, default: 'PCS' },
  rate: { type: Number, required: true, default: 0, min: 0 },
  discount: { type: Number, default: 0 },
  discountType: { type: String, default: '%' },
  gstPercent: { type: Number, default: 18 },
  taxAmount: { type: Number, default: 0 },
  amount: { type: Number, required: true, default: 0, min: 0 }
});

const quotationSchema = new mongoose.Schema({
  prefix: { type: String, default: () => `TH/Q/${getFinancialYearString()}/` },
  number: { type: Number },
  quoteNo: { type: String, required: true, unique: true },
  quoteDate: { type: Date, default: Date.now },
  dueDate: { type: Date },
  
  // Logistics & Reference
  poNo: { type: String, default: '' },
  ewayBillNo: { type: String, default: '' },
  challanNo: { type: String, default: '' },
  challanDate: { type: String, default: '' },
  paymentTerms: { type: String, default: '' },
  
  // Party Info
  partyId: { type: String, default: '' },
  partyName: { type: String, required: true },
  partyGst: { type: String, default: '' },
  partyPan: { type: String, default: '' },
  partyAddress: { type: String, default: '' },
  partyMobile: { type: String, default: '' },
  partyEmail: { type: String, default: '' },

  // Items
  items: [quotationItemSchema],

  // Financial & Tax Summary
  taxableAmount: { type: Number, default: 0 },
  subTotal: { type: Number, required: true, default: 0 },
  cgstAmount: { type: Number, default: 0 },
  sgstAmount: { type: Number, default: 0 },
  igstAmount: { type: Number, default: 0 },
  taxAmount: { type: Number, default: 0 },
  isInterstate: { type: Boolean, default: false },
  additionalCharges: { type: Number, default: 0 },
  discountAmount: { type: Number, default: 0 },
  roundOff: { type: Number, default: 0 },
  totalAmount: { type: Number, required: true, default: 0 },
  balanceAmount: { type: Number, default: 0 },

  status: {
    type: String,
    enum: ['Draft', 'Sent', 'Accepted', 'Expired', 'Converted'],
    default: 'Draft'
  },

  // Bank & Signatory snapshot
  bankName: { type: String, default: '' },
  bankAccountNo: { type: String, default: '' },
  bankIfsc: { type: String, default: '' },
  bankBranch: { type: String, default: '' },
  bankHolderName: { type: String, default: '' },
  
  signatureData: { type: String, default: '' },
  signatoryName: { type: String, default: '' },

  termsAndConditions: { type: String, default: '1. Payment to be made in 15 days from date of delivery\n2. All disputes are subject to Satna jurisdiction only\n3. Freight Charges At Actual' },
  notes: { type: String, default: '' },
  createdBy: { type: String, default: 'Admin' },
  pdfUrl: {
    type: String,
    default: null
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Quotation', quotationSchema);
