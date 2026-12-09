const express = require('express');
const router = express.Router();
const multer = require('multer');
const Attendance = require('../models/Attendance');
const EmployeeMonthlyPayroll = require('../models/EmployeeMonthlyPayroll');
const User = require('../models/User');
const { parseAttendanceWorkbook, parseDurationToMinutes } = require('../services/attendanceExcelParser');

// Multer memory storage (Max 15MB)
const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 15 * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    const ext = file.originalname.toLowerCase();
    if (ext.endsWith('.xls') || ext.endsWith('.xlsx')) {
      cb(null, true);
    } else {
      cb(new Error('Only .xls and .xlsx Excel files are supported.'));
    }
  }
});

function normalize(s) {
  return String(s || '').toLowerCase().replace(/[^a-z0-9]/g, ' ').replace(/\s+/g, ' ').trim();
}

function phoneticNormalize(s) {
  return normalize(s)
    .replace(/sh/g, 's')
    .replace(/w/g, 'v')
    .replace(/kh/g, 'k')
    .replace(/ee/g, 'i')
    .replace(/oo/g, 'u')
    .replace(/aa/g, 'a')
    .replace(/dh/g, 'd')
    .replace(/ch/g, 'c');
}

function compactPhonetic(s) {
  return phoneticNormalize(s).replace(/\s+/g, '');
}

function findBestUser(attName, attCode, users) {
  // Exclude admin or company system accounts from employee matching
  const candidateUsers = users.filter(u => 
    u.role !== 'Admin' && 
    normalize(u.username) !== 'technohands' && 
    normalize(u.username) !== 'admin'
  );

  // 1. If explicit EMP code is given (e.g. 'EMP00003'), check exact code match
  if (attCode && /^EMP\d+$/i.test(String(attCode).trim())) {
    const rawCode = String(attCode).trim().toUpperCase();
    const codeMatch = candidateUsers.find(u => u.employeeCode && u.employeeCode.toUpperCase() === rawCode);
    if (codeMatch) return codeMatch;
  }

  const normAtt = normalize(attName);
  const phonAtt = phoneticNormalize(attName);
  const compAtt = compactPhonetic(attName);

  if (!normAtt) return null;

  // 2. Exact normalized username match
  const exactName = candidateUsers.find(u => normalize(u.username) === normAtt);
  if (exactName) return exactName;

  // 3. Exact phonetic username match
  const exactPhon = candidateUsers.find(u => phoneticNormalize(u.username) === phonAtt);
  if (exactPhon) return exactPhon;

  // 4. Compact phonetic match (space-stripped: "Krishnadatt" == "Krishna Datt")
  const exactComp = candidateUsers.find(u => compactPhonetic(u.username) === compAtt);
  if (exactComp) return exactComp;

  const attWords = phonAtt.split(' ').filter(Boolean);

  // 5. Multi-word fuzzy & phonetic matching
  for (const u of candidateUsers) {
    const normUser = normalize(u.username);
    const phonUser = phoneticNormalize(u.username);
    const compUser = compactPhonetic(u.username);

    if (normUser.startsWith(normAtt) || normAtt.startsWith(normUser) ||
        phonUser.startsWith(phonAtt) || phonAtt.startsWith(phonUser) ||
        compUser.startsWith(compAtt) || compAtt.startsWith(compUser)) {
      return u;
    }

    const userWords = phonUser.split(' ').filter(Boolean);

    // Multi-word first and last name matching
    if (attWords.length >= 2 && userWords.length >= 2) {
      const attFirst = attWords[0];
      const attLast = attWords[attWords.length - 1];
      const userFirst = userWords[0];
      const userLast = userWords[userWords.length - 1];

      const firstMatch = userFirst.startsWith(attFirst) || attFirst.startsWith(userFirst);
      const lastMatch = userLast.startsWith(attLast) || attLast.startsWith(userLast) ||
        (userLast.length >= 4 && attLast.length >= 4 && userLast.substring(0, 4) === attLast.substring(0, 4));

      if (firstMatch && lastMatch) {
        return u;
      }
    }

    if (attWords.length === 1 && userWords.length >= 1) {
      if (userWords[0] === attWords[0]) {
        return u;
      }
    }
  }

  return null;
}

/**
 * Prepares consistent employeeCode, employeeName, and userId across both daily attendance records
 * and monthly payroll summaries, ensuring DB users are accurately linked and new employees get sequential codes.
 */
