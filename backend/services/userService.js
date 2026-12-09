const User = require('../models/User');

exports.findUserByEmail = async (email) => {
  return await User.findOne({ email });
};

exports.findUserByUsernameOrEmail = async (username, email) => {
  return await User.findOne({ $or: [{ email }, { username }] });
};

exports.createUser = async (userData) => {
  return await User.create(userData);
};
