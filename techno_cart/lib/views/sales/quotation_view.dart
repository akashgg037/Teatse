import 'package:flutter/material.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/quotation_model.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/quotation_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/views/sales/create_quotation_view.dart';
import 'package:techno_cart/views/sales/quotation_history_dialog.dart';
import 'package:techno_cart/views/sales/create_proforma_invoice_view.dart';
import 'package:techno_cart/views/sales/create_sales_invoice_view.dart';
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

class QuotationView extends StatefulWidget {
  const QuotationView({super.key});

  @override
  State<QuotationView> createState() => _QuotationViewState();
}

class _QuotationViewState extends State<QuotationView> {
  List<QuotationModel> _all = [];
  List<QuotationModel> _filtered = [];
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
      final quotes = await QuotationService.getQuotations();
      final customers = await CustomerService.getCustomers();
      if (mounted) {
        setState(() {
          _all = quotes;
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
            item.quoteNo.toLowerCase().contains(q) ||
            item.partyName.toLowerCase().contains(q) ||
            (item.partyGst ?? '').toLowerCase().contains(q);
        return matchesQuery;
      }).toList();
    });
  }

  double get _totalQuoteValue => _all.fold(0.0, (sum, i) => sum + i.totalAmount);

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Quotation',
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
            title: 'Total Quotations',
            value: '${_all.length}',
            subtitle: 'Active quotations',
            icon: Icons.receipt_rounded,
            color: pri,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _kpiCard(
            title: 'Total Value',
            value: _formatCurrency(_totalQuoteValue),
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
                  text: 'Manage customer price estimates, validity & conversions',
                  fontsize: bodySmall,
                  color: secText,
                ),
              ),
              const SizedBox(width: 16),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: _showCustomerHistoryDialog,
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
                    onPressed: () => _showCreateEditDialog(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: pri,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 2,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Create Quotation', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
              text: 'Manage customer price estimates, validity & conversions',
              fontsize: bodySmall,
              color: secText,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _showCustomerHistoryDialog,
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
                  onPressed: () => _showCreateEditDialog(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pri,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 2,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Create Quotation', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
            hintText: 'Search by Quote No, Party Name, GST...',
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
            Icon(Icons.request_quote_outlined, size: 48, color: hintColor),
            const SizedBox(height: 12),
            TextWidget(text: 'No Quotations Found', fontsize: bodyLarge, fontWeight: bold, color: priText),
            const SizedBox(height: 4),
            TextWidget(text: 'Create a new quotation to get started', fontsize: bodySmall, color: secText),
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
            child: Row(
              children: const [
                Expanded(flex: 3, child: Text('QUOTE NO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                Expanded(flex: 4, child: Text('PARTY / CLIENT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                Expanded(flex: 2, child: Text('DATE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                Expanded(flex: 2, child: Text('ITEMS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
                Expanded(flex: 3, child: Text('AMOUNT (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF6B7280)))),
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
                    // Quote No
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          Icon(Icons.description_outlined, size: 16, color: pri),
                          const SizedBox(width: 6),
                          TextWidget(text: item.quoteNo, fontsize: bodySmall, fontWeight: bold, color: priText),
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
                          TextWidget(text: _formatDate(item.quoteDate), fontsize: 11, color: priText),
                          if (item.validUntil != null)
                            TextWidget(text: 'Valid: ${_formatDate(item.validUntil!)}', fontsize: 10, color: hintColor),
                        ],
                      ),
                    ),
                    // Items Count
                    Expanded(
                      flex: 2,
                      child: TextWidget(text: '${item.items.length} item(s)', fontsize: 11, color: secText),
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
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            onSelected: (val) async {
                              if (val == 'edit') {
                                _showCreateEditDialog(quotation: item);
                              } else if (val == 'convert_proforma') {
                                _convertToProforma(item);
                              } else if (val == 'convert_sales') {
                                _convertToSalesInvoice(item);
                              }
                            },
                            itemBuilder: (ctx) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit Quotation', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFF1F2937))),
                              ),
                              const PopupMenuDivider(height: 1),
                              const PopupMenuItem(
                                value: 'convert_proforma',
                                child: Text('Convert to Proforma', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFF1F2937))),
                              ),
                              const PopupMenuItem(
                                value: 'convert_sales',
                                child: Text('Convert to Sales Invoice', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFF1F2937))),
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

  // ── Create / Edit Page Navigation ──────────────────────────────────────────
  void _showCreateEditDialog({QuotationModel? quotation}) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreateQuotationView(existingQuotation: quotation)),
    ).then((_) => _loadData());
  }

  void _convertToProforma(QuotationModel quotation) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreateProformaInvoiceView(fromQuotation: quotation)),
    );
  }

  void _convertToSalesInvoice(QuotationModel quotation) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreateSalesInvoiceView(fromQuotation: quotation)),
    );
  }

  // ── Customer Quotation History Dialog ──────────────────────────────────────
  void _showCustomerHistoryDialog() {
    showDialog(
      context: context,
      builder: (_) => QuotationHistoryDialog(
        allQuotations: _all,
        allCustomers: _customers,
        onRefreshNeeded: _loadData,
      ),
    );
  }

  void _confirmDelete(QuotationModel quote) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Quotation'),
        content: Text('Are you sure you want to delete quote ${quote.quoteNo}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(context);
              await QuotationService.deleteQuotation(quote.id!);
              _loadData();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

// ── Create & Edit Quotation Form Modal ───────────────────────────────────────
class _QuotationFormDialog extends StatefulWidget {
  final QuotationModel? quotation;
  final List<CustomerModel> customers;
  final VoidCallback onSaved;

  const _QuotationFormDialog({
    this.quotation,
    required this.customers,
    required this.onSaved,
  });

  @override
  State<_QuotationFormDialog> createState() => _QuotationFormDialogState();
}

class _QuotationFormDialogState extends State<_QuotationFormDialog> {
  final _formKey = GlobalKey<FormState>();
  CustomerModel? _selectedCustomer;
  final _partyNameCtrl = TextEditingController();
  final _gstCtrl = TextEditingController();
  final _panCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _termsCtrl = TextEditingController(text: '1. Quotation validity 30 days.\n2. 50% advance along with order.\n3. Taxes as applicable.');
  final _notesCtrl = TextEditingController();

  DateTime _quoteDate = DateTime.now();
  DateTime _validUntil = DateTime.now().add(const Duration(days: 30));
  String _status = 'Draft';
  List<QuotationItem> _items = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.quotation != null) {
      final q = widget.quotation!;
      _partyNameCtrl.text = q.partyName;
      _gstCtrl.text = q.partyGst ?? '';
      _panCtrl.text = q.partyPan ?? '';
      _addressCtrl.text = q.partyAddress ?? '';
      _mobileCtrl.text = q.partyMobile ?? '';
      _emailCtrl.text = q.partyEmail ?? '';
      _termsCtrl.text = q.termsAndConditions ?? '';
      _notesCtrl.text = q.notes ?? '';
      _quoteDate = q.quoteDate;
      _validUntil = q.validUntil ?? DateTime.now().add(const Duration(days: 30));
      _status = q.status;
      _items = List.from(q.items);
    } else {
      _items = [
        QuotationItem(description: '', qty: 1, unit: 'PCS', rate: 0, gstPercent: 18),
      ];
    }
  }

  void _recalculate() {
    setState(() {
      for (var item in _items) {
        final base = item.qty * item.rate;
        item.taxAmount = (base * item.gstPercent) / 100;
        item.amount = base + item.taxAmount;
      }
    });
  }

  double get _subTotal => _items.fold(0.0, (sum, i) => sum + (i.qty * i.rate));
  double get _taxAmount => _items.fold(0.0, (sum, i) => sum + i.taxAmount);
  double get _totalAmount => _items.fold(0.0, (sum, i) => sum + i.amount);

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty || _items.any((i) => i.description.trim().isEmpty || i.qty <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please provide valid item descriptions and quantities.')),
      );
      return;
    }

    setState(() => _saving = true);
    _recalculate();

    final model = QuotationModel(
      id: widget.quotation?.id,
      quoteNo: widget.quotation?.quoteNo ?? '',
      partyId: _selectedCustomer?.customerId ?? widget.quotation?.partyId,
      partyName: _partyNameCtrl.text.trim(),
      partyGst: _gstCtrl.text.trim(),
      partyPan: _panCtrl.text.trim(),
      partyAddress: _addressCtrl.text.trim(),
      partyMobile: _mobileCtrl.text.trim(),
      partyEmail: _emailCtrl.text.trim(),
      quoteDate: _quoteDate,
      validUntil: _validUntil,
      items: _items,
      subTotal: _subTotal,
      taxAmount: _taxAmount,
      totalAmount: _totalAmount,
      status: _status,
      termsAndConditions: _termsCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
    );

    try {
      if (widget.quotation == null) {
        await QuotationService.createQuotation(model);
      } else {
        await QuotationService.updateQuotation(widget.quotation!.id!, model.toJson());
      }
      if (mounted) {
        Navigator.pop(context);
        widget.onSaved();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving quotation: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        width: 850,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: priBg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 30, offset: const Offset(0, 10))],
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextWidget(
                      text: widget.quotation == null ? 'Create New Quotation' : 'Edit Quotation (${widget.quotation!.quoteNo})',
                      fontsize: headlineSmall,
                      fontWeight: bold,
                      color: priText,
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Divider(color: borderColor, height: 24),

                // Party Select & Auto-Fill
                TextWidget(text: 'Party / Client Details', fontsize: bodyMedium, fontWeight: bold, color: pri),
                const SizedBox(height: 12),

                // Party Dropdown
                DropdownButtonFormField<CustomerModel>(
                  value: _selectedCustomer,
                  decoration: InputDecoration(
                    labelText: 'Select Registered Party',
                    prefixIcon: const Icon(Icons.business_rounded, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: widget.customers
                      .map((c) => DropdownMenuItem(value: c, child: Text(c.name, style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (c) {
                    if (c != null) {
                      setState(() {
                        _selectedCustomer = c;
                        _partyNameCtrl.text = c.name;
                        _gstCtrl.text = c.gstNumber ?? '';
                        _panCtrl.text = c.panNumber ?? '';
                        _addressCtrl.text = c.address ?? '';
                        _mobileCtrl.text = c.mobile;
                        _emailCtrl.text = c.email ?? '';
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),

                // Party Name + GST + PAN Row
                Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: TextFormField(
                        controller: _partyNameCtrl,
                        decoration: InputDecoration(labelText: 'Party / Company Name *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _gstCtrl,
                        decoration: InputDecoration(labelText: 'GST Number', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _panCtrl,
                        decoration: InputDecoration(labelText: 'PAN Number', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Address + Mobile + Status Row
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: TextFormField(
                        controller: _addressCtrl,
                        decoration: InputDecoration(labelText: 'Address', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _mobileCtrl,
                        decoration: InputDecoration(labelText: 'Mobile Number', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        value: _status,
                        decoration: InputDecoration(labelText: 'Status', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                        items: ['Draft', 'Sent', 'Accepted', 'Expired', 'Converted']
                            .map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 12))))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _status = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Line Items Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextWidget(text: 'Quotation Line Items', fontsize: bodyMedium, fontWeight: bold, color: pri),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _items.add(QuotationItem(description: '', qty: 1, unit: 'PCS', rate: 0, gstPercent: 18));
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri.withOpacity(0.1),
                        foregroundColor: pri,
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Item', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Line Items Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: lightBg, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: const [
                      Expanded(flex: 4, child: Text('Description *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      SizedBox(width: 6),
                      Expanded(flex: 2, child: Text('HSN', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      SizedBox(width: 6),
                      Expanded(flex: 2, child: Text('Qty *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      SizedBox(width: 6),
                      Expanded(flex: 2, child: Text('Unit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      SizedBox(width: 6),
                      Expanded(flex: 2, child: Text('Rate (₹) *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      SizedBox(width: 6),
                      Expanded(flex: 2, child: Text('GST %', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      SizedBox(width: 6),
                      Expanded(flex: 2, child: Text('Total (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                      SizedBox(width: 32),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // Line Items Rows
                ..._items.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final item = entry.value;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Description
                        Expanded(
                          flex: 4,
                          child: TextFormField(
                            initialValue: item.description,
                            decoration: InputDecoration(
                              hintText: 'Item / Service',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: (v) => item.description = v,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // HSN
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            initialValue: item.hsn,
                            decoration: InputDecoration(
                              hintText: 'HSN',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: (v) => item.hsn = v,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Qty
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            initialValue: item.qty.toString(),
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: (v) {
                              item.qty = double.tryParse(v) ?? 1;
                              _recalculate();
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Unit
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            initialValue: item.unit,
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: (v) => item.unit = v,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Rate
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            initialValue: item.rate.toString(),
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: (v) {
                              item.rate = double.tryParse(v) ?? 0;
                              _recalculate();
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        // GST
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            initialValue: item.gstPercent.toString(),
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: (v) {
                              item.gstPercent = double.tryParse(v) ?? 18;
                              _recalculate();
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Amount
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                            decoration: BoxDecoration(
                              color: lightBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderColor),
                            ),
                            child: Text(
                              _formatCurrency((item.qty * item.rate) * (1 + item.gstPercent / 100)),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        // Delete Button
                        SizedBox(
                          width: 32,
                          child: IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            onPressed: _items.length > 1
                                ? () {
                                    setState(() => _items.removeAt(idx));
                                    _recalculate();
                                  }
                                : null,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 16),

                // Calculation Summary
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: lightBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: borderColor)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Subtotal: ${_formatCurrency(_subTotal)}', fontsize: 12, fontWeight: semiBold, color: priText),
                          TextWidget(text: 'Total GST: ${_formatCurrency(_taxAmount)}', fontsize: 12, color: secText),
                        ],
                      ),
                      TextWidget(
                        text: 'Grand Total: ${_formatCurrency(_totalAmount)}',
                        fontsize: bodyLarge,
                        fontWeight: bold,
                        color: pri,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Terms & Notes
                TextFormField(
                  controller: _termsCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Terms & Conditions',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 24),

                // Submit Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: _saving ? null : _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: _saving
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(widget.quotation == null ? 'Save Quotation' : 'Update Quotation', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
