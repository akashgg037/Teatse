const mongoose = require('mongoose');

const OrderItemSchema = new mongoose.Schema({
  name: { type: String, required: true },
  quantity: { type: Number, required: true },
  rate: { type: Number, required: true },
  materialRequired: { type: String, default: '' },
  hrcRequirement: { type: String, default: '' },
  assignedOperator: { type: String, default: '' },
  assignedMachine: { type: String, default: '' },
  producedQty: { type: Number, default: 0 },
  rejectedQty: { type: Number, default: 0 },
  spareQuantity: { type: Number, default: 0 },
  spareProducedQty: { type: Number, default: 0 },
  spareInStockQty: { type: Number, default: 0 },
  qcStatus: { type: String, enum: ['Pending', 'Passed', 'Failed'], default: 'Pending' },
  componentPhotos: [{ type: String }],
  componentPhoto: { type: String, default: '' },
  componentDocuments: [{ name: String, url: String }],
  productId: { type: String, default: '' },
  componentId: { type: String, default: '' },
  productName: { type: String, default: '' },
  
  // Production tracking fields
  productionStatus: { type: String, default: 'pending' }, // 'pending' | 'slip_printed' | 'shop_floor' | 'wip' | 'qc' | 'qc_passed' | 'dispatched'
  programFileName: { type: String, default: '' },
  isHandoverPending: { type: Boolean, default: false },
  handoverStatus: { type: String, default: 'none' },
  
  // Sub-stages checkmarks
  programmingDone: { type: Boolean, default: false },
  cncDone: { type: Boolean, default: false },
  millingDone: { type: Boolean, default: false },
  turningDone: { type: Boolean, default: false },
  drillingDone: { type: Boolean, default: false },
  finishingDone: { type: Boolean, default: false },

  // Raw Material & Tool Kit issue details
  issuedMaterialName: { type: String, default: '' },
  issuedMaterialQty: { type: Number, default: 0 },
  issuedToolKitName: { type: String, default: '' },
  issuedToolQty: { type: Number, default: 0 },
  rawMaterialApprovedBy: { type: String, default: '' },
  toolKitApprovedBy: { type: String, default: '' },
  allocatedTools: [{
    toolCode: { type: String, default: '' },
    toolName: { type: String, default: '' },
    sectionName: { type: String, default: '', trim: true },
    programFileName: { type: String, default: '', trim: true },
    qty: { type: Number, default: 1 }
  }],
  setups: [{
    setupNumber: { type: Number, default: 1 },
    setupName: { type: String, default: '', trim: true },
    status: { type: String, enum: ['pending', 'in_progress', 'completed'], default: 'pending' },
    startTime: { type: Date, default: null },
    endTime: { type: Date, default: null },
    durationSeconds: { type: Number, default: 0 },
    operatorName: { type: String, default: '' },
    remarks: { type: String, default: '' },
    completedQty: { type: Number, default: 0 },
    rejectedQty: { type: Number, default: 0 },
    rejectionReason: { type: String, default: '' },
    isScrapped: { type: Boolean, default: false },
    reRequestedQty: { type: Number, default: 0 },
    reRequestStatus: { type: String, enum: ['none', 'pending', 'approved', 'issued', 'rejected'], default: 'none' },
    reRequestReason: { type: String, default: '' },
    extraRequestedQty: { type: Number, default: 0 },
    extraRequestStatus: { type: String, enum: ['none', 'pending', 'approved', 'issued', 'rejected'], default: 'none' },
    extraRequestReason: { type: String, default: '' },
    extraMaterialIssuedQty: { type: Number, default: 0 },
    actualSpareProducedQty: { type: Number, default: 0 }
  }],
  toolRequests: [{
    id: { type: String, default: '' },
    toolCode: { type: String, default: '' },
    toolName: { type: String, default: '' },
    setupNumber: { type: Number, default: 1 },
    operatorName: { type: String, default: '' },
    machineName: { type: String, default: '' },
    reason: { type: String, default: '' },
    quantity: { type: Number, default: 1 },
    requestedAt: { type: Date, default: Date.now },
    status: { type: String, enum: ['pending', 'issued', 'rejected', 'mounted'], default: 'pending' },
    issuedBy: { type: String, default: '' },
    issuedAt: { type: Date, default: null },
    notes: { type: String, default: '' }
  }]
});

const OrderSchema = new mongoose.Schema({
  orderId: {
    type: String,
    required: true,
    unique: true,
    trim: true
  },
  customerName: {
    type: String,
    required: true,
    trim: true
  },
  productName: {
    type: String,
    required: true,
    trim: true
  },
  quantity: {
    type: Number,
    required: true
  },
  rate: {
    type: Number,
    required: true
  },
  status: {
    type: String,
    enum: ['QC Passed', 'Pending Dispatch', 'Completed', 'In Production', 'Pending QC', 'Scheduled', 'in_production', 'pending', 'quality_check', 'packing', 'dispatched', 'closed', 'shop_floor', 'wip', 'pending_qc', 'qc_passed', 'Order Received'],
    default: 'Scheduled'
  },
  assignedOperator: {
    type: String,
    default: ''
  },
  originalProgrammer: {
    type: String,
    default: ''
  },
  assignmentHistory: [{
    step: { type: Number, default: 1 },
    type: { type: String, default: 'operator_transfer' },
    assignedBy: { type: String, default: '' },
    assignedTo: { type: String, default: '' },
    timestamp: { type: Date, default: Date.now },
    remarks: { type: String, default: '' }
  }],
  assignedMachine: {
    type: String,
    default: ''
  },
  targetStartDate: {
    type: String,
    default: ''
  },
  targetEndDate: {
    type: String,
    default: ''
  },
  attachmentName: {
    type: String,
    default: ''
  },
  items: [OrderItemSchema],
  orderDate: {
    type: Date,
    default: Date.now
  },

  // PO Details
  poNumber: { type: String, default: '' },
  poDate: { type: Date },
  projectName: { type: String, default: '' },
  subTotal: { type: Number, default: 0 },
  gst: { type: Number, default: 0 },
  totalAmount: { type: Number, default: 0 },
  modeOfDispatch: { type: String, default: '' },
  paymentTerms: { type: String, default: '' },
  deliveryTerms: { type: String, default: '' },

  // Customer additional details
  contactPerson: { type: String, default: '' },
  customerMobile: { type: String, default: '' },
  customerEmail: { type: String, default: '' },
  customerGSTIN: { type: String, default: '' },
  customerAddress: { type: String, default: '' },

  // Single product issue details
  issuedMaterialName: { type: String, default: '' },
  issuedMaterialQty: { type: Number, default: 0 },
  issuedToolKitName: { type: String, default: '' },
  issuedToolQty: { type: Number, default: 0 },
  rawMaterialApprovedBy: { type: String, default: '' },
  toolKitApprovedBy: { type: String, default: '' },

  // Dispatch fields
  challanGenerated: { type: Boolean, default: false },
  logisticsSubmitted: { type: Boolean, default: false },
  lrNumber: { type: String, default: '' },
  transportMode: { type: String, default: '' },
  expectedDeliveryDate: { type: String, default: '' },
  logisticsRemarks: { type: String, default: '' },

  // Production dispatch control
  isSentToProduction: { type: Boolean, default: false },
  pdfUrl: {
    type: String,
    default: null
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Order', OrderSchema);
