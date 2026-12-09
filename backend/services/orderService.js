const Order = require('../models/Order');
const mongoose = require('mongoose');

exports.findAllOrders = async () => {
  return await Order.find().sort({ orderDate: -1 });
};

exports.createOrder = async (orderData) => {
  return await Order.create(orderData);
};

exports.updateOrder = async (orderId, orderData) => {
  const updateData = { ...orderData };
  delete updateData._id;
  delete updateData.id;

  let order = await Order.findOneAndUpdate(
    { orderId },
    { $set: updateData },
    { new: true, runValidators: false }
  );

  if (!order && mongoose.Types.ObjectId.isValid(orderId)) {
    order = await Order.findByIdAndUpdate(
      orderId,
      { $set: updateData },
      { new: true, runValidators: false }
    );
  }

  return order;
};

exports.deleteOrder = async (orderId) => {
  let res = await Order.findOneAndDelete({ orderId });
  if (!res && mongoose.Types.ObjectId.isValid(orderId)) {
    res = await Order.findByIdAndDelete(orderId);
  }
  return res;
};
