const express = require('express');
const router = express.Router();
const gradeMasterController = require('../controllers/gradeMasterController');

router.get('/',     gradeMasterController.getGrades);
router.post('/',    gradeMasterController.addGrade);
router.put('/:id',  gradeMasterController.updateGrade);
router.delete('/:id', gradeMasterController.deleteGrade);

module.exports = router;
