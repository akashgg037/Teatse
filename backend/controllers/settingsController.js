const settingsService = require('../services/settingsService');

exports.getSettings = async (req, res) => {
  try {
    let settings = await settingsService.findSettings();
    if (!settings) {
      settings = await settingsService.createSettings({});
    }
    res.json(settings);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.updateSettings = async (req, res) => {
  try {
    let settings = await settingsService.findSettings();
    if (!settings) {
      settings = await settingsService.createSettings(req.body);
    } else {
      settings = await settingsService.updateSettings(req.body);
    }
    res.json(settings);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
