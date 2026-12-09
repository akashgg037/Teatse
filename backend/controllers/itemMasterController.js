const ItemMaster = require('../models/ItemMaster');
const Order = require('../models/Order');
const Customer = require('../models/Customer');

// @desc    Get all items from item master
// @route   GET /api/items
exports.getAllItems = async (req, res) => {
  try {
    const { search } = req.query;
    let query = {};
    if (search) {
      query = {
        $or: [
          { name: { $regex: search, $options: 'i' } },
          { itemCode: { $regex: search, $options: 'i' } },
          { customerName: { $regex: search, $options: 'i' } },
          { grade: { $regex: search, $options: 'i' } }
        ]
      };
    }
    const items = await ItemMaster.find(query).sort({ name: 1 });
    res.json(items);
  } catch (error) {
    console.error('Error fetching item master items:', error);
    res.status(500).json({ message: 'Server error fetching item master items', error: error.message });
  }
};

// @desc    Get single item by ID
// @route   GET /api/items/:id
exports.getItemById = async (req, res) => {
  try {
    const item = await ItemMaster.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Item not found in master' });
    }
    res.json(item);
  } catch (error) {
    console.error('Error fetching item by ID:', error);
    res.status(500).json({ message: 'Server error fetching item', error: error.message });
  }
};

