const RawMaterial = require('../models/RawMaterial');

exports.findAllRawMaterials = async () => {
  return await RawMaterial.find();
};

exports.adjustStock = async (code, amount) => {
  const material = await RawMaterial.findOne({ code });
  if (!material) return null;
  material.stock += Number(amount);
  return await material.save();
};
