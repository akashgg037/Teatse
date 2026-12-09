const UnitMaster = require('../models/UnitMaster');

// Default units to seed when none exist
const DEFAULT_UNITS = [
  { name: 'MT', isDefault: false },
  { name: 'Kgs', isDefault: true },
  { name: 'm', isDefault: false },
  { name: 'ft', isDefault: false },
  { name: 'in', isDefault: false },
  { name: 'cm', isDefault: false },
  { name: 'mm', isDefault: false },
  { name: 'Nos', isDefault: false }
];

// ─── GET all units ───────────────────────────────────────────────────────────
exports.getUnits = async (req, res) => {
  try {
    let units = await UnitMaster.find({});

    // Seed defaults if collection is empty
    if (units.length === 0) {
      await UnitMaster.insertMany(DEFAULT_UNITS);
      units = await UnitMaster.find({});
    }

    // Perform case-insensitive ascending sorting
    units.sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));

    res.json(units);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── ADD a unit ──────────────────────────────────────────────────────────────
exports.addUnit = async (req, res) => {
  try {
    const { name, description } = req.body;
    if (!name || name.trim() === '') {
      return res.status(400).json({ message: 'Unit name is required.' });
    }

    const normName = name.trim();

    // Check duplicate
    const existing = await UnitMaster.findOne({ name: { $regex: `^${normName}$`, $options: 'i' } });
    if (existing) {
      return res.status(409).json({ message: `Unit "${normName}" already exists.` });
    }

    const unit = new UnitMaster({ name: normName, description: description || '', isDefault: false });
    await unit.save();
    res.status(201).json(unit);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── UPDATE a unit ───────────────────────────────────────────────────────────
exports.updateUnit = async (req, res) => {
  try {
    const { id } = req.params;
    const { name, description } = req.body;

    if (!name || name.trim() === '') {
      return res.status(400).json({ message: 'Unit name is required.' });
    }

    const normName = name.trim();

    // Check duplicate name on other records
    const duplicate = await UnitMaster.findOne({ _id: { $ne: id }, name: { $regex: `^${normName}$`, $options: 'i' } });
    if (duplicate) {
      return res.status(409).json({ message: `Another unit with name "${normName}" already exists.` });
    }

    const unit = await UnitMaster.findByIdAndUpdate(
      id,
      { name: normName, description: description || '' },
      { new: true }
    );

    if (!unit) return res.status(404).json({ message: 'Unit not found.' });
    res.json(unit);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── DELETE a unit ───────────────────────────────────────────────────────────
exports.deleteUnit = async (req, res) => {
  try {
    const { id } = req.params;
    const unit = await UnitMaster.findByIdAndDelete(id);
    if (!unit) return res.status(404).json({ message: 'Unit not found.' });
    res.json({ message: 'Unit deleted successfully.' });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── TOGGLE DEFAULT UNIT ─────────────────────────────────────────────────────
exports.toggleDefaultUnit = async (req, res) => {
  try {
    const { id } = req.params;
    
    // Check if unit exists
    const target = await UnitMaster.findById(id);
    if (!target) return res.status(404).json({ message: 'Unit not found.' });

    // Set all units isDefault to false
    await UnitMaster.updateMany({}, { isDefault: false });

    // Enable selected unit as default
    target.isDefault = true;
    await target.save();

    res.json({ message: `"${target.name}" is now the default display unit.`, unit: target });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
