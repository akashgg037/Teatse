import 'package:flutter/material.dart';
import 'package:techno_cart/models/tool_history_model.dart';
import 'package:techno_cart/services/tool_master_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';

class ToolHistoryView extends StatefulWidget {
  const ToolHistoryView({super.key});

  @override
  State<ToolHistoryView> createState() => _ToolHistoryViewState();
}

class _ToolHistoryViewState extends State<ToolHistoryView> {
  List<ToolHistoryModel> _history = [];
  List<ToolHistoryModel> _filteredHistory = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();

  String _formatDate(DateTime dt) {
    final localDt = dt.isUtc ? dt.toLocal() : dt;
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final monthStr = months[localDt.month - 1];
    final dayStr = localDt.day.toString().padLeft(2, '0');
    final yearStr = localDt.year;
    final hour = localDt.hour > 12 ? localDt.hour - 12 : (localDt.hour == 0 ? 12 : localDt.hour);
    final period = localDt.hour >= 12 ? 'PM' : 'AM';
    final minuteStr = localDt.minute.toString().padLeft(2, '0');
    return '$dayStr $monthStr $yearStr, ${hour.toString().padLeft(2, '0')}:$minuteStr $period';
  }

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _searchCtrl.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    setState(() => _loading = true);
    final history = await ToolMasterService.getToolHistory();
    if (mounted) {
      setState(() {
        _history = history;
        _loading = false;
        _applyFilters();
      });
    }
  }

  void _applyFilters() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredHistory = _history.where((item) {
        final matchesQuery = query.isEmpty ||
            item.toolCode.toLowerCase().contains(query) ||
            item.action.toLowerCase().contains(query) ||
            item.operatorId.toLowerCase().contains(query) ||
            item.orderId.toLowerCase().contains(query) ||
            item.notes.toLowerCase().contains(query);

        return matchesQuery;
      }).toList();
    });
  }

  Widget _buildActionBadge(String action) {
    final actLower = action.toLowerCase();
    Color badgeColor = Colors.grey;
    IconData icon = Icons.info_outline_rounded;

    if (actLower.contains('return')) {
      badgeColor = success;
      icon = Icons.check_circle_outline_rounded;
    } else if (actLower.contains('issue')) {
      badgeColor = Colors.deepOrange;
      icon = Icons.outbound_outlined;
    } else if (actLower.contains('maint') || actLower.contains('repair')) {
      badgeColor = accentAmber;
      icon = Icons.build_circle_outlined;
    } else if (actLower.contains('scrap')) {
      badgeColor = accentRed;
      icon = Icons.delete_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: badgeColor.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: badgeColor),
          const SizedBox(width: 4),
          Flexible(
            child: TextWidget(
              text: action,
              fontsize: 11,
              fontWeight: bold,
              color: badgeColor,
              oflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Tool History',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 1, // master data section
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Page Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: 'Tool Issue & Return History',
                      fontsize: titleLarge,
                      fontWeight: bold,
                      color: priText,
                    ),
                    const SizedBox(height: 4),
                    TextWidget(
                      text: 'Complete audit log of tool checkouts, returns, maintenance, and scrap activities.',
                      fontsize: bodySmall,
                      color: secText,
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: pri,
                    side: BorderSide(color: pri.withOpacity(0.4)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Refresh Logs', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: _loadHistory,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Clean Search Bar (Full Width)
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: TextField(
                controller: _searchCtrl,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search by Tool Code, Action, Operator, Order ID, Notes...',
                  hintStyle: TextStyle(fontSize: 12, color: hintColor),
                  prefixIcon: Icon(Icons.search_rounded, color: secText, size: 20),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            _applyFilters();
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Main Logs Table
            _loading
                ? const Padding(
                    padding: EdgeInsets.all(60.0),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                      boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 6, offset: Offset(0, 2))],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: _filteredHistory.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(50.0),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.history_toggle_off_rounded, size: 48, color: hintColor),
                                    const SizedBox(height: 12),
                                    TextWidget(
                                      text: 'No history records found.',
                                      fontsize: bodyMedium,
                                      fontWeight: bold,
                                      color: secText,
                                    ),
                                    const SizedBox(height: 4),
                                    TextWidget(
                                      text: 'Tool issue and return actions from Tool Master and QC will appear here.',
                                      fontsize: 12,
                                      color: hintColor,
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Table(
                              border: TableBorder(
                                horizontalInside: BorderSide(color: borderColor.withOpacity(0.6), width: 0.5),
                              ),
                              columnWidths: const {
                                0: FlexColumnWidth(1.6),
                                1: FlexColumnWidth(1.2),
                                2: FlexColumnWidth(1.5),
                                3: FlexColumnWidth(1.4),
                                4: FlexColumnWidth(1.3),
                                5: FlexColumnWidth(3.0),
                              },
                              children: [
                                // Table Header
                                TableRow(
                                  decoration: BoxDecoration(
                                    color: lightBg,
                                  ),
                                  children: [
                                    _tableHeaderCell('Date & Time', icon: Icons.access_time_rounded),
                                    _tableHeaderCell('Tool Code', icon: Icons.qr_code_rounded),
                                    _tableHeaderCell('Action', icon: Icons.swap_horiz_rounded),
                                    _tableHeaderCell('Operator ID', icon: Icons.person_outline_rounded),
                                    _tableHeaderCell('Order ID', icon: Icons.receipt_long_rounded),
                                    _tableHeaderCell('Notes / Remarks', icon: Icons.notes_rounded),
                                  ],
                                ),
                                // Table Body Rows
                                ..._filteredHistory.asMap().entries.map((entry) {
                                  final idx = entry.key;
                                  final h = entry.value;
                                  final rowBg = idx % 2 == 1 ? lightBg.withOpacity(0.3) : Colors.white;

                                  return TableRow(
                                    decoration: BoxDecoration(color: rowBg),
                                    children: [
                                      // Date & Time
                                      _tableBodyCell(
                                        TextWidget(
                                          text: _formatDate(h.createdAt),
                                          fontsize: 12,
                                          color: priText,
                                          fontWeight: semiBold,
                                        ),
                                      ),
                                      // Tool Code Badge
                                      _tableBodyCell(
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: pri.withOpacity(0.08),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: pri.withOpacity(0.2)),
                                            ),
                                            child: TextWidget(
                                              text: h.toolCode,
                                              fontsize: 11,
                                              fontWeight: bold,
                                              color: pri,
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Action Badge
                                      _tableBodyCell(
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: _buildActionBadge(h.action),
                                        ),
                                      ),
                                      // Operator ID
                                      _tableBodyCell(
                                        TextWidget(
                                          text: h.operatorId.isNotEmpty ? h.operatorId : '—',
                                          fontsize: 12,
                                          color: priText,
                                        ),
                                      ),
                                      // Order ID
                                      _tableBodyCell(
                                        TextWidget(
                                          text: h.orderId.isNotEmpty ? h.orderId : '—',
                                          fontsize: 12,
                                          fontWeight: h.orderId.isNotEmpty ? bold : normal,
                                          color: h.orderId.isNotEmpty ? secText : hintColor,
                                        ),
                                      ),
                                      // Notes
                                      _tableBodyCell(
                                        TextWidget(
                                          text: h.notes.isNotEmpty ? h.notes : '—',
                                          fontsize: 12,
                                          color: secText,
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ],
                            ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _tableHeaderCell(String text, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: priText.withOpacity(0.7)),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: TextWidget(
              text: text,
              fontsize: 12,
              fontWeight: bold,
              color: priText,
              oflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableBodyCell(Widget child) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: child,
      ),
    );
  }
}
