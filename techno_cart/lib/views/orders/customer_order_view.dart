import 'package:flutter/foundation.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/status_badge_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/views/sales/create_credit_note_view.dart';
import 'package:techno_cart/utils/web_stubs.dart';

class CustomerOrderView extends StatefulWidget {
  const CustomerOrderView({super.key});
  @override
  State<CustomerOrderView> createState() => _CustomerOrderViewState();
}

class _CustomerOrderViewState extends State<CustomerOrderView> {
  List<OrderModel> _orders = [];
  bool _loading = true;
  String _filter = 'all';
  final _searchCtrl = TextEditingController();

  int _currentPage = 1;
  int _rowsPerPage = 10;
  final List<int> _availableRowsPerPage = [10, 25, 50, 100];

  @override
  void initState() {
    super.initState();
    _loadOrders();
    _searchCtrl.addListener(() {
      if (mounted) setState(() { _currentPage = 1; });
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    final data = await OrderService.getOrders();
    setState(() { _orders = data; _loading = false; });
  }

  List<OrderModel> get _filtered {
    final q = _searchCtrl.text.toLowerCase();
    List<OrderModel> list = _orders;

    if (_filter != 'all') {
      list = _orders.where((o) {
        final s = o.status.toLowerCase();
        if (_filter == 'pending') {
          return s == 'pending' || s == 'scheduled';
        }
        if (_filter == 'in_production') {
          return s == 'in_production' || s == 'in production' || s == 'pending qc' || s == 'qc passed' || s == 'quality_check' || s == 'qc_passed' || s == 'shop_floor' || s == 'wip';
        }
        if (_filter == 'dispatched') {
          return s == 'dispatched' || s == 'pending dispatch' || s == 'pending_dispatch' || s == 'packing';
        }
        if (_filter == 'closed') {
          return s == 'closed' || s == 'completed';
        }
        return s == _filter;
      }).toList();
    }

    if (q.isNotEmpty) {
      list = list.where((o) =>
        o.orderId.toLowerCase().contains(q) ||
        o.customerName.toLowerCase().contains(q) ||
        o.productName.toLowerCase().contains(q)
      ).toList();
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    final totalItems = _filtered.length;
    final totalPages = (totalItems / _rowsPerPage).ceil() == 0 ? 1 : (totalItems / _rowsPerPage).ceil();
    if (_currentPage > totalPages) {
      _currentPage = totalPages;
    }
    final startIndex = (_currentPage - 1) * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage > totalItems) ? totalItems : startIndex + _rowsPerPage;

    return AppShell(
      pageTitle: 'Customer Orders',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 3,
      hideBackButton: true,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(isMobile ? 16 : 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [

                  // ── Header row ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: TextWidget(
                          text: 'All Orders (${_filtered.length})',
                          fontsize: isMobile ? 18 : titleMedium,
                          fontWeight: bold,
                          color: priText,
                          oflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isMobile)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Tooltip(
                              message: 'Order History',
                              child: InkWell(
                                onTap: () => Navigator.pushNamed(context, '/orders/history'),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  height: 38,
                                  width: 38,
                                  decoration: BoxDecoration(
                                    color: pri.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: pri.withOpacity(0.2)),
                                  ),
                                  child: Icon(Icons.history_rounded, size: 20, color: pri),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => Navigator.pushNamed(context, '/orders/entry').then((_) => _loadOrders()),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                height: 38,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: pri,
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color: pri.withOpacity(0.3),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.add_rounded, size: 18, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      'New Order',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: () => Navigator.pushNamed(context, '/orders/history'),
                              child: BttnIconWidget(
                                height: 42, width: 140,
                                containerColor: pri.withOpacity(0.1),
                                text: 'Order History',
                                icon: Icons.history_rounded,
                                txtColor: pri,
                                iconColor: pri,
                                fontSize: bodySmall,
                                iconSize: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            GestureDetector(
                              onTap: () => Navigator.pushNamed(context, '/orders/entry').then((_) => _loadOrders()),
                              child: BttnIconWidget(
                                height: 42, width: 140,
                                containerColor: pri,
                                text: 'New Order',
                                icon: Icons.add_rounded,
                                txtColor: Colors.white,
                                iconColor: Colors.white,
                                fontSize: bodySmall,
                                iconSize: 18,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // ── Filter chips ──
                  _buildFilterRow(),
                  const SizedBox(height: 16),
                  // ── Search bar ──
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                      boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 6)],
                    ),
                    child: TextField(
                      controller: _searchCtrl,
                      style: TextStyle(fontSize: bodyMedium, color: priText),
                      decoration: InputDecoration(
                        hintText: 'Search by Order ID, Customer, Product...',
                        hintStyle: TextStyle(fontSize: bodySmall, color: hintColor),
                        prefixIcon: Icon(Icons.search_rounded, color: secText, size: 20),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.close, color: secText, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // ── Orders Table ──
                  _buildOrdersTable(startIndex, endIndex),
                ],
              ),
            ),
          ),
          _buildPagination(totalItems, totalPages, startIndex, endIndex),
        ],
      ),
    );
  }

