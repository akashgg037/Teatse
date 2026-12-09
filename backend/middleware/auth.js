const jwt = require('jsonwebtoken');
const User = require('../models/User');
const AccessToken = require('../models/AccessToken');

const protect = async (req, res, next) => {
  let token;

  if (req.headers.authorization && req.headers.authorization.startsWith('Bearer')) {
    try {
      token = req.headers.authorization.split(' ')[1];
      const secret = process.env.JWT_SECRET || 'techno_craft_secret_key_2026';
      const decoded = jwt.verify(token, secret);

      // Check if access token is present in the database (session check)
      const tokenDoc = await AccessToken.findOne({ token });
      if (!tokenDoc) {
        const tokenCount = await AccessToken.countDocuments();
        if (tokenCount > 0) {
          return res.status(401).json({ message: 'Session revoked or access token not found in database' });
        }
      }

      req.user = await User.findById(decoded.id).select('-password');
      if (!req.user || req.user.isActive === false) {
        return res.status(401).json({ message: 'User account deactivated or not found' });
      }
      return next();
    } catch (error) {
      return res.status(401).json({ message: 'Not authorized, token failed' });
    }
  }

  if (!token) {
    return res.status(401).json({ message: 'Not authorized, no token' });
  }
};

module.exports = { protect };

