const dotenv = require('dotenv');
const path = require('path');
const connectDB = require('../config/db');
const User = require('../models/User');

dotenv.config({ path: path.join(__dirname, '../.env') });

const migrateOperators = async () => {
  try {
    await connectDB();
    console.log('--- Migrating Existing Operators ---');

    const operators = await User.find({ role: { $regex: /^operator$/i } });
    console.log(`Found ${operators.length} operators in database.`);

    let startPinNumber = 1001;
    let empCounter = 1;
    const summary = [];

    for (let i = 0; i < operators.length; i++) {
      const u = operators[i];
      let updated = false;

      // 1. Assign Employee Code if missing or raw ObjectId
      if (!u.employeeCode || /^[0-9a-fA-F]{24}$/.test(u.employeeCode.trim())) {
        u.employeeCode = `EMP${empCounter.toString().padStart(5, '0')}`;
        updated = true;
      }
      empCounter++;

      // 2. Assign PIN if missing
      if (!u.pin || !u.pin.trim()) {
        // If phone exists and is 10 digits, we can use last 4 digits or generate 1001, 1002...
        let generatedPin = (startPinNumber++).toString();

        // Ensure generated PIN is unique among existing operator PINs
        while (await User.findOne({ role: { $regex: /^operator$/i }, pin: generatedPin, _id: { $ne: u._id } })) {
          generatedPin = (startPinNumber++).toString();
        }

        u.pin = generatedPin;
        updated = true;
      }

      if (updated) {
        await u.save();
      }

      summary.push({
        Name: u.username,
        Email: u.email,
        Phone: u.phone || 'N/A',
        PIN: u.pin,
        EmployeeCode: u.employeeCode
      });
    }

    console.log('\n--- Migration Completed Successfully ---');
    console.table(summary);
    process.exit(0);
  } catch (error) {
    console.error('Migration failed:', error);
    process.exit(1);
  }
};

migrateOperators();
//node scripts/migrateOperators.js
