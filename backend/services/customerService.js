const Customer = require('../models/Customer');

exports.findAllCustomers = async () => {
  return await Customer.find();
};

exports.createCustomer = async (customerData) => {
  return await Customer.create(customerData);
};

exports.updateCustomer = async (id, data) => {
  let customer = await Customer.findOneAndUpdate(
    { code: id },
    { $set: data },
    { new: true }
  );
  if (!customer) {
    customer = await Customer.findByIdAndUpdate(id, { $set: data }, { new: true });
  }
  return customer;
};

exports.upsertCustomerByName = async (customerData) => {
  if (!customerData.name || !customerData.name.trim()) return null;
  const safeName = customerData.name.trim();
  const escapedName = safeName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

  // Try to find existing customer by name (case insensitive)
  let customer = await Customer.findOne({ name: { $regex: new RegExp(`^${escapedName}$`, 'i') } });
  
  if (customer) {
    // Update only missing fields
    const updates = {};
    if (!customer.phone && customerData.phone) updates.phone = customerData.phone;
    if (!customer.email && customerData.email) updates.email = customerData.email;
    if (!customer.gstin && customerData.gstin) updates.gstin = customerData.gstin;
    if (!customer.address && customerData.address) updates.address = customerData.address;
    if (!customer.contactPerson && customerData.contactPerson) updates.contactPerson = customerData.contactPerson;
    if (!customer.panNumber && customerData.panNumber) updates.panNumber = customerData.panNumber;
    if (!customer.bankName && customerData.bankName) updates.bankName = customerData.bankName;
    if (!customer.bankAccountNo && customerData.bankAccountNo) updates.bankAccountNo = customerData.bankAccountNo;
    if (!customer.bankIfsc && customerData.bankIfsc) updates.bankIfsc = customerData.bankIfsc;
    if (!customer.bankBranch && customerData.bankBranch) updates.bankBranch = customerData.bankBranch;
    if (!customer.bankAccountType && customerData.bankAccountType) updates.bankAccountType = customerData.bankAccountType;
    
    if (Object.keys(updates).length > 0) {
      customer = await Customer.findByIdAndUpdate(customer._id, { $set: updates }, { new: true });
    }
  } else {
    // Create new customer with robust unique sequence CUST-XXXX code
    const existingCusts = await Customer.find({ code: /^CUST-/ });
    let maxSeq = 0;
    for (const c of existingCusts) {
      const val = parseInt(c.code.replace('CUST-', ''), 10);
      if (!isNaN(val) && val > maxSeq) {
        maxSeq = val;
      }
    }
    const nextNum = maxSeq + 1;
    const newCode = `CUST-${String(nextNum).padStart(4, '0')}`;

    customer = await Customer.create({
      name: safeName,
      code: newCode,
      phone: customerData.phone || '',
      email: customerData.email || '',
      gstin: customerData.gstin || '',
      address: customerData.address || '',
      contactPerson: customerData.contactPerson || '',
      panNumber: customerData.panNumber || '',
      bankName: customerData.bankName || '',
      bankAccountNo: customerData.bankAccountNo || '',
      bankIfsc: customerData.bankIfsc || '',
      bankBranch: customerData.bankBranch || '',
      bankAccountType: customerData.bankAccountType || '',
      type: customerData.type || 'Customer'
    });
  }
  return customer;
};

exports.deleteCustomer = async (id) => {
  // Try deleting by 'code' field first, then fallback to _id
  const result = await Customer.findOneAndDelete({ code: id });
  if (!result) {
    await Customer.findByIdAndDelete(id);
  }
};
