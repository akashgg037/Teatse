import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/services/quality_service.dart';
import 'package:techno_cart/utils/print_util.dart';
import 'package:techno_cart/services/document_settings_service.dart';
import 'package:techno_cart/widget/text_field_widget.dart';


/// Represents a specific product line item within an order undergoing QC.
class QcItemTarget {
  final OrderModel order;
  final OrderItemModel? item; // null for single-product orders

  QcItemTarget({required this.order, this.item});

  String get id => order.orderId;
  String get productName => item?.name ?? order.productName;
  int get quantity {
    if (item != null) {
      if (item!.quantity > 0) return item!.quantity;
      if (item!.nos != null && item!.nos! > 0) return item!.nos!;
    }
    return order.quantity;
  }
  
  int get spareQuantity {
    if (item != null) {
      int maxActual = item!.spareProducedQty;
      int maxRequested = 0;
      for (final s in item!.setups) {
        if (s.actualSpareProducedQty > maxActual) maxActual = s.actualSpareProducedQty;
        if (s.extraRequestedQty > maxRequested && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
          maxRequested = s.extraRequestedQty;
        }
      }
      if (maxActual > 0) return maxActual;
      if (maxRequested > 0) return maxRequested;
      if (item!.spareQuantity > 0) return item!.spareQuantity;
    }

    int maxOrderSpare = 0;
    for (final it in order.items) {
      int itMax = it.spareProducedQty;
      for (final s in it.setups) {
        if (s.actualSpareProducedQty > itMax) itMax = s.actualSpareProducedQty;
        if (s.extraRequestedQty > itMax && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
          itMax = s.extraRequestedQty;
        }
      }
      if (itMax > maxOrderSpare) maxOrderSpare = itMax;
    }
    if (maxOrderSpare > 0) return maxOrderSpare;
    return 0;
  }

  int get totalInspectionQty => quantity + spareQuantity;
  String get customerName => order.customerName;
  String get machine {
    if (item?.assignedMachine?.isNotEmpty ?? false) return item!.assignedMachine!;
    if (order.assignedMachine?.isNotEmpty ?? false) return order.assignedMachine!;
    return 'N/A';
  }
  
  String get operator {
    if (item?.assignedOperator?.isNotEmpty ?? false) return item!.assignedOperator!;
    if (order.assignedOperator?.isNotEmpty ?? false) return order.assignedOperator!;
    return 'N/A';
  }

  String _ensureTime(String? dateStr, {bool isEnd = false}) {
    if (dateStr == null || dateStr.trim().isEmpty) return '';
    if (dateStr.length <= 10) {
      return dateStr; // Avoid appending hardcoded incorrect times
    }
    return dateStr;
  }

  String get startDate {
    if (order.targetStartDate != null && order.targetStartDate!.trim().isNotEmpty) {
      return _ensureTime(order.targetStartDate);
    }
    final od = order.orderDate.toLocal();
    return '${od.day.toString().padLeft(2, '0')}/${od.month.toString().padLeft(2, '0')}/${od.year} ${od.hour.toString().padLeft(2, '0')}:${od.minute.toString().padLeft(2, '0')}';
  }

  String get endDate {
    if (order.targetEndDate != null && order.targetEndDate!.trim().isNotEmpty) {
      return _ensureTime(order.targetEndDate, isEnd: true);
    }
    final dd = order.deliveryDate.toLocal();
    return '${dd.day.toString().padLeft(2, '0')}/${dd.month.toString().padLeft(2, '0')}/${dd.year} ${dd.hour.toString().padLeft(2, '0')}:${dd.minute.toString().padLeft(2, '0')}';
  }
}

class QualityInspectionView extends StatefulWidget {
  const QualityInspectionView({super.key});

  @override
  State<QualityInspectionView> createState() => _QualityInspectionViewState();
}

class _QualityInspectionViewState extends State<QualityInspectionView> {
  final _docSettings = DocumentSettingsService();
  int _currentSubTab = 0; // 0 = Pending Inspections, 1 = Completed QC

  List<QcItemTarget> _pendingItems = [];
  List<QcItemTarget> _completedItems = [];
  bool _loading = true;
  bool _submitting = false;
  String _searchQuery = '';
  
  QcItemTarget? _selectedItem;

  List<Map<String, dynamic>> _checks = [
    {'name': 'Visual Defect Analysis (Crack/Burr)', 'pass': false},
    {'name': 'Dimension Tolerance (+/- 0.05mm)', 'pass': false},
    {'name': 'Hardness / Stress Test (Sample)', 'pass': false},
  ];

  QcItemTarget? _selectedCompletedItem;
  final Set<String> _expandedOrders = {};

  @override
  void initState() {
    super.initState();
    _loadQcData();
  }

  void _printHtml(String title, String htmlContent) {
    printHtmlDocument(title, htmlContent);
  }


