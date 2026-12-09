const Tool = require('../models/Tool');
const ToolHistory = require('../models/ToolHistory');
const XLSX = require('xlsx');

function detectToolCategory(name) {
  if (!name) return 'General';
  const upper = name.toUpperCase();
  if (upper.includes('CCMT') || upper.includes('CNMG') || upper.includes('DCMT') ||
      upper.includes('DNMG') || upper.includes('TNMG') || upper.includes('VNMG') ||
      upper.includes('SNMX') || upper.includes('SPGT') || upper.includes('SPMG') ||
      upper.includes('APMT') || upper.includes('RPMT') || upper.includes('RDKW') ||
      upper.includes('SOMT') || upper.includes('INSERT') || upper.includes('TDC') ||
      upper.includes('TDJ') || upper.includes('16 ER') || upper.includes('16 IRM') ||
      upper.includes('VBMT') || upper.includes('VVMT') || upper.includes('RPMW')) {
    return 'Insert';
  }
  if (upper.includes('BALL NOSE') || upper.includes('BALLNOSE')) {
    return 'Ball Nose';
  }
  if (upper.includes('ENDMILL') || upper.includes('ENDMILLL')) {
    return 'Endmill';
  }
  if (upper.includes('DRILL') || upper.includes('CENTRAIL') || upper.includes('CENTRAL') || upper.includes('CENTRAI') || upper.includes('CD ')) {
    return 'Drill';
  }
  if (upper.includes('CUTTER') || upper.includes('DOVE MILL') || upper.includes('PICATANNY') || upper.includes('PICATINNY') || upper.includes('FACE MILL') || upper.includes('GROOVING')) {
    return 'Cutter';
  }
  if (upper.includes('COLLET') || upper.includes('MANDIL') || upper.includes('MANDREL')) {
    return 'Collet';
  }
  if (upper.includes('TAP') || upper.includes('DIE') || upper.includes('TOTEM') || upper.includes('CHAMBER COD') || upper.includes('REMER') || upper.includes('REAMER')) {
    return 'Tap & Die';
  }
  if (upper.includes('ALLEN') || upper.includes('BOLT') || upper.includes('KEY') || upper.includes('TORX') || upper.includes('SCREW')) {
    return 'Hardware';
  }
  return 'General';
}

