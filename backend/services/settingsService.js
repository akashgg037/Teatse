const GlobalSettings = require('../models/GlobalSettings');

exports.findSettings = async () => {
  return await GlobalSettings.findOne();
};

exports.createSettings = async (settingsData) => {
  return await GlobalSettings.create(settingsData);
};

exports.updateSettings = async (settingsData) => {
  return await GlobalSettings.findOneAndUpdate({}, settingsData, { new: true });
};
