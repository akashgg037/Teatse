import 'package:flutter/foundation.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/utils/web_stubs.dart';

class OrderHistoryView extends StatefulWidget {
  const OrderHistoryView({super.key});

  @override
  State<OrderHistoryView> createState() => _OrderHistoryViewState();
}

class _OrderHistoryViewState extends State<OrderHistoryView> {
  List<OrderHistoryModel> _history = [];
  List<OrderHistoryModel> _filteredHistory = [];
  bool _loading = true;
  String _statusFilter = 'all';
  final _searchCtrl = TextEditingController();

  String _getBaseItemName(String name) {
    final idx = name.indexOf(' Lot#');
    if (idx != -1) {
      return name.substring(0, idx);
    }
    return name;
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    return "$day-$month-$year";
  }

  String _formatDateTime(DateTime date) {
    final localDt = date.toLocal();
    final day = localDt.day.toString().padLeft(2, '0');
    final month = localDt.month.toString().padLeft(2, '0');
    final year = localDt.year.toString();
    final hour24 = localDt.hour;
    final hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    final ampm = hour24 >= 12 ? 'PM' : 'AM';
    final minute = localDt.minute.toString().padLeft(2, '0');
    return "$day-$month-$year $hour12:$minute $ampm";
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
    final list = await OrderService.getOrderHistory();
    if (mounted) {
      setState(() {
        _history = list;
        _loading = false;
        _applyFilters();
      });
    }
  }

