const xlsx = require('xlsx');

const MONTH_MAP = {
  jan: '01', feb: '02', mar: '03', apr: '04', may: '05', jun: '06',
  jul: '07', aug: '08', sep: '09', oct: '10', nov: '11', dec: '12'
};

/**
 * Normalizes duration strings ("HH:mm" or "HH:mm:ss") to total integer minutes.
 */
function parseDurationToMinutes(durationStr) {
  if (!durationStr || typeof durationStr !== 'string') return 0;
  const clean = durationStr.trim();
  if (clean === '00:00' || clean === '0' || clean === '' || clean === '--:--') return 0;
  
  const parts = clean.split(':');
  if (parts.length >= 2) {
    const hours = parseInt(parts[0], 10) || 0;
    const minutes = parseInt(parts[1], 10) || 0;
    return (hours * 60) + minutes;
  }
  return 0;
}

/**
 * Formats decimal hours (e.g. 10.00, 8.50, 0.67) to "HH:mm" string.
 */
function formatDecimalHoursToHHMM(dec) {
  if (!dec || isNaN(dec) || dec <= 0) return '00:00';
  const totalMins = Math.round(dec * 60);
  const hrs = Math.floor(totalMins / 60);
  const mins = totalMins % 60;
  return `${String(hrs).padStart(2, '0')}:${String(mins).padStart(2, '0')}`;
}

/**
 * Cleans currency / numeric strings like "35,000.00", "1,166.67" to float.
 */
function parseCurrencyNumber(val) {
  if (val === undefined || val === null || val === '') return 0;
  if (typeof val === 'number') return isNaN(val) ? 0 : val;
  const clean = String(val).replace(/,/g, '').trim();
  const n = parseFloat(clean);
  return isNaN(n) ? 0 : n;
}

/**
 * Formats parsed date string (e.g. "01-Jun-2026" or "3-09-2026") into ISO "YYYY-MM-DD".
 */
function normalizeDateStringToISO(dateStr, targetMonth = null) {
  if (!dateStr) return null;

  // Handle Excel numeric serial dates (e.g. 46268)
  if (typeof dateStr === 'number' && dateStr > 30000 && dateStr < 70000) {
    const dateObj = xlsx.SSF.parse_date_code(dateStr);
    if (dateObj) {
      const y = String(dateObj.y).padStart(4, '0');
      const m = String(dateObj.m).padStart(2, '0');
      const d = String(dateObj.d).padStart(2, '0');
      return `${y}-${m}-${d}`;
    }
  }

  const clean = String(dateStr).trim();

  // Pattern 1: DD-MMM-YYYY (e.g. 01-Jun-2026 or 1-Jun-2026)
  const dmmmyyyy = clean.match(/^(\d{1,2})-([A-Za-z]{3})-(\d{4})$/);
  if (dmmmyyyy) {
    const day = dmmmyyyy[1].padStart(2, '0');
    const month = MONTH_MAP[dmmmyyyy[2].toLowerCase()] || '01';
    const year = dmmmyyyy[3];
    return `${year}-${month}-${day}`;
  }

  // Pattern 2: D-MM-YYYY or DD/MM/YYYY
  const ddmmyyyy = clean.match(/^(\d{1,2})[\/\-](\d{1,2}|[A-Za-z]{3})[\/\-](\d{2,4})$/);
  if (ddmmyyyy) {
    const day = ddmmyyyy[1].padStart(2, '0');
    let month = ddmmyyyy[2];
    if (MONTH_MAP[month.toLowerCase()]) {
      month = MONTH_MAP[month.toLowerCase()];
    } else {
      month = month.padStart(2, '0');
    }
    let year = ddmmyyyy[3];
    if (year.length === 2) year = `20${year}`;
    return `${year}-${month}-${day}`;
  }

  // Pattern 3: YYYY-MM-DD
  const yyyymmdd = clean.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (yyyymmdd) {
    return clean;
  }

  // Pattern 4: Single day number "1".."31" with targetMonth "YYYY-MM"
  const dayNum = parseInt(clean, 10);
  if (!isNaN(dayNum) && dayNum >= 1 && dayNum <= 31 && targetMonth) {
    return `${targetMonth}-${String(dayNum).padStart(2, '0')}`;
  }

  return null;
}

/**
 * Detects if the workbook follows Format 2 (Monthly Muster Roll & Salary Sheet).
 */
