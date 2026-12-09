const mongoose = require('mongoose');

const DispatchSchema = new mongoose.Schema({
  dispatchId: {
    type: String,
    required: true,
    unique: true
  },
  orderId: {
    type: String,
    required: true
  },
  challanNo: {
    type: String,
    default: ''
  },
  invoiceNo: {
    type: String,
    default: ''
  },
  vehicleNo: {
    type: String,
    default: ''
  },
  driverName: {
    type: String,
    default: ''
  },
  driverContact: {
    type: String,
    default: ''
  },
  destination: {
    type: String,
    default: ''
  },
  dispatchDate: {
    type: Date,
    default: Date.now
  },
  status: {
    type: String,
    enum: ['challan_generated', 'dispatched', 'delivered', 'Shipped', 'Delivered', 'pending_logistics', 'in_progress'],
    default: 'dispatched'
  },
  pdfUrl: {
    type: String,
    default: null
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Dispatch', DispatchSchema);