// GET all tools
exports.getTools = async (req, res) => {
  try {
    const tools = await Tool.find().sort({ createdAt: -1 });
    res.json(tools);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// CREATE a new tool
exports.createTool = async (req, res) => {
  try {
    const { code, name, type, size, location, quantity, condition, status } = req.body;

    if (!code || !name) {
      return res.status(400).json({ message: 'Tool Code and Name are required.' });
    }

    const existing = await Tool.findOne({ code: code.trim().toUpperCase() });
    if (existing) {
      return res.status(409).json({ message: `Tool code "${code}" already exists.` });
    }

    const tool = new Tool({
      code: code.trim().toUpperCase(),
      name: name.trim(),
      type: type ? type.trim() : 'General',
      size: size ? size.trim() : '',
      location: location ? location.trim() : 'N/A',
      quantity: quantity !== undefined ? Number(quantity) : 1,
      condition: condition || 'Good',
      status: status || 'In Stock'
    });

    const saved = await tool.save();
    res.status(201).json(saved);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// UPDATE tool by ID
exports.updateTool = async (req, res) => {
  try {
    const { id } = req.params;
    const { code, name, type, size, location, quantity, condition, status, maintenanceQty, scrappedQty, issuedTo, issueDate, expectedReturnDate, maintenanceDate, expectedCompletionDate, scrapDate } = req.body;

    const tool = await Tool.findById(id);
    if (!tool) {
      return res.status(404).json({ message: 'Tool not found' });
    }

    const oldStatus = tool.status;

    if (code && code.trim().toUpperCase() !== tool.code) {
      const existing = await Tool.findOne({ code: code.trim().toUpperCase() });
      if (existing) {
        return res.status(409).json({ message: `Tool code "${code}" already exists.` });
      }
      tool.code = code.trim().toUpperCase();
    }

    if (name !== undefined) tool.name = name.trim();
    if (type !== undefined) tool.type = type.trim();
    if (size !== undefined) tool.size = size.trim();
    if (location !== undefined) tool.location = location.trim();
    if (quantity !== undefined) tool.quantity = Number(quantity);
    if (condition !== undefined) tool.condition = condition;
    if (status !== undefined) tool.status = status;
    if (maintenanceQty !== undefined) tool.maintenanceQty = Number(maintenanceQty);
    if (scrappedQty !== undefined) tool.scrappedQty = Number(scrappedQty);
    if (issuedTo !== undefined) tool.issuedTo = issuedTo;
    if (issueDate !== undefined) tool.issueDate = issueDate;
    if (expectedReturnDate !== undefined) tool.expectedReturnDate = expectedReturnDate;
    if (maintenanceDate !== undefined) tool.maintenanceDate = maintenanceDate;
    if (expectedCompletionDate !== undefined) tool.expectedCompletionDate = expectedCompletionDate;
    if (scrapDate !== undefined) tool.scrapDate = scrapDate;

    const updated = await tool.save();

    // If transitioned from In Use to In Stock, log in ToolHistory
    if (oldStatus === 'In Use' && updated.status === 'In Stock') {
      try {
        const ToolHistory = require('../models/ToolHistory');
        await ToolHistory.create({
          toolId: updated._id,
          toolCode: updated.code,
          action: 'Returned',
          operatorId: 'Admin',
          notes: 'Returned to stock via Tool Master release action.'
        });
      } catch (err) {
        console.error('Failed to log ToolHistory on release:', err.message);
      }
    }

    res.json(updated);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// DELETE tool by ID
exports.deleteTool = async (req, res) => {
  try {
    const { id } = req.params;
    const tool = await Tool.findById(id);
    if (!tool) {
      return res.status(404).json({ message: 'Tool not found' });
    }

    if (tool.status === 'In Use') {
      return res.status(400).json({
        message: "This record cannot be deleted because it is currently being used in the system. Please remove all related references before deleting it."
      });
    }

    const ToolHistory = require('../models/ToolHistory');

    const historyCount = await ToolHistory.countDocuments({
      $or: [
        { toolId: tool._id },
        { toolCode: tool.code }
      ]
    });

    if (historyCount > 0) {
      return res.status(400).json({
        message: "This record cannot be deleted because it is currently being used in the system. Please remove all related references before deleting it."
      });
    }

    await Tool.findByIdAndDelete(id);
    res.json({ message: 'Tool deleted successfully', id });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// GET tool history
exports.getToolHistory = async (req, res) => {
  try {
    const ToolHistory = require('../models/ToolHistory');
    const history = await ToolHistory.find().sort({ createdAt: -1 });
    res.json(history);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// BULK IMPORT tools (from CSV / Excel payload)
exports.bulkImportTools = async (req, res) => {
  try {
    const { tools } = req.body;
    if (!tools || !Array.isArray(tools) || tools.length === 0) {
      return res.status(400).json({ message: 'No tools data provided for bulk import.' });
    }

    const existingTools = await Tool.find();
    let maxSeq = 0;
    for (const t of existingTools) {
      const match = (t.code || '').match(/^TL[-_]?(\d+)$/i);
      if (match) {
        const num = parseInt(match[1], 10);
        if (num > maxSeq) maxSeq = num;
      }
    }

    let createdCount = 0;
    let skippedCount = 0;

    for (let i = 0; i < tools.length; i++) {
      const item = tools[i];
      if (!item.name || !item.name.toString().trim()) continue;
      
      const cleanName = item.name.toString().trim().replace(/\s+/g, ' ');
      // Escape regex special characters and allow flexible spacing between words
      const regexPattern = '^' + cleanName.split(' ').map(w => w.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('\\s+') + '$';
      const explicitCode = (item.code || '').toString().trim().toUpperCase();

      const type = item.type ? item.type.toString().trim() : 'General';
      const size = item.size ? item.size.toString().trim() : '';
      const location = item.location ? item.location.toString().trim() : 'Tool Crib';
      const quantity = item.quantity !== undefined ? Math.max(0, Number(item.quantity) || 0) : 1;
      const condition = item.condition ? item.condition.toString().trim() : 'Good';
      const status = item.status ? item.status.toString().trim() : 'In Stock';

      // Check if tool already exists by (name + size) OR explicit code
      let existing = null;
      if (explicitCode) {
        existing = await Tool.findOne({
          $or: [
            { code: explicitCode },
            {
              name: { $regex: new RegExp(regexPattern, 'i') },
              size: size ? size : { $in: ['', null] }
            }
          ]
        });
      } else {
        existing = await Tool.findOne({
          name: { $regex: new RegExp(regexPattern, 'i') },
          size: size ? size : { $in: ['', null] }
        });
      }

      if (existing) {
        // Do NOT update or overwrite anything - skip duplicate
        skippedCount++;
        continue;
      }

      // Generate new unique code if not provided
      let code = explicitCode;
      if (!code) {
        maxSeq++;
        code = `TL-${String(maxSeq).padStart(3, '0')}`;
        while (await Tool.findOne({ code })) {
          maxSeq++;
          code = `TL-${String(maxSeq).padStart(3, '0')}`;
        }
      }

      await Tool.create({
        code,
        name: cleanName,
        type,
        size,
        location,
        quantity,
        condition,
        status
      });
      createdCount++;
    }

    if (createdCount === 0 && skippedCount > 0) {
      return res.status(400).json({
        success: false,
        message: `Duplicate Upload: All ${skippedCount} tools in this file already exist in Tool Master. Nothing was added or modified.`,
        createdCount: 0,
        skippedCount,
        total: tools.length
      });
    }

    res.json({
      success: true,
      message: skippedCount > 0
        ? `Bulk Import: ${createdCount} new tools added. ${skippedCount} duplicate tools were already in the system and skipped.`
        : `Bulk Import: All ${createdCount} tools successfully added.`,
      createdCount,
      skippedCount,
      total: tools.length
    });
  } catch (error) {
    console.error('Error in bulkImportTools:', error);
    res.status(500).json({ message: error.message });
  }
};

// PARSE Excel (.xlsx, .xls) or CSV file from Base64
exports.parseToolFile = async (req, res) => {
  try {
    let buffer;
    if (req.body.base64) {
      const cleanBase64 = req.body.base64.replace(/^data:.*?;base64,/, '');
      buffer = Buffer.from(cleanBase64, 'base64');
    } else if (req.file) {
      buffer = req.file.buffer;
    } else {
      return res.status(400).json({ message: 'No file data provided.' });
    }

    const workbook = XLSX.read(buffer, { type: 'buffer' });
    const sheetName = workbook.SheetNames[0];
    const worksheet = workbook.Sheets[sheetName];
    const rawRows = XLSX.utils.sheet_to_json(worksheet, { header: 1, defval: '' });

    if (!rawRows || rawRows.length === 0) {
      return res.json({ tools: [], message: 'Empty sheet' });
    }

    // Helper function to extract size and remove it from Tool Name
    const parseSizeAndCleanName = (rawName) => {
      if (!rawName) return { name: '', size: '' };
      let name = String(rawName).trim();
      let size = '';

      // 1. Matches ranges like "9-8 MM", "8-10 MM", "9-8MM"
      const rangeMatch = name.match(/(\b\d+(?:\.\d+)?\s*[-–—]\s*\d+(?:\.\d+)?\s*(?:MM|mm|M|INCH|inch|")?)/i);
      if (rangeMatch && !size) {
        size = rangeMatch[0].trim();
        name = name.replace(rangeMatch[0], ' ');
      }

      // 2. Matches dimensions like "4.5*12", "04x50 MM", "3 x 100 MM", "4x50mm"
      const dimMatch = name.match(/(\b\d+(?:\.\d+)?\s*[xX*]\s*\d+(?:\.\d+)?(?:\s*[xX*]\s*\d+(?:\.\d+)?)?\s*(?:MM|mm|M|INCH|inch|")?)/i);
      if (dimMatch && !size) {
        size = dimMatch[0].trim();
        name = name.replace(dimMatch[0], ' ');
      }

      // 3. Matches metric thread like "M10*1.5", "M10", "M12"
      const mMatch = name.match(/(\bM\d+(?:\*\d+(?:\.\d+)?)?\s*(?:MM|mm)?)/i);
      if (mMatch && !size) {
        size = mMatch[0].trim();
        name = name.replace(mMatch[0], ' ');
      }

      // 4. Matches Collet sizes like "ER32-6", "ER25 8MM"
      const erMatch = name.match(/(\bER\d+(?:[-\s]\d+(?:\.\d+)?)?\s*(?:MM|mm)?)/i);
      if (erMatch && !size) {
        size = erMatch[0].trim();
        name = name.replace(erMatch[0], ' ');
      }

      // 5. Matches standard numeric sizes like "20 MM", "100 MM", "5 MM", "3.4 MM", "01.5 MM", "01 MM", "2.5mm", "3MM"
      const numMatch = name.match(/(\b\d+(?:\.\d+)?\s*(?:MM|mm|INCH|inch|")\b|\b\d+(?:\.\d+)?(?:MM|mm)\b)/i);
      if (numMatch && !size) {
        size = numMatch[0].trim();
        name = name.replace(numMatch[0], ' ');
      }

      // Clean up punctuation and whitespace
      name = name.replace(/\s+/g, ' ').replace(/^[-/,\s]+|[-/,\s]+$/g, '').trim();

      // If stripping size emptied the name, restore original
      if (!name) {
        name = String(rawName).trim();
      }

      return { name, size };
    };

    // Find header row with enhanced synonym matching
    let headerRowIdx = -1;
    let nameCol = -1;
    let qtyCol = -1;
    let codeCol = -1;
    let typeCol = -1;
    let sizeCol = -1;
    let locCol = -1;
    let condCol = -1;
    let statCol = -1;

    for (let r = 0; r < Math.min(rawRows.length, 15); r++) {
      const row = (rawRows[r] || []).map(c => String(c || '').trim().toUpperCase());
      const hasHeaderKeywords = row.some(val => 
        val.includes('NAME') || val.includes('STOCK') || val.includes('TOOL') || 
        val.includes('ITEM') || val.includes('PARTICULAR') || val.includes('DESCRIPTION') ||
        val.includes('QTY') || val.includes('CLOSING') || val.includes('OPENING') || val.includes('BALANCE')
      );

      if (hasHeaderKeywords) {
        headerRowIdx = r;
        for (let c = 0; c < row.length; c++) {
          const h = row[c];
          if (!h) continue;

          if (h.includes('STOCK NAME') || h.includes('TOOL NAME') || h.includes('ITEM NAME') || 
              h.includes('PARTICULAR') || h.includes('TOOL SPEC') || h.includes('DESCRIPTION') || 
              h === 'NAME' || h === 'ITEM' || h === 'TOOL' || h === 'STOCK ITEM') {
            if (nameCol === -1) nameCol = c;
          } else if (h.includes('OPENING') || h.includes('CLOSING') || h.includes('QTY') || 
                     h.includes('QUANTITY') || h.includes('STOCK QTY') || h === 'STOCK' || 
                     h.includes('BALANCE') || h.includes('BAL') || h.includes('NOS') || h.includes('PCS') || h.includes('AVAIL')) {
            if (qtyCol === -1) qtyCol = c;
          } else if (h.includes('TOOL CODE') || h.includes('ITEM CODE') || h === 'CODE' || 
                     h.includes('SR.NO') || h.includes('SR NO') || h.includes('SR. NO.') || h === 'ID') {
            if (codeCol === -1) codeCol = c;
          } else if (h.includes('CATEGORY') || h.includes('TYPE') || h.includes('GROUP')) {
            if (typeCol === -1) typeCol = c;
          } else if (h.includes('SIZE') || h.includes('DIMENSION') || h.includes('SPEC')) {
            if (sizeCol === -1) sizeCol = c;
          } else if (h.includes('LOCATION') || h.includes('RACK') || h.includes('BIN') || h.includes('STORAGE')) {
            if (locCol === -1) locCol = c;
          } else if (h.includes('CONDITION')) {
            if (condCol === -1) condCol = c;
          } else if (h.includes('STATUS')) {
            if (statCol === -1) statCol = c;
          }
        }
        break;
      }
    }

    // Fallback if header not identified
    if (headerRowIdx === -1) {
      // Check if column 0 is numeric serial numbers and column 1 is text
      if (rawRows.length > 0 && rawRows[0].length > 1) {
        const col0IsNum = /^\d+$/.test(String(rawRows[0][0]).trim());
        if (col0IsNum) {
          nameCol = 1;
        } else {
          nameCol = 0;
        }
      } else {
        nameCol = 0;
      }
      headerRowIdx = -1; // Process from row 0
    }

    if (nameCol === -1) nameCol = 0;

    const parsedTools = [];
    const startRow = headerRowIdx === -1 ? 0 : headerRowIdx + 1;
    for (let r = startRow; r < rawRows.length; r++) {
      const row = rawRows[r];
      if (!row || row.length === 0) continue;

      let rawToolName = nameCol >= 0 && row[nameCol] !== undefined ? String(row[nameCol]).trim() : '';
      if (!rawToolName || rawToolName.toUpperCase() === 'TOTAL' || rawToolName.toUpperCase().startsWith('GRAND TOTAL')) continue;

      // Detect type before removing keywords if needed
      let type = typeCol >= 0 && row[typeCol] !== undefined ? String(row[typeCol]).trim() : '';
      if (!type) type = detectToolCategory(rawToolName);

      // Extract size and remove size from tool name
      const { name: cleanedName, size: extractedSize } = parseSizeAndCleanName(rawToolName);
      let name = cleanedName;

      let size = sizeCol >= 0 && row[sizeCol] !== undefined && String(row[sizeCol]).trim() 
        ? String(row[sizeCol]).trim() 
        : extractedSize;

      let qty = 1;
      if (qtyCol >= 0 && row[qtyCol] !== undefined) {
        const numStr = String(row[qtyCol]).replace(/,/g, '').replace(/[^0-9.]/g, '');
        const num = parseFloat(numStr);
        if (!isNaN(num)) qty = Math.max(0, Math.round(num));
      }

      let code = codeCol >= 0 && row[codeCol] !== undefined ? String(row[codeCol]).trim() : '';
      if (/^\d+$/.test(code)) code = '';

      let location = locCol >= 0 && row[locCol] !== undefined && String(row[locCol]).trim() ? String(row[locCol]).trim() : 'Tool Crib';
      let condition = condCol >= 0 && row[condCol] !== undefined && String(row[condCol]).trim() ? String(row[condCol]).trim() : 'Good';
      let status = statCol >= 0 && row[statCol] !== undefined && String(row[statCol]).trim() ? String(row[statCol]).trim() : 'In Stock';

      parsedTools.push({
        code,
        name,
        type,
        size,
        location,
        quantity: qty,
        condition,
        status
      });
    }

    res.json({
      success: true,
      tools: parsedTools,
      totalCount: parsedTools.length
    });
  } catch (error) {
    console.error('Error parsing tool file:', error);
    res.status(500).json({ message: error.message });
  }
};

// DOWNLOAD Excel Template
exports.downloadToolTemplate = async (req, res) => {
  try {
    const data = [
      { 'Tool Code': 'TL-001', 'Tool Name': '16 ER AG60-TC 4230', 'Category': 'Insert', 'Size': '16mm', 'Location': 'Rack A-1', 'Quantity': 5 },
      { 'Tool Code': 'TL-002', 'Tool Name': 'CCMT 060204-PA 120', 'Category': 'Insert', 'Size': '0.4mm', 'Location': 'Rack A-2', 'Quantity': 5 },
      { 'Tool Code': 'TL-003', 'Tool Name': 'APMT 1135', 'Category': 'Insert', 'Size': '11mm', 'Location': 'Rack B-1', 'Quantity': 13 },
      { 'Tool Code': 'TL-004', 'Tool Name': 'BALL NOSE 02 MM', 'Category': 'Ball Nose', 'Size': '2mm', 'Location': 'Rack C-1', 'Quantity': 10 },
      { 'Tool Code': 'TL-005', 'Tool Name': 'ENDMILL 06 MM', 'Category': 'Endmill', 'Size': '6mm', 'Location': 'Rack D-1', 'Quantity': 10 },
      { 'Tool Code': 'TL-006', 'Tool Name': '3MM DRILL CARBIDE', 'Category': 'Drill', 'Size': '3mm', 'Location': 'Rack E-1', 'Quantity': 7 },
      { 'Tool Code': 'TL-007', 'Tool Name': 'ER32-6 MM COLLET', 'Category': 'Collet', 'Size': '6mm', 'Location': 'Rack F-1', 'Quantity': 4 },
      { 'Tool Code': 'TL-008', 'Tool Name': 'M10*1.5 MM TAP', 'Category': 'Tap & Die', 'Size': 'M10', 'Location': 'Rack G-1', 'Quantity': 7 },
      { 'Tool Code': 'TL-009', 'Tool Name': 'ALLEN KEY 3 MM', 'Category': 'Hardware', 'Size': '3mm', 'Location': 'Rack H-1', 'Quantity': 2 }
    ];

    const ws = XLSX.utils.json_to_sheet(data);
    const wb = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(wb, ws, 'Tool Master Template');

    const buffer = XLSX.write(wb, { type: 'buffer', bookType: 'xlsx' });
    res.setHeader('Content-Disposition', 'attachment; filename="Tool_Master_Template.xlsx"');
    res.setHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    res.send(buffer);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// REISSUE / DEDUCT TOOL STOCK FOR BREAKAGE REPLACEMENT
exports.reissueTool = async (req, res) => {
  try {
    const { toolCode, toolName, quantity, orderId, operatorName, machineName, reason, issuedBy, notes } = req.body;
    const qtyToDeduct = Math.max(1, Number(quantity) || 1);

    // Enhanced Search: by code, normalized code, name, or specification
    let tool = null;
    const cleanCode = (toolCode || '').trim();
    const cleanName = (toolName || '').trim();

    if (cleanCode) {
      tool = await Tool.findOne({ code: { $regex: new RegExp(`^${cleanCode}$`, 'i') } });
      if (!tool) {
        // Strip dashes, spaces, underscores for flexible code matching (e.g. TL-01 -> TL01)
        const stripped = cleanCode.replace(/[-_\s]/g, '');
        if (stripped.length >= 2) {
          tool = await Tool.findOne({ code: { $regex: new RegExp(stripped.split('').join('[-_\\s]?'), 'i') } });
        }
      }
    }

    if (!tool && cleanName) {
      tool = await Tool.findOne({ name: { $regex: new RegExp(`^${cleanName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') } });
      if (!tool) {
        tool = await Tool.findOne({ name: { $regex: new RegExp(cleanName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i') } });
      }
      if (!tool) {
        tool = await Tool.findOne({ specification: { $regex: new RegExp(cleanName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i') } });
      }
    }

    // Fallback: check all tools for substring match
    if (!tool && (cleanCode || cleanName)) {
      const allTools = await Tool.find();
      const targetQuery = `${cleanCode} ${cleanName}`.toLowerCase().replace(/[-_\s]/g, '');
      tool = allTools.find(t => {
        const c = (t.code || '').toLowerCase().replace(/[-_\s]/g, '');
        const n = (t.name || '').toLowerCase().replace(/[-_\s]/g, '');
        return (c && targetQuery.includes(c)) || (n && targetQuery.includes(n));
      });
    }

    if (tool) {
      tool.quantity = Math.max(0, (tool.quantity || 0) - qtyToDeduct);
      tool.scrappedQty = (tool.scrappedQty || 0) + qtyToDeduct;
      if (tool.quantity === 0) {
        tool.status = 'In Use';
      }
      await tool.save();

      try {
        await ToolHistory.create({
          toolId: tool._id,
          toolCode: tool.code,
          action: `Replacement Reissue (Reason: ${reason || 'Breakage'}) - Qty: ${qtyToDeduct}`,
          operatorId: operatorName || 'N/A',
          orderId: orderId || 'N/A',
          notes: `Machine: ${machineName || 'N/A'}, Dispensed By: ${issuedBy || 'Programmer'}. ${notes || ''}`.trim()
        });
      } catch (histErr) {
        console.error('Error logging ToolHistory on reissue:', histErr.message);
      }

      return res.json({
        success: true,
        message: `Deducted ${qtyToDeduct} from Tool Master for [${tool.code}] ${tool.name}. Remaining in stock: ${tool.quantity}`,
        tool: tool,
        remainingQty: tool.quantity
      });
    }

    res.json({
      success: true,
      message: `Tool request recorded. Tool "${toolCode || toolName}" not found in Tool Master inventory.`,
      tool: null
    });
  } catch (error) {
    console.error('Error in reissueTool:', error);
    res.status(500).json({ message: error.message });
  }
};

