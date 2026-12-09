import 'package:flutter/material.dart';
import 'package:techno_cart/models/machine_history_model.dart';
import 'package:techno_cart/models/machine_model.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/services/machine_service.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';

class MachineHistoryView extends StatefulWidget {
  const MachineHistoryView({super.key});

  @override
  State<MachineHistoryView> createState() => _MachineHistoryViewState();
}

class _MachineHistoryViewState extends State<MachineHistoryView> {
  List<MachineHistoryModel> _history = [];
  List<MachineHistoryModel> _filteredHistory = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();

  // Tab: 0 = Order & Operator Assignments (Default), 1 = All Machine Logs, 2 = Maintenance
  int _selectedTab = 0;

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

    // Fetch real machine history logs + machines + orders in parallel
    final results = await Future.wait([
      MachineService.getMachineHistory(),
      MachineService.getMachines(),
      OrderService.getOrders(),
    ]);

    final history = results[0] as List<MachineHistoryModel>;
    final machines = results[1] as List<MachineModel>;
    final orders = results[2] as List<OrderModel>;

    // Build machine code → name lookup
    final machineNameMap = <String, String>{};
    for (final m in machines) {
      machineNameMap[m.code] = m.name;
      machineNameMap[m.name] = m.name;
    }

    // Generate synthetic assignment records from production orders
    final syntheticRecords = <MachineHistoryModel>[];
    for (final order in orders) {
      // Per-item level assignments
      for (final item in order.items) {
        final machine = (item.assignedMachine != null &&
                item.assignedMachine!.isNotEmpty &&
                item.assignedMachine != 'N/A')
            ? item.assignedMachine!
            : ((order.assignedMachine != null &&
                    order.assignedMachine!.isNotEmpty &&
                    order.assignedMachine != 'N/A')
                ? order.assignedMachine!
                : '');
        if (machine.isEmpty) continue;

        final operator = (item.assignedOperator != null &&
                item.assignedOperator!.isNotEmpty &&
                item.assignedOperator != 'N/A')
            ? item.assignedOperator!
            : (order.assignedOperator ?? '');

        syntheticRecords.add(MachineHistoryModel(
          id: 'plan_${order.orderId}_${item.name.hashCode}',
          machineId: machine,
          machineCode: machine,
          machineName: machineNameMap[machine] ?? '',
          action: 'Assigned to Order',
          operatorId: operator,
          orderId: order.orderId,
          notes:
              'Item: ${item.name} | Customer: ${order.customerName}',
          createdAt: order.orderDate,
        ));
      }

      // Order-level fallback (when no items have individual assignments)
      final hasItemAssignment =
          order.items.any((i) => i.assignedMachine?.isNotEmpty == true);
      if (!hasItemAssignment &&
          order.assignedMachine != null &&
          order.assignedMachine!.isNotEmpty &&
          order.assignedMachine != 'N/A') {
        syntheticRecords.add(MachineHistoryModel(
          id: 'plan_${order.orderId}',
          machineId: order.assignedMachine!,
          machineCode: order.assignedMachine!,
          machineName: machineNameMap[order.assignedMachine!] ?? '',
          action: 'Assigned to Order',
          operatorId: order.assignedOperator ?? '—',
          orderId: order.orderId,
          notes: 'Customer: ${order.customerName}',
          createdAt: order.orderDate,
        ));
      }
    }

    // Merge: avoid duplicating any real records
    final existingIds = history.map((h) => h.id).toSet();
    final merged = [
      ...history,
      ...syntheticRecords.where((r) => !existingIds.contains(r.id)),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (mounted) {
      setState(() {
        _history = merged;
        _loading = false;
        _applyFilters();
      });
    }
  }

  bool _isOrderAssignment(MachineHistoryModel h) {
    final orderId = h.orderId.trim();
    final hasValidOrder = orderId.isNotEmpty && orderId != '—' && orderId != '-';
    final actLower = h.action.toLowerCase();
    final notesLower = h.notes.toLowerCase();
    final isAssignAction = actLower.contains('assign') ||
        actLower.contains('order') ||
        actLower.contains('production') ||
        actLower.contains('job');
    final isAssignNotes = notesLower.contains('assigned') ||
        notesLower.contains('production for') ||
        notesLower.contains('order');

    return hasValidOrder || isAssignAction || isAssignNotes;
  }

  bool _isMaintenance(MachineHistoryModel h) {
    final actLower = h.action.toLowerCase();
    final notesLower = h.notes.toLowerCase();
    return actLower.contains('maint') ||
        actLower.contains('breakdown') ||
        actLower.contains('repair') ||
        notesLower.contains('maintenance') ||
        notesLower.contains('breakdown') ||
        notesLower.contains('repair');
  }

