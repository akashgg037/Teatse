const dispatchService = require('../services/dispatchService');

exports.getAllDispatches = async (req, res) => {
  try {
    const dispatches = await dispatchService.findAllDispatches();
    res.json(dispatches);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.getNextChallanNumber = async (req, res) => {
  try {
    const info = await dispatchService.getNextChallanNumberAndPrefix();
    res.json({ success: true, data: info });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

exports.createDispatch = async (req, res) => {
  try {
    const dispatch = await dispatchService.createDispatch(req.body);
    res.status(201).json(dispatch);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