// @desc    Create or upsert item in ItemMaster
// @route   POST /api/items
exports.createItem = async (req, res) => {
  try {
    const { name, itemCode, drawingNo, customerName, productName, projectName, description, grade, hrcRequirement, photos, photo, documents, notes } = req.body;

    if (!name || !name.trim()) {
      return res.status(400).json({ message: 'Item Name is required' });
    }

    const trimmedName = name.trim();
    const baseName = trimmedName.replace(/\s+Lot#\d+.*$/i, '').trim();
    const trimmedCode = (itemCode || '').trim();
    const proj = (projectName || productName || description || '').trim();

    let query = {};
    if (trimmedCode) {
      query = { itemCode: { $regex: new RegExp(`^${trimmedCode.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') } };
    } else if (proj) {
      query = {
        name: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') },
        $or: [
          { projectName: { $regex: new RegExp(`^${proj.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') } },
          { productName: { $regex: new RegExp(`^${proj.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') } }
        ]
      };
    } else {
      query = { name: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') } };
    }

    let item = await ItemMaster.findOne(query);

    if (item) {
      if (trimmedCode) item.itemCode = trimmedCode;
      if (drawingNo !== undefined) item.drawingNo = (drawingNo || '').trim();
      if (customerName) item.customerName = customerName.trim();
      if (productName || proj) item.productName = (productName || proj).trim();
      if (proj) item.projectName = proj;
      if (description) item.description = description.trim();
      if (grade) item.grade = grade.trim();
      if (hrcRequirement) item.hrcRequirement = hrcRequirement.trim();
      if (Array.isArray(photos) && photos.length > 0) item.photos = photos;
      if (photo) item.photo = photo;
      if (Array.isArray(documents) && documents.length > 0) item.documents = documents;
      if (notes) item.notes = notes;
      const updated = await item.save();
      return res.json(updated);
    }

    const newItem = new ItemMaster({
      name: baseName,
      itemCode: trimmedCode,
      projectName: proj,
      description: (description || proj || '').trim(),
      drawingNo: (drawingNo || '').trim(),
      customerName: (customerName || '').trim(),
      productName: (productName || proj || '').trim(),
      grade: (grade || '').trim(),
      hrcRequirement: (hrcRequirement || '').trim(),
      photos: Array.isArray(photos) ? photos : (photo ? [photo] : []),
      photo: photo || (Array.isArray(photos) && photos.length > 0 ? photos[0] : ''),
      documents: Array.isArray(documents) ? documents : [],
      notes: (notes || '').trim()
    });

    const saved = await newItem.save();
    res.status(201).json(saved);
  } catch (error) {
    console.error('Error creating/upserting item:', error);
    res.status(500).json({ message: 'Server error saving item', error: error.message });
  }
};

// @desc    Update item in ItemMaster
// @route   PUT /api/items/:id
exports.updateItem = async (req, res) => {
  try {
    const { name, itemCode, drawingNo, customerName, productName, projectName, description, grade, hrcRequirement, photos, photo, documents, notes } = req.body;
    const item = await ItemMaster.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Item not found' });
    }

    if (name && name.trim()) {
      item.name = name.trim();
    }
    if (itemCode !== undefined) {
      const trimmedCode = (itemCode || '').trim();
      if (trimmedCode) {
        const conflict = await ItemMaster.findOne({
          _id: { $ne: req.params.id },
          itemCode: { $regex: new RegExp(`^${trimmedCode.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
        });
        if (conflict) {
          return res.status(400).json({ message: `Another item with Item Code "${trimmedCode}" already exists.` });
        }
      }
      item.itemCode = trimmedCode;
    }
    if (projectName !== undefined) item.projectName = (projectName || '').trim();
    if (description !== undefined) item.description = (description || '').trim();
    if (drawingNo !== undefined) item.drawingNo = (drawingNo || '').trim();
    if (customerName !== undefined) item.customerName = (customerName || '').trim();
    if (productName !== undefined) item.productName = (productName || '').trim();
    if (grade !== undefined) item.grade = (grade || '').trim();
    if (hrcRequirement !== undefined) item.hrcRequirement = (hrcRequirement || '').trim();
    if (photos !== undefined) item.photos = Array.isArray(photos) ? photos : [];
    if (photo !== undefined) item.photo = photo || '';
    if (documents !== undefined) item.documents = Array.isArray(documents) ? documents : [];
    if (notes !== undefined) item.notes = (notes || '').trim();

    const updated = await item.save();
    res.json(updated);
  } catch (error) {
    console.error('Error updating item:', error);
    res.status(500).json({ message: 'Server error updating item', error: error.message });
  }
};

// @desc    Delete item from ItemMaster
// @route   DELETE /api/items/:id
exports.deleteItem = async (req, res) => {
  try {
    const item = await ItemMaster.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Item not found' });
    }
    await ItemMaster.findByIdAndDelete(req.params.id);
    res.json({ message: 'Item deleted from master' });
  } catch (error) {
    console.error('Error deleting item:', error);
    res.status(500).json({ message: 'Server error deleting item', error: error.message });
  }
};

// Helper / controller to sync historical items from orders & customer catalogs
exports.syncItemsFromOrdersAndCustomers = async (req, res) => {
  try {
    const result = await exports.runHistoricalItemSync();
    if (res) {
      res.json({ message: 'Item sync complete', ...result });
    }
  } catch (error) {
    console.error('Error syncing items:', error);
    if (res) {
      res.status(500).json({ message: 'Server error syncing items', error: error.message });
    }
  }
};

// Internal sync function
exports.runHistoricalItemSync = async () => {
  let syncedCount = 0;
  try {
    // 1. Sync from Customer Catalogs
    const customers = await Customer.find({});
    for (const c of customers) {
      if (c.products && Array.isArray(c.products)) {
        for (const p of c.products) {
          if (p.components && Array.isArray(p.components)) {
            for (const comp of p.components) {
              if (!comp.name) continue;
              const baseName = comp.name.replace(/\s+Lot#\d+.*$/i, '').trim();
              if (!baseName) continue;

              const existing = await ItemMaster.findOne({
                name: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
              });

              if (!existing) {
                await ItemMaster.create({
                  name: baseName,
                  customerName: c.name || '',
                  productName: p.name || '',
                  photos: comp.photos || (comp.photo ? [comp.photo] : []),
                  photo: comp.photo || (comp.photos && comp.photos.length > 0 ? comp.photos[0] : ''),
                  documents: comp.documents || []
                });
                syncedCount++;
              }
            }
          }
        }
      }
    }

    // 2. Sync from Existing Orders
    const orders = await Order.find({});
    for (const o of orders) {
      if (o.items && Array.isArray(o.items)) {
        for (const item of o.items) {
          if (!item.name) continue;
          const baseName = item.name.replace(/\s+Lot#\d+.*$/i, '').trim();
          if (!baseName) continue;

          const existing = await ItemMaster.findOne({
            name: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
          });

          if (!existing) {
            await ItemMaster.create({
              name: baseName,
              customerName: o.customerName || '',
              productName: item.productName || o.productName || '',
              grade: item.grade || item.materialRequired || '',
              hrcRequirement: item.hrcRequirement || '',
              photos: item.componentPhotos || (item.componentPhoto ? [item.componentPhoto] : []),
              photo: item.componentPhoto || (item.componentPhotos && item.componentPhotos.length > 0 ? item.componentPhotos[0] : ''),
              documents: item.componentDocuments || []
            });
            syncedCount++;
          }
        }
      }
    }

    console.log(`[ItemMaster] Historical sync complete. Synced ${syncedCount} new items.`);
    return { syncedCount };
  } catch (err) {
    console.error('[ItemMaster] Error in runHistoricalItemSync:', err);
    return { error: err.message };
  }
};
