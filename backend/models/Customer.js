const mongoose = require('mongoose');

const DocumentSchema = new mongoose.Schema({
  name: { type: String, required: true },
  url: { type: String, required: true }
});

const ComponentSchema = new mongoose.Schema({
  name: { type: String, required: true },
  photos: [{ type: String }],              // Support multiple component photos
  photo: { type: String, default: '' },    // Keep legacy single photo URL for safety
  documents: [DocumentSchema]              // Optional specification/drawing documents
});

const ProductSchema = new mongoose.Schema({
  name: { type: String, required: true },  // e.g. Magnus .32, sniper
  components: [ComponentSchema]
});

const CustomerSchema = new mongoose.Schema({
  name: {
    type: String,
    required: true,
    trim: true
  },
  code: {
    type: String,
    required: true,
    unique: true,
    trim: true
  },
  type: {
    type: String,
    enum: ['Customer', 'Supplier'],
    default: 'Customer'
  },
  contactPerson: {
    type: String,
    trim: true
  },
  gstin: {
    type: String,
    trim: true
  },
  state: {
    type: String,
    trim: true
  },
  email: {
    type: String,
    trim: true,
    lowercase: true
  },
  phone: {
    type: String,
    trim: true
  },
  address: {
    type: String,
    trim: true
  },
  panNumber: {
    type: String,
    trim: true
  },
  bankName: {
    type: String,
    trim: true
  },
  bankAccountNo: {
    type: String,
    trim: true
  },
  bankIfsc: {
    type: String,
    trim: true
  },
  bankBranch: {
    type: String,
    trim: true
  },
  bankAccountType: {
    type: String,
    trim: true
  },
  products: [ProductSchema]
}, {
  timestamps: true
});

module.exports = mongoose.model('Customer', CustomerSchema);
