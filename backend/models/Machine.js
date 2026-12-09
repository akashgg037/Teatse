const mongoose = require('mongoose');

const MachineSchema = new mongoose.Schema({
  code: {
    type: String,
    required: true,
    unique: true,
    trim: true,
    uppercase: true
  },
  name: {
    type: String,
    required: true,
    trim: true
  },
  type: {
    type: String,
    trim: true
  },
  serialNumber: {
    type: String,
    trim: true
  },
  location: {
    type: String,
    trim: true
  },
  capacity: {
    type: String,
    trim: true
  },
  status: {
    type: String,
    enum: ['Available', 'In Use', 'Maintenance', 'Inactive', 'Scrap'],
    default: 'Available'
  },
  notes: {
    type: String,
    trim: true
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Machine', MachineSchema);
