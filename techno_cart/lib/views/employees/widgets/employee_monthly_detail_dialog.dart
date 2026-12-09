import 'package:flutter/material.dart';
import 'package:techno_cart/models/attendance_model.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';

class EmployeeMonthlyDetailDialog extends StatelessWidget {
  final String employeeCode;
  final String employeeName;
  final DateTime selectedMonth;
  final List<AttendanceModel> records;
  final EmployeePayrollModel? payroll;

  const EmployeeMonthlyDetailDialog({
    super.key,
    required this.employeeCode,
    required this.employeeName,
    required this.selectedMonth,
    required this.records,
    this.payroll,
  });

  static void show({
    required BuildContext context,
    required String employeeCode,
    required String employeeName,
    required DateTime selectedMonth,
    required List<AttendanceModel> records,
    EmployeePayrollModel? payroll,
  }) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => EmployeeMonthlyDetailDialog(
        employeeCode: employeeCode,
        employeeName: employeeName,
        selectedMonth: selectedMonth,
        records: records,
        payroll: payroll,
      ),
    );
  }

  String _formatMonthYear(DateTime d) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return '${months[d.month - 1]} ${d.year}';
  }

  String _formatCurrency(double val) {
    final isNegative = val < 0;
    final absVal = val.abs();
    final parts = absVal.toStringAsFixed(2).split('.');
    String intPart = parts[0];
    final decPart = parts[1];

    final buffer = StringBuffer();
    int len = intPart.length;
    for (int i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(intPart[i]);
    }
    return '${isNegative ? '-' : ''}${buffer.toString()}.$decPart';
  }

  String _formatRowDate(String dateStr) {
    try {
      final d = DateTime.parse(dateStr);
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      const weekdays = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return '${d.day.toString().padLeft(2, '0')}-${months[d.month - 1]}-${d.year} (${weekdays[d.weekday]})';
    } catch (_) {
      return dateStr;
    }
  }

  int _parseTimeToMinutes(String t) {
    if (t.isEmpty || t == '00:00' || t == '—') return 0;
    final clean = t.replaceAll('+', '').replaceAll('-', '').replaceAll(' hrs', '').trim();
    final parts = clean.split(':');
    if (parts.length >= 2) {
      final h = int.tryParse(parts[0]) ?? 0;
      final m = int.tryParse(parts[1]) ?? 0;
      return (h * 60) + m;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    int presentCount = 0;
    int absentCount = 0;
    int weeklyOffCount = 0;
    int totalOtMinutes = 0;

    for (final r in records) {
      if (r.isPresent) {
        presentCount++;
      } else if (r.status.toUpperCase() == 'WO' || r.status.toUpperCase() == 'OFF') {
        weeklyOffCount++;
      } else if (r.isAbsent) {
        absentCount++;
      }
      totalOtMinutes += r.overtimeMinutes;
    }

    // Derived or explicit payroll calculations
    final int effectivePresent = payroll?.presentDays ?? presentCount;
    final int effectiveAbsent = payroll?.absentDays ?? (absentCount > 0 ? absentCount : weeklyOffCount);
    final double effectiveBasicSalary = payroll?.basicSalary ?? 0.0;
    final double effectiveSalDay = (payroll != null && payroll!.salaryPerDay > 0)
        ? payroll!.salaryPerDay
        : (effectiveBasicSalary > 0 ? (effectiveBasicSalary / 30.0) : 0.0);
    final double effectiveSalHr = (payroll != null && payroll!.salaryPerHour > 0)
        ? payroll!.salaryPerHour
        : (effectiveSalDay > 0 ? (effectiveSalDay / 10.0) : 0.0);
    final double effectiveEarnedSalary = (payroll != null && payroll!.earnedSalary > 0)
        ? payroll!.earnedSalary
        : (effectiveSalDay > 0 ? (effectivePresent * effectiveSalDay) : 0.0);
    final double effectiveOtSalary = (payroll != null && payroll!.otSalary > 0)
        ? payroll!.otSalary
        : 0.0;

    // Resolve OT Hours accurately: if totalOtHours is 0 but otSalary & salHr exist, calculate otHours = otSalary / salHr
    double effectiveOtHours = (payroll != null && payroll!.totalOtHours > 0)
        ? payroll!.totalOtHours
        : (totalOtMinutes > 0 ? (totalOtMinutes / 60.0) : 0.0);
    if (effectiveOtHours <= 0 && effectiveOtSalary > 0 && effectiveSalHr > 0) {
      effectiveOtHours = double.parse((effectiveOtSalary / effectiveSalHr).toStringAsFixed(2));
    }

    final double effectiveDebit = payroll?.debit ?? 0.0;
    final double effectiveAdvance = payroll?.advance ?? 0.0;
    final double effectiveAdjustment = payroll?.monthAdjustment ?? 0.0;
    final double effectiveNetTotal = (payroll != null && payroll!.netTotalSalary > 0)
        ? payroll!.netTotalSalary
        : (effectiveEarnedSalary + effectiveOtSalary - effectiveDebit - effectiveAdvance + effectiveAdjustment);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1140, maxHeight: 880),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Dialog Header (Clean & Modern)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F766E).withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.badge_rounded, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              TextWidget(
                                text: employeeName,
                                fontsize: bodylittleLarge,
                                fontWeight: bold,
                                color: const Color(0xFF0F172A),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F766E).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF0F766E).withValues(alpha: 0.25)),
                                ),
                                child: Text(
                                  employeeCode,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F766E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          TextWidget(
                            text: 'Monthly Detailed Punch & Salary Report — ${_formatMonthYear(selectedMonth)}',
                            fontsize: bodySmall,
                            fontWeight: normal,
                            color: const Color(0xFF64748B),
                          ),
                        ],
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF475569)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 2. Full-Width Excel Salary & Overtime Calculation Sheet (Zero Blank Gap)
              _buildFullWidthSalaryCard(
                absent: effectiveAbsent,
                present: effectivePresent,
                basicSal: effectiveBasicSalary,
                salDay: effectiveSalDay,
                salHr: effectiveSalHr,
                debit: effectiveDebit,
                advance: effectiveAdvance,
                adjustment: effectiveAdjustment,
                salary: effectiveEarnedSalary,
                otHours: effectiveOtHours,
                otSalary: effectiveOtSalary,
                total: effectiveNetTotal,
                isFromPayroll: payroll != null,
              ),
              const SizedBox(height: 16),

              // 4. Daily Attendance Records Table (100% Full-Width Responsive Table)
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Column(
                      children: [
                        // Sticky Table Header (100% Width)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF8FAFC),
                            border: Border(
                              bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                            ),
                          ),
                          child: Row(
                            children: const [
                              Expanded(
                                flex: 21,
                                child: Text('DATE', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF475569))),
                              ),
                              Expanded(
                                flex: 13,
                                child: Center(child: Text('IN (CHECK-IN)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF475569)))),
                              ),
                              Expanded(
                                flex: 13,
                                child: Center(child: Text('OUT (CHECK-OUT)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF475569)))),
                              ),
                              Expanded(
                                flex: 17,
                                child: Center(child: Text('WORK DURATION (W.H)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF475569)))),
                              ),
                              Expanded(
                                flex: 18,
                                child: Center(child: Text('OVERTIME (OT / EAR)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF7E22CE)))),
                              ),
                              Expanded(
                                flex: 18,
                                child: Center(child: Text('TOTAL HOURS (WITH OT)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF1D4ED8)))),
                              ),
                            ],
                          ),
                        ),

                        // Scrollable Rows Body (100% Width)
                        Expanded(
                          child: records.isEmpty
                              ? const Center(
                                  child: Text('No daily attendance records found for this employee.', style: TextStyle(color: Color(0xFF94A3B8))),
                                )
                              : ListView.separated(
                                  itemCount: records.length,
                                  separatorBuilder: (_, _) => const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
                                  itemBuilder: (context, index) {
                                    final r = records[index];
                                    return _buildDailyRow(r);
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 5. Bottom Action Bar
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Close Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Full-Width Responsive Salary & Overtime Calculation Sheet
  Widget _buildFullWidthSalaryCard({
    required int absent,
    required int present,
    required double basicSal,
    required double salDay,
    required double salHr,
    required double debit,
    required double advance,
    required double adjustment,
    required double salary,
    required double otHours,
    required double otSalary,
    required double total,
    required bool isFromPayroll,
  }) {
    // Proportional flex weights for the 11 columns
    const fAbsent = 70;
    const fPresent = 75;
    const fBasSal = 110;
    const fSalDay = 95;
    const fSalHr = 85;
    const fDebit = 80;
    const fAdvance = 80;
    const fAdj = 80;
    const fSalary = 105;
    const fOtSal = 105;
    const fTotal = 120;
    const leftSpanFlex = fAbsent + fPresent + fBasSal + fSalDay + fSalHr + fDebit + fAdvance + fAdj + fSalary;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Column(
          children: [
            // Banner Top Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9),
                border: Border(bottom: BorderSide(color: Color(0xFFCBD5E1), width: 1)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.table_chart_rounded, size: 16, color: Color(0xFF1E293B)),
                  const SizedBox(width: 8),
                  const Text(
                    'EXCEL SALARY & OVERTIME CALCULATION SHEET',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: isFromPayroll ? const Color(0xFFDEF7EC) : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isFromPayroll ? const Color(0xFFBCF0DA) : const Color(0xFFFDE68A),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isFromPayroll ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                          size: 13,
                          color: isFromPayroll ? const Color(0xFF057A55) : const Color(0xFFB45309),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isFromPayroll ? 'Excel Muster Roll Verified' : 'Calculated by Excel Formula',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isFromPayroll ? const Color(0xFF057A55) : const Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Header Row (100% Width Proportional)
            Container(
              height: 38,
              decoration: const BoxDecoration(
                color: Color(0xFFE2E8F0),
                border: Border(bottom: BorderSide(color: Color(0xFFCBD5E1), width: 1)),
              ),
              child: Row(
                children: [
                  _headerCell('ABSENT', fAbsent),
                  _headerCell('PRESENT', fPresent),
                  _headerCell('BAS. SAL.', fBasSal),
                  _headerCell('SAL/DAY', fSalDay),
                  _headerCell('SAL/HR', fSalHr),
                  _headerCell('DEBIT', fDebit),
                  _headerCell('ADVANCE', fAdvance),
                  _headerCell('29-30/31', fAdj),
                  _headerCell('SALARY', fSalary),
                  _headerCell('O.T Salary', fOtSal),
                  _headerCell('TOTAL', fTotal, isLast: true, bg: const Color(0xFFDCFCE7)),
                ],
              ),
            ),

            // Data Row 1: Values (100% Width Proportional)
            Container(
              height: 40,
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Color(0xFFCBD5E1), width: 1)),
              ),
              child: Row(
                children: [
                  _dataCell('$absent', fAbsent, color: const Color(0xFF334155)),
                  _dataCell('$present', fPresent, isBold: true, color: const Color(0xFF0284C7)),
                  _dataCell(basicSal > 0 ? _formatCurrency(basicSal) : '—', fBasSal, isBold: true),
                  _dataCell(salDay > 0 ? _formatCurrency(salDay) : '—', fSalDay),
                  _dataCell(salHr > 0 ? _formatCurrency(salHr) : '—', fSalHr),
                  _dataCell(debit > 0 ? _formatCurrency(debit) : '—', fDebit, color: debit > 0 ? Colors.red : null),
                  _dataCell(advance > 0 ? _formatCurrency(advance) : '—', fAdvance, color: advance > 0 ? Colors.red : null),
                  _dataCell(adjustment != 0 ? (adjustment > 0 ? '+${_formatCurrency(adjustment)}' : _formatCurrency(adjustment)) : '—', fAdj),
                  _dataCell(salary > 0 ? _formatCurrency(salary) : '—', fSalary, isBold: true, color: const Color(0xFF0F766E)),
                  _dataCell(otSalary > 0 ? _formatCurrency(otSalary) : '0.00', fOtSal, isBold: true, color: const Color(0xFF7E22CE)),
                  _dataCell(
                    _formatCurrency(total),
                    fTotal,
                    isLast: true,
                    isBold: true,
                    bg: const Color(0xFFF0FDF4),
                    color: const Color(0xFF15803D),
                    fontSize: 13.5,
                  ),
                ],
              ),
            ),

            // Data Row 2: EARLY / O.T HOURS Structure (100% Width Proportional)
            Container(
              height: 38,
              decoration: const BoxDecoration(color: Color(0xFFF8FAFC)),
              child: Row(
                children: [
                  // Spanning label across columns 0 to 8
                  Expanded(
                    flex: leftSpanFlex,
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.centerLeft,
                      decoration: const BoxDecoration(
                        border: Border(right: BorderSide(color: Color(0xFFCBD5E1), width: 1)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.more_time_rounded, size: 15, color: Color(0xFF64748B)),
                          const SizedBox(width: 8),
                          const Text(
                            'EARLY / O.T HOURS',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: Color(0xFF475569),
                            ),
                          ),
                          if (salHr > 0) ...[
                            const SizedBox(width: 10),
                            Text(
                              '(Rate: ₹${_formatCurrency(salHr)}/hr)',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Color(0xFF94A3B8)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // OT Hours Value under O.T Salary column
                  Expanded(
                    flex: fOtSal,
                    child: Container(
                      height: 38,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFAF5FF),
                        border: Border(right: BorderSide(color: Color(0xFFCBD5E1), width: 1)),
                      ),
                      child: Text(
                        '${otHours.toStringAsFixed(2)} hrs',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF7E22CE),
                        ),
                      ),
                    ),
                  ),

                  // Net Payable under TOTAL column
                  Expanded(
                    flex: fTotal,
                    child: Container(
                      height: 38,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Color(0xFFF0FDF4)),
                      child: Text(
                        '₹${_formatCurrency(total)}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerCell(String title, int flex, {bool isLast = false, Color? bg}) {
    return Expanded(
      flex: flex,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            right: isLast ? BorderSide.none : const BorderSide(color: Color(0xFFCBD5E1), width: 1),
          ),
        ),
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
      ),
    );
  }

  Widget _dataCell(
    String val,
    int flex, {
    bool isLast = false,
    bool isBold = false,
    Color? color,
    Color? bg,
    double fontSize = 12.5,
  }) {
    return Expanded(
      flex: flex,
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            right: isLast ? BorderSide.none : const BorderSide(color: Color(0xFFCBD5E1), width: 1),
          ),
        ),
        child: Text(
          val,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: color ?? const Color(0xFF1E293B),
          ),
        ),
      ),
    );
  }


  Widget _buildDailyRow(AttendanceModel r) {
    final st = r.status.toUpperCase();
    final d = DateTime.tryParse(r.attendanceDate);
    final isSunday = d?.weekday == DateTime.sunday;

    final hasIn = r.actualInTime.isNotEmpty && r.actualInTime != '00:00';
    final hasOut = r.actualOutTime.isNotEmpty && r.actualOutTime != '00:00';
    final hasWork = r.workDuration.isNotEmpty && r.workDuration != '00:00';
    final hasOt = r.overtime.isNotEmpty && r.overtime != '00:00';

    final workMins = r.workDurationMinutes > 0 ? r.workDurationMinutes : _parseTimeToMinutes(r.workDuration);
    final otMins = r.overtimeMinutes > 0 ? r.overtimeMinutes : _parseTimeToMinutes(r.overtime);
    final totalMins = workMins + otMins;

    String workDurationFormatted = '—';
    if (workMins > 0) {
      final wh = workMins ~/ 60;
      final wm = workMins % 60;
      workDurationFormatted = '${wh.toString().padLeft(2, '0')} Hours:${wm.toString().padLeft(2, '0')} Mins';
    } else if (hasWork) {
      workDurationFormatted = '${r.workDuration} hrs';
    }

    String overtimeFormatted = '—';
    if (otMins > 0) {
      final oth = otMins ~/ 60;
      final otm = otMins % 60;
      overtimeFormatted = '+${oth.toString().padLeft(2, '0')} Hours:${otm.toString().padLeft(2, '0')} Mins';
    } else if (hasOt) {
      final parsed = _parseTimeToMinutes(r.overtime);
      if (parsed > 0) {
        final oth = parsed ~/ 60;
        final otm = parsed % 60;
        overtimeFormatted = '+${oth.toString().padLeft(2, '0')} Hours:${otm.toString().padLeft(2, '0')} Mins';
      } else {
        overtimeFormatted = '+${r.overtime}';
      }
    }

    String totalHoursFormatted = '—';
    if (totalMins > 0) {
      final th = totalMins ~/ 60;
      final tm = totalMins % 60;
      totalHoursFormatted = '${th.toString().padLeft(2, '0')} Hours:${tm.toString().padLeft(2, '0')} Mins';
    } else if (r.totalDuration.isNotEmpty && r.totalDuration != '00:00') {
      final parsed = _parseTimeToMinutes(r.totalDuration);
      if (parsed > 0) {
        final th = parsed ~/ 60;
        final tm = parsed % 60;
        totalHoursFormatted = '${th.toString().padLeft(2, '0')} Hours:${tm.toString().padLeft(2, '0')} Mins';
      } else {
        totalHoursFormatted = r.totalDuration;
      }
    }

    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: isSunday ? const Color(0xFFFEFCE8) : Colors.transparent,
      child: Row(
        children: [
          // 1. Date (flex: 21)
          Expanded(
            flex: 21,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSunday) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF08A),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFFFACC15)),
                    ),
                    child: const Text(
                      'SUN',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF854D0E)),
                    ),
                  ),
                ],
                Text(
                  _formatRowDate(r.attendanceDate),
                  style: TextStyle(
                    fontWeight: isSunday ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 12.5,
                    color: isSunday ? const Color(0xFF854D0E) : const Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
          ),

          // 2. IN (Check-In) (flex: 13)
          Expanded(
            flex: 13,
            child: Center(
              child: (st == 'WO' || st == 'OFF')
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEDD5),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFFED7AA)),
                      ),
                      child: const Text('OFF', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFC2410C))),
                    )
                  : Text(
                      hasIn ? r.actualInTime : '—',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: hasIn ? FontWeight.w700 : FontWeight.w500,
                        color: hasIn ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                      ),
                    ),
            ),
          ),

          // 3. OUT (Check-Out) (flex: 13)
          Expanded(
            flex: 13,
            child: Center(
              child: Text(
                hasOut ? r.actualOutTime : '—',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: hasOut ? FontWeight.w700 : FontWeight.w500,
                  color: hasOut ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                ),
              ),
            ),
          ),

          // 4. Work Duration (W.H) (flex: 17)
          Expanded(
            flex: 17,
            child: Center(
              child: hasWork
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDFA),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFCCFBF1)),
                      ),
                      child: Text(
                        workDurationFormatted,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F766E),
                        ),
                      ),
                    )
                  : const Text('—', style: TextStyle(color: Color(0xFF94A3B8))),
            ),
          ),

          // 5. Overtime (OT / EAR) (flex: 18)
          Expanded(
            flex: 18,
            child: Center(
              child: (otMins > 0 || hasOt)
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAF5FF),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFE9D5FF)),
                      ),
                      child: Text(
                        overtimeFormatted,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF7E22CE),
                        ),
                      ),
                    )
                  : const Text('—', style: TextStyle(color: Color(0xFF94A3B8))),
            ),
          ),

          // 6. TOTAL HOURS (WITH OT) (flex: 18)
          Expanded(
            flex: 18,
            child: Center(
              child: totalMins > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (otMins > 0 || hasOt) ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: (otMins > 0 || hasOt) ? const Color(0xFFBFDBFE) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Text(
                        totalHoursFormatted,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: (otMins > 0 || hasOt) ? const Color(0xFF1D4ED8) : const Color(0xFF334155),
                        ),
                      ),
                    )
                  : const Text('—', style: TextStyle(color: Color(0xFF94A3B8))),
            ),
          ),
        ],
      ),
    );
  }
}
