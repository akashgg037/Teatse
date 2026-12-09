import 'package:flutter/material.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/proforma_model.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/proforma_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/views/sales/create_proforma_invoice_view.dart';
import 'package:techno_cart/views/sales/create_sales_invoice_view.dart';
import 'package:techno_cart/views/sales/proforma_history_dialog.dart';
import 'package:techno_cart/widget/app_shell.dart';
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

class ProformaInvoiceView extends StatefulWidget {
  const ProformaInvoiceView({super.key});

  @override
  State<ProformaInvoiceView> createState() => _ProformaInvoiceViewState();
}

class _ProformaInvoiceViewState extends State<ProformaInvoiceView> {
  List<ProformaModel> _all = [];
  List<ProformaModel> _filtered = [];
  List<CustomerModel> _customers = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchCtrl.addListener(_filter);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final invoices = await ProformaService.getProformaInvoices();
      final customers = await CustomerService.getCustomers();
      if (mounted) {
        setState(() {
          _all = invoices;
          _customers = customers;
          _loading = false;
        });
        _filter();
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _filter() {
    final q = _searchCtrl.text.trim().toLowerCase();
    setState(() {
      _filtered = _all.where((item) {
        final matchesQuery = q.isEmpty ||
            item.piNo.toLowerCase().contains(q) ||
            item.partyName.toLowerCase().contains(q) ||
            (item.partyGst ?? '').toLowerCase().contains(q);
        return matchesQuery;
      }).toList();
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

  void _navigateToCreate({ProformaModel? existing, bool readOnlyPreview = false}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateProformaInvoiceView(
          existingInvoice: existing,
          readOnlyPreview: readOnlyPreview,
        ),
      ),
    ).then((val) {
      if (val == true) _loadData();
    });
  }

  void _confirmDelete(ProformaModel item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Proforma Invoice'),
        content: Text('Are you sure you want to delete Proforma Invoice ${item.piNo}? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              if (item.id != null) {
                final ok = await ProformaService.deleteProforma(item.id!);
                if (ok && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Proforma Invoice ${item.piNo} deleted successfully'), backgroundColor: success),
                  );
                  _loadData();
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showProformaHistoryDialog() {
    showDialog(
      context: context,
      builder: (_) => ProformaHistoryDialog(
        allProformas: _all,
        allCustomers: _customers,
        onRefreshNeeded: _loadData,
      ),
    );
  }

  double get _totalPiValue => _all.fold(0.0, (sum, i) => sum + i.totalAmount);

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Proforma Invoice',
      userName: ApiService.username ?? 'Admin User',
      userRole: ApiService.userRole ?? 'admin',
      selectedIndex: 2,
      hideBackButton: true,
      child: RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 20),
              _buildKpiCards(),
              const SizedBox(height: 20),
              _buildFilterAndSearch(),
              const SizedBox(height: 16),
              _buildTableCard(),
            ],
          ),
        ),
      ),
    );
  }

  // ── KPI Metric Cards ───────────────────────────────────────────────────────
  Widget _buildKpiCards() {
    return Row(
      children: [
        Expanded(
          child: _kpiCard(
            title: 'Total Invoices',
            value: '${_all.length}',
            subtitle: 'Active proforma invoices',
            icon: Icons.receipt_long_rounded,
            color: pri,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _kpiCard(
            title: 'Total PI Value',
            value: _formatCurrency(_totalPiValue),
            subtitle: 'Gross estimated value',
            icon: Icons.account_balance_wallet_rounded,
            color: Colors.teal,
          ),
        ),
      ],
    );
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(text: title, fontsize: bodySmall, color: secText),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextWidget(text: value, fontsize: titleLarge, fontWeight: bold, color: priText),
          const SizedBox(height: 4),
          TextWidget(text: subtitle, fontsize: 11, color: hintColor),
        ],
      ),
    );
  }

  // ── Header Section ────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 650) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextWidget(
                  text: 'Pre-shipment billing, advance payment tracking & sales invoice conversion',
                  fontsize: bodySmall,
                  color: secText,
                ),
              ),
              const SizedBox(width: 16),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: _showProformaHistoryDialog,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: pri,
                      side: BorderSide(color: pri.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.history_rounded, size: 18),
                    label: const Text('View History', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () => _navigateToCreate(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: pri,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 2,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Create Proforma', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                ],
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextWidget(
              text: 'Pre-shipment billing, advance payment tracking & sales invoice conversion',
              fontsize: bodySmall,
              color: secText,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _showProformaHistoryDialog,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: pri,
                    side: BorderSide(color: pri.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.history_rounded, size: 18),
                  label: const Text('View History', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ),
                ElevatedButton.icon(
                  onPressed: () => _navigateToCreate(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pri,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 2,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Create Proforma', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  // ── Filters & Search ───────────────────────────────────────────────────────
  Widget _buildFilterAndSearch() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: SizedBox(
        height: 42,
        child: TextField(
          controller: _searchCtrl,
          decoration: InputDecoration(
            hintText: 'Search by PI No, Party Name, GST...',
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(icon: const Icon(Icons.clear_rounded, size: 16), onPressed: () => _searchCtrl.clear())
                : null,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            filled: true,
            fillColor: lightBg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
          ),
        ),
      ),
    );
  }

  // ── Data Table / List ──────────────────────────────────────────────────────
  Widget _buildTableCard() {
    if (_loading) {
      return Container(
        height: 300,
        alignment: Alignment.center,
        child: CircularProgressIndicator(color: pri),
      );
    }

    if (_filtered.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(48),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: priBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            Icon(Icons.receipt_long_outlined, size: 48, color: hintColor),
            const SizedBox(height: 12),
            TextWidget(text: 'No Proforma Invoices Found', fontsize: bodyLarge, fontWeight: bold, color: priText),
            const SizedBox(height: 4),
            TextWidget(text: 'Create a new proforma invoice for advance billing', fontsize: bodySmall, color: secText),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          // Table Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: lightBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              border: Border(bottom: BorderSide(color: borderColor)),
            ),
            child: const Row(
              children: [
                Expanded(flex: 2, child: Text('PI NO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                Expanded(flex: 4, child: Text('PARTY / CLIENT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                Expanded(flex: 2, child: Text('DATE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                Expanded(flex: 3, child: Text('TOTAL (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                SizedBox(width: 90, child: Text('ACTIONS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
              ],
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _filtered.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
            itemBuilder: (context, idx) {
              final item = _filtered[idx];

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    // PI No
                    Expanded(
                      flex: 2,
                      child: Row(
                        children: [
                          Icon(Icons.receipt_long_rounded, size: 16, color: pri),
                          const SizedBox(width: 6),
                          TextWidget(text: item.piNo, fontsize: bodySmall, fontWeight: bold, color: priText),
                        ],
                      ),
                    ),
                    // Party
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: item.partyName, fontsize: bodySmall, fontWeight: semiBold, color: priText, oflow: TextOverflow.ellipsis),
                          if (item.partyGst != null && item.partyGst!.isNotEmpty)
                            TextWidget(text: 'GST: ${item.partyGst}', fontsize: 10, color: hintColor),
                        ],
                      ),
                    ),
                    // Date
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: _formatDate(item.piDate), fontsize: 11, color: priText),
                          if (item.dueDate != null)
                            TextWidget(text: 'Due: ${_formatDate(item.dueDate!)}', fontsize: 10, color: hintColor),
                        ],
                      ),
                    ),
                    // Total Amount
                    Expanded(
                      flex: 3,
                      child: TextWidget(text: _formatCurrency(item.totalAmount), fontsize: bodySmall, fontWeight: bold, color: priText),
                    ),
                    // Actions
                    SizedBox(
                      width: 90,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            onPressed: () => _confirmDelete(item),
                            tooltip: 'Delete',
                          ),
                          PopupMenuButton<String>(
                          color: Colors.white,
                          surfaceTintColor: Colors.transparent,
                          elevation: 4,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                          icon: const Icon(Icons.more_vert_rounded, size: 18, color: Color(0xFF6B7280)),
                          onSelected: (val) async {
                            if (val == 'edit') {
                              _navigateToCreate(existing: item, readOnlyPreview: false);
                            } else if (val == 'delete') {
                              _confirmDelete(item);
                            } else if (val == 'convert') {
                              final res = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CreateSalesInvoiceView(fromProforma: item),
                                ),
                              );
                              if (res == true) {
                                _loadData();
                              }
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'convert',
                              child: Row(
                                children: [
                                  Icon(Icons.transform_rounded, size: 16, color: Color(0xFF475569)),
                                  SizedBox(width: 8),
                                  Text('Convert to Sales Invoice', style: TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                            const PopupMenuDivider(),
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 16, color: Color(0xFF475569)),
                                  SizedBox(width: 8),
                                  Text('Edit Proforma', style: TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
