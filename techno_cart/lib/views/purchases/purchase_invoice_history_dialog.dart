import 'package:flutter/material.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/purchase_invoice_model.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/views/purchases/create_purchase_invoice_view.dart';
import 'package:techno_cart/widget/text_widget.dart';

String _formatCurrency(double amount) {
  final parts = amount.toStringAsFixed(2).split('.');
  final whole = parts[0];
  final dec = parts[1];
  if (whole.length <= 3) return '₹$whole.$dec';
  final lastThree = whole.substring(whole.length - 3);
  final other = whole.substring(0, whole.length - 3);
  final formattedOther = other.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{2})+(?!\d))'),
    (match) => '${match[1]},',
  );
  return '₹$formattedOther,$lastThree.$dec';
}

String _formatDate(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
}

class CustomerPurchaseInvoiceHistoryGroup {
  final String partyName;
  final String? partyId;
  final String? partyGst;
  final String? partyMobile;
  final String? partyAddress;
  final List<PurchaseInvoiceModel> purchaseInvoices;

  CustomerPurchaseInvoiceHistoryGroup({
    required this.partyName,
    this.partyId,
    this.partyGst,
    this.partyMobile,
    this.partyAddress,
    required this.purchaseInvoices,
  });

  double get totalValue => purchaseInvoices.fold(0.0, (s, p) => s + p.totalAmount);
  double get paidValue => purchaseInvoices.fold(0.0, (s, p) => s + p.advanceAmount);
  int get paidCount => purchaseInvoices.where((p) => p.status == 'Paid').length;
  int get pendingCount => purchaseInvoices.where((p) => p.status == 'Draft' || p.status == 'Issued' || p.status == 'Partially Paid').length;
}

class PurchaseInvoiceHistoryDialog extends StatefulWidget {
  final List<PurchaseInvoiceModel> allPurchaseInvoices;
  final List<CustomerModel> allCustomers;
  final VoidCallback onRefreshNeeded;

  const PurchaseInvoiceHistoryDialog({
    super.key,
    required this.allPurchaseInvoices,
    required this.allCustomers,
    required this.onRefreshNeeded,
  });

  @override
  State<PurchaseInvoiceHistoryDialog> createState() => _PurchaseInvoiceHistoryDialogState();
}

class _PurchaseInvoiceHistoryDialogState extends State<PurchaseInvoiceHistoryDialog> {
  final _searchCtrl = TextEditingController();
  List<CustomerPurchaseInvoiceHistoryGroup> _groups = [];
  List<CustomerPurchaseInvoiceHistoryGroup> _filteredGroups = [];
  CustomerPurchaseInvoiceHistoryGroup? _selectedGroup;

