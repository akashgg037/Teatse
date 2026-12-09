const express = require('express');
const router = express.Router();
const gstController = require('../controllers/gstController');

router.get('/:gstin', gstController.getGstDetails);

module.exports = router;