  void _applyFilters() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredHistory = _history.where((item) {
        final matchesQuery = item.orderId.toLowerCase().contains(query) ||
            item.customerName.toLowerCase().contains(query) ||
            item.items.any((i) => i.name.toLowerCase().contains(query));

        if (!matchesQuery) return false;

        if (_statusFilter == 'all') return true;
        final s = item.status.toLowerCase();
        if (_statusFilter == 'active') {
          return s != 'completed' && s != 'closed' && s != 'cancelled/deleted';
        }
        if (_statusFilter == 'completed') {
          return s == 'completed' || s == 'closed';
        }
        if (_statusFilter == 'cancelled') {
          return s == 'cancelled/deleted' || s == 'cancelled';
        }
        return s == _statusFilter;
      }).toList();
    });
  }

  Widget _buildStatusFilterBadge(String label, String filterKey) {
    final isSelected = _statusFilter == filterKey;
    return GestureDetector(
      onTap: () {
        setState(() {
          _statusFilter = filterKey;
          _applyFilters();
        });
      },
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? pri : priBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? pri : borderColor),
          boxShadow: isSelected
              ? [BoxShadow(color: pri.withOpacity(0.3), blurRadius: 6, offset: const Offset(0, 2))]
              : null,
        ),
        child: TextWidget(
          text: label,
          fontsize: bodySmall,
          fontWeight: isSelected ? bold : semiBold,
          color: isSelected ? Colors.white : secText,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String statusStr) {
    final s = statusStr.toLowerCase();
    Color color = Colors.grey;
    IconData icon = Icons.info_outline;
    String label = statusStr;

    if (s == 'scheduled' || s == 'pending') {
      color = accentAmber;
      icon = Icons.schedule_rounded;
      label = 'Pending';
    } else if (s == 'in production' || s == 'in_production') {
      color = accentBlue;
      icon = Icons.autorenew_rounded;
      label = 'In Production';
    } else if (s == 'pending qc' || s == 'pending_qc') {
      color = Colors.orange;
      icon = Icons.rate_review_rounded;
      label = 'Pending QC';
    } else if (s == 'qc passed' || s == 'qc_passed') {
      color = success;
      icon = Icons.verified_rounded;
      label = 'QC Passed';
    } else if (s == 'pending dispatch' || s == 'pending_dispatch') {
      color = Colors.purple;
      icon = Icons.local_shipping_rounded;
      label = 'Pending Dispatch';
    } else if (s == 'dispatched') {
      color = Colors.teal;
      icon = Icons.mark_email_read_rounded;
      label = 'Dispatched';
    } else if (s == 'closed' || s == 'completed') {
      color = success;
      icon = Icons.task_alt_rounded;
      label = 'Completed';
    } else if (s.contains('cancel') || s.contains('delete')) {
      color = error;
      icon = Icons.cancel_outlined;
      label = 'Cancelled/Deleted';
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            TextWidget(
              text: label,
              fontsize: 11,
              fontWeight: bold,
              color: color,
            ),
          ],
        ),
      ),
    );
  }

  void _showItemsDialog(OrderHistoryModel order) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: priBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: pri.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(Icons.list_alt_rounded, color: pri, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(text: 'Order Items Spec Details', fontsize: titleMedium, fontWeight: bold, color: priText),
                    const SizedBox(height: 2),
                    TextWidget(text: 'ID: ${order.orderId} | Customer: ${order.customerName}', fontsize: 12, color: secText),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 780,
            child: order.items.isEmpty
                ? const Center(child: TextWidget(text: 'No items in this order.', fontsize: 14))
                : SingleChildScrollView(
                    child: Builder(
                      builder: (context) {
                        final Map<String, List<OrderItemModel>> grouped = {};
                        for (var item in order.items) {
                          final baseName = _getBaseItemName(item.name);
                          grouped.putIfAbsent(baseName, () => []).add(item);
                        }
                        
                        int idx = 0;
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 720),
                            child: Table(
                              border: TableBorder(
                                horizontalInside: BorderSide(color: borderColor, width: 0.5),
                                bottom: BorderSide(color: borderColor, width: 0.5),
                              ),
                              columnWidths: const {
                                0: FlexColumnWidth(3.0),
                                1: FlexColumnWidth(2.0),
                                2: FlexColumnWidth(2.0),
                                3: FlexColumnWidth(2.2),
                                4: FlexColumnWidth(1.5),
                                5: FlexColumnWidth(2.8),
                              },
                              children: [
                                TableRow(
                                  decoration: BoxDecoration(color: pri.withOpacity(0.05)),
                                  children: [
                                    _tableCell('Item Name', isHeader: true),
                                    _tableCell('Mat. Required', isHeader: true),
                                    _tableCell('HRC Requirement', isHeader: true),
                                    _tableCell('Rate (Rs)', isHeader: true, align: TextAlign.right),
                                    _tableCell('Qty (Nos)', isHeader: true, align: TextAlign.center),
                                    _tableCell('Amount (Rs)', isHeader: true, align: TextAlign.right),
                                  ],
                                ),
                                ...grouped.entries.map((entry) {
                                  final name = entry.key;
                                  final list = entry.value;
                                  final rowBg = idx % 2 == 1 ? lightBg.withOpacity(0.4) : Colors.white;
                                  idx++;

                                  final totalQty = list.fold<int>(0, (s, i) => s + i.quantity);
                                  final totalAmt = list.fold<double>(0, (s, i) => s + i.amount);
                                  final first = list.first;

                                  return TableRow(
                                    decoration: BoxDecoration(color: rowBg),
                                    children: [
                                      _tableCell(name),
                                      _tableCell(first.materialRequired.isNotEmpty ? first.materialRequired : 'N/A'),
                                      _tableCell(first.hrcRequirement.isNotEmpty ? first.hrcRequirement : 'N/A'),
                                      _tableCell('₹${first.rate.toStringAsFixed(2)}', align: TextAlign.right),
                                      _tableCell(totalQty.toString(), align: TextAlign.center),
                                      _tableCell('₹${totalAmt.toStringAsFixed(2)}', align: TextAlign.right),
                                    ],
                                  );
                                }).toList(),
                              ],
                            ),
                          ),
                        );
                      }
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: TextWidget(text: 'Close', fontsize: bodySmall, fontWeight: bold, color: pri),
            ),
          ],
        );
      },
    );
  }

  void _showTimelineDialog(OrderHistoryModel order) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: priBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: pri.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(Icons.timeline_rounded, color: pri, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(text: 'Order Lifecycle History Timeline', fontsize: titleMedium, fontWeight: bold, color: priText),
                    const SizedBox(height: 2),
                    TextWidget(text: 'ID: ${order.orderId} | TAT: ${order.turnaroundTimeDays != null ? "${order.turnaroundTimeDays!.toStringAsFixed(2)} Days" : "N/A (Active)"}', fontsize: 12, color: secText),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: order.historyLogs.isEmpty
                ? const Center(child: TextWidget(text: 'No history logs found.', fontsize: 14))
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: order.historyLogs.length,
                    itemBuilder: (context, index) {
                      final log = order.historyLogs[index];
                      final isLast = index == order.historyLogs.length - 1;
                      final dateStr = _formatDateTime(log.timestamp);

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            children: [
                              Container(
                                margin: const EdgeInsets.only(top: 4),
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: index == 0 ? success : pri,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              if (!isLast)
                                Container(
                                  width: 2,
                                  height: 48,
                                  color: borderColor,
                                ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildStatusBadge(log.status),
                                    TextWidget(text: dateStr, fontsize: 11, color: secText),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                TextWidget(
                                  text: log.remarks.isNotEmpty ? log.remarks : 'Status transition logged.',
                                  fontsize: bodySmall,
                                  color: priText,
                                ),
                                const SizedBox(height: 16),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: TextWidget(text: 'Close', fontsize: bodySmall, fontWeight: bold, color: pri),
            ),
          ],
        );
      },
    );
  }

  Widget _tableCell(String text, {bool isHeader = false, TextAlign align = TextAlign.left}) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: TextWidget(
          text: text,
          fontsize: isHeader ? bodySmall : 12,
          fontWeight: isHeader ? bold : normal,
          color: isHeader ? priText : (text == 'N/A' ? secText : priText),
          textAlign: align,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    return AppShell(
      pageTitle: 'Order History Log',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 3,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.all(isMobile ? 16 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header with stats
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(
                        text: 'Order Lifecycle Analytics',
                        fontsize: isMobile ? 18 : titleLarge,
                        fontWeight: bold,
                        color: priText,
                      ),
                      const SizedBox(height: 4),
                      TextWidget(
                        text: 'Historical database containing all active, completed, and cancelled orders.',
                        fontsize: isMobile ? 12 : bodySmall,
                        color: secText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Analytics Cards Row
                  if (isMobile)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 175,
                            child: _buildMetricCard(
                              'Total Received',
                              _history.length.toString(),
                              Icons.receipt_long_rounded,
                              accentBlue,
                              isMobile: true,
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 175,
                            child: _buildMetricCard(
                              'Active Orders',
                              _history.where((o) => o.status.toLowerCase() != 'completed' && o.status.toLowerCase() != 'closed' && o.status.toLowerCase() != 'cancelled/deleted').length.toString(),
                              Icons.pending_actions_rounded,
                              accentAmber,
                              isMobile: true,
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 185,
                            child: _buildMetricCard(
                              'Completed Orders',
                              _history.where((o) => o.status.toLowerCase() == 'completed' || o.status.toLowerCase() == 'closed').length.toString(),
                              Icons.assignment_turned_in_rounded,
                              success,
                              isMobile: true,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Row(
                      children: [
                        _buildMetricCard(
                          'Total Received',
                          _history.length.toString(),
                          Icons.receipt_long_rounded,
                          accentBlue,
                        ),
                        const SizedBox(width: 16),
                        _buildMetricCard(
                          'Active Orders',
                          _history.where((o) => o.status.toLowerCase() != 'completed' && o.status.toLowerCase() != 'closed' && o.status.toLowerCase() != 'cancelled/deleted').length.toString(),
                          Icons.pending_actions_rounded,
                          accentAmber,
                        ),
                        const SizedBox(width: 16),
                        _buildMetricCard(
                          'Completed Orders',
                          _history.where((o) => o.status.toLowerCase() == 'completed' || o.status.toLowerCase() == 'closed').length.toString(),
                          Icons.assignment_turned_in_rounded,
                          success,
                        ),
                      ],
                    ),
                  const SizedBox(height: 20),

                  // Filters & Search Row
                  if (isMobile) ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildStatusFilterBadge('All Logs', 'all'),
                          _buildStatusFilterBadge('Active Queue', 'active'),
                          _buildStatusFilterBadge('Completed', 'completed'),
                          _buildStatusFilterBadge('Cancelled/Deleted', 'cancelled'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: priBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: TextField(
                        controller: _searchCtrl,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Search order number, customer...',
                          hintStyle: TextStyle(fontSize: 12, color: hintColor),
                          prefixIcon: Icon(Icons.search_rounded, color: secText, size: 18),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    _applyFilters();
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ] else
                    Row(
                      children: [
                        _buildStatusFilterBadge('All Logs', 'all'),
                        _buildStatusFilterBadge('Active Queue', 'active'),
                        _buildStatusFilterBadge('Completed', 'completed'),
                        _buildStatusFilterBadge('Cancelled/Deleted', 'cancelled'),
                        const Spacer(),
                        // Search bar
                        Container(
                          width: 320,
                          height: 40,
                          decoration: BoxDecoration(
                            color: priBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: borderColor),
                          ),
                          child: TextField(
                            controller: _searchCtrl,
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: 'Search order number, customer...',
                              hintStyle: TextStyle(fontSize: 12, color: hintColor),
                              prefixIcon: Icon(Icons.search_rounded, color: secText, size: 18),
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 16),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        _applyFilters();
                                      },
                                    )
                                  : null,
                              contentPadding: const EdgeInsets.symmetric(vertical: 8),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),

                  // Main Logs Table (Web) or Cards (Mobile)
                  if (isMobile)
                    _buildMobileLogsList()
                  else
                    _buildDesktopLogsTable(),
                ],
              ),
            ),
    );
  }

  Widget _buildDesktopLogsTable() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
      ),
      child: _filteredHistory.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.history_toggle_off_rounded, size: 48, color: secText.withOpacity(0.5)),
                    const SizedBox(height: 12),
                    TextWidget(
                      text: 'No order history logs found matching filters.',
                      fontsize: bodyMedium,
                      color: secText,
                    ),
                  ],
                ),
              ),
            )
          : Table(
              border: TableBorder(
                horizontalInside: BorderSide(color: borderColor, width: 0.5),
              ),
              columnWidths: const {
                0: FlexColumnWidth(1.5),
                1: FlexColumnWidth(3),
                2: FlexColumnWidth(2),
                3: FlexColumnWidth(2),
                4: FlexColumnWidth(1.8),
                5: FlexColumnWidth(2.5),
                6: FlexColumnWidth(1.8),
              },
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: lightBg.withOpacity(0.5),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      topRight: Radius.circular(12),
                    ),
                  ),
                  children: [
                    _tableCell('Order ID', isHeader: true),
                    _tableCell('Customer Name', isHeader: true),
                    _tableCell('Order Date (Recd)', isHeader: true),
                    _tableCell('Completion Date', isHeader: true),
                    _tableCell('Turnaround Time', isHeader: true),
                    _tableCell('Current Status', isHeader: true),
                    _tableCell('Actions', isHeader: true, align: TextAlign.center),
                  ],
                ),
                ..._filteredHistory.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final item = entry.value;
                  final rowBg = idx % 2 == 1 ? lightBg.withOpacity(0.2) : Colors.white;

                  final orderDateStr = _formatDate(item.orderDate);
                  final compDateStr = item.completionDate != null
                      ? _formatDate(item.completionDate!)
                      : '-';
                  final tatStr = item.turnaroundTimeDays != null
                      ? '${item.turnaroundTimeDays!.toStringAsFixed(1)} Days'
                      : '-';

                  return TableRow(
                    decoration: BoxDecoration(color: rowBg),
                    children: [
                      _tableCell(item.orderId, isHeader: false),
                      _tableCell(item.customerName),
                      _tableCell(orderDateStr),
                      _tableCell(compDateStr),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: TextWidget(
                            text: tatStr,
                            fontsize: 12,
                            fontWeight: item.turnaroundTimeDays != null ? semiBold : normal,
                            color: item.turnaroundTimeDays != null ? success : priText,
                          ),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: _buildStatusBadge(item.status),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Items button
                            IconButton(
                              icon: Icon(Icons.list_alt_rounded, color: pri, size: 20),
                              tooltip: 'View Items Details',
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(4),
                              onPressed: () => _showItemsDialog(item),
                            ),
                            const SizedBox(width: 8),
                            // Timeline button
                            IconButton(
                              icon: Icon(Icons.timeline_rounded, color: Colors.blueGrey, size: 20),
                              tooltip: 'View Timeline History',
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(4),
                              onPressed: () => _showTimelineDialog(item),
                            ),
                            if (item.attachmentName != null && item.attachmentName!.trim().isNotEmpty) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.red, size: 20),
                                tooltip: 'View Order PDF Document',
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                onPressed: () {
                                  final filename = item.attachmentName!.trim();
                                  final finalPath = filename.startsWith('/uploads/') ? filename : '/uploads/$filename';
                                  final url = filename.startsWith('http') ? filename : ApiService.formatFileUrl(finalPath);
                                  html.window.open(url, '_blank');
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
    );
  }

  Widget _buildMobileLogsList() {
    if (_filteredHistory.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.history_toggle_off_rounded, size: 40, color: secText.withOpacity(0.5)),
              const SizedBox(height: 12),
              TextWidget(
                text: 'No order history logs found matching filters.',
                fontsize: bodyMedium,
                color: secText,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _filteredHistory.length,
      itemBuilder: (context, index) {
        final item = _filteredHistory[index];
        final orderDateStr = _formatDate(item.orderDate);
        final compDateStr = item.completionDate != null
            ? _formatDate(item.completionDate!)
            : '-';
        final tatStr = item.turnaroundTimeDays != null
            ? '${item.turnaroundTimeDays!.toStringAsFixed(1)} Days'
            : '-';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
            boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 4, offset: Offset(0, 1))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: TextWidget(
                      text: item.orderId,
                      fontsize: 14,
                      fontWeight: bold,
                      color: pri,
                    ),
                  ),
                  _buildStatusBadge(item.status),
                ],
              ),
              const SizedBox(height: 6),
              TextWidget(
                text: item.customerName,
                fontsize: 13,
                fontWeight: semiBold,
                color: priText,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: priBg.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Order Date', fontsize: 10, color: secText),
                          const SizedBox(height: 2),
                          TextWidget(text: orderDateStr, fontsize: 11, fontWeight: medium),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Completion', fontsize: 10, color: secText),
                          const SizedBox(height: 2),
                          TextWidget(text: compDateStr, fontsize: 11, fontWeight: medium),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'TAT', fontsize: 10, color: secText),
                          const SizedBox(height: 2),
                          TextWidget(
                            text: tatStr,
                            fontsize: 11,
                            fontWeight: semiBold,
                            color: item.turnaroundTimeDays != null ? success : priText,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _showItemsDialog(item),
                    icon: Icon(Icons.list_alt_rounded, size: 15, color: pri),
                    label: Text('Items (${item.items.length})', style: TextStyle(fontSize: 11, color: pri)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: pri.withOpacity(0.3)),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _showTimelineDialog(item),
                    icon: const Icon(Icons.timeline_rounded, size: 15, color: Colors.blueGrey),
                    label: const Text('Timeline', style: TextStyle(fontSize: 11, color: Colors.blueGrey)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.blueGrey.withOpacity(0.3)),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  if (item.attachmentName != null && item.attachmentName!.trim().isNotEmpty) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.red, size: 20),
                      tooltip: 'View Order PDF',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        final filename = item.attachmentName!.trim();
                        final finalPath = filename.startsWith('/uploads/') ? filename : '/uploads/$filename';
                        final url = filename.startsWith('http') ? filename : ApiService.formatFileUrl(finalPath);
                        html.window.open(url, '_blank');
                      },
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMetricCard(String title, String val, IconData icon, Color color, {bool isMobile = false}) {
    final cardContent = Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 6)],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextWidget(text: val, fontsize: isMobile ? 18 : titleMedium, fontWeight: bold, color: priText),
                const SizedBox(height: 2),
                TextWidget(text: title, fontsize: isMobile ? 11 : 12, color: secText, oflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );

    if (isMobile) {
      return cardContent;
    }
    return Expanded(child: cardContent);
  }
}
