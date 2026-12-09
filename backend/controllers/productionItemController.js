const ProductionItem = require('../models/ProductionItem');

// @desc    Get all production items with search & filters
// @route   GET /api/production-items
exports.getAllItems = async (req, res) => {
  try {
    const { search, stockStatus, itemType } = req.query;
    let query = { isActive: true };

    if (search && search.trim()) {
      const s = search.trim();
      query.$or = [
        { itemName: { $regex: s, $options: 'i' } },
        { itemCode: { $regex: s, $options: 'i' } },
        { drawingNo: { $regex: s, $options: 'i' } },
        { customerName: { $regex: s, $options: 'i' } },
        { productName: { $regex: s, $options: 'i' } },
        { grade: { $regex: s, $options: 'i' } }
      ];
    }

    if (itemType && itemType !== 'all') {
      query.itemType = itemType;
    }

    let items = await ProductionItem.find(query).sort({ itemName: 1 });

    if (stockStatus) {
      if (stockStatus === 'in_stock') {
        items = items.filter(item => (item.stockQty || 0) > (item.minStockQty || 0));
      } else if (stockStatus === 'low_stock') {
        items = items.filter(item => (item.stockQty || 0) > 0 && (item.stockQty || 0) <= (item.minStockQty || 0));
      } else if (stockStatus === 'out_of_stock') {
        items = items.filter(item => (item.stockQty || 0) <= 0);
      }
    }

    const formattedItems = items.map(item => {
      return typeof item.toObject === 'function' ? item.toObject() : { ...item };
    });

    res.json(formattedItems);
  } catch (error) {
    console.error('Error fetching production items:', error);
    res.status(500).json({ message: 'Server error fetching production items', error: error.message });
  }
};

// @desc    Get single production item by ID
// @route   GET /api/production-items/:id
exports.getItemById = async (req, res) => {
  try {
    const item = await ProductionItem.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Production item not found' });
    }
    const obj = typeof item.toObject === 'function' ? item.toObject() : { ...item };
    res.json(obj);
  } catch (error) {
    console.error('Error fetching production item by ID:', error);
    res.status(500).json({ message: 'Server error fetching production item', error: error.message });
  }
};

