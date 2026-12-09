const mongoose = require('mongoose');

const deliveryChallanItemSchema = new mongoose.Schema({
  description: { type: String, required: true },
  subDescription: { type: String, default: '' },
  hsn: { type: String, default: '' },
  material: { type: String, default: '' },
  drawingNo: { type: String, default: '' },
  qty: { type: Number, required: true, min: 0 },
  unit: { type: String, default: 'PCS' },
  rate: { type: Number, required: true, default: 0, min: 0 },
  discPercent: { type: Number, default: 0 },
  gstPercent: { type: Number, default: 18 },
  taxAmount: { type: Number, default: 0 },
  amount: { type: Number, required: true, default: 0, min: 0 }
});

const deliveryChallanSchema = new mongoose.Schema({
  challanNo: { type: String, required: true, unique: true },
  challanDate: { type: Date, default: Date.now },
  orderNo: { type: String, default: '' },
  orderDate: { type: Date },
  poNo: { type: String, default: '' },
  poDate: { type: Date },
  
  partyId: { type: mongoose.Schema.Types.Mixed, default: '' },
  partyName: { type: String, required: true },
  partyGst: { type: String, default: '' },
  partyPan: { type: String, default: '' },
  partyAddress: { type: String, default: '' },
  shippingAddress: { type: String, default: '' },
  placeOfSupply: { type: String, default: '' },
  partyMobile: { type: String, default: '' },
  partyEmail: { type: String, default: '' },
  
  items: [deliveryChallanItemSchema],
  
  subTotal: { type: Number, required: true, default: 0 },
  discountAmount: { type: Number, default: 0 },
  taxAmount: { type: Number, default: 0 },
  additionalCharges: { type: Number, default: 0 },
  roundOff: { type: Number, default: 0 },
  totalAmount: { type: Number, required: true, default: 0 },
  
  status: {
    type: String,
    enum: ['Draft', 'Dispatched', 'Delivered', 'Invoiced', 'Cancelled'],
    default: 'Dispatched'
  },
  
  notes: { type: String, default: '' },
  termsAndConditions: { type: String, default: '' },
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

module.exports = mongoose.model('DeliveryChallan', deliveryChallanSchema);
