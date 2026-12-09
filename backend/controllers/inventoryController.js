const inventoryService = require('../services/inventoryService');
const PurchaseOrder = require('../models/PurchaseOrder');
const RawMaterial = require('../models/RawMaterial');
const { normalizeString } = require('../utils/normalise');
// ─── GET all raw materials ───────────────────────────────────────────────────
exports.getRawMaterials = async (req, res) => {
  try {
    const materials = await RawMaterial.find({});
    const results = [];

    for (const m of materials) {
      const stockVal = Number(m.stock) || 0;
      const matCode = (m.code && m.code.trim().length > 0) ? m.code.trim() : `RM-${m._id.toString()}`;

      results.push({
        id: m._id.toString(),
        code: matCode,
        name: m.name,
        unit: m.unit || 'KGS',
        stock: stockVal,
        availableQty: stockVal,
        pieces: Number(m.pieces) || 0,
        feet: Number(m.feet) || 0,
        meter: Number(m.meter) || 0,
        size: m.diameter || m.size || '',
        minAlert: m.minAlert || 0,
        supplier: m.supplier || 'Not Specified',
        invoiceNo: m.invoiceNo || '',
        invoiceDate: m.invoiceDate || null,
        invoiceFile: m.invoiceFile || '',
        grade: m.grade || '',
        hsn: m.hsn || '',
        rate: Number(m.lastPurchaseRate) || 0,
        hardness: m.hardness || '',
        dimension: m.dimension || '',
        shape: m.shape || '',
        radius: m.radius || '',
        width: m.width || '',
        thickness: m.thickness || '',
      });
    }

    res.json(results);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── Adjust stock manually ────────────────────────────────────────────────────
exports.adjustRawMaterialStock = async (req, res) => {
  try {
    const { code, amount } = req.body;
    const material = await inventoryService.adjustStock(code, amount);
    if (!material) return res.status(404).json({ message: 'Material not found' });
    res.json(material);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── Manually add / update a raw material entry ───────────────────────────────
exports.addRawMaterial = async (req, res) => {
  try {
    const mongoose = require('mongoose');
    const { name, code, unit, stock, minAlert, supplier, overwriteStock, grade, size, hsn, hardness, dimension, shape, radius, width, thickness, invoiceNo, invoiceDate, invoiceFile } = req.body;
    
    if (!name || String(name).trim().length === 0) {
      return res.status(400).json({ message: 'Name is required.' });
    }

    let targetCode = String(code || '').trim();
    if (!targetCode) {
      targetCode = `RM-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
    }

    // 1. Update source of truth in PurchaseOrder if applicable
    if (targetCode.startsWith('RM-')) {
      const itemId = targetCode.replace('RM-', '');
      if (mongoose.Types.ObjectId.isValid(itemId)) {
        const order = await PurchaseOrder.findOne({ "items._id": itemId });
        if (order) {
          const item = order.items.id(itemId);
          if (item) {
            if (name) item.name = name;
            if (unit) item.unit = unit;
            if (grade !== undefined) item.grade = grade;
            if (size !== undefined) item.size = size;
            if (hsn !== undefined) item.hsn = hsn;
            if (hardness !== undefined) item.hardness = hardness;
            if (dimension !== undefined) item.dimension = dimension;
            if (shape !== undefined) item.shape = shape;
            if (radius !== undefined) item.radius = radius;
            if (width !== undefined) item.width = width;
            if (thickness !== undefined) item.thickness = thickness;
            if (overwriteStock) {
              item.qty = stock || 0;
            }
            await order.save();
          }
        }
      }
    }

    // 2. Update RawMaterial collection
    const parsedStock = Number(stock) || 0;
    const sShape = String(shape || '').trim().toLowerCase();
    const parsedRadius = parseFloat(radius) || 0;
    const parsedWidth = parseFloat(width) || 0;
    const parsedThickness = parseFloat(thickness) || 0;
    const parsedSize = parseFloat(String(size || '').replace(/[^\d\.]/g, '')) || 0;

    let weightPerMeter = 0;
    if (sShape === 'round') {
      const dia = parsedRadius > 0 ? (parsedRadius * 2) : parsedSize;
      if (dia > 0) weightPerMeter = (dia * dia) / 162.0;
    } else if (sShape === 'flat') {
      if (parsedWidth > 0 && parsedThickness > 0) {
        weightPerMeter = parsedWidth * parsedThickness * 0.00785;
      }
    } else {
      if (parsedSize > 0) weightPerMeter = (parsedSize * parsedSize) / 162.0;
    }

    const normUnit = String(unit || 'KGS').trim().toUpperCase();
    const unitIsWeight = (normUnit === 'KGS' || normUnit === 'KG' || normUnit === 'MT' || normUnit === 'METRIC TON' || normUnit === 'TON');
    const unitIsLength = (normUnit === 'M' || normUnit === 'FT' || normUnit === 'IN' || normUnit === 'MM' || normUnit === 'CM');

    let finalMeter = 0;
    let finalFeet = 0;
    let finalWeight = 0;

    if (unitIsWeight) {
      finalWeight = (normUnit === 'MT' || normUnit === 'METRIC TON' || normUnit === 'TON') ? parsedStock * 1000.0 : parsedStock;
      if (weightPerMeter > 0) {
        finalMeter = finalWeight / weightPerMeter;
        finalFeet = finalMeter * 3.28084;
      }
    } else if (unitIsLength) {
      if (normUnit === 'M') finalMeter = parsedStock;
      else if (normUnit === 'FT') finalMeter = parsedStock * 0.3048;
      else if (normUnit === 'IN') finalMeter = parsedStock * 0.0254;
      else if (normUnit === 'MM') finalMeter = parsedStock / 1000.0;
      else if (normUnit === 'CM') finalMeter = parsedStock / 100.0;
      finalFeet = finalMeter / 0.3048;
      if (weightPerMeter > 0) {
        finalWeight = finalMeter * weightPerMeter;
      }
    }

    const updateObj = {
      name: String(name).trim(),
      code: targetCode,
      unit: unit || 'KGS',
      minAlert: (minAlert !== undefined && minAlert !== null) ? Number(minAlert) : 0,
      supplier: supplier || 'Not Specified',
      grade: grade || '',
      diameter: size || '',
      hsn: hsn || '',
      hardness: hardness || '',
      dimension: dimension || '',
      shape: shape || '',
      radius: radius || '',
      width: width || '',
      thickness: thickness || '',
      invoiceNo: invoiceNo || '',
      invoiceDate: invoiceDate ? new Date(invoiceDate) : null,
      invoiceFile: invoiceFile || '',
    };

    if (overwriteStock) {
      updateObj.stock = parsedStock;
      updateObj.meter = finalMeter;
      updateObj.feet = finalFeet;
      updateObj.weightKg = finalWeight;
      if (req.body.pieces !== undefined) {
        updateObj.pieces = Number(req.body.pieces) || 0;
      }
    }

    // Lookup existing material by code or by MongoDB _id (if valid ObjectId)
    let filter = { code: targetCode };
    if (mongoose.Types.ObjectId.isValid(targetCode)) {
      filter = { $or: [{ code: targetCode }, { _id: targetCode }] };
    }

    let material = await RawMaterial.findOne(filter);

    if (material) {
      Object.assign(material, updateObj);
      if (!overwriteStock) {
        material.stock = (Number(material.stock) || 0) + parsedStock;
        material.meter = (Number(material.meter) || 0) + finalMeter;
        material.feet = (Number(material.feet) || 0) + finalFeet;
        material.weightKg = (Number(material.weightKg) || 0) + finalWeight;
        if (req.body.pieces !== undefined) {
          material.pieces = (Number(material.pieces) || 0) + (Number(req.body.pieces) || 0);
        }
      }
      await material.save();
    } else {
      material = await RawMaterial.create({
        ...updateObj,
        stock: parsedStock,
        meter: finalMeter,
        feet: finalFeet,
        weightKg: finalWeight,
        pieces: req.body.pieces !== undefined ? Number(req.body.pieces) || 0 : 0,
      });
    }

    res.status(201).json(material);
  } catch (error) {
    console.error('Error in addRawMaterial:', error);
    res.status(500).json({ message: error.message });
  }
};

// ─── GET all tools ────────────────────────────────────────────────────────────
exports.getTools = async (req, res) => {
  try {
    const tools = await inventoryService.findAllTools();
    res.json(tools);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};



// ─── Issue raw material + toolkit for production ──────────────────────────────
// Deducts qty from PurchaseOrder items by name match.
// Marks matching ToolKit(s) as 'In Use'.
// Marks matching ToolKit(s) as 'In Use'.
exports.issueForProduction = async (req, res) => {
  try {
    const MaterialIssue = require('../models/MaterialIssue');
    const RawMaterial = require('../models/RawMaterial');
    const mongoose = require('mongoose');
    const { materialId, materialName, qty, toolName, toolQty, operatorName, orderId, slipNumber } = req.body;
    const results = { materialDeducted: false, toolIssued: false, toolsMarked: 0, warnings: [] };

    // ── Raw Material deduction & Material Issue History logging ─────────────
    if ((materialId && materialId.trim().length > 0) || (materialName && materialName.trim().length > 0)) {
      const cleanMaterialName = (materialName || '').split('|')[0].trim();
      const issueQtyNum = Number(qty) || 0;
      const issuePiecesNum = Number(req.body.pieces) || 0;
      const issueFeetNum = Number(req.body.feet) || 0;
      const issueMeterNum = Number(req.body.meter) || 0;

      // 1. Deduct directly from exact RawMaterial collection stock, pieces, feet, and meter
      try {
        let rawMat = null;

        if (materialId && materialId.trim().length > 0) {
          const cleanId = materialId.trim();
          if (mongoose.Types.ObjectId.isValid(cleanId)) {
            rawMat = await RawMaterial.findById(cleanId);
          }
          if (!rawMat) {
            rawMat = await RawMaterial.findOne({ code: cleanId });
          }
        }

        if (!rawMat && materialName && materialName.trim().length > 0) {
          const escapedName = cleanMaterialName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
          rawMat = await RawMaterial.findOne({ name: { $regex: `^${escapedName}$`, $options: 'i' } }) ||
                   await RawMaterial.findOne({ name: cleanMaterialName });
        }

        if (rawMat) {
          if (issueQtyNum > 0) {
            rawMat.stock = Math.max(0, (Number(rawMat.stock) || 0) - issueQtyNum);
          }
          if (issuePiecesNum > 0) {
            rawMat.pieces = Math.max(0, (Number(rawMat.pieces) || 0) - issuePiecesNum);
          }
          if (issueFeetNum > 0) {
            rawMat.feet = Math.max(0, (Number(rawMat.feet) || 0) - issueFeetNum);
          }
          if (issueMeterNum > 0) {
            rawMat.meter = Math.max(0, (Number(rawMat.meter) || 0) - issueMeterNum);
          }
          await rawMat.save();
          results.materialDeducted = true;
          console.log(`Deducted ${issueQtyNum} stock, ${issuePiecesNum} pieces, ${issueFeetNum} feet, and ${issueMeterNum} meter from RawMaterial [${rawMat.code}] "${rawMat.name}".`);
        }
      } catch (matDeductErr) {
        console.error('Error deducting from RawMaterial collection:', matDeductErr.message);
      }

      // 2. Also deduct from PurchaseOrder items if matching
      try {
        if (issueQtyNum > 0) {
          const PurchaseOrder = require('../models/PurchaseOrder');
          const firstWord = cleanMaterialName.split(' ')[0].replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
          const regex = new RegExp(firstWord, 'i');
          const pos = await PurchaseOrder.find({ 'items.name': regex });
          let remaining = issueQtyNum;

          for (const po of pos) {
            if (remaining <= 0) break;
            for (let i = 0; i < po.items.length; i++) {
              if (remaining <= 0) break;
              if (regex.test(po.items[i].name)) {
                const available = Number(po.items[i].qty) || 0;
                const deduct = Math.min(available, remaining);
                po.items[i].qty = Math.max(0, available - deduct);
                remaining -= deduct;
              }
            }
            await po.save();
          }
        }
      } catch (poErr) {
        console.error('PO stock deduction error (non-fatal):', poErr.message);
      }

      // 3. Fetch material specs to log issue history
      try {
        const escapedName = cleanMaterialName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
        const rawMat = await RawMaterial.findOne({ name: { $regex: `^${escapedName}$`, $options: 'i' } }) ||
                       await RawMaterial.findOne({ name: cleanMaterialName });
        const createdLog = await MaterialIssue.create({
          productionOrderId: orderId || 'N/A',
          slipNumber: slipNumber || 'N/A',
          materialName: cleanMaterialName,
          grade: rawMat ? (rawMat.grade || 'N/A') : 'N/A',
          size: rawMat ? (rawMat.dimension || rawMat.diameter || rawMat.size || 'N/A') : 'N/A',
          issuedQty: issueQtyNum,
          unit: rawMat ? (rawMat.unit || 'Kgs') : 'Kgs',
          operatorName: operatorName || req.body.operatorId || 'N/A'
        });
        console.log('Successfully saved MaterialIssue log to DB:', createdLog._id);
      } catch (createErr) {
        console.error('Error creating MaterialIssue document in DB:', createErr);
      }
    }

    // ── Tool Issuance (Mark individual tool as In Use and log history) ──
    if (toolName) {
      const Tool = require('../models/Tool');
      const ToolHistory = require('../models/ToolHistory');
      let marked = 0;
      let toolsToIssue = [];

      try {
        if (toolName.trim().startsWith('[')) {
          const parsed = JSON.parse(toolName);
          if (Array.isArray(parsed)) {
            toolsToIssue = parsed;
          }
        }
      } catch (e) {
        console.error('Error parsing toolName as JSON array:', e);
      }

      if (toolsToIssue.length === 0) {
        toolsToIssue = [{ code: toolName, qty: toolQty || 1 }];
      }

      const isQualityTest = req.body.isQualityTest === true || req.body.isQualityTest === 'true';

      for (const tInfo of toolsToIssue) {
        const tCode = (tInfo.code || tInfo.name || '').trim();
        if (!tCode) continue;

        const toolRegex = new RegExp(`^${tCode}$`, 'i');
        let tool = await Tool.findOne({ code: toolRegex, status: 'In Stock' });
        if (!tool) {
          tool = await Tool.findOne({ name: toolRegex, status: 'In Stock' });
        }
        if (!tool) {
          tool = await Tool.findOne({ code: toolRegex }) || await Tool.findOne({ name: toolRegex });
        }

        if (tool) {
          tool.status = isQualityTest ? 'In Stock' : 'In Use';
          await tool.save();

          // Log history
          await ToolHistory.create({
            toolId: tool._id,
            toolCode: tool.code,
            action: isQualityTest ? 'Issued for Test' : 'Issued',
            operatorId: req.body.operatorId || req.body.operatorName || 'N/A',
            orderId: req.body.orderId || 'N/A',
            notes: isQualityTest 
              ? `Issued for quality test (Auto-released)`
              : `Issued for production (Qty: ${tInfo.qty || 1})`
          });
          marked++;
          results.toolIssued = true;
        } else {
          results.warnings.push(`Required tool "${tCode}" not found or already In Use.`);
        }
      }
      results.toolsMarked = marked;
    }

    res.json(results);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── GET Material Issue History ──────────────────────────────────────────────
exports.getMaterialIssueHistory = async (req, res) => {
  try {
    const MaterialIssue = require('../models/MaterialIssue');
    const Order = require('../models/Order');

    // 1. Fetch from MaterialIssue collection
    const historyLogs = await MaterialIssue.find({}).sort({ issueDate: -1, createdAt: -1 });

    // 2. Also check Orders for issued materials
    const orders = await Order.find({
      $or: [
        { issuedMaterialName: { $exists: true, $ne: null, $ne: '' } },
        { 'items.issuedMaterialName': { $exists: true, $ne: null, $ne: '' } }
      ]
    }).sort({ updatedAt: -1 });

    const RawMaterial = require('../models/RawMaterial');
    const rawMats = await RawMaterial.find({}, 'name grade diameter size').lean();
    const rawMatMap = new Map();
    rawMats.forEach(rm => {
      if (rm.name) rawMatMap.set(rm.name.toLowerCase().trim(), rm);
    });

    const combinedMap = new Map();

    // Add MaterialIssue documents first
    for (const log of historyLogs) {
      const key = `${log.productionOrderId}_${log.materialName}_${log.issuedQty}`;
      combinedMap.set(key, log.toObject ? log.toObject() : log);
    }

    // Add Order issued material items if not already present
    for (const ord of orders) {
      if (ord.issuedMaterialName && ord.issuedMaterialName.trim().length > 0) {
        const parts = ord.issuedMaterialName.split('|');
        const cleanName = parts[0].trim();
        const qtyVal = ord.issuedMaterialQty || Number(parts[1]) || 0;
        const key = `${ord.orderId}_${cleanName}_${qtyVal}`;

        if (!combinedMap.has(key)) {
          const rm = rawMatMap.get(cleanName.toLowerCase());
          const gradeVal = rm ? (rm.grade || 'N/A') : 'N/A';
          const sizeVal = rm ? (rm.diameter || rm.size || parts[2] || 'N/A') : (parts[2] && parts[2].trim() ? parts[2].trim() : 'N/A');

          combinedMap.set(key, {
            _id: ord._id.toString() + '_mat',
            issueDate: ord.updatedAt || ord.createdAt || new Date(),
            productionOrderId: ord.orderId || 'N/A',
            slipNumber: `SLIP-${(ord.orderId || '').replace(/\D/g, '')}`,
            materialName: cleanName,
            grade: gradeVal,
            size: sizeVal,
            issuedQty: qtyVal,
            unit: parts[3] || 'Kgs',
            operatorName: ord.operator || 'N/A'
          });
        }
      }

      if (ord.items && ord.items.length > 0) {
        for (const item of ord.items) {
          if (item.issuedMaterialName && item.issuedMaterialName.trim().length > 0) {
            const parts = item.issuedMaterialName.split('|');
            const cleanName = parts[0].trim();
            const qtyVal = item.issuedMaterialQty || Number(parts[1]) || 0;
            const key = `${ord.orderId}_${cleanName}_${qtyVal}`;

            if (!combinedMap.has(key)) {
              const rm = rawMatMap.get(cleanName.toLowerCase());
              const gradeVal = rm ? (rm.grade || 'N/A') : 'N/A';
              const sizeVal = rm ? (rm.diameter || rm.size || parts[2] || 'N/A') : (parts[2] && parts[2].trim() ? parts[2].trim() : 'N/A');

              combinedMap.set(key, {
                _id: (item._id || ord._id).toString() + '_' + item.name,
                issueDate: item.updatedAt || ord.updatedAt || new Date(),
                productionOrderId: ord.orderId || 'N/A',
                slipNumber: `SLIP-${(ord.orderId || '').replace(/\D/g, '')}`,
                materialName: cleanName,
                grade: gradeVal,
                size: sizeVal,
                issuedQty: qtyVal,
                unit: parts[3] || 'Kgs',
                operatorName: item.assignedOperator || ord.operator || 'N/A'
              });
            }
          }
        }
      }
    }

    const result = Array.from(combinedMap.values()).sort((a, b) => new Date(b.issueDate) - new Date(a.issueDate));
    res.json(result);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};


// ─── Return tool from production ──────────────────────────────────────
exports.returnFromProduction = async (req, res) => {
  try {
    const Tool = require('../models/Tool');
    const ToolHistory = require('../models/ToolHistory');
    const { toolName, operatorId, orderId, condition } = req.body;

    if (!toolName) return res.status(400).json({ message: 'Tool Name/Code required.' });

    const toolRegex = new RegExp(`^${toolName.trim()}$`, 'i');
    let tool = await Tool.findOne({ code: toolRegex, status: 'In Use' });
    if (!tool) {
      tool = await Tool.findOne({ name: toolRegex, status: 'In Use' });
    }

    // Fallback: search anywhere
    if (!tool) {
      tool = await Tool.findOne({ code: toolRegex });
    }
    if (!tool) {
      tool = await Tool.findOne({ name: toolRegex });
    }

    if (tool) {
      let actionText = 'Returned';
      if (condition === 'Maintenance') {
        actionText = 'Sent to Maintenance';
        tool.maintenanceQty = (tool.maintenanceQty || 0) + 1;
      } else if (condition === 'Retired' || condition === 'Scrapped') {
        actionText = 'Scrapped';
        tool.quantity = Math.max(0, (tool.quantity || 1) - 1);
        tool.scrappedQty = (tool.scrappedQty || 0) + 1;
      }

      if (tool.quantity === 0) {
        tool.status = 'Retired';
      } else {
        tool.status = 'In Stock';
      }
      await tool.save();

      // Log history
      await ToolHistory.create({
        toolId: tool._id,
        toolCode: tool.code,
        action: actionText,
        operatorId: operatorId || 'N/A',
        orderId: orderId || 'N/A',
        notes: `Returned from production. Condition: ${condition || 'Good'}`
      });

      res.json({ success: true, toolsReturned: 1, warnings: [] });
    } else {
      res.json({ success: true, toolsReturned: 0, warnings: [`Tool "${toolName}" not found — nothing to return.`] });
    }
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};


exports.checkDuplicate = async (req, res) => {
  try {
    const { name, grade, size, hsn, unit, shape, radius, width, thickness } = req.body;
    console.log("BACKEND CHECK DUPLICATE REQ:", req.body);

    // Core query matches Name & Unit (which are standardized)
    const query = {};
    if (name) query.name = { $regex: `^${name.trim()}$`, $options: 'i' };

    if (unit) {
      let normUnit = unit.trim().toUpperCase();
      if (normUnit === 'KGS' || normUnit === 'KG') {
        query.unit = { $regex: '^(KGS|KG)$', $options: 'i' };
      } else {
        query.unit = { $regex: `^${normUnit}$`, $options: 'i' };
      }
    }

    console.log("BACKEND CHECK DUPLICATE CORE QUERY:", JSON.stringify(query, null, 2));

    // Fetch potential candidates matching name and unit
    const candidates = await RawMaterial.find(query);
    console.log(`Found ${candidates.length} candidates by name and unit`);

    let matchedMaterial = null;

    // Perform manual clean normalized matching for Grade and Size
    for (const cand of candidates) {
      // 1. Grade check (flexible)
      const inputGrade = (grade || '').trim().toLowerCase();
      const candGrade = (cand.grade || '').trim().toLowerCase();
      const gradeMatch = inputGrade === '' || candGrade === '' ||
        candGrade.includes(inputGrade) ||
        inputGrade.includes(candGrade);

      // 2. Size check (flexible: e.g. "8" matches "8 x 9" or "8 x 30" or "8")
      const inputSize = (size || '').trim().toLowerCase();
      const candSize = (cand.diameter || cand.size || '').trim().toLowerCase();

      // Match if one starts with the other, or if they are equal
      const sizeMatch = inputSize === '' || candSize === '' ||
        candSize.startsWith(inputSize) ||
        inputSize.startsWith(candSize);

      // 3. Shape check
      const inputShape = (shape || '').trim().toLowerCase();
      const candShape = (cand.shape || '').trim().toLowerCase();
      const shapeMatch = inputShape === '' || candShape === '' || inputShape === candShape;

      // 4. Radius check
      const inputRadius = (radius || '').trim().toLowerCase();
      const candRadius = (cand.radius || '').trim().toLowerCase();
      const radiusMatch = inputRadius === '' || candRadius === '' || inputRadius === candRadius;

      // 5. Width check
      const inputWidth = (width || '').trim().toLowerCase();
      const candWidth = (cand.width || '').trim().toLowerCase();
      const widthMatch = inputWidth === '' || candWidth === '' || inputWidth === candWidth;

      // 6. Thickness check
      const inputThickness = (thickness || '').trim().toLowerCase();
      const candThickness = (cand.thickness || '').trim().toLowerCase();
      const thicknessMatch = inputThickness === '' || candThickness === '' || inputThickness === candThickness;

      if (gradeMatch && sizeMatch && shapeMatch && radiusMatch && widthMatch && thicknessMatch) {
        matchedMaterial = cand;
        break;
      }
    }

    console.log("BACKEND CHECK DUPLICATE RESULT:", matchedMaterial);
    if (matchedMaterial) {
      return res.json({
        exists: true,
        material: matchedMaterial,
        totalQty: matchedMaterial.stock,
        totalPieces: matchedMaterial.pieces || 0,
      });
    }
    return res.json({ exists: false });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── Create Purchase Order + auto-update RawMaterial stock ───────────────────
exports.createPurchaseOrder = async (req, res) => {
  try {
    const {
      supplier, invoiceNo, invoiceDate, items,
      igstPercent, igstAmount, loadingCharges, testingCharges, taxableAmount, totalAmount,
      paymentTerms, modeOfDispatch, invoiceFile
    } = req.body;

    if (!supplier || !items || items.length === 0) {
      return res.status(400).json({ message: 'Supplier and items are required.' });
    }

    // ── Prevent duplicate POs by invoice number ──────────────────────────────
    if (invoiceNo) {
      const existing = await PurchaseOrder.findOne({ invoiceNo: invoiceNo.trim() });
      if (existing) {
        return res.status(409).json({
          message: `Invoice "${invoiceNo}" already exists (PO: ${existing.poId}). Duplicate submission blocked.`
        });
      }
    }
    // ─────────────────────────────────────────────────────────────────────────

    const poId = 'PO-RM-' + Date.now();

    // Ensure item-level amounts are set
    const normalizedItems = (items || []).map(it => {
      const qty = Number(it.qty) || 0;
      const rate = Number(it.rate) || 0;
      const amount = Number(it.amount) || (qty * rate);
      const gstPercent = Number(it.gstPercent) || 0;
      const taxAmount = Number(it.taxAmount) || (amount * gstPercent / 100);
      return { ...it, qty, rate, amount, gstPercent, taxAmount };
    });

    console.log("=== BACKEND RECEIVED PO SUBMISSION ===");
    console.log("Supplier:", supplier, "InvoiceNo:", invoiceNo);
    console.log("Items details:");
    normalizedItems.forEach((it, idx) => {
      console.log(`  [Item ${idx + 1}] Name: "${it.name}", Qty: ${it.qty}, Unit: "${it.unit}", Rate: ${it.rate}, Amount: ${it.amount}`);
    });
    console.log("=======================================");

    const po = new PurchaseOrder({
      poId,
      supplier,
      invoiceNo,
      invoiceDate: invoiceDate ? new Date(invoiceDate) : null,
      items: normalizedItems,
      igstPercent: igstPercent || 0,
      igstAmount: igstAmount || 0,
      loadingCharges: loadingCharges || 0,
      testingCharges: testingCharges || 0,
      taxableAmount: taxableAmount || 0,
      totalAmount: totalAmount || 0,
      paymentTerms: paymentTerms || '',
      modeOfDispatch: modeOfDispatch || '',
      invoiceFile: invoiceFile || '',
      status: 'pending',
    });

    await po.save();

    // Automatically approve the purchase order and perform inventory upserts
    po.status = 'received';
    await po.save();

    for (const item of po.items) {
      // 1. Fetch potential candidates by Name and Unit
      const query = {
        name: { $regex: `^${item.name.trim()}$`, $options: 'i' }
      };
      if (item.unit) {
        let normUnit = item.unit.trim().toUpperCase();
        if (normUnit === 'KGS' || normUnit === 'KG') {
          query.unit = { $regex: '^(KGS|KG)$', $options: 'i' };
        } else {
          query.unit = { $regex: `^${normUnit}$`, $options: 'i' };
        }
      }

      const candidates = await RawMaterial.find(query);
      let existing = null;

      for (const cand of candidates) {
        // Grade check
        const inputGrade = (item.grade || '').trim().toLowerCase();
        const candGrade = (cand.grade || '').trim().toLowerCase();
        const gradeMatch = inputGrade === '' || candGrade === '' ||
          candGrade.includes(inputGrade) ||
          inputGrade.includes(candGrade);

        // Size check
        const inputSize = (item.diameter || item.size || '').trim().toLowerCase();
        const candSize = (cand.diameter || cand.size || '').trim().toLowerCase();
        const sizeMatch = inputSize === '' || candSize === '' ||
          candSize.startsWith(inputSize) ||
          inputSize.startsWith(candSize);

        // Shape check
        const inputShape = (item.shape || '').trim().toLowerCase();
        const candShape = (cand.shape || '').trim().toLowerCase();
        const shapeMatch = inputShape === '' || candShape === '' || inputShape === candShape;

        // Radius check
        const inputRadius = (item.radius || '').trim().toLowerCase();
        const candRadius = (cand.radius || '').trim().toLowerCase();
        const radiusMatch = inputRadius === '' || candRadius === '' || inputRadius === candRadius;

        // Width check
        const inputWidth = (item.width || '').trim().toLowerCase();
        const candWidth = (cand.width || '').trim().toLowerCase();
        const widthMatch = inputWidth === '' || candWidth === '' || inputWidth === candWidth;

        // Thickness check
        const inputThickness = (item.thickness || '').trim().toLowerCase();
        const candThickness = (cand.thickness || '').trim().toLowerCase();
        const thicknessMatch = inputThickness === '' || candThickness === '' || inputThickness === candThickness;

        if (gradeMatch && sizeMatch && shapeMatch && radiusMatch && widthMatch && thicknessMatch) {
          existing = cand;
          break;
        }
      }

      const parseNum = (val) => {
        if (typeof val === 'number') return isNaN(val) ? 0 : val;
        if (!val) return 0;
        const s = String(val).replace(/[^\d\.-]/g, '');
        return parseFloat(s) || 0;
      };

      const parsedItemQty = parseNum(item.qty || item.weightKg || item.quantity);
      const parsedRate = parseNum(item.rate || item.lastPurchaseRate);
      const parsedPieces = parseNum(item.pieces);
      const parsedFeet = parseNum(item.feet);
      const parsedMeter = parseNum(item.meter);

      const targetUnit = (existing ? existing.unit : (item.unit || 'KGS')).trim().toUpperCase();
      const itemUnit = (item.unit || 'KGS').trim().toUpperCase();

      let stockToAdd = parsedItemQty;
      if ((itemUnit === 'MT' || itemUnit === 'METRIC TON' || itemUnit === 'TON') && (targetUnit === 'KGS' || targetUnit === 'KG')) {
        stockToAdd = parsedItemQty * 1000.0;
      } else if ((itemUnit === 'KGS' || itemUnit === 'KG') && (targetUnit === 'MT' || targetUnit === 'METRIC TON' || targetUnit === 'TON')) {
        stockToAdd = parsedItemQty / 1000.0;
      }

      const updateFields = {
        supplier: po.supplier || 'Not Specified',
        category: item.category || '',
        grade: item.grade || '',
        shape: item.shape || '',
        radius: item.radius || '',
        diameter: item.diameter || item.size || '',
        length: item.length || '',
        width: item.width || '',
        thickness: item.thickness || '',
        weightKg: parsedItemQty,
        batchNumber: item.batchNumber || '',
        heatNumber: item.heatNumber || '',
        mtcNumber: item.mtcNumber || '',
        lastPurchaseRate: parsedRate,
        invoiceNo: po.invoiceNo || '',
        invoiceDate: po.invoiceDate || null,
        invoiceFile: po.invoiceFile || '',
      };

      if (existing) {
        await RawMaterial.findOneAndUpdate(
          { _id: existing._id },
          { 
            $inc: { 
              stock: stockToAdd,
              pieces: parsedPieces,
              feet: parsedFeet,
              meter: parsedMeter
            }, 
            $set: updateFields 
          },
          { new: true }
        );
      } else {
        const code = `RM-${item._id || Date.now()}`;
        await RawMaterial.findOneAndUpdate(
          { code },
          {
            $setOnInsert: {
              name: item.name,
              unit: item.unit || 'KGS',
              minAlert: 0,
            },
            $inc: { 
              stock: stockToAdd,
              pieces: parsedPieces,
              feet: parsedFeet,
              meter: parsedMeter
            },
            $set: Object.assign({ supplier: po.supplier || 'Not Specified' }, updateFields),
          },
          { upsert: true, new: true }
        );
      }
    }

    po.syncedToInventory = true;
    await po.save();

    res.status(201).json({ message: 'Purchase order saved and inventory updated.', po });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};


// ─── Approve a purchase order and update raw material stock ────────────────
exports.approvePurchaseOrder = async (req, res) => {
  try {
    const { poId } = req.params;
    const po = await PurchaseOrder.findOne({ poId });
    if (!po) return res.status(404).json({ message: 'Purchase order not found.' });
    if (po.status === 'received') return res.status(400).json({ message: 'Purchase order already approved.' });

    // Update status to received
    po.status = 'received';
    await po.save();

    // Upsert RawMaterial stock from purchased items
    for (const item of po.items) {
      // 1. Fetch potential candidates by Name and Unit
      const query = {
        name: { $regex: `^${item.name.trim()}$`, $options: 'i' }
      };
      if (item.unit) {
        let normUnit = item.unit.trim().toUpperCase();
        if (normUnit === 'KGS' || normUnit === 'KG') {
          query.unit = { $regex: '^(KGS|KG)$', $options: 'i' };
        } else {
          query.unit = { $regex: `^${normUnit}$`, $options: 'i' };
        }
      }

      const candidates = await RawMaterial.find(query);
      let existing = null;

      for (const cand of candidates) {
        // Grade check
        const inputGrade = (item.grade || '').trim().toLowerCase();
        const candGrade = (cand.grade || '').trim().toLowerCase();
        const gradeMatch = inputGrade === '' || candGrade === '' ||
          candGrade.includes(inputGrade) ||
          inputGrade.includes(candGrade);

        // Size check
        const inputSize = (item.diameter || item.size || '').trim().toLowerCase();
        const candSize = (cand.diameter || cand.size || '').trim().toLowerCase();
        const sizeMatch = inputSize === '' || candSize === '' ||
          candSize.startsWith(inputSize) ||
          inputSize.startsWith(candSize);

        // Shape check
        const inputShape = (item.shape || '').trim().toLowerCase();
        const candShape = (cand.shape || '').trim().toLowerCase();
        const shapeMatch = inputShape === '' || candShape === '' || inputShape === candShape;

        // Radius check
        const inputRadius = (item.radius || '').trim().toLowerCase();
        const candRadius = (cand.radius || '').trim().toLowerCase();
        const radiusMatch = inputRadius === '' || candRadius === '' || inputRadius === candRadius;

        // Width check
        const inputWidth = (item.width || '').trim().toLowerCase();
        const candWidth = (cand.width || '').trim().toLowerCase();
        const widthMatch = inputWidth === '' || candWidth === '' || inputWidth === candWidth;

        // Thickness check
        const inputThickness = (item.thickness || '').trim().toLowerCase();
        const candThickness = (cand.thickness || '').trim().toLowerCase();
        const thicknessMatch = inputThickness === '' || candThickness === '' || inputThickness === candThickness;

        if (gradeMatch && sizeMatch && shapeMatch && radiusMatch && widthMatch && thicknessMatch) {
          existing = cand;
          break;
        }
      }

      const parseNum = (val) => {
        if (typeof val === 'number') return isNaN(val) ? 0 : val;
        if (!val) return 0;
        const s = String(val).replace(/[^\d\.-]/g, '');
        return parseFloat(s) || 0;
      };

      const parsedItemQty = parseNum(item.qty || item.weightKg || item.quantity);
      const parsedRate = parseNum(item.rate || item.lastPurchaseRate);
      const parsedPieces = parseNum(item.pieces);
      const parsedFeet = parseNum(item.feet);
      const parsedMeter = parseNum(item.meter);

      const targetUnit = (existing ? existing.unit : (item.unit || 'KGS')).trim().toUpperCase();
      const itemUnit = (item.unit || 'KGS').trim().toUpperCase();

      let stockToAdd = parsedItemQty;
      if ((itemUnit === 'MT' || itemUnit === 'METRIC TON' || itemUnit === 'TON') && (targetUnit === 'KGS' || targetUnit === 'KG')) {
        stockToAdd = parsedItemQty * 1000.0;
      } else if ((itemUnit === 'KGS' || itemUnit === 'KG') && (targetUnit === 'MT' || targetUnit === 'METRIC TON' || targetUnit === 'TON')) {
        stockToAdd = parsedItemQty / 1000.0;
      }

      const updateObj = {
        supplier: po.supplier || 'Not Specified',
        category: item.category || '',
        grade: item.grade || '',
        shape: item.shape || '',
        radius: item.radius || '',
        diameter: item.diameter || item.size || '',
        length: item.length || '',
        width: item.width || '',
        thickness: item.thickness || '',
        weightKg: parsedItemQty,
        batchNumber: item.batchNumber || '',
        heatNumber: item.heatNumber || '',
        mtcNumber: item.mtcNumber || '',
        lastPurchaseRate: parsedRate,
      };

      // If material exists, increment stock; otherwise create new.
      if (existing) {
        await RawMaterial.findOneAndUpdate(
          { _id: existing._id },
          { 
            $inc: { 
              stock: stockToAdd,
              pieces: parsedPieces,
              feet: parsedFeet,
              meter: parsedMeter
            }, 
            $set: updateObj 
          },
          { new: true }
        );
      } else {
        const code = `RM-${item._id || Date.now()}`;
        await RawMaterial.findOneAndUpdate(
          { code },
          {
            $setOnInsert: {
              name: item.name,
              unit: item.unit || 'KGS',
              minAlert: 0,
            },
            $inc: { 
              stock: stockToAdd,
              pieces: parsedPieces,
              feet: parsedFeet,
              meter: parsedMeter
            },
            $set: Object.assign({ supplier: po.supplier || 'Not Specified' }, updateObj),
          },
          { upsert: true, new: true }
        );
      }
    }

    res.json({ message: 'Purchase order approved and inventory updated.', po });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── GET all purchase orders ──────────────────────────────────────────────────
exports.getPurchaseOrders = async (req, res) => {
  try {
    const orders = await PurchaseOrder.find().sort({ createdAt: -1 });
    res.json(orders);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── Sync rawmaterials from all purchase orders ───────────────────────────────
// ─── Sync rawmaterials from all purchase orders and purchase invoices ──────────────────────
exports.syncRawMaterialsFromPOs = async (req, res) => {
  try {
    const PurchaseInvoice = require('../models/PurchaseInvoice');
    const orders = await PurchaseOrder.find({});
    const invoices = await PurchaseInvoice.find({});

    let created = 0;

    for (const order of orders) {
      if (order.syncedToInventory) continue;

      for (const item of (order.items || [])) {
        const rawName = (item.name || item.description || '').trim();
        if (!rawName) continue;
        const code = `RM-PO-${item._id || Date.now()}`;
        const existing = await RawMaterial.findOne({
          $or: [{ code }, { name: { $regex: `^${rawName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, $options: 'i' } }]
        });

        if (existing) {
          await RawMaterial.findOneAndUpdate(
            { _id: existing._id },
            {
              $inc: {
                stock: Number(item.qty) || 0,
                pieces: Number(item.pieces) || 0,
                feet: Number(item.feet) || 0,
                meter: Number(item.meter) || 0,
              }
            }
          );
        } else {
          await RawMaterial.create({
            code,
            name: rawName,
            unit: item.unit || 'KGS',
            stock: Number(item.qty) || 0,
            pieces: Number(item.pieces) || 0,
            feet: Number(item.feet) || 0,
            meter: Number(item.meter) || 0,
            minAlert: 0,
            supplier: order.supplier || 'Not Specified',
            grade: item.grade || item.material || '',
            shape: item.shape || '',
            radius: item.radius || '',
            diameter: item.diameter || item.size || '',
            width: item.width || '',
            thickness: item.thickness || '',
            invoiceNo: order.invoiceNo || '',
            invoiceDate: order.invoiceDate || null,
            invoiceFile: order.invoiceFile || '',
          });
          created++;
        }
      }

      order.syncedToInventory = true;
      await order.save();
    }

    for (const inv of invoices) {
      if (inv.syncedToInventory) continue;

      for (const item of (inv.items || [])) {
        const rawName = (item.description || item.name || '').trim();
        if (!rawName) continue;
        const code = `RM-PI-${item._id || Date.now()}`;
        const existing = await RawMaterial.findOne({
          $or: [{ code }, { name: { $regex: `^${rawName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, $options: 'i' } }]
        });

        if (existing) {
          await RawMaterial.findOneAndUpdate(
            { _id: existing._id },
            {
              $inc: {
                stock: Number(item.qty) || 0,
                pieces: Number(item.pieces) || 0,
                feet: Number(item.feet) || 0,
                meter: Number(item.meter) || 0,
              }
            }
          );
        } else {
          await RawMaterial.create({
            code,
            name: rawName,
            unit: item.unit || 'Nos',
            stock: Number(item.qty) || 0,
            pieces: Number(item.pieces) || 0,
            feet: Number(item.feet) || 0,
            meter: Number(item.meter) || 0,
            minAlert: 0,
            supplier: inv.partyName || 'Not Specified',
            grade: item.material || item.grade || '',
            shape: item.shape || '',
            radius: item.radius || '',
            diameter: item.size || item.drawingNo || '',
            width: item.width || '',
            thickness: item.thickness || '',
            invoiceNo: inv.invoiceNo || '',
            invoiceDate: inv.invoiceDate || null,
            invoiceFile: inv.supplierInvoiceFile || '',
          });
          created++;
        }
      }

      inv.syncedToInventory = true;
      await inv.save();
    }

    res.json({
      message: `Sync complete. Processed purchase entries.`,
      created,
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// DELETE raw material by ID with validation checks
exports.deleteRawMaterial = async (req, res) => {
  try {
    const { id } = req.params;
    const RawMaterial = require('../models/RawMaterial');
    const mongoose = require('mongoose');

    let material = null;
    if (mongoose.Types.ObjectId.isValid(id)) {
      material = await RawMaterial.findById(id);
    }
    if (!material) {
      material = await RawMaterial.findOne({ code: id });
    }

    if (!material) {
      return res.status(404).json({ message: 'Raw material not found' });
    }

    const MaterialIssue = require('../models/MaterialIssue');

    const issueCount = await MaterialIssue.countDocuments({
      materialName: { $regex: `^${material.name.trim()}$`, $options: 'i' }
    });

    if (issueCount > 0) {
      return res.status(400).json({
        message: "This record cannot be deleted because it has been issued for production. Please remove related material issues before deleting."
      });
    }

    await RawMaterial.deleteOne({ _id: material._id });
    res.json({ message: 'Raw material deleted successfully', id });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// DELETE purchase order by ID (with inventory reversal)
exports.deletePurchaseOrder = async (req, res) => {
  try {
    const { id } = req.params;
    const PurchaseOrder = require('../models/PurchaseOrder');
    const RawMaterial = require('../models/RawMaterial');
    const mongoose = require('mongoose');

    const po = await PurchaseOrder.findById(id);
    if (!po) {
      return res.status(404).json({ message: 'Purchase order not found.' });
    }

    // Deduct stock/pieces/meter/feet from RawMaterial for all items in the PO
    for (const item of po.items) {
      const query = {
        name: { $regex: `^${item.name.trim()}$`, $options: 'i' }
      };
      if (item.unit) {
        let normUnit = item.unit.trim().toUpperCase();
        if (normUnit === 'KGS' || normUnit === 'KG') {
          query.unit = { $regex: '^(KGS|KG)$', $options: 'i' };
        } else {
          query.unit = { $regex: `^${normUnit}$`, $options: 'i' };
        }
      }

      const candidates = await RawMaterial.find(query);
      let existing = null;
      for (const cand of candidates) {
        const gradeMatch = (item.grade || '').trim().toLowerCase() === (cand.grade || '').trim().toLowerCase();

        const inputSize = (item.diameter || item.size || '').trim().toLowerCase();
        const candSize = (cand.diameter || cand.size || '').trim().toLowerCase();
        const sizeMatch = inputSize === '' || candSize === '' || candSize.startsWith(inputSize) || inputSize.startsWith(candSize);

        const inputShape = (item.shape || '').trim().toLowerCase();
        const candShape = (cand.shape || '').trim().toLowerCase();
        const shapeMatch = inputShape === '' || candShape === '' || inputShape === candShape;

        const inputRadius = (item.radius || '').trim().toLowerCase();
        const candRadius = (cand.radius || '').trim().toLowerCase();
        const radiusMatch = inputRadius === '' || candRadius === '' || inputRadius === candRadius;

        const inputWidth = (item.width || '').trim().toLowerCase();
        const candWidth = (cand.width || '').trim().toLowerCase();
        const widthMatch = inputWidth === '' || candWidth === '' || inputWidth === candWidth;

        const inputThickness = (item.thickness || '').trim().toLowerCase();
        const candThickness = (cand.thickness || '').trim().toLowerCase();
        const thicknessMatch = inputThickness === '' || candThickness === '' || inputThickness === candThickness;

        if (gradeMatch && sizeMatch && shapeMatch && radiusMatch && widthMatch && thicknessMatch) {
          existing = cand;
          break;
        }
      }

      if (existing) {
        const parsedItemQty = parseFloat(item.qty || item.weightKg || item.quantity) || 0;
        const parsedPieces = parseInt(item.pieces) || 0;
        const parsedFeet = parseFloat(item.feet) || 0;
        const parsedMeter = parseFloat(item.meter) || 0;

        // Deduct
        existing.stock = Math.max(0, existing.stock - parsedItemQty);
        existing.pieces = Math.max(0, existing.pieces - parsedPieces);
        existing.feet = Math.max(0, existing.feet - parsedFeet);
        existing.meter = Math.max(0, existing.meter - parsedMeter);

        // Save
        await existing.save();
      }
    }

    await PurchaseOrder.findByIdAndDelete(id);
    res.json({ message: 'Purchase order deleted successfully and stock reversed.', id });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// ─── Return raw material from production (early closure) ──────────────────
exports.returnMaterialFromProduction = async (req, res) => {
  try {
    const MaterialIssue = require('../models/MaterialIssue');
    const RawMaterial = require('../models/RawMaterial');
    const { materialName, qty, pieces, feet, meter, operatorName, orderId, slipNumber } = req.body;

    if (!materialName || materialName.trim().length === 0) {
      return res.status(400).json({ message: 'Material name is required.' });
    }

    const cleanMaterialName = materialName.split('|')[0].trim();
    const returnQtyNum = Number(qty) || 0;
    const returnPiecesNum = Number(pieces) || 0;
    const returnFeetNum = Number(feet) || 0;
    const returnMeterNum = Number(meter) || 0;

    let rawMat = null;
    const escapedName = cleanMaterialName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    rawMat = await RawMaterial.findOne({ name: { $regex: `^${escapedName}$`, $options: 'i' } }) ||
             await RawMaterial.findOne({ name: cleanMaterialName });

    if (rawMat) {
      if (returnQtyNum > 0) {
        rawMat.stock = (Number(rawMat.stock) || 0) + returnQtyNum;
      }
      if (returnPiecesNum > 0) {
        rawMat.pieces = (Number(rawMat.pieces) || 0) + returnPiecesNum;
      }
      if (returnFeetNum > 0) {
        rawMat.feet = (Number(rawMat.feet) || 0) + returnFeetNum;
      }
      if (returnMeterNum > 0) {
        rawMat.meter = (Number(rawMat.meter) || 0) + returnMeterNum;
      }
      await rawMat.save();
    }

    // Log the return in MaterialIssue history as a negative adjustment (credit)
    await MaterialIssue.create({
      productionOrderId: orderId || 'N/A',
      slipNumber: slipNumber || 'N/A',
      materialName: cleanMaterialName,
      grade: rawMat ? (rawMat.grade || 'N/A') : 'N/A',
      size: rawMat ? (rawMat.size || 'N/A') : 'N/A',
      issuedQty: -returnQtyNum, // negative to show it is a return/credit
      unit: rawMat ? (rawMat.unit || 'Kgs') : 'Kgs',
      operatorName: operatorName || 'Return: Unused Material',
    });

    res.json({ success: true, message: 'Material returned successfully.' });
  } catch (error) {
    console.error('Error returning raw material:', error);
    res.status(500).json({ message: error.message });
  }
};