  @override
  void initState() {
    super.initState();
    _processGroups();
    _searchCtrl.addListener(_onSearch);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _processGroups() {
    final map = <String, List<PurchaseInvoiceModel>>{};

    for (final p in widget.allPurchaseInvoices) {
      final key = p.partyName.trim().isNotEmpty ? p.partyName.trim().toUpperCase() : 'UNKNOWN CUSTOMER';
      map.putIfAbsent(key, () => []).add(p);
    }

    final list = <CustomerPurchaseInvoiceHistoryGroup>[];
    map.forEach((name, items) {
      items.sort((a, b) => b.invoiceDate.compareTo(a.invoiceDate));
      final first = items.first;
      list.add(CustomerPurchaseInvoiceHistoryGroup(
        partyName: name,
        partyId: first.partyId,
        partyGst: first.partyGst,
        partyMobile: first.partyMobile,
        partyAddress: first.partyAddress,
        purchaseInvoices: items,
      ));
    });

    list.sort((a, b) => b.purchaseInvoices.length.compareTo(a.purchaseInvoices.length));

    _groups = list;
    _filteredGroups = list;
    if (list.isNotEmpty) {
      _selectedGroup = list.first;
    }
  }

  void _onSearch() {
    final query = _searchCtrl.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredGroups = _groups;
      } else {
        _filteredGroups = _groups.where((g) {
          return g.partyName.toLowerCase().contains(query) ||
              (g.partyGst ?? '').toLowerCase().contains(query) ||
              (g.partyMobile ?? '').contains(query);
        }).toList();
      }
      if (_filteredGroups.isNotEmpty && !_filteredGroups.contains(_selectedGroup)) {
        _selectedGroup = _filteredGroups.first;
      }
    });
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Paid':
        return success;
      case 'Partially Paid':
        return Colors.orange;
      case 'Issued':
        return Colors.blue;
      case 'Converted':
        return Colors.purple;
      case 'Draft':
      default:
        return const Color(0xFFE65100);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        width: 1100,
        height: 720,
        decoration: BoxDecoration(
          color: priBg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            // Top Modal Header
            _buildDialogHeader(),
            Divider(color: borderColor, height: 1),

            // Main Content Area (Sidebar + Detail)
            Expanded(
              child: Row(
                children: [
                  // Left Customer Selection Sidebar
                  _buildCustomerSidebar(),
                  VerticalDivider(color: borderColor, width: 1),

                  // Right Customer PurchaseInvoice History
                  Expanded(
                    child: _selectedGroup != null
                        ? _buildHistoryContent(_selectedGroup!)
                        : _buildEmptyState(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Top Dialog Header ──────────────────────────────────────────────────────
  Widget _buildDialogHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: lightBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: pri.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.history_rounded, color: pri, size: 22),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    text: 'Customer Purchase Invoice History',
                    fontsize: titleMedium,
                    fontWeight: bold,
                    color: priText,
                  ),
                  TextWidget(
                    text: 'Track purchase Invoice history, advance payments, and conversions by customer',
                    fontsize: 11,
                    color: secText,
                  ),
                ],
              ),
            ],
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, size: 20),
            color: secText,
            tooltip: 'Close',
          ),
        ],
      ),
    );
  }

  // ── Customer Sidebar ───────────────────────────────────────────────────────
  Widget _buildCustomerSidebar() {
    return SizedBox(
      width: 320,
      child: Column(
        children: [
          // Search Box
          Padding(
            padding: const EdgeInsets.all(14),
            child: TextField(
              controller: _searchCtrl,
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(
                hintText: 'Search customer / GSTIN...',
                hintStyle: TextStyle(fontSize: 12, color: hintColor),
                prefixIcon: Icon(Icons.search_rounded, size: 18, color: hintColor),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 16),
                        onPressed: () => _searchCtrl.clear(),
                      )
                    : null,
                filled: true,
                fillColor: lightBg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: pri),
                ),
              ),
            ),
          ),
          Divider(color: borderColor, height: 1),

          // Customer List
          Expanded(
            child: _filteredGroups.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.person_search_rounded, size: 36, color: hintColor),
                        const SizedBox(height: 8),
                        TextWidget(text: 'No matching customers', fontsize: 12, color: hintColor),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _filteredGroups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 2),
                    itemBuilder: (context, idx) {
                      final group = _filteredGroups[idx];
                      final isSelected = _selectedGroup == group;

                      return InkWell(
                        onTap: () => setState(() => _selectedGroup = group),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected ? pri.withValues(alpha: 0.08) : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: isSelected
                                ? Border.all(color: pri.withValues(alpha: 0.4), width: 1.2)
                                : Border.all(color: Colors.transparent),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Avatar Initials
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: isSelected ? pri : lightBg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: borderColor),
                                ),
                                alignment: Alignment.center,
                                child: TextWidget(
                                  text: group.partyName.isNotEmpty ? group.partyName[0] : 'C',
                                  fontsize: 13,
                                  fontWeight: bold,
                                  color: isSelected ? Colors.white : pri,
                                ),
                              ),
                              const SizedBox(width: 10),

                              // Info
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TextWidget(
                                      text: group.partyName,
                                      fontsize: 12,
                                      fontWeight: isSelected ? bold : semiBold,
                                      color: priText,
                                      oflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    if (group.partyGst != null && group.partyGst!.isNotEmpty)
                                      TextWidget(
                                        text: 'GST: ${group.partyGst}',
                                        fontsize: 10,
                                        color: secText,
                                      ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: isSelected ? pri.withValues(alpha: 0.15) : lightBg,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: TextWidget(
                                            text: '${group.purchaseInvoices.length} Invoice${group.purchaseInvoices.length > 1 ? "s" : ""}',
                                            fontsize: 9.5,
                                            fontWeight: bold,
                                            color: isSelected ? pri : secText,
                                          ),
                                        ),
                                        TextWidget(
                                          text: _formatCurrency(group.totalValue),
                                          fontsize: 11,
                                          fontWeight: bold,
                                          color: priText,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ── History Content ────────────────────────────────────────────────────────
  Widget _buildHistoryContent(CustomerPurchaseInvoiceHistoryGroup group) {
    return Column(
      children: [
        // Top Banner for Selected Customer
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: borderColor)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.business_rounded, size: 18, color: pri),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextWidget(
                                text: group.partyName,
                                fontsize: 15,
                                fontWeight: bold,
                                color: priText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 16,
                          runSpacing: 4,
                          children: [
                            if (group.partyGst != null && group.partyGst!.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextWidget(text: 'GSTIN: ', fontsize: 11, fontWeight: semiBold, color: secText),
                                  TextWidget(text: group.partyGst!, fontsize: 11, color: priText),
                                ],
                              ),
                            if (group.partyMobile != null && group.partyMobile!.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.phone_outlined, size: 12, color: secText),
                                  const SizedBox(width: 4),
                                  TextWidget(text: group.partyMobile!, fontsize: 11, color: priText),
                                ],
                              ),
                            if (group.partyAddress != null && group.partyAddress!.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.location_on_outlined, size: 12, color: secText),
                                  const SizedBox(width: 4),
                                  TextWidget(text: group.partyAddress!, fontsize: 11, color: secText, oflow: TextOverflow.ellipsis),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // KPI Metrics
              Row(
                children: [
                  _buildMetricTile('Total Invoices', '${group.purchaseInvoices.length}', Icons.receipt_long_rounded, pri),
                  const SizedBox(width: 12),
                  _buildMetricTile('Total Invoice Value', _formatCurrency(group.totalValue), Icons.account_balance_wallet_rounded, Colors.teal),
                  const SizedBox(width: 12),
                  _buildMetricTile('Advance Paid', _formatCurrency(group.paidValue), Icons.check_circle_outline_rounded, success),
                  const SizedBox(width: 12),
                  _buildMetricTile('Pending Invoices', '${group.pendingCount}', Icons.hourglass_top_rounded, const Color(0xFFE65100)),
                ],
              ),
            ],
          ),
        ),

        // PurchaseInvoices History Table
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: group.purchaseInvoices.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, idx) {
              final purchaseInvoice = group.purchaseInvoices[idx];
              final sColor = _statusColor(purchaseInvoice.status);

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 6, offset: const Offset(0, 2)),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Card Top Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: pri.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: pri.withValues(alpha: 0.2)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.receipt_long_rounded, size: 14, color: pri),
                                    const SizedBox(width: 4),
                                    TextWidget(
                                      text: purchaseInvoice.invoiceNo,
                                      fontsize: 12,
                                      fontWeight: bold,
                                      color: pri,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              TextWidget(
                                text: 'Dated: ${_formatDate(purchaseInvoice.invoiceDate)}',
                                fontsize: 11,
                                color: secText,
                              ),
                              if (purchaseInvoice.dueDate != null) ...[
                                const SizedBox(width: 8),
                                TextWidget(
                                  text: '• Due: ${_formatDate(purchaseInvoice.dueDate!)}',
                                  fontsize: 10.5,
                                  color: hintColor,
                                ),
                              ],
                            ],
                          ),
                          Row(
                            children: [
                              // Status Badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: sColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: sColor.withValues(alpha: 0.3)),
                                ),
                                child: TextWidget(
                                  text: purchaseInvoice.status,
                                  fontsize: 10,
                                  fontWeight: bold,
                                  color: sColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Preview Button
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(context);
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => CreatePurchaseInvoiceView(
                                        existingInvoice: purchaseInvoice,
                                        readOnlyPreview: true,
                                      ),
                                    ),
                                  ).then((_) => widget.onRefreshNeeded());
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: pri,
                                  side: BorderSide(color: pri.withValues(alpha: 0.4)),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                ),
                                icon: const Icon(Icons.visibility_outlined, size: 15),
                                label: const Text('Preview Mode', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Items summary container
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: lightBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ITEMS INCLUDED (${purchaseInvoice.items.length}):',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: hintColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ...purchaseInvoice.items.take(3).map((it) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '• ${it.description}${it.material.isNotEmpty ? " (${it.material})" : ""} × ${it.qty == it.qty.roundToDouble() ? it.qty.toInt() : it.qty} ${it.unit}',
                                        style: TextStyle(fontSize: 11, color: priText),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      _formatCurrency(it.amount),
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: priText),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            if (purchaseInvoice.items.length > 3)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: TextWidget(
                                  text: '+ ${purchaseInvoice.items.length - 3} more item(s)...',
                                  fontsize: 10,
                                  color: pri,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Bottom Totals Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextWidget(
                            text: 'Taxable: ${_formatCurrency(purchaseInvoice.subTotal)}  |  GST: ${_formatCurrency(purchaseInvoice.taxAmount)}  |  Paid: ${_formatCurrency(purchaseInvoice.advanceAmount)}',
                            fontsize: 11,
                            color: secText,
                          ),
                          Row(
                            children: [
                              TextWidget(text: 'Grand Total: ', fontsize: 12, fontWeight: bold, color: secText),
                              TextWidget(text: _formatCurrency(purchaseInvoice.totalAmount), fontsize: 13, fontWeight: bold, color: pri),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMetricTile(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: lightBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(text: label, fontsize: 9.5, color: secText),
                  TextWidget(text: value, fontsize: 12, fontWeight: bold, color: priText, oflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.manage_search_rounded, size: 54, color: hintColor),
          const SizedBox(height: 12),
          TextWidget(text: 'Select a customer to view purchaseInvoice invoice history', fontsize: 14, fontWeight: bold, color: priText),
          const SizedBox(height: 4),
          TextWidget(text: 'Past purchaseInvoice invoices, advance payments & status will appear here', fontsize: 12, color: secText),
        ],
      ),
    );
  }
}
