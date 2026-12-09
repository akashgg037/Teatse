const GradeMaster = require('../models/GradeMaster');

// Default grades to seed when none exist
const DEFAULT_GRADES = ['EN 8', 'EN 24', 'SAE 4140', 'EN 31', 'EN 19'];

// ─── GET all grades ───────────────────────────────────────────────────────────
exports.getGrades = async (req, res) => {
  try {
    let grades = await GradeMaster.find({}).sort({ name: 1 });

    // Seed defaults if collection is empty
    if (grades.length === 0) {
      await GradeMaster.insertMany(
        DEFAULT_GRADES.map((name) => ({ name }))
      );
      grades = await GradeMaster.find({}).sort({ name: 1 });
    }

    res.json(grades);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── ADD a grade ──────────────────────────────────────────────────────────────
exports.addGrade = async (req, res) => {
  try {
    const { name, description } = req.body;
    if (!name || name.trim() === '') {
      return res.status(400).json({ message: 'Grade name is required.' });
    }

    // Check duplicate
    const existing = await GradeMaster.findOne({ name: name.trim() });
    if (existing) {
      return res.status(409).json({ message: `Grade "${name.trim()}" already exists.` });
    }

    const grade = new GradeMaster({ name: name.trim(), description: description || '' });
    await grade.save();
    res.status(201).json(grade);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── UPDATE a grade ───────────────────────────────────────────────────────────
exports.updateGrade = async (req, res) => {
  try {
    const { id } = req.params;
    const { name, description } = req.body;

    if (!name || name.trim() === '') {
      return res.status(400).json({ message: 'Grade name is required.' });
    }

    const grade = await GradeMaster.findByIdAndUpdate(
      id,
      { name: name.trim(), description: description || '' },
      { new: true }
    );

    if (!grade) return res.status(404).json({ message: 'Grade not found.' });
    res.json(grade);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── DELETE a grade ───────────────────────────────────────────────────────────
exports.deleteGrade = async (req, res) => {
  try {
    const { id } = req.params;
    const grade = await GradeMaster.findByIdAndDelete(id);
    if (!grade) return res.status(404).json({ message: 'Grade not found.' });
    res.json({ message: 'Grade deleted successfully.' });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
