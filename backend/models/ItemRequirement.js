const mongoose = require('mongoose');

const RawMaterialRequirementSchema = new mongoose.Schema({
  materialId: { type: String, default: '' },
  materialName: { type: String, required: true },
  grade: { type: String, default: '' },
  size: { type: String, default: '' },
  unit: { type: String, default: 'mm' },
  quantityPerPiece: { type: Number, default: 1 },
  cutLength: { type: Number, default: 0 },
  unitOfMeasure: { type: String, default: 'mm' }
}, { _id: false });

const ToolRequirementSchema = new mongoose.Schema({
  toolCode: { type: String, default: '' },
  toolName: { type: String, required: true },
  size: { type: String, default: '', trim: true },
  quantityRequired: { type: Number, required: true, default: 1 },
  sectionName: { type: String, default: '', trim: true },
  programFileName: { type: String, default: '', trim: true }
}, { _id: false });

const MachineRequirementSchema = new mongoose.Schema({
  machineCode: { type: String, default: '' },
  machineName: { type: String, required: true }
}, { _id: false });

const SetupRequirementSchema = new mongoose.Schema({
  setupNumber: { type: Number, default: 1 },
  setupName: { type: String, default: '', trim: true }
}, { _id: false });

const ItemRequirementSchema = new mongoose.Schema({
  itemName: {
    type: String,
    required: true,
    trim: true
  },
  itemCode: {
    type: String,
    trim: true,
    default: ''
  },
  projectName: {
    type: String,
    trim: true,
    default: ''
  },
  description: {
    type: String,
    default: ''
  },
  hrcRequirement: {
    type: String,
    default: ''
  },
  rawMaterials: [RawMaterialRequirementSchema],
  machines: [MachineRequirementSchema],
  tools: [ToolRequirementSchema],
  setups: [SetupRequirementSchema],
  runsPerPiece: {
    type: Number,
    default: 1,
    min: 1
  },
  photos: {
    type: [String],
    default: []
  },
  photo: {
    type: String,
    default: ''
  },
  documents: [{
    name: { type: String, default: '' },
    url: { type: String, default: '' }
  }],
  notes: {
    type: String,
    default: ''
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('ItemRequirement', ItemRequirementSchema);
