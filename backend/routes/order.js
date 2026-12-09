const express = require('express');
const router = express.Router();
const orderController = require('../controllers/orderController');

router.get('/', orderController.getAllOrders);
router.get('/history', orderController.getOrderHistory);
router.post('/', orderController.createOrder);
router.put('/:id', orderController.updateOrder);
router.post('/:id/re-request-material', orderController.requestRawMaterialForScrap);
router.post('/:id/approve-re-request', orderController.approveRawMaterialReRequest);
router.post('/:id/reject-re-request', orderController.rejectRawMaterialReRequest);
router.post('/:id/extra-spare-request', orderController.requestRawMaterialForExtraSpare);
router.post('/:id/approve-extra-spare-request', orderController.approveExtraSpareMaterialRequest);
router.post('/:id/reject-extra-spare-request', orderController.rejectExtraSpareMaterialRequest);
router.post('/:id/cancel-extra-spare-request', orderController.cancelExtraSpareMaterialRequest);
router.delete('/:id', orderController.deleteOrder);

module.exports = router;

