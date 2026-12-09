const customerService = require('../services/customerService');
const Customer = require('../models/Customer');
const ItemMaster = require('../models/ItemMaster');

exports.getAllCustomers = async (req, res) => {
  try {
    const customers = await customerService.findAllCustomers();
    res.json(customers);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.createCustomer = async (req, res) => {
  try {
    const customer = await customerService.createCustomer(req.body);
    res.status(201).json(customer);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.updateCustomer = async (req, res) => {
  try {
    const customer = await customerService.updateCustomer(req.params.id, req.body);
    if (!customer) return res.status(404).json({ message: 'Customer not found' });
    res.json(customer);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.deleteCustomer = async (req, res) => {
  try {
    await customerService.deleteCustomer(req.params.id);
    res.json({ message: 'Customer deleted successfully' });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// @desc    Add a photo URL to an existing component inside a customer's catalog.
//          Also syncs the photo to ItemMaster so it appears globally.
// @route   POST /api/customers/:id/add-component-photo
// @body    { componentName: string, photoUrl: string, productName?: string }
exports.addComponentPhoto = async (req, res) => {
  try {
    const { componentName, photoUrl, productName } = req.body;

    if (!componentName || !photoUrl) {
      return res.status(400).json({ message: 'componentName and photoUrl are required' });
    }

    const customer = await Customer.findOne({ code: req.params.id })
      || await Customer.findById(req.params.id).catch(() => null);
    if (!customer) return res.status(404).json({ message: 'Customer not found' });

    const baseName = componentName.replace(/\s+Lot#\d+.*$/i, '').trim().toLowerCase();

    // ── Find the component inside the customer catalog ──────────────────────
    let found = false;
    for (const product of customer.products) {
      // If productName is provided, restrict search to that product
      if (productName && product.name.toLowerCase() !== productName.trim().toLowerCase()) continue;

      const comp = product.components.find(
        c => c.name.trim().toLowerCase() === baseName
      );
      if (comp) {
        if (!comp.photos) comp.photos = [];
        if (!comp.photos.includes(photoUrl)) {
          comp.photos.push(photoUrl);
        }
        if (!comp.photo) comp.photo = photoUrl;
        found = true;
        break;
      }
    }

    if (!found) {
      return res.status(404).json({ message: `Component "${componentName}" not found in customer catalog` });
    }

    await customer.save();

    // ── Also sync photo into ItemMaster ──────────────────────────────────────
    try {
      const masterItem = await ItemMaster.findOne({
        name: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
      });
      if (masterItem) {
        if (!masterItem.photos) masterItem.photos = [];
        if (!masterItem.photos.includes(photoUrl)) {
          masterItem.photos.push(photoUrl);
        }
        if (!masterItem.photo) masterItem.photo = photoUrl;
        await masterItem.save();
      }
    } catch (syncErr) {
      console.warn('[addComponentPhoto] ItemMaster sync warning:', syncErr.message);
    }

    res.json({ message: 'Photo added to catalog successfully', customer });
  } catch (error) {
    console.error('Error in addComponentPhoto:', error);
    res.status(500).json({ message: error.message });
  }
};
