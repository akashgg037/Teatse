const express = require('express');
const router = express.Router();
const User = require('../models/User');
const bcrypt = require('bcryptjs');

// Get employees (mapped from Users)
router.get('/', async (req, res) => {
  try {
    const { role, all, includeAll } = req.query;
    let query = {};

    if (role && role.toLowerCase() !== 'all') {
      query.role = { $regex: new RegExp(`^${role}$`, 'i') };
    } else {
      // Return ALL users across all roles (Manager, Programmer, Quality, Operator, Admin)
      query = {};
    }

    const users = await User.find(query);
    const employees = [];
    
    // Track all existing codes to prevent duplicate collisions
    const allUsers = await User.find({}, 'employeeCode');
    const usedCodes = new Set(
      allUsers
        .map(u => (u.employeeCode ? u.employeeCode.trim().toUpperCase() : ''))
        .filter(c => c && !/^[0-9a-fA-F]{24}$/.test(c))
    );
    let empCounter = 1;
    
    for (let i = 0; i < users.length; i++) {
      const u = users[i];
      let code = u.employeeCode ? u.employeeCode.trim() : '';

      // If missing or is a 24-character hexadecimal Mongo ObjectId, convert to clean EMP ID
      if (!code || /^[0-9a-fA-F]{24}$/.test(code)) {
        while (usedCodes.has(`EMP${empCounter.toString().padStart(5, '0')}`)) {
          empCounter++;
        }
        code = `EMP${empCounter.toString().padStart(5, '0')}`;
        usedCodes.add(code);
        empCounter++;
        try {
          u.employeeCode = code;
          await u.save();
        } catch (_) {}
      }

      employees.push({
        employeeId: u._id.toString(),
        employeeCode: code,
        name: u.username,
        mobile: u.phone || '9907022222',
        email: u.email,
        role: u.role.toLowerCase(),
        joiningDate: u.createdAt,
        isActive: u.isActive !== false,
        pin: u.pin || ''
      });
    }

    res.json(employees);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
});

function formatRole(role) {
  if (!role) return 'Operator';
  const lower = role.toLowerCase();
  if (lower === 'admin') return 'Admin';
  if (lower === 'manager') return 'Manager';
  if (lower === 'programmer' || lower === 'programer') return 'Programmer';
  if (lower === 'quality') return 'Quality';
  if (lower === 'operator') return 'Operator';
  return 'Operator';
}

// Create employee
router.post('/', async (req, res) => {
  try {
    const { name, email, role, phone, password, employeeCode, pin } = req.body;
    const formattedRole = formatRole(role);

    // 1. Validate Operator PIN Uniqueness
    if (formattedRole === 'Operator') {
      if (!pin || !pin.trim()) {
        return res.status(400).json({ message: 'Operator PIN code is required.' });
      }
      const existingPin = await User.findOne({
        role: { $regex: /^operator$/i },
        pin: pin.trim()
      });
      if (existingPin) {
        return res.status(400).json({
          message: `PIN "${pin.trim()}" is already assigned to operator "${existingPin.username}". Please enter a different PIN.`
        });
      }
    }

    // 2. Validate Employee Code Uniqueness
    if (employeeCode && employeeCode.trim()) {
      const existingCode = await User.findOne({
        employeeCode: employeeCode.trim()
      });
      if (existingCode) {
        return res.status(400).json({
          message: `Employee Code "${employeeCode.trim()}" is already assigned to "${existingCode.username}".`
        });
      }
    }

    // 3. Validate Username / Name Uniqueness
    if (name && name.trim()) {
      const existingUser = await User.findOne({
        username: name.trim()
      });
      if (existingUser) {
        return res.status(400).json({
          message: `An employee with name "${name.trim()}" already exists. Please choose a unique name.`
        });
      }
    }

    const user = await User.create({
      username: name,
      email: email || `${(name || 'user').toLowerCase().replace(/\s+/g, '')}${Date.now().toString().slice(-4)}@technohand.com`,
      phone: phone,
      password: password || pin || 'password123',
      role: formattedRole,
      employeeCode: employeeCode || `EMP${Date.now().toString().slice(-4)}`,
      pin: pin ? pin.trim() : ''
    });
    res.status(201).json(user);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
});

// Update employee
router.put('/:id', async (req, res) => {
  try {
    const { name, email, role, phone, password, isActive, employeeCode, pin } = req.body;
    const currentUser = await User.findById(req.params.id);
    if (!currentUser) return res.status(404).json({ message: 'Employee not found' });

    const effectiveRole = formatRole(role || currentUser.role);

    // 1. Validate Operator PIN Uniqueness (excluding self)
    if (effectiveRole === 'Operator' && pin && pin.trim()) {
      const existingPin = await User.findOne({
        _id: { $ne: req.params.id },
        role: { $regex: /^operator$/i },
        pin: pin.trim()
      });
      if (existingPin) {
        return res.status(400).json({
          message: `PIN "${pin.trim()}" is already assigned to operator "${existingPin.username}". Please enter a different PIN.`
        });
      }
    }

    // 2. Validate Employee Code Uniqueness (excluding self)
    if (employeeCode && employeeCode.trim()) {
      const existingCode = await User.findOne({
        _id: { $ne: req.params.id },
        employeeCode: employeeCode.trim()
      });
      if (existingCode) {
        return res.status(400).json({
          message: `Employee Code "${employeeCode.trim()}" is already assigned to "${existingCode.username}".`
        });
      }
    }

    // 3. Validate Username / Name Uniqueness (excluding self)
    if (name && name.trim()) {
      const existingUser = await User.findOne({
        _id: { $ne: req.params.id },
        username: name.trim()
      });
      if (existingUser) {
        return res.status(400).json({
          message: `An employee with name "${name.trim()}" already exists. Please choose a unique name.`
        });
      }
    }

    const updateData = {};
    if (name) updateData.username = name;
    if (email) updateData.email = email;
    if (phone) updateData.phone = phone;
    if (role) updateData.role = effectiveRole;
    if (isActive !== undefined) updateData.isActive = isActive;
    if (employeeCode) updateData.employeeCode = employeeCode.trim();
    if (pin !== undefined) updateData.pin = pin.trim();
    
    if (password && password.trim() !== '') {
      const salt = await bcrypt.genSalt(10);
      updateData.password = await bcrypt.hash(password, salt);
    } else if (pin && pin.trim() !== '') {
      const salt = await bcrypt.genSalt(10);
      updateData.password = await bcrypt.hash(pin.trim(), salt);
    }

    const user = await User.findByIdAndUpdate(req.params.id, { $set: updateData }, { new: true });
    res.json(user);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
});

// Delete employee
router.delete('/:id', async (req, res) => {
  try {
    const user = await User.findByIdAndDelete(req.params.id);
    if (!user) return res.status(404).json({ message: 'Employee not found' });
    res.json({ message: 'Employee removed successfully' });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
});

module.exports = router;
