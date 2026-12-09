const mongoose = require('mongoose');

const AttendanceSchema = new mongoose.Schema({
  attendanceDate: { 
    type: String, 
    required: true, 
    index: true 
  },
  attendanceDateRaw: { type: String },
  department: { type: String, default: 'DefaultDepartment' },
  serialNo: { type: Number },

  employeeCode: { type: String, required: true, trim: true, index: true },
  employeeName: { type: String, required: true, trim: true },

  userId: { 
    type: mongoose.Schema.Types.ObjectId, 
    ref: 'User', 
    default: null 
  },

  shift: { type: String, default: 'GS' },
  scheduledInTime: { type: String, default: '00:00' },
  scheduledOutTime: { type: String, default: '00:00' },
  actualInTime: { type: String, default: '00:00' },
  actualOutTime: { type: String, default: '00:00' },

  workDuration: { type: String, default: '00:00' },
  overtime: { type: String, default: '00:00' },
  totalDuration: { type: String, default: '00:00' },
  lateBy: { type: String, default: '00:00' },
  earlyGoingBy: { type: String, default: '00:00' },

  status: { type: String, required: true, default: 'A' },
  punchRecords: { type: String, default: '' },
  importedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' }
}, {
  timestamps: true
});

// Unique index to prevent duplicate attendance on the same date for the same employee
AttendanceSchema.index({ attendanceDate: 1, employeeCode: 1 }, { unique: true });

module.exports = mongoose.model('Attendance', AttendanceSchema);