  Future<void> _loadQcData() async {
    try {
      final orders = await OrderService.getOrders();

      // Find pending products:
      // - Either order-level status is 'quality_check' (for single product orders)
      // - Or multi-product items that have productionStatus == 'done'
      final List<QcItemTarget> pending = [];
      final List<QcItemTarget> completed = [];

      for (var o in orders) {
        if (o.items.isNotEmpty) {
          for (var item in o.items) {
            final itemSetups = item.setups;
            final allSetupsDone = itemSetups.isNotEmpty && itemSetups.every((s) => s.isCompleted);
            if (item.productionStatus == 'qc_passed' || item.productionStatus == 'dispatched') {
              completed.add(QcItemTarget(order: o, item: item));
            } else if (item.productionStatus == 'done' || item.productionStatus == 'qc' || item.productionStatus == 'wip' || allSetupsDone) {
              pending.add(QcItemTarget(order: o, item: item));
            }
          }
        } else {
          if (o.status == 'qc_passed' || o.status == 'dispatched' || o.status == 'closed' || o.currentStep >= 20 || o.status == 'packing') {
            completed.add(QcItemTarget(order: o));
          } else if (o.status == 'quality_check' || o.currentStep == 14) {
            pending.add(QcItemTarget(order: o));
          }
        }
      }

      setState(() {
        _pendingItems = pending;
        _completedItems = completed;
        _loading = false;
        if (completed.isNotEmpty && _selectedCompletedItem == null) {
          _selectedCompletedItem = completed.first;
        }
      });

      // Print debug logs to Chrome console
      print('=== QC Pending Data Loaded ===');
      print('Total orders: ${orders.length}');
      for (var o in orders) {
        print('Order: ${o.orderId}, currentStep: ${o.currentStep}, status: ${o.status}');
        for (var item in o.items) {
          print('  - Item: ${item.name}, productionStatus: ${item.productionStatus}');
        }
      }
      print('Pending QC count: ${pending.length}');

      if (pending.isNotEmpty &&
          (_selectedItem == null || !pending.any((t) => t.productName == _selectedItem!.productName && t.id == _selectedItem!.id))) {
        _selectItem(pending.first);
      } else if (pending.isEmpty) {
        setState(() => _selectedItem = null);
      }
    } catch (e) {
      print('Error loading QC data: $e');
      setState(() => _loading = false);
    }
  }

  void _selectItem(QcItemTarget target) {
    setState(() {
      _selectedItem = target;
      _expandedOrders.add(target.id);
      for (var c in _checks) {
        c['pass'] = false;
      }
    });
  }

