import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:techno_cart/models/attendance_model.dart';
import 'package:techno_cart/services/attendance_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/utils/file_picker_helper.dart';
import 'package:techno_cart/views/employees/widgets/month_year_picker_dialog.dart';
import 'package:techno_cart/widget/text_widget.dart';

class AttendanceUploadDialog extends StatefulWidget {
  final DateTime? initialMonth;
  final Function(String? targetDate) onImportSuccess;

  const AttendanceUploadDialog({
    super.key,
    this.initialMonth,
    required this.onImportSuccess,
  });

  @override
  State<AttendanceUploadDialog> createState() => _AttendanceUploadDialogState();
}

class _AttendanceUploadDialogState extends State<AttendanceUploadDialog> {
  bool _isLoading = false;
  bool _isSaving = false;
  String? _loadingMessage;

  late int _selectedYear;
  late int _selectedMonth;

  // Preview state
  bool _previewMode = false;
  String _parsedFileName = '';
  String _targetMonthStr = '';
  List<Map<String, dynamic>> _parsedRecords = [];
  List<EmployeePayrollModel> _parsedPayrolls = [];
  List<String> _detectedDates = [];
  String _searchQuery = '';

  static const List<String> _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  @override
  void initState() {
    super.initState();
    final baseDate = widget.initialMonth ?? DateTime.now();
    _selectedYear = baseDate.year;
    _selectedMonth = baseDate.month;
    _targetMonthStr = '$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}';
  }

  void _updateTargetMonth() {
    _targetMonthStr = '$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}';
  }

  Future<void> _openCalendarPicker() async {
    final picked = await MonthYearPickerDialog.show(
      context: context,
      initialDate: DateTime(_selectedYear, _selectedMonth, 1),
    );
    if (picked != null) {
      setState(() {
        _selectedYear = picked.year;
        _selectedMonth = picked.month;
        _updateTargetMonth();
      });
    }
  }

  void _shiftMonth(int delta) {
    var m = _selectedMonth + delta;
    var y = _selectedYear;
    if (m > 12) {
      m = 1;
      y++;
    } else if (m < 1) {
      m = 12;
      y--;
    }
    setState(() {
      _selectedYear = y;
      _selectedMonth = m;
      _updateTargetMonth();
    });
  }

  Future<void> _pickAndParseForPreview() async {
    try {
      final picked = await pickExcelFileBytes();
      if (picked == null) return;

      final String fileName = picked['name'] ?? 'attendance.xls';
      final List<int> rawBytes = picked['bytes'] ?? [];

      if (rawBytes.isEmpty) {
        _showError('Selected file appears empty or cannot be read.');
        return;
      }

      setState(() {
        _isLoading = true;
        _loadingMessage = 'Reading and parsing "$fileName"...';
      });

      final response = await AttendanceService.parseAttendanceFileForPreview(
        Uint8List.fromList(rawBytes),
        fileName,
        targetMonth: _targetMonthStr,
      );

      final rawRecords = (response['records'] as List? ?? []).cast<Map<String, dynamic>>();
      final rawPayrolls = (response['payrolls'] as List? ?? []).cast<Map<String, dynamic>>();
      final List<String> detected = (response['detectedDates'] as List? ?? []).map((e) => e.toString()).toList();
      final targetM = response['targetMonth']?.toString() ?? _targetMonthStr;

      final payrollModels = rawPayrolls.map((p) => EmployeePayrollModel.fromMap(p)).toList();

      if (mounted) {
        setState(() {
          _isLoading = false;
          _previewMode = true;
          _parsedFileName = fileName;
          _targetMonthStr = targetM;
          _parsedRecords = rawRecords;
          _parsedPayrolls = payrollModels;
          _detectedDates = detected;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingMessage = null;
        });
        _showError(e.toString());
      }
    }
  }