function checkIsMusterRollSalaryFormat(rows) {
  let hasIn = false;
  let hasOut = false;
  let hasWH = false;
  let hasSalaryHeader = false;

  for (let r = 0; r < Math.min(rows.length, 30); r++) {
    const row = rows[r];
    if (!Array.isArray(row)) continue;
    const rowStr = row.map(c => String(c).trim().toUpperCase()).join(' ');
    if (rowStr.includes('BAS. SAL') || rowStr.includes('BASIC SAL') || rowStr.includes('SAL/DAY') || rowStr.includes('O.T SALARY')) {
      hasSalaryHeader = true;
    }
    for (const cell of row) {
      const c = String(cell).trim().toUpperCase();
      if (c === 'IN') hasIn = true;
      if (c === 'OUT') hasOut = true;
      if (c === 'W.H' || c === 'WH') hasWH = true;
    }
  }

  return (hasIn && hasOut && hasWH) || hasSalaryHeader;
}

/**
 * Parses Format 2: Monthly Muster Roll & Salary Sheet
 * (4 sub-rows per employee: IN, OUT, W.H, OT/EAR + Right-side salary calculations).
 */
function parseMusterRollSalaryFormat(rows, filename, targetMonth = null) {
  const detectedDatesSet = new Set();
  const validRecords = [];
  const validPayrolls = [];
  const warnings = [];

  // 1. Locate the Header Row containing 'DATE' and all Date Columns
  let dateRowIdx = -1;
  let dayRowIdx = -1;

  for (let r = 0; r < Math.min(rows.length, 25); r++) {
    const row = rows[r];
    if (!Array.isArray(row)) continue;
    for (let c = 0; c < row.length; c++) {
      const cellText = String(row[c]).trim().toUpperCase();
      if (cellText === 'DATE' || cellText.startsWith('DATE-') || cellText.startsWith('DATE :') || cellText === 'DATES') {
        dateRowIdx = r;
        break;
      }
    }
    if (dateRowIdx !== -1) break;
  }

  // Fallback: If no explicit 'DATE' label cell, check for row with multiple date strings
  if (dateRowIdx === -1) {
    for (let r = 0; r < Math.min(rows.length, 15); r++) {
      const row = rows[r];
      if (!Array.isArray(row)) continue;
      let dateCount = 0;
      for (const cell of row) {
        if (normalizeDateStringToISO(cell, targetMonth)) dateCount++;
      }
      if (dateCount >= 5) {
        dateRowIdx = r;
        break;
      }
    }
  }

  if (dateRowIdx === -1) {
    throw new Error('Unable to find the DATE header row in the monthly muster roll sheet.');
  }

  // Row immediately below DATE usually contains DAY names (Thursday, Friday...)
  if (dateRowIdx + 1 < rows.length) {
    const nextRow = rows[dateRowIdx + 1];
    if (Array.isArray(nextRow) && nextRow.some(c => /^(monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|wed|thu|fri|sat|sun)$/i.test(String(c).trim()))) {
      dayRowIdx = dateRowIdx + 1;
    }
  }

  const headerDateRow = rows[dateRowIdx];
  const headerDayRow = dayRowIdx !== -1 ? rows[dayRowIdx] : [];

  // 2. Identify Date Columns & Payroll Columns
  const dateColumns = [];
  const payrollColMap = {};

  for (let c = 0; c < headerDateRow.length; c++) {
    const cellVal = headerDateRow[c];
    const isoDate = normalizeDateStringToISO(cellVal, targetMonth);

    if (isoDate) {
      const dayName = headerDayRow[c] ? String(headerDayRow[c]).trim() : '';
      dateColumns.push({ colIdx: c, dateISO: isoDate, dayName });
      detectedDatesSet.add(isoDate);
    }
  }

  // Helper to map header text to payroll field
  const matchPayrollHeader = (cellVal, colIdx) => {
    if (!cellVal) return;
    const h = String(cellVal).trim().toUpperCase();
    if (h.includes('ABSENT') && payrollColMap.absent === undefined) payrollColMap.absent = colIdx;
    else if (h.includes('PRESENT') && payrollColMap.present === undefined) payrollColMap.present = colIdx;
    else if ((h.includes('BAS. SAL') || h.includes('BASIC SAL') || h.includes('BAS SAL') || h === 'BASIC') && payrollColMap.basicSalary === undefined) payrollColMap.basicSalary = colIdx;
    else if ((h.includes('SAL/DAY') || h.includes('SALARY/DAY') || h.includes('SAL / DAY')) && payrollColMap.salDay === undefined) payrollColMap.salDay = colIdx;
    else if ((h.includes('SAL/HR') || h.includes('SALARY/HR') || h.includes('SAL / HR')) && payrollColMap.salHr === undefined) payrollColMap.salHr = colIdx;
    else if (h === 'DEBIT' && payrollColMap.debit === undefined) payrollColMap.debit = colIdx;
    else if (h === 'ADVANCE' && payrollColMap.advance === undefined) payrollColMap.advance = colIdx;
    else if ((h.includes('29-30/31') || h.includes('ADJUSTMENT')) && payrollColMap.adjustment === undefined) payrollColMap.adjustment = colIdx;
    else if (h === 'SALARY' && payrollColMap.salary === undefined) payrollColMap.salary = colIdx;
    else if ((h.includes('O.T SALARY') || h.includes('OT SALARY') || h.includes('O.T SAL') || h.includes('OT SAL')) && payrollColMap.otSalary === undefined) payrollColMap.otSalary = colIdx;
    else if ((h === 'TOTAL' || h.includes('NET TOTAL') || h === 'NET SALARY') && payrollColMap.total === undefined) payrollColMap.total = colIdx;
  };

  // Check both header rows for payroll columns
  for (let c = 0; c < headerDateRow.length; c++) {
    matchPayrollHeader(headerDateRow[c], c);
    if (headerDayRow && headerDayRow[c]) {
      matchPayrollHeader(headerDayRow[c], c);
    }
  }

  if (dateColumns.length === 0) {
    throw new Error('No valid dates detected in the DATE row of the muster roll sheet.');
  }

  // 3. Process Employee Blocks (Each employee has 4 rows: IN, OUT, W.H, OT/EAR)
  const startRow = (dayRowIdx !== -1 ? dayRowIdx : dateRowIdx) + 1;

  for (let r = startRow; r < rows.length; r++) {
    const row = rows[r];
    if (!row || !Array.isArray(row) || row.every(cell => !cell || String(cell).trim() === '')) {
      continue;
    }

    // Look for 'IN' in the type column (typically column index 2)
    const inColIdx = row.findIndex(c => String(c).trim().toUpperCase() === 'IN');
    if (inColIdx === -1) {
      continue;
    }

    const rowIn = rows[r];
    const rowOut = r + 1 < rows.length ? rows[r + 1] : [];
    const rowWH = r + 2 < rows.length ? rows[r + 2] : [];
    const rowOT = r + 3 < rows.length ? rows[r + 3] : [];

    // Extract Employee Identification
    const sNoVal = parseInt(rowIn[0], 10) || null;
    let rawEmpName = String(rowIn[1] || rowIn[0] || '').trim();

    // Sometimes name contains shift info like "Alkama(8)" or "Ramswaroop Saket(8)"
    let shiftVal = 'GS';
    const shiftMatch = rawEmpName.match(/\(\s*(\d+)\s*\)/);
    if (shiftMatch) {
      shiftVal = `${shiftMatch[1]}hr`;
    }

    const cleanEmpName = rawEmpName.replace(/\(\s*\d+\s*\)/g, '').trim();
    if (!cleanEmpName) continue;

    // Determine target month for payroll record
    const empMonth = targetMonth || (dateColumns.length > 0 ? dateColumns[0].dateISO.substring(0, 7) : '2026-09');

    // Process daily punch records across all date columns
    for (const dCol of dateColumns) {
      const inVal = String(rowIn[dCol.colIdx] || '').trim();
      const outVal = String(rowOut[dCol.colIdx] || '').trim();
      const whVal = parseCurrencyNumber(rowWH[dCol.colIdx]);
      const otVal = parseCurrencyNumber(rowOT[dCol.colIdx]);

      const isOff = inVal.toUpperCase() === 'OFF' || outVal.toUpperCase() === 'OFF';
      const hasPunches = (inVal && inVal !== 'OFF' && inVal !== '00:00' && inVal !== '0') || whVal > 0;

      let status = 'A';
      let actualIn = '00:00';
      let actualOut = '00:00';
      let workDur = '00:00';
      let otDur = '00:00';
      let earlyGoing = '00:00';

      if (isOff) {
        status = 'WO';
      } else if (hasPunches) {
        status = 'P';
        actualIn = inVal !== 'OFF' && inVal !== '' ? inVal : '00:00';
        actualOut = outVal !== 'OFF' && outVal !== '' ? outVal : '00:00';
        workDur = formatDecimalHoursToHHMM(whVal);
        if (otVal > 0) otDur = formatDecimalHoursToHHMM(otVal);
        if (otVal < 0) earlyGoing = formatDecimalHoursToHHMM(Math.abs(otVal));
      } else {
        const isSunday = dCol.dayName.toLowerCase().includes('sun');
        status = isSunday ? 'WO' : 'A';
      }

      validRecords.push({
        attendanceDate: dCol.dateISO,
        attendanceDateRaw: dCol.dateISO,
        department: 'DefaultDepartment',
        serialNo: sNoVal,
        employeeCode: cleanEmpName, // Will be mapped to system employeeCode in backend route
        employeeName: cleanEmpName,
        excelEmployeeCode: '',
        excelEmployeeName: rawEmpName,
        shift: shiftVal,
        scheduledInTime: '00:00',
        scheduledOutTime: '00:00',
        actualInTime: actualIn,
        actualOutTime: actualOut,
        workDuration: workDur,
        overtime: otDur,
        totalDuration: workDur,
        lateBy: '00:00',
        earlyGoingBy: earlyGoing,
        workDurationMinutes: parseDurationToMinutes(workDur),
        overtimeMinutes: parseDurationToMinutes(otDur),
        lateByMinutes: 0,
        status,
        statusRaw: inVal,
        punchRecords: (actualIn !== '00:00' || actualOut !== '00:00') ? `${actualIn}(in),${actualOut}(out)` : ''
      });
    }

    // Extract Monthly Payroll & Salary Calculation (Right Side Columns)
    let totalOtHoursNum = 0;
    if (rowOut) {
      // 1. Direct check: In Format 2, rowOut under the 'O.T Salary' column holds the OT hours (e.g. 58.03, 2.38)
      if (payrollColMap.otSalary !== undefined && rowOut[payrollColMap.otSalary] !== undefined) {
        totalOtHoursNum = parseCurrencyNumber(rowOut[payrollColMap.otSalary]);
      }
      // 2. Fallback: Search across rowOut for 'EARLY/O.T' text and grab the subsequent numeric cell
      if (totalOtHoursNum === 0) {
        for (let c = 0; c < rowOut.length; c++) {
          const cVal = String(rowOut[c] || '').trim().toUpperCase();
          if (cVal.includes('EARLY/O.T') || cVal.includes('O.T HOURS') || cVal.includes('OT HOURS')) {
            for (let k = c + 1; k < Math.min(rowOut.length, c + 15); k++) {
              const num = parseCurrencyNumber(rowOut[k]);
              if (num > 0) {
                totalOtHoursNum = num;
                break;
              }
            }
            if (totalOtHoursNum > 0) break;
          }
        }
      }
    }

    // 3. Fallback from daily attendance records if not found in Excel
    if (totalOtHoursNum === 0) {
      const empRecords = validRecords.filter(r => r.employeeName === cleanEmpName);
      const totalMins = empRecords.reduce((sum, r) => sum + (r.overtimeMinutes || 0), 0);
      if (totalMins > 0) {
        totalOtHoursNum = parseFloat((totalMins / 60).toFixed(2));
      }
    }

    let basSal = parseCurrencyNumber(payrollColMap.basicSalary !== undefined ? rowIn[payrollColMap.basicSalary] : 0);
    let salDay = parseCurrencyNumber(payrollColMap.salDay !== undefined ? rowIn[payrollColMap.salDay] : 0);
    let salHr = parseCurrencyNumber(payrollColMap.salHr !== undefined ? rowIn[payrollColMap.salHr] : 0);
    let presDays = parseInt(payrollColMap.present !== undefined ? rowIn[payrollColMap.present] : 0, 10) || 0;
    let absDays = parseInt(payrollColMap.absent !== undefined ? rowIn[payrollColMap.absent] : 0, 10) || 0;
    let earnedSal = parseCurrencyNumber(payrollColMap.salary !== undefined ? rowIn[payrollColMap.salary] : 0);
    let otSal = parseCurrencyNumber(payrollColMap.otSalary !== undefined ? rowIn[payrollColMap.otSalary] : 0);
    const debitVal = parseCurrencyNumber(payrollColMap.debit !== undefined ? rowIn[payrollColMap.debit] : 0);
    const advVal = parseCurrencyNumber(payrollColMap.advance !== undefined ? rowIn[payrollColMap.advance] : 0);
    const adjVal = parseCurrencyNumber(payrollColMap.adjustment !== undefined ? rowIn[payrollColMap.adjustment] : 0);
    let netTotSal = parseCurrencyNumber(payrollColMap.total !== undefined ? rowIn[payrollColMap.total] : 0);

    // If counts are 0, populate from daily records
    const empDaily = validRecords.filter(r => r.employeeName === cleanEmpName);
    if (presDays === 0 && empDaily.length > 0) {
      presDays = empDaily.filter(r => r.status === 'P').length;
    }
    if (absDays === 0 && empDaily.length > 0) {
      absDays = empDaily.filter(r => r.status === 'A').length;
    }

    // Standard formula calculations if values were uncalculated or blank in Excel
    const shiftHours = shiftVal.includes('8') ? 8 : 10;
    if (basSal > 0) {
      if (salDay === 0) salDay = parseFloat((basSal / 30).toFixed(2));
      if (salHr === 0) salHr = parseFloat((salDay / shiftHours).toFixed(2));
      if (earnedSal === 0 && presDays > 0) earnedSal = parseFloat((presDays * salDay).toFixed(2));
      if (otSal === 0 && totalOtHoursNum > 0) otSal = parseFloat((totalOtHoursNum * salHr).toFixed(2));
      if (netTotSal === 0) netTotSal = Math.round(earnedSal + otSal - debitVal - advVal + adjVal);
    }

    const payrollRecord = {
      month: empMonth,
      employeeCode: cleanEmpName,
      employeeName: cleanEmpName,
      excelEmployeeCode: '',
      excelEmployeeName: rawEmpName,
      basicSalary: basSal,
      salaryPerDay: salDay,
      salaryPerHour: salHr,
      presentDays: presDays,
      absentDays: absDays,
      earnedSalary: earnedSal,
      totalOtHours: totalOtHoursNum,
      otSalary: otSal,
      debit: debitVal,
      advance: advVal,
      monthAdjustment: adjVal,
      netTotalSalary: netTotSal
    };

    validPayrolls.push(payrollRecord);

    // Skip the remaining sub-rows for this employee
    r += 3;
  }

  const detectedDates = Array.from(detectedDatesSet).sort();

  return {
    format: 'MUSTER_ROLL_SALARY',
    filename,
    detectedDates,
    records: validRecords,
    payrolls: validPayrolls,
    invalidRecords: [],
    warnings,
    summary: {
      totalRecords: validRecords.length,
      detectedDatesCount: detectedDates.length,
      totalPayrollsCount: validPayrolls.length,
      invalidRecordsCount: 0
    }
  };
}