  Future<void> _submit(bool pass) async {
    if (_selectedItem == null) return;
    setState(() => _submitting = true);

    final target = _selectedItem!;
    final order = target.order;

    if (target.item != null) {
      // ── Multi-product item QC update ───────────────────────────────
      // Create a mutable copy of the items list to avoid "Unsupported operation: indexed set" error
      final mutableItems = List<OrderItemModel>.from(order.items);
      final itemIndex = mutableItems.indexWhere((i) => i.name == target.item!.name);
      if (itemIndex != -1) {
        final updatedItem = target.item!.copyWith(
          productionStatus: pass ? 'qc_passed' : 'pending', // send back to backlog on reject
          producedQty: pass ? target.item!.producedQty : 0, // Reset producedQty on reject
          assignedMachine: pass ? target.item!.assignedMachine : '',
          assignedOperator: pass ? target.item!.assignedOperator : '',
        );
        mutableItems[itemIndex] = updatedItem;
        final updatedOrder = order.copyWith(items: mutableItems);
        await OrderService.updateOrder(updatedOrder);
      }

      try {
        // Save QC inspection record to DB
        await QualityService.saveInspection(
          orderId: order.orderId,
          productName: target.productName,
          checks: _checks,
          passed: pass,
        );

        final allQcPassed = mutableItems.every((i) => i.productionStatus == 'qc_passed');
        
        // Update parent order details
        await OrderService.updateOrderPlanningDetails(
          orderId: order.orderId,
          step: allQcPassed ? 20 : 9,
          status: allQcPassed ? 'packing' : 'in_production',
          machine: order.assignedMachine ?? '',
          operator: order.assignedOperator ?? '',
          startDate: order.targetStartDate ?? '',
          endDate: order.targetEndDate ?? '',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: TextWidget(
                text: pass 
                    ? 'Product "${target.productName}" approved and sent to Dispatch!'
                    : 'Product "${target.productName}" rejected and returned to Backlog.',
                fontsize: bodySmall,
                fontWeight: semiBold,
                color: Colors.white,
              ),
              backgroundColor: pass ? success : error,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: TextWidget(
                text: 'Failed to save QC data to DB: $e',
                fontsize: bodySmall,
                fontWeight: semiBold,
                color: Colors.white,
              ),
              backgroundColor: error,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    } else {
      // ── Single-product order QC update ─────────────────────────────
      final orderId = order.orderId;
      
      try {
        // Save QC inspection record to DB
        await QualityService.saveInspection(
          orderId: orderId,
          productName: target.productName,
          checks: _checks,
          passed: pass,
        );

        if (pass) {
          await OrderService.updateOrderStep(orderId, 20, 'packing');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: TextWidget(
                  text: 'Order $orderId Approved! Sent to Dispatch.',
                  fontsize: bodySmall,
                  fontWeight: semiBold,
                  color: Colors.white,
                ),
                backgroundColor: success,
              ),
            );
          }
        } else {
          await OrderService.updateOrderStep(orderId, 3, 'pending'); // Return to backlog on reject
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: TextWidget(
                  text: 'Order $orderId Rejected! Returned to Backlog.',
                  fontsize: bodySmall,
                  fontWeight: semiBold,
                  color: Colors.white,
                ),
                backgroundColor: error,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: TextWidget(
                text: 'Failed to save QC data to DB: $e',
                fontsize: bodySmall,
                fontWeight: semiBold,
                color: Colors.white,
              ),
              backgroundColor: error,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    }

    setState(() {
      _submitting = false;
      _selectedItem = null;
    });

    _loadQcData();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);
    final allPassed = _checks.every((c) => c['pass'] == true);

    return Stack(
      children: [
        AppShell(
          pageTitle: 'Quality Inspection',
          userName: ApiService.username ?? '',
          userRole: ApiService.userRole ?? '',
          selectedIndex: 7,
          hideBackButton: true,
          child: _loading
          ? const Center(child: CircularProgressIndicator())
          : isMobile
              ? SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 60),
                  child: _buildCompletedTab(),
                )
              : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sub-Tab Switcher
                  Container(
                    decoration: BoxDecoration(
                      color: borderColor.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildSubTabButton(
                          label: 'Pending Inspections',
                          count: _pendingItems.length,
                          isActive: _currentSubTab == 0,
                          onTap: () => setState(() => _currentSubTab = 0),
                          badgeColor: error,
                        ),
                        const SizedBox(width: 8),
                        _buildSubTabButton(
                          label: 'Completed QC',
                          count: _completedItems.length,
                          isActive: _currentSubTab == 1,
                          onTap: () => setState(() => _currentSubTab = 1),
                          badgeColor: success,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  InputTextField(
                    hintText: 'Search by Order ID, Customer, or Product...',
                    prefixIcon: Icons.search,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val.toLowerCase();
                      });
                    },
                  ),
                  const SizedBox(height: 24),

                  if (_currentSubTab == 0) _buildPendingTab(allPassed),
                  if (_currentSubTab == 1) _buildCompletedTab(),
                ],
              ),
            ),
        ),
        if (_submitting)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.55),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 20, offset: Offset(0, 6)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 44,
                        height: 44,
                        child: CircularProgressIndicator(strokeWidth: 3.5),
                      ),
                      const SizedBox(height: 20),
                      TextWidget(
                        text: 'Submitting Inspection Report...',
                        fontsize: bodyMedium,
                        fontWeight: bold,
                        color: priText,
                      ),
                      const SizedBox(height: 6),
                      TextWidget(
                        text: 'Please wait while QC records are being saved.',
                        fontsize: bodySmall,
                        color: secText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSubTabButton({
    required String label,
    required int count,
    required bool isActive,
    required VoidCallback onTap,
    required Color badgeColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? priBg : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isActive ? const [BoxShadow(color: shadowColor, blurRadius: 4)] : [],
        ),
        child: Row(
          children: [
            TextWidget(
              text: label,
              fontsize: bodySmall,
              fontWeight: bold,
              color: isActive ? pri : secText,
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextWidget(
                text: '$count',
                fontsize: 10,
                fontWeight: bold,
                color: badgeColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingTab(bool allPassed) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // LEFT: Pending list
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(text: 'Pending Inspections', fontsize: titleMedium, fontWeight: bold, color: priText),
              const SizedBox(height: 16),

              if (_pendingItems.isEmpty)
                Container(
                  padding: const EdgeInsets.all(32),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: priBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.task_alt_rounded, size: 40, color: success.withOpacity(0.5)),
                        const SizedBox(height: 12),
                        TextWidget(text: 'All inspections complete!', fontsize: bodyMedium, fontWeight: semiBold, color: secText),
                        const SizedBox(height: 4),
                        TextWidget(text: 'Check "Completed QC" tab for history.', fontsize: bodySmall, color: secText),
                      ],
                    ),
                  ),
                )
              else (() {
                final filteredPending = _searchQuery.isEmpty 
                  ? _pendingItems 
                  : _pendingItems.where((item) => 
                      item.id.toLowerCase().contains(_searchQuery) ||
                      item.customerName.toLowerCase().contains(_searchQuery) ||
                      item.productName.toLowerCase().contains(_searchQuery) ||
                      item.order.productName.toLowerCase().contains(_searchQuery)
                    ).toList();

                if (filteredPending.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(32),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                    ),
                    child: Center(
                      child: TextWidget(
                        text: _searchQuery.isNotEmpty ? 'No pending inspections match your search.' : 'All inspections complete!',
                        fontsize: bodyMedium, 
                        fontWeight: semiBold, 
                        color: secText
                      ),
                    ),
                  );
                }

                // Group filteredPending by orderId
                final Map<String, List<QcItemTarget>> groupedPending = {};
                for (var item in filteredPending) {
                  groupedPending.putIfAbsent(item.id, () => []).add(item);
                }
                final List<String> pendingOrderIds = groupedPending.keys.toList();

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: pendingOrderIds.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, idx) {
                    final orderId = pendingOrderIds[idx];
                    final targets = groupedPending[orderId]!;
                    final firstTarget = targets.first;
                    final isExpanded = _expandedOrders.contains(orderId);

                    return Container(
                      decoration: BoxDecoration(
                        color: priBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          // Accordion Header Card
                          InkWell(
                            onTap: () {
                              setState(() {
                                if (isExpanded) {
                                  _expandedOrders.remove(orderId);
                                } else {
                                  _expandedOrders.add(orderId);
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        TextWidget(text: '$orderId - ${firstTarget.order.productName}', fontsize: bodyMedium, fontWeight: bold, color: pri),
                                        const SizedBox(height: 4),
                                        TextWidget(text: firstTarget.customerName, fontsize: bodySmall, color: secText, maxline: 1, oflow: TextOverflow.ellipsis),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: error.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: TextWidget(text: '${targets.length} Items Awaiting QC', fontsize: 9, fontWeight: bold, color: error),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                        color: secText,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          
                          // Accordion Body (Sub-list of products)
                          if (isExpanded) ...[
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: targets.length,
                              itemBuilder: (context, itemIdx) {
                                final target = targets[itemIdx];
                                final isSelected = _selectedItem?.id == target.id && _selectedItem?.productName == target.productName;

                                return InkWell(
                                  onTap: () => _selectItem(target),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: isSelected ? pri.withOpacity(0.08) : Colors.transparent,
                                      border: Border(
                                        left: BorderSide(
                                          color: isSelected ? pri : Colors.transparent,
                                          width: 3.5,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: TextWidget(
                                            text: target.productName,
                                            fontsize: bodySmall,
                                            fontWeight: isSelected ? bold : medium,
                                            color: isSelected ? priText : secText,
                                          ),
                                        ),
                                        TextWidget(
                                          text: target.spareQuantity > 0 
                                              ? '${target.quantity} + ${target.spareQuantity} Spare' 
                                              : '${target.quantity} units',
                                          fontsize: bodySmall,
                                          fontWeight: semiBold,
                                          color: isSelected ? priText : secText,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    );
                  },
                );
              })(),
            ],
          ),
        ),
        const SizedBox(width: 24),

        // RIGHT: QC Checklist panel
        Expanded(
          flex: 3,
          child: _selectedItem == null
              ? Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: priBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Center(
                    child: TextWidget(text: 'Select an order to perform Quality Inspection.', fontsize: bodyMedium, color: secText),
                  ),
                )
              : Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: priBg,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(text: 'QC Checklist: ${_selectedItem!.id} - ${_selectedItem!.order.productName}', fontsize: titleMedium, fontWeight: bold, color: priText),
                      const SizedBox(height: 4),
                      TextWidget(
                        text: 'Product: ${_selectedItem!.productName}  |  Qty: ${_selectedItem!.quantity} ${_selectedItem!.spareQuantity > 0 ? "(+${_selectedItem!.spareQuantity} Spare = ${_selectedItem!.totalInspectionQty} Total)" : ""}  |  Customer: ${_selectedItem!.customerName}',
                        fontsize: bodySmall,
                        color: secText,
                      ),
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 12),

                      TextWidget(text: 'Allocated Planning Metadata', fontsize: bodySmall, fontWeight: bold, color: secText),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextWidget(text: 'Machine: ${_selectedItem!.machine}', fontsize: bodySmall, fontWeight: medium, color: priText),
                          TextWidget(text: 'Operator: ${_selectedItem!.operator}', fontsize: bodySmall, fontWeight: medium, color: priText),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextWidget(text: 'Start Date – ${_selectedItem!.startDate}', fontsize: bodySmall, color: secText),
                          TextWidget(text: 'End Date – ${_selectedItem!.endDate}', fontsize: bodySmall, color: secText),
                        ],
                      ),
                      
                      if (_selectedItem!.item != null && (_selectedItem!.item!.componentPhotos.isNotEmpty || (_selectedItem!.item!.componentPhoto != null && _selectedItem!.item!.componentPhoto!.isNotEmpty))) ...[
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 12),
                        TextWidget(text: 'Component Visual Specification', fontsize: bodySmall, fontWeight: bold, color: secText),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Builder(
                              builder: (context) {
                                final listToShow = _selectedItem!.item!.componentPhotos.isNotEmpty
                                    ? _selectedItem!.item!.componentPhotos
                                    : [_selectedItem!.item!.componentPhoto!];
                                return Container(
                                  height: 100,
                                  constraints: const BoxConstraints(maxWidth: 240),
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    shrinkWrap: true,
                                    itemCount: listToShow.length,
                                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                                    itemBuilder: (context, idx) {
                                      final url = listToShow[idx];
                                      return InkWell(
                                        onTap: () {
                                          showDialog(
                                            context: context,
                                            builder: (context) => Dialog(
                                              backgroundColor: Colors.transparent,
                                              child: Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  InteractiveViewer(
                                                    child: Image.network(
                                                      url.startsWith('http') ? url : ApiService.formatFileUrl(url),
                                                      fit: BoxFit.contain,
                                                      errorBuilder: (_, __, ___) => Container(
                                                        color: Colors.white,
                                                        padding: const EdgeInsets.all(24),
                                                        child: const Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                                      ),
                                                    ),
                                                  ),
                                                  Positioned(
                                                    top: 10,
                                                    right: 10,
                                                    child: CircleAvatar(
                                                      backgroundColor: Colors.black54,
                                                      child: IconButton(
                                                        icon: const Icon(Icons.close, color: Colors.white),
                                                        onPressed: () => Navigator.pop(context),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          );
                                        },
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border.all(color: borderColor),
                                            ),
                                            child: Image.network(
                                              url.startsWith('http') ? url : ApiService.formatFileUrl(url),
                                              width: 100,
                                              height: 100,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => Container(
                                                width: 100,
                                                height: 100,
                                                color: Colors.grey.shade200,
                                                child: const Icon(Icons.broken_image_rounded, size: 24),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: 'Drawing & Specification Sheets', fontsize: 10, fontWeight: FontWeight.bold, color: secText),
                                  const SizedBox(height: 6),
                                  if (_selectedItem!.item!.componentDocuments == null || _selectedItem!.item!.componentDocuments!.isEmpty)
                                    const TextWidget(text: 'No additional drawings attached.', fontsize: 11, color: hintColor)
                                  else
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: _selectedItem!.item!.componentDocuments!.map((doc) {
                                        final name = doc['name'] ?? 'Drawing';
                                        final url = doc['url'] ?? '';
                                        return Tooltip(
                                          message: 'Open $name',
                                          child: InkWell(
                                            onTap: () {
                                              if (url.isNotEmpty) {
                                                html.window.open(url.startsWith('http') ? url : ApiService.formatFileUrl(url), '_blank');
                                              }
                                            },
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: Colors.blue.withOpacity(0.08),
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: Colors.blue.withOpacity(0.15)),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.picture_as_pdf_rounded, size: 12, color: Colors.blue),
                                                  const SizedBox(width: 6),
                                                  TextWidget(text: name.length > 15 ? '${name.substring(0, 12)}..' : name, fontsize: 11, color: Colors.blue, fontWeight: FontWeight.bold),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                      
                      const SizedBox(height: 24),

                      TextWidget(text: 'Inspection Parameters', fontsize: bodySmall, fontWeight: bold, color: secText),
                      const SizedBox(height: 4),
                      TextWidget(text: 'Toggle all switches ON to enable "Approve Lot"', fontsize: 10, color: secText),
                      const SizedBox(height: 12),

                      ..._checks.map((c) {
                        return Material(
                          color: Colors.transparent,
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: c['pass'],
                            activeColor: success,
                            inactiveTrackColor: error.withOpacity(0.2),
                            title: TextWidget(text: c['name'], fontsize: bodyMedium, fontWeight: medium, color: priText),
                            onChanged: (val) => setState(() => c['pass'] = val),
                          ),
                        );
                      }),
                      const SizedBox(height: 32),

                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: _submitting ? null : () => _submit(false),
                              child: BttnIconWidget(
                                height: 48,
                                width: double.infinity,
                                containerColor: error,
                                text: 'REJECT LOT',
                                icon: Icons.cancel_rounded,
                                txtColor: Colors.white,
                                iconColor: Colors.white,
                                fontSize: bodyMedium,
                                iconSize: 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GestureDetector(
                              onTap: allPassed && !_submitting ? () => _submit(true) : null,
                              child: BttnIconWidget(
                                height: 48,
                                width: double.infinity,
                                containerColor: allPassed ? success : hintColor,
                                text: 'APPROVE LOT',
                                icon: Icons.verified_rounded,
                                txtColor: Colors.white,
                                iconColor: Colors.white,
                                fontSize: bodyMedium,
                                iconSize: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildCompletedTab() {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    final filteredCompleted = _searchQuery.isEmpty
        ? _completedItems
        : _completedItems.where((item) =>
            item.id.toLowerCase().contains(_searchQuery) ||
            item.customerName.toLowerCase().contains(_searchQuery) ||
            item.productName.toLowerCase().contains(_searchQuery) ||
            item.order.productName.toLowerCase().contains(_searchQuery)
          ).toList();

    Widget buildList({bool expandInline = false}) {
      if (_completedItems.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(32),
          width: double.infinity,
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Center(
            child: TextWidget(text: 'No completed inspections yet.', fontsize: bodyMedium, color: secText),
          ),
        );
      }

      if (filteredCompleted.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(32),
          width: double.infinity,
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Center(
            child: TextWidget(
              text: 'No completed inspections match your search.',
              fontsize: bodyMedium,
              color: secText,
            ),
          ),
        );
      }

      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: filteredCompleted.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, idx) {
          final target = filteredCompleted[idx];
          final isSel = _selectedCompletedItem?.id == target.id && _selectedCompletedItem?.productName == target.productName;
          final isDispatched = target.order.currentStep >= 24 || target.item?.productionStatus == 'dispatched';
          final stageColor = isDispatched ? pri : success;
          final stageBadge = isDispatched ? 'Dispatched' : 'Ready for Dispatch';

          return InkWell(
            onTap: () {
              if (isMobile) {
                _showCompletedDetailsDialog(target);
              } else {
                setState(() {
                  _selectedCompletedItem = isSel ? null : target;
                });
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isSel ? success.withOpacity(0.06) : priBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSel ? success : success.withOpacity(0.2),
                  width: isSel ? 1.8 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: success.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.verified_rounded, color: success, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(child: TextWidget(text: '${target.id} - ${target.order.productName}', fontsize: bodySmall, fontWeight: bold, color: pri, oflow: TextOverflow.ellipsis)),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: stageColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: TextWidget(text: stageBadge, fontsize: 9, fontWeight: bold, color: stageColor),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        TextWidget(text: target.productName, fontsize: bodySmall, fontWeight: medium, color: priText),
                        TextWidget(text: '${target.customerName} • ${target.quantity} units${target.spareQuantity > 0 ? " (+${target.spareQuantity} Spare)" : ""}', fontsize: 10, color: secText),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: isSel ? success : secText, size: 20),
                ],
              ),
            ),
          );
        },
      );
    }

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextWidget(text: 'Completed QC Records', fontsize: titleMedium, fontWeight: bold, color: priText),
          const SizedBox(height: 4),
          TextWidget(text: 'Tap an item to view full details.', fontsize: bodySmall, color: secText),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
              boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 4, offset: Offset(0, 2))],
            ),
            child: TextField(
              onChanged: (val) {
                setState(() {
                  _searchQuery = val.toLowerCase().trim();
                });
              },
              style: TextStyle(fontSize: bodyMedium, color: priText),
              decoration: InputDecoration(
                hintText: 'Search by Order ID, Customer, or Product...',
                hintStyle: TextStyle(fontSize: bodySmall, color: hintColor),
                prefixIcon: Icon(Icons.search_rounded, color: secText, size: 20),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          buildList(expandInline: false),
        ],
      );
    }

    // Desktop: two-column Row
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // LEFT: Completed QC list
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(text: 'Completed QC Records', fontsize: titleMedium, fontWeight: bold, color: priText),
              const SizedBox(height: 4),
              TextWidget(text: 'Click an item to view full details.', fontsize: bodySmall, color: secText),
              const SizedBox(height: 16),
              buildList(expandInline: false),
            ],
          ),
        ),
        const SizedBox(width: 24),

        // RIGHT: Detail panel
        Expanded(
          flex: 3,
          child: _selectedCompletedItem == null
              ? Container(
                  padding: const EdgeInsets.all(40),
                  decoration: BoxDecoration(
                    color: priBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.verified_rounded, size: 48, color: success.withOpacity(0.3)),
                        const SizedBox(height: 16),
                        TextWidget(
                          text: 'Select an order to view its QC details.',
                          fontsize: bodyMedium,
                          color: secText,
                        ),
                      ],
                    ),
                  ),
                )
              : _buildCompletedDetailPanel(_selectedCompletedItem!),
        ),
      ],
    );
  }

  void _showCompletedDetailsDialog(QcItemTarget target) {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: priBg,
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600, maxHeight: 720),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Modal Top Bar
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                  decoration: BoxDecoration(
                    color: pri.withOpacity(0.06),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                    border: Border(bottom: BorderSide(color: borderColor)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified_rounded, color: success, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextWidget(
                          text: 'QC Inspection Details',
                          fontsize: bodyMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        color: secText,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                // Scrollable Modal Body
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: _buildCompletedDetailPanel(target),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompletedDetailPanel(QcItemTarget target) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);
    final isDispatched = target.order.currentStep >= 24 || target.item?.productionStatus == 'dispatched';
    final stageLabel = isDispatched ? 'Dispatched & Closed' : 'Ready for Dispatch';
    final stageColor = isDispatched ? pri : success;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
        border: Border.all(color: success.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: success.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.verified_rounded, color: success, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: '${target.id} - ${target.order.productName}',
                      fontsize: titleMedium,
                      fontWeight: bold,
                      color: pri,
                      maxline: 2,
                      oflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: success.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: TextWidget(text: '✓ QC Passed', fontsize: 10, fontWeight: bold, color: success),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: stageColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: TextWidget(text: stageLabel, fontsize: 10, fontWeight: bold, color: stageColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    TextWidget(text: '${target.productName} • ${target.customerName}${target.spareQuantity > 0 ? " • (+${target.spareQuantity} Spare)" : ""}', fontsize: bodySmall, color: secText),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 16),

          // Order Info
          TextWidget(text: 'Order Information', fontsize: bodySmall, fontWeight: bold, color: secText),
          const SizedBox(height: 12),
          _detailRow('Product', target.productName),
          _detailRow('Customer', target.customerName),
          _detailRow('Quantity', '${target.quantity} units${target.spareQuantity > 0 ? " (+${target.spareQuantity} Spare)" : ""}'),
          _detailRow('Order Date', '${target.order.orderDate.toLocal().day}/${target.order.orderDate.toLocal().month}/${target.order.orderDate.toLocal().year} ${target.order.orderDate.toLocal().hour.toString().padLeft(2, '0')}:${target.order.orderDate.toLocal().minute.toString().padLeft(2, '0')}'),
          _detailRow('Delivery Date', '${target.order.deliveryDate.toLocal().day}/${target.order.deliveryDate.toLocal().month}/${target.order.deliveryDate.toLocal().year} ${target.order.deliveryDate.toLocal().hour.toString().padLeft(2, '0')}:${target.order.deliveryDate.toLocal().minute.toString().padLeft(2, '0')}'),
          const SizedBox(height: 20),

          // Planning Metadata
          TextWidget(text: 'Production Planning Details', fontsize: bodySmall, fontWeight: bold, color: secText),
          const SizedBox(height: 12),
          _detailRow('Assigned Machine', target.machine),
          _detailRow('Assigned Operator', target.operator),
          _detailRow('Production Start Date', target.startDate),
          _detailRow('Production End Date', target.endDate),
          if (target.item != null && (target.item!.componentPhotos.isNotEmpty || (target.item!.componentPhoto != null && target.item!.componentPhoto!.isNotEmpty))) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            TextWidget(text: 'Component Visual Specification', fontsize: bodySmall, fontWeight: bold, color: secText),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Builder(
                  builder: (context) {
                    final listToShow = target.item!.componentPhotos.isNotEmpty
                        ? target.item!.componentPhotos
                        : [target.item!.componentPhoto!];
                    return Container(
                      height: 100,
                      constraints: const BoxConstraints(maxWidth: 240),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        shrinkWrap: true,
                        itemCount: listToShow.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, idx) {
                          final url = listToShow[idx];
                          return InkWell(
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (context) => Dialog(
                                  backgroundColor: Colors.transparent,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      InteractiveViewer(
                                        child: Image.network(
                                          url.startsWith('http') ? url : ApiService.formatFileUrl(url),
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => Container(
                                            color: Colors.white,
                                            padding: const EdgeInsets.all(24),
                                            child: const Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 10,
                                        right: 10,
                                        child: CircleAvatar(
                                          backgroundColor: Colors.black54,
                                          child: IconButton(
                                            icon: const Icon(Icons.close, color: Colors.white),
                                            onPressed: () => Navigator.pop(context),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: borderColor),
                                ),
                                child: Image.network(
                                  url.startsWith('http') ? url : ApiService.formatFileUrl(url),
                                  width: 100,
                                  height: 100,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 100,
                                    height: 100,
                                    color: Colors.grey.shade200,
                                    child: const Icon(Icons.broken_image_rounded, size: 24),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(text: 'Drawing & Specification Sheets', fontsize: 10, fontWeight: FontWeight.bold, color: secText),
                      const SizedBox(height: 6),
                      if (target.item!.componentDocuments == null || target.item!.componentDocuments!.isEmpty)
                        const TextWidget(text: 'No additional drawings attached.', fontsize: 11, color: hintColor)
                      else
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: target.item!.componentDocuments!.map((doc) {
                            final name = doc['name'] ?? 'Drawing';
                            final url = doc['url'] ?? '';
                            return Tooltip(
                              message: 'Open $name',
                              child: InkWell(
                                onTap: () {
                                  if (url.isNotEmpty) {
                                    html.window.open(url.startsWith('http') ? url : ApiService.formatFileUrl(url), '_blank');
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.blue.withOpacity(0.15)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.picture_as_pdf_rounded, size: 12, color: Colors.blue),
                                      const SizedBox(width: 6),
                                      TextWidget(text: name.length > 15 ? '${name.substring(0, 12)}..' : name, fontsize: 11, color: Colors.blue, fontWeight: FontWeight.bold),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          
          const SizedBox(height: 20),

          // QC Result
          TextWidget(text: 'Quality Check Result', fontsize: bodySmall, fontWeight: bold, color: secText),
          const SizedBox(height: 12),
          _checkRow('Visual Defect Analysis (Crack/Burr)', true),
          _checkRow('Dimension Tolerance (+/- 0.05mm)', true),
          _checkRow('Hardness / Stress Test (Sample)', true),
          const SizedBox(height: 24),

          // Action
          Row(
            children: [
              if (!isMobile) ...[
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final qcHtml = """
                          <div style="border: 2px solid #000; padding: 30px; max-width: 600px; margin: 0 auto; background: #fff; box-sizing: border-box; font-family: sans-serif; line-height: 1.5;">
                            <div style="text-align: center; margin-bottom: 25px;">
                              <h2 style="margin: 0; text-transform: uppercase; letter-spacing: 1px; font-size: 18px;">Quality Inspection Certificate</h2>
                              <span style="font-size: 11px; color: #555; font-weight: bold;">${_docSettings.companyName.toUpperCase()} QUALITY ASSURANCE DEPARTMENT</span>
                            </div>
                            <hr style="border: 1px solid #000; margin-bottom: 15px;" />
                            <table style="width: 100%; border-collapse: collapse; margin-bottom: 20px; font-size: 12px; line-height: 1.6;">
                              <tr><td style="font-weight: bold; width: 150px;">Certificate No:</td><td>QCC-${target.id}-${DateTime.now().millisecondsSinceEpoch.toString().substring(10)}</td></tr>
                              <tr><td style="font-weight: bold;">Inspection Date:</td><td>${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}</td></tr>
                              <tr><td style="font-weight: bold;">Customer Name:</td><td>${target.customerName.toUpperCase()}</td></tr>
                              <tr><td style="font-weight: bold;">Order Reference:</td><td>${target.id}</td></tr>
                            </table>
                            
                            <div style="border: 1px solid #000; text-align: center; padding: 6px; font-weight: bold; margin-bottom: 15px; font-size: 12px; background: #f2f2f2; letter-spacing: 0.5px;">Product & Material Particulars</div>
                            <table style="width: 100%; border-collapse: collapse; margin-bottom: 25px; font-size: 12px; line-height: 1.6;">
                              <tr><td style="font-weight: bold; width: 150px;">Item Description:</td><td>${target.productName}</td></tr>
                              <tr><td style="font-weight: bold;">Batch Quantity:</td><td>${target.quantity} units</td></tr>
                              <tr><td style="font-weight: bold;">Machine Line:</td><td>${target.machine}</td></tr>
                              <tr><td style="font-weight: bold;">Operator In-charge:</td><td>${target.operator}</td></tr>
                            </table>
                            
                            <div style="border: 1px solid #000; text-align: center; padding: 6px; font-weight: bold; margin-bottom: 15px; font-size: 12px; background: #f2f2f2; letter-spacing: 0.5px;">Test Parameters & Inspection Results</div>
                            <table style="width: 100%; border-collapse: collapse; border: 1px solid #000; font-size: 11px;" border="1">
                              <thead>
                                <tr style="font-weight: bold; background: #f9f9f9;">
                                  <th style="padding: 8px; text-align: left;">Test Parameter</th>
                                  <th style="padding: 8px; text-align: center;">Required standard</th>
                                  <th style="padding: 8px; text-align: center;">Observed Result</th>
                                  <th style="padding: 8px; text-align: center;">Status</th>
                                </tr>
                              </thead>
                              <tbody>
                                <tr>
                                  <td style="padding: 8px;">Visual Defect Analysis</td>
                                  <td style="padding: 8px; text-align: center;">No Crack / Burr / Dent</td>
                                  <td style="padding: 8px; text-align: center;">Clear surface profile</td>
                                  <td style="padding: 8px; text-align: center; font-weight: bold; color: green;">PASSED</td>
                                </tr>
                                <tr>
                                  <td style="padding: 8px;">Dimension Tolerance check</td>
                                  <td style="padding: 8px; text-align: center;">+/- 0.05mm limit</td>
                                  <td style="padding: 8px; text-align: center;">Within acceptable range</td>
                                  <td style="padding: 8px; text-align: center; font-weight: bold; color: green;">PASSED</td>
                                </tr>
                                <tr>
                                  <td style="padding: 8px;">Hardness & Stress validation</td>
                                  <td style="padding: 8px; text-align: center;">Stress tested sample</td>
                                  <td style="padding: 8px; text-align: center;">No structural deformation</td>
                                  <td style="padding: 8px; text-align: center; font-weight: bold; color: green;">PASSED</td>
                                </tr>
                              </tbody>
                            </table>
                            
                            <p style="font-size: 11px; margin-top: 25px; line-height: 1.5; color: #333;">
                              <b>Conclusion:</b> All verified parameters satisfy the specification guidelines. The batch is certified as <b>Quality Standard Passed (QCP)</b> and approved for dispatch release.
                            </p>
                            
                            <table style="width: 100%; margin-top: 50px; font-size: 11px; line-height: 1.5;">
                              <tr>
                                <td style="vertical-align: bottom;">
                                  <div>Certified By:</div>
                                  <div style="font-weight: bold; margin-top: 20px; font-size: 12px;">QAQC Laboratory Inspector</div>
                                  <div>${_docSettings.companyName}</div>
                                </td>
                                <td style="text-align: right; vertical-align: bottom; width: 200px;">
                                  <div style="border-top: 1px dashed #000; padding-top: 5px; font-weight: bold; font-size: 11px;">Quality Seal / Stamp</div>
                                </td>
                              </tr>
                            </table>
                          </div>
                        """;
                        _printHtml('Quality Inspection Report', qcHtml);
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: pri),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: Icon(Icons.print_rounded, size: 18, color: pri),
                      label: TextWidget(text: 'Print QC Report', fontsize: bodyMedium, fontWeight: bold, color: pri),
                    ),
                  ),
                ),
                if (!isDispatched) const SizedBox(width: 12),
              ],
              if (!isDispatched) ...[
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pushNamed(context, '/dispatch'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: success,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.local_shipping_rounded, size: 18, color: Colors.white),
                      label: TextWidget(text: 'Go to Dispatch', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (isDispatched) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: pri.withOpacity(0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: pri.withOpacity(0.2)),
              ),
              child: Center(
                child: TextWidget(text: '✓ Order Fully Closed & Dispatched', fontsize: bodySmall, fontWeight: bold, color: pri),
              ),
            ),
          ],

        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: TextWidget(text: label, fontsize: bodySmall, fontWeight: semiBold, color: secText),
          ),
          Expanded(
            child: TextWidget(text: value, fontsize: bodySmall, fontWeight: medium, color: priText),
          ),
        ],
      ),
    );
  }

  Widget _checkRow(String label, bool passed) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: passed ? success.withOpacity(0.15) : error.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              passed ? Icons.check_rounded : Icons.close_rounded,
              size: 14,
              color: passed ? success : error,
            ),
          ),
          const SizedBox(width: 10),
          TextWidget(text: label, fontsize: bodySmall, fontWeight: medium, color: priText),
        ],
      ),
    );
  }
}


