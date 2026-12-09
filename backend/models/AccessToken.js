const mongoose = require('mongoose');

const AccessTokenSchema = new mongoose.Schema({
  userId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  token: {
    type: String,
    required: true,
    unique: true
  },
  createdAt: {
    type: Date,
    default: Date.now,
    expires: 30 * 24 * 60 * 60 // auto-delete after 30 days (matching token expiry)
  }
});

module.exports = mongoose.model('AccessToken', AccessTokenSchema);
