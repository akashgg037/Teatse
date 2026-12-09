const Machine = require('../models/Machine');
const Order = require('../models/Order');

// GET all machines
exports.getMachines = async (req, res) => {
  try {
    const machines = await Machine.find().sort({ createdAt: -1 });

    // Sync machine status with actual active orders running on shop floor
    try {
      const activeOrders = await Order.find({
        $or: [
          { status: { $in: ['In Production', 'Pending QC', 'shop_floor', 'wip', 'in_production'] } },
          { 'items.productionStatus': { $in: ['shop_floor', 'wip', 'in_production', 'qc'] } }
        ]
      });

      const activeMachineNames = new Set();
      for (const order of activeOrders) {
        if (order.assignedMachine && order.assignedMachine.trim()) {
          activeMachineNames.add(order.assignedMachine.trim().toUpperCase());
        }
        if (order.items && Array.isArray(order.items)) {
          for (const item of order.items) {
            if (['shop_floor', 'wip', 'in_production', 'qc'].includes(item.productionStatus)) {
              if (item.assignedMachine && item.assignedMachine.trim()) {
                activeMachineNames.add(item.assignedMachine.trim().toUpperCase());
              }
            }
          }
        }
      }

      for (const m of machines) {
        const mCode = m.code ? m.code.toUpperCase() : '';
        const mName = m.name ? m.name.toUpperCase() : '';
        const isRunning = activeMachineNames.has(mCode) || activeMachineNames.has(mName);

        if (isRunning && m.status !== 'In Use' && m.status !== 'Maintenance' && m.status !== 'Scrap') {
          m.status = 'In Use';
          await m.save();
        } else if (!isRunning && m.status === 'In Use') {
          m.status = 'Available';
          await m.save();
        }
      }
    } catch (syncErr) {
      console.error('Error auto-syncing machine status with active orders:', syncErr.message);
    }

    res.json(machines);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// CREATE a new machine
exports.createMachine = async (req, res) => {
  try {
    const { code, name, type, serialNumber, location, capacity, status, notes } = req.body;

    if (!code || !name) {
      return res.status(400).json({ message: 'Machine Code and Name are required.' });
    }

    const existing = await Machine.findOne({ code: code.trim().toUpperCase() });
    if (existing) {
      return res.status(409).json({ message: `Machine code "${code}" already exists.` });
    }

    const machine = new Machine({
      code: code.trim().toUpperCase(),
      name: name.trim(),
      type: type ? type.trim() : 'General',
      serialNumber: serialNumber ? serialNumber.trim() : '',
      location: location ? location.trim() : 'Factory Floor',
      capacity: capacity ? capacity.trim() : '',
      status: status || 'Active',
      notes: notes ? notes.trim() : ''
    });

    const saved = await machine.save();
    res.status(201).json(saved);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// UPDATE machine by ID
exports.updateMachine = async (req, res) => {
  try {
    const { id } = req.params;
    const { code, name, type, serialNumber, location, capacity, status, notes } = req.body;

    const machine = await Machine.findById(id);
    if (!machine) {
      return res.status(404).json({ message: 'Machine not found' });
    }

    const oldStatus = machine.status;

    if (code && code.trim().toUpperCase() !== machine.code) {
      const existing = await Machine.findOne({ code: code.trim().toUpperCase() });
      if (existing) {
        return res.status(409).json({ message: `Machine code "${code}" already exists.` });
      }
      machine.code = code.trim().toUpperCase();
    }

    if (name !== undefined) machine.name = name.trim();
    if (type !== undefined) machine.type = type.trim();
    if (serialNumber !== undefined) machine.serialNumber = serialNumber.trim();
    if (location !== undefined) machine.location = location.trim();
    if (capacity !== undefined) machine.capacity = capacity.trim();
    if (status !== undefined) machine.status = status;
    if (notes !== undefined) machine.notes = notes.trim();

    const updated = await machine.save();

    // If status changed or updated, log in MachineHistory
    try {
      const MachineHistory = require('../models/MachineHistory');
      const actionText = (oldStatus !== updated.status) ? updated.status : 'Updated';
      await MachineHistory.create({
        machineId: updated._id,
        machineCode: updated.code,
        machineName: updated.name,
        action: actionText,
        operatorId: req.body.operatorId || 'Admin',
        orderId: req.body.orderId || '—',
        notes: notes || `Machine status changed from ${oldStatus} to ${updated.status}.`
      });
    } catch (err) {
      console.error('Error logging machine update history:', err.message);
    }

    res.json(updated);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// DELETE machine by ID
exports.deleteMachine = async (req, res) => {
  try {
    const { id } = req.params;
    const machine = await Machine.findById(id);
    if (!machine) {
      return res.status(404).json({ message: 'Machine not found' });
    }

    const ProductionPlan = require('../models/ProductionPlan');
    const Order = require('../models/Order');

    const mCode = machine.code;
    const mName = machine.name;

    const planCount = await ProductionPlan.countDocuments({
      machine: { $in: [mCode, mName] }
    });

    const orderCount = await Order.countDocuments({
      $or: [
        { assignedMachine: { $in: [mCode, mName] } },
        { "worksteps.assignedMachine": { $in: [mCode, mName] } }
      ]
    });

    if (planCount > 0 || orderCount > 0) {
      return res.status(400).json({
        message: "This record cannot be deleted because it is currently being used in the system. Please remove all related references before deleting it."
      });
    }

    await Machine.findByIdAndDelete(id);
    res.json({ message: 'Machine deleted successfully', id });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// GET machine history (MachineHistory + ProductionPlan order-operator assignments)
exports.getMachineHistory = async (req, res) => {
  try {
    const MachineHistory = require('../models/MachineHistory');
    const ProductionPlan = require('../models/ProductionPlan');
    const Machine = require('../models/Machine');

    // 1. Fetch raw machine history logs (exclude registration)
    const rawHistory = await MachineHistory.find({ action: { $ne: 'Registered' } }).sort({ createdAt: -1 });

    // 2. Fetch all production plans with actual machine/operator assignments
    const plans = await ProductionPlan.find({
      machine: { $nin: ['', 'Unassigned'] }
    }).sort({ createdAt: -1 });

    // Build a map of machine code → machine name for lookup
    const machines = await Machine.find({}, 'code name');
    const machineMap = {};
    for (const m of machines) {
      machineMap[m.code.toUpperCase()] = m.name;
    }

    // 3. Convert ProductionPlan records into MachineHistory-compatible shape
    const planHistoryEntries = plans.map(plan => {
      const machineCode = plan.machine ? plan.machine.toUpperCase() : '';
      const machineName = machineMap[machineCode] || plan.machine || '';
      const operator = plan.operator && plan.operator !== 'Unassigned' ? plan.operator : 'Admin';
      const statusLabel = plan.status === 'Completed' ? 'Assigned to Order (Completed)' :
                          plan.status === 'In Progress' ? 'Assigned to Order (In Progress)' :
                          'Assigned to Order';
      return {
        _id: `plan_${plan._id}`,
        machineId: null,
        machineCode,
        machineName,
        action: statusLabel,
        operatorId: operator,
        orderId: plan.orderId || '—',
        notes: `Order ${plan.orderId} assigned to machine ${machineCode} with operator ${operator}.`,
        createdAt: plan.createdAt || plan.startDate || new Date(),
      };
    });

    // 4. Merge and sort by date descending
    const allHistory = [...rawHistory.map(h => h.toObject()), ...planHistoryEntries];
    allHistory.sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));

    res.json(allHistory);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