function prepareAttendanceAndPayrolls(parsed, allUsers) {
  const candidateUsers = allUsers.filter(u => 
    u.role !== 'Admin' && 
    normalize(u.username) !== 'technohands' && 
    normalize(u.username) !== 'admin'
  );

  // Determine current highest numeric EMP code in database
  let maxEmpNum = 0;
  for (const u of allUsers) {
    if (u.employeeCode) {
      const m = u.employeeCode.match(/^EMP0*(\d+)$/i);
      if (m) {
        const num = parseInt(m[1], 10);
        if (num > maxEmpNum && num < 1000) maxEmpNum = num;
      }
    }
  }
  let nextNewCodeNum = maxEmpNum + 1;

  // Cache employeeName -> { systemCode, systemName, userId }
  const empMappingCache = new Map();

  function getMappingForEmployee(rawName, rawCode) {
    const key = (rawName || '').trim().toLowerCase();
    if (empMappingCache.has(key)) {
      return empMappingCache.get(key);
    }

    const validCode = (rawCode && /^EMP\d+$/i.test(String(rawCode).trim()))
      ? String(rawCode).trim().toUpperCase()
      : null;

    const matchedUser = findBestUser(rawName, validCode, candidateUsers);
    let systemCode;
    let systemName;
    let userId = null;

    if (matchedUser) {
      systemCode = matchedUser.employeeCode;
      systemName = matchedUser.username;
      userId = matchedUser._id;
    } else {
      if (validCode) {
        systemCode = validCode;
      } else {
        systemCode = 'EMP' + String(nextNewCodeNum++).padStart(5, '0');
      }
      systemName = rawName;
      userId = null;
    }

    const mapping = { systemCode, systemName, userId };
    empMappingCache.set(key, mapping);
    return mapping;
  }

  // 1. Prepare payrolls
  const preparedPayrolls = (parsed.payrolls || []).map(pay => {
    const mapping = getMappingForEmployee(pay.employeeName, pay.excelEmployeeCode);
    return {
      ...pay,
      employeeCode: mapping.systemCode,
      employeeName: mapping.systemName,
      userId: mapping.userId
    };
  });

  // 2. Prepare daily attendance records using identical mapping
  const preparedRecords = (parsed.records || []).map(record => {
    const mapping = getMappingForEmployee(record.employeeName, record.employeeCode);
    return {
      ...record,
      employeeCode: mapping.systemCode,
      employeeName: mapping.systemName,
      userId: mapping.userId
    };
  });

  return { preparedRecords, preparedPayrolls };
}

/**
 * POST /api/attendance/upload
 * Directly uploads and saves Excel attendance records date-wise into MongoDB.
 */
