const mongoose = require('mongoose');

const EmployeeMonthlyPayrollSchema = new mongoose.Schema({
  month: {
    type: String, // 'YYYY-MM' e.g. '2026-09'
    required: true,
    index: true
  },
  employeeCode: {
    type: String,
    required: true,
    trim: true,
    index: true
  },
  employeeName: {
    type: String,
    required: true,
    trim: true
  },
  userId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    default: null
  },

  // Salary Configuration & Rates
  basicSalary: { type: Number, default: 0 },
  salaryPerDay: { type: Number, default: 0 },
  salaryPerHour: { type: Number, default: 0 },

  // Attendance Totals
  presentDays: { type: Number, default: 0 },
  absentDays: { type: Number, default: 0 },

  // Earnings
  earnedSalary: { type: Number, default: 0 },
  totalOtHours: { type: Number, default: 0 },
  otSalary: { type: Number, default: 0 },

  // Deductions / Adjustments
  debit: { type: Number, default: 0 },
  advance: { type: Number, default: 0 },
  monthAdjustment: { type: Number, default: 0 }, // e.g. 29-30/31 adjustment

  // Net Final
  netTotalSalary: { type: Number, default: 0 },

  importedBy: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User'
  }
}, {
  timestamps: true
});

EmployeeMonthlyPayrollSchema.index({ month: 1, employeeCode: 1 }, { unique: true });

module.exports = mongoose.model('EmployeeMonthlyPayroll', EmployeeMonthlyPayrollSchema);
