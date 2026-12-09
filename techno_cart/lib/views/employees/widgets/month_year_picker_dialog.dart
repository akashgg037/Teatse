import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';

class MonthYearPickerDialog extends StatefulWidget {
  final DateTime initialDate;

  const MonthYearPickerDialog({
    super.key,
    required this.initialDate,
  });

  static Future<DateTime?> show({
    required BuildContext context,
    required DateTime initialDate,
  }) {
    return showDialog<DateTime>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => MonthYearPickerDialog(initialDate: initialDate),
    );
  }

  @override
  State<MonthYearPickerDialog> createState() => _MonthYearPickerDialogState();
}

class _MonthYearPickerDialogState extends State<MonthYearPickerDialog> {
  late int _selectedYear;
  late int _selectedMonth;

  static const List<Map<String, dynamic>> _months = [
    {'num': 1, 'name': 'January', 'short': 'Jan'},
    {'num': 2, 'name': 'February', 'short': 'Feb'},
    {'num': 3, 'name': 'March', 'short': 'Mar'},
    {'num': 4, 'name': 'April', 'short': 'Apr'},
    {'num': 5, 'name': 'May', 'short': 'May'},
    {'num': 6, 'name': 'June', 'short': 'Jun'},
    {'num': 7, 'name': 'July', 'short': 'Jul'},
    {'num': 8, 'name': 'August', 'short': 'Aug'},
    {'num': 9, 'name': 'September', 'short': 'Sep'},
    {'num': 10, 'name': 'October', 'short': 'Oct'},
    {'num': 11, 'name': 'November', 'short': 'Nov'},
    {'num': 12, 'name': 'December', 'short': 'Dec'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedYear = widget.initialDate.year;
    _selectedMonth = widget.initialDate.month;
  }

  void _selectAndApply(int month) {
    Navigator.of(context).pop(DateTime(_selectedYear, month, 1));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 8,
      backgroundColor: priBg,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: pri.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.calendar_month_rounded, color: pri, size: 20),
                      ),
                      const SizedBox(width: 10),
                      TextWidget(
                        text: 'Select Month & Year',
                        fontsize: bodyLarge,
                        fontWeight: bold,
                        color: priText,
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Year Selector (< 2026 >)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: lightBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded, size: 24),
                      onPressed: () => setState(() => _selectedYear--),
                      tooltip: 'Previous Year',
                    ),
                    PopupMenuButton<int>(
                      tooltip: 'Select Year',
                      initialValue: _selectedYear,
                      onSelected: (y) => setState(() => _selectedYear = y),
                      itemBuilder: (context) {
                        return List.generate(16, (i) => 2020 + i).map((y) {
                          return PopupMenuItem<int>(
                            value: y,
                            child: Row(
                              children: [
                                Text(
                                  '$y',
                                  style: TextStyle(
                                    fontWeight: y == _selectedYear ? FontWeight.bold : FontWeight.w600,
                                    color: y == _selectedYear ? pri : priText,
                                    fontSize: 14,
                                  ),
                                ),
                                if (y == now.year) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: pri.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'Current',
                                      style: TextStyle(fontSize: 9, color: pri, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }).toList();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: pri.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: pri.withOpacity(0.2)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextWidget(
                              text: '$_selectedYear',
                              fontsize: bodylittleLarge,
                              fontWeight: bold,
                              color: priText,
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.arrow_drop_down_rounded, size: 20, color: pri),
                            if (_selectedYear == now.year) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: pri.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Current Year',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: pri),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded, size: 24),
                      onPressed: () => setState(() => _selectedYear++),
                      tooltip: 'Next Year',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Month Grid (4 rows x 3 columns)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 2.2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: _months.length,
                itemBuilder: (context, index) {
                  final m = _months[index];
                  final int mNum = m['num'];
                  final String mName = m['name'];
                  final bool isSelected = _selectedYear == widget.initialDate.year && _selectedMonth == mNum;
                  final bool isCurrentMonth = now.year == _selectedYear && now.month == mNum;

                  return InkWell(
                    onTap: () => _selectAndApply(mNum),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected ? pri : (isCurrentMonth ? pri.withOpacity(0.08) : lightBg),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? pri : (isCurrentMonth ? pri : borderColor),
                          width: isSelected || isCurrentMonth ? 1.5 : 1,
                        ),
                        boxShadow: isSelected
                            ? [BoxShadow(color: pri.withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2))]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            mName,
                            style: TextStyle(
                              fontSize: bodySmall,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                              color: isSelected ? Colors.white : (isCurrentMonth ? pri : priText),
                            ),
                          ),
                          if (isSelected) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.check_rounded, color: Colors.white, size: 14),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),

              // Bottom Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // This Month shortcut
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop(DateTime(now.year, now.month, 1));
                    },
                    icon: Icon(Icons.today_rounded, size: 16, color: pri),
                    label: Text(
                      'Current Month (${_months[now.month - 1]['short']} ${now.year})',
                      style: TextStyle(color: pri, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      side: BorderSide(color: borderColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
