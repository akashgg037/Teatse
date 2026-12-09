import 'package:flutter/material.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/delivery_challan_model.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/delivery_challan_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/views/sales/create_delivery_challan_view.dart';
import 'package:techno_cart/views/sales/delivery_challan_history_dialog.dart';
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

class DeliveryChallanListView extends StatefulWidget {
  const DeliveryChallanListView({super.key});

  @override
  State<DeliveryChallanListView> createState() => _DeliveryChallanListViewState();
}

class _DeliveryChallanListViewState extends State<DeliveryChallanListView> {
  List<DeliveryChallanModel> _all = [];
  List<DeliveryChallanModel> _filtered = [];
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
      final challans = await DeliveryChallanService.getDeliveryChallans();
      final customers = await CustomerService.getCustomers();
      if (mounted) {
        setState(() {
          _all = challans;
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
            item.challanNo.toLowerCase().contains(q) ||
            item.partyName.toLowerCase().contains(q) ||
            (item.orderNo ?? '').toLowerCase().contains(q) ||
            (item.poNo ?? '').toLowerCase().contains(q) ||
            (item.partyGst ?? '').toLowerCase().contains(q);
        return matchesQuery;
      }).toList();
    });
  }

  double get _totalQuantity => _all.fold(0.0, (s, c) => s + c.items.fold(0.0, (isum, i) => isum + i.qty));

  void _navigateToCreate({DeliveryChallanModel? existing, bool readOnlyPreview = false}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateDeliveryChallanView(
          existingChallan: existing,
          readOnlyPreview: readOnlyPreview,
        ),
      ),
    ).then((val) {
      if (val == true) _loadData();
    });
  }

  void _confirmDelete(DeliveryChallanModel item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Delivery Challan'),
        content: Text('Are you sure you want to delete Delivery Challan ${item.challanNo}? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: error, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              if (item.id != null) {
                final ok = await DeliveryChallanService.deleteDeliveryChallan(item.id!);
                if (ok && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Delivery Challan ${item.challanNo} deleted successfully'), backgroundColor: success),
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

  void _showHistoryDialog() {
    showDialog(
      context: context,
      builder: (_) => DeliveryChallanHistoryDialog(
        allDeliveryChallans: _all,
        allCustomers: _customers,
        onRefreshNeeded: _loadData,
      ),
    );
  }

  double get _totalChallanValue => _all.fold(0.0, (sum, i) => sum + i.totalAmount);
  int get _dispatchedCount => _all.where((i) => i.status == 'Dispatched').length;
  int get _deliveredCount => _all.where((i) => i.status == 'Delivered').length;

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Delivery Challan',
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

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextWidget(
          text: 'Manage consignment notes, dispatches, transporter details, and deliveries',
          fontsize: bodySmall,
          color: secText,
        ),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _showHistoryDialog,
              icon: const Icon(Icons.history_rounded, size: 20),
              label: const Text('View History'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: () => _navigateToCreate(),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('New Delivery Challan'),
              style: ElevatedButton.styleFrom(
                backgroundColor: pri,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiCards() {
    return Row(
      children: [
        Expanded(
          child: _kpiCard(
            title: 'Total Challans',
            value: '${_all.length}',
            subtitle: 'All delivery records',
            icon: Icons.receipt_long_rounded,
            color: pri,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _kpiCard(
            title: 'Total Items Dispatched',
            value: _totalQuantity.toStringAsFixed(_totalQuantity.truncateToDouble() == _totalQuantity ? 0 : 2),
            subtitle: 'Cumulative consignment units',
            icon: Icons.inventory_2_rounded,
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextWidget(text: title, fontsize: bodySmall, color: secText),
                const SizedBox(height: 4),
                TextWidget(text: value, fontsize: headlineMedium, fontWeight: bold, color: priText),
                const SizedBox(height: 2),
                TextWidget(text: subtitle, fontsize: 11, color: secText),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterAndSearch() {
    return SizedBox(
      height: 46,
      child: TextField(
        controller: _searchCtrl,
        decoration: InputDecoration(
          hintText: 'Search by Challan No, Party Name, Order No, PO No...',
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(icon: const Icon(Icons.clear_rounded, size: 18), onPressed: () => _searchCtrl.clear())
              : null,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          filled: true,
          fillColor: priBg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: pri, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildTableCard() {
    if (_loading) {
      return const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
    }

    if (_filtered.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(48),
        decoration: BoxDecoration(
          color: priBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            Icon(Icons.inventory_2_outlined, size: 48, color: hintColor),
            const SizedBox(height: 16),
            TextWidget(
              text: _searchCtrl.text.isNotEmpty ? 'No delivery challans match your search' : 'No Delivery Challans created yet',
              fontsize: titleMedium,
              fontWeight: bold,
              color: priText,
            ),
            const SizedBox(height: 8),
            TextWidget(
              text: 'Click "+ New Delivery Challan" to issue your first delivery challan',
              fontsize: bodySmall,
              color: secText,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Table Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: const [
              Expanded(
                flex: 2,
                child: Text('Challan No', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
              ),
              Expanded(
                flex: 2,
                child: Text('Date', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
              ),
              Expanded(
                flex: 4,
                child: Text('Party / Customer', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
              ),
              Expanded(
                flex: 2,
                child: Text('Items Qty', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
              ),
              SizedBox(
                width: 120,
                child: Text('Actions', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),

        // Table Rows
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _filtered.length,
          separatorBuilder: (_, __) => const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),
          itemBuilder: (context, idx) {
            final item = _filtered[idx];
            final totalQty = item.items.fold(0.0, (s, i) => s + i.qty);

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  // 1. Challan No (Green Badge Chip)
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F4EA),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.challanNo,
                          style: const TextStyle(
                            color: Color(0xFF0F9D58),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 2. Date
                  Expanded(
                    flex: 2,
                    child: Text(
                      _formatDate(item.challanDate),
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF374151),
                      ),
                    ),
                  ),

                  // 3. Party / Customer
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          item.partyName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Color(0xFF111827),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (item.partyGst != null && item.partyGst!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'GST: ${item.partyGst}',
                            style: TextStyle(fontSize: 11, color: secText),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // 4. Items Qty
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${totalQty.toStringAsFixed(totalQty.truncateToDouble() == totalQty ? 0 : 2)} items',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ),

                  // 5. Actions
                  SizedBox(
                    width: 120,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.visibility_outlined, size: 20, color: Color(0xFF64748B)),
                          tooltip: 'Preview & Print',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          onPressed: () => _navigateToCreate(existing: item, readOnlyPreview: true),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: Icon(Icons.edit_outlined, size: 20, color: pri),
                          tooltip: 'Edit',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          onPressed: () => _navigateToCreate(existing: item),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: Icon(Icons.delete_outline_rounded, size: 20, color: error),
                          tooltip: 'Delete',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          onPressed: () => _confirmDelete(item),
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
    );
  }
}
