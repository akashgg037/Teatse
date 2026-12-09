import 'package:flutter/material.dart';
import 'package:techno_cart/models/production_history_model.dart';
import 'package:techno_cart/models/production_item_model.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/production_history_service.dart';
import 'package:techno_cart/services/production_item_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/widget/text_widget.dart';

class SpareHistoryCombinedLog {
  final String orderId;
  final String itemName;
  final String customerName;
  final String operatorName;
  final int qty;
  final String actionType;
  final String remarks;
  final DateTime date;

  SpareHistoryCombinedLog({
    required this.orderId,
    required this.itemName,
    required this.customerName,
    required this.operatorName,
    required this.qty,
    required this.actionType,
    required this.remarks,
    required this.date,
  });
}

class SpareStockView extends StatefulWidget {
  const SpareStockView({super.key});

  @override
  State<SpareStockView> createState() => _SpareStockViewState();
}

class _SpareStockViewState extends State<SpareStockView> {
  bool _isLoading = true;
  List<ProductionItemModel> _allItems = [];
  List<ProductionItemModel> _filteredItems = [];
  List<SpareHistoryCombinedLog> _spareHistoryLogs = [];
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchCtrl.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final itemsFuture = ProductionItemService.getProductionItems();
      final historyFuture = ProductionHistoryService.getProductionHistory();

      final results = await Future.wait([itemsFuture, historyFuture]);