// @desc    Create new production item
// @route   POST /api/production-items
exports.createItem = async (req, res) => {
  try {
    const {
      itemName,
      itemCode,
      projectName,
      description,
      drawingNo,
      grade,
      unit,
      hsn,
      sellingPrice,
      discount,
      discountType,
      gstType,
      gstRate,
      totalRate,
      stockQty,
      spareStockQty,
      photos,
      photo,
      documents,
      notes
    } = req.body;

    if (!itemName || !itemName.trim()) {
      return res.status(400).json({ message: 'Item Name is required' });
    }

    const trimmedName = itemName.trim();
    const trimmedCode = (itemCode || '').trim();
    const trimmedProject = (projectName || description || '').trim();

    // Check uniqueness: itemCode if provided, otherwise itemName
    if (trimmedCode) {
      const existingCode = await ProductionItem.findOne({
        itemCode: { $regex: new RegExp(`^${trimmedCode.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
      });
      if (existingCode) {
        return res.status(400).json({ message: `Production item with Item Code "${trimmedCode}" already exists.` });
      }
    } else {
      const existing = await ProductionItem.findOne({
        itemName: { $regex: new RegExp(`^${trimmedName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
      });
      if (existing) {
        return res.status(400).json({ message: `Production item "${trimmedName}" already exists. Please provide a unique Item Code to add an item with the same name.` });
      }
    }

    const initialStock = Number(stockQty) || 0;
    const stockHistory = initialStock > 0 ? [{
      date: new Date(),
      changeQty: initialStock,
      finalQty: initialStock,
      type: 'INITIAL',
      reason: 'Initial stock on creation',
      updatedBy: req.user ? req.user.username : 'Admin'
    }] : [];

    const newItem = new ProductionItem({
      itemName: trimmedName,
      itemCode: trimmedCode,
      projectName: trimmedProject,
      description: trimmedProject,
      drawingNo: (drawingNo || '').trim(),
      grade: (grade || '').trim(),
      unit: (unit || 'PCS').trim(),
      hsn: (hsn || '').trim(),
      sellingPrice: Number(sellingPrice) || 0,
      discount: Number(discount) || 0,
      discountType: discountType || '%',
      gstType: gstType || 'without_gst',
      gstRate: Number(gstRate) || 18,
      totalRate: Number(totalRate) || 0,
      stockQty: initialStock,
      spareStockQty: Number(spareStockQty) || 0,
      photos: Array.isArray(photos) ? photos : (photo ? [photo] : []),
      photo: photo || (Array.isArray(photos) && photos.length > 0 ? photos[0] : ''),
      documents: Array.isArray(documents) ? documents : [],
      notes: (notes || '').trim(),
      stockHistory
    });

    const saved = await newItem.save();
    res.status(201).json(saved);
  } catch (error) {
    console.error('Error creating production item:', error);
    res.status(500).json({ message: 'Server error saving production item', error: error.message });
  }
};

// @desc    Update production item
// @route   PUT /api/production-items/:id
exports.updateItem = async (req, res) => {
  try {
    const item = await ProductionItem.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Production item not found' });
    }

    const previousName = item.itemName;
    const previousCode = item.itemCode;

    const {
      itemName,
      itemCode,
      projectName,
      description,
      drawingNo,
      grade,
      unit,
      hsn,
      sellingPrice,
      discount,
      discountType,
      gstType,
      gstRate,
      totalRate,
      stockQty,
      spareStockQty,
      photos,
      photo,
      documents,
      notes,
      isActive
    } = req.body;

    if (itemName && itemName.trim()) {
      item.itemName = itemName.trim();
    }
    if (itemCode !== undefined) {
      const trimmedCode = (itemCode || '').trim();
      if (trimmedCode) {
        const conflict = await ProductionItem.findOne({
          _id: { $ne: req.params.id },
          itemCode: { $regex: new RegExp(`^${trimmedCode.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
        });
        if (conflict) {
          return res.status(400).json({ message: `Another item with Item Code "${trimmedCode}" already exists.` });
        }
      }
      item.itemCode = trimmedCode;
    }
    if (projectName !== undefined || description !== undefined) {
      const val = ((projectName !== undefined ? projectName : '') || (description !== undefined ? description : '')).trim();
      item.projectName = val;
      item.description = val;
    }
    if (drawingNo !== undefined) item.drawingNo = (drawingNo || '').trim();
    if (grade !== undefined) item.grade = (grade || '').trim();
    if (unit !== undefined) item.unit = (unit || 'PCS').trim();
    if (hsn !== undefined) item.hsn = (hsn || '').trim();
    if (sellingPrice !== undefined) item.sellingPrice = Number(sellingPrice) || 0;
    if (discount !== undefined) item.discount = Number(discount) || 0;
    if (discountType !== undefined) item.discountType = discountType || '%';
    if (gstType !== undefined) item.gstType = gstType || 'without_gst';
    if (gstRate !== undefined) item.gstRate = Number(gstRate) || 18;
    if (totalRate !== undefined) item.totalRate = Number(totalRate) || 0;
    if (photos !== undefined) item.photos = Array.isArray(photos) ? photos : [];
    if (photo !== undefined) item.photo = photo || (item.photos.length > 0 ? item.photos[0] : '');
    if (documents !== undefined) item.documents = Array.isArray(documents) ? documents : [];
    if (notes !== undefined) item.notes = (notes || '').trim();
    if (isActive !== undefined) item.isActive = !!isActive;

    if (spareStockQty !== undefined) item.spareStockQty = Number(spareStockQty) || 0;

    // Handle stock update with history
    if (stockQty !== undefined && Number(stockQty) !== item.stockQty) {
      const newStock = Number(stockQty) || 0;
      const change = newStock - item.stockQty;
      item.stockHistory.push({
        date: new Date(),
        changeQty: change,
        finalQty: newStock,
        type: change >= 0 ? 'ADD' : 'DEDUCT',
        reason: 'Manual stock update',
        updatedBy: req.user ? req.user.username : 'Admin'
      });
      item.stockQty = newStock;
    }

    const updated = await item.save();

    // ── Cascade sync update to ItemRequirement (BOM recipes) & ItemMaster ──
    try {
      const ItemRequirement = require('../models/ItemRequirement');
      const ItemMaster = require('../models/ItemMaster');

      const updateFieldsReq = {};
      const updateFieldsMaster = {};

      if (item.itemName) {
        updateFieldsReq.itemName = item.itemName;
        updateFieldsMaster.name = item.itemName;
      }
      if (item.itemCode !== undefined) {
        updateFieldsReq.itemCode = item.itemCode;
        updateFieldsMaster.itemCode = item.itemCode;
      }
      if (item.projectName !== undefined) {
        updateFieldsReq.projectName = item.projectName;
        updateFieldsMaster.projectName = item.projectName;
      }
      if (item.description !== undefined) {
        updateFieldsReq.description = item.description;
        updateFieldsMaster.description = item.description;
      }
      if (item.drawingNo !== undefined) {
        updateFieldsMaster.drawingNo = item.drawingNo;
      }
      if (item.grade !== undefined) {
        updateFieldsMaster.grade = item.grade;
      }

      const prevCleanName = (previousName || '').trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const prevTrimmedCode = (previousCode || '').trim();

      let matchFilterReq = {};
      let matchFilterMaster = {};

      if (prevTrimmedCode) {
        matchFilterReq = {
          $or: [
            { itemCode: prevTrimmedCode },
            { itemName: { $regex: new RegExp(`^${prevCleanName}$`, 'i') } }
          ]
        };
        matchFilterMaster = {
          $or: [
            { itemCode: prevTrimmedCode },
            { name: { $regex: new RegExp(`^${prevCleanName}$`, 'i') } }
          ]
        };
      } else if (prevCleanName) {
        matchFilterReq = { itemName: { $regex: new RegExp(`^${prevCleanName}$`, 'i') } };
        matchFilterMaster = { name: { $regex: new RegExp(`^${prevCleanName}$`, 'i') } };
      }

      if (Object.keys(matchFilterReq).length > 0) {
        await ItemRequirement.updateMany(matchFilterReq, { $set: updateFieldsReq });
        await ItemMaster.updateMany(matchFilterMaster, { $set: updateFieldsMaster });
      }
    } catch (syncErr) {
      console.error('Error cascading item update to ItemRequirement/ItemMaster:', syncErr);
    }

    res.json(updated);
  } catch (error) {
    console.error('Error updating production item:', error);
    res.status(500).json({ message: 'Server error updating production item', error: error.message });
  }
};

// @desc    Adjust stock quantity (+, -, or Set)
// @route   PATCH /api/production-items/:id/stock
exports.adjustStock = async (req, res) => {
  try {
    const item = await ProductionItem.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Production item not found' });
    }

    const { changeQty, type, reason } = req.body; // type: 'ADD', 'DEDUCT', 'SET'
    const qtyNum = Number(changeQty) || 0;
    let newStock = item.stockQty;

    if (type === 'ADD') {
      newStock += qtyNum;
    } else if (type === 'DEDUCT') {
      newStock = Math.max(0, newStock - qtyNum);
    } else if (type === 'SET') {
      newStock = Math.max(0, qtyNum);
    }

    item.stockHistory.push({
      date: new Date(),
      changeQty: qtyNum,
      finalQty: newStock,
      type: type || 'SET',
      reason: reason || 'Stock adjustment',
      updatedBy: req.user ? req.user.username : 'Admin'
    });

    item.stockQty = newStock;
    const updated = await item.save();
    res.json(updated);
  } catch (error) {
    console.error('Error adjusting stock:', error);
    res.status(500).json({ message: 'Server error adjusting stock', error: error.message });
  }
};

// @desc    Adjust spare stock quantity (+, -, or Set)
// @route   PATCH /api/production-items/:id/spare-stock
exports.adjustSpareStock = async (req, res) => {
  try {
    const item = await ProductionItem.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Production item not found' });
    }

    const { changeQty, type, reason } = req.body; // type: 'SPARE_ADD', 'SPARE_DEDUCT', 'SET'
    const qtyNum = Number(changeQty) || 0;
    let newSpareStock = item.spareStockQty || 0;

    if (type === 'SPARE_ADD' || type === 'ADD') {
      newSpareStock += qtyNum;
    } else if (type === 'SPARE_DEDUCT' || type === 'DEDUCT') {
      newSpareStock = Math.max(0, newSpareStock - qtyNum);
    } else if (type === 'SET') {
      newSpareStock = Math.max(0, qtyNum);
    }

    item.stockHistory.push({
      date: new Date(),
      changeQty: qtyNum,
      finalQty: newSpareStock,
      type: type || 'SPARE_ADD',
      reason: reason || 'Spare stock adjustment',
      updatedBy: req.user ? req.user.username : 'Admin'
    });

    item.spareStockQty = newSpareStock;
    const updated = await item.save();
    res.json(updated);
  } catch (error) {
    console.error('Error adjusting spare stock:', error);
    res.status(500).json({ message: 'Server error adjusting spare stock', error: error.message });
  }
};

// @desc    Fulfill customer replacement or extra order from Spare Stock
// @route   POST /api/production-items/:id/fulfill-customer-spare
exports.fulfillCustomerFromSpare = async (req, res) => {
  try {
    const item = await ProductionItem.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Production item not found' });
    }

    const { customerName, orderId, qty, reasonType, notes } = req.body;
    const qtyNum = Number(qty) || 0;

    if (qtyNum <= 0) {
      return res.status(400).json({ message: 'Quantity must be greater than 0' });
    }

    if ((item.spareStockQty || 0) < qtyNum) {
      return res.status(400).json({ 
        message: `Insufficient spare stock. Available: ${item.spareStockQty || 0} ${item.unit}` 
      });
    }

    const newSpareStock = Math.max(0, (item.spareStockQty || 0) - qtyNum);
    const reasonText = `Spare stock dispatched for Customer: "${customerName || 'Customer'}" (${reasonType || 'Replacement'} for Order #${orderId || 'N/A'})${notes ? ' - ' + notes : ''}`;

    item.stockHistory.push({
      date: new Date(),
      changeQty: qtyNum,
      finalQty: newSpareStock,
      type: 'SPARE_DEDUCT',
      reason: reasonText,
      updatedBy: req.user ? req.user.username : (req.body.updatedBy || 'Admin')
    });

    item.spareStockQty = newSpareStock;
    const updated = await item.save();

    // Also record in ProductionHistory for full audit trail across system
    const ProductionHistory = require('../models/ProductionHistory');
    await ProductionHistory.create({
      orderId: orderId || 'SPARE-DISPATCH',
      itemName: item.itemName,
      customerName: customerName || 'Customer',
      operatorName: req.user ? req.user.username : 'Admin',
      goodQty: qtyNum,
      actionType: 'SPARE_DISPATCH_REPLACEMENT',
      remarks: reasonText,
      timestamp: new Date()
    });

    res.json({
      message: 'Spare stock successfully allocated and dispatched for customer replacement',
      item: updated
    });
  } catch (error) {
    console.error('Error fulfilling customer from spare:', error);
    res.status(500).json({ message: 'Server error fulfilling customer from spare', error: error.message });
  }
};

// @desc    Delete production item
// @route   DELETE /api/production-items/:id
exports.deleteItem = async (req, res) => {
  try {
    const item = await ProductionItem.findById(req.params.id);
    if (!item) {
      return res.status(404).json({ message: 'Production item not found' });
    }
    await ProductionItem.findByIdAndDelete(req.params.id);
    res.json({ message: 'Production item removed successfully' });
  } catch (error) {
    console.error('Error deleting production item:', error);
    res.status(500).json({ message: 'Server error deleting production item', error: error.message });
  }
};