  void _applyFilters() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredHistory = _history.where((item) {
        if (item.action.toLowerCase().contains('register')) return false;

        // Tab Filter
        if (_selectedTab == 0) {
          // Only show Operator and Order assignments
          if (!_isOrderAssignment(item)) return false;
        } else if (_selectedTab == 1) {
          // Maintenance logs only
          if (!_isMaintenance(item)) return false;
        }

        // Search Query Filter
        final matchesQuery = query.isEmpty ||
            item.machineCode.toLowerCase().contains(query) ||
            item.machineName.toLowerCase().contains(query) ||
            item.action.toLowerCase().contains(query) ||
            item.operatorId.toLowerCase().contains(query) ||
            item.orderId.toLowerCase().contains(query) ||
            item.notes.toLowerCase().contains(query);

        return matchesQuery;
      }).toList();
    });
  }

  Widget _buildTabButton({
    required int index,
    required String label,
    required int count,
    required IconData icon,
  }) {
    final isSelected = _selectedTab == index;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedTab = index;
          _applyFilters();
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? pri : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: pri.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : secText,
            ),
            const SizedBox(width: 8),
            TextWidget(
              text: label,
              fontsize: 12,
              fontWeight: isSelected ? bold : medium,
              color: isSelected ? Colors.white : secText,
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.2)
                    : pri.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextWidget(
                text: '$count',
                fontsize: 10,
                fontWeight: bold,
                color: isSelected ? Colors.white : pri,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionBadge(String action) {
    final actLower = action.toLowerCase();
    Color badgeColor = Colors.grey;
    IconData icon = Icons.info_outline_rounded;

    if (actLower.contains('assign') || actLower.contains('order') || actLower.contains('production')) {
      badgeColor = pri;
      icon = Icons.assignment_turned_in_rounded;
    } else if (actLower.contains('avail') || actLower.contains('active')) {
      badgeColor = success;
      icon = Icons.check_circle_outline_rounded;
    } else if (actLower.contains('in use') || actLower.contains('running')) {
      badgeColor = accentBlue;
      icon = Icons.precision_manufacturing_rounded;
    } else if (actLower.contains('maint') || actLower.contains('breakdown') || actLower.contains('repair')) {
      badgeColor = accentAmber;
      icon = Icons.build_circle_outlined;
    } else if (actLower.contains('scrap') || actLower.contains('inactive')) {
      badgeColor = accentRed;
      icon = Icons.delete_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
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
    final orderAssignmentsCount = _history.where((h) => !h.action.toLowerCase().contains('register') && _isOrderAssignment(h)).length;
    final maintenanceCount = _history.where((h) => !h.action.toLowerCase().contains('register') && _isMaintenance(h)).length;

    return AppShell(
      pageTitle: 'Machine History',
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
                      text: 'Machine Order & Operator History',
                      fontsize: titleLarge,
                      fontWeight: bold,
                      color: priText,
                    ),
                    const SizedBox(height: 4),
                    TextWidget(
                      text: 'Track which operators were assigned to machines for specific production customer orders.',
                      fontsize: bodySmall,
                      color: secText,
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: pri,
                    side: BorderSide(color: pri.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Refresh Logs', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: _loadHistory,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Tab Switcher
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: lightBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTabButton(
                    index: 0,
                    label: 'Order & Operator Assignments',
                    count: orderAssignmentsCount,
                    icon: Icons.assignment_ind_rounded,
                  ),
                  const SizedBox(width: 4),
                  _buildTabButton(
                    index: 1,
                    label: 'Maintenance Logs',
                    count: maintenanceCount,
                    icon: Icons.build_circle_outlined,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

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
                  hintText: 'Search by Operator, Order ID, Machine Code, Name, Remarks...',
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
                                    Icon(
                                      _selectedTab == 0
                                          ? Icons.assignment_ind_outlined
                                          : Icons.history_toggle_off_rounded,
                                      size: 48,
                                      color: hintColor,
                                    ),
                                    const SizedBox(height: 12),
                                    TextWidget(
                                      text: _selectedTab == 0
                                          ? 'No Order & Operator assignment records found.'
                                          : 'No machine history records found.',
                                      fontsize: bodyMedium,
                                      fontWeight: bold,
                                      color: secText,
                                    ),
                                    const SizedBox(height: 4),
                                    TextWidget(
                                      text: _selectedTab == 0
                                          ? 'When operators are allocated machines for customer orders in Production Planning, records will appear here.'
                                          : 'Machine activity, status changes, and maintenance logs will appear here.',
                                      fontsize: 12,
                                      color: hintColor,
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Table(
                              border: TableBorder(
                                horizontalInside: BorderSide(color: borderColor.withValues(alpha: 0.6), width: 0.5),
                              ),
                              columnWidths: const {
                                0: FlexColumnWidth(1.6),
                                1: FlexColumnWidth(1.4),
                                2: FlexColumnWidth(1.5),
                                3: FlexColumnWidth(1.5),
                                4: FlexColumnWidth(1.5),
                                5: FlexColumnWidth(1.6),
                                6: FlexColumnWidth(2.6),
                              },
                              children: [
                                // Table Header
                                TableRow(
                                  decoration: BoxDecoration(
                                    color: lightBg,
                                  ),
                                  children: [
                                    _tableHeaderCell('Date & Time', icon: Icons.access_time_rounded),
                                    _tableHeaderCell('Machine Code', icon: Icons.qr_code_rounded),
                                    _tableHeaderCell('Machine Name', icon: Icons.precision_manufacturing_rounded),
                                    _tableHeaderCell('Operator Assigned', icon: Icons.person_rounded),
                                    _tableHeaderCell('Order ID', icon: Icons.receipt_long_rounded),
                                    _tableHeaderCell('Status / Action', icon: Icons.swap_horiz_rounded),
                                    _tableHeaderCell('Notes / Remarks', icon: Icons.notes_rounded),
                                  ],
                                ),
                                // Table Body Rows
                                ..._filteredHistory.asMap().entries.map((entry) {
                                  final idx = entry.key;
                                  final h = entry.value;
                                  final rowBg = idx % 2 == 1 ? lightBg.withValues(alpha: 0.3) : Colors.white;
                                  final hasOrder = h.orderId.trim().isNotEmpty && h.orderId.trim() != '—' && h.orderId.trim() != '-';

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
                                      // Machine Code Badge
                                      _tableBodyCell(
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: pri.withValues(alpha: 0.08),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: pri.withValues(alpha: 0.2)),
                                            ),
                                            child: TextWidget(
                                              text: h.machineCode,
                                              fontsize: 11,
                                              fontWeight: bold,
                                              color: pri,
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Machine Name
                                      _tableBodyCell(
                                        TextWidget(
                                          text: h.machineName.isNotEmpty ? h.machineName : '—',
                                          fontsize: 12,
                                          fontWeight: semiBold,
                                          color: priText,
                                        ),
                                      ),
                                      // Operator Assigned (Badge / Avatar)
                                      _tableBodyCell(
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(4),
                                              decoration: BoxDecoration(
                                                color: h.operatorId.isNotEmpty && h.operatorId != 'Admin'
                                                    ? const Color(0xFF0A2F59).withValues(alpha: 0.1)
                                                    : Colors.grey.withValues(alpha: 0.1),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.person_rounded,
                                                size: 13,
                                                color: h.operatorId.isNotEmpty && h.operatorId != 'Admin'
                                                    ? const Color(0xFF0A2F59)
                                                    : secText,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: TextWidget(
                                                text: h.operatorId.isNotEmpty ? h.operatorId : '—',
                                                fontsize: 12,
                                                fontWeight: h.operatorId.isNotEmpty && h.operatorId != 'Admin' ? bold : semiBold,
                                                color: h.operatorId.isNotEmpty && h.operatorId != 'Admin' ? const Color(0xFF0A2F59) : secText,
                                                oflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      // Order ID Badge
                                      _tableBodyCell(
                                        hasOrder
                                            ? Align(
                                                alignment: Alignment.centerLeft,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: pri.withValues(alpha: 0.08),
                                                    borderRadius: BorderRadius.circular(6),
                                                    border: Border.all(color: pri.withValues(alpha: 0.3)),
                                                  ),
                                                  child: TextWidget(
                                                    text: h.orderId,
                                                    fontsize: 11,
                                                    fontWeight: bold,
                                                    color: pri,
                                                  ),
                                                ),
                                              )
                                            : TextWidget(
                                                text: '—',
                                                fontsize: 12,
                                                color: hintColor,
                                              ),
                                      ),
                                      // Action Badge
                                      _tableBodyCell(
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: _buildActionBadge(h.action),
                                        ),
                                      ),
                                      // Notes / Remarks
                                      _tableBodyCell(
                                        TextWidget(
                                          text: h.notes.isNotEmpty ? h.notes : '—',
                                          fontsize: 12,
                                          color: hasOrder ? priText : secText,
                                          fontWeight: hasOrder ? semiBold : normal,
                                        ),
                                      ),
                                    ],
                                  );
                                }),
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
            Icon(icon, size: 14, color: priText.withValues(alpha: 0.7)),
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
