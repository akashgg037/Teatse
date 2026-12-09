import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/purchase_invoice_model.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/purchase_invoice_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/views/purchases/create_purchase_invoice_view.dart';
import 'package:techno_cart/views/purchases/purchase_invoice_history_dialog.dart';
import 'package:techno_cart/views/sales/create_debit_note_view.dart';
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

class PurchaseInvoiceView extends StatefulWidget {
  const PurchaseInvoiceView({super.key});

  @override
  State<PurchaseInvoiceView> createState() => _PurchaseInvoiceViewState();
}

class _PurchaseInvoiceViewState extends State<PurchaseInvoiceView> {
  List<PurchaseInvoiceModel> _all = [];
  List<PurchaseInvoiceModel> _filtered = [];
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
      final invoices = await PurchaseInvoiceService.getPurchaseInvoices();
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
            item.invoiceNo.toLowerCase().contains(q) ||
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

  void _navigateToCreate({PurchaseInvoiceModel? existing, bool readOnlyPreview = false}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreatePurchaseInvoiceView(
          existingInvoice: existing,
          readOnlyPreview: readOnlyPreview,
        ),
      ),
    ).then((val) {
      if (val == true) _loadData();
    });
  }

  void _navigateToConvertToDebitNote(PurchaseInvoiceModel item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateDebitNoteView(
          fromPurchaseInvoice: item,
        ),
      ),
    );
  }

  void _confirmDelete(PurchaseInvoiceModel item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Purchase Invoice'),
        content: Text('Are you sure you want to delete Purchase Invoice ${item.invoiceNo}? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              if (item.id != null) {
                final ok = await PurchaseInvoiceService.deletePurchaseInvoice(item.id!);
                if (ok && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Purchase Invoice ${item.invoiceNo} deleted successfully'), backgroundColor: success),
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

  void _showPurchaseInvoiceHistoryDialog() {
    showDialog(
      context: context,
      builder: (_) => PurchaseInvoiceHistoryDialog(
        allPurchaseInvoices: _all,
        allCustomers: _customers,
        onRefreshNeeded: _loadData,
      ),
    );
  }

  double get _totalPiValue => _all.fold(0.0, (sum, i) => sum + i.totalAmount);

  @override
  Widget build(BuildContext context) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    return AppShell(
      pageTitle: 'Purchase Invoice',
      userName: ApiService.username ?? 'Admin User',
      userRole: ApiService.userRole ?? 'admin',
      selectedIndex: 2,
      hideBackButton: true,
      child: RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(isMobile ? 16 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(isMobile),
              const SizedBox(height: 16),
              _buildKpiCards(isMobile),
              const SizedBox(height: 16),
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
  Widget _buildKpiCards(bool isMobile) {
    return Row(
      children: [
        Expanded(
          child: _kpiCard(
            title: 'Total Invoices',
            value: '${_all.length}',
            subtitle: 'Active purchase invoices',
            icon: Icons.receipt_long_rounded,
            color: pri,
            isMobile: isMobile,
          ),
        ),
        SizedBox(width: isMobile ? 10 : 16),
        Expanded(
          child: _kpiCard(
            title: 'Total Purchase Value',
            value: _formatCurrency(_totalPiValue),
            subtitle: 'Gross estimated value',
            icon: Icons.account_balance_wallet_rounded,
            color: Colors.teal,
            isMobile: isMobile,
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
    bool isMobile = false,
  }) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextWidget(
                  text: title,
                  fontsize: isMobile ? 11 : bodySmall,
                  color: secText,
                  oflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: isMobile ? 14 : 16, color: color),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 6 : 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: TextWidget(
              text: value,
              fontsize: isMobile ? 18 : titleLarge,
              fontWeight: bold,
              color: priText,
            ),
          ),
          const SizedBox(height: 4),
          TextWidget(
            text: subtitle,
            fontsize: isMobile ? 10 : 11,
            color: hintColor,
            oflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ── Header Section ────────────────────────────────────────────────────────
  Widget _buildHeader(bool isMobile) {
    if (!isMobile) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: TextWidget(
              text: 'Log raw materials purchases, supplier bills & inventory additions',
              fontsize: bodySmall,
              color: secText,
            ),
          ),
          const SizedBox(width: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/inventory/purchase-history'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.teal.shade800,
                  side: BorderSide(color: Colors.teal.shade800.withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.assignment_rounded, size: 18),
                label: const Text('Purchase History', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
                label: const Text('Create Purchase Invoice', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
          text: 'Log raw materials purchases, supplier bills & inventory additions',
          fontsize: 12,
          color: secText,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/inventory/purchase-history'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.teal.shade800,
                  side: BorderSide(color: Colors.teal.shade800.withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.assignment_rounded, size: 15),
                label: const Text(
                  'History',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => _navigateToCreate(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: pri,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 2,
                ),
                icon: const Icon(Icons.add_rounded, size: 15),
                label: const Text(
                  'Create Invoice',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ],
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
            hintText: 'Search by Invoice No, Party Name, GST...',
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
            TextWidget(text: 'No Purchase Invoices Found', fontsize: bodyLarge, fontWeight: bold, color: priText),
            const SizedBox(height: 4),
            TextWidget(text: 'Create a new Purchase Invoice / Supplier Bill', fontsize: bodySmall, color: secText),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return Column(
            children: _filtered.map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: priBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.receipt_long_rounded, size: 16, color: pri),
                            const SizedBox(width: 6),
                            TextWidget(text: item.invoiceNo, fontsize: bodySmall, fontWeight: bold, color: priText),
                          ],
                        ),
                        TextWidget(text: _formatCurrency(item.totalAmount), fontsize: bodyMedium, fontWeight: bold, color: pri),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextWidget(text: item.partyName, fontsize: bodySmall, fontWeight: semiBold, color: priText, oflow: TextOverflow.ellipsis),
                    if (item.partyGst != null && item.partyGst!.isNotEmpty)
                      TextWidget(text: 'GST: ${item.partyGst}', fontsize: 10, color: hintColor),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextWidget(text: 'Date: ${_formatDate(item.invoiceDate)}', fontsize: 11, color: secText),
                        if (item.dueDate != null)
                          TextWidget(text: 'Due: ${_formatDate(item.dueDate!)}', fontsize: 11, color: hintColor),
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
                            } else if (val == 'convert_debit_note') {
                              _navigateToConvertToDebitNote(item);
                            } else if (val == 'delete') {
                              _confirmDelete(item);
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 16, color: Color(0xFF475569)),
                                  SizedBox(width: 8),
                                  Text('Edit PurchaseInvoice', style: TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'convert_debit_note',
                              child: Row(
                                children: [
                                  Icon(Icons.swap_horiz_rounded, size: 16, color: Color(0xFF475569)),
                                  SizedBox(width: 8),
                                  Text('Convert to Debit Note', style: TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                            const PopupMenuDivider(),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline_rounded, size: 16, color: Colors.red),
                                  SizedBox(width: 8),
                                  Text('Delete', style: TextStyle(fontSize: 12, color: Colors.red)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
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
                    Expanded(flex: 2, child: Text('BILL NO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                    Expanded(flex: 3, child: Text('PARTY / CLIENT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                    Expanded(flex: 2, child: Text('DATE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                    Expanded(flex: 2, child: Text('TOTAL (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                    SizedBox(width: 60, child: Text('ACTIONS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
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
                        // Invoice No
                        Expanded(
                          flex: 2,
                          child: Row(
                            children: [
                              Icon(Icons.receipt_long_rounded, size: 16, color: pri),
                              const SizedBox(width: 6),
                              TextWidget(text: item.invoiceNo, fontsize: bodySmall, fontWeight: bold, color: priText),
                            ],
                          ),
                        ),
                        // Party
                        Expanded(
                          flex: 3,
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
                              TextWidget(text: _formatDate(item.invoiceDate), fontsize: 11, color: priText),
                              if (item.dueDate != null)
                                TextWidget(text: 'Due: ${_formatDate(item.dueDate!)}', fontsize: 10, color: hintColor),
                            ],
                          ),
                        ),
                        // Total Amount
                        Expanded(
                          flex: 2,
                          child: TextWidget(text: _formatCurrency(item.totalAmount), fontsize: bodySmall, fontWeight: bold, color: priText),
                        ),
                        // Actions
                        SizedBox(
                          width: 60,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: PopupMenuButton<String>(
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
                                } else if (val == 'convert_debit_note') {
                                  _navigateToConvertToDebitNote(item);
                                } else if (val == 'delete') {
                                  _confirmDelete(item);
                                }
                              },
                              itemBuilder: (ctx) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Row(
                                    children: [
                                      Icon(Icons.edit_outlined, size: 16, color: Color(0xFF475569)),
                                      SizedBox(width: 8),
                                      Text('Edit PurchaseInvoice', style: TextStyle(fontSize: 12)),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'convert_debit_note',
                                  child: Row(
                                    children: [
                                      Icon(Icons.swap_horiz_rounded, size: 16, color: Color(0xFF475569)),
                                      SizedBox(width: 8),
                                      Text('Convert to Debit Note', style: TextStyle(fontSize: 12)),
                                    ],
                                  ),
                                ),
                                const PopupMenuDivider(),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      Icon(Icons.delete_outline_rounded, size: 16, color: Colors.red),
                                      SizedBox(width: 8),
                                      Text('Delete', style: TextStyle(fontSize: 12, color: Colors.red)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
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
      },
    );
  }
}
