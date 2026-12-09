import 'package:flutter/material.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/delivery_challan_model.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/views/sales/create_delivery_challan_view.dart';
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

class CustomerDeliveryChallanHistoryGroup {
  final String partyName;
  final String? partyId;
  final String? partyGst;
  final String? partyMobile;
  final String? partyAddress;
  final List<DeliveryChallanModel> challans;

  CustomerDeliveryChallanHistoryGroup({
    required this.partyName,
    this.partyId,
    this.partyGst,
    this.partyMobile,
    this.partyAddress,
    required this.challans,
  });

  double get totalValue => challans.fold(0.0, (s, p) => s + p.totalAmount);
}

class DeliveryChallanHistoryDialog extends StatefulWidget {
  final List<DeliveryChallanModel> allDeliveryChallans;
  final List<CustomerModel> allCustomers;
  final VoidCallback onRefreshNeeded;

  const DeliveryChallanHistoryDialog({
    super.key,
    required this.allDeliveryChallans,
    required this.allCustomers,
    required this.onRefreshNeeded,
  });

  @override
  State<DeliveryChallanHistoryDialog> createState() => _DeliveryChallanHistoryDialogState();
}

class _DeliveryChallanHistoryDialogState extends State<DeliveryChallanHistoryDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<CustomerDeliveryChallanHistoryGroup> _groups = [];
  List<CustomerDeliveryChallanHistoryGroup> _filteredGroups = [];
  CustomerDeliveryChallanHistoryGroup? _selectedGroup;
  bool _isDialogLoading = true;

  @override
  void initState() {
    super.initState();
    _buildGroups();
    _searchCtrl.addListener(_onSearchChanged);
    
    // Simulate loading for better UX
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        setState(() {
          _isDialogLoading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _buildGroups() {
    final Map<String, List<DeliveryChallanModel>> grouped = {};
    for (final challan in widget.allDeliveryChallans) {
      final key = challan.partyName.trim();
      grouped.putIfAbsent(key, () => []).add(challan);
    }

    _groups = grouped.entries.map((e) {
      final list = e.value;
      final first = list.first;
      return CustomerDeliveryChallanHistoryGroup(
        partyName: e.key,
        partyId: first.partyId,
        partyGst: first.partyGst,
        partyMobile: first.partyMobile,
        partyAddress: first.partyAddress,
        challans: list,
      );
    }).toList();

    _groups.sort((a, b) => b.totalValue.compareTo(a.totalValue));
    _filteredGroups = _groups;
    if (_groups.isNotEmpty) {
      _selectedGroup = _groups.first;
    }
  }

  void _onSearchChanged() {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() => _filteredGroups = _groups);
      return;
    }

    setState(() {
      _filteredGroups = _groups.where((g) {
        final matchesName = g.partyName.toLowerCase().contains(q);
        final matchesGst = (g.partyGst ?? '').toLowerCase().contains(q);
        final matchesMobile = (g.partyMobile ?? '').toLowerCase().contains(q);
        final matchesChallan = g.challans.any((p) =>
            p.challanNo.toLowerCase().contains(q) ||
            (p.orderNo ?? '').toLowerCase().contains(q) ||
            (p.poNo ?? '').toLowerCase().contains(q));
        return matchesName || matchesGst || matchesMobile || matchesChallan;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      backgroundColor: Colors.transparent,
      child: Container(
        width: MediaQuery.of(context).size.width * 0.92,
        height: MediaQuery.of(context).size.height * 0.90,
        decoration: BoxDecoration(
          color: priBg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.25),
              blurRadius: 30,
              offset: const Offset(0, 10),
            )
          ],
        ),
        child: Column(
          children: [
            // Top Header Bar
            _buildDialogHeader(),
            const Divider(height: 1, color: borderColor),

            // Main Split-Pane Content
            Expanded(
              child: _isDialogLoading
                  ? Center(child: CircularProgressIndicator(color: pri))
                  : Row(
                      children: [
                        // Left Pane: Customer List
                        SizedBox(
                          width: 340,
                          child: _buildCustomerListPane(),
                        ),
                        const VerticalDivider(width: 1, color: borderColor),

                        // Right Pane: Challan History Details
                        Expanded(
                          child: _selectedGroup == null
                              ? _buildEmptyState()
                              : _buildHistoryDetailPane(_selectedGroup!),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogHeader() {
    final totalChallans = widget.allDeliveryChallans.length;
    final totalValue = widget.allDeliveryChallans.fold(0.0, (s, p) => s + p.totalAmount);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: lightBg,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: pri.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.local_shipping_rounded, color: pri, size: 24),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(
                text: 'Delivery Challan Records & History',
                fontsize: titleMedium,
                fontWeight: bold,
                color: priText,
              ),
              const SizedBox(height: 2),
              TextWidget(
                text: '$totalChallans total challans recorded  ·  Overall Value: ${_formatCurrency(totalValue)}',
                fontsize: bodySmall,
                color: secText,
              ),
            ],
          ),
          const Spacer(),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.close_rounded, color: secText),
            splashRadius: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerListPane() {
    return Container(
      color: lightBg.withOpacity(0.5),
      child: Column(
        children: [
          // Search Box
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search Party, Challan, Order, PO...',
                hintStyle: TextStyle(fontSize: bodySmall, color: secText),
                prefixIcon: Icon(Icons.search_rounded, size: 20, color: secText),
                filled: true,
                fillColor: priBg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: borderColor),
                ),
              ),
            ),
          ),

          // Parties List
          Expanded(
            child: _filteredGroups.isEmpty
                ? Center(
                    child: TextWidget(
                      text: 'No matching records',
                      fontsize: bodyMedium,
                      color: secText,
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    itemCount: _filteredGroups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final group = _filteredGroups[index];
                      final isSelected = _selectedGroup?.partyName == group.partyName;

                      return InkWell(
                        onTap: () => setState(() => _selectedGroup = group),
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isSelected ? pri.withOpacity(0.08) : priBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? pri : borderColor,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextWidget(
                                      text: group.partyName,
                                      fontsize: bodyMedium,
                                      fontWeight: bold,
                                      color: isSelected ? pri : priText,
                                      oflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: pri.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: TextWidget(
                                      text: '${group.challans.length} DCs',
                                      fontsize: 11,
                                      fontWeight: semiBold,
                                      color: pri,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              if (group.partyGst != null && group.partyGst!.isNotEmpty)
                                TextWidget(
                                  text: 'GST: ${group.partyGst}',
                                  fontsize: 11,
                                  color: secText,
                                ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  TextWidget(
                                    text: 'Total Value:',
                                    fontsize: 11,
                                    color: secText,
                                  ),
                                  TextWidget(
                                    text: _formatCurrency(group.totalValue),
                                    fontsize: bodySmall,
                                    fontWeight: bold,
                                    color: priText,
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
      ),
    );
  }

  Widget _buildHistoryDetailPane(CustomerDeliveryChallanHistoryGroup group) {
    return Container(
      color: priBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header summary for selected group
          Container(
            padding: const EdgeInsets.all(20),
            color: lightBg.withOpacity(0.4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(
                        text: group.partyName,
                        fontsize: titleMedium,
                        fontWeight: bold,
                        color: priText,
                      ),
                      const SizedBox(height: 4),
                      if (group.partyAddress != null && group.partyAddress!.isNotEmpty)
                        TextWidget(
                          text: group.partyAddress!,
                          fontsize: bodySmall,
                          color: secText,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: borderColor),

          // Challan Items List
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: group.challans.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (context, idx) {
                final challan = group.challans[idx];
                return _buildChallanCard(challan);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryBadge(String label, String count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          TextWidget(text: count, fontsize: bodyMedium, fontWeight: bold, color: color),
          TextWidget(text: label, fontsize: 10, color: secText),
        ],
      ),
    );
  }

  Widget _buildChallanCard(DeliveryChallanModel challan) {
    return Container(
      decoration: BoxDecoration(
        color: lightBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Challan No, Date, Action Buttons
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: TextWidget(
                  text: challan.challanNo,
                  fontsize: bodyMedium,
                  fontWeight: bold,
                  color: pri,
                ),
              ),
              const SizedBox(width: 12),
              TextWidget(
                text: _formatDate(challan.challanDate),
                fontsize: bodySmall,
                color: secText,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Items summary table
          Container(
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: borderColor)),
                  ),
                  child: Row(
                    children: [
                      Expanded(flex: 4, child: TextWidget(text: 'Item & Description', fontsize: 11, fontWeight: bold, color: secText)),
                      Expanded(flex: 2, child: TextWidget(text: 'HSN', fontsize: 11, fontWeight: bold, color: secText)),
                      Expanded(flex: 2, child: TextWidget(text: 'Material', fontsize: 11, fontWeight: bold, color: secText)),
                      Expanded(flex: 2, child: TextWidget(text: 'Drawing No', fontsize: 11, fontWeight: bold, color: secText)),
                      Expanded(flex: 2, child: TextWidget(text: 'Qty & Unit', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.right)),
                    ],
                  ),
                ),
                ...challan.items.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Row(
                        children: [
                          Expanded(flex: 4, child: TextWidget(text: item.description, fontsize: 12, fontWeight: semiBold, color: priText, oflow: TextOverflow.ellipsis)),
                          Expanded(flex: 2, child: TextWidget(text: item.hsn.isEmpty ? '-' : item.hsn, fontsize: 12, color: secText)),
                          Expanded(flex: 2, child: TextWidget(text: item.material.isEmpty ? '-' : item.material, fontsize: 12, color: secText)),
                          Expanded(flex: 2, child: TextWidget(text: item.drawingNo.isEmpty ? '-' : item.drawingNo, fontsize: 12, color: secText)),
                          Expanded(flex: 2, child: TextWidget(text: '${item.qty.toStringAsFixed(item.qty.truncateToDouble() == item.qty ? 0 : 2)} ${item.unit}', fontsize: 12, fontWeight: bold, color: priText, textAlign: TextAlign.right)),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Bottom Summary Line
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(
                text: 'Total Items: ${challan.items.length}',
                fontsize: 11,
                color: secText,
              ),
              Row(
                children: [
                  TextWidget(text: 'Total Dispatched Qty: ', fontsize: bodySmall, color: secText),
                  TextWidget(
                    text: '${challan.items.fold(0.0, (s, i) => s + i.qty).toStringAsFixed(0)} Units',
                    fontsize: bodyMedium,
                    fontWeight: bold,
                    color: pri,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inventory_2_outlined, size: 64, color: secText.withOpacity(0.4)),
          const SizedBox(height: 16),
          TextWidget(
            text: 'Select a customer to view Delivery Challans',
            fontsize: bodyLarge,
            color: secText,
          ),
        ],
      ),
    );
  }
}
