import 'package:flutter/material.dart';
import 'package:techno_cart/models/attendance_model.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/attendance_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/views/employees/widgets/attendance_upload_dialog.dart';
import 'package:techno_cart/views/employees/widgets/employee_monthly_detail_dialog.dart';
import 'package:techno_cart/views/employees/widgets/month_year_picker_dialog.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';

class AttendanceReportView extends StatefulWidget {
  const AttendanceReportView({super.key});

  @override
  State<AttendanceReportView> createState() => _AttendanceReportViewState();
}

class _AttendanceReportViewState extends State<AttendanceReportView> {
  bool _isLoading = true;
  String? _errorMessage;

  // Filters
  DateTime _selectedDate = DateTime.now();
  final TextEditingController _searchCtrl = TextEditingController();

  // Data State
  List<AttendanceModel> _records = [];
  Map<String, EmployeePayrollModel> _payrollsByCode = {};
  int _currentPage = 1;
  static const int _pageSize = 2000;

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchCtrl.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {});
  }

  String _formatMonthString(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  String _formatDisplayMonth(DateTime d) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return '${months[d.month - 1]} ${d.year}';
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final monthParam = _formatMonthString(_selectedDate);

      final result = await AttendanceService.getAttendanceReport(
        month: monthParam,
        search: _searchCtrl.text.trim(),
        page: _currentPage,
        limit: _pageSize,
      );

      if (mounted) {
        final List<AttendanceModel> fetchedRecords = result['records'] ?? [];
        final List<EmployeePayrollModel> fetchedPayrolls = result['payrolls'] ?? [];
        final Map<String, EmployeePayrollModel> pMap = {};
        for (final p in fetchedPayrolls) {
          pMap[p.employeeCode] = p;
          pMap[p.employeeCode.toLowerCase()] = p;
          pMap[p.employeeName.toLowerCase().trim()] = p;
        }

        setState(() {
          _records = fetchedRecords;
          _payrollsByCode = pMap;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  void _shiftMonth(int months) {
    setState(() {
      _selectedDate = DateTime(_selectedDate.year, _selectedDate.month + months, 1);
      _currentPage = 1;
    });
    _loadData();
  }

  Future<void> _pickMonth() async {
    final picked = await MonthYearPickerDialog.show(
      context: context,
      initialDate: _selectedDate,
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, 1);
        _currentPage = 1;
      });
      _loadData();
    }
  }

  void _showUploadDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AttendanceUploadDialog(
        initialMonth: _selectedDate,
        onImportSuccess: (targetDate) {
          if (targetDate != null && targetDate.isNotEmpty) {
            try {
              final parts = targetDate.split('-');
              if (parts.length >= 2) {
                final y = int.parse(parts[0]);
                final m = int.parse(parts[1]);
                setState(() {
                  _selectedDate = DateTime(y, m, 1);
                  _currentPage = 1;
                });
              }
            } catch (_) {}
          }
          _loadData();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Attendance Register',
      userName: ApiService.username ?? 'Admin User',
      userRole: ApiService.userRole ?? 'admin',
      hideBackButton: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Action Header
            _buildHeader(),
            const SizedBox(height: 18),

            // Modern Control & Summary Strip
            _buildControlBar(),
            const SizedBox(height: 18),

            // Attendance Data Table (No outer container box)
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorMessage != null
                      ? _buildErrorState()
                      : _records.isEmpty
                          ? _buildEmptyState()
                          : _buildDataTable(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: pri.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.calendar_month_rounded, size: 24, color: pri),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Monthly Attendance Register',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Muster roll matrix with employee-wise biometric punches, daily statuses & work hours',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        ElevatedButton.icon(
          onPressed: _showUploadDialog,
          style: ElevatedButton.styleFrom(
            backgroundColor: pri,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
          icon: const Icon(Icons.upload_file_rounded, size: 19),
          label: const Text(
            'Upload Attendance Excel',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildControlBar() {
    return Row(
      children: [
        // Month Selector with < Month Year >
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 22),
                onPressed: () => _shiftMonth(-1),
                tooltip: 'Previous Month',
                visualDensity: VisualDensity.compact,
                splashRadius: 18,
              ),
              InkWell(
                onTap: _pickMonth,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.calendar_today_rounded, size: 17, color: pri),
                      const SizedBox(width: 8),
                      Text(
                        _formatDisplayMonth(_selectedDate),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_drop_down_rounded, size: 20, color: Color(0xFF64748B)),
                    ],
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 22),
                onPressed: () => _shiftMonth(1),
                tooltip: 'Next Month',
                visualDensity: VisualDensity.compact,
                splashRadius: 18,
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),

        // Search Field
        Expanded(
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _searchCtrl,
              style: const TextStyle(fontSize: 14.5, color: Color(0xFF0F172A), fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                hintText: 'Search by employee code or name...',
                hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF94A3B8), fontWeight: FontWeight.normal),
                prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF64748B)),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => _searchCtrl.clear(),
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),

        // Refresh Button
        Container(
          height: 44,
          width: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 20, color: Color(0xFF475569)),
            onPressed: _loadData,
            tooltip: 'Refresh Records',
          ),
        ),
      ],
    );
  }

  int get _daysInSelectedMonth {
    return DateTime(_selectedDate.year, _selectedDate.month + 1, 0).day;
  }

  List<EmployeeAttendanceRow> _buildEmployeeRows() {
    final Map<String, EmployeeAttendanceRow> map = {};
    final query = _searchCtrl.text.trim().toLowerCase();

    for (final r in _records) {
      final code = r.displayCode;
      final name = r.resolvedEmployeeName ?? r.excelEmployeeName;

      int day = 0;
      try {
        final parts = r.attendanceDate.split('-');
        if (parts.length == 3) {
          day = int.parse(parts[2]);
        }
      } catch (_) {}

      if (!map.containsKey(code)) {
        map[code] = EmployeeAttendanceRow(
          employeeCode: code,
          employeeName: name,
          dayRecords: {},
          allRecords: [],
        );
      }

      final row = map[code]!;
      if (day > 0) {
        row.dayRecords[day] = r;
      }
      row.allRecords.add(r);
    }

    final list = map.values.toList()
      ..sort((a, b) => a.employeeCode.compareTo(b.employeeCode));

    if (query.isNotEmpty) {
      return list.where((row) {
        return row.employeeCode.toLowerCase().contains(query) ||
               row.employeeName.toLowerCase().contains(query);
      }).toList();
    }

    return list;
  }

  Widget _buildDataTable() {
    final rows = _buildEmployeeRows();
    final daysInMonth = _daysInSelectedMonth;

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 58,
          dataRowMinHeight: 60,
          dataRowMaxHeight: 66,
          columnSpacing: 10,
          horizontalMargin: 12,
          dividerThickness: 1,
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
          dataRowColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.hovered)) {
              return const Color(0xFFF1F5F9);
            }
            return Colors.white;
          }),
          columns: [
            const DataColumn(
              columnWidth: FixedColumnWidth(115),
              label: Text(
                'Code',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF0F172A)),
              ),
            ),
            const DataColumn(
              columnWidth: FixedColumnWidth(190),
              label: Text(
                'Employee Name',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: Color(0xFF0F172A)),
              ),
            ),
            const DataColumn(
              columnWidth: FixedColumnWidth(56),
              tooltip: 'View Employee Details',
              label: Center(
                child: Text('View', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF0F172A))),
              ),
            ),
            for (int d = 1; d <= daysInMonth; d++)
              _buildDateColumnHeader(d),
            const DataColumn(
              columnWidth: FixedColumnWidth(68),
              tooltip: 'Total Present Days in Month',
              label: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Total', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: Color(0xFF057A55))),
                    Text('Present', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFF057A55))),
                  ],
                ),
              ),
            ),
            const DataColumn(
              columnWidth: FixedColumnWidth(68),
              tooltip: 'Total Absent Days in Month',
              label: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Total', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: Color(0xFFE02424))),
                    Text('Absent', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFFE02424))),
                  ],
                ),
              ),
            ),
            const DataColumn(
              columnWidth: FixedColumnWidth(74),
              tooltip: 'Total Weekly Off (Sunday) Days in Month',
              label: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Total', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: Color(0xFF475569))),
                    Text('Week Off', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFF475569))),
                  ],
                ),
              ),
            ),
          ],
          rows: rows.map((r) => _buildMatrixRow(r, daysInMonth)).toList(),
        ),
      ),
    );
  }

  DataColumn _buildDateColumnHeader(int day) {
    final date = DateTime(_selectedDate.year, _selectedDate.month, day);
    final isSunday = date.weekday == DateTime.sunday;
    const weekdays = ['', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
    final weekdayStr = weekdays[date.weekday];

    return DataColumn(
      columnWidth: const FixedColumnWidth(48),
      label: Center(
        child: Container(
          padding: isSunday ? const EdgeInsets.symmetric(horizontal: 7, vertical: 4) : EdgeInsets.zero,
          decoration: isSunday
              ? BoxDecoration(
                  color: const Color(0xFFFEF08A), // Vibrant Excel Sunday Yellow
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFFACC15), width: 1.2),
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                day.toString().padLeft(2, '0'),
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  color: isSunday ? const Color(0xFF854D0E) : const Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                weekdayStr,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 10.5,
                  color: isSunday ? const Color(0xFFB45309) : const Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  DataRow _buildMatrixRow(EmployeeAttendanceRow row, int daysInMonth) {
    return DataRow(
      cells: [
        // Employee Code Badge
        DataCell(
          InkWell(
            onTap: () => _openEmployeeDetail(row),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: pri.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: pri.withValues(alpha: 0.25), width: 1.2),
              ),
              child: Text(
                row.employeeCode,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: pri),
              ),
            ),
          ),
        ),

        // Employee Name
        DataCell(
          InkWell(
            onTap: () => _openEmployeeDetail(row),
            child: SizedBox(
              width: 175,
              child: Text(
                row.employeeName,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),

        // View Details Icon Button (Shifted right after Employee Name)
        DataCell(
          Center(
            child: Tooltip(
              message: 'View ${row.employeeName} Details',
              child: InkWell(
                onTap: () => _openEmployeeDetail(row),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 36,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: pri.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: pri.withValues(alpha: 0.25), width: 1.2),
                  ),
                  child: Icon(Icons.visibility_rounded, size: 18, color: pri),
                ),
              ),
            ),
          ),
        ),

        // Daily Status Badges
        for (int d = 1; d <= daysInMonth; d++)
          DataCell(
            _buildDayCell(row.dayRecords[d], d),
          ),

        // Total Present (P)
        DataCell(
          Center(
            child: Tooltip(
              message: '${row.employeeName}: ${row.presentCount} Days Present',
              child: Container(
                width: 42,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFDEF7EC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBCF0DA), width: 1.2),
                ),
                child: Text(
                  '${row.presentCount}',
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: Color(0xFF057A55)),
                ),
              ),
            ),
          ),
        ),

        // Total Absent (A)
        DataCell(
          Center(
            child: Tooltip(
              message: '${row.employeeName}: ${row.absentCount} Days Absent',
              child: Container(
                width: 42,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE8E8),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFBD5D5), width: 1.2),
                ),
                child: Text(
                  '${row.absentCount}',
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: Color(0xFFE02424)),
                ),
              ),
            ),
          ),
        ),

        // Total Weekly Off (WO)
        DataCell(
          Center(
            child: Tooltip(
              message: '${row.employeeName}: ${row.weeklyOffCount} Days Weekly Off',
              child: Container(
                width: 42,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
                ),
                child: Text(
                  '${row.weeklyOffCount}',
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: Color(0xFF475569)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _openEmployeeDetail(EmployeeAttendanceRow row) {
    EmployeePayrollModel? payroll = _payrollsByCode[row.employeeCode] ??
        _payrollsByCode[row.employeeCode.toLowerCase()] ??
        _payrollsByCode[row.employeeName.toLowerCase().trim()];

    if (payroll == null) {
      final cleanRowName = row.employeeName.toLowerCase().replaceAll(RegExp(r'[\s_]+'), ' ').trim();
      final rowNumCode = row.employeeCode.replaceAll(RegExp(r'[^0-9]'), '');
      for (final p in _payrollsByCode.values) {
        final cleanPName = p.employeeName.toLowerCase().replaceAll(RegExp(r'[\s_]+'), ' ').trim();
        final pNumCode = p.employeeCode.replaceAll(RegExp(r'[^0-9]'), '');
        if (cleanPName == cleanRowName ||
            p.employeeCode.toLowerCase() == row.employeeCode.toLowerCase() ||
            (rowNumCode.isNotEmpty && pNumCode.isNotEmpty && pNumCode == rowNumCode)) {
          payroll = p;
          break;
        }
      }
    }

    EmployeeMonthlyDetailDialog.show(
      context: context,
      employeeCode: row.employeeCode,
      employeeName: row.employeeName,
      selectedMonth: _selectedDate,
      payroll: payroll,
      records: List<AttendanceModel>.from(row.allRecords)
        ..sort((a, b) => a.attendanceDate.compareTo(b.attendanceDate)),
    );
  }

  Widget _buildDayCell(AttendanceModel? att, int day) {
    final date = DateTime(_selectedDate.year, _selectedDate.month, day);
    final isSunday = date.weekday == DateTime.sunday;

    if (att == null) {
      return Container(
        color: isSunday ? const Color(0xFFFEFCE8) : Colors.transparent,
        alignment: Alignment.center,
        child: Container(
          width: 38,
          height: 34,
          alignment: Alignment.center,
          decoration: isSunday
              ? BoxDecoration(
                  color: const Color(0xFFFEF9C3),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFEF08A), width: 1),
                )
              : null,
          child: Text(
            '—',
            style: TextStyle(
              color: isSunday ? const Color(0xFFCA8A04) : const Color(0xFFCBD5E1),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    Color bg;
    Color fg;
    Color borderC;
    final rawStatus = att.status.toUpperCase();
    final hasPunches = (att.actualInTime.isNotEmpty && att.actualInTime != '00:00') ||
                       (att.workDuration.isNotEmpty && att.workDuration != '00:00');
    final String status = (rawStatus == 'P' || hasPunches)
        ? 'P'
        : (rawStatus == 'WO' ? 'WO' : (rawStatus == 'A' ? 'A' : (rawStatus.length <= 2 ? rawStatus : 'P')));

    if (isSunday) {
      // In Excel: Sunday column is highlighted in Yellow!
      // When employee worked on Sunday: Bright Yellow duty badge (P)
      // When employee had Sunday Off: Peach / Salmon OFF badge (WO)
      if (status == 'P') {
        bg = const Color(0xFFFEF08A); // Bright Excel Yellow
        fg = const Color(0xFF713F12); // Deep Amber-900 / High Contrast
        borderC = const Color(0xFFEAB308); // Golden Amber Border
      } else if (status == 'WO' || status == 'OFF') {
        bg = const Color(0xFFFFEDD5); // Soft Peach / Light Salmon (matches Excel OFF)
        fg = const Color(0xFFC2410C); // Warm Rust / Orange text
        borderC = const Color(0xFFFDBA74);
      } else if (status == 'A') {
        bg = const Color(0xFFFDE8E8);
        fg = const Color(0xFFE02424);
        borderC = const Color(0xFFFBD5D5);
      } else {
        bg = const Color(0xFFFEF9C3);
        fg = const Color(0xFF854D0E);
        borderC = const Color(0xFFFACC15);
      }
    } else {
      if (status == 'P') {
        bg = const Color(0xFFDEF7EC);
        fg = const Color(0xFF057A55);
        borderC = const Color(0xFFBCF0DA);
      } else if (status == 'A') {
        bg = const Color(0xFFFDE8E8);
        fg = const Color(0xFFE02424);
        borderC = const Color(0xFFFBD5D5);
      } else if (status == 'WO' || status == 'OFF') {
        bg = const Color(0xFFFFEDD5); // Consistent Soft Peach / Warm Salmon everywhere WO appears
        fg = const Color(0xFFC2410C); // Warm Rust / Orange text
        borderC = const Color(0xFFFDBA74); // Peach border
      } else {
        bg = const Color(0xFFFFFBEB);
        fg = const Color(0xFFB45309);
        borderC = const Color(0xFFFDE68A);
      }
    }

    String tooltip = 'Day ${day.toString().padLeft(2, '0')}${isSunday ? ' (Sunday)' : ''} | Status: $status';
    if (isSunday && status == 'P') {
      tooltip += ' (Sunday Duty / Overtime)';
    }
    if (att.actualInTime.isNotEmpty && att.actualInTime != '00:00') {
      tooltip += '\nIn: ${att.actualInTime} | Out: ${att.actualOutTime}';
    }
    if (att.workDuration.isNotEmpty && att.workDuration != '00:00') {
      tooltip += '\nWork: ${att.workDuration}';
    }
    if (att.overtime.isNotEmpty && att.overtime != '00:00') {
      tooltip += ' | OT: ${att.overtime}';
    }

    return Tooltip(
      message: tooltip,
      textStyle: const TextStyle(fontSize: 12.5, color: Colors.white, fontWeight: FontWeight.w500),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Container(
        color: isSunday ? const Color(0xFFFEFCE8) : Colors.transparent, // Soft yellow wash for entire Sunday column
        alignment: Alignment.center,
        child: Container(
          width: 38,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderC, width: 1.2),
            boxShadow: (isSunday && status == 'P')
                ? [
                    BoxShadow(
                      color: const Color(0xFFEAB308).withValues(alpha: 0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    )
                  ]
                : null,
          ),
          child: Text(
            status,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: pri.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.event_busy_rounded, size: 48, color: pri),
          ),
          const SizedBox(height: 16),
          TextWidget(
            text: 'No attendance records found for ${_formatDisplayMonth(_selectedDate)}',
            fontsize: bodyLarge,
            fontWeight: bold,
            color: priText,
          ),
          const SizedBox(height: 6),
          TextWidget(
            text: 'Please choose a different month or year to view attendance records.',
            fontsize: bodySmall,
            fontWeight: normal,
            color: secText,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, size: 48, color: error),
          const SizedBox(height: 12),
          TextWidget(
            text: 'Failed to load attendance records',
            fontsize: bodyLarge,
            fontWeight: bold,
            color: error,
          ),
          const SizedBox(height: 4),
          TextWidget(
            text: _errorMessage ?? '',
            fontsize: bodySmall,
            fontWeight: normal,
            color: secText,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadData,
            style: ElevatedButton.styleFrom(backgroundColor: pri, foregroundColor: Colors.white),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }


}

class EmployeeAttendanceRow {
  final String employeeCode;
  final String employeeName;
  final Map<int, AttendanceModel> dayRecords;
  final List<AttendanceModel> allRecords;

  EmployeeAttendanceRow({
    required this.employeeCode,
    required this.employeeName,
    required this.dayRecords,
    required this.allRecords,
  });

  int get presentCount => allRecords.where((r) => r.isPresent).length;
  int get absentCount => allRecords.where((r) => r.isAbsent).length;
  int get weeklyOffCount => allRecords.where((r) => r.status.toUpperCase() == 'WO').length;
}