  Future<void> _saveVerifiedDataToDb() async {
    if (_parsedRecords.isEmpty && _parsedPayrolls.isEmpty) {
      _showError('No records to save.');
      return;
    }

    try {
      setState(() {
        _isSaving = true;
      });

      final payrollsMapList = _parsedPayrolls.map((p) => p.toMap()).toList();

      final res = await AttendanceService.confirmAndSaveAttendance(
        records: _parsedRecords,
        payrolls: payrollsMapList,
        targetMonth: _targetMonthStr,
      );

      if (mounted) {
        Navigator.pop(context); // Close dialog

        final totalRec = res['totalRecords'] ?? _parsedRecords.length;
        final totalPay = res['totalPayrolls'] ?? _parsedPayrolls.length;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Attendance data successfully saved in database! ($totalRec records, $totalPay payrolls)',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF057A55),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );

        widget.onImportSuccess(_targetMonthStr);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        _showError(e.toString());
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _openEditPayrollDialog(int index) {
    final p = _parsedPayrolls[index];

    final nameCtrl = TextEditingController(text: p.employeeName);
    final codeCtrl = TextEditingController(text: p.employeeCode);
    final basicCtrl = TextEditingController(text: p.basicSalary.toStringAsFixed(0));
    final presentCtrl = TextEditingController(text: p.presentDays.toString());
    final absentCtrl = TextEditingController(text: p.absentDays.toString());
    final salPerDayCtrl = TextEditingController(text: p.salaryPerDay.toStringAsFixed(2));
    final salPerHrCtrl = TextEditingController(text: p.salaryPerHour.toStringAsFixed(2));
    final earnedSalCtrl = TextEditingController(text: p.earnedSalary.toStringAsFixed(2));
    final debitCtrl = TextEditingController(text: p.debit.toStringAsFixed(0));
    final advanceCtrl = TextEditingController(text: p.advance.toStringAsFixed(0));
    final adjustCtrl = TextEditingController(text: p.monthAdjustment.toStringAsFixed(0));
    final otSalCtrl = TextEditingController(text: p.otSalary.toStringAsFixed(0));
    final otHoursCtrl = TextEditingController(text: p.totalOtHours.toStringAsFixed(2));
    final netTotalCtrl = TextEditingController(text: p.netTotalSalary.toStringAsFixed(2));

    bool isCodeLocked = true;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            void recalcFromBasicAndDays() {
              final double basic = double.tryParse(basicCtrl.text.trim()) ?? 0;
              final int present = int.tryParse(presentCtrl.text.trim()) ?? 0;
              final int absent = int.tryParse(absentCtrl.text.trim()) ?? 0;
              final double otSal = double.tryParse(otSalCtrl.text.trim()) ?? 0;
              final double debit = double.tryParse(debitCtrl.text.trim()) ?? 0;
              final double advance = double.tryParse(advanceCtrl.text.trim()) ?? 0;
              final double adjust = double.tryParse(adjustCtrl.text.trim()) ?? 0;

              final totalDays = (present + absent > 0) ? (present + absent) : 30;
              final salPerDay = totalDays > 0 ? (basic / totalDays) : 0.0;
              final salPerHr = salPerDay / 8.0;
              final earnedSal = salPerDay * present;
              final netTotal = earnedSal + otSal - debit - advance + adjust;

              salPerDayCtrl.text = salPerDay.toStringAsFixed(2);
              salPerHrCtrl.text = salPerHr.toStringAsFixed(2);
              earnedSalCtrl.text = earnedSal.toStringAsFixed(2);
              netTotalCtrl.text = netTotal.toStringAsFixed(2);
            }

            void recalcNetOnly() {
              final double earnedSal = double.tryParse(earnedSalCtrl.text.trim()) ?? 0;
              final double otSal = double.tryParse(otSalCtrl.text.trim()) ?? 0;
              final double debit = double.tryParse(debitCtrl.text.trim()) ?? 0;
              final double advance = double.tryParse(advanceCtrl.text.trim()) ?? 0;
              final double adjust = double.tryParse(adjustCtrl.text.trim()) ?? 0;

              final netTotal = earnedSal + otSal - debit - advance + adjust;
              netTotalCtrl.text = netTotal.toStringAsFixed(2);
            }

            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Container(
                width: 660,
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.90),
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Dialog Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: pri.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(Icons.edit_note_rounded, color: pri, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Edit Employee & Payroll Details',
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                              ),
                              Text(
                                'Code: ${codeCtrl.text} • Month: ${p.month} • All fields editable before saving to DB',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close, size: 20, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                    const Divider(height: 22),

                    // Inputs Grid
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Employee Identity
                            _buildSectionHeader('Employee Information', Icons.badge_outlined),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: _buildTextField(
                                    label: 'Employee Name',
                                    controller: nameCtrl,
                                    keyboardType: TextInputType.name,
                                    onChanged: (_) => setDialogState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 2,
                                  child: _buildTextField(
                                    label: isCodeLocked ? 'Employee ID (Fixed)' : 'Employee ID (Editable)',
                                    controller: codeCtrl,
                                    keyboardType: TextInputType.text,
                                    readOnly: isCodeLocked,
                                    fillColor: isCodeLocked ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        isCodeLocked ? Icons.lock_outline_rounded : Icons.lock_open_rounded,
                                        size: 18,
                                        color: isCodeLocked ? const Color(0xFF64748B) : pri,
                                      ),
                                      tooltip: isCodeLocked ? 'Employee ID is fixed. Click to unlock & edit.' : 'Employee ID is unlocked.',
                                      onPressed: () => setDialogState(() => isCodeLocked = !isCodeLocked),
                                    ),
                                    onChanged: (_) => setDialogState(() {}),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // 2. Salary & Attendance Days
                            _buildSectionHeader('Salary & Attendance Days', Icons.event_available_outlined),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Basic Salary (₹)',
                                    controller: basicCtrl,
                                    onChanged: (_) {
                                      recalcFromBasicAndDays();
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Present Days',
                                    controller: presentCtrl,
                                    onChanged: (_) {
                                      recalcFromBasicAndDays();
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Absent Days',
                                    controller: absentCtrl,
                                    onChanged: (_) {
                                      recalcFromBasicAndDays();
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // 3. Rates & Earned Salary
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Sal / Day (₹)',
                                    controller: salPerDayCtrl,
                                    onChanged: (_) {
                                      final double spd = double.tryParse(salPerDayCtrl.text.trim()) ?? 0;
                                      final int pr = int.tryParse(presentCtrl.text.trim()) ?? 0;
                                      salPerHrCtrl.text = (spd / 8.0).toStringAsFixed(2);
                                      earnedSalCtrl.text = (spd * pr).toStringAsFixed(2);
                                      recalcNetOnly();
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Sal / Hour (₹)',
                                    controller: salPerHrCtrl,
                                    onChanged: (_) => setDialogState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Earned Salary (₹)',
                                    controller: earnedSalCtrl,
                                    onChanged: (_) {
                                      recalcNetOnly();
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // 4. Overtime, Deductions & Adjustments
                            _buildSectionHeader('Overtime, Deductions & Adjustments', Icons.price_change_outlined),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'O.T. Salary (₹)',
                                    controller: otSalCtrl,
                                    onChanged: (_) {
                                      recalcNetOnly();
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'O.T. Hours',
                                    controller: otHoursCtrl,
                                    onChanged: (_) => setDialogState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Debit (₹)',
                                    controller: debitCtrl,
                                    onChanged: (_) {
                                      recalcNetOnly();
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Advance (₹)',
                                    controller: advanceCtrl,
                                    onChanged: (_) {
                                      recalcNetOnly();
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Adjustment 29-30/31 (₹)',
                                    controller: adjustCtrl,
                                    onChanged: (_) {
                                      recalcNetOnly();
                                      setDialogState(() {});
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Net Total Salary (₹)',
                                    controller: netTotalCtrl,
                                    fillColor: const Color(0xFFDEF7EC),
                                    onChanged: (_) => setDialogState(() {}),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Formula Re-Calculate Action Strip
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline_rounded, size: 16, color: pri),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'All fields can be manually entered or auto-calculated from formula.',
                                      style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () {
                                      recalcFromBasicAndDays();
                                      setDialogState(() {});
                                    },
                                    icon: const Icon(Icons.calculate_outlined, size: 16),
                                    label: const Text('Recalculate All', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),
                    // Action Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () {
                            final newName = nameCtrl.text.trim();
                            final newCode = codeCtrl.text.trim();
                            final double basic = double.tryParse(basicCtrl.text.trim()) ?? 0;
                            final int present = int.tryParse(presentCtrl.text.trim()) ?? 0;
                            final int absent = int.tryParse(absentCtrl.text.trim()) ?? 0;
                            final double salPerDay = double.tryParse(salPerDayCtrl.text.trim()) ?? 0;
                            final double salPerHr = double.tryParse(salPerHrCtrl.text.trim()) ?? 0;
                            final double earnedSal = double.tryParse(earnedSalCtrl.text.trim()) ?? 0;
                            final double debit = double.tryParse(debitCtrl.text.trim()) ?? 0;
                            final double advance = double.tryParse(advanceCtrl.text.trim()) ?? 0;
                            final double adjust = double.tryParse(adjustCtrl.text.trim()) ?? 0;
                            final double otSal = double.tryParse(otSalCtrl.text.trim()) ?? 0;
                            final double otHours = double.tryParse(otHoursCtrl.text.trim()) ?? 0;
                            final double netTotal = double.tryParse(netTotalCtrl.text.trim()) ?? 0;

                            final oldCode = p.employeeCode;
                            final oldName = p.employeeName;
                            final oldExcelName = p.excelEmployeeName;

                            final updated = p.copyWith(
                              employeeName: newName.isNotEmpty ? newName : p.employeeName,
                              employeeCode: newCode.isNotEmpty ? newCode : p.employeeCode,
                              basicSalary: basic,
                              presentDays: present,
                              absentDays: absent,
                              salaryPerDay: salPerDay,
                              salaryPerHour: salPerHr,
                              earnedSalary: earnedSal,
                              debit: debit,
                              advance: advance,
                              monthAdjustment: adjust,
                              otSalary: otSal,
                              totalOtHours: otHours,
                              netTotalSalary: netTotal,
                            );

                            setState(() {
                              _parsedPayrolls[index] = updated;

                              // Also synchronize _parsedRecords if name or code changed
                              if (updated.employeeName != oldName || updated.employeeCode != oldCode) {
                                for (var r in _parsedRecords) {
                                  final c = (r['employeeCode'] ?? '').toString().trim().toLowerCase();
                                  final n = (r['employeeName'] ?? '').toString().trim().toLowerCase();
                                  if ((c.isNotEmpty && c == oldCode.toLowerCase()) ||
                                      (n.isNotEmpty && (n == oldName.toLowerCase() || (oldExcelName.isNotEmpty && n == oldExcelName.toLowerCase())))) {
                                    r['employeeCode'] = updated.employeeCode;
                                    r['employeeName'] = updated.employeeName;
                                  }
                                }
                              }
                            });
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: pri,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Apply Changes', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: pri),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: priText,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
    TextInputType keyboardType = TextInputType.number,
    bool readOnly = false,
    Widget? suffixIcon,
    Color? fillColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          readOnly: readOnly,
          keyboardType: keyboardType,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: readOnly ? const Color(0xFF64748B) : const Color(0xFF0F172A),
          ),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            filled: true,
            fillColor: fillColor ?? (readOnly ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC)),
            suffixIcon: suffixIcon,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: readOnly ? const Color(0xFFE2E8F0) : const Color(0xFFCBD5E1))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
          ),
          onChanged: onChanged,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: _previewMode
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 24)
          : const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(
          maxWidth: _previewMode
              ? MediaQuery.of(context).size.width * 0.98
              : 540,
          maxHeight: _previewMode ? MediaQuery.of(context).size.height * 0.94 : 620,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 30,
              offset: const Offset(0, 10),
            )
          ],
        ),
        child: _isLoading
            ? _buildLoadingState()
            : (_previewMode ? _buildPreviewState() : _buildPickState()),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: pri),
          const SizedBox(height: 24),
          TextWidget(
            text: _loadingMessage ?? 'Reading and parsing Excel attendance...',
            fontsize: bodyLarge,
            fontWeight: semiBold,
            color: priText,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          TextWidget(
            text: 'Extracting dates, punches, overtime hours, and salary calculations for verification...',
            fontsize: bodySmall,
            fontWeight: normal,
            color: secText,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildPickState() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: lightBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(bottom: BorderSide(color: borderColor)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: pri.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.upload_file_rounded, color: pri, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: 'Upload Attendance & Payroll Excel',
                      fontsize: bodyLarge,
                      fontWeight: bold,
                      color: priText,
                    ),
                    const SizedBox(height: 2),
                    TextWidget(
                      text: 'Select Daily Report or Monthly Muster Roll Sheet (.xls / .xlsx)',
                      fontsize: bodySmall,
                      fontWeight: normal,
                      color: secText,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: secText, size: 20),
              ),
            ],
          ),
        ),

        // Body
        Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Target Month & Year Selector
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: lightBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.calendar_month_rounded, size: 18, color: pri),
                        const SizedBox(width: 8),
                        Text(
                          'Target Attendance Month & Year',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: priText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Calendar Selector Tile
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: pri.withValues(alpha: 0.4), width: 1.4),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left_rounded, size: 24),
                            onPressed: () => _shiftMonth(-1),
                            tooltip: 'Previous Month',
                            color: pri,
                            visualDensity: VisualDensity.compact,
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: _openCalendarPicker,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.event_note_rounded, size: 20, color: pri),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${_monthNames[_selectedMonth - 1]} $_selectedYear',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.arrow_drop_down_rounded, size: 22, color: pri),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right_rounded, size: 24),
                            onPressed: () => _shiftMonth(1),
                            tooltip: 'Next Month',
                            color: pri,
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // File Picker Area
              GestureDetector(
                onTap: _pickAndParseForPreview,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
                  decoration: BoxDecoration(
                    color: lightBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: pri.withValues(alpha: 0.4), width: 1.5),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: pri.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.cloud_upload_outlined, size: 44, color: pri),
                      ),
                      const SizedBox(height: 14),
                      TextWidget(
                        text: 'Click to select Excel Report file',
                        fontsize: bodyMedium,
                        fontWeight: semiBold,
                        color: priText,
                      ),
                      const SizedBox(height: 6),
                      TextWidget(
                        text: 'Supports Biometric Daily Logs & Monthly Muster Roll with Salary',
                        fontsize: bodySmall,
                        fontWeight: normal,
                        color: hintColor,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 16, color: secText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextWidget(
                      text: 'Excel will be parsed and displayed in an editable preview table so you can verify and modify any calculations before saving to database.',
                      fontsize: 11,
                      fontWeight: normal,
                      color: secText,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewState() {
    final filteredPayrolls = _parsedPayrolls.where((p) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return p.employeeName.toLowerCase().contains(q) || p.employeeCode.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        // Top Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: pri.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.table_chart_rounded, color: pri, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Verify & Edit Excel Attendance Before Saving',
                          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFFCD34D)),
                          ),
                          child: const Text(
                            'Draft Preview • Not Saved in DB Yet',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF92400E)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'File: $_parsedFileName • Target Month: $_targetMonthStr • ${_parsedPayrolls.length} Employees • ${_parsedRecords.length} Records (${_detectedDates.length} Days)',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),

        // Info Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          color: const Color(0xFFEFF6FF),
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined, size: 18, color: Color(0xFF1D4ED8)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Review extracted numbers below. You can edit any employee salary, attendance days, or deductions directly before clicking "Save to Database".',
                  style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF), fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 12),
              // Unified Badges (No Tabs)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.people_alt_rounded, size: 14, color: Color(0xFF1D4ED8)),
                    const SizedBox(width: 6),
                    Text(
                      '${_parsedPayrolls.length} Employees',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF1E40AF)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBCF0DA)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.history_toggle_off_rounded, size: 14, color: Color(0xFF057A55)),
                    const SizedBox(width: 6),
                    Text(
                      '${_parsedRecords.length} Punches',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF065F46)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Search Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    onChanged: (val) => setState(() => _searchQuery = val.trim()),
                    decoration: InputDecoration(
                      hintText: 'Search employee by name or code...',
                      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                      prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF94A3B8)),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Content Area (Expanded Unified Table)
        Expanded(
          child: _parsedPayrolls.isNotEmpty
              ? _buildPayrollPreviewTable(filteredPayrolls)
              : _buildDailyRecordsPreviewTable(),
        ),

        // Footer Action Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
            border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _isSaving ? null : () => setState(() => _previewMode = false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF475569),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Select Another File', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              const Spacer(),
              if (_parsedPayrolls.isNotEmpty) ...[
                Builder(
                  builder: (_) {
                    final totalNet = _parsedPayrolls.fold<double>(0.0, (sum, p) => sum + p.netTotalSalary);
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDEF7EC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBCF0DA)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Total Net Payroll: ', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF03543F))),
                          Text('₹${totalNet.toStringAsFixed(2)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF03543F))),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(width: 14),
              ],
              TextButton(
                onPressed: _isSaving ? null : () => Navigator.pop(context),
                child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveVerifiedDataToDb,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF057A55),
                  foregroundColor: Colors.white,
                  elevation: 1,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: _isSaving
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.cloud_done_rounded, size: 18),
                label: Text(
                  _isSaving ? 'Saving to Database...' : 'Save to Database (${_parsedRecords.length} Records)',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openEmployeeDailyPunchesDialog(EmployeePayrollModel initialP) {
    final pCode = initialP.employeeCode.trim().toLowerCase();
    final pName = initialP.employeeName.trim().toLowerCase();
    final pExcel = initialP.excelEmployeeName.trim().toLowerCase();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            final empRecords = _parsedRecords.where((r) {
              final c = (r['employeeCode'] ?? '').toString().trim().toLowerCase();
              final n = (r['employeeName'] ?? '').toString().trim().toLowerCase();
              return (c.isNotEmpty && c == pCode) ||
                  (n.isNotEmpty && (n == pName || (pExcel.isNotEmpty && n == pExcel)));
            }).toList()
              ..sort((a, b) => (a['attendanceDate'] ?? '').toString().compareTo((b['attendanceDate'] ?? '').toString()));

            final p = _parsedPayrolls.firstWhere(
              (x) => x.employeeCode.toLowerCase() == initialP.employeeCode.toLowerCase(),
              orElse: () => initialP,
            );

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Container(
                width: 860,
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Modal Header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.date_range_rounded, size: 20, color: Color(0xFF1D4ED8)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${p.employeeName} (${p.employeeCode})',
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                ),
                                Text(
                                  'Target Month: $_targetMonthStr • ${empRecords.length} Daily Punch Records • Click "Edit" to fix incorrect In/Out time',
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),

                    // Stats strip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      color: const Color(0xFFF1F5F9),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          _buildMiniBadge('Present', '${p.presentDays}', const Color(0xFF057A55), const Color(0xFFDEF7EC)),
                          _buildMiniBadge('Absent', '${p.absentDays}', const Color(0xFFE02424), const Color(0xFFFDE8E8)),
                          _buildMiniBadge('Basic Sal.', '₹${p.basicSalary.toStringAsFixed(0)}', const Color(0xFF0F172A), Colors.white),
                          _buildMiniBadge('Sal/Day', '₹${p.salaryPerDay.toStringAsFixed(2)}', const Color(0xFF475569), Colors.white),
                          _buildMiniBadge('OT Salary', '₹${p.otSalary.toStringAsFixed(2)}', const Color(0xFFB45309), const Color(0xFFFEF3C7)),
                          _buildMiniBadge('Net Total', '₹${p.netTotalSalary.toStringAsFixed(2)}', const Color(0xFF057A55), const Color(0xFFDEF7EC)),
                        ],
                      ),
                    ),

                    // Daily Punches List
                    Expanded(
                      child: empRecords.isEmpty
                          ? const Center(
                              child: Text('No daily punch records found for this employee.', style: TextStyle(color: Color(0xFF94A3B8))),
                            )
                          : SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              child: DataTable(
                                headingRowHeight: 38,
                                dataRowMinHeight: 38,
                                dataRowMaxHeight: 44,
                                columnSpacing: 14,
                                horizontalMargin: 8,
                                headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                                columns: const [
                                  DataColumn(label: Text('Date', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                                  DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                                  DataColumn(label: Text('In Time', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                                  DataColumn(label: Text('Out Time', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                                  DataColumn(label: Text('Work Dur.', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                                  DataColumn(label: Text('Overtime', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                                  DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF1D4ED8)))),
                                ],
                                rows: empRecords.map((r) {
                                  final st = (r['status'] ?? 'A').toString().toUpperCase();
                                  final isP = st == 'P';
                                  final isWO = st == 'WO' || st == 'OFF';
                                  final dateStr = (r['attendanceDate'] ?? '').toString();

                                  return DataRow(
                                    cells: [
                                      DataCell(Text(dateStr, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                                      DataCell(
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: isP ? const Color(0xFFDEF7EC) : (isWO ? const Color(0xFFFFEDD5) : const Color(0xFFFDE8E8)),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            st,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: isP ? const Color(0xFF057A55) : (isWO ? const Color(0xFFC2410C) : const Color(0xFFE02424)),
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(Text(r['actualInTime'] ?? '00:00', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                                      DataCell(Text(r['actualOutTime'] ?? '00:00', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                                      DataCell(Text(r['workDuration'] ?? '00:00', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                                      DataCell(Text(r['overtime'] ?? '00:00', style: const TextStyle(fontSize: 12, color: Color(0xFFB45309)))),
                                      DataCell(
                                        InkWell(
                                          onTap: () {
                                            _openEditDailyPunchDialog(
                                              p,
                                              dateStr,
                                              r,
                                              onPunchSaved: () => setModalState(() {}),
                                            );
                                          },
                                          borderRadius: BorderRadius.circular(6),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEFF6FF),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: const Color(0xFFBFDBFE)),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.edit_outlined, size: 13, color: Color(0xFF1D4ED8)),
                                                SizedBox(width: 4),
                                                Text('Edit Time', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1D4ED8))),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                    ),

                    // Footer
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
                        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        child: const Text('Close', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openEditDailyPunchDialog(
    EmployeePayrollModel p,
    String dateStr,
    Map<String, dynamic>? initialRec, {
    VoidCallback? onPunchSaved,
  }) {
    final rawStatus = (initialRec?['status'] ?? 'P').toString().toUpperCase();
    String currentStatus = (rawStatus == 'P' || rawStatus == 'WO' || rawStatus == 'A' || rawStatus == 'HD')
        ? rawStatus
        : 'P';

    final inTimeCtrl = TextEditingController(
      text: (initialRec?['actualInTime'] ?? initialRec?['inTime'] ?? (currentStatus == 'P' ? '09:00' : '00:00')).toString(),
    );
    final outTimeCtrl = TextEditingController(
      text: (initialRec?['actualOutTime'] ?? initialRec?['outTime'] ?? (currentStatus == 'P' ? '18:00' : '00:00')).toString(),
    );
    final workDurCtrl = TextEditingController(
      text: (initialRec?['workDuration'] ?? (currentStatus == 'P' ? '09:00' : '00:00')).toString(),
    );
    final overtimeCtrl = TextEditingController(
      text: (initialRec?['overtime'] ?? (currentStatus == 'P' ? '01:00' : '00:00')).toString(),
    );

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            void autoComputeTimes() {
              final inStr = inTimeCtrl.text.trim();
              final outStr = outTimeCtrl.text.trim();
              final inParts = inStr.split(':');
              final outParts = outStr.split(':');
              if (inParts.length >= 2 && outParts.length >= 2) {
                final inMin = (int.tryParse(inParts[0]) ?? 0) * 60 + (int.tryParse(inParts[1]) ?? 0);
                final outMin = (int.tryParse(outParts[0]) ?? 0) * 60 + (int.tryParse(outParts[1]) ?? 0);
                if (outMin > inMin) {
                  final diff = outMin - inMin;
                  final h = diff ~/ 60;
                  final m = diff % 60;
                  workDurCtrl.text = '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

                  if (diff > 8 * 60) {
                    final otMin = diff - 8 * 60;
                    final otH = otMin ~/ 60;
                    final otM = otMin % 60;
                    overtimeCtrl.text = '${otH.toString().padLeft(2, '0')}:${otM.toString().padLeft(2, '0')}';
                  } else {
                    overtimeCtrl.text = '00:00';
                  }
                }
              }
            }

            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
              child: Container(
                width: 480,
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: pri.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(Icons.access_time_filled_rounded, color: pri, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Edit Daily Punch: ${p.employeeName}',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Date: $dateStr • ${p.employeeCode}',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close, size: 20, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    // Status Chips
                    const Text('Attendance Status', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _buildStatusChoiceChip('Present (P)', 'P', currentStatus, const Color(0xFF057A55), const Color(0xFFDEF7EC), () {
                          setDialogState(() {
                            currentStatus = 'P';
                            if (inTimeCtrl.text == '00:00') inTimeCtrl.text = '09:00';
                            if (outTimeCtrl.text == '00:00') outTimeCtrl.text = '18:00';
                            autoComputeTimes();
                          });
                        }),
                        const SizedBox(width: 8),
                        _buildStatusChoiceChip('Absent (A)', 'A', currentStatus, const Color(0xFFE02424), const Color(0xFFFDE8E8), () {
                          setDialogState(() {
                            currentStatus = 'A';
                            inTimeCtrl.text = '00:00';
                            outTimeCtrl.text = '00:00';
                            workDurCtrl.text = '00:00';
                            overtimeCtrl.text = '00:00';
                          });
                        }),
                        const SizedBox(width: 8),
                        _buildStatusChoiceChip('Weekly Off (WO)', 'WO', currentStatus, const Color(0xFFC2410C), const Color(0xFFFFEDD5), () {
                          setDialogState(() {
                            currentStatus = 'WO';
                            inTimeCtrl.text = '00:00';
                            outTimeCtrl.text = '00:00';
                            workDurCtrl.text = '00:00';
                            overtimeCtrl.text = '00:00';
                          });
                        }),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // In Time & Out Time Row
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            label: 'In Time (HH:mm)',
                            controller: inTimeCtrl,
                            keyboardType: TextInputType.datetime,
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.access_time_rounded, size: 18),
                              tooltip: 'Pick In Time',
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: dialogCtx,
                                  initialTime: _parseTimeOfDay(inTimeCtrl.text),
                                );
                                if (picked != null) {
                                  inTimeCtrl.text = _formatTimeOfDay(picked);
                                  autoComputeTimes();
                                  setDialogState(() {});
                                }
                              },
                            ),
                            onChanged: (_) {
                              autoComputeTimes();
                              setDialogState(() {});
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTextField(
                            label: 'Out Time (HH:mm)',
                            controller: outTimeCtrl,
                            keyboardType: TextInputType.datetime,
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.access_time_rounded, size: 18),
                              tooltip: 'Pick Out Time',
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: dialogCtx,
                                  initialTime: _parseTimeOfDay(outTimeCtrl.text),
                                );
                                if (picked != null) {
                                  outTimeCtrl.text = _formatTimeOfDay(picked);
                                  autoComputeTimes();
                                  setDialogState(() {});
                                }
                              },
                            ),
                            onChanged: (_) {
                              autoComputeTimes();
                              setDialogState(() {});
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Work Duration & Overtime Row
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            label: 'Work Duration (HH:mm)',
                            controller: workDurCtrl,
                            keyboardType: TextInputType.datetime,
                            onChanged: (_) => setDialogState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTextField(
                            label: 'Overtime (HH:mm)',
                            controller: overtimeCtrl,
                            keyboardType: TextInputType.datetime,
                            onChanged: (_) => setDialogState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Action Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () {
                            final newStatus = currentStatus;
                            final newIn = inTimeCtrl.text.trim();
                            final newOut = outTimeCtrl.text.trim();
                            final newWork = workDurCtrl.text.trim();
                            final newOt = overtimeCtrl.text.trim();

                            // 1. Update or create in _parsedRecords
                            Map<String, dynamic>? rec = initialRec;
                            if (rec == null) {
                              for (final r in _parsedRecords) {
                                final c = (r['employeeCode'] ?? '').toString().toLowerCase();
                                final d = (r['attendanceDate'] ?? '').toString();
                                if (c == p.employeeCode.toLowerCase() && d == dateStr) {
                                  rec = r;
                                  break;
                                }
                              }
                            }

                            if (rec != null) {
                              rec['status'] = newStatus;
                              rec['actualInTime'] = newIn;
                              rec['actualOutTime'] = newOut;
                              rec['workDuration'] = newWork;
                              rec['overtime'] = newOt;
                              rec['punchRecords'] = '$newIn:in(manual),$newOut:out(manual)';
                            } else {
                              final createdRec = <String, dynamic>{
                                'attendanceDate': dateStr,
                                'employeeCode': p.employeeCode,
                                'employeeName': p.employeeName,
                                'status': newStatus,
                                'actualInTime': newIn,
                                'actualOutTime': newOut,
                                'workDuration': newWork,
                                'overtime': newOt,
                                'punchRecords': '$newIn:in(manual),$newOut:out(manual)',
                              };
                              _parsedRecords.add(createdRec);
                            }

                            // 2. Auto-recalculate employee monthly payroll totals
                            final empRecs = _parsedRecords.where((r) {
                              final c = (r['employeeCode'] ?? '').toString().toLowerCase();
                              final n = (r['employeeName'] ?? '').toString().toLowerCase();
                              return (c.isNotEmpty && c == p.employeeCode.toLowerCase()) ||
                                  (n.isNotEmpty && n == p.employeeName.toLowerCase());
                            }).toList();

                            final pCount = empRecs.where((r) => (r['status'] ?? '').toString().toUpperCase() == 'P').length;
                            final aCount = empRecs.where((r) => (r['status'] ?? '').toString().toUpperCase() == 'A').length;

                            double otTotalMinutes = 0;
                            for (final r in empRecs) {
                              final otStr = (r['overtime'] ?? '00:00').toString();
                              final parts = otStr.split(':');
                              if (parts.length >= 2) {
                                otTotalMinutes += (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
                              }
                            }
                            final totalOtHours = otTotalMinutes / 60.0;
                            final otSal = totalOtHours * p.salaryPerHour;
                            final earnedSal = p.salaryPerDay * pCount;
                            final netTotal = earnedSal + otSal - p.debit - p.advance + p.monthAdjustment;

                            final pIdx = _parsedPayrolls.indexWhere((x) => x.employeeCode.toLowerCase() == p.employeeCode.toLowerCase());
                            if (pIdx != -1) {
                              _parsedPayrolls[pIdx] = p.copyWith(
                                presentDays: pCount,
                                absentDays: aCount,
                                totalOtHours: totalOtHours,
                                otSalary: otSal,
                                earnedSalary: earnedSal,
                                netTotalSalary: netTotal,
                              );
                            }

                            setState(() {});
                            onPunchSaved?.call();
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF057A55),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Save Punch Time', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatusChoiceChip(
    String label,
    String statusVal,
    String currentVal,
    Color activeFg,
    Color activeBg,
    VoidCallback onTap,
  ) {
    final isSelected = currentVal == statusVal;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? activeBg : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? activeFg : const Color(0xFFCBD5E1),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? activeFg : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  TimeOfDay _parseTimeOfDay(String timeStr) {
    final parts = timeStr.trim().split(':');
    if (parts.length >= 2) {
      final h = int.tryParse(parts[0]) ?? 9;
      final m = int.tryParse(parts[1]) ?? 0;
      return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
    }
    return const TimeOfDay(hour: 9, minute: 0);
  }

  String _formatTimeOfDay(TimeOfDay tod) {
    return '${tod.hour.toString().padLeft(2, '0')}:${tod.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildMiniBadge(String label, String value, Color textCol, Color bgCol) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bgCol,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: textCol.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ', style: TextStyle(fontSize: 11, color: textCol, fontWeight: FontWeight.w600)),
          Text(value, style: TextStyle(fontSize: 12, color: textCol, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildPayrollPreviewTable(List<EmployeePayrollModel> payrolls) {
    if (payrolls.isEmpty) {
      return const Center(child: Text('No employees match your search query.'));
    }

    // 1. Collect all dates from _detectedDates, or fallback to _parsedRecords
    final List<String> dates = _detectedDates.isNotEmpty
        ? List<String>.from(_detectedDates)
        : (_parsedRecords
            .map((r) => (r['attendanceDate'] ?? '').toString().trim())
            .where((d) => d.isNotEmpty)
            .toSet()
            .toList()
          ..sort());

    // 2. Pre-index punches for O(1) instant cell lookup
    final punchMap = <String, Map<String, dynamic>>{};
    for (final r in _parsedRecords) {
      final code = (r['employeeCode'] ?? '').toString().trim().toLowerCase();
      final name = (r['employeeName'] ?? '').toString().trim().toLowerCase();
      final date = (r['attendanceDate'] ?? '').toString().trim();
      if (date.isEmpty) continue;
      if (code.isNotEmpty) punchMap['${code}_$date'] = r;
      if (name.isNotEmpty) punchMap['${name}_$date'] = r;
    }

    Map<String, dynamic>? getRecord(EmployeePayrollModel p, String d) {
      final code = p.employeeCode.trim().toLowerCase();
      final name = p.employeeName.trim().toLowerCase();
      final excelName = p.excelEmployeeName.trim().toLowerCase();
      return punchMap['${code}_$d'] ??
          punchMap['${name}_$d'] ??
          (excelName.isNotEmpty ? punchMap['${excelName}_$d'] : null);
    }

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 48,
          dataRowMinHeight: 52,
          dataRowMaxHeight: 58,
          columnSpacing: 10,
          horizontalMargin: 14,
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
          columns: [
            const DataColumn(label: Text('Code', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Text('Employee Name', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Center(child: Text('Detail', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF1D4ED8))))),
            // Dynamic Date Columns (01, 02, ... 30/31)
            for (final d in dates) _buildDateHeader(d),
            const DataColumn(label: Text('Absent', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFFE02424)))),
            const DataColumn(label: Text('Present', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF057A55)))),
            const DataColumn(label: Text('Bas. Sal.', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Text('Sal/Day', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Text('Sal/Hr', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Text('Debit', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Text('Advance', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Text('29-30/31', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Text('Salary', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Text('O.T Salary', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            const DataColumn(label: Text('Net Total', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF057A55)))),
            const DataColumn(label: Text('Edit', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
          ],
          rows: payrolls.asMap().entries.map((entry) {
            final idx = entry.key;
            final p = entry.value;

            return DataRow(
              cells: [
                // Code
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: pri.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: pri.withValues(alpha: 0.25)),
                    ),
                    child: Text(p.employeeCode, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: pri)),
                  ),
                ),
                // Name
                DataCell(
                  InkWell(
                    onTap: () => _openEmployeeDailyPunchesDialog(p),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(p.employeeName, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                        if (p.excelEmployeeName.isNotEmpty && p.excelEmployeeName.trim().toLowerCase() != p.employeeName.trim().toLowerCase())
                          Text(
                            'Excel: ${p.excelEmployeeName}',
                            style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B), fontStyle: FontStyle.italic),
                          ),
                      ],
                    ),
                  ),
                ),
                // Detail Icon Button
                DataCell(
                  Center(
                    child: Tooltip(
                      message: 'View ${p.employeeName} Daily Punches',
                      child: InkWell(
                        onTap: () => _openEmployeeDailyPunchesDialog(p),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          width: 32,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: const Icon(Icons.visibility_rounded, size: 16, color: Color(0xFF1D4ED8)),
                        ),
                      ),
                    ),
                  ),
                ),
                // Dynamic Attendance Days (01, 02, ... 30/31)
                for (final d in dates)
                  DataCell(_buildDayStatusCell(
                    getRecord(p, d),
                    d,
                    onTap: () => _openEditDailyPunchDialog(p, d, getRecord(p, d)),
                  )),

                // Absent
                DataCell(
                  Center(
                    child: Text('${p.absentDays}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFE02424))),
                  ),
                ),
                // Present
                DataCell(
                  Center(
                    child: Text('${p.presentDays}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF057A55))),
                  ),
                ),
                // Basic Sal
                DataCell(Text('₹${p.basicSalary.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w700))),
                // Sal/Day
                DataCell(Text('₹${p.salaryPerDay.toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFF475569)))),
                // Sal/Hr
                DataCell(Text('₹${p.salaryPerHour.toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFF475569)))),
                // Debit
                DataCell(Text(p.debit > 0 ? '₹${p.debit.toStringAsFixed(0)}' : '—', style: const TextStyle(color: Color(0xFFDC2626)))),
                // Advance
                DataCell(Text(p.advance > 0 ? '₹${p.advance.toStringAsFixed(0)}' : '—', style: const TextStyle(color: Color(0xFFDC2626)))),
                // 29-30/31
                DataCell(Text(p.monthAdjustment != 0 ? '₹${p.monthAdjustment.toStringAsFixed(0)}' : '—')),
                // Salary
                DataCell(Text('₹${p.earnedSalary.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w700))),
                // OT Salary
                DataCell(Text(p.otSalary > 0 ? '₹${p.otSalary.toStringAsFixed(2)}' : '—', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFB45309)))),
                // Net Total
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDEF7EC),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFBCF0DA)),
                    ),
                    child: Text('₹${p.netTotalSalary.toStringAsFixed(2)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF057A55))),
                  ),
                ),
                // Edit Button
                DataCell(
                  IconButton(
                    icon: Icon(Icons.edit_rounded, size: 18, color: pri),
                    tooltip: 'Edit ${p.employeeName}',
                    onPressed: () => _openEditPayrollDialog(idx),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  DataColumn _buildDateHeader(String isoDate) {
    final dt = DateTime.tryParse(isoDate);
    final dayNum = dt != null ? dt.day.toString().padLeft(2, '0') : isoDate.split('-').last;
    final isSunday = dt != null && dt.weekday == DateTime.sunday;
    const weekdays = ['', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
    final weekdayStr = dt != null && dt.weekday >= 1 && dt.weekday <= 7 ? weekdays[dt.weekday] : '';

    return DataColumn(
      label: Center(
        child: Container(
          padding: isSunday ? const EdgeInsets.symmetric(horizontal: 5, vertical: 2) : EdgeInsets.zero,
          decoration: isSunday
              ? BoxDecoration(
                  color: const Color(0xFFFEF08A),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0xFFFACC15), width: 1),
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                dayNum,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: isSunday ? const Color(0xFF854D0E) : const Color(0xFF1E293B),
                ),
              ),
              if (weekdayStr.isNotEmpty)
                Text(
                  weekdayStr,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 9.5,
                    color: isSunday ? const Color(0xFFB45309) : const Color(0xFF94A3B8),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDayStatusCell(Map<String, dynamic>? rec, String isoDate, {VoidCallback? onTap}) {
    final dt = DateTime.tryParse(isoDate);
    final isSunday = dt != null && dt.weekday == DateTime.sunday;
    final dayNum = dt != null ? dt.day.toString().padLeft(2, '0') : isoDate.split('-').last;

    if (rec == null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          color: isSunday ? const Color(0xFFFEFCE8) : Colors.transparent,
          alignment: Alignment.center,
          child: Text(
            '—',
            style: TextStyle(
              color: isSunday ? const Color(0xFFCA8A04) : const Color(0xFFCBD5E1),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    final rawStatus = (rec['status'] ?? 'A').toString().toUpperCase();
    final inTime = (rec['actualInTime'] ?? rec['inTime'] ?? '').toString();
    final outTime = (rec['actualOutTime'] ?? rec['outTime'] ?? '').toString();
    final workDur = (rec['workDuration'] ?? '').toString();
    final ot = (rec['overtime'] ?? '').toString();

    final hasPunches = (inTime.isNotEmpty && inTime != '00:00' && inTime != '—') ||
                       (workDur.isNotEmpty && workDur != '00:00' && workDur != '—');

    final String status = (rawStatus == 'P' || hasPunches)
        ? 'P'
        : (rawStatus == 'WO' || rawStatus == 'OFF' ? 'WO' : (rawStatus == 'A' ? 'A' : (rawStatus.length <= 2 ? rawStatus : 'P')));

    Color bg;
    Color fg;
    Color borderC;

    if (isSunday) {
      if (status == 'P') {
        bg = const Color(0xFFFEF08A);
        fg = const Color(0xFF713F12);
        borderC = const Color(0xFFEAB308);
      } else if (status == 'WO' || status == 'OFF') {
        bg = const Color(0xFFFFEDD5);
        fg = const Color(0xFFC2410C);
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
        bg = const Color(0xFFFFEDD5);
        fg = const Color(0xFFC2410C);
        borderC = const Color(0xFFFDBA74);
      } else {
        bg = const Color(0xFFFFFBEB);
        fg = const Color(0xFFB45309);
        borderC = const Color(0xFFFDE68A);
      }
    }

    final tooltipMsg = 'Day $dayNum | Status: $status\n'
        'In: ${inTime.isNotEmpty ? inTime : "—"} | Out: ${outTime.isNotEmpty ? outTime : "—"}\n'
        'Work: ${workDur.isNotEmpty ? workDur : "—"}${ot.isNotEmpty && ot != "00:00" ? " | OT: $ot" : ""}\n'
        '💡 Click to edit punch time';

    return Center(
      child: Tooltip(
        message: tooltipMsg,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: 32,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: borderC, width: 1.1),
            ),
            child: Text(
              status,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDailyRecordsPreviewTable() {
    final filteredRecords = _parsedRecords.where((r) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      final code = (r['employeeCode'] ?? '').toString().toLowerCase();
      final name = (r['employeeName'] ?? '').toString().toLowerCase();
      final date = (r['attendanceDate'] ?? '').toString().toLowerCase();
      return code.contains(q) || name.contains(q) || date.contains(q);
    }).toList();

    if (filteredRecords.isEmpty) {
      return const Center(child: Text('No attendance records match your search query.'));
    }

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 46,
          dataRowMinHeight: 48,
          dataRowMaxHeight: 52,
          columnSpacing: 14,
          horizontalMargin: 16,
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
          columns: const [
            DataColumn(label: Text('Date', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            DataColumn(label: Text('Code', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            DataColumn(label: Text('Employee Name', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            DataColumn(label: Text('In Time', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            DataColumn(label: Text('Out Time', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            DataColumn(label: Text('Work Dur.', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
            DataColumn(label: Text('Overtime', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
          ],
          rows: filteredRecords.take(150).map((r) {
            final st = (r['status'] ?? 'A').toString().toUpperCase();
            final isP = st == 'P';
            final isWO = st == 'WO' || st == 'OFF';

            return DataRow(
              cells: [
                DataCell(Text(r['attendanceDate'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: pri.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(r['employeeCode'] ?? '', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: pri)),
                  ),
                ),
                DataCell(Text(r['employeeName'] ?? '', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
                DataCell(
                  Container(
                    width: 34,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isP ? const Color(0xFFDEF7EC) : (isWO ? const Color(0xFFFFEDD5) : const Color(0xFFFDE8E8)),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isP ? const Color(0xFFBCF0DA) : (isWO ? const Color(0xFFFDBA74) : const Color(0xFFFBD5D5)),
                      ),
                    ),
                    child: Text(
                      st,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: isP ? const Color(0xFF057A55) : (isWO ? const Color(0xFFC2410C) : const Color(0xFFE02424)),
                      ),
                    ),
                  ),
                ),
                DataCell(Text(r['actualInTime'] ?? '—', style: const TextStyle(fontSize: 12.5))),
                DataCell(Text(r['actualOutTime'] ?? '—', style: const TextStyle(fontSize: 12.5))),
                DataCell(Text(r['workDuration'] ?? '—', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                DataCell(Text(r['overtime'] ?? '—', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: (r['overtime'] != null && r['overtime'] != '00:00') ? const Color(0xFFB45309) : const Color(0xFF64748B)))),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
