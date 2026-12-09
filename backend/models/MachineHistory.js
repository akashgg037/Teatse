const mongoose = require('mongoose');

const machineHistorySchema = new mongoose.Schema({
  machineId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Machine'
  },
  machineCode: {
    type: String,
    required: true,
    trim: true,
    uppercase: true
  },
  machineName: {
    type: String,
    default: ''
  },
  action: {
    type: String,
    required: true,
    trim: true
  }, // e.g. 'Assigned to Order', 'Released from Job', 'Under Maintenance', 'Repaired', 'Status Changed', 'Registered'
  operatorId: {
    type: String,
    default: 'Admin'
  },
  orderId: {
    type: String,
    default: '—'
  },
  notes: {
    type: String,
    default: ''
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('MachineHistory', machineHistorySchema);
