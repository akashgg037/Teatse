const jwt = require('jsonwebtoken');
const userService = require('../services/userService');
const AccessToken = require('../models/AccessToken');
const User = require('../models/User');
const { sendOtpFunction, generateOtp } = require('../utils/otpService');

exports.register = async (req, res) => {
  try {
    const { username, email, password, role } = req.body;
    const userExists = await userService.findUserByUsernameOrEmail(username, email);
    if (userExists) {
      return res.status(400).json({ message: 'User already exists' });
    }
    const user = await userService.createUser({ username, email, password, role });
    res.status(201).json({ message: 'User registered successfully', userId: user._id });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.login = async (req, res) => {
  try {
    const { email, password, isDesktop } = req.body;
    let user = await userService.findUserByEmail(email);
    if (!user) {
      // Also try finding by username or employeeCode
      user = await User.findOne({ $or: [{ email: email }, { username: email }, { employeeCode: email }] });
    }
    if (!user || !(await user.comparePassword(password))) {
      return res.status(401).json({ message: 'Invalid credentials' });
    }

    if (user.role.toLowerCase() === 'operator' && isDesktop) {
      return res.status(403).json({ message: 'Operator login is restricted to Mobile & Tablet devices only.' });
    }

    const secret = process.env.JWT_SECRET || 'techno_craft_secret_key_2026';
    const token = jwt.sign({ id: user._id, role: user.role.toLowerCase() }, secret, { expiresIn: '30d' });
    
    // Store access token in the database
    try {
      await AccessToken.create({ userId: user._id, token });
    } catch (_) {}

    res.json({ token, role: user.role.toLowerCase(), username: user.username, employeeCode: user.employeeCode });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.pinLogin = async (req, res) => {
  try {
    const { pin } = req.body;
    if (!pin || !pin.trim()) {
      return res.status(400).json({ message: 'PIN code is required' });
    }
    const pinStr = pin.trim();

    // 1. Direct match on pin field for Operators
    let user = await User.findOne({
      role: { $regex: /^operator$/i },
      pin: pinStr,
      isActive: { $ne: false }
    });

    // 2. Direct match on employeeCode for Operators
    if (!user) {
      user = await User.findOne({
        role: { $regex: /^operator$/i },
        employeeCode: pinStr,
        isActive: { $ne: false }
      });
    }

    // 3. Fallback: Check password match on Operators
    if (!user) {
      const operators = await User.find({
        role: { $regex: /^operator$/i },
        isActive: { $ne: false }
      });
      for (const op of operators) {
        if (await op.comparePassword(pinStr)) {
          user = op;
          break;
        }
      }
    }

    if (!user) {
      return res.status(401).json({ message: 'Invalid PIN Code or Operator not found' });
    }

    const secret = process.env.JWT_SECRET || 'techno_craft_secret_key_2026';
    const token = jwt.sign({ id: user._id, role: user.role.toLowerCase() }, secret, { expiresIn: '30d' });
    
    try {
      await AccessToken.create({ userId: user._id, token });
    } catch (_) {}

    res.json({
      token,
      role: user.role.toLowerCase(),
      username: user.username,
      employeeCode: (user.employeeCode && !/^[0-9a-fA-F]{24}$/.test(user.employeeCode))
        ? user.employeeCode
        : `EMP${user._id.toString().slice(-5).toUpperCase()}`
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.changePassword = async (req, res) => {
  try {
    const { currentPassword, newPassword } = req.body;
    if (!currentPassword || !newPassword) {
      return res.status(400).json({ message: 'Current and new password are required' });
    }
    if (newPassword.length < 6) {
      return res.status(400).json({ message: 'New password must be at least 6 characters' });
    }

    const user = await User.findById(req.user._id);
    if (!user) {
      return res.status(404).json({ message: 'User not found' });
    }

    const isMatch = await user.comparePassword(currentPassword);
    if (!isMatch) {
      return res.status(400).json({ message: 'Current password is incorrect' });
    }

    user.password = newPassword;
    await user.save();

    res.json({ success: true, message: 'Password updated successfully' });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.updateProfile = async (req, res) => {
  try {
    const { username, email, phone } = req.body;
    const user = await User.findById(req.user._id);
    if (!user) {
      return res.status(404).json({ message: 'User not found' });
    }

    if (username) user.username = username;
    if (email) user.email = email;
    if (phone !== undefined) user.phone = phone;

    await user.save();

    res.json({
      success: true,
      message: 'Profile updated successfully',
      user: {
        _id: user._id,
        username: user.username,
        email: user.email,
        phone: user.phone,
        role: user.role,
      }
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.sendOtp = async (req, res) => {
  try {
    const { mobile } = req.body;
    if (!mobile || !mobile.toString().trim()) {
      return res.status(400).json({ message: 'Mobile number is required' });
    }

    const cleanMobile = mobile.toString().replace(/\D/g, '').slice(-10);
    if (cleanMobile.length < 10) {
      return res.status(400).json({ message: 'Please enter a valid 10-digit mobile number' });
    }

    const user = await User.findOne({
      $or: [
        { phone: cleanMobile },
        { phone: `+91${cleanMobile}` },
        { phone: `91${cleanMobile}` },
        { phone: new RegExp(cleanMobile + '$') }
      ],
      isActive: { $ne: false }
    });

    if (!user) {
      return res.status(404).json({ message: 'No registered account found with this mobile number' });
    }

    if (user.role.toLowerCase() === 'operator') {
      return res.status(400).json({ message: 'Operator accounts must log in using Operator PIN Code.' });
    }

    const otp = generateOtp();
    user.otp = otp;
    user.otpExpiresAt = new Date(Date.now() + 10 * 60 * 1000); // 10 minutes expiry
    await user.save();

    sendOtpFunction(cleanMobile, otp);

    res.json({
      success: true,
      message: `OTP sent successfully to +91 ${cleanMobile}`,
      mobile: cleanMobile
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.verifyOtp = async (req, res) => {
  try {
    const { mobile, otp, isDesktop } = req.body;
    if (!mobile || !otp) {
      return res.status(400).json({ message: 'Mobile number and OTP are required' });
    }

    const cleanMobile = mobile.toString().replace(/\D/g, '').slice(-10);
    const otpStr = otp.toString().trim();

    const user = await User.findOne({
      $or: [
        { phone: cleanMobile },
        { phone: `+91${cleanMobile}` },
        { phone: `91${cleanMobile}` },
        { phone: new RegExp(cleanMobile + '$') }
      ],
      isActive: { $ne: false }
    });

    if (!user) {
      return res.status(404).json({ message: 'User not found' });
    }

    if (user.role.toLowerCase() === 'operator' && isDesktop) {
      return res.status(403).json({ message: 'Operator login is restricted to Mobile & Tablet devices only.' });
    }

    if (!user.otp || user.otp !== otpStr) {
      return res.status(401).json({ message: 'Invalid OTP code. Please check and try again.' });
    }

    if (!user.otpExpiresAt || user.otpExpiresAt < new Date()) {
      return res.status(401).json({ message: 'OTP has expired. Please request a new OTP.' });
    }

    // Clear OTP after successful verification
    user.otp = undefined;
    user.otpExpiresAt = undefined;
    await user.save();

    const secret = process.env.JWT_SECRET || 'techno_craft_secret_key_2026';
    const token = jwt.sign({ id: user._id, role: user.role.toLowerCase() }, secret, { expiresIn: '30d' });

    try {
      await AccessToken.create({ userId: user._id, token });
    } catch (_) {}

    res.json({
      token,
      role: user.role.toLowerCase(),
      username: user.username,
      employeeCode: (user.employeeCode && !/^[0-9a-fA-F]{24}$/.test(user.employeeCode))
        ? user.employeeCode
        : `EMP${user._id.toString().slice(-5).toUpperCase()}`
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};


