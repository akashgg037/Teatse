const Dispatch = require('../models/Dispatch');
const GlobalSettings = require('../models/GlobalSettings');

exports.findAllDispatches = async () => {
  return await Dispatch.find().sort({ dispatchDate: -1 });
};

function getFinancialYearString(date = new Date()) {
  const d = new Date(date);
  const year = d.getFullYear();
  const month = d.getMonth() + 1;
  const startYr = month >= 4 ? year : year - 1;
  const endYr = startYr + 1;
  return `${startYr.toString().slice(-2)}-${endYr.toString().slice(-2)}`;
}

exports.getNextChallanNumberAndPrefix = async () => {
  let settings = await GlobalSettings.findOne();
  if (!settings) {
    settings = new GlobalSettings();
    await settings.save();
  }
  const fy = getFinancialYearString();
  let rawPrefix = (settings.dispatchPrefix && settings.dispatchPrefix.trim().length > 0)
    ? settings.dispatchPrefix.trim()
    : `DISP/${fy}/`;
  rawPrefix = rawPrefix.replace(/\/+\d+$/, '/');
  const prefix = (rawPrefix.endsWith('/') || rawPrefix.endsWith('-')) ? rawPrefix : `${rawPrefix}/`;
  const nextNum = settings.dispatchNextNumber && settings.dispatchNextNumber >= 1 ? settings.dispatchNextNumber : 1;
  const paddedNum = nextNum.toString().padStart(3, '0');
  const challanNo = `${prefix}${paddedNum}`;
  return { prefix, number: nextNum, challanNo, autoIncrement: settings.dispatchAutoNumbering !== false };
};

exports.createDispatch = async (dispatchData) => {
  const fy = getFinancialYearString(dispatchData.dispatchDate || new Date());
  
  if (dispatchData.orderId) {
    const existing = await Dispatch.findOne({ orderId: dispatchData.orderId, status: 'challan_generated' });
    if (existing) {
      if (dispatchData.status) existing.status = dispatchData.status;
      if (dispatchData.vehicleNo && dispatchData.vehicleNo !== 'N/A') existing.vehicleNo = dispatchData.vehicleNo;
      if (dispatchData.driverName && dispatchData.driverName !== 'N/A') existing.driverName = dispatchData.driverName;
      if (dispatchData.driverContact && dispatchData.driverContact !== 'N/A') existing.driverContact = dispatchData.driverContact;
      if (dispatchData.destination && dispatchData.destination !== 'N/A') existing.destination = dispatchData.destination;
      if (dispatchData.invoiceNo) existing.invoiceNo = dispatchData.invoiceNo;
      if (dispatchData.challanNo) existing.challanNo = dispatchData.challanNo;
      await existing.save();
      return existing;
    }
  }

  if (dispatchData.orderId && !dispatchData.dispatchId) {
    const existingCount = await Dispatch.countDocuments({ orderId: dispatchData.orderId });
    const suffix = (existingCount + 1).toString().padStart(2, '0');
    dispatchData.dispatchId = `DISP/${fy}/${dispatchData.orderId}/${suffix}`;
  }

  // Generate Challan Number if not provided
  if (!dispatchData.challanNo) {
    const challanInfo = await exports.getNextChallanNumberAndPrefix();
    dispatchData.challanNo = challanInfo.challanNo;
  }

  const created = await Dispatch.create(dispatchData);

  // Auto-increment dispatchNextNumber in GlobalSettings
  try {
    const settings = await GlobalSettings.findOne();
    if (settings && settings.dispatchAutoNumbering !== false) {
      settings.dispatchNextNumber = (settings.dispatchNextNumber || 1) + 1;
      await settings.save();
    }
  } catch (_) {}

  return created;
};