/**
 * Parses Format 1: Standard Biometric Detailed Report.
 */
function parseBiometricLogFormat(rows, filename, targetMonth = null) {
  const detectedDatesSet = new Set();
  const validRecords = [];
  const invalidRecords = [];
  const warnings = [];

  let currentDate = null;
  let currentDateRaw = null;
  let currentDepartment = 'DefaultDepartment';
  let colIndexMap = null;

  for (let rowIndex = 0; rowIndex < rows.length; rowIndex++) {
    const row = rows[rowIndex];
    if (!row || !Array.isArray(row) || row.every(cell => !cell || String(cell).trim() === '')) {
      continue;
    }

    const rowText = row.map(c => String(c).trim()).join(' ');

    // 1. Check for Attendance Date Block Header
    const dateMatch = rowText.match(/(?:Attendance\s*Date\s*[-:]?\s*)([0-9]{1,2}-[A-Za-z]{3}-[0-9]{4}|\d{4}-\d{2}-\d{2}|\d{1,2}[\/\-]\d{1,2}[\/\-]\d{4})/i);
    if (dateMatch) {
      const rawDateStr = dateMatch[1];
      const isoDate = normalizeDateStringToISO(rawDateStr, targetMonth);
      if (isoDate) {
        currentDate = isoDate;
        currentDateRaw = rawDateStr;
        detectedDatesSet.add(isoDate);
        continue;
      }
    }

    // 2. Check for Department Header
    const deptMatch = rowText.match(/(?:Department\s*[-:]?\s*)([^\r\n]+)/i);
    if (deptMatch) {
      currentDepartment = deptMatch[1].trim() || 'DefaultDepartment';
      continue;
    }

    // 3. Check for Column Table Header Row
    const isHeaderRow = row.some(cell => {
      const c = String(cell).toLowerCase();
      return c.includes('employee code') || c.includes('emp code') || (c.includes('shift') && c.includes('punch'));
    }) || (row.some(c => String(c).toLowerCase().includes('punch records')) && row.some(c => String(c).toLowerCase().includes('status')));

    if (isHeaderRow) {
      colIndexMap = {};
      row.forEach((cell, idx) => {
        const h = String(cell).toLowerCase().trim();
        if (/^s\.?\s*no$/i.test(h)) colIndexMap.sNo = idx;
        else if (/emp(?:loyee)?\s*(?:code|no|id)|card\s*no/i.test(h)) colIndexMap.employeeCode = idx;
        else if (/emp(?:loyee)?\s*name|^name$/i.test(h)) colIndexMap.employeeName = idx;
        else if (/^shift$/i.test(h)) colIndexMap.shift = idx;
        else if (/s\.?\s*in\s*time/i.test(h)) colIndexMap.sInTime = idx;
        else if (/s\.?\s*out\s*time/i.test(h)) colIndexMap.sOutTime = idx;
        else if (/a\.?\s*in\s*time|actual\s*in/i.test(h)) colIndexMap.aInTime = idx;
        else if (/a\.?\s*out\s*time|actual\s*out/i.test(h)) colIndexMap.aOutTime = idx;
        else if (/work\s*dur(?:ation)?/i.test(h)) colIndexMap.workDuration = idx;
        else if (/^ot$|over\s*time/i.test(h)) colIndexMap.overtime = idx;
        else if (/t\.?\s*dur(?:ation)?|total\s*dur/i.test(h)) colIndexMap.totalDuration = idx;
        else if (/late\s*by/i.test(h)) colIndexMap.lateBy = idx;
        else if (/early\s*going(?:\s*by)?/i.test(h)) colIndexMap.earlyGoingBy = idx;
        else if (/^status$/i.test(h)) colIndexMap.status = idx;
        else if (/punch\s*records?/i.test(h)) colIndexMap.punchRecords = idx;
      });
      continue;
    }

    // 4. Extract Data Rows
    if (currentDate && colIndexMap && colIndexMap.employeeCode !== undefined) {
      const codeRaw = String(row[colIndexMap.employeeCode] || '').trim();
      const nameRaw = colIndexMap.employeeName !== undefined ? String(row[colIndexMap.employeeName] || '').trim() : '';

      if (!codeRaw || codeRaw.toLowerCase() === 'employee code' || codeRaw.toLowerCase().startsWith('attendance date')) {
        continue;
      }

      const sNoVal = colIndexMap.sNo !== undefined ? parseInt(row[colIndexMap.sNo], 10) || null : null;
      const shiftVal = colIndexMap.shift !== undefined ? String(row[colIndexMap.shift] || '').trim() || 'GS' : 'GS';
      const sInVal = colIndexMap.sInTime !== undefined ? String(row[colIndexMap.sInTime] || '').trim() || '00:00' : '00:00';
      const sOutVal = colIndexMap.sOutTime !== undefined ? String(row[colIndexMap.sOutTime] || '').trim() || '00:00' : '00:00';
      const aInVal = colIndexMap.aInTime !== undefined ? String(row[colIndexMap.aInTime] || '').trim() || '00:00' : '00:00';
      const aOutVal = colIndexMap.aOutTime !== undefined ? String(row[colIndexMap.aOutTime] || '').trim() || '00:00' : '00:00';
      const workDurVal = colIndexMap.workDuration !== undefined ? String(row[colIndexMap.workDuration] || '').trim() || '00:00' : '00:00';
      const otVal = colIndexMap.overtime !== undefined ? String(row[colIndexMap.overtime] || '').trim() || '00:00' : '00:00';
      const tDurVal = colIndexMap.totalDuration !== undefined ? String(row[colIndexMap.totalDuration] || '').trim() || '00:00' : '00:00';
      const lateByVal = colIndexMap.lateBy !== undefined ? String(row[colIndexMap.lateBy] || '').trim() || '00:00' : '00:00';
      const earlyGoingVal = colIndexMap.earlyGoingBy !== undefined ? String(row[colIndexMap.earlyGoingBy] || '').trim() || '00:00' : '00:00';
      const punchVal = colIndexMap.punchRecords !== undefined ? String(row[colIndexMap.punchRecords] || '').trim() : '';

      const rawStatusStr = colIndexMap.status !== undefined ? String(row[colIndexMap.status] || '').trim().toUpperCase() : '';
      const hasPunchOrWork = (aInVal && aInVal !== '00:00') || (workDurVal && workDurVal !== '00:00') || (punchVal && punchVal.length > 0);
      let finalStatus = 'A';
      let statusRaw = rawStatusStr;

      if (rawStatusStr === 'P' || rawStatusStr === 'PRESENT' || rawStatusStr.includes('WO-P') || rawStatusStr.includes('WOP') || rawStatusStr.includes('P/WO')) {
        finalStatus = 'P';
      } else if (rawStatusStr === 'WO' || rawStatusStr === 'W/O' || rawStatusStr === 'WEEKLY OFF') {
        finalStatus = hasPunchOrWork ? 'P' : 'WO';
      } else if (rawStatusStr === 'A' || rawStatusStr === 'ABSENT') {
        finalStatus = hasPunchOrWork ? 'P' : 'A';
      } else if (['HD', 'OD', 'CL', 'SL'].includes(rawStatusStr)) {
        finalStatus = rawStatusStr;
      } else if (hasPunchOrWork) {
        finalStatus = 'P';
      } else if (rawStatusStr) {
        finalStatus = rawStatusStr.length <= 3 ? rawStatusStr : 'A';
      } else {
        finalStatus = 'A';
      }

      validRecords.push({
        attendanceDate: currentDate,
        attendanceDateRaw: currentDateRaw || currentDate,
        department: currentDepartment,
        serialNo: sNoVal,
        employeeCode: codeRaw,
        employeeName: nameRaw || codeRaw,
        excelEmployeeCode: codeRaw,
        excelEmployeeName: nameRaw || codeRaw,
        shift: shiftVal,
        scheduledInTime: sInVal,
        scheduledOutTime: sOutVal,
        actualInTime: aInVal,
        actualOutTime: aOutVal,
        workDuration: workDurVal,
        overtime: otVal,
        totalDuration: tDurVal,
        lateBy: lateByVal,
        earlyGoingBy: earlyGoingVal,
        workDurationMinutes: parseDurationToMinutes(workDurVal),
        overtimeMinutes: parseDurationToMinutes(otVal),
        lateByMinutes: parseDurationToMinutes(lateByVal),
        status: finalStatus,
        statusRaw,
        punchRecords: punchVal
      });
    }
  }

  const detectedDates = Array.from(detectedDatesSet).sort();

  if (detectedDates.length === 0) {
    throw new Error('No attendance dates detected in the uploaded Excel report. Please ensure the file follows the Daily Attendance Detailed Report format.');
  }

  if (validRecords.length === 0) {
    throw new Error('No valid employee attendance records extracted from the file.');
  }

  return {
    format: 'BIOMETRIC_DETAILED',
    filename,
    detectedDates,
    records: validRecords,
    payrolls: [],
    invalidRecords,
    warnings,
    summary: {
      totalRecords: validRecords.length,
      detectedDatesCount: detectedDates.length,
      totalPayrollsCount: 0,
      invalidRecordsCount: invalidRecords.length
    }
  };
}

/**
 * Main entrance to parse an Excel attendance workbook.
 * Auto-detects whether the file is Format 1 (Biometric Daily) or Format 2 (Monthly Muster Roll & Salary).
 */
function parseAttendanceWorkbook(buffer, filename, targetMonth = null) {
  const workbook = xlsx.read(buffer, { type: 'buffer', cellDates: false });
  if (!workbook.SheetNames || workbook.SheetNames.length === 0) {
    throw new Error('Excel workbook contains no readable sheets.');
  }

  const sheet = workbook.Sheets[workbook.SheetNames[0]];
  const rows = xlsx.utils.sheet_to_json(sheet, { header: 1, raw: false, defval: '' });

  if (checkIsMusterRollSalaryFormat(rows)) {
    return parseMusterRollSalaryFormat(rows, filename, targetMonth);
  }

  return parseBiometricLogFormat(rows, filename, targetMonth);
}

module.exports = {
  parseAttendanceWorkbook,
  normalizeDateStringToISO,
  parseDurationToMinutes,
  formatDecimalHoursToHHMM,
  parseCurrencyNumber
};