router.post('/upload', upload.single('file'), async (req, res) => {
  try {
    if (!req.file || !req.file.buffer) {
      return res.status(400).json({ message: 'Please select an Excel file (.xls or .xlsx) to upload.' });
    }

    const targetMonth = (req.body.targetMonth || req.query.targetMonth || '').trim() || null;

    // 1. Parse Excel workbook and date blocks
    const parsed = parseAttendanceWorkbook(req.file.buffer, req.file.originalname, targetMonth);

    // 2. Fetch all active users for smart matching
    const allUsers = await User.find({ isActive: { $ne: false } }, 'employeeCode username role');

    const isPreview = req.query.preview === 'true' || req.body.preview === 'true' || req.body.preview === true;

    // 3. Prepare records & payrolls with system employeeCode & matched users
    const { preparedRecords, preparedPayrolls } = prepareAttendanceAndPayrolls(parsed, allUsers);

    // If preview mode requested: return parsed & matched data for UI preview/editing without saving yet
    if (isPreview) {
      return res.json({
        success: true,
        preview: true,
        format: parsed.format,
        filename: req.file.originalname,
        targetMonth: targetMonth || (parsed.detectedDates && parsed.detectedDates[0] ? parsed.detectedDates[0].substring(0, 7) : null),
        detectedDates: parsed.detectedDates,
        records: preparedRecords,
        payrolls: preparedPayrolls,
        totalRecords: preparedRecords.length,
        totalPayrolls: preparedPayrolls.length,
        summary: parsed.summary
      });
    }

    // Direct save: Prepare bulk upsert operations with system employeeCode
    const bulkOps = preparedRecords.map(record => {
      return {
        updateOne: {
          filter: {
            attendanceDate: record.attendanceDate,
            employeeCode: record.employeeCode
          },
          update: {
            $set: {
              attendanceDate: record.attendanceDate,
              attendanceDateRaw: record.attendanceDateRaw,
              department: record.department,
              serialNo: record.serialNo,
              employeeCode: record.employeeCode,
              excelEmployeeCode: record.excelEmployeeCode || record.employeeCode,
              employeeName: record.employeeName,
              userId: record.userId || null,
              shift: record.shift,
              scheduledInTime: record.scheduledInTime,
              scheduledOutTime: record.scheduledOutTime,
              actualInTime: record.actualInTime,
              actualOutTime: record.actualOutTime,
              workDuration: record.workDuration,
              overtime: record.overtime,
              totalDuration: record.totalDuration,
              lateBy: record.lateBy,
              earlyGoingBy: record.earlyGoingBy,
              status: record.status,
              punchRecords: record.punchRecords,
              importedBy: req.user?._id
            }
          },
          upsert: true
        }
      };
    });

    let bulkResult = { upsertedCount: 0, modifiedCount: 0, matchedCount: 0 };
    if (bulkOps.length > 0) {
      bulkResult = await Attendance.bulkWrite(bulkOps, { ordered: false });
    }

    let payrollUpsertCount = 0;
    if (preparedPayrolls.length > 0) {
      const payrollOps = preparedPayrolls.map(pay => {
        return {
          updateOne: {
            filter: {
              month: pay.month,
              employeeCode: pay.employeeCode
            },
            update: {
              $set: {
                month: pay.month,
                employeeCode: pay.employeeCode,
                employeeName: pay.employeeName,
                userId: pay.userId || null,
                basicSalary: pay.basicSalary,
                salaryPerDay: pay.salaryPerDay,
                salaryPerHour: pay.salaryPerHour,
                presentDays: pay.presentDays,
                absentDays: pay.absentDays,
                earnedSalary: pay.earnedSalary,
                totalOtHours: pay.totalOtHours,
                otSalary: pay.otSalary,
                debit: pay.debit,
                advance: pay.advance,
                monthAdjustment: pay.monthAdjustment,
                netTotalSalary: pay.netTotalSalary,
                importedBy: req.user?._id
              }
            },
            upsert: true
          }
        };
      });

      const pResult = await EmployeeMonthlyPayroll.bulkWrite(payrollOps, { ordered: false });
      payrollUpsertCount = (pResult.upsertedCount || 0) + (pResult.modifiedCount || 0);
    }

    return res.json({
      success: true,
      message: 'Attendance imported successfully!',
      format: parsed.format,
      targetMonth: targetMonth || (parsed.detectedDates[0] ? parsed.detectedDates[0].substring(0, 7) : null),
      totalRecords: parsed.records.length,
      totalPayrolls: parsed.payrolls ? parsed.payrolls.length : 0,
      payrollUpsertCount,
      detectedDates: parsed.detectedDates,
      upsertedCount: bulkResult.upsertedCount || 0,
      modifiedCount: bulkResult.modifiedCount || 0,
      matchedCount: bulkResult.matchedCount || 0
    });

  } catch (err) {
    console.error('Attendance upload error:', err);
    return res.status(400).json({ message: err.message });
  }
});

/**
 * POST /api/attendance/parse
 * Dedicated endpoint to parse Excel file for preview and user editing without saving.
 */
router.post('/parse', upload.single('file'), async (req, res) => {
  try {
    if (!req.file || !req.file.buffer) {
      return res.status(400).json({ message: 'Please select an Excel file (.xls or .xlsx) to upload.' });
    }

    const targetMonth = (req.body.targetMonth || req.query.targetMonth || '').trim() || null;
    const parsed = parseAttendanceWorkbook(req.file.buffer, req.file.originalname, targetMonth);
    const allUsers = await User.find({ isActive: { $ne: false } }, 'employeeCode username role');

    const { preparedRecords, preparedPayrolls } = prepareAttendanceAndPayrolls(parsed, allUsers);

    return res.json({
      success: true,
      preview: true,
      format: parsed.format,
      filename: req.file.originalname,
      targetMonth: targetMonth || (parsed.detectedDates && parsed.detectedDates[0] ? parsed.detectedDates[0].substring(0, 7) : null),
      detectedDates: parsed.detectedDates,
      records: preparedRecords,
      payrolls: preparedPayrolls,
      totalRecords: preparedRecords.length,
      totalPayrolls: preparedPayrolls.length,
      summary: parsed.summary
    });
  } catch (err) {
    console.error('Attendance parse error:', err);
    return res.status(400).json({ message: err.message });
  }
});

