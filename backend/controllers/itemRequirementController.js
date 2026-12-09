const ItemRequirement = require('../models/ItemRequirement');

// @desc    Get all item requirements
// @route   GET /api/item-requirements
exports.getAllItemRequirements = async (req, res) => {
  try {
    const { search } = req.query;
    let query = {};
    if (search) {
      query = {
        $or: [
          { itemName: { $regex: search, $options: 'i' } },
          { itemCode: { $regex: search, $options: 'i' } },
          { description: { $regex: search, $options: 'i' } }
        ]
      };
    }
    const items = await ItemRequirement.find(query).sort({ itemName: 1 });
    res.json(items);
  } catch (error) {
    console.error('Error fetching item requirements:', error);
    res.status(500).json({ message: 'Server error fetching item requirements', error: error.message });
  }
};

// @desc    Get item requirement by code
// @route   GET /api/item-requirements/by-code/:code
exports.getItemRequirementByCode = async (req, res) => {
  try {
    const rawCode = decodeURIComponent(req.params.code).trim();
    const item = await ItemRequirement.findOne({
      itemCode: { $regex: new RegExp(`^${rawCode.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
    });

    if (!item) {
      return res.status(404).json({ message: `No predefined requirement found for item code: ${rawCode}` });
    }
    res.json(item);
  } catch (error) {
    console.error('Error fetching item requirement by code:', error);
    res.status(500).json({ message: 'Server error fetching item requirement', error: error.message });
  }
};

// @desc    Get item requirement by name
// @route   GET /api/item-requirements/by-name/:name
exports.getItemRequirementByName = async (req, res) => {
  try {
    const rawName = decodeURIComponent(req.params.name).trim();
    // Normalize base name by removing " Lot#..." if present
    const baseName = rawName.replace(/\s+Lot#\d+.*$/i, '').trim();

    // Try itemCode first (if passed as name), then exact or case-insensitive match on itemName
    const item = await ItemRequirement.findOne({
      $or: [
        { itemCode: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') } },
        { itemName: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') } }
      ]
    });

    if (!item) {
      return res.status(404).json({ message: `No predefined requirement found for item: ${rawName}` });
    }
    res.json(item);
  } catch (error) {
    console.error('Error fetching item requirement by name:', error);
    res.status(500).json({ message: 'Server error fetching item requirement', error: error.message });
  }
};

// @desc    Get single item requirement by ID
// @route   GET /api/item-requirements/:id
exports.getItemRequirementById = async (req, res) => {
  try {
    const item = await ItemRequirement.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Item requirement not found' });
    }
    res.json(item);
  } catch (error) {
    console.error('Error fetching item requirement by ID:', error);
    res.status(500).json({ message: 'Server error fetching item requirement', error: error.message });
  }
};

// @desc    Create new item requirement
// @route   POST /api/item-requirements
exports.createItemRequirement = async (req, res) => {
  try {
    const { itemName, itemCode, projectName, description, hrcRequirement, rawMaterials, machines, tools, setups, runsPerPiece, photos, photo, documents, notes } = req.body;

    if (!itemName || !itemName.trim()) {
      return res.status(400).json({ message: 'Item Name is required' });
    }

    const trimmedName = itemName.trim();
    const trimmedCode = (itemCode || '').trim();
    const trimmedProject = (projectName || description || '').trim();

    // Check uniqueness by itemCode if present, otherwise by itemName
    let existing = null;
    if (trimmedCode) {
      existing = await ItemRequirement.findOne({
        itemCode: { $regex: new RegExp(`^${trimmedCode.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
      });
      if (existing) {
        return res.status(400).json({ message: `An item requirement configuration for Item Code "${trimmedCode}" (${existing.itemName}) already exists.` });
      }
    } else {
      existing = await ItemRequirement.findOne({
        itemName: { $regex: new RegExp(`^${trimmedName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
      });
      if (existing) {
        return res.status(400).json({ message: `An item requirement configuration for "${trimmedName}" already exists. Set a unique Item Code to add variations.` });
      }
    }

    const newItem = new ItemRequirement({
      itemName: trimmedName,
      itemCode: trimmedCode,
      projectName: trimmedProject,
      description: (description || trimmedProject || '').trim(),
      hrcRequirement: (hrcRequirement || '').trim(),
      rawMaterials: Array.isArray(rawMaterials) ? rawMaterials : [],
      machines: Array.isArray(machines) ? machines : [],
      tools: Array.isArray(tools) ? tools : [],
      setups: Array.isArray(setups) ? setups : [],
      runsPerPiece: Number(runsPerPiece) || 1,
      photos: Array.isArray(photos) ? photos : (photo ? [photo] : []),
      photo: photo || (Array.isArray(photos) && photos.length > 0 ? photos[0] : ''),
      documents: Array.isArray(documents) ? documents : [],
      notes: (notes || '').trim()
    });

    const saved = await newItem.save();
    res.status(201).json(saved);
  } catch (error) {
    console.error('Error creating item requirement:', error);
    res.status(500).json({ message: 'Server error creating item requirement', error: error.message });
  }
};

// @desc    Update item requirement
// @route   PUT /api/item-requirements/:id
exports.updateItemRequirement = async (req, res) => {
  try {
    const { itemName, itemCode, projectName, description, hrcRequirement, rawMaterials, machines, tools, setups, runsPerPiece, photos, photo, documents, notes } = req.body;

    const item = await ItemRequirement.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Item requirement not found' });
    }

    if (itemName && itemName.trim()) {
      item.itemName = itemName.trim();
    }

    if (itemCode !== undefined) {
      const trimmedCode = (itemCode || '').trim();
      if (trimmedCode) {
        const conflict = await ItemRequirement.findOne({
          _id: { $ne: req.params.id },
          itemCode: { $regex: new RegExp(`^${trimmedCode.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
        });
        if (conflict) {
          return res.status(400).json({ message: `Another item requirement with Item Code "${trimmedCode}" already exists.` });
        }
      }
      item.itemCode = trimmedCode;
    }

    if (projectName !== undefined) item.projectName = (projectName || '').trim();
    if (description !== undefined) item.description = (description || '').trim();
    if (hrcRequirement !== undefined) item.hrcRequirement = (hrcRequirement || '').trim();
    if (rawMaterials !== undefined) item.rawMaterials = Array.isArray(rawMaterials) ? rawMaterials : [];
    if (machines !== undefined) item.machines = Array.isArray(machines) ? machines : [];
    if (tools !== undefined) item.tools = Array.isArray(tools) ? tools : [];
    if (setups !== undefined) item.setups = Array.isArray(setups) ? setups : [];
    if (runsPerPiece !== undefined) item.runsPerPiece = Number(runsPerPiece) || 1;
    if (photos !== undefined) item.photos = Array.isArray(photos) ? photos : [];
    if (photo !== undefined) item.photo = photo || '';
    if (documents !== undefined) item.documents = Array.isArray(documents) ? documents : [];
    if (notes !== undefined) item.notes = (notes || '').trim();

    const updated = await item.save();
    res.json(updated);
  } catch (error) {
    console.error('Error updating item requirement:', error);
    res.status(500).json({ message: 'Server error updating item requirement', error: error.message });
  }
};

// @desc    Delete item requirement
// @route   DELETE /api/item-requirements/:id
exports.deleteItemRequirement = async (req, res) => {
  try {
    const item = await ItemRequirement.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Item requirement not found' });
    }
    await ItemRequirement.findByIdAndDelete(req.params.id);
    res.json({ message: 'Item requirement deleted successfully' });
  } catch (error) {
    console.error('Error deleting item requirement:', error);
    res.status(500).json({ message: 'Server error deleting item requirement', error: error.message });
  }
};
