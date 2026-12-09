const ProductionHistory = require('../models/ProductionHistory');

// GET /api/production-history (Support filtering by orderId, operatorName, itemName, actionType)
exports.getProductionHistory = async (req, res) => {
  try {
    const { orderId, operatorName, itemName, actionType, limit } = req.query;
    const filter = {};

    if (orderId) filter.orderId = orderId;
    if (operatorName) filter.operatorName = { $regex: new RegExp(`^${operatorName.trim()}$`, 'i') };
    if (itemName) filter.itemName = { $regex: new RegExp(itemName.trim(), 'i') };
    if (actionType) filter.actionType = actionType;

    const maxRecords = parseInt(limit, 10) || 500;
    const historyList = await ProductionHistory.find(filter)
      .sort({ timestamp: -1 })
      .limit(maxRecords)
      .lean();

    res.json(historyList);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// POST /api/production-history (Create a production history log entry)
exports.createProductionHistoryLog = async (req, res) => {
  try {
    const {
      orderId,
      itemName,
      customerName,
      setupNumber,
      setupName,
      operatorName,
      assignedBy,
      originalProgrammer,
      machineName,
      goodQty,
      scrapQty,
      durationSeconds,
      startTime,
      endTime,
      actionType,
      remarks
    } = req.body;

    if (!orderId || !itemName || !operatorName) {
      return res.status(400).json({ message: 'orderId, itemName, and operatorName are required fields.' });
    }

    const logEntry = await ProductionHistory.create({
      orderId,
      itemName,
      customerName: customerName || '',
      setupNumber: setupNumber || 1,
      setupName: setupName || '',
      operatorName,
      assignedBy: assignedBy || '',
      originalProgrammer: originalProgrammer || '',
      machineName: machineName || '',
      goodQty: goodQty || 0,
      scrapQty: scrapQty || 0,
      durationSeconds: durationSeconds || 0,
      startTime: startTime ? new Date(startTime) : null,
      endTime: endTime ? new Date(endTime) : null,
      actionType: actionType || 'SETUP_EXECUTION',
      remarks: remarks || '',
      timestamp: new Date()
    });

    res.status(201).json(logEntry);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