/**
 * POST /api/attendance/confirm-save
 * Saves reviewed & edited attendance records & payroll calculations into MongoDB.
 */
router.post('/confirm-save', async (req, res) => {
  try {
    const { records = [], payrolls = [], targetMonth } = req.body;

    if (!Array.isArray(records) || records.length === 0) {
      return res.status(400).json({ message: 'No attendance records provided to save.' });
    }

    const bulkOps = records.map(record => ({
      updateOne: {
        filter: {
          attendanceDate: record.attendanceDate,
          employeeCode: record.employeeCode
        },
        update: {
          $set: {
            attendanceDate: record.attendanceDate,
            attendanceDateRaw: record.attendanceDateRaw || record.attendanceDate,
            department: record.department || 'DefaultDepartment',
            serialNo: record.serialNo,
            employeeCode: record.employeeCode,
            excelEmployeeCode: record.excelEmployeeCode || record.employeeCode,
            employeeName: record.employeeName,
            userId: record.userId || null,
            shift: record.shift || 'GS',
            scheduledInTime: record.scheduledInTime || '00:00',
            scheduledOutTime: record.scheduledOutTime || '00:00',
            actualInTime: record.actualInTime || '00:00',
            actualOutTime: record.actualOutTime || '00:00',
            workDuration: record.workDuration || '00:00',
            overtime: record.overtime || '00:00',
            totalDuration: record.totalDuration || record.workDuration || '00:00',
            lateBy: record.lateBy || '00:00',
            earlyGoingBy: record.earlyGoingBy || '00:00',
            status: record.status || 'OTHER',
            punchRecords: record.punchRecords || '',
            importedBy: req.user?._id
          }
        },
        upsert: true
      }
    }));

    let bulkResult = { upsertedCount: 0, modifiedCount: 0, matchedCount: 0 };
    if (bulkOps.length > 0) {
      bulkResult = await Attendance.bulkWrite(bulkOps, { ordered: false });
    }

    let payrollUpsertCount = 0;
    if (Array.isArray(payrolls) && payrolls.length > 0) {
      const payrollOps = payrolls.map(pay => ({
        updateOne: {
          filter: {
            month: pay.month || targetMonth,
            employeeCode: pay.employeeCode
          },
          update: {
            $set: {
              month: pay.month || targetMonth,
              employeeCode: pay.employeeCode,
              employeeName: pay.employeeName,
              userId: pay.userId || null,
              basicSalary: Number(pay.basicSalary) || 0,
              salaryPerDay: Number(pay.salaryPerDay) || 0,
              salaryPerHour: Number(pay.salaryPerHour) || 0,
              presentDays: Number(pay.presentDays) || 0,
              absentDays: Number(pay.absentDays) || 0,
              earnedSalary: Number(pay.earnedSalary) || 0,
              totalOtHours: Number(pay.totalOtHours) || 0,
              otSalary: Number(pay.otSalary) || 0,
              debit: Number(pay.debit) || 0,
              advance: Number(pay.advance) || 0,
              monthAdjustment: Number(pay.monthAdjustment) || 0,
              netTotalSalary: Number(pay.netTotalSalary) || 0,
              importedBy: req.user?._id
            }
          },
          upsert: true
        }
      }));

      const pResult = await EmployeeMonthlyPayroll.bulkWrite(payrollOps, { ordered: false });
      payrollUpsertCount = (pResult.upsertedCount || 0) + (pResult.modifiedCount || 0);
    }

    const detectedDates = Array.from(new Set(records.map(r => r.attendanceDate))).sort();

    return res.json({
      success: true,
      message: 'Attendance data saved successfully.',
      targetMonth: targetMonth || (detectedDates.length > 0 ? detectedDates[0].substring(0, 7) : null),
      totalRecords: bulkOps.length,
      savedRecords: (bulkResult.upsertedCount || 0) + (bulkResult.modifiedCount || 0) + (bulkResult.matchedCount || 0),
      totalPayrolls: payrollUpsertCount,
      detectedDates
    });
  } catch (error) {
    console.error('Error saving attendance records:', error);
    return res.status(500).json({ message: error.message || 'Failed to save attendance records to database.' });
  }
});

