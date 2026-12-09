const express = require('express');
const router = express.Router();
const toolController = require('../controllers/toolController');

router.get('/', toolController.getTools);
router.get('/history', toolController.getToolHistory);
router.get('/template', toolController.downloadToolTemplate);
router.post('/parse-file', toolController.parseToolFile);
router.post('/bulk-import', toolController.bulkImportTools);
router.post('/', toolController.createTool);
router.put('/:id', toolController.updateTool);
router.post('/reissue', toolController.reissueTool);
router.delete('/:id', toolController.deleteTool);

module.exports = router;