      if (mounted) {
        final items = results[0] as List<ProductionItemModel>;
        final history = results[1] as List<ProductionHistoryModel>;

        final combinedLogs = <SpareHistoryCombinedLog>[];

        // 1. Add logs from ProductionHistory models (finished spare events only)
        for (final h in history) {
          // Exclude raw material workflow actions (they are shopfloor material requests, not finished spare goods)
          if (h.actionType == 'EXTRA_MATERIAL_REQUESTED' ||
              h.actionType == 'EXTRA_MATERIAL_ISSUED' ||
              h.actionType == 'EXTRA_MATERIAL_AUTO_ISSUED') {
            continue;
          }

          final isSpare = h.actionType == 'SPARE_PRODUCED' ||
              h.actionType == 'SPARE_ADD' ||
              h.actionType == 'SPARE_DISPATCH_REPLACEMENT' ||
              (h.remarks.toLowerCase().contains('spare') && !h.remarks.toLowerCase().contains('raw material'));
          if (isSpare) {
            final cleanOrderId = h.orderId.startsWith('ORDER-') ? h.orderId : 'ORDER-${h.orderId}';
            combinedLogs.add(SpareHistoryCombinedLog(
              orderId: cleanOrderId,
              itemName: h.itemName,
              customerName: h.customerName,
              operatorName: h.operatorName,
              qty: h.goodQty,
              actionType: h.actionType,
              remarks: h.remarks,
              date: h.timestamp,
            ));
          }
        }

        // 2. Add logs from ProductionItem.stockHistory for genuine spare entries
        for (final item in items) {
          for (final sh in item.stockHistory) {
            final isSpareLog = sh.type.contains('SPARE') || sh.reason.toLowerCase().contains('spare');
            if (isSpareLog) {
              final rawOrder = sh.reason.contains('#')
                  ? sh.reason.split('#').last.split(' ').first
                  : '';
              final cleanOrderId = rawOrder.isNotEmpty
                  ? (rawOrder.startsWith('ORDER-') ? rawOrder : 'ORDER-$rawOrder')
                  : 'SPARE-STOCK';

              // Avoid duplicate if already recorded from ProductionHistory
              final isDuplicate = combinedLogs.any((c) =>
                  c.itemName == item.itemName &&
                  (c.orderId == cleanOrderId || c.date.difference(sh.date).inSeconds.abs() < 60));

              if (!isDuplicate) {
                combinedLogs.add(SpareHistoryCombinedLog(
                  orderId: cleanOrderId,
                  itemName: item.itemName,
                  customerName: item.drawingNo.isNotEmpty ? 'Drg: ${item.drawingNo}' : 'Spare Catalog',
                  operatorName: sh.updatedBy,
                  qty: sh.changeQty.toInt(),
                  actionType: sh.type,
                  remarks: sh.reason.isNotEmpty ? sh.reason : 'Spare stock update (${sh.type})',
                  date: sh.date,
                ));
              }
            }
          }
        }

        // Sort by date newest first
        combinedLogs.sort((a, b) => b.date.compareTo(a.date));

        setState(() {
          _allItems = items;
          _spareHistoryLogs = combinedLogs;
          _isLoading = false;
        });
        _applyFilters();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Error loading spare stock data: $e', color: Colors.white),
            backgroundColor: error,
          ),
        );
      }
    }
  }

  void _applyFilters() {
    final query = _searchCtrl.text.trim().toLowerCase();
    setState(() {
      _filteredItems = _allItems.where((item) {
        if (item.spareStockQty <= 0) return false;

        final matchesSearch = query.isEmpty ||
            item.itemName.toLowerCase().contains(query) ||
            item.itemCode.toLowerCase().contains(query) ||
            item.drawingNo.toLowerCase().contains(query) ||
            item.grade.toLowerCase().contains(query);

        return matchesSearch;
      }).toList();
    });
  }

  void _showAdjustSpareDialog(ProductionItemModel item, String actionType) {
    final qtyCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final isAdd = actionType == 'ADD';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: priBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (isAdd ? pri : technoOrange).withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isAdd ? Icons.add_circle_rounded : Icons.remove_circle_rounded,
                color: isAdd ? pri : technoOrange,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            TextWidget(
              text: '${isAdd ? "Add / Receive" : "Deduct / Consume"} Spare Stock',
              fontsize: 16,
              fontWeight: bold,
              color: const Color(0xFF0F172A),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextWidget(
              text: 'Item: ${item.itemName}',
              fontsize: 14,
              fontWeight: semiBold,
              color: const Color(0xFF0F172A),
            ),
            if (item.drawingNo.isNotEmpty)
              TextWidget(
                text: 'Drawing No: ${item.drawingNo}',
                fontsize: 12,
                color: const Color(0xFF475569),
              ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: buttonNavyLightest,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: buttonNavyLighter),
              ),
              child: Row(
                children: [
                  Icon(Icons.inventory_2_rounded, color: pri, size: 20),
                  const SizedBox(width: 8),
                  TextWidget(
                    text: 'Current Spare Stock: ${item.spareStockQty.toStringAsFixed(0)} ${item.unit}',
                    fontsize: 12,
                    color: pri,
                    fontWeight: semiBold,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(fontSize: bodyMedium, color: priText),
              decoration: InputDecoration(
                labelText: '${isAdd ? "Received" : "Deducted"} Quantity (${item.unit})',
                labelStyle: TextStyle(fontSize: bodySmall, color: secText),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: pri, width: 2),
                ),
                prefixIcon: Icon(Icons.numbers_rounded, color: pri, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              style: TextStyle(fontSize: bodyMedium, color: priText),
              decoration: InputDecoration(
                labelText: 'Reason / Notes (Optional)',
                labelStyle: TextStyle(fontSize: bodySmall, color: secText),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: pri, width: 2),
                ),
                prefixIcon: Icon(Icons.note_alt_outlined, color: pri, size: 20),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: TextWidget(text: 'Cancel', color: const Color(0xFF475569), fontWeight: medium),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isAdd ? pri : technoOrange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            onPressed: () async {
              final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0.0;
              if (qty <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const TextWidget(text: 'Please enter a valid quantity greater than 0', color: Colors.white),
                    backgroundColor: error,
                  ),
                );
                return;
              }

              Navigator.pop(ctx);
              final success = await ProductionItemService.adjustSpareStock(
                id: item.id,
                changeQty: qty,
                type: isAdd ? 'SPARE_ADD' : 'SPARE_DEDUCT',
                reason: reasonCtrl.text.trim().isNotEmpty
                    ? reasonCtrl.text.trim()
                    : (isAdd ? 'Spare stock added manually' : 'Spare stock consumed'),
              );

              if (success) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: TextWidget(text: 'Spare stock updated successfully for ${item.itemName}', color: Colors.white),
                      backgroundColor: pri,
                    ),
                  );
                  _loadData();
                }
              } else {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const TextWidget(text: 'Failed to update spare stock', color: Colors.white),
                      backgroundColor: error,
                    ),
                  );
                }
              }
            },
            child: TextWidget(
              text: isAdd ? 'Add Spare' : 'Deduct Spare',
              fontWeight: semiBold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  /*
  void _showCustomerFulfillDialog(ProductionItemModel item) {
    final customerCtrl = TextEditingController();
    final orderIdCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final notesCtrl = TextEditingController();
    String reasonType = 'Replacement';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: priBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.local_shipping_rounded, color: Colors.blue, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextWidget(
                  text: 'Fulfill Customer Replacement from Spare',
                  fontsize: 16,
                  fontWeight: bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(
                text: 'Item: ${item.itemName}',
                fontsize: 14,
                fontWeight: semiBold,
                color: const Color(0xFF0F172A),
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: buttonNavyLightest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: buttonNavyLighter),
                ),
                child: TextWidget(
                  text: 'Available Spare Stock: ${item.spareStockQty.toStringAsFixed(0)} ${item.unit}',
                  fontsize: 12,
                  color: pri,
                  fontWeight: semiBold,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: customerCtrl,
                style: TextStyle(fontSize: bodyMedium, color: priText),
                decoration: InputDecoration(
                  labelText: 'Customer Name',
                  labelStyle: TextStyle(fontSize: bodySmall, color: secText),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: Icon(Icons.person_outline_rounded, color: pri, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: orderIdCtrl,
                style: TextStyle(fontSize: bodyMedium, color: priText),
                decoration: InputDecoration(
                  labelText: 'Order ID / Ref (e.g. ORDER-0001)',
                  labelStyle: TextStyle(fontSize: bodySmall, color: secText),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: Icon(Icons.receipt_long_rounded, color: pri, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: reasonType,
                decoration: InputDecoration(
                  labelText: 'Dispatch Reason',
                  labelStyle: TextStyle(fontSize: bodySmall, color: secText),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: Icon(Icons.category_outlined, color: pri, size: 20),
                ),
                items: const [
                  DropdownMenuItem(value: 'Replacement', child: Text('Defective Piece Replacement')),
                  DropdownMenuItem(value: 'Extra Order Dispatch', child: Text('Extra Customer Demand')),
                  DropdownMenuItem(value: 'Urgent Sample Dispatch', child: Text('Urgent Sample Dispatch')),
                ],
                onChanged: (val) {
                  if (val != null) setDialogState(() => reasonType = val);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(fontSize: bodyMedium, color: priText),
                decoration: InputDecoration(
                  labelText: 'Quantity to Dispatch (${item.unit})',
                  labelStyle: TextStyle(fontSize: bodySmall, color: secText),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: Icon(Icons.numbers_rounded, color: pri, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                style: TextStyle(fontSize: bodyMedium, color: priText),
                decoration: InputDecoration(
                  labelText: 'Remarks / Notes (Optional)',
                  labelStyle: TextStyle(fontSize: bodySmall, color: secText),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: Icon(Icons.note_alt_outlined, color: pri, size: 20),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: TextWidget(text: 'Cancel', color: const Color(0xFF475569), fontWeight: medium),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              onPressed: () async {
                final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0.0;
                if (qty <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const TextWidget(text: 'Please enter a valid quantity', color: Colors.white),
                      backgroundColor: error,
                    ),
                  );
                  return;
                }

                if (qty > item.spareStockQty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: TextWidget(text: 'Insufficient spare stock. Max available: ${item.spareStockQty.toStringAsFixed(0)}', color: Colors.white),
                      backgroundColor: error,
                    ),
                  );
                  return;
                }

                Navigator.pop(ctx);
                final success = await ProductionItemService.fulfillCustomerFromSpare(
                  id: item.id,
                  customerName: customerCtrl.text.trim().isNotEmpty ? customerCtrl.text.trim() : 'Customer',
                  orderId: orderIdCtrl.text.trim().isNotEmpty ? orderIdCtrl.text.trim() : 'SPARE-DISPATCH',
                  qty: qty,
                  reasonType: reasonType,
                  notes: notesCtrl.text.trim(),
                );

                if (success) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: TextWidget(text: 'Successfully dispatched $qty ${item.unit} from Spare Stock for customer!', color: Colors.white),
                        backgroundColor: pri,
                      ),
                    );
                    _loadData();
                  }
                } else {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const TextWidget(text: 'Failed to dispatch from spare stock', color: Colors.white),
                        backgroundColor: error,
                      ),
                    );
                  }
                }
              },
              child: TextWidget(text: 'Fulfill & Dispatch', fontWeight: semiBold, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
  */

  void _showHistoryDialog(ProductionItemModel item) {
    final history = item.stockHistory
        .where((h) => h.type.contains('SPARE') || h.type == 'INITIAL' || h.type == 'ADD')
        .toList();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: priBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: pri.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.history_rounded, color: pri, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextWidget(
                text: 'Spare Audit Log: ${item.itemName}',
                fontsize: 16,
                fontWeight: bold,
                color: const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          height: 360,
          child: history.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.history_toggle_off_rounded, size: 48, color: secText.withOpacity(0.5)),
                      const SizedBox(height: 8),
                      TextWidget(
                        text: 'No spare stock history recorded yet.',
                        fontsize: 14,
                        color: const Color(0xFF475569),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: history.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: borderColor.withOpacity(0.5)),
                  itemBuilder: (ctx, index) {
                    final h = history[index];
                    final isAdd = h.type.contains('ADD') || h.type == 'INITIAL';
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        backgroundColor: (isAdd ? pri : technoOrange).withOpacity(0.12),
                        child: Icon(
                          isAdd ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                          color: isAdd ? pri : technoOrange,
                          size: 18,
                        ),
                      ),
                      title: TextWidget(
                        text: '${isAdd ? "+" : "-"}${h.changeQty.toStringAsFixed(0)} ${item.unit} (Final: ${h.finalQty.toStringAsFixed(0)})',
                        fontsize: 14,
                        fontWeight: bold,
                        color: const Color(0xFF0F172A),
                      ),
                      subtitle: TextWidget(
                        text: '${h.reason.isNotEmpty ? h.reason : "Stock change"} • By ${h.updatedBy}',
                        fontsize: 12,
                        color: const Color(0xFF475569),
                      ),
                      trailing: TextWidget(
                        text: '${h.date.day}/${h.date.month}/${h.date.year} ${h.date.hour}:${h.date.minute.toString().padLeft(2, '0')}',
                        fontsize: 11,
                        color: const Color(0xFF475569),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: TextWidget(text: 'Close', color: pri, fontWeight: semiBold),
          ),
        ],
      ),
    );
  }

  void _showGlobalHistoryDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: priBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: pri.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.history_rounded, color: pri, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextWidget(
                text: 'Spare Production Execution History',
                fontsize: 16,
                fontWeight: bold,
                color: const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 620,
          height: 420,
          child: _spareHistoryLogs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.assignment_turned_in_outlined, size: 48, color: secText.withOpacity(0.5)),
                      const SizedBox(height: 12),
                      TextWidget(
                        text: 'No spare execution logs recorded yet.',
                        fontsize: 14,
                        fontWeight: semiBold,
                        color: const Color(0xFF475569),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: _spareHistoryLogs.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: borderColor.withOpacity(0.5)),
                  itemBuilder: (ctx, index) {
                    final log = _spareHistoryLogs[index];
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        backgroundColor: pri.withOpacity(0.12),
                        child: Icon(Icons.badge_rounded, color: pri, size: 20),
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: TextWidget(
                              text: 'Operator / Added By: ${log.operatorName.isNotEmpty ? log.operatorName : "Admin"}',
                              fontsize: 13,
                              fontWeight: bold,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: buttonNavyLightest,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: buttonNavyLighter),
                            ),
                            child: TextWidget(
                              text: log.orderId,
                              fontsize: 11,
                              fontWeight: semiBold,
                              color: pri,
                            ),
                          ),
                        ],
                      ),
                      subtitle: TextWidget(
                        text: 'Item: ${log.itemName}  •  ${log.remarks}',
                        fontsize: 12,
                        color: const Color(0xFF475569),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: log.actionType.contains('DEDUCT')
                              ? const Color(0xFFFFF7ED)
                              : buttonNavyLightest,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: log.actionType.contains('DEDUCT')
                                ? const Color(0xFFFFEDD5)
                                : buttonNavyLighter,
                          ),
                        ),
                        child: TextWidget(
                          text: '${log.actionType.contains('DEDUCT') ? "-" : "+"}${log.qty} Spare Pcs',
                          fontsize: 12,
                          fontWeight: bold,
                          color: log.actionType.contains('DEDUCT') ? technoOrange : pri,
                        ),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: TextWidget(text: 'Close', color: pri, fontWeight: semiBold),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalSpareCount = _allItems.where((i) => i.spareStockQty > 0).length;
    final totalSpareQtySum = _allItems.fold<double>(0, (sum, i) => sum + i.spareStockQty);

    return AppShell(
      pageTitle: 'Spare Stock Inventory',
      userName: ApiService.username ?? 'Admin User',
      userRole: ApiService.userRole ?? 'admin',
      hideBackButton: true,
      child: Scaffold(
        backgroundColor: secBg,
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadData,
                color: pri,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Subtitle Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: TextWidget(
                              text: 'Track over-production spare quantities & operator shopfloor execution history',
                              fontsize: 12,
                              color: const Color(0xFF475569),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: pri,
                                  side: BorderSide(color: pri.withOpacity(0.5)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                icon: Icon(Icons.history_rounded, size: 18, color: pri),
                                label: TextWidget(
                                  text: 'Spare History',
                                  fontsize: 12,
                                  fontWeight: semiBold,
                                  color: pri,
                                ),
                                onPressed: _showGlobalHistoryDialog,
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: Icon(Icons.refresh_rounded, color: pri),
                                onPressed: _loadData,
                                tooltip: 'Refresh Spare Inventory',
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // KPI Summary Row (Matching Official Brand Palette)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final isMobile = Responsive.isMobile(context);
                          final card1 = _buildKpiCard(
                            title: 'Items in Spare Stock',
                            value: '$totalSpareCount',
                            subtitle: 'Active Spare Inventory',
                            icon: Icons.inventory_2_rounded,
                            accentColor: pri,
                          );
                          final card2 = _buildKpiCard(
                            title: 'Total Spare Qty Hand',
                            value: totalSpareQtySum.toStringAsFixed(0),
                            subtitle: 'Units Ready to Use',
                            icon: Icons.pie_chart_rounded,
                            accentColor: technoGold,
                          );
                          if (isMobile) {
                            return Column(
                              children: [
                                card1,
                                const SizedBox(height: 12),
                                card2,
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(child: card1),
                              const SizedBox(width: 16),
                              Expanded(child: card2),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),

                      // Search Bar
                      _buildSearchAndFilterBar(),
                      const SizedBox(height: 20),

                      // Main List View
                      _buildSpareItemsList(),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSearchAndFilterBar() {
    return TextField(
      controller: _searchCtrl,
      style: TextStyle(fontSize: bodyMedium, color: priText),
      decoration: InputDecoration(
        hintText: 'Search spare stock by name, code, drawing no, grade...',
        hintStyle: TextStyle(fontSize: bodySmall, color: secText.withOpacity(0.7)),
        prefixIcon: Icon(Icons.search_rounded, color: pri, size: 20),
        suffixIcon: _searchCtrl.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear_rounded, size: 18),
                onPressed: () => _searchCtrl.clear(),
              )
            : null,
        filled: true,
        fillColor: priBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
    );
  }

  Widget _buildSpareItemsList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: TextWidget(text: 'Spare Finished Stock Inventory', fontsize: 15, fontWeight: bold, color: const Color(0xFF0F172A)),
        ),
        if (_filteredItems.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(40),
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Icon(Icons.inventory_2_outlined, size: 48, color: secText.withOpacity(0.5)),
                const SizedBox(height: 12),
                TextWidget(
                  text: 'No active spare stock items found',
                  fontsize: 16,
                  fontWeight: semiBold,
                  color: const Color(0xFF0F172A),
                ),
                const SizedBox(height: 6),
                TextWidget(
                  text: 'Spare stock is automatically created when operators produce extra pieces beyond order target (e.g. 6 pcs made for 5 pc allocation).',
                  fontsize: 12,
                  color: const Color(0xFF475569),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _filteredItems.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: borderColor.withOpacity(0.5)),
              itemBuilder: (context, index) {
                final item = _filteredItems[index];
                final hasSpare = item.spareStockQty > 0;

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: (hasSpare ? pri : secText).withOpacity(0.12),
                        child: Icon(
                          Icons.precision_manufacturing_rounded,
                          color: hasSpare ? pri : secText,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: TextWidget(
                                    text: item.itemName,
                                    fontsize: 16,
                                    fontWeight: bold,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                if (item.drawingNo.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: docHeaderBg,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: TextWidget(
                                      text: 'Drg: ${item.drawingNo}',
                                      fontsize: 12,
                                      fontWeight: semiBold,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            TextWidget(
                              text: 'Code: ${item.itemCode.isNotEmpty ? item.itemCode : "-"}  •  Grade: ${item.grade.isNotEmpty ? item.grade : "-"}  •  Regular Stock: ${item.stockQty.toStringAsFixed(0)} ${item.unit}',
                              fontsize: 12,
                              color: const Color(0xFF475569),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: hasSpare ? buttonNavyLightest : technoGoldSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: hasSpare ? buttonNavyLighter : technoGold,
                          ),
                        ),
                        child: TextWidget(
                          text: 'Spare: ${item.spareStockQty.toStringAsFixed(0)} ${item.unit}',
                          fontsize: 12,
                          fontWeight: bold,
                          color: hasSpare ? pri : technoGoldDark,
                        ),
                      ),
                      // Action buttons commented out per request
                      // const SizedBox(width: 12),
                      // Row(
                      //   mainAxisSize: MainAxisSize.min,
                      //   children: [
                      //     IconButton(
                      //       icon: Icon(Icons.add_circle_rounded, color: pri),
                      //       tooltip: 'Add Spare Stock',
                      //       onPressed: () => _showAdjustSpareDialog(item, 'ADD'),
                      //     ),
                      //     IconButton(
                      //       icon: Icon(Icons.remove_circle_rounded, color: technoOrange),
                      //       tooltip: 'Consume / Deduct Spare Stock',
                      //       onPressed: () => _showAdjustSpareDialog(item, 'DEDUCT'),
                      //     ),
                      //     IconButton(
                      //       icon: Icon(Icons.history_rounded, color: info),
                      //       tooltip: 'View Spare History Log',
                      //       onPressed: () => _showHistoryDialog(item),
                      //     ),
                      //   ],
                      // ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }



  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accentColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextWidget(text: title, fontsize: 12, fontWeight: medium, color: const Color(0xFF475569)),
                const SizedBox(height: 2),
                TextWidget(text: value, fontsize: 22, fontWeight: bold, color: const Color(0xFF0F172A)),
                const SizedBox(height: 1),
                TextWidget(text: subtitle, fontsize: 11, color: const Color(0xFF475569)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