/**
 * GET /api/attendance
 * Retrieves saved date-wise attendance records with filters & summary KPIs.
 */
router.get('/', async (req, res) => {
  try {
    const { date, month, search, status, department, page = 1, limit = 50 } = req.query;
    const filter = {};

    if (date && date.trim()) {
      filter.attendanceDate = date.trim();
    } else if (month && month.trim()) {
      filter.attendanceDate = { $regex: new RegExp(`^${month.trim()}`) };
    }

    if (search && search.trim()) {
      const q = search.trim();
      filter.$or = [
        { employeeCode: { $regex: new RegExp(q, 'i') } },
        { employeeName: { $regex: new RegExp(q, 'i') } }
      ];
    }

    if (status && status.trim() && status.toLowerCase() !== 'all') {
      filter.status = status.trim().toUpperCase();
    }

    if (department && department.trim() && department.toLowerCase() !== 'all') {
      filter.department = department.trim();
    }

    const pageNum = Math.max(1, parseInt(page, 10) || 1);
    const limitNum = Math.max(1, Math.min(2000, parseInt(limit, 10) || 50));
    const skip = (pageNum - 1) * limitNum;

    const [records, totalCount] = await Promise.all([
      Attendance.find(filter)
        .sort({ attendanceDate: 1, serialNo: 1, employeeCode: 1 })
        .skip(skip)
        .limit(limitNum)
        .populate('userId', 'username employeeCode role email phone'),
      Attendance.countDocuments(filter)
    ]);

    // Simple, clean KPI aggregation
    const allMatching = await Attendance.find(filter, 'employeeCode status overtime lateBy');
    let presentCount = 0;
    let absentCount = 0;
    let otherCount = 0;
    let totalOtMinutes = 0;
    let lateCount = 0;
    const distinctCodes = new Set();

    for (const r of allMatching) {
      distinctCodes.add(r.employeeCode);
      const st = (r.status || '').toUpperCase();
      if (st === 'P') presentCount++;
      else if (st === 'A') absentCount++;
      else otherCount++;

      if (r.overtime && r.overtime !== '00:00') {
        totalOtMinutes += parseDurationToMinutes(r.overtime);
      }
      if (r.lateBy && r.lateBy !== '00:00') {
        lateCount++;
      }
    }

    const otHours = Math.floor(totalOtMinutes / 60);
    const otMins = totalOtMinutes % 60;

    const monthFilter = (month && month.trim()) ? month.trim() : (date && date.trim() ? date.trim().substring(0, 7) : null);
    let payrolls = [];
    if (monthFilter) {
      payrolls = await EmployeeMonthlyPayroll.find({ month: monthFilter }).sort({ employeeCode: 1 });
    }

    return res.json({
      records,
      payrolls,
      pagination: {
        total: totalCount,
        page: pageNum,
        pages: Math.ceil(totalCount / limitNum),
        limit: limitNum
      },
      kpis: {
        distinctEmployees: distinctCodes.size,
        totalRecords: totalCount,
        presentCount,
        absentCount,
        otherCount,
        totalOvertimeMinutes: totalOtMinutes,
        formattedOvertime: `${otHours} hrs ${otMins} mins`,
        lateArrivalCount: lateCount
      }
    });

  } catch (err) {
    console.error('Attendance fetch error:', err);
    return res.status(500).json({ message: err.message });
  }
});

/**
 * PUT /api/attendance/:id
 * Update individual attendance record.
 */
router.put('/:id', async (req, res) => {
  try {
    const updated = await Attendance.findByIdAndUpdate(
      req.params.id,
      { $set: req.body },
      { new: true }
    );
    if (!updated) {
      return res.status(404).json({ message: 'Attendance record not found' });
    }
    return res.json({ success: true, record: updated });
  } catch (err) {
    return res.status(500).json({ message: err.message });
  }
});

/**
 * DELETE /api/attendance/:id
 * Delete individual attendance record.
 */
router.delete('/:id', async (req, res) => {
  try {
    const removed = await Attendance.findByIdAndDelete(req.params.id);
    if (!removed) {
      return res.status(404).json({ message: 'Attendance record not found' });
    }
    return res.json({ success: true, message: 'Record deleted successfully' });
  } catch (err) {
    return res.status(500).json({ message: err.message });
  }
});

module.exports = router;