  Widget _buildStepBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextWidget(text: 'Step 1 of 24 — Customer Purchase Order', fontsize: bodyMedium, fontWeight: semiBold, color: pri),
          const SizedBox(height: 10),
          const StepProgressWidget(currentStep: 1, compact: true),
        ],
      ),
    );
  }

  Widget _buildFilterRow() {
    final filters = [
      ('all', 'All'), ('pending', 'Pending'),
      ('in_production', 'In Production'), ('dispatched', 'Dispatched'), ('closed', 'Closed'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((f) {
          final active = _filter == f.$1;
          return GestureDetector(
            onTap: () => setState(() {
              _filter = f.$1;
              _currentPage = 1;
            }),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: active ? pri : priBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: active ? pri : borderColor),
              ),
              child: TextWidget(text: f.$2, fontsize: bodySmall, fontWeight: active ? semiBold : normal, color: active ? Colors.white : secText),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _viewAttachment(BuildContext context, OrderModel order) {
    if (order.attachmentName != null && order.attachmentName!.isNotEmpty) {
      final url = (order.attachmentName ?? '').startsWith('http') ? order.attachmentName! : ApiService.serverBaseUrl + '/uploads/${order.attachmentName}';
      html.window.open(url, '_blank');
    }
  }

  Widget _buildMetaRow(String label, String val, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextWidget(text: label, fontsize: bodySmall, fontWeight: isBold ? bold : semiBold, color: secText),
          TextWidget(text: val, fontsize: bodySmall, fontWeight: isBold ? bold : medium, color: isBold ? pri : priText),
        ],
      ),
    );
  }

  Widget _tableCell(String text, {bool isHeader = false}) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: TextWidget(
        text: text,
        fontsize: 10,
        fontWeight: isHeader ? bold : normal,
        color: priText,
      ),
    );
  }

  void _confirmDelete(BuildContext context, String orderId) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: TextWidget(text: 'Delete Order', fontsize: titleMedium, fontWeight: bold, color: priText),
          content: TextWidget(text: 'Are you sure you want to delete order $orderId? This action cannot be undone.', fontsize: bodyMedium, color: priText),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: TextWidget(text: 'Cancel', fontsize: bodySmall, color: secText),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await OrderService.deleteOrder(orderId);
                _loadOrders();
              },
              child: TextWidget(text: 'Delete', fontsize: bodySmall, fontWeight: bold, color: error),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextWidget(text: label, fontsize: 12, color: secText),
          const SizedBox(width: 12),
          Flexible(
            child: TextWidget(
              text: value,
              fontsize: 12,
              fontWeight: isBold ? bold : medium,
              color: isBold ? pri : priText,
              textAlign: TextAlign.right,
              oflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showOrderDetails(BuildContext context, OrderModel o) {
    final status = (o.status == 'Scheduled' || o.status == 'pending')
        ? OrderStatus.pending
        : (o.status == 'In Production' || o.status == 'in_production' || o.status == 'Pending QC' || o.status == 'QC Passed' || o.status == 'shop_floor' || o.status == 'wip')
            ? OrderStatus.inProgress
            : (o.status == 'Pending Dispatch' || o.status == 'pending_dispatch' || o.status == 'dispatched')
                ? OrderStatus.dispatched
                : OrderStatus.closed;

    String formatDate(DateTime? d) {
      if (d == null) return 'N/A';
      return "${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}";
    }

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: priBg,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 650, maxHeight: 720),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header Row ──
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: pri.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                            child: Icon(Icons.receipt_long_rounded, color: pri, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(text: o.orderId, fontsize: titleMedium, fontWeight: bold, color: priText),
                                TextWidget(text: o.customerName, fontsize: bodySmall, color: secText, oflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        StatusBadgeWidget(status: status),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),

                // ── Scrollable Body ──
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── General Meta Cards ──
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: lightBg.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor.withOpacity(0.5)),
                          ),
                          child: Column(
                            children: [
                              _buildDetailRow('Customer PO No.', (o.poNumber != null && o.poNumber!.isNotEmpty) ? o.poNumber! : 'N/A'),
                              _buildDetailRow('PO Date', o.poDate != null ? formatDate(o.poDate) : 'N/A'),
                              _buildDetailRow('Delivery Date', formatDate(o.deliveryDate)),
                              if (o.customerMobile != null && o.customerMobile!.isNotEmpty)
                                _buildDetailRow('Contact', o.customerMobile!),
                              if (o.customerAddress != null && o.customerAddress!.isNotEmpty)
                                _buildDetailRow('Address', o.customerAddress!),
                              if (o.paymentTerms != null && o.paymentTerms!.isNotEmpty)
                                _buildDetailRow('Payment Terms', o.paymentTerms!),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── Order Items ──
                        TextWidget(
                          text: 'Order Items (${o.items.isNotEmpty ? o.items.length : 1})',
                          fontsize: bodyMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                        const SizedBox(height: 8),

                        if (o.items.isNotEmpty)
                          ...o.items.map((item) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: priBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: TextWidget(text: item.name, fontsize: bodySmall, fontWeight: bold, color: priText),
                                      ),
                                      TextWidget(text: 'Qty: ${item.quantity}', fontsize: bodySmall, fontWeight: bold, color: pri),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      if (item.materialRequired.isNotEmpty)
                                        Expanded(
                                          child: TextWidget(text: 'Mat: ${item.materialRequired}', fontsize: 11, color: secText),
                                        ),
                                      if (item.hrcRequirement.isNotEmpty)
                                        TextWidget(text: 'HRC: ${item.hrcRequirement}', fontsize: 11, color: secText),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      TextWidget(text: 'Rate: ₹${item.rate.toStringAsFixed(2)}', fontsize: 11, color: secText),
                                      TextWidget(text: 'Total: ₹${item.amount.toStringAsFixed(2)}', fontsize: 11, fontWeight: semiBold, color: priText),
                                    ],
                                  ),
                                  if (item.assignedMachine != null || item.assignedOperator != null) ...[
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        if (item.assignedMachine != null && item.assignedMachine!.isNotEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(color: pri.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                                            child: TextWidget(text: 'Machine: ${item.assignedMachine}', fontsize: 10, color: pri),
                                          ),
                                        if (item.assignedOperator != null && item.assignedOperator!.isNotEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(color: Colors.blue.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                                            child: TextWidget(text: 'Operator: ${item.assignedOperator}', fontsize: 10, color: Colors.blue.shade700),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            );
                          })
                        else
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: priBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(child: TextWidget(text: o.productName, fontsize: bodySmall, fontWeight: bold, color: priText)),
                                    TextWidget(text: 'Qty: ${o.quantity}', fontsize: bodySmall, fontWeight: bold, color: pri),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextWidget(text: 'Total: ₹${o.totalAmount.toStringAsFixed(2)}', fontsize: 11, fontWeight: semiBold, color: priText),
                                  ],
                                ),
                              ],
                            ),
                          ),

                        const SizedBox(height: 12),

                        // ── Financial Summary ──
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: lightBg.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor.withOpacity(0.5)),
                          ),
                          child: Column(
                            children: [
                              _buildDetailRow('Total Amount', '₹${o.totalAmount.toStringAsFixed(2)}', isBold: true),
                            ],
                          ),
                        ),

                        // ── Drawing / Attachment ──
                        if (o.attachmentName != null && o.attachmentName!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          InkWell(
                            onTap: () => _viewAttachment(context, o),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: pri.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: pri.withOpacity(0.3)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.attach_file_rounded, color: pri, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextWidget(
                                      text: 'View Attachment (${o.attachmentName})',
                                      fontsize: bodySmall,
                                      color: pri,
                                      fontWeight: semiBold,
                                      oflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Icon(Icons.open_in_new_rounded, color: pri, size: 16),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),

                // ── Action Buttons ──
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: TextWidget(text: 'Close', fontsize: bodySmall, color: secText),
                    ),
                    const SizedBox(width: 8),
                    if (status == OrderStatus.pending) ...[
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: pri,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.pushNamed(context, '/orders/entry', arguments: o).then((_) => _loadOrders());
                        },
                        icon: const Icon(Icons.edit_rounded, size: 16),
                        label: const Text('Edit Order', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOrdersTable(int startIndex, int endIndex) {
    final bool showSendToProd = _filtered.any((o) => (o.status == 'pending' || o.status == 'Scheduled') && o.currentStep <= 1);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (_filtered.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  TextWidget(
                    text: _searchCtrl.text.isNotEmpty || _filter != 'all'
                        ? 'No orders matching the criteria'
                        : 'No customer orders yet',
                    fontsize: 14,
                    color: secText,
                  ),
                ],
              ),
            ),
          );
        }

        final totalItems = _filtered.length;
        final pagedOrders = totalItems > 0 ? _filtered.sublist(startIndex, endIndex) : <OrderModel>[];

        // Mobile: card list
        if (constraints.maxWidth < 600) {
          return Column(
            children: pagedOrders.map((o) {
              final status = (o.status == 'Scheduled' || o.status == 'pending') ? OrderStatus.pending
                  : (o.status == 'In Production' || o.status == 'in_production' || o.status == 'Pending QC' || o.status == 'QC Passed') ? OrderStatus.inProgress
                  : (o.status == 'Pending Dispatch' || o.status == 'pending_dispatch' || o.status == 'dispatched') ? OrderStatus.dispatched
                  : OrderStatus.closed;
              return InkWell(
                onTap: () => _showOrderDetails(context, o),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: priBg,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 6, offset: Offset(0, 3))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: TextWidget(text: o.orderId, fontsize: bodySmall, fontWeight: semiBold, color: pri, oflow: TextOverflow.ellipsis),
                          ),
                          StatusBadgeWidget(status: status),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TextWidget(text: o.customerName, fontsize: bodySmall, fontWeight: normal, color: priText, oflow: TextOverflow.ellipsis),
                      Row(
                        children: [
                          Flexible(child: TextWidget(text: o.productName, fontsize: 11, fontWeight: normal, color: secText, oflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          TextWidget(text: 'Qty: ${o.quantity}', fontsize: 11, fontWeight: medium, color: priText),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (showSendToProd && (status == OrderStatus.pending && o.currentStep <= 1))
                            _buildSendToProdToggle(o)
                          else
                            TextWidget(
                              text: 'Tap to view details',
                              fontsize: 10,
                              color: pri.withOpacity(0.8),
                              fontWeight: medium,
                            ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (status == OrderStatus.pending || status == OrderStatus.inProgress) ...[
                                GestureDetector(
                                  onTap: () => Navigator.pushNamed(context, '/orders/entry', arguments: o).then((_) => _loadOrders()),
                                  child: Icon(Icons.edit_rounded, color: pri, size: 18),
                                ),
                                if (status == OrderStatus.pending) ...[
                                  const SizedBox(width: 12),
                                  GestureDetector(
                                    onTap: () => _confirmDelete(context, o.orderId),
                                    child: Icon(Icons.delete_outline_rounded, color: error, size: 18),
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        }

        // Wide screen: flat table layout matching inventory items (no outer container with shadow)
        final double tableWidth = (constraints.maxWidth.isFinite && constraints.maxWidth > 950) ? constraints.maxWidth : 950.0;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: tableWidth,
            child: Column(
              children: [
                // Flat Header matching Inventory Items view
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      _th('Order ID', 2),
                      const SizedBox(width: 8),
                      _th('Customer', 4),
                      const SizedBox(width: 8),
                      _th('Product Name', 4),
                      const SizedBox(width: 8),
                      _th('Qty', 2),
                      const SizedBox(width: 8),
                      _th('Status', 2),
                      if (showSendToProd) ...[
                        const SizedBox(width: 8),
                        _th('Send to Prod', 2),
                      ],
                      const SizedBox(width: 8),
                      _th('Actions', 2),
                    ],
                  ),
                ),
                const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),

                // Flat Rows
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: pagedOrders.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, thickness: 1, color: Color(0xFFF3F4F6)),
                  itemBuilder: (context, index) {
                    final o = pagedOrders[index];
                    final status = (o.status == 'Scheduled' || o.status == 'pending') ? OrderStatus.pending
                        : (o.status == 'In Production' || o.status == 'in_production' || o.status == 'Pending QC' || o.status == 'QC Passed') ? OrderStatus.inProgress
                        : (o.status == 'Pending Dispatch' || o.status == 'pending_dispatch' || o.status == 'dispatched') ? OrderStatus.dispatched
                        : OrderStatus.closed;

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: InkWell(
                              onTap: () => _showOrderDetails(context, o),
                              child: TextWidget(
                                text: o.orderId,
                                fontsize: bodySmall,
                                fontWeight: semiBold,
                                color: pri,
                                maxLines: 1,
                                oflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 4,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: TextWidget(
                                text: o.customerName,
                                fontsize: bodySmall,
                                fontWeight: normal,
                                color: priText,
                                maxLines: 1,
                                oflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 4,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: TextWidget(
                                text: o.productName,
                                fontsize: bodySmall,
                                fontWeight: normal,
                                color: secText,
                                maxLines: 1,
                                oflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: TextWidget(
                              text: '${o.quantity}',
                              fontsize: bodySmall,
                              fontWeight: medium,
                              color: priText,
                              maxLines: 1,
                              oflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: StatusBadgeWidget(status: status),
                          ),
                          if (showSendToProd) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: (status != OrderStatus.pending || o.currentStep > 1)
                                  ? const SizedBox()
                                  : Align(
                                      alignment: Alignment.centerLeft,
                                      child: _buildSendToProdToggle(o),
                                    ),
                            ),
                          ],
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (status == OrderStatus.pending || status == OrderStatus.inProgress) ...[
                                  Tooltip(
                                    message: 'Edit Order',
                                    child: GestureDetector(
                                      onTap: () => Navigator.pushNamed(context, '/orders/entry', arguments: o).then((_) => _loadOrders()),
                                      child: Icon(Icons.edit_rounded, color: pri, size: 18),
                                    ),
                                  ),
                                  if (status == OrderStatus.pending) ...[
                                    const SizedBox(width: 8),
                                    Tooltip(
                                      message: 'Delete Order',
                                      child: GestureDetector(
                                        onTap: () => _confirmDelete(context, o.orderId),
                                        child: Icon(Icons.delete_outline_rounded, color: error, size: 18),
                                      ),
                                    ),
                                  ],
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSendToProdToggle(OrderModel o) {
    final isSent = o.isSentToProduction;
    return Tooltip(
      message: isSent
          ? 'Sent to Production (Click to recall)'
          : 'Click to send Order ${o.orderId} to Production',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () async {
            try {
              await OrderService.toggleProduction(o.orderId, !isSent);
              _loadOrders();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      !isSent
                          ? 'Order ${o.orderId} sent to production.'
                          : 'Order ${o.orderId} production status removed.',
                    ),
                    backgroundColor: !isSent ? success : pri,
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e'), backgroundColor: error),
                );
              }
            }
          },
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Compact modern toggle switch (36x20)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                width: 36,
                height: 20,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: isSent ? pri : const Color(0xffD1D5DB),
                  boxShadow: isSent
                      ? [
                          BoxShadow(
                            color: pri.withOpacity(0.25),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeInOut,
                  alignment: isSent ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x1F000000),
                          blurRadius: 2,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (isSent) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: pri.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: TextWidget(
                    text: 'Sent',
                    fontsize: 10,
                    fontWeight: semiBold,
                    color: pri,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _th(String label, int flex) => Expanded(
    flex: flex,
    child: Text(
      label,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 13,
        color: Color(0xFF374151),
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );

  // Pagination Widget matching Inventory Item View
  Widget _buildPagination(int totalItems, int totalPages, int startIndex, int endIndex) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isSmall = constraints.maxWidth < 650;
          if (isSmall) {
            return Column(
              children: [
                Text(
                  totalItems == 0
                      ? 'Showing 0 items'
                      : 'Showing ${startIndex + 1} to $endIndex of $totalItems items',
                  style: TextStyle(fontSize: 12, fontWeight: semiBold, color: secText),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.first_page_rounded, size: 20),
                      color: _currentPage > 1 ? pri : hintColor,
                      onPressed: _currentPage > 1 ? () => setState(() => _currentPage = 1) : null,
                      tooltip: 'First Page',
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded, size: 20),
                      color: _currentPage > 1 ? pri : hintColor,
                      onPressed: _currentPage > 1 ? () => setState(() => _currentPage--) : null,
                      tooltip: 'Previous Page',
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: pri.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Page $_currentPage of $totalPages',
                        style: TextStyle(fontSize: 12, fontWeight: bold, color: pri),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded, size: 20),
                      color: _currentPage < totalPages ? pri : hintColor,
                      onPressed: _currentPage < totalPages ? () => setState(() => _currentPage++) : null,
                      tooltip: 'Next Page',
                    ),
                    IconButton(
                      icon: const Icon(Icons.last_page_rounded, size: 20),
                      color: _currentPage < totalPages ? pri : hintColor,
                      onPressed: _currentPage < totalPages ? () => setState(() => _currentPage = totalPages) : null,
                      tooltip: 'Last Page',
                    ),
                  ],
                ),
              ],
            );
          }

          return Row(
            children: [
              // Left: Showing X to Y of Z
              Text(
                totalItems == 0
                    ? 'Showing 0 items'
                    : 'Showing ${startIndex + 1} to $endIndex of $totalItems items',
                style: TextStyle(fontSize: 12, fontWeight: semiBold, color: secText),
              ),
              const Spacer(),

              // Right: Rows per page selector
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Rows per page:', style: TextStyle(fontSize: 12, color: secText)),
                  const SizedBox(width: 8),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: borderColor),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _rowsPerPage,
                        isDense: true,
                        style: TextStyle(fontSize: 12, fontWeight: bold, color: priText),
                        items: _availableRowsPerPage.map((n) {
                          return DropdownMenuItem<int>(
                            value: n,
                            child: Text('$n'),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _rowsPerPage = val;
                              _currentPage = 1;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 20),

              // First & Prev
              IconButton(
                icon: const Icon(Icons.first_page_rounded, size: 20),
                color: _currentPage > 1 ? pri : hintColor,
                onPressed: _currentPage > 1 ? () => setState(() => _currentPage = 1) : null,
                tooltip: 'First Page',
              ),
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                color: _currentPage > 1 ? pri : hintColor,
                onPressed: _currentPage > 1 ? () => setState(() => _currentPage--) : null,
                tooltip: 'Previous Page',
              ),

              // Page Number Indicator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Page $_currentPage of $totalPages',
                  style: TextStyle(fontSize: 12, fontWeight: bold, color: pri),
                ),
              ),

              // Next & Last
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                color: _currentPage < totalPages ? pri : hintColor,
                onPressed: _currentPage < totalPages ? () => setState(() => _currentPage++) : null,
                tooltip: 'Next Page',
              ),
              IconButton(
                icon: const Icon(Icons.last_page_rounded, size: 20),
                color: _currentPage < totalPages ? pri : hintColor,
                onPressed: _currentPage < totalPages ? () => setState(() => _currentPage = totalPages) : null,
                tooltip: 'Last Page',
              ),
            ],
          );
        },
      ),
    );
  }
}
