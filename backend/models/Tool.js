const mongoose = require('mongoose');

const ToolSchema = new mongoose.Schema({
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
    trim: true,
    default: 'General'
  },
  size: {
    type: String,
    trim: true
  },
  location: {
    type: String,
    trim: true,
    default: 'N/A'
  },
  quantity: {
    type: Number,
    default: 1
  },
  maintenanceQty: {
    type: Number,
    default: 0
  },
  scrappedQty: {
    type: Number,
    default: 0
  },
  condition: {
    type: String,
    enum: ['Good', 'Damaged', 'Maintenance', 'Scrapped'],
    default: 'Good'
  },
  status: {
    type: String,
    enum: ['In Stock', 'In Use', 'Retired', 'Maintenance'],
    default: 'In Stock'
  },
  issuedTo: {
    type: String,
    trim: true
  },
  issueDate: {
    type: Date
  },
  expectedReturnDate: {
    type: Date
  },
  maintenanceDate: {
    type: Date
  },
  expectedCompletionDate: {
    type: Date
  },
  scrapDate: {
    type: Date
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Tool', ToolSchema);
