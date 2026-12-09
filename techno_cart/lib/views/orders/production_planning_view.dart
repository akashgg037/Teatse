import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:url_launcher/url_launcher.dart';
import 'package:techno_cart/utils/file_picker_helper.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:techno_cart/responsive.dart';
import 'dart:convert';
import 'dart:async';
import 'package:techno_cart/utils/print_util.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/production_kpi_card_widget.dart';
import 'package:techno_cart/widget/handover_setups_table_header_widget.dart';
import 'package:techno_cart/widget/lot_details_info_strip_widget.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/services/employee_service.dart';
import 'package:techno_cart/models/employee_model.dart';
import 'package:techno_cart/services/inventory_service.dart';
import 'package:techno_cart/models/inventory_model.dart';
import 'package:techno_cart/models/tool_model.dart';
import 'package:techno_cart/models/tool_master_model.dart';
import 'package:techno_cart/models/machine_model.dart';
import 'package:techno_cart/services/machine_service.dart';
import 'package:techno_cart/services/tool_master_service.dart';
import 'package:techno_cart/services/unit_master_service.dart';
import 'package:techno_cart/models/unit_master_model.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/models/item_requirement_model.dart';
import 'package:techno_cart/services/item_requirement_service.dart';
import 'package:techno_cart/services/document_settings_service.dart';
import 'package:techno_cart/services/tool_reissue_slip_printer.dart';
import 'package:techno_cart/models/production_history_model.dart';
import 'package:techno_cart/services/production_history_service.dart';


/// Holds the per-product configuration state for the Configure Run panel.
class ProductRunConfig {
  final OrderItemModel item;
  String machine;
  String? operatorId;
  String? selectedMaterialId;
  List<Map<String, dynamic>> selectedTools; // List of maps like: {'code': 'TL-001', 'name': 'Hammer', 'qty': 1}
  String toolSearchQuery;
  bool materialAvailable;
  bool toolKitAvailable;
  String programFileName;
  double issueQty;       // pieces (Nos) of raw material to issue - default 1.0
  double cutLength;      // cut length of each piece
  String issueUnit;      // length unit (mm, m, ft, in) of raw material
  int toolIssueQty;      // qty of toolkit items to issue
  bool isQualityTest;
  int runsPerPiece;      // Number of runs required to produce one piece
  double materialQtyPerPiece; // Raw material quantity required per piece
  bool hasPredefinedConfig; // True if loaded from predefined Item Requirements Master
  ItemRequirementModel? itemRequirement;
  List<ItemSetupRequirement> setups;

  ProductRunConfig({
    required this.item,
    required this.machine,
    this.operatorId,
    this.selectedMaterialId,
    List<Map<String, dynamic>>? selectedTools,
    this.toolSearchQuery = '',
    this.materialAvailable = false,
    this.toolKitAvailable = true, // Default to true to remove toolkit validation block
    this.programFileName = '',
    this.issueQty = 1.0, // Default to 1.0
    this.cutLength = 0.0,
    this.issueUnit = 'mm',
    this.toolIssueQty = 1,
    this.isQualityTest = true, // Quality Test checkbox always default to checked
    this.runsPerPiece = 1,
    this.materialQtyPerPiece = 1.0,
    this.hasPredefinedConfig = false,
    this.itemRequirement,
    List<ItemSetupRequirement>? setups,
  }) : this.selectedTools = selectedTools ?? [],
       this.setups = setups ?? [];

  bool get canGenerate => materialAvailable && operatorId != null && programFileName.isNotEmpty && issueQty > 0;
}

class ProductionPlanningView extends StatefulWidget {
  const ProductionPlanningView({super.key});

  @override
  State<ProductionPlanningView> createState() => _ProductionPlanningViewState();
}

class _ProductionPlanningViewState extends State<ProductionPlanningView> {
  String _searchQuery = '';
  Timer? _searchDebounceTimer;
  final _formKey = GlobalKey<FormState>();

  void _onSearchChanged(String val) {
    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _searchQuery = val.trim().toLowerCase();
        });
      }
    });
  }

  bool get _isOperator => (ApiService.userRole ?? '').toLowerCase().trim() == 'operator';
  bool get _isAdmin {
    final r = (ApiService.userRole ?? '').toLowerCase().trim();
    return r == 'admin' || r == 'superadmin';
  }
  bool get _canViewShopFloor => _isOperator || _isAdmin;

  int _currentSubTab = 0; // 0 = Planning Backlog, 1 = Shop Floor, 2 = WIP, 3 = Production History, 4 = Setup Progress & Shift Handover, 5 = Operator Performance
  int _handoverViewMode = 0; // 0 = Incomplete Shift (Pending Handover Only), 1 = All Lots Progress
  int _operatorTimeframeFilter = 2; // 0 = Daily, 1 = Weekly, 2 = Monthly, 3 = Yearly, 4 = All Time, 5 = Custom
  DateTime? _customSingleDate;
  String _selectedOperatorFilter = 'All Operators';
  String _operatorSearchQuery = '';

  String _getFinancialYearString([DateTime? date]) {
    final d = date ?? DateTime.now();
    final year = d.year;
    final month = d.month;
    final startYr = month >= 4 ? year : year - 1;
    final endYr = startYr + 1;
    return '${startYr.toString().substring(2)}-${endYr.toString().substring(2)}';
  }
  bool _operatorGroupedViewMode = true; // true = Grouped by Job / Setup (Default), false = Raw Work Logs
  bool _allLotsExpanded = false;
  final Set<String> _expandedLotCardKeys = <String>{};
  final Set<String> _collapsedLotCardKeys = <String>{};
  final Set<String> _expandedAlertRequestIds = <String>{};
  final Set<String> _expandedAlertGroupKeys = <String>{};
  final Set<String> _manuallyExpandedSetupKeys = <String>{};

  bool _isLotExpanded(String key, bool isPendingHandover) {
    if (_collapsedLotCardKeys.contains(key)) return false;
    if (_expandedLotCardKeys.contains(key)) return true;
    return _allLotsExpanded;
  }

  void _toggleLotExpansion(String key, bool isPendingHandover) {
    setState(() {
      final currentlyExpanded = _isLotExpanded(key, isPendingHandover);
      if (currentlyExpanded) {
        _expandedLotCardKeys.remove(key);
        _collapsedLotCardKeys.add(key);
      } else {
        _collapsedLotCardKeys.remove(key);
        _expandedLotCardKeys.add(key);
      }
    });
  }

  void _expandAllLots([List<OrderModel>? orders]) {
    setState(() {
      _allLotsExpanded = true;
      _collapsedLotCardKeys.clear();
      _expandedLotCardKeys.clear();
    });
  }

  void _collapseAllLots([List<OrderModel>? orders]) {
    setState(() {
      _allLotsExpanded = false;
      _collapsedLotCardKeys.clear();
      _expandedLotCardKeys.clear();
    });
  }

  bool _isOrderInShiftHandover(OrderModel o) {
    final isFinished = o.status == 'Completed' ||
        o.status == 'QC Passed' ||
        o.status == 'Pending Dispatch' ||
        o.status == 'closed';
    if (isFinished) return false;

    final allItems = o.items.isNotEmpty
        ? o.items
        : [
            OrderItemModel(
              name: o.productName,
              rate: 0.0,
              quantity: o.quantity,
              amount: 0.0,
              assignedMachine: o.assignedMachine,
              assignedOperator: o.assignedOperator,
              productionStatus: o.status,
            )
          ];

    final lotsBaseNames = allItems.where((i) => i.name.contains('Lot#')).map((i) => _getBaseItemName(i.name)).toSet();
    final items = allItems.where((it) {
      if (!it.name.contains('Lot#') && lotsBaseNames.contains(_getBaseItemName(it.name))) return false;
      return true;
    }).toList();

    for (final item in items) {
      final isItemClosed = item.productionStatus == 'done' ||
          item.productionStatus == 'qc' ||
          item.productionStatus == 'qc_passed' ||
          item.productionStatus == 'completed' ||
          item.productionStatus == 'dispatched';
      if (isItemClosed) continue;

      final setups = item.setups.isNotEmpty
          ? item.setups
          : (_itemRequirementMap[_getBaseItemName(item.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);

      if (setups.isEmpty) continue;

      final completedCount = setups.where((s) => s.isCompleted).length;
      final runningCount = setups.where((s) => s.isRunning).length;
      final wipCount = setups.where((s) => s.isWip || (!s.isCompleted && !s.isRunning && (s.completedQty > 0 || (s.remarks != null && (s.remarks!.contains('WIP') || s.remarks!.contains('pcs done')))))).length;

      final hasStarted = completedCount > 0 || runningCount > 0 || wipCount > 0 || item.productionStatus == 'shop_floor';
      final isIncomplete = completedCount < setups.length;

      final hasPendingHandoverFlag = item.isHandoverPending == true || item.handoverStatus == 'pending';

      if (isIncomplete && hasPendingHandoverFlag) {
        return true;
      }
    }
    return false;
  }

  int get _handoverOrdersCount {
    return _allOrders.where(_isOrderInShiftHandover).length;
  }

  List<OrderModel> _pendingOrders = [];
  List<OrderModel> _wipOrders = [];
  List<OrderModel> _historyOrders = [];
  List<ProductionHistoryModel> _productionHistoryLogs = [];
  int _historyViewMode = 0; // 0 = Production History Logs, 1 = Order History Overview
  List<OrderModel> _allOrders = [];
  OrderModel? _selectedHistoryOrder;
  List<EmployeeModel> _operators = [];
  List<MachineModel> _allMachines = [];
  List<MachineModel> _availableMachines = [];
  List<CustomerModel> _customersList = [];
  List<ItemRequirementModel> _allItemRequirements = [];
  Map<String, ItemRequirementModel> _itemRequirementMap = {};
  String? _selectedItemName;
  bool _loading = true;
  bool _submitting = false;
  String? _loadingError;

  OrderModel? _selectedOrder;
  bool _toolkitAvailable = true;

  // Stores stock availability status indexed by Order ID
  final Map<String, bool> _orderAvailability = {};

  final _docSettings = DocumentSettingsService();
  final _machineCtrl = TextEditingController();
  final _programFileCtrl = TextEditingController();
  final _companyNameCtrl = TextEditingController();
  final _proprietorCtrl = TextEditingController();
  final _approvedByCtrl = TextEditingController();
  final _rmApprovedByCtrl = TextEditingController();
  final _toolKitApprovedByCtrl = TextEditingController();
  String? _assignedOperator;
  String? _selectedMaterialId;    // Selected raw material ID
  List<Map<String, dynamic>> _selectedTools = []; // Selected tools list
  List<ItemSetupRequirement> _selectedSetups = []; // Selected setups for single-product mode
  Timer? _setupTickerTimer;
  String _singleProductToolSearchQuery = '';
  bool _showAllocatedToolPicker = false;
  String _allocatedToolDrawerSearchQuery = '';
  final _startCtrl = TextEditingController();
  final _endCtrl = TextEditingController();

  List<RawMaterialModel> _allMaterials = [];
  List<UnitMasterModel> _allUnits = [];
  String _activeDefaultUnit = 'mm';
  List<ToolKitModel> _allToolKits = [];
  List<ToolMasterModel> _masterTools = [];
  double _issueQty = 1.0;          // single-product: pieces (Nos) to issue (starts at 1.0)
  double _cutLength = 0.0;        // single-product: cut length of each piece
  String _issueUnit = 'mm';       // single-product: length unit (mm, m, ft, in)
  int _toolIssueQty = 1;          // single-product: tool kit issue qty
  int _singleRunsPerPiece = 1;     // single-product runs per piece
  bool _singleHasPredefinedConfig = false;
  final _issueQtyCtrl = TextEditingController();
  final _issueQtyFocus = FocusNode();
  bool _issueQtyTouched = false;
  bool _isQualityTest = false;
  // Per-product configs for multi-product orders
  List<ProductRunConfig> _productConfigs = [];
  int _selectedProductConfigIndex = 0;
  OrderItemModel? _selectedShopFloorProductItem;

  final List<String> _machines = [
    'CNC Machine 01',
    'CNC Machine 02',
    'Lathe CNC 01',
    'Milling Center 01'
  ];

  Future<void> _autoFinalizeActiveSetups() async {
    if (_selectedOrder == null) return;
    final runningItems = <MapEntry<OrderItemModel, int>>[];
    for (final item in _selectedOrder!.items) {
      for (final s in item.setups) {
        if (s.isRunning) {
          runningItems.add(MapEntry(item, s.setupNumber));
        }
      }
    }
    for (final entry in runningItems) {
      await _stopSetup(entry.key, entry.value);
    }
  }

  @override
  void initState() {
    super.initState();
    _currentSubTab = _isOperator ? 1 : 0;
    _loadPlanningData();
    _issueQtyCtrl.text = '1';
    AuthService.onLogoutCallback = _autoFinalizeActiveSetups;
    _issueQtyFocus.addListener(() {
      if (!_issueQtyFocus.hasFocus && _issueQtyTouched) {
        _formKey.currentState?.validate();
      }
      if (_issueQtyFocus.hasFocus) {
        setState(() => _issueQtyTouched = true);
      }
    });
    _companyNameCtrl.addListener(() => setState(() {}));
    _proprietorCtrl.addListener(() => setState(() {}));
    _approvedByCtrl.addListener(() => setState(() {}));
    _rmApprovedByCtrl.addListener(() => setState(() {}));
    _toolKitApprovedByCtrl.addListener(() => setState(() {}));
    // Update Equivalent qty label visibility as user types
    _issueQtyCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _autoFinalizeActiveSetups();
    if (AuthService.onLogoutCallback == _autoFinalizeActiveSetups) {
      AuthService.onLogoutCallback = null;
    }
    _searchDebounceTimer?.cancel();
    _setupTickerTimer?.cancel();
    _machineCtrl.dispose();
    _programFileCtrl.dispose();
    _companyNameCtrl.dispose();
    _proprietorCtrl.dispose();
    _approvedByCtrl.dispose();
    _rmApprovedByCtrl.dispose();
    _toolKitApprovedByCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _issueQtyCtrl.dispose();
    _issueQtyFocus.dispose();
    super.dispose();
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '--:--';
    final localDt = dt.toLocal();
    final h = localDt.hour;
    final m = localDt.minute.toString().padLeft(2, '0');
    final s = localDt.second.toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final hour12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$hour12:$m:$s $period';
  }

  void _startSetupTicker() {
    _setupTickerTimer?.cancel();
    _setupTickerTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final activeItem = _selectedShopFloorProductItem;
      final hasRunning = activeItem?.setups.any((s) => s.isRunning) ?? false;
      if (hasRunning) {
        setState(() {});
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _startSetup(OrderItemModel activeItem, int setupNumber) async {
    if (_selectedOrder == null) return;

    // Automatically stop/finalize any active setup timer before starting the new setup
    await _autoFinalizeActiveSetups();

    final opName = ApiService.username ?? _selectedOrder!.assignedOperator;
    final now = DateTime.now();

    final mutableItems = List<OrderItemModel>.from(_selectedOrder!.items);
    final itemIdx = mutableItems.indexWhere((i) => identical(i, activeItem) || i.name == activeItem.name);
    if (itemIdx == -1) return;

    final targetItem = mutableItems[itemIdx];
    final currentSetups = targetItem.setups.isNotEmpty
        ? List<ItemSetupRequirement>.from(targetItem.setups)
        : List<ItemSetupRequirement>.from(
            _itemRequirementMap[_getBaseItemName(targetItem.name).toLowerCase()]?.setups ?? [],
          );

    final setupIdx = currentSetups.indexWhere((s) => s.setupNumber == setupNumber);
    if (setupIdx == -1) return;

    final currentSetup = currentSetups[setupIdx];
    currentSetups[setupIdx] = currentSetup.copyWith(
      status: 'in_progress',
      startTime: now,
      operatorName: opName,
    );

    final updatedItem = targetItem.copyWith(setups: currentSetups);
    mutableItems[itemIdx] = updatedItem;
    final updatedOrder = _selectedOrder!.copyWith(items: mutableItems);

    setState(() {
      _selectedOrder = updatedOrder;
      _selectedShopFloorProductItem = updatedItem;
    });

    _startSetupTicker();

    try {
      await OrderService.updateOrder(updatedOrder);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Setup $setupNumber started successfully.', color: Colors.white),
            backgroundColor: success,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Failed to update setup in database: $e', color: Colors.white),
            backgroundColor: error,
          ),
        );
      }
    }
  }

  Future<void> _stopSetup(OrderItemModel activeItem, int setupNumber) async {
    if (_selectedOrder == null) return;
    final now = DateTime.now();

    final mutableItems = List<OrderItemModel>.from(_selectedOrder!.items);
    final itemIdx = mutableItems.indexWhere((i) => identical(i, activeItem) || i.name == activeItem.name);
    if (itemIdx == -1) return;

    final targetItem = mutableItems[itemIdx];
    final currentSetups = List<ItemSetupRequirement>.from(targetItem.setups);
    final setupIdx = currentSetups.indexWhere((s) => s.setupNumber == setupNumber);
    if (setupIdx == -1) return;

    final currentSetup = currentSetups[setupIdx];
    final start = currentSetup.startTime ?? now;
    final duration = now.difference(start).inSeconds;

    currentSetups[setupIdx] = currentSetup.copyWith(
      status: 'completed',
      clearStartTime: true,
      endTime: now,
      durationSeconds: duration > 0 ? duration : 0,
    );

    final updatedItem = targetItem.copyWith(setups: currentSetups);
    mutableItems[itemIdx] = updatedItem;
    final updatedOrder = _selectedOrder!.copyWith(items: mutableItems);

    if (currentSetups.every((s) => !s.isRunning)) {
      _setupTickerTimer?.cancel();
    }

    setState(() {
      _selectedOrder = updatedOrder;
      _selectedShopFloorProductItem = updatedItem;
    });

    try {
      await OrderService.updateOrder(updatedOrder);
      if (mounted) {
        final allDone = currentSetups.isNotEmpty && currentSetups.every((s) => s.isCompleted);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(
              text: allDone
                  ? 'All setups completed! Job is finished and ready to be marked Done for QC.'
                  : 'Setup $setupNumber completed in ${currentSetups[setupIdx].formattedDuration}.',
              color: Colors.white,
            ),
            backgroundColor: success,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Failed to update setup in database: $e', color: Colors.white),
            backgroundColor: error,
          ),
        );
      }
    }
  }

  void _showOperatorShiftSubmitDialog(OrderItemModel activeItem, List<ItemSetupRequirement> itemSetups) {
    if (_selectedOrder == null) return;
    final order = _selectedOrder!;
    final completedCount = itemSetups.where((s) => s.isCompleted).length;
    final pendingCount = itemSetups.where((s) => s.isPending).length;
    final currentOperator = ApiService.username ?? order.assignedOperator ?? 'Operator';
    final notesCtrl = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            backgroundColor: Colors.white,
            child: Container(
              width: 480,
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: warn.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.schedule_send_rounded, size: 20, color: warn),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(
                                text: 'End Shift & Submit Handover',
                                fontsize: bodyLarge,
                                fontWeight: bold,
                                color: priText,
                              ),
                              TextWidget(
                                text: 'Order: ${order.orderId} • ${activeItem.name}',
                                fontsize: 10.5,
                                color: secText,
                              ),
                            ],
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: isSubmitting ? null : () => Navigator.of(dialogCtx).pop(),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            TextWidget(text: 'Current Shift Op', fontsize: 10, color: secText),
                            const SizedBox(height: 2),
                            TextWidget(text: currentOperator, fontsize: 11.5, fontWeight: bold, color: priText),
                          ],
                        ),
                        Container(width: 1, height: 26, color: borderColor),
                        Column(
                          children: [
                            TextWidget(text: 'Completed Setups', fontsize: 10, color: success),
                            const SizedBox(height: 2),
                            TextWidget(text: '$completedCount Done', fontsize: 11.5, fontWeight: bold, color: success),
                          ],
                        ),
                        Container(width: 1, height: 26, color: borderColor),
                        Column(
                          children: [
                            TextWidget(text: 'Remaining for Next Shift', fontsize: 10, color: warn),
                            const SizedBox(height: 2),
                            TextWidget(text: '$pendingCount Pending', fontsize: 11.5, fontWeight: bold, color: warn),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextWidget(
                    text: 'Shift Handover Notes / Machine Condition (Optional)',
                    fontsize: 11,
                    fontWeight: bold,
                    color: priText,
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: notesCtrl,
                    maxLines: 2,
                    style: TextStyle(fontSize: 12, color: priText),
                    decoration: InputDecoration(
                      hintText: 'e.g. Completed Setup $completedCount, workpiece securely clamped, ready for next operator.',
                      hintStyle: TextStyle(fontSize: 11, color: hintColor),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri)),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: isSubmitting ? null : () => Navigator.of(dialogCtx).pop(),
                        child: TextWidget(text: 'Cancel', fontsize: 12, color: secText),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                setDialogState(() => isSubmitting = true);
                                final notes = notesCtrl.text.trim();

                                try {
                                  final mutableItems = List<OrderItemModel>.from(order.items);
                                  final itemIdx = mutableItems.indexWhere((i) => i.name == activeItem.name);
                                  if (itemIdx != -1) {
                                    final currentSetups = List<ItemSetupRequirement>.from(mutableItems[itemIdx].setups);
                                    for (int i = 0; i < currentSetups.length; i++) {
                                      if (currentSetups[i].isPending && notes.isNotEmpty) {
                                        currentSetups[i] = currentSetups[i].copyWith(remarks: notes);
                                      }
                                    }
                                    mutableItems[itemIdx] = mutableItems[itemIdx].copyWith(
                                      setups: currentSetups,
                                      isHandoverPending: true,
                                      handoverStatus: 'pending',
                                    );
                                  }

                                  final updatedOrder = order.copyWith(
                                    items: mutableItems,
                                    remarks: notes.isNotEmpty ? 'Shift Handover: $notes' : order.remarks,
                                  );

                                  await OrderService.updateOrder(updatedOrder);

                                  if (mounted) {
                                    Navigator.of(dialogCtx).pop();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: const TextWidget(
                                          text: 'Shift submitted! Job is now marked for Shift Handover & Next Operator Assignment.',
                                          color: Colors.white,
                                        ),
                                        backgroundColor: success,
                                        duration: const Duration(seconds: 3),
                                      ),
                                    );
                                    await _loadPlanningData();
                                  }
                                } catch (e) {
                                  setDialogState(() => isSubmitting = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: TextWidget(text: 'Error submitting shift: $e', color: Colors.white), backgroundColor: error),
                                    );
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A2F59),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: isSubmitting
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.check_rounded, size: 16, color: Colors.white),
                        label: TextWidget(
                          text: isSubmitting ? 'Submitting...' : 'Confirm Shift Handover',
                          fontsize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Map<String, String> _getProductSpecs(String productName) {
    final lower = productName.toLowerCase();
    if (lower.contains('cnc')) {
      return {
        'grade': 'EN 24',
        'hardness': 'HRC 30-36',
        'dimension': '8 mm Round x 15"',
      };
    } else if (lower.contains('screw')) {
      return {
        'grade': 'EN 1A',
        'hardness': 'HRC 20-22',
        'dimension': '6 mm Round x 10"',
      };
    } else if (lower.contains('shaft')) {
      return {
        'grade': 'EN 19',
        'hardness': 'HRC 28-32',
        'dimension': '10 mm Round x 12"',
      };
    } else {
      return {
        'grade': 'EN 8',
        'hardness': 'HRC 25-30',
        'dimension': '8 mm Round x 12"',
      };
    }
  }

  double _calculateConvertedBaseQty({
    required double pieces,
    required double cutLength,
    required String lengthUnit,
    required String productName,
    required String baseUnit,
  }) {
    final lowerUnit = lengthUnit.trim().toLowerCase();
    final lowerBase = baseUnit.trim().toLowerCase();

    final specs = _getProductSpecs(productName);
    final dimension = specs['dimension'] ?? '';
    final regex = RegExp(r'(\d+(?:\.\d+)?)\s*mm');
    final match = regex.firstMatch(dimension);
    double sizeVal = 8.0;
    if (match != null) {
      sizeVal = double.tryParse(match.group(1) ?? '') ?? 8.0;
    }

    final weightPerMeter = (sizeVal * sizeVal) / 162.0;

    double cutLengthInMeters = 0.0;
    if (lowerUnit == 'm' || lowerUnit == 'meter') {
      cutLengthInMeters = cutLength;
    } else if (lowerUnit == 'mm') {
      cutLengthInMeters = cutLength / 1000.0;
    } else if (lowerUnit == 'ft' || lowerUnit == 'feet') {
      cutLengthInMeters = cutLength / 3.28084;
    } else if (lowerUnit == 'in' || lowerUnit == 'inch') {
      cutLengthInMeters = (cutLength / 12.0) / 3.28084;
    } else {
      cutLengthInMeters = cutLength;
    }

    final totalLengthInMeters = pieces * cutLengthInMeters;
    final totalWeightInKg = totalLengthInMeters * weightPerMeter;

    if (lowerBase == 'kg' || lowerBase == 'kgs') {
      return totalWeightInKg;
    } else if (lowerBase == 'mt' || lowerBase.contains('metric ton')) {
      return totalWeightInKg / 1000.0;
    }

    return totalLengthInMeters;
  }

  String _getSelectedMaterialBaseUnit(String? materialId) {
    if (materialId == null) return 'Kg';
    final mat = _allMaterials.firstWhere(
      (m) => m.id == materialId,
      orElse: () => RawMaterialModel(id: '', name: '', unit: 'Kg', availableQty: 0, minStockLevel: 0),
    );
    return mat.unit.isNotEmpty ? mat.unit : 'Kg';
  }

  double _parseStandardBarLength(String? materialId, String unit) {
    if (materialId == null) return unit == 'feet' ? 20.0 : 6.096;
    final mat = _allMaterials.firstWhere(
      (m) => m.id == materialId,
      orElse: () => const RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
    );
    if (mat.id.isEmpty) return unit == 'feet' ? 20.0 : 6.096;
    final dim = mat.dimension ?? '';
    final match = RegExp(r'x\s*(\d+(?:\.\d+)?)(?:\s*["\u201d\u2019]|\s*(?:inch|in|ft|feet|m|mm|meter))?').firstMatch(dim);
    if (match != null) {
      final val = double.tryParse(match.group(1) ?? '');
      if (val != null && val > 0) {
        if (dim.contains('"') || dim.contains('in') || dim.contains('inch')) {
          return unit == 'feet' ? val / 12.0 : val * 0.0254;
        } else if (dim.contains("'") || dim.contains('ft') || dim.contains('feet')) {
          return unit == 'feet' ? val : val * 0.3048;
        }
      }
    }
    return unit == 'feet' ? 20.0 : 6.096;
  }

  Map<String, double> _calculateDetailedInventoryDeductions({
    required double runQty,
    required double cutLength,
    required String issueUnit,
    required String? materialId,
    required String productName,
  }) {
    final totalLengthVal = runQty * cutLength;
    double lenInMeters = 0.0;
    final lowerUnit = issueUnit.trim().toLowerCase();
    if (lowerUnit == 'm' || lowerUnit == 'meter') {
      lenInMeters = totalLengthVal;
    } else if (lowerUnit == 'mm') {
      lenInMeters = totalLengthVal / 1000.0;
    } else if (lowerUnit == 'ft' || lowerUnit == 'feet') {
      lenInMeters = totalLengthVal / 3.28084;
    } else if (lowerUnit == 'in' || lowerUnit == 'inch') {
      lenInMeters = (totalLengthVal / 12.0) / 3.28084;
    } else {
      lenInMeters = totalLengthVal;
    }
    final lenInFeet = lenInMeters * 3.28084;

    final baseUnit = _getSelectedMaterialBaseUnit(materialId);
    final weightInKgOrMt = _calculateConvertedBaseQty(
      pieces: runQty,
      cutLength: cutLength,
      lengthUnit: issueUnit,
      productName: productName,
      baseUnit: baseUnit,
    );

    final barLenFt = _parseStandardBarLength(materialId, 'feet');
    final piecesDeducted = (lenInFeet / barLenFt).ceilToDouble();

    return {
      'weight': weightInKgOrMt,
      'pieces': piecesDeducted,
      'feet': lenInFeet,
      'meter': lenInMeters,
    };
  }

  Map<String, String> _getResolvedSpecs({
    required String? materialId,
    required String? materialName,
    required OrderItemModel? orderItem,
  }) {
    RawMaterialModel? mat;
    if (materialId != null && materialId.isNotEmpty) {
      mat = _allMaterials.firstWhere(
        (m) => m.id == materialId,
        orElse: () => RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
      );
    } else if (materialName != null && materialName.isNotEmpty) {
      final cleanName = materialName.split('|')[0].trim();
      mat = _allMaterials.firstWhere(
        (m) => m.name == cleanName,
        orElse: () => RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
      );
    }
    
    // Resolve Grade
    String gradeVal = '';
    if (mat != null && mat.grade != null && mat.grade!.trim().isNotEmpty) {
      gradeVal = mat.grade!.trim();
    }
    if (gradeVal.isEmpty && orderItem != null) {
      gradeVal = orderItem.materialRequired.trim();
    }
    if (gradeVal.isEmpty || gradeVal == 'N/A') {
      final specs = _getProductSpecs(orderItem?.name ?? '');
      gradeVal = specs['grade'] ?? 'EN 24';
    }

    // Resolve Hardness
    String hardnessVal = '';
    if (orderItem != null) {
      hardnessVal = orderItem.hrcRequirement.trim();
    }
    if (hardnessVal.isEmpty || hardnessVal.toLowerCase() == 'na' || hardnessVal.toLowerCase() == 'n/a') {
      if (mat != null && mat.hardness != null && mat.hardness!.trim().isNotEmpty) {
        hardnessVal = mat.hardness!.trim();
      } else {
        final specs = _getProductSpecs(orderItem?.name ?? '');
        hardnessVal = specs['hardness'] ?? 'HRC 32-36';
      }
    }

    // Resolve Dimension
    String dimensionVal = '';
    if (mat != null && mat.id.isNotEmpty) {
      if (mat.dimension != null && mat.dimension!.trim().isNotEmpty) {
        dimensionVal = mat.dimension!.trim();
      } else {
        final shape = (mat.shape ?? '').trim().toLowerCase();
        final size = (mat.size ?? '').trim();
        final width = (mat.width ?? '').trim();
        final thickness = (mat.thickness ?? '').trim();
        if (shape == 'round') {
          dimensionVal = size.isNotEmpty ? '$size mm Round' : mat.name;
        } else if (shape == 'flat') {
          dimensionVal = (width.isNotEmpty && thickness.isNotEmpty)
              ? '$width x $thickness mm Flat'
              : mat.name;
        } else {
          dimensionVal = size.isNotEmpty ? '$size mm' : mat.name;
        }
      }
    }
    if (dimensionVal.isEmpty || dimensionVal == 'N/A') {
      final specs = _getProductSpecs(orderItem?.name ?? '');
      dimensionVal = specs['dimension'] ?? '8 mm Round x 12"';
    }

    return {
      'grade': gradeVal,
      'hardness': hardnessVal,
      'dimension': dimensionVal,
    };
  }

  String _extractCrossSection(String dimension) {
    final regex = RegExp(
      r'\s*[x×]\s*\d+(?:\.\d+)?\s*(?:\x22|\x27|in|ft|inch|inches|feet|foot|meter|meters)\s*$',
      caseSensitive: false,
    );
    return dimension.replaceFirst(regex, '').trim();
  }

  Map<String, dynamic> _getMaterialDisplayStock(RawMaterialModel m) {
    double displayQty = m.availableQty;
    String displayUnit = m.unit;

    final lowerActiveUnit = _activeDefaultUnit.trim().toLowerCase();
    final lowerBaseUnit = m.unit.trim().toLowerCase();

    if (lowerActiveUnit == 'nos' || lowerActiveUnit == 'pieces' || lowerActiveUnit == 'no' || lowerActiveUnit == 'pcs') {
      displayQty = m.pieces.toDouble();
      displayUnit = 'Nos';
    } else if (lowerActiveUnit == 'm' || lowerActiveUnit == 'meter' || lowerActiveUnit == 'meters' || lowerActiveUnit == 'mtr') {
      displayQty = m.meter;
      displayUnit = 'm';
    } else if (lowerActiveUnit == 'ft' || lowerActiveUnit == 'feet') {
      displayQty = m.feet;
      displayUnit = 'ft';
    } else if (lowerActiveUnit == 'mt' || lowerActiveUnit.contains('metric ton')) {
      if (lowerBaseUnit == 'kg' || lowerBaseUnit == 'kgs') {
        displayQty = m.availableQty / 1000.0;
      } else {
        displayQty = m.availableQty;
      }
      displayUnit = 'MT';
    } else if (lowerActiveUnit == 'kg' || lowerActiveUnit == 'kgs') {
      if (lowerBaseUnit == 'mt' || lowerBaseUnit.contains('metric ton')) {
        displayQty = m.availableQty * 1000.0;
      } else {
        displayQty = m.availableQty;
      }
      displayUnit = 'Kg';
    }
    return {
      'qty': displayQty,
      'unit': displayUnit,
    };
  }

  double _getSelectedMaterialAvailableStock(String? selectedId) {
    if (selectedId == null) return 0.0;
    final mat = _allMaterials.firstWhere(
      (m) => m.id == selectedId,
      orElse: () => const RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
    );
    if (mat.id.isEmpty) return 0.0;
    
    return mat.availableQty;
  }

  bool get _materialsAvailable {
    if (_selectedMaterialId == null || _allMaterials.isEmpty) return false;
    final sel = _allMaterials.firstWhere((m) => m.id == _selectedMaterialId, orElse: () => _allMaterials.first);
    final baseUnit = _getSelectedMaterialBaseUnit(_selectedMaterialId);
    final convertedQty = _calculateConvertedBaseQty(
      pieces: _issueQty,
      cutLength: _cutLength,
      lengthUnit: _issueUnit,
      productName: _selectedOrder?.productName ?? '',
      baseUnit: baseUnit,
    );
    return sel.availableQty >= convertedQty;
  }

  bool _isMaterialAvailableForConfig(ProductRunConfig cfg) {
    if (cfg.selectedMaterialId == null || _allMaterials.isEmpty) return false;
    final sel = _allMaterials.firstWhere((m) => m.id == cfg.selectedMaterialId, orElse: () => _allMaterials.first);
    final baseUnit = _getSelectedMaterialBaseUnit(cfg.selectedMaterialId);
    final convertedQty = _calculateConvertedBaseQty(
      pieces: cfg.issueQty,
      cutLength: cfg.cutLength,
      lengthUnit: cfg.issueUnit,
      productName: cfg.item.name,
      baseUnit: baseUnit,
    );
    return sel.availableQty >= convertedQty;
  }

  bool _canGenerate(ProductRunConfig cfg) {
    return _isMaterialAvailableForConfig(cfg) &&
        cfg.toolKitAvailable &&
        cfg.operatorId != null &&
        cfg.operatorId!.isNotEmpty &&
        cfg.machine != null &&
        cfg.machine!.isNotEmpty &&
        cfg.machine != 'Not Assigned' &&
        cfg.programFileName.isNotEmpty;
  }

  bool _checkMaterialAvailabilityForProduct(String productName, List<RawMaterialModel> materials) {
    // If there are NO materials at all in the system → shortage
    if (materials.isEmpty) return false;

    // Check if any material has stock above zero (real stock from purchase orders)
    // The DB now stores materials with codes like "RM-<mongoId>", not hardcoded RM01/RM02
    final hasStock = materials.any((m) => m.availableQty > 0);
    return hasStock;
  }

  bool _isToolAvailable(ToolMasterModel master) {
    return master.status == 'In Stock';
  }

  int _getAvailableToAllocate(String toolCode, {String? activeProductItemName}) {
    final masterIdx = _masterTools.indexWhere((t) => t.code == toolCode);
    if (masterIdx == -1) return 0;
    final totalOwned = _masterTools[masterIdx].quantity;
    
    // Sum active runs in database
    int inUse = 0;
    for (final order in _allOrders) {
      for (final item in order.items) {
        if (item.productionStatus == 'shop_floor') {
          final tools = item.getIssuedTools();
          for (final t in tools) {
            if (t['code'] == toolCode) {
              inUse += (t['qty'] as num?)?.toInt() ?? 1;
            }
          }
        }
      }
    }

    // Sum other drafts in planning screen
    int draftedOthers = 0;
    if (_productConfigs.isNotEmpty) {
      for (final cfg in _productConfigs) {
        if (cfg.item.name != activeProductItemName) {
          for (final t in cfg.selectedTools) {
            if (t['code'] == toolCode) {
              draftedOthers += (t['qty'] as num?)?.toInt() ?? 1;
            }
          }
        }
      }
    }
    
    final remaining = totalOwned - inUse - draftedOthers;
    return remaining < 0 ? 0 : remaining;
  }

  bool _checkToolkitAvailabilityForProduct(String productName, List<ToolKitModel> kits) {
    return _masterTools.any((t) => t.status == 'In Stock');
  }



  Future<void> _openDocumentUrl(String url) async {
    if (url.isEmpty) return;
    final fullUrl = url.startsWith('http') ? url : ApiService.formatFileUrl(url);
    try {
      final uri = Uri.parse(fullUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {}
    try {
      final uri = Uri.parse(fullUrl);
      await launchUrl(uri, mode: LaunchMode.platformDefault);
    } catch (_) {
      try {
        html.window.open(fullUrl, '_blank');
      } catch (_) {}
    }
  }

  Future<void> _uploadDrawingForActiveItem(OrderItemModel activeItem) async {
    final picked = await pickFileBytes();
    if (picked == null || picked['bytes'] == null) return;
    try {
      final uploadRes = await ApiService.uploadFile(
        '/upload-basic',
        picked['name'] ?? 'drawing.pdf',
        picked['bytes'] as List<int>,
      );
      if (uploadRes != null && uploadRes['url'] != null) {
        final docName = picked['name'] ?? 'Engineering Drawing.pdf';
        final docUrl = uploadRes['url'].toString();
        setState(() {
          final currentDocs = List<Map<String, String>>.from(activeItem.componentDocuments ?? []);
          currentDocs.add({'name': docName, 'url': docUrl});
          activeItem.componentDocuments = currentDocs;
        });

        if (_selectedOrder != null) {
          final mutableItems = List<OrderItemModel>.from(_selectedOrder!.items);
          final idx = mutableItems.indexWhere((i) => i.name == activeItem.name);
          if (idx != -1) {
            mutableItems[idx] = activeItem.copyWith(componentDocuments: activeItem.componentDocuments);
            final updatedOrder = _selectedOrder!.copyWith(items: mutableItems);
            _selectedOrder = updatedOrder;
            await OrderService.updateOrder(updatedOrder);
          }
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Drawing "$docName" uploaded successfully!'), backgroundColor: success),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e'), backgroundColor: const Color(0xFFDC2626)),
        );
      }
    }
  }

  void _showDrawingDetailsDialog(BuildContext context, OrderItemModel activeItem, String docName, String docUrl) {
    final specs = _getProductSpecs(activeItem.name);
    final baseName = _getBaseItemName(activeItem.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.picture_as_pdf_rounded, color: Colors.red, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    text: docName,
                    fontsize: 15,
                    fontWeight: bold,
                    color: priText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  TextWidget(
                    text: 'Engineering Component Drawing',
                    fontsize: 10,
                    color: secText,
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    _buildSpecRow('Component Name', activeItem.name),
                    const Divider(height: 14),
                    _buildSpecRow('Drawing Reference', specs['drawingNo'] ?? 'DWG-${baseName.toUpperCase()}-001'),
                    const Divider(height: 14),
                    _buildSpecRow('Material Grade', specs['grade'] ?? 'EN 8'),
                    const Divider(height: 14),
                    _buildSpecRow('Hardness', specs['hardness'] ?? 'HRC 25-30'),
                    const Divider(height: 14),
                    _buildSpecRow('Dimension', specs['dimension'] ?? '8 mm Round x 12"'),
                    const Divider(height: 14),
                    _buildSpecRow('File Status', docUrl.isNotEmpty ? 'PDF Attached (Ready)' : 'No File Linked'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (docUrl.isEmpty) ...[
                TextWidget(
                  text: 'No PDF file is currently attached to this component specification. You can upload the official engineering drawing PDF below.',
                  fontsize: 11,
                  color: secText,
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          if (docUrl.isNotEmpty) ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: pri,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Open PDF'),
              onPressed: () {
                Navigator.pop(ctx);
                _openDocumentUrl(docUrl);
              },
            ),
          ],
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE65100),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.upload_file_rounded, size: 16),
            label: Text(docUrl.isNotEmpty ? 'Replace PDF' : 'Upload Drawing PDF'),
            onPressed: () async {
              Navigator.pop(ctx);
              await _uploadDrawingForActiveItem(activeItem);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextWidget(text: label, fontsize: 11, color: secText, fontWeight: medium),
        TextWidget(text: value, fontsize: 11.5, color: priText, fontWeight: bold),
      ],
    );
  }

  CustomerComponentModel? _getCatalogComponent(String componentName, String customerName, String productName) {
    if (_customersList.isEmpty) return null;
    final cleanCustName = customerName.trim().toLowerCase();
    final custMatch = _customersList.where(
      (c) => c.name.toLowerCase() == cleanCustName
    );
    if (custMatch.isEmpty) return null;
    
    final cleanProdName = productName.trim().toLowerCase();
    final prodMatch = custMatch.first.products.where(
      (p) => p.name.toLowerCase() == cleanProdName
    );
    if (prodMatch.isEmpty) return null;
    
    final cleanCompName = componentName.trim().toLowerCase();
    final compMatch = prodMatch.first.components.where(
      (c) => c.name.toLowerCase() == cleanCompName
    );
    return compMatch.isNotEmpty ? compMatch.first : null;
  }

  Future<void> _loadPlanningData() async {
    try {
      final results = await Future.wait([
        CustomerService.getCustomers(),
        OrderService.getOrders(),
        EmployeeService.getEmployees(),
        InventoryService.getRawMaterials(),
        ToolMasterService.getTools(),
        UnitMasterService.getUnits(),
        ItemRequirementService.getItemRequirements(),
        MachineService.getMachines(),
        DocumentSettingsService.fetchSettings(),
        ProductionHistoryService.getProductionHistory(),
      ]);

      if (!mounted) return;

      if (_companyNameCtrl.text.isEmpty && _docSettings.companyName.isNotEmpty) {
        _companyNameCtrl.text = _docSettings.companyName;
      }
      if (_proprietorCtrl.text.isEmpty && _docSettings.signatoryName.isNotEmpty) {
        _proprietorCtrl.text = _docSettings.signatoryName;
      }
      if (_approvedByCtrl.text.isEmpty && _docSettings.signatoryName.isNotEmpty) {
        _approvedByCtrl.text = _docSettings.signatoryName;
      }
      if (_docSettings.effectiveRawMaterialSignatoryName.isNotEmpty) {
        _rmApprovedByCtrl.text = _docSettings.effectiveRawMaterialSignatoryName;
      }
      if (_docSettings.effectiveToolKitSignatoryName.isNotEmpty) {
        _toolKitApprovedByCtrl.text = _docSettings.effectiveToolKitSignatoryName;
      }

      final customers = results[0] as List<CustomerModel>;
      _customersList = customers;
      final orders = results[1] as List<OrderModel>;
      final employees = results[2] as List<EmployeeModel>;
      final ops = employees.where((e) => e.role == 'operator').toList();
      final rawMaterials = results[3] as List<RawMaterialModel>;
      final kits = <ToolKitModel>[];
      final masterTools = results[4] as List<ToolMasterModel>;
      final units = results[5] as List<UnitMasterModel>;
      final itemReqs = results[6] as List<ItemRequirementModel>;
      final machines = results[7] as List<MachineModel>;
      final availableMachines = machines;
      final prodHistoryLogs = results[9] as List<ProductionHistoryModel>;

      for (var o in orders) {
        for (var item in o.items) {
          final baseName = _getBaseItemName(item.name);
          final cleanBase = baseName.trim().toLowerCase();
          final cleanItem = item.name.trim().toLowerCase();

          // 1. Try exact customer catalog matching
          final catComp = _getCatalogComponent(baseName, o.customerName, o.productName);
          if (catComp != null) {
            if (catComp.photos.isNotEmpty || catComp.photo.isNotEmpty) {
              item.componentPhotos = List<String>.from(catComp.photos.isNotEmpty ? catComp.photos : [catComp.photo]);
              item.componentPhoto = catComp.photo;
            }
            if (catComp.documents.isNotEmpty) {
              item.componentDocuments = catComp.documents.map((d) => {'name': d.name, 'url': d.url}).toList();
            }
          }

          // 2. Try ItemRequirement matching
          final reqMatch = itemReqs.where((ir) {
            final irName = ir.itemName.trim().toLowerCase();
            final irCode = ir.itemCode.trim().toLowerCase();
            final irDesc = ir.description.trim().toLowerCase();
            return irName == cleanBase || irName == cleanItem || irCode == cleanBase || irCode == cleanItem || irDesc == cleanBase;
          });
          if (reqMatch.isNotEmpty) {
            final ir = reqMatch.first;
            if (item.componentPhotos.isEmpty && (item.componentPhoto == null || item.componentPhoto!.isEmpty)) {
              final pList = ir.photos.isNotEmpty ? ir.photos : (ir.photo.isNotEmpty ? [ir.photo] : <String>[]);
              if (pList.isNotEmpty) {
                item.componentPhotos = List<String>.from(pList);
                item.componentPhoto = ir.photo.isNotEmpty ? ir.photo : pList.first;
              }
            }
            if (ir.documents.isNotEmpty && (item.componentDocuments == null || item.componentDocuments!.isEmpty)) {
              item.componentDocuments = ir.documents.map((d) => {'name': d.name, 'url': d.url}).toList();
            }
          }

          // 3. Try searching across all Customer Products & Components
          if (item.componentPhotos.isEmpty || item.componentDocuments == null || item.componentDocuments!.isEmpty) {
            for (final c in customers) {
              for (final p in c.products) {
                for (final comp in p.components) {
                  final cName = comp.name.trim().toLowerCase();
                  if (cName == cleanBase || cName == cleanItem || p.name.trim().toLowerCase() == cleanBase || p.name.trim().toLowerCase() == cleanItem) {
                    if (item.componentPhotos.isEmpty) {
                      final pList = comp.photos.isNotEmpty ? comp.photos : (comp.photo.isNotEmpty ? [comp.photo] : <String>[]);
                      if (pList.isNotEmpty) {
                        item.componentPhotos = List<String>.from(pList);
                        item.componentPhoto = comp.photo.isNotEmpty ? comp.photo : pList.first;
                      }
                    }
                    if (comp.documents.isNotEmpty && (item.componentDocuments == null || item.componentDocuments!.isEmpty)) {
                      item.componentDocuments = comp.documents.map((d) => {'name': d.name, 'url': d.url}).toList();
                    }
                    break;
                  }
                }
                if (item.componentPhotos.isNotEmpty && item.componentDocuments != null && item.componentDocuments!.isNotEmpty) break;
              }
              if (item.componentPhotos.isNotEmpty && item.componentDocuments != null && item.componentDocuments!.isNotEmpty) break;
            }
          }
        }
      }
      final pending = orders.where((o) {
        if (!o.isSentToProduction) return false;
        
        if (o.items.isNotEmpty) {
          return o.items.any((i) => i.productionStatus == 'pending');
        }
        return o.currentStep < 4;
      }).toList();

      final wip = orders.where((o) {
        if (o.items.isNotEmpty) {
          return o.items.any((i) => i.productionStatus == 'wip');
        }
        return o.currentStep == 15 && o.status == 'wip';
      }).toList();

      for (var o in pending) {
        final matsOk = _checkMaterialAvailabilityForProduct(o.productName, rawMaterials);
        final toolsOk = _checkToolkitAvailabilityForProduct(o.productName, kits);
        final isAvailable = matsOk && toolsOk;
        _orderAvailability[o.orderId] = isAvailable;
      }

      final history = orders.where((o) {
        // Include if order-level step is in or past production
        if (o.currentStep >= 9) return true;
        // Also include if any item has moved past 'pending' (went through shop floor, WIP, QC, etc.)
        if (o.items.any((i) => i.productionStatus != 'pending' && i.productionStatus.isNotEmpty)) return true;
        return false;
      }).toList()
        ..sort((a, b) => b.currentStep.compareTo(a.currentStep));

      // Find all active orders for the shop floor tab
      final activeOrders = orders.where((o) => o.status == 'in_production' || o.items.any((i) => i.productionStatus != 'pending')).toList();

      setState(() {
        _productionHistoryLogs = prodHistoryLogs;
        _pendingOrders = pending;
        _wipOrders = wip;
        _historyOrders = history;
        _allOrders = orders;
        _operators = ops;
        _allMaterials = rawMaterials;
        _allUnits = units;
        _allItemRequirements = itemReqs;
        _itemRequirementMap = {};
        for (var r in itemReqs) {
          if (r.itemCode.isNotEmpty) {
            _itemRequirementMap[r.itemCode.trim().toLowerCase()] = r;
          }
          if (r.projectName.isNotEmpty) {
            _itemRequirementMap['${r.itemName.trim().toLowerCase()}::${r.projectName.trim().toLowerCase()}'] = r;
          }
          _itemRequirementMap[r.itemName.trim().toLowerCase()] = r;
        }
        if (units.isNotEmpty) {
          final defaultUnit = units.firstWhere((u) => u.isDefault, orElse: () => units.first);
          _activeDefaultUnit = defaultUnit.name;
          _issueUnit = defaultUnit.name; // Use as default input unit too
        }
        _allToolKits = kits;
        _masterTools = masterTools;
        _allMachines = machines;
        _availableMachines = availableMachines;
        _loadingError = null;
        _loading = false;
      });

      // Only restore selection if the user had already chosen an order.
      // Do NOT auto-select the first order — wait for the user to click.
      if (_selectedOrder != null) {
        final exists = pending.any((o) => o.orderId == _selectedOrder!.orderId);
        if (exists) {
          final updated = pending.firstWhere((o) => o.orderId == _selectedOrder!.orderId);
          _selectOrder(updated, targetItemName: _selectedItemName);
        } else {
          final existsInAll = orders.any((o) => o.orderId == _selectedOrder!.orderId);
          if (existsInAll) {
            final updated = orders.firstWhere((o) => o.orderId == _selectedOrder!.orderId);
            _selectedOrder = updated;
          } else {
            setState(() => _selectedOrder = null);
          }
        }
      }
    } catch (e, stack) {
      print('ERROR IN _loadPlanningData: $e\n$stack');
      if (mounted) {
        setState(() {
          _loadingError = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _selectOrderItem(OrderModel order, String itemName) async {
    setState(() => _selectedItemName = itemName);
    await _selectOrder(order, targetItemName: itemName);
  }

  Future<void> _selectOrder(OrderModel order, {String? targetItemName}) async {
    setState(() {
      _selectedOrder = order;
      _loading = true;
    });

    final results = await Future.wait([
      InventoryService.getRawMaterials(),
      ToolMasterService.getTools(),
    ]);
    final rawMaterials = results[0] as List<RawMaterialModel>;
    final masterTools = results[1] as List<ToolMasterModel>;
    final kits = <ToolKitModel>[];
    _masterTools = masterTools;

    if (_rmApprovedByCtrl.text.isEmpty && _docSettings.effectiveRawMaterialSignatoryName.isNotEmpty) {
      _rmApprovedByCtrl.text = _docSettings.effectiveRawMaterialSignatoryName;
    }
    if (_toolKitApprovedByCtrl.text.isEmpty && _docSettings.effectiveToolKitSignatoryName.isNotEmpty) {
      _toolKitApprovedByCtrl.text = _docSettings.effectiveToolKitSignatoryName;
    }

    final now = DateTime.now();
    final end = now.add(const Duration(days: 3));

    if (order.items.isNotEmpty) {
      // ── Multi-product mode: build one config per product ──────────────
      _allMaterials = rawMaterials;
      _allToolKits = kits;

      // Group pending items by product name to avoid duplicate configs for split pending lots
      final Map<String, List<OrderItemModel>> pendingGrouped = {};
      for (var item in order.items) {
        if (item.productionStatus == 'pending') {
          final baseName = _getBaseItemName(item.name);
          pendingGrouped.putIfAbsent(baseName, () => []).add(item);
        }
      }

      final configs = pendingGrouped.entries.map((entry) {
        final baseName = entry.key;
        final list = entry.value;

        final totalQty = list.fold<int>(0, (s, i) => s + i.quantity);
        final totalProduced = list.fold<int>(0, (s, i) => s + i.producedQty);
        final totalAmt = list.fold<double>(0, (s, i) => s + i.amount);
        final rate = list.isNotEmpty ? list.first.rate : 0.0;

        final consolidatedItem = OrderItemModel(
          name: baseName,
          rate: rate,
          quantity: totalQty,
          amount: totalAmt,
          productionStatus: 'pending',
          producedQty: totalProduced,
        );

        final matsOk = _checkMaterialAvailabilityForProduct(baseName, rawMaterials);

        // ── Auto-populate from Item Requirements Master if available ──
        final req = _findItemRequirement(
          itemName: baseName,
          projectName: list.isNotEmpty ? (list.first.productName ?? order.productName) : order.productName,
        );
        final hasConfig = req != null;

        // Auto-resolve machine
        String machineVal = '';
        if (hasConfig && req.machines.isNotEmpty) {
          final preferredName = req.machines.first.machineName;
          final match = _availableMachines.firstWhere(
            (m) => m.name.toLowerCase() == preferredName.toLowerCase(),
            orElse: () => MachineModel(id: '', code: '', name: preferredName),
          );
          machineVal = match.name;
        }

        // Auto-resolve raw material only if Item Requirement Master is configured
        String? materialIdVal;
        if (hasConfig && req.rawMaterials.isNotEmpty) {
          final reqMat = req.rawMaterials.first;
          final match = rawMaterials.firstWhere(
            (m) => (reqMat.materialId.isNotEmpty && m.id == reqMat.materialId) ||
                   m.name.toLowerCase() == reqMat.materialName.toLowerCase() ||
                   (reqMat.grade.isNotEmpty && m.grade?.toLowerCase() == reqMat.grade.toLowerCase()),
            orElse: () => const RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
          );
          if (match.id.isNotEmpty) materialIdVal = match.id;
        }

        // Auto-resolve cut length and unit
        final cutLenVal = hasConfig && req.rawMaterials.isNotEmpty ? req.rawMaterials.first.cutLength : 0.0;
        final unitVal = hasConfig && req.rawMaterials.isNotEmpty && req.rawMaterials.first.unit.isNotEmpty
            ? req.rawMaterials.first.unit
            : (_activeDefaultUnit.isNotEmpty ? _activeDefaultUnit : 'mm');
        final matQtyPerPieceVal = hasConfig && req.rawMaterials.isNotEmpty ? req.rawMaterials.first.quantityPerPiece : 1.0;

        // Auto-resolve tools only if Item Requirement Master is configured
        List<Map<String, dynamic>> toolsVal = [];
        if (hasConfig && req.tools.isNotEmpty) {
          toolsVal = req.tools.map((t) {
            final prog = t.programFileName.trim().isNotEmpty
                ? t.programFileName.trim()
                : req.programFileName.trim();
            return {
              'code': t.toolCode,
              'name': t.toolName,
              'size': t.size.trim(),
              'sectionName': t.sectionName.trim(),
              'programFileName': prog,
              'qty': t.quantityRequired,
              'condition': 'Good',
            };
          }).toList();
        }

        // Auto-resolve program file name
        final progVal = hasConfig && req.programFileName.isNotEmpty
            ? req.programFileName
            : '';

        final runsPerPieceVal = hasConfig ? req.runsPerPiece : 1;
        final setupsVal = hasConfig && req.setups.isNotEmpty
            ? req.setups.map((s) => s.copyWith()).toList()
            : (consolidatedItem.setups.isNotEmpty
                ? consolidatedItem.setups.map((s) => s.copyWith()).toList()
                : <ItemSetupRequirement>[]);

        return ProductRunConfig(
          item: consolidatedItem,
          machine: machineVal,
          operatorId: (hasConfig && _operators.isNotEmpty) ? _operators.first.employeeId : null,
          selectedMaterialId: materialIdVal,
          selectedTools: toolsVal,
          materialAvailable: matsOk,
          toolKitAvailable: true,
          programFileName: progVal,
          issueQty: 1.0, // Default to 1.0
          cutLength: cutLenVal,
          issueUnit: unitVal,
          toolIssueQty: 1,
          isQualityTest: true,
          runsPerPiece: runsPerPieceVal,
          materialQtyPerPiece: matQtyPerPieceVal,
          hasPredefinedConfig: hasConfig,
          itemRequirement: req,
          setups: setupsVal,
        );
      }).toList();

      int targetIdx = 0;
      if (targetItemName != null) {
        final cleanTarget = _getBaseItemName(targetItemName).toLowerCase();
        final foundIdx = configs.indexWhere((c) => c.item.name.toLowerCase() == cleanTarget);
        if (foundIdx != -1) {
          targetIdx = foundIdx;
        }
      }

      setState(() {
        _productConfigs = configs;
        _selectedProductConfigIndex = targetIdx;
        _loading = false;
      });
    } else {
      // ── Single-product mode: check Item Requirements Master ──────────────
      final req = _findItemRequirement(itemName: order.productName, projectName: order.productName);
      final hasConfig = req != null;

      final matsOk = _checkMaterialAvailabilityForProduct(order.productName, rawMaterials);

      String singleMachine = '';
      if (hasConfig && req.machines.isNotEmpty) {
        final preferredName = req.machines.first.machineName;
        final match = _availableMachines.firstWhere(
          (m) => m.name.toLowerCase() == preferredName.toLowerCase(),
          orElse: () => MachineModel(id: '', code: '', name: preferredName),
        );
        singleMachine = match.name;
      }

      String? singleMatId;
      if (hasConfig && req.rawMaterials.isNotEmpty) {
        final reqMat = req.rawMaterials.first;
        final match = rawMaterials.firstWhere(
          (m) => (reqMat.materialId.isNotEmpty && m.id == reqMat.materialId) ||
                 m.name.toLowerCase() == reqMat.materialName.toLowerCase(),
          orElse: () => const RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
        );
        if (match.id.isNotEmpty) singleMatId = match.id;
      }

      List<Map<String, dynamic>> singleTools = [];
      if (hasConfig && req.tools.isNotEmpty) {
        singleTools = req.tools.map((t) {
          final prog = t.programFileName.trim().isNotEmpty
              ? t.programFileName.trim()
              : req.programFileName.trim();
          return {
            'code': t.toolCode,
            'name': t.toolName,
            'size': t.size.trim(),
            'sectionName': t.sectionName.trim(),
            'programFileName': prog,
            'qty': t.quantityRequired,
            'condition': 'Good',
          };
        }).toList();
      }

      final singleProg = hasConfig && req.programFileName.isNotEmpty
          ? req.programFileName
          : '';

      final singleCutLen = hasConfig && req.rawMaterials.isNotEmpty ? req.rawMaterials.first.cutLength : 0.0;
      final singleUnit = hasConfig && req.rawMaterials.isNotEmpty && req.rawMaterials.first.unit.isNotEmpty
          ? req.rawMaterials.first.unit
          : (_activeDefaultUnit.isNotEmpty ? _activeDefaultUnit : 'mm');

      List<ItemSetupRequirement> singleSetups = [];
      if (hasConfig && req.setups.isNotEmpty) {
        singleSetups = req.setups.map((s) => s.copyWith()).toList();
      } else if (order.items.isNotEmpty && order.items.first.setups.isNotEmpty) {
        singleSetups = order.items.first.setups.map((s) => s.copyWith()).toList();
      }

      setState(() {
        _productConfigs = [];
        _toolkitAvailable = true;
        _machineCtrl.text = singleMachine;
        _programFileCtrl.text = singleProg;
        _assignedOperator = (hasConfig && _operators.isNotEmpty) ? _operators.first.employeeId : null;
        _startCtrl.text = '${now.day}/${now.month}/${now.year}';
        _endCtrl.text = '${end.day}/${end.month}/${end.year}';
        _selectedMaterialId = singleMatId;
        _selectedTools = singleTools;
        _selectedSetups = singleSetups;
        _allMaterials = rawMaterials;
        _allToolKits = kits;
        _issueQty = 1.0;
        _issueQtyCtrl.text = '1'; // Default to 1.0
        _cutLength = singleCutLen;
        _issueUnit = singleUnit;
        _toolIssueQty = 1;
        _singleRunsPerPiece = hasConfig ? req.runsPerPiece : 1;
        _singleHasPredefinedConfig = hasConfig;
        _isQualityTest = true;
        _loading = false;
      });
    }
  }

  void _triggerReleaseFlow() {
    try {
      if (_selectedOrder == null) return;

      // ── Multi-product mode ────────────────────────────────────────────
      if (_productConfigs.isNotEmpty) {
        final readyConfigs = _productConfigs.where((c) => _canGenerate(c)).toList();
        if (readyConfigs.isEmpty) {
          throw 'All products have material or tool kit shortages. Please resolve before generating slips.';
        }
        _showMultiProductSlipDialog(readyConfigs);
        return;
      }

      // ── Single-product mode (unchanged) ──────────────────────────────
      // Read the latest typed value from the controller before validation
      _issueQty = double.tryParse(_issueQtyCtrl.text.trim()) ?? 0.0;
      if (!_formKey.currentState!.validate()) return;
      
      final baseUnit = _getSelectedMaterialBaseUnit(_selectedMaterialId);
      final reqQty = _calculateConvertedBaseQty(
        pieces: _issueQty,
        cutLength: _cutLength,
        lengthUnit: _issueUnit,
        productName: _selectedOrder?.productName ?? '',
        baseUnit: baseUnit,
      );
      
      if (_selectedMaterialId != null) {
        final mat = _allMaterials.firstWhere(
          (m) => m.id == _selectedMaterialId,
          orElse: () => RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
        );
        if (reqQty > mat.availableQty) {
          throw 'Insufficient stock. The requested quantity exceeds the available inventory.';
        }
      }
      if (_machineCtrl.text.trim().isEmpty || _machineCtrl.text.trim() == 'Not Assigned') {
        throw 'Please select Machine Line before starting production.';
      }
      if (_assignedOperator == null || _assignedOperator!.trim().isEmpty || _operators.isEmpty) {
        throw 'Please select Operator In-charge before starting production.';
      }

      final opName = _operators.firstWhere((e) => e.employeeId == _assignedOperator).name;

      final resolvedSpecs = _getResolvedSpecs(
        materialId: _selectedMaterialId,
        materialName: null,
        orderItem: _selectedOrder?.items.firstWhere((i) => i.name == _selectedOrder?.productName, orElse: () => _selectedOrder!.items.first),
      );

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            backgroundColor: priBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: TextWidget(text: 'Production Slip Preview', fontsize: titleMedium, fontWeight: bold, color: priText),
            content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _buildIssueSlipCard(
                      order: _selectedOrder!,
                      isToolSlip: false,
                      opName: opName,
                      machineName: _machineCtrl.text,
                      dateString: _startCtrl.text,
                      selectedMaterialName: _allMaterials
                          .firstWhere((m) => m.id == _selectedMaterialId,
                              orElse: () => RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0))
                          .name,
                      materialIssueQty: _issueQty,
                      cutLength: _cutLength,
                      selectedUnit: _issueUnit,
                      convertedQty: _calculateConvertedBaseQty(
                        pieces: _issueQty,
                        cutLength: _cutLength,
                        lengthUnit: _issueUnit,
                        productName: _selectedOrder?.productName ?? '',
                        baseUnit: _getSelectedMaterialBaseUnit(_selectedMaterialId),
                      ),
                      baseUnit: _getSelectedMaterialBaseUnit(_selectedMaterialId),
                      materialGrade: resolvedSpecs['grade'],
                      materialHardness: resolvedSpecs['hardness'],
                      materialDimension: resolvedSpecs['dimension'],
                    ),
                    const SizedBox(height: 16),
                    _buildIssueSlipCard(
                      order: _selectedOrder!,
                      isToolSlip: true,
                      opName: opName,
                      machineName: _machineCtrl.text,
                      dateString: _startCtrl.text,
                      toolsList: _selectedTools,
                      selectedToolKitName: _selectedTools.isEmpty ? null : _selectedTools.map((t) => '[${t['code']}] ${t['name']}').join(', '),
                      toolIssueQty: _selectedTools.length,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: TextWidget(text: 'Back', fontsize: bodySmall, fontWeight: bold, color: secText),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await _confirmRelease();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: success,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: TextWidget(text: 'Confirm & Release', fontsize: bodySmall, fontWeight: bold, color: Colors.white),
              ),
            ],
          );
        },
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: TextWidget(text: 'Error: $e', fontsize: bodySmall, color: Colors.white), backgroundColor: error),
      );
    }
  }

  Future<void> _confirmRelease() async {
    String baseUnit = _getSelectedMaterialBaseUnit(_selectedMaterialId);
    final reqQty = _calculateConvertedBaseQty(
      pieces: _issueQty,
      cutLength: _cutLength,
      lengthUnit: _issueUnit,
      productName: _selectedOrder?.productName ?? '',
      baseUnit: baseUnit,
    );

    if (_selectedMaterialId != null) {
      final mat = _allMaterials.firstWhere(
        (m) => m.id == _selectedMaterialId,
        orElse: () => RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
      );
      if (reqQty > mat.availableQty) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: TextWidget(text: 'Insufficient Stock', fontsize: titleSmall, fontWeight: bold, color: error),
            content: TextWidget(
              text: 'Insufficient stock. The requested quantity exceeds the available inventory.',
              fontsize: bodyMedium,
              color: priText,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }
    }

    setState(() => _submitting = true);

    final orderId = _selectedOrder!.orderId;
    final opName = _operators.firstWhere((e) => e.employeeId == _assignedOperator).name;

    // ── Resolve raw material + toolkit details ──────────────────────────────
    final materialName = _allMaterials
        .firstWhere((m) => m.id == _selectedMaterialId || m.name == _selectedMaterialId,
            orElse: () => _allMaterials.isNotEmpty
                ? _allMaterials.first
                : const RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0))
        .name;
    final toolName = jsonEncode(_selectedTools);

    baseUnit = _getSelectedMaterialBaseUnit(_selectedMaterialId);
    final deductions = _calculateDetailedInventoryDeductions(
      runQty: _issueQty,
      cutLength: _cutLength,
      issueUnit: _issueUnit,
      materialId: _selectedMaterialId,
      productName: _selectedOrder?.productName ?? '',
    );
    final convertedQty = deductions['weight'] ?? 0.0;

    final dbMaterialName = materialName.isNotEmpty ? "$materialName|$_issueQty|$_cutLength|$_issueUnit" : null;

    final mutableItems = List<OrderItemModel>.from(_selectedOrder!.items);
    final baseName = _getBaseItemName(_selectedOrder!.productName);
    final releasedQty = _issueQty.toInt();

    final pendingItems = mutableItems.where((i) =>
      _getBaseItemName(i.name).toLowerCase() == baseName.toLowerCase() &&
      i.productionStatus == 'pending'
    ).toList();

    if (pendingItems.isNotEmpty) {
      final totalPendingQty = pendingItems.fold<int>(0, (s, i) => s + i.quantity);
      final lotNum = _getNextLotNumber(baseName, _selectedOrder!.items);
      final lotName = '$baseName Lot#$lotNum';
      final itemRate = pendingItems.first.rate;

      // Remove all existing pending items of this product
      mutableItems.removeWhere((i) =>
        _getBaseItemName(i.name).toLowerCase() == baseName.toLowerCase() &&
        i.productionStatus == 'pending'
      );

      final firstPending = pendingItems.first;
      final releasedItem = firstPending.copyWith(
        name: lotName,
        quantity: releasedQty,
        amount: itemRate * releasedQty,
        assignedMachine: _machineCtrl.text,
        assignedOperator: opName,
        productionStatus: 'shop_floor',
        programFileName: _programFileCtrl.text.trim(),
        issuedMaterialName: dbMaterialName,
        issuedMaterialQty: convertedQty,
        issuedToolKitName: toolName,
        issuedToolQty: _selectedTools.length,
        rawMaterialApprovedBy: _rmApprovedByCtrl.text.trim().isNotEmpty
            ? _rmApprovedByCtrl.text.trim()
            : _docSettings.effectiveRawMaterialSignatoryName,
        toolKitApprovedBy: _toolKitApprovedByCtrl.text.trim().isNotEmpty
            ? _toolKitApprovedByCtrl.text.trim()
            : _docSettings.effectiveToolKitSignatoryName,
        producedQty: 0,
        rejectedQty: 0,
        setups: _selectedSetups.map((s) => s.copyWith()).toList(),
      );
      mutableItems.add(releasedItem);

      final remainingQty = totalPendingQty - releasedQty;
      if (remainingQty > 0) {
        final remainingItem = firstPending.copyWith(
          name: baseName,
          quantity: remainingQty,
          amount: itemRate * remainingQty,
          assignedMachine: '',
          assignedOperator: '',
          productionStatus: 'pending',
          programFileName: '',
          issuedMaterialName: '',
          issuedMaterialQty: 0.0,
          issuedToolKitName: '',
          issuedToolQty: 0,
          producedQty: 0,
          rejectedQty: 0,
        );
        mutableItems.add(remainingItem);
      }
      
      _selectedOrder = _selectedOrder!.copyWith(items: mutableItems);
      await OrderService.updateOrder(_selectedOrder!);
    }

    await OrderService.updateOrderPlanningDetails(
      orderId: orderId,
      step: 9,
      status: 'shop_floor',
      machine: _machineCtrl.text,
      operator: _selectedOrder!.items.length <= 1 ? opName : '',
      startDate: _startCtrl.text,
      endDate: _endCtrl.text,
      programFileName: _programFileCtrl.text.trim(),
      issuedMaterialName: dbMaterialName,
      issuedMaterialQty: convertedQty,
      issuedToolKitName: toolName,
      issuedToolQty: _selectedTools.length,
    );

    // ── Issue raw material + toolkit from inventory ──────────────────────────
    await InventoryService.issueForProduction(
      materialId: _selectedMaterialId,
      materialName: materialName.isNotEmpty ? materialName : null,
      qty: convertedQty,
      pieces: deductions['pieces'] ?? 0.0,
      feet: deductions['feet'] ?? 0.0,
      meter: deductions['meter'] ?? 0.0,
      toolName: toolName.isNotEmpty ? toolName : null,
      toolQty: _toolIssueQty,
      operatorName: opName,
      orderId: orderId,
      slipNumber: 'SLIP-${orderId.replaceAll(RegExp(r'\D'), '')}',
      isQualityTest: _isQualityTest,
    );

    // Update machine status
    final selectedMachine = _allMachines.firstWhere((m) => m.name == _machineCtrl.text, orElse: () => const MachineModel(code: '', name: ''));
    if (selectedMachine.id.isNotEmpty) {
      await MachineService.updateMachineStatus(selectedMachine.id, 'In Use');
    }

    setState(() {
      _submitting = false;
      _currentSubTab = _isOperator ? 1 : 2;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: 'Order $orderId slips generated! Dispatched to operator.',
            fontsize: bodySmall,
            fontWeight: semiBold,
            color: Colors.white,
          ),
          backgroundColor: success,
        ),
      );
      _loadPlanningData();
    }
  }


  void _triggerReleaseFlowForProduct(ProductRunConfig cfg) {
    try {
      if (_selectedOrder == null) return;
      // Convert cfg.issueQty (Nos) → physical base unit (Kg/MT) before comparing against stock
      final cfgBaseUnit = _getSelectedMaterialBaseUnit(cfg.selectedMaterialId);
      final cfgReqPhysicalQty = _calculateConvertedBaseQty(
        pieces: cfg.issueQty,
        cutLength: cfg.cutLength,
        lengthUnit: cfg.issueUnit,
        productName: cfg.item.name,
        baseUnit: cfgBaseUnit,
      );
      final avail = _getSelectedMaterialAvailableStock(cfg.selectedMaterialId);
      if (cfgReqPhysicalQty > avail) {
        throw 'Insufficient stock. The requested quantity exceeds the available inventory.';
      }
      if (cfg.machine == null || cfg.machine!.trim().isEmpty || cfg.machine == 'Not Assigned') {
        throw 'Please select Machine Line for "${cfg.item.name}" before starting production.';
      }
      if (cfg.operatorId == null || cfg.operatorId!.trim().isEmpty) {
        throw 'Please select Operator In-charge for "${cfg.item.name}" before starting production.';
      }

      final opName = _operators.firstWhere((e) => e.employeeId == cfg.operatorId).name;
      final now = DateTime.now();
      final dateStr = '${now.day}/${now.month}/${now.year}';

      final resolvedSpecs = _getResolvedSpecs(
        materialId: cfg.selectedMaterialId,
        materialName: null,
        orderItem: cfg.item,
      );

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: priBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: TextWidget(text: 'Production Slip Preview: ${cfg.item.name}', fontsize: titleMedium, fontWeight: bold, color: priText),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _buildIssueSlipCard(
                    order: _selectedOrder!,
                    isToolSlip: false,
                    opName: opName,
                    machineName: cfg.machine,
                    dateString: dateStr,
                    productNameOverride: cfg.item.name,
                    quantityOverride: cfg.item.quantity,
                    selectedMaterialName: _allMaterials
                        .firstWhere((m) => m.id == cfg.selectedMaterialId,
                            orElse: () => RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0))
                        .name,
                    materialIssueQty: cfg.issueQty,
                    cutLength: cfg.cutLength,
                    selectedUnit: cfg.issueUnit,
                    convertedQty: _calculateConvertedBaseQty(
                      pieces: cfg.issueQty,
                      cutLength: cfg.cutLength,
                      lengthUnit: cfg.issueUnit,
                      productName: cfg.item.name,
                      baseUnit: _getSelectedMaterialBaseUnit(cfg.selectedMaterialId),
                    ),
                    baseUnit: _getSelectedMaterialBaseUnit(cfg.selectedMaterialId),
                    materialGrade: resolvedSpecs['grade'],
                    materialHardness: resolvedSpecs['hardness'],
                    materialDimension: resolvedSpecs['dimension'],
                  ),
                  const SizedBox(height: 16),
                  _buildIssueSlipCard(
                    order: _selectedOrder!,
                    isToolSlip: true,
                    opName: opName,
                    machineName: cfg.machine,
                    dateString: dateStr,
                    productNameOverride: cfg.item.name,
                    quantityOverride: cfg.item.quantity,
                    toolsList: cfg.selectedTools,
                    selectedToolKitName: cfg.selectedTools.isEmpty ? null : cfg.selectedTools.map((t) => '[${t['code']}] ${t['name']}').join(', '),
                    toolIssueQty: cfg.selectedTools.length,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: TextWidget(text: 'Back', fontsize: bodySmall, fontWeight: bold, color: secText),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _confirmReleaseForProduct(cfg);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: success,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: TextWidget(text: 'Confirm & Release', fontsize: bodySmall, fontWeight: bold, color: Colors.white),
            ),
          ],
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: TextWidget(text: 'Error: $e', fontsize: bodySmall, color: Colors.white), backgroundColor: error),
      );
    }
  }

  Future<void> _confirmReleaseForProduct(ProductRunConfig cfg) async {
    // Convert cfg.issueQty (Nos) → physical base unit (Kg/MT) before comparing against stock
    final confirmBaseUnit = _getSelectedMaterialBaseUnit(cfg.selectedMaterialId);
    final confirmReqPhysicalQty = _calculateConvertedBaseQty(
      pieces: cfg.issueQty,
      cutLength: cfg.cutLength,
      lengthUnit: cfg.issueUnit,
      productName: cfg.item.name,
      baseUnit: confirmBaseUnit,
    );
    final avail = _getSelectedMaterialAvailableStock(cfg.selectedMaterialId);
    if (confirmReqPhysicalQty > avail) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: TextWidget(text: 'Insufficient Stock', fontsize: titleSmall, fontWeight: bold, color: error),
          content: TextWidget(
            text: 'Insufficient stock. The requested quantity exceeds the available inventory.',
            fontsize: bodyMedium,
            color: priText,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    final orderId = _selectedOrder!.orderId;

    // ── Resolve raw material + toolkit details ──────────────────────────────
    final materialName = _allMaterials
        .firstWhere((m) => m.id == cfg.selectedMaterialId || m.name == cfg.selectedMaterialId,
            orElse: () => _allMaterials.isNotEmpty
                ? _allMaterials.first
                : const RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0))
        .name;
    final toolName = jsonEncode(cfg.selectedTools);

    final baseUnit = _getSelectedMaterialBaseUnit(cfg.selectedMaterialId);
    final deductions = _calculateDetailedInventoryDeductions(
      runQty: cfg.issueQty,
      cutLength: cfg.cutLength,
      issueUnit: cfg.issueUnit,
      materialId: cfg.selectedMaterialId,
      productName: cfg.item.name,
    );
    final convertedQty = deductions['weight'] ?? 0.0;

    // Create a mutable copy of the items list to avoid "Unsupported operation: indexed set" error
    final mutableItems = List<OrderItemModel>.from(_selectedOrder!.items);
    final opName = _operators.firstWhere((e) => e.employeeId == cfg.operatorId).name;
    final itemIndex = mutableItems.indexWhere((i) => i.name == cfg.item.name && (i.productionStatus == 'pending' || i.productionStatus == 'slip_printed'));

    final dbMaterialName = materialName.isNotEmpty ? "$materialName|${cfg.issueQty}|${cfg.cutLength}|${cfg.issueUnit}" : null;

    if (itemIndex != -1) {
      final baseName = _getBaseItemName(cfg.item.name);
      final releasedQty = cfg.issueQty.toInt();

      final pendingItems = mutableItems.where((i) =>
        _getBaseItemName(i.name).toLowerCase() == baseName.toLowerCase() &&
        (i.productionStatus == 'pending' || i.productionStatus == 'slip_printed')
      ).toList();

      final totalPendingQty = pendingItems.fold<int>(0, (s, i) => s + i.quantity);
      final lotNum = _getNextLotNumber(baseName, _selectedOrder!.items);
      final lotName = '$baseName Lot#$lotNum';
      final itemRate = cfg.item.rate;

      // Remove all existing pending items of this product
      mutableItems.removeWhere((i) =>
        _getBaseItemName(i.name).toLowerCase() == baseName.toLowerCase() &&
        (i.productionStatus == 'pending' || i.productionStatus == 'slip_printed')
      );

      final releasedItem = cfg.item.copyWith(
        name: lotName,
        quantity: releasedQty,
        amount: itemRate * releasedQty,
        assignedMachine: cfg.machine,
        assignedOperator: opName,
        productionStatus: 'shop_floor',
        programFileName: cfg.programFileName,
        issuedMaterialName: dbMaterialName,
        issuedMaterialQty: convertedQty,
        issuedToolKitName: toolName,
        issuedToolQty: cfg.selectedTools.length,
        rawMaterialApprovedBy: _rmApprovedByCtrl.text.trim().isNotEmpty
            ? _rmApprovedByCtrl.text.trim()
            : _docSettings.effectiveRawMaterialSignatoryName,
        toolKitApprovedBy: _toolKitApprovedByCtrl.text.trim().isNotEmpty
            ? _toolKitApprovedByCtrl.text.trim()
            : _docSettings.effectiveToolKitSignatoryName,
        producedQty: 0,
        rejectedQty: 0,
        setups: cfg.setups.map((s) => s.copyWith()).toList(),
      );
      mutableItems.add(releasedItem);

      final remainingQty = totalPendingQty - releasedQty;
      if (remainingQty > 0) {
        final remainingItem = cfg.item.copyWith(
          name: baseName,
          quantity: remainingQty,
          amount: itemRate * remainingQty,
          assignedMachine: '',
          assignedOperator: '',
          productionStatus: 'pending',
          programFileName: '',
          issuedMaterialName: '',
          issuedMaterialQty: 0.0,
          issuedToolKitName: '',
          issuedToolQty: 0,
          producedQty: cfg.item.producedQty,
          rejectedQty: cfg.item.rejectedQty,
        );
        mutableItems.add(remainingItem);
      }
      _selectedOrder = _selectedOrder!.copyWith(items: mutableItems);
      await OrderService.updateOrder(_selectedOrder!);
    }

    // ── Issue raw material + toolkit from inventory ──────────────────────────
    await InventoryService.issueForProduction(
      materialId: cfg.selectedMaterialId,
      materialName: materialName.isNotEmpty ? materialName : null,
      qty: convertedQty,
      pieces: deductions['pieces'] ?? 0.0,
      feet: deductions['feet'] ?? 0.0,
      meter: deductions['meter'] ?? 0.0,
      toolName: toolName.isNotEmpty ? toolName : null,
      toolQty: cfg.toolIssueQty,
      operatorName: opName,
      orderId: orderId,
      slipNumber: 'SLIP-${orderId.replaceAll(RegExp(r'\D'), '')}',
      isQualityTest: cfg.isQualityTest,
    );

    // Update machine status
    final selectedMachine = _allMachines.firstWhere((m) => m.name == cfg.machine, orElse: () => const MachineModel(code: '', name: ''));
    if (selectedMachine.id.isNotEmpty) {
      await MachineService.updateMachineStatus(selectedMachine.id, 'In Use');
    }

    // Determine if all items in this order are now started/running
    final allStarted = _selectedOrder!.items.every((i) => i.productionStatus != 'pending');

    // Keep order in step 9 (in_production) as long as it has started/active items
    await OrderService.updateOrderPlanningDetails(
      orderId: orderId,
      step: 9,
      status: 'in_production',
      machine: cfg.machine,
      operator: _selectedOrder!.items.length <= 1 ? opName : '',
      startDate: '',
      endDate: '',
    );

    setState(() {
      _submitting = false;
      _currentSubTab = _isOperator ? 1 : 2;
      if (allStarted) {
        _selectedOrder = null;
        _productConfigs = [];
      } else {
        _productConfigs.removeWhere((c) => c.item.name == cfg.item.name);
      }
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: TextWidget(
          text: 'Production started for ${cfg.item.name}!',
          fontsize: bodySmall, fontWeight: semiBold, color: Colors.white,
        ),
        backgroundColor: success,
      ));
      _loadPlanningData();
    }
  }

  /// Shows a multi-product slip preview dialog grouping slips by product.
  void _showMultiProductSlipDialog(List<ProductRunConfig> readyConfigs) {
    final blockedCount = _productConfigs.length - readyConfigs.length;
    final now = DateTime.now();
    final dateStr = '${now.day}/${now.month}/${now.year}';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: priBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextWidget(text: 'Production Slip Preview', fontsize: titleMedium, fontWeight: bold, color: priText),
            const SizedBox(height: 4),
            TextWidget(
              text: '${readyConfigs.length} of ${_productConfigs.length} products ready  ${blockedCount > 0 ? "• $blockedCount blocked" : ""}',
              fontsize: bodySmall, color: secText,
            ),
          ],
        ),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Blocked products warning banner
                if (blockedCount > 0) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: error.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: error.withOpacity(0.3)),
                    ),
                    child: Row(children: [
                      Icon(Icons.warning_amber_rounded, color: error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: TextWidget(
                        text: '$blockedCount product(s) blocked due to material or tool kit shortage. Slips will NOT be generated for them.',
                        fontsize: bodySmall, color: error,
                      )),
                    ]),
                  ),
                  // Show blocked product names
                  ..._productConfigs.where((c) => !_canGenerate(c)).map((c) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: error.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: error.withOpacity(0.2)),
                      ),
                      child: Row(children: [
                        Icon(Icons.block_rounded, color: error, size: 16),
                        const SizedBox(width: 8),
                        TextWidget(text: '${c.item.name} — BLOCKED (shortage)', fontsize: bodySmall, fontWeight: medium, color: error),
                      ]),
                    ),
                  )),
                  const SizedBox(height: 8),
                  const Divider(),
                  const SizedBox(height: 12),
                ],

                // Slips for each ready product
                ...readyConfigs.expand((cfg) {
                  final opName = _operators.firstWhere(
                    (e) => e.employeeId == cfg.operatorId,
                    orElse: () => _operators.first,
                  ).name;

                  final resolvedSpecs = _getResolvedSpecs(
                    materialId: cfg.selectedMaterialId,
                    materialName: null,
                    orderItem: cfg.item,
                  );

                  return [
                    // Product header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(color: pri.withOpacity(0.07), borderRadius: BorderRadius.circular(8)),
                      child: Row(children: [
                        Icon(Icons.widgets_rounded, color: pri, size: 16),
                        const SizedBox(width: 8),
                        TextWidget(text: '${cfg.item.name} — ${cfg.item.quantity} units → $opName', fontsize: bodySmall, fontWeight: bold, color: pri),
                      ]),
                    ),
                    _buildIssueSlipCard(
                      order: _selectedOrder!,
                      isToolSlip: false,
                      opName: opName,
                      machineName: cfg.machine,
                      dateString: dateStr,
                      productNameOverride: cfg.item.name,
                      quantityOverride: cfg.item.quantity,
                      selectedMaterialName: _allMaterials
                          .firstWhere((m) => m.id == cfg.selectedMaterialId,
                              orElse: () => RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0))
                          .name,
                      materialIssueQty: cfg.issueQty,
                      cutLength: cfg.cutLength,
                      selectedUnit: cfg.issueUnit,
                      convertedQty: _calculateConvertedBaseQty(
                        pieces: cfg.issueQty,
                        cutLength: cfg.cutLength,
                        lengthUnit: cfg.issueUnit,
                        productName: cfg.item.name,
                        baseUnit: _getSelectedMaterialBaseUnit(cfg.selectedMaterialId),
                      ),
                      baseUnit: _getSelectedMaterialBaseUnit(cfg.selectedMaterialId),
                      materialGrade: resolvedSpecs['grade'],
                      materialHardness: resolvedSpecs['hardness'],
                      materialDimension: resolvedSpecs['dimension'],
                    ),
                    const SizedBox(height: 12),
                    _buildIssueSlipCard(
                      order: _selectedOrder!,
                      isToolSlip: true,
                      opName: opName,
                      machineName: cfg.machine,
                      dateString: dateStr,
                      productNameOverride: cfg.item.name,
                      quantityOverride: cfg.item.quantity,
                      toolsList: cfg.selectedTools,
                      selectedToolKitName: cfg.selectedTools.isEmpty ? null : cfg.selectedTools.map((t) => '[${t['code']}] ${t['name']}').join(', '),
                      toolIssueQty: cfg.selectedTools.length,
                    ),
                    const SizedBox(height: 20),
                  ];
                }),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: TextWidget(text: 'Back', fontsize: bodySmall, fontWeight: bold, color: secText),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _confirmMultiRelease(readyConfigs);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: success,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: TextWidget(
              text: 'Confirm & Release ${readyConfigs.length} Slip${readyConfigs.length > 1 ? 's' : ''}',
              fontsize: bodySmall, fontWeight: bold, color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmMultiRelease(List<ProductRunConfig> configs) async {
    setState(() => _submitting = true);
    final orderId = _selectedOrder!.orderId;

    // Update order to in_production using first config's machine/operator
    final firstOp = _operators.firstWhere(
      (e) => e.employeeId == configs.first.operatorId,
      orElse: () => _operators.first,
    );
    await OrderService.updateOrderPlanningDetails(
      orderId: orderId,
      step: 9,
      status: 'in_production',
      machine: configs.first.machine,
      operator: _selectedOrder!.items.length <= 1 ? firstOp.name : '',
      startDate: '',
      endDate: '',
    );

    // Update matching items to 'shop_floor' with operator/machine and issued details
    final mutableItems = List<OrderItemModel>.from(_selectedOrder!.items);
    for (final cfg in configs) {
      final itemIndex = mutableItems.indexWhere((i) => i.name == cfg.item.name);
      if (itemIndex != -1) {
        final materialName = _allMaterials
            .firstWhere((m) => m.id == cfg.selectedMaterialId,
                orElse: () => RawMaterialModel(
                    id: '', name: '', unit: '', availableQty: 0,
                    minStockLevel: 0, supplier: ''))
            .name;
        final toolName = jsonEncode(cfg.selectedTools);
        final opName = _operators.firstWhere(
          (e) => e.employeeId == cfg.operatorId,
          orElse: () => _operators.first,
        ).name;

        final deductions = _calculateDetailedInventoryDeductions(
          runQty: cfg.issueQty,
          cutLength: cfg.cutLength,
          issueUnit: cfg.issueUnit,
          materialId: cfg.selectedMaterialId,
          productName: cfg.item.name,
        );
        final convertedQty = deductions['weight'] ?? 0.0;
        final dbMaterialName = materialName.isNotEmpty ? "$materialName|${cfg.issueQty}|${cfg.cutLength}|${cfg.issueUnit}" : null;

        mutableItems[itemIndex] = cfg.item.copyWith(
          assignedMachine: cfg.machine,
          assignedOperator: opName,
          productionStatus: 'shop_floor',
          programFileName: cfg.programFileName,
          issuedMaterialName: dbMaterialName,
          issuedMaterialQty: convertedQty,
          issuedToolKitName: toolName,
          issuedToolQty: cfg.selectedTools.length,
          rawMaterialApprovedBy: _rmApprovedByCtrl.text.trim().isNotEmpty
              ? _rmApprovedByCtrl.text.trim()
              : _docSettings.effectiveRawMaterialSignatoryName,
          toolKitApprovedBy: _toolKitApprovedByCtrl.text.trim().isNotEmpty
              ? _toolKitApprovedByCtrl.text.trim()
              : _docSettings.effectiveToolKitSignatoryName,
        );

        // ── Issue raw material + toolkit from inventory ──────────────────────────
        await InventoryService.issueForProduction(
          materialId: cfg.selectedMaterialId,
          materialName: materialName.isNotEmpty ? materialName : null,
          qty: convertedQty,
          pieces: deductions['pieces'] ?? 0.0,
          feet: deductions['feet'] ?? 0.0,
          meter: deductions['meter'] ?? 0.0,
          toolName: toolName.isNotEmpty ? toolName : null,
          toolQty: cfg.toolIssueQty,
          operatorName: opName,
          orderId: orderId,
          slipNumber: 'SLIP-${orderId.replaceAll(RegExp(r'\D'), '')}',
          isQualityTest: cfg.isQualityTest,
        );
      }
    }
    _selectedOrder = _selectedOrder!.copyWith(items: mutableItems);
    await OrderService.updateOrder(_selectedOrder!);

    setState(() {
      _submitting = false;
      _selectedOrder = null;
      _productConfigs = [];
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: TextWidget(
          text: '${configs.length} issue slip(s) generated for $orderId!',
          fontsize: bodySmall, fontWeight: semiBold, color: Colors.white,
        ),
        backgroundColor: success,
      ));
      _loadPlanningData();
    }
  }

  void _viewActiveSlip(OrderModel order, {String? productNameOverride, int? quantityOverride}) {
    final activeItem = order.items.firstWhere(
      (i) => i.name == productNameOverride,
      orElse: () => OrderItemModel(
        name: order.productName,
        rate: 0,
        quantity: order.quantity,
        amount: 0,
        assignedMachine: order.assignedMachine,
        assignedOperator: order.assignedOperator,
      ),
    );

    final targetProdName = productNameOverride ?? order.productName;
    final baseTargetName = _getBaseItemName(targetProdName).trim().toLowerCase();

    // Find any matching ProductRunConfig from currently loaded configs
    ProductRunConfig? matchingCfg;
    for (final cfg in _productConfigs) {
      if (cfg.item.name.toLowerCase() == targetProdName.toLowerCase() ||
          _getBaseItemName(cfg.item.name).toLowerCase() == baseTargetName) {
        matchingCfg = cfg;
        break;
      }
    }

    // Find any matching ItemRequirementModel
    final req = _itemRequirementMap[targetProdName.trim().toLowerCase()] ?? _itemRequirementMap[baseTargetName];

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Container(
            width: 680,
            constraints: const BoxConstraints(maxHeight: 750),
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Dark brand green title bar ─────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  decoration: BoxDecoration(
                    color: pri,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 20),
                          const SizedBox(width: 8),
                          TextWidget(
                            text: 'Active Production Slips: $targetProdName',
                            fontsize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
                // ── Scrollable Slips Body ──────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Builder(
                      builder: (context) {
                        final rawMaterialName = (activeItem.issuedMaterialName != null && activeItem.issuedMaterialName!.isNotEmpty)
                            ? activeItem.issuedMaterialName!
                            : (order.issuedMaterialName != null && order.issuedMaterialName!.isNotEmpty)
                                ? order.issuedMaterialName!
                                : '';
                        
                        final parsedMat = _parseIssuedMaterial(rawMaterialName);
                        String cleanMaterialName = (parsedMat['name'] ?? '').toString();
                        if (cleanMaterialName.isEmpty && matchingCfg != null && matchingCfg.selectedMaterialId != null) {
                          final foundMat = _allMaterials.firstWhere(
                            (m) => m.id == matchingCfg!.selectedMaterialId,
                            orElse: () => const RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
                          );
                          if (foundMat.name.isNotEmpty) cleanMaterialName = foundMat.name;
                        }
                        if (cleanMaterialName.isEmpty && req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.materialName.isNotEmpty) {
                          cleanMaterialName = req.rawMaterials.first.materialName;
                        }

                        final pieces = (parsedMat['pieces'] as num?)?.toDouble() ?? 
                            (matchingCfg != null && matchingCfg.issueQty > 0 ? matchingCfg.issueQty : null) ??
                            (quantityOverride?.toDouble() ?? activeItem.quantity.toDouble());
                        
                        final cutLength = (parsedMat['cutLength'] as num?)?.toDouble() ?? 
                            (matchingCfg != null && matchingCfg.cutLength > 0 ? matchingCfg.cutLength : null) ??
                            (req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.cutLength > 0 ? req.rawMaterials.first.cutLength : 0.0);
                        
                        final selectedUnit = (parsedMat['unit'] ?? '').toString().isNotEmpty
                            ? parsedMat['unit'].toString()
                            : (matchingCfg != null && matchingCfg.issueUnit.isNotEmpty ? matchingCfg.issueUnit : (req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.unitOfMeasure.isNotEmpty ? req.rawMaterials.first.unitOfMeasure : 'in'));

                        final double qtyForSlip = pieces > 0 ? pieces : 1.0;

                        final double? convertedQtyVal = rawMaterialName.contains('|') 
                            ? ((activeItem.issuedMaterialQty != null && activeItem.issuedMaterialQty! > 0)
                                ? activeItem.issuedMaterialQty
                                : (order.issuedMaterialQty != null && order.issuedMaterialQty! > 0)
                                    ? order.issuedMaterialQty
                                    : null)
                            : (matchingCfg != null && matchingCfg.issueQty > 0
                                ? _calculateConvertedBaseQty(
                                    pieces: matchingCfg.issueQty,
                                    cutLength: matchingCfg.cutLength > 0 ? matchingCfg.cutLength : (cutLength > 0 ? cutLength : 100),
                                    lengthUnit: matchingCfg.issueUnit,
                                    productName: targetProdName,
                                    baseUnit: _getSelectedMaterialBaseUnit(matchingCfg.selectedMaterialId),
                                  )
                                : null);

                        final matchedMat = _allMaterials.firstWhere(
                          (m) => m.name.toLowerCase() == cleanMaterialName.toLowerCase(),
                          orElse: () => const RawMaterialModel(id: '', name: '', unit: 'Kg', availableQty: 0, minStockLevel: 0),
                        );
                        final baseUnit = matchedMat.unit.isNotEmpty ? matchedMat.unit : 'Kg';

                        final resolvedSpecs = _getResolvedSpecs(
                          materialId: matchingCfg?.selectedMaterialId,
                          materialName: cleanMaterialName.isNotEmpty
                              ? cleanMaterialName
                              : (activeItem.materialRequired.isNotEmpty
                                  ? activeItem.materialRequired
                                  : (req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.materialName.isNotEmpty
                                      ? req.rawMaterials.first.materialName
                                      : 'ALLOY STEEL BAR')),
                          orderItem: activeItem,
                        );

                        final effectiveDate = (order.targetStartDate != null && order.targetStartDate!.isNotEmpty && order.targetStartDate != 'N/A')
                            ? order.targetStartDate!
                            : '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}';

                        String effectiveOp = (activeItem.assignedOperator != null && activeItem.assignedOperator!.isNotEmpty && activeItem.assignedOperator != 'N/A')
                            ? activeItem.assignedOperator!
                            : (order.assignedOperator != null && order.assignedOperator!.isNotEmpty && order.assignedOperator != 'N/A' ? order.assignedOperator! : '');
                        if (effectiveOp.isEmpty && matchingCfg?.operatorId != null) {
                          final foundOp = _operators.firstWhere(
                            (op) => op.employeeId == matchingCfg!.operatorId,
                            orElse: () => _operators.isNotEmpty
                                ? _operators.first
                                : EmployeeModel(employeeId: matchingCfg!.operatorId ?? '', name: matchingCfg!.operatorId ?? '', mobile: '', role: 'operator', joiningDate: DateTime.now()),
                          );
                          effectiveOp = foundOp.name;
                        }
                        if (effectiveOp.isEmpty) effectiveOp = 'RAVI KISAN';

                        String effectiveMachine = (activeItem.assignedMachine != null && activeItem.assignedMachine!.isNotEmpty && activeItem.assignedMachine != 'N/A')
                            ? activeItem.assignedMachine!
                            : (order.assignedMachine != null && order.assignedMachine!.isNotEmpty && order.assignedMachine != 'N/A' ? order.assignedMachine! : '');
                        if (effectiveMachine.isEmpty && matchingCfg?.machine != null && matchingCfg!.machine.isNotEmpty) {
                          effectiveMachine = matchingCfg.machine;
                        }
                        if (effectiveMachine.isEmpty && req != null && req.machines.isNotEmpty && req.machines.first.machineName.isNotEmpty) {
                          effectiveMachine = req.machines.first.machineName;
                        }
                        if (effectiveMachine.isEmpty) effectiveMachine = 'Lathe Alpha';

                        List<dynamic>? resolvedToolsList;
                        final issuedTools = activeItem.getIssuedTools();
                        if (issuedTools.isNotEmpty && !(issuedTools.length == 1 && ((issuedTools.first['code']?.toString() == '[]') || (issuedTools.first['code']?.toString().contains('Tool Kit Set') ?? false)))) {
                          resolvedToolsList = issuedTools;
                        } else if (matchingCfg != null && matchingCfg.selectedTools.isNotEmpty) {
                          resolvedToolsList = matchingCfg.selectedTools;
                        } else if (req != null && req.tools.isNotEmpty) {
                          resolvedToolsList = req.tools.map((t) => {'code': t.toolCode, 'name': t.toolName, 'qty': t.quantityRequired}).toList();
                        } else {
                          final matchingKit = _allToolKits.firstWhere(
                            (k) => k.productName.trim().toLowerCase() == targetProdName.trim().toLowerCase() ||
                                   _getBaseItemName(k.productName).trim().toLowerCase() == baseTargetName,
                            orElse: () => ToolKitModel(productId: '', productName: '', tools: []),
                          );
                          if (matchingKit.tools.isNotEmpty) {
                            resolvedToolsList = matchingKit.tools.map((t) => {'code': t.toolCode, 'name': t.name, 'qty': 1}).toList();
                          }
                        }

                        final savedRmApprover = (activeItem.rawMaterialApprovedBy != null && activeItem.rawMaterialApprovedBy!.trim().isNotEmpty)
                            ? activeItem.rawMaterialApprovedBy!.trim()
                            : (activeItem.productionStatus != 'pending' ? _docSettings.effectiveRawMaterialSignatoryName : null);

                        final savedToolApprover = (activeItem.toolKitApprovedBy != null && activeItem.toolKitApprovedBy!.trim().isNotEmpty)
                            ? activeItem.toolKitApprovedBy!.trim()
                            : (activeItem.productionStatus != 'pending' ? _docSettings.effectiveToolKitSignatoryName : null);

                        return Column(
                          children: [
                            _buildIssueSlipCard(
                              order: order,
                              isToolSlip: false,
                              opName: effectiveOp,
                              machineName: effectiveMachine,
                              dateString: effectiveDate,
                              productNameOverride: productNameOverride,
                              quantityOverride: quantityOverride,
                              selectedMaterialName: cleanMaterialName.isNotEmpty
                                  ? cleanMaterialName
                                  : (activeItem.materialRequired.isNotEmpty
                                      ? activeItem.materialRequired
                                      : (req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.materialName.isNotEmpty
                                          ? req.rawMaterials.first.materialName
                                          : 'ALLOY STEEL BAR')),
                              materialIssueQty: qtyForSlip,
                              cutLength: cutLength > 0 ? cutLength : 100,
                              selectedUnit: selectedUnit,
                              convertedQty: convertedQtyVal ?? (qtyForSlip * (req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.quantityPerPiece > 0 ? req.rawMaterials.first.quantityPerPiece : 39.51)),
                              baseUnit: baseUnit,
                              materialGrade: resolvedSpecs['grade'],
                              materialHardness: resolvedSpecs['hardness'],
                              materialDimension: resolvedSpecs['dimension'],
                              approvedByOverride: savedRmApprover,
                            ),
                            const SizedBox(height: 16),
                            _buildIssueSlipCard(
                              order: order,
                              isToolSlip: true,
                              opName: effectiveOp,
                              machineName: effectiveMachine,
                              dateString: effectiveDate,
                              productNameOverride: productNameOverride,
                              quantityOverride: quantityOverride,
                              toolsList: resolvedToolsList,
                              selectedToolKitName: (activeItem.issuedToolKitName != null && activeItem.issuedToolKitName!.isNotEmpty && !activeItem.issuedToolKitName!.startsWith('['))
                                  ? activeItem.issuedToolKitName
                                  : (order.issuedToolKitName != null && order.issuedToolKitName!.isNotEmpty && !order.issuedToolKitName!.startsWith('['))
                                      ? order.issuedToolKitName
                                      : (productNameOverride != null ? "$productNameOverride Tool Kit Set" : "${order.productName} Tool Kit Set"),
                              toolIssueQty: (activeItem.issuedToolQty != null && activeItem.issuedToolQty! > 0)
                                  ? activeItem.issuedToolQty
                                  : (order.issuedToolQty != null && order.issuedToolQty! > 0)
                                      ? order.issuedToolQty
                                      : (resolvedToolsList != null && resolvedToolsList.isNotEmpty ? resolvedToolsList.length : 1),
                              approvedByOverride: savedToolApprover,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                // ── Bottom Action Bar ──────────────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                    border: Border(top: BorderSide(color: Colors.grey.shade200)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: TextWidget(text: 'Close', fontsize: bodySmall, fontWeight: bold, color: secText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _printOutputReportHtml({
    required OrderModel order,
    required OrderItemModel item,
    required int produced,
    required int rejected,
    required int accepted,
    required String formattedDate,
    required String effectiveMachine,
    required String effectiveOperator,
  }) {
    final displayCompanyName = _docSettings.companyName.trim().isNotEmpty
        ? _docSettings.companyName.trim()
        : (_companyNameCtrl.text.trim().isNotEmpty ? _companyNameCtrl.text.trim() : '');
    final displayTagline = _docSettings.companyDealsIn.trim();
    final displayAddress = _docSettings.companyAddress.trim();
    final displayGstin = _docSettings.companyGstin.trim();
    final displayEmail = _docSettings.companyEmail.trim();
    final logoLetter = _docSettings.logoText.trim().isNotEmpty
        ? _docSettings.logoText.trim().substring(0, 1).toUpperCase()
        : (displayCompanyName.isNotEmpty ? displayCompanyName[0].toUpperCase() : 'T');
    final reportNo = 'POR/${_getFinancialYearString()}/0${order.orderId.replaceAll(RegExp(r'\D'), '')}';
    final logoHtml = _getDocLogoHtml(logoLetter);

    final html = """
      <div style="width: 560px; border: 2.5px solid #0E4D34; border-radius: 6px; box-sizing: border-box; overflow: hidden; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #fff; color: #111;">
        <!-- Header -->
        <div style="border-bottom: 2px solid #0E4D34; padding: 14px 18px; display: flex; justify-content: space-between; align-items: center;">
          <div style="display: flex; align-items: center;">
            $logoHtml
            <div>
              <div style="font-size: 17px; font-weight: bold; color: #0E4D34; letter-spacing: 0.5px;">$displayCompanyName</div>
              <div style="font-size: 9px; font-weight: 600; color: #555; margin-top: 2px;">$displayTagline</div>
            </div>
          </div>
          <div style="background-color: #0E4D34; color: #fff; padding: 6px 12px; font-size: 11px; font-weight: bold; border-radius: 4px;">
            PRODUCTION OUTPUT REPORT
          </div>
        </div>

        <!-- Metadata Banner -->
        <div style="background-color: #F7FBF9; border-bottom: 1px solid #D1E5DD; padding: 8px 18px; display: flex; justify-content: space-between; font-size: 11px; font-weight: bold; color: #0E4D34;">
          <div>Date: <span style="color: #111;">$formattedDate</span></div>
          <div>Order ID: <span style="color: #111;">${order.orderId}</span></div>
          <div>Report No: <span style="color: #111;">$reportNo</span></div>
        </div>

        <!-- Content Body -->
        <div style="padding: 16px 18px;">
          <!-- Product & Machine Info Box -->
          <div style="background-color: #FAFAFA; border: 1px solid #E5E7EB; border-radius: 6px; padding: 12px 14px; margin-bottom: 16px;">
            <div style="display: flex; justify-content: space-between; border-bottom: 1px solid #E5E7EB; padding-bottom: 8px; margin-bottom: 8px;">
              <div style="flex: 6;">
                <div style="font-size: 9px; font-weight: bold; color: #6B7280; text-transform: uppercase;">Product / Lot Description</div>
                <div style="font-size: 14px; font-weight: bold; color: #111827; margin-top: 2px;">${item.name}</div>
              </div>
              <div style="flex: 4; border-left: 1px solid #E5E7EB; padding-left: 12px;">
                <div style="font-size: 9px; font-weight: bold; color: #6B7280; text-transform: uppercase;">Assigned Machine</div>
                <div style="font-size: 13px; font-weight: bold; color: #111827; margin-top: 2px;">$effectiveMachine</div>
              </div>
            </div>
            <div style="display: flex; justify-content: space-between;">
              <div style="flex: 6;">
                <div style="font-size: 9px; font-weight: bold; color: #6B7280; text-transform: uppercase;">Operator In-Charge</div>
                <div style="font-size: 13px; font-weight: bold; color: #111827; margin-top: 2px;">$effectiveOperator</div>
              </div>
              <div style="flex: 4; border-left: 1px solid #E5E7EB; padding-left: 12px;">
                <div style="font-size: 9px; font-weight: bold; color: #6B7280; text-transform: uppercase;">Client / Order</div>
                <div style="font-size: 13px; font-weight: bold; color: #111827; margin-top: 2px;">${order.customerName.isNotEmpty ? order.customerName : 'In-House Production'}</div>
              </div>
            </div>
          </div>

          <!-- Yield Stats Cards -->
          <div style="font-size: 10px; font-weight: bold; color: #0E4D34; margin-bottom: 8px; text-transform: uppercase;">Production & Yield Summary</div>
          <div style="display: flex; justify-content: space-between; gap: 10px; margin-bottom: 16px;">
            <div style="flex: 1; background: #F0FDF4; border: 1px solid #86EFAC; border-radius: 6px; padding: 10px; text-align: center;">
              <div style="font-size: 9px; font-weight: bold; color: #15803D; text-transform: uppercase;">Total Produced</div>
              <div style="font-size: 18px; font-weight: bold; color: #111827; margin-top: 4px;">$produced Nos</div>
            </div>
            <div style="flex: 1; background: #FFF7ED; border: 1px solid #FDBA74; border-radius: 6px; padding: 10px; text-align: center;">
              <div style="font-size: 9px; font-weight: bold; color: #C2410C; text-transform: uppercase;">Rejected Count</div>
              <div style="font-size: 18px; font-weight: bold; color: #EA580C; margin-top: 4px;">$rejected Nos</div>
            </div>
            <div style="flex: 1; background: #ECFDF5; border: 1.5px solid #34D399; border-radius: 6px; padding: 10px; text-align: center;">
              <div style="font-size: 9px; font-weight: bold; color: #047857; text-transform: uppercase;">Accepted Yield</div>
              <div style="font-size: 18px; font-weight: bold; color: #0E4D34; margin-top: 4px;">$accepted Nos</div>
            </div>
          </div>

          <!-- Note -->
          <div style="background-color: #F9FAFB; border: 1px solid #E5E7EB; border-radius: 4px; padding: 6px 10px; font-size: 9px; color: #6B7280; margin-bottom: 20px;">
            &#10003; Certified that the above quantities have been processed, measured, and verified against job specifications.
          </div>

          <!-- Signatures -->
          <div style="display: flex; justify-content: space-between; text-align: left; margin-top: 25px; font-size: 10px;">
            <div>
              <div style="font-weight: bold; color: #0E4D34; margin-bottom: 12px; text-transform: uppercase;">Operator Signature</div>
              <div style="font-weight: bold; border-bottom: 1.5px solid #0E4D34; width: 150px; padding-bottom: 4px; font-size: 11px;">O.P. - $effectiveOperator</div>
            </div>
            <div style="text-align: right;">
              <div style="font-weight: bold; color: #0E4D34; margin-bottom: 12px; text-transform: uppercase;">Supervisor / QC Approval</div>
              <div style="font-family: Georgia, serif; font-style: italic; font-size: 13px; font-weight: bold; color: #0E4D34; border-bottom: 1.5px solid #0E4D34; width: 160px; padding-bottom: 4px;">&#10004; Approved & Verified</div>
            </div>
          </div>
        </div>

        <!-- Footer -->
        <div style="border-top: 2px solid #0E4D34; display: flex; font-size: 9px; min-height: 60px;">
          <div style="width: 65%; padding: 10px 14px; border-right: 1.5px solid #0E4D34; box-sizing: border-box;">
            <div style="font-weight: bold; color: #0E4D34;">FROM: $displayCompanyName</div>
            <div style="color: #666; margin-top: 2px;">$displayAddress</div>
            <div style="color: #666;">GSTIN: $displayGstin  •  Email: $displayEmail</div>
          </div>
          <div style="width: 35%; display: flex; flex-direction: column; justify-content: center; align-items: center; box-sizing: border-box; background: #F7FBF9; padding: 8px;">
            <div style="font-weight: bold; color: #0E4D34; font-size: 10px;">QUALITY VERIFIED</div>
            <div style="color: #555; font-size: 7.5px; margin-top: 2px;">Production Output Certificate</div>
          </div>
        </div>
      </div>
    """;

    printHtmlDocument('Output Report - ${order.orderId}', html);
  }

  String _getDocLogoHtml(String logoLetter) {
    if (_docSettings.showLogo && _docSettings.logoData.trim().isNotEmpty) {
      final logoStr = _docSettings.logoData.trim();
      final src = (logoStr.startsWith('http') || logoStr.startsWith('data:'))
          ? logoStr
          : 'data:image/png;base64,$logoStr';
      return "<img src='$src' style='max-height: 44px; max-width: 44px; object-fit: contain; margin-right: 12px;' />";
    }
    return "<div style='width: 42px; height: 42px; border: 4px solid #0E4D34; border-radius: 50%; display: flex; align-items: center; justify-content: center; font-size: 24px; font-weight: bold; color: #0E4D34; margin-right: 12px;'>$logoLetter</div>";
  }

  Widget _buildCompanyLogoWidget({required String logoLetter, required Color blueColor, double size = 40}) {
    if (_docSettings.showLogo && _docSettings.logoData.trim().isNotEmpty) {
      try {
        final logoStr = _docSettings.logoData.trim();
        if (logoStr.startsWith('http://') || logoStr.startsWith('https://')) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.network(
              logoStr,
              width: size,
              height: size,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _buildFallbackLogoLetter(logoLetter, blueColor, size),
            ),
          );
        }
        String clean = logoStr;
        if (logoStr.contains(',')) clean = logoStr.split(',').last;
        return ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Image.memory(
            base64Decode(clean),
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => _buildFallbackLogoLetter(logoLetter, blueColor, size),
          ),
        );
      } catch (_) {
        return _buildFallbackLogoLetter(logoLetter, blueColor, size);
      }
    }
    return _buildFallbackLogoLetter(logoLetter, blueColor, size);
  }

  Widget _buildFallbackLogoLetter(String logoLetter, Color blueColor, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: blueColor, width: 3),
      ),
      alignment: Alignment.center,
      child: TextWidget(
        text: logoLetter,
        fontsize: size * 0.55,
        fontWeight: bold,
        color: blueColor,
      ),
    );
  }

  Widget _buildPrintableOutputReportCard({
    required OrderModel order,
    required OrderItemModel item,
    required int produced,
    required int rejected,
    required int accepted,
    required String formattedDate,
    required String effectiveMachine,
    required String effectiveOperator,
    required String displayCompanyName,
    required String logoLetter,
    required Color blueColor,
  }) {
    final displayTagline = _docSettings.companyDealsIn.trim();
    final displayAddress = _docSettings.companyAddress.trim();
    final displayGstin = _docSettings.companyGstin.trim();
    final displayEmail = _docSettings.companyEmail.trim();
    final reportNo = 'POR/${_getFinancialYearString()}/0${order.orderId.replaceAll(RegExp(r'\D'), '')}';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: blueColor, width: 2),
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Company Header Bar ─────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: blueColor, width: 1.5)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      _buildCompanyLogoWidget(logoLetter: logoLetter, blueColor: blueColor, size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              text: displayCompanyName,
                              fontsize: 16,
                              fontWeight: bold,
                              color: blueColor,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: displayTagline,
                              fontsize: 8.5,
                              fontWeight: semiBold,
                              color: secText,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: blueColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const TextWidget(
                    text: 'PRODUCTION OUTPUT REPORT',
                    fontsize: 10,
                    fontWeight: bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),

          // ── Document Metadata Banner (Date, Report No, Order ID) ───────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: blueColor.withOpacity(0.05),
              border: Border(bottom: BorderSide(color: blueColor.withOpacity(0.2))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    TextWidget(text: 'Date: ', fontsize: 10.5, fontWeight: bold, color: blueColor),
                    TextWidget(text: formattedDate, fontsize: 10.5, fontWeight: bold, color: priText),
                  ],
                ),
                Row(
                  children: [
                    TextWidget(text: 'Order ID: ', fontsize: 10.5, fontWeight: bold, color: blueColor),
                    TextWidget(text: order.orderId, fontsize: 10.5, fontWeight: bold, color: priText),
                  ],
                ),
                Row(
                  children: [
                    TextWidget(text: 'Report No: ', fontsize: 10.5, fontWeight: bold, color: blueColor),
                    TextWidget(text: reportNo, fontsize: 10.5, fontWeight: bold, color: priText),
                  ],
                ),
              ],
            ),
          ),

          // ── Printable Content ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product & Machine Information Table/Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            flex: 6,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(text: 'PRODUCT / LOT DESCRIPTION', fontsize: 9, fontWeight: bold, color: secText),
                                const SizedBox(height: 3),
                                TextWidget(text: item.name, fontsize: 13.5, fontWeight: bold, color: priText),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 32, color: Colors.grey.shade300),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(text: 'ASSIGNED MACHINE', fontsize: 9, fontWeight: bold, color: secText),
                                const SizedBox(height: 3),
                                TextWidget(text: effectiveMachine, fontsize: 12.5, fontWeight: bold, color: priText),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 14, color: Colors.black12),
                      Row(
                        children: [
                          Expanded(
                            flex: 6,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(text: 'OPERATOR IN-CHARGE', fontsize: 9, fontWeight: bold, color: secText),
                                const SizedBox(height: 3),
                                TextWidget(text: effectiveOperator, fontsize: 12.5, fontWeight: bold, color: priText),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 32, color: Colors.grey.shade300),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(text: 'CLIENT / WORK ORDER', fontsize: 9, fontWeight: bold, color: secText),
                                const SizedBox(height: 3),
                                TextWidget(
                                  text: order.customerName.isNotEmpty ? order.customerName : 'In-House Production',
                                  fontsize: 12.5,
                                  fontWeight: bold,
                                  color: priText,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Yield & Production Results Title
                Row(
                  children: [
                    Icon(Icons.analytics_outlined, size: 15, color: blueColor),
                    const SizedBox(width: 5),
                    TextWidget(text: 'PRODUCTION & YIELD SUMMARY', fontsize: 10, fontWeight: bold, color: blueColor),
                  ],
                ),
                const SizedBox(height: 8),

                // 3 Clean Yield Metric Cards
                Row(
                  children: [
                    // Card 1: Produced
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF86EFAC)),
                        ),
                        child: Column(
                          children: [
                            const TextWidget(text: 'TOTAL PRODUCED', fontsize: 8.5, fontWeight: bold, color: Color(0xFF15803D)),
                            const SizedBox(height: 4),
                            TextWidget(text: '$produced Nos', fontsize: 16, fontWeight: bold, color: priText),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Card 2: Rejected
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFFDBA74)),
                        ),
                        child: Column(
                          children: [
                            const TextWidget(text: 'REJECTED COUNT', fontsize: 8.5, fontWeight: bold, color: Color(0xFFC2410C)),
                            const SizedBox(height: 4),
                            TextWidget(text: '$rejected Nos', fontsize: 16, fontWeight: bold, color: const Color(0xFFEA580C)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Card 3: Accepted
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF34D399), width: 1.5),
                        ),
                        child: Column(
                          children: [
                            const TextWidget(text: 'ACCEPTED YIELD', fontsize: 8.5, fontWeight: bold, color: Color(0xFF047857)),
                            const SizedBox(height: 4),
                            TextWidget(text: '$accepted Nos', fontsize: 16, fontWeight: bold, color: const Color(0xFF0E4D34)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Compliance Note
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified_outlined, size: 14, color: blueColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextWidget(
                          text: 'Certified that the above quantities have been processed, measured, and verified against job specifications.',
                          fontsize: 8.5,
                          color: secText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Signatures
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(text: 'OPERATOR SIGNATURE', fontsize: 8.5, fontWeight: bold, color: blueColor),
                        const SizedBox(height: 10),
                        TextWidget(text: 'O.P. - $effectiveOperator', fontsize: 11.5, fontWeight: bold, color: priText),
                        const SizedBox(height: 3),
                        Container(width: 140, height: 1.5, color: blueColor),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        TextWidget(text: 'SUPERVISOR / QC APPROVAL', fontsize: 8.5, fontWeight: bold, color: blueColor),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle_rounded, size: 15, color: Color(0xFF0E4D34)),
                            const SizedBox(width: 4),
                            TextWidget(
                              text: 'Approved & Verified',
                              fontsize: 12,
                              fontWeight: bold,
                              color: blueColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Container(width: 150, height: 1.5, color: blueColor),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── Company Footer ──────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: blueColor, width: 1.5),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 65,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(text: 'FROM : $displayCompanyName', fontsize: 10, fontWeight: bold, color: blueColor),
                        const SizedBox(height: 2),
                        TextWidget(text: displayAddress, fontsize: 8, color: secText),
                        const SizedBox(height: 1),
                        TextWidget(text: 'GSTIN: $displayGstin  •  Email: $displayEmail', fontsize: 8, color: secText),
                      ],
                    ),
                  ),
                ),
                Container(width: 1.5, height: 56, color: blueColor),
                Expanded(
                  flex: 35,
                  child: Container(
                    height: 56,
                    color: const Color(0xFFF7FBF9),
                    padding: const EdgeInsets.all(6),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextWidget(text: 'QUALITY VERIFIED', fontsize: 9.5, fontWeight: bold, color: blueColor),
                        const SizedBox(height: 2),
                        TextWidget(text: 'Production Output Certificate', fontsize: 7, color: secText),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  void _viewActiveReport(OrderModel order, OrderItemModel item) {
    final produced = item.producedQty > 0 ? item.producedQty : item.quantity;
    final rejected = item.rejectedQty;
    final accepted = (produced - rejected) > 0 ? (produced - rejected) : produced;
    final now = DateTime.now();
    final formattedDate = (order.targetStartDate != null && order.targetStartDate!.isNotEmpty && order.targetStartDate != 'N/A')
        ? order.targetStartDate!
        : '${now.day}/${now.month}/${now.year}';
    final blueColor = pri;

    final displayCompanyName = _docSettings.companyName.trim().isNotEmpty
        ? _docSettings.companyName.trim()
        : (_companyNameCtrl.text.trim().isNotEmpty ? _companyNameCtrl.text.trim() : 'TECHNO HANDS');
    final logoLetter = _docSettings.logoText.trim().isNotEmpty
        ? _docSettings.logoText.trim().substring(0, 1).toUpperCase()
        : (displayCompanyName.isNotEmpty ? displayCompanyName[0].toUpperCase() : 'T');

    final effectiveMachine = (item.assignedMachine != null && item.assignedMachine!.isNotEmpty && item.assignedMachine != 'N/A')
        ? item.assignedMachine!
        : (order.assignedMachine != null && order.assignedMachine!.isNotEmpty && order.assignedMachine != 'N/A' ? order.assignedMachine! : 'Lathe Alpha');

    final effectiveOperator = (item.assignedOperator != null && item.assignedOperator!.isNotEmpty && item.assignedOperator != 'N/A')
        ? item.assignedOperator!
        : (order.assignedOperator != null && order.assignedOperator!.isNotEmpty && order.assignedOperator != 'N/A' ? order.assignedOperator! : 'RAVI KISAN');

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Container(
          width: 650,
          constraints: const BoxConstraints(maxHeight: 700),
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Dark brand green title bar ─────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: pri,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.print_rounded, color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        TextWidget(
                          text: 'Output Report Preview',
                          fontsize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),

              // ── Scrollable report content ──────────────────────────────
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: _buildPrintableOutputReportCard(
                    order: order,
                    item: item,
                    produced: produced,
                    rejected: rejected,
                    accepted: accepted,
                    formattedDate: formattedDate,
                    effectiveMachine: effectiveMachine,
                    effectiveOperator: effectiveOperator,
                    displayCompanyName: displayCompanyName,
                    logoLetter: logoLetter,
                    blueColor: blueColor,
                  ),
                ),
              ),

              // ── Action Buttons Bottom Bar ──────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: priBg,
                  border: Border(top: BorderSide(color: Colors.grey.shade200)),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.grey.shade400),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      child: TextWidget(text: 'Close', fontsize: bodySmall, fontWeight: bold, color: secText),
                    ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _printOutputReportHtml(
                            order: order,
                            item: item,
                            produced: produced,
                            rejected: rejected,
                            accepted: accepted,
                            formattedDate: formattedDate,
                            effectiveMachine: effectiveMachine,
                            effectiveOperator: effectiveOperator,
                          ),
                          icon: Icon(Icons.download_rounded, size: 16, color: pri),
                          label: TextWidget(text: 'Download PDF', fontsize: bodySmall, fontWeight: bold, color: pri),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: pri),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () => _printOutputReportHtml(
                            order: order,
                            item: item,
                            produced: produced,
                            rejected: rejected,
                            accepted: accepted,
                            formattedDate: formattedDate,
                            effectiveMachine: effectiveMachine,
                            effectiveOperator: effectiveOperator,
                          ),
                          icon: const Icon(Icons.print_rounded, size: 16, color: Colors.white),
                          label: const TextWidget(
                            text: 'Print Output Report',
                            fontsize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: pri,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportDetailRow(String label, String value, {bool highlight = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextWidget(
            text: label,
            fontsize: highlight ? bodyMedium : bodySmall,
            fontWeight: highlight ? bold : semiBold,
            color: secText,
          ),
          TextWidget(
            text: value,
            fontsize: highlight ? bodyMedium : bodySmall,
            fontWeight: bold,
            color: color ?? priText,
          ),
        ],
      ),
    );
  }

  Future<void> _markAsDone(OrderModel order, {OrderItemModel? item}) async {
    setState(() => _loading = true);

    if (item != null) {
      // ── Multi-product item completion ──────────────────────────────
      final mutableItems = List<OrderItemModel>.from(order.items);
      final idx = mutableItems.indexWhere((i) => i.name == item.name && i.productionStatus != 'done' && i.productionStatus != 'qc_passed' && i.productionStatus != 'dispatched');
      if (idx != -1) {
        final updated = mutableItems[idx].copyWith(
          productionStatus: 'done', // Mark this product run done (moves to QC!)
          producedQty: item.quantity, // Set producedQty to quantity
        );
        mutableItems[idx] = updated;
      } else {
        final fallbackIdx = mutableItems.indexWhere((i) => i.name == item.name);
        if (fallbackIdx != -1) {
          final updated = mutableItems[fallbackIdx].copyWith(
            productionStatus: 'done',
            producedQty: item.quantity,
          );
          mutableItems[fallbackIdx] = updated;
        }
      }
      
      final updatedOrder = order.copyWith(items: mutableItems);
      await OrderService.updateOrder(updatedOrder);

      // Return toolkit tools back to 'In Stock' so next production can use them
      // Check item-level name first, then order-level, then match by product name
      String? toolKitName = item.issuedToolKitName ?? order.issuedToolKitName;
      if ((toolKitName == null || toolKitName.isEmpty) && _allToolKits.isNotEmpty) {
        // Fallback: find kit by matching product/item name
        final matchedKit = _allToolKits.cast<ToolKitModel?>().firstWhere(
          (k) => k!.productName.toLowerCase() == item.name.toLowerCase(),
          orElse: () => null,
        );
        toolKitName = matchedKit?.productName;
      }
      if (toolKitName != null && toolKitName.isNotEmpty) {
        await InventoryService.returnToolkitFromProduction(
          toolName: toolKitName,
          operatorId: item.assignedOperator ?? order.assignedOperator,
          orderId: order.orderId,
        );
      }


      // If all items in the order are completed (either 'done', 'qc_passed', or 'dispatched')
      // progress parent order step to Quality Check
      final allFinished = mutableItems.every((i) => i.productionStatus == 'done' || i.productionStatus == 'qc_passed' || i.productionStatus == 'dispatched');
      await OrderService.updateOrderPlanningDetails(
        orderId: order.orderId,
        step: allFinished ? 14 : 9,
        status: allFinished ? 'quality_check' : 'in_production',
        machine: order.assignedMachine ?? '',
        operator: order.assignedOperator ?? '',
        startDate: order.targetStartDate ?? '',
        endDate: order.targetEndDate ?? '',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(
              text: 'Product "${item.name}" completed! Sent to QC Inspection.',
              fontsize: bodySmall,
              fontWeight: semiBold,
              color: Colors.white,
            ),
            backgroundColor: success,
          ),
        );
      }
    } else {
      // ── Single-product order completion ─────────────────────────────
      // Return toolkit tools back to 'In Stock' before marking complete
      final toolKitName = order.issuedToolKitName;
      if (toolKitName != null && toolKitName.isNotEmpty) {
        await InventoryService.returnToolkitFromProduction(
          toolName: toolKitName,
          operatorId: order.assignedOperator,
          orderId: order.orderId,
        );
      }

      await OrderService.updateOrderStep(order.orderId, 14, 'quality_check');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(
              text: 'Order ${order.orderId} production completed! Moved to Quality Inspection.',
              fontsize: bodySmall,
              fontWeight: semiBold,
              color: Colors.white,
            ),
            backgroundColor: success,
          ),
        );
      }
    }

    _loadPlanningData();
  }

  String _getBaseItemName(String name) {
    final idx = name.indexOf(' Lot#');
    if (idx != -1) {
      return name.substring(0, idx);
    }
    return name;
  }

  ItemRequirementModel? _findItemRequirement({
    String? itemName,
    String? itemCode,
    String? projectName,
    String? orderProductName,
  }) {
    if (_allItemRequirements.isEmpty) return null;

    final code = (itemCode ?? '').trim().toLowerCase();
    if (code.isNotEmpty) {
      for (final r in _allItemRequirements) {
        if (r.itemCode.trim().toLowerCase() == code) return r;
      }
    }

    final rawName = (itemName ?? '').trim();
    final cleanName = _getBaseItemName(rawName).trim().toLowerCase();
    final proj = (projectName ?? orderProductName ?? '').trim().toLowerCase();

    // 1. Match by cleanName AND project/description
    if (cleanName.isNotEmpty && proj.isNotEmpty) {
      for (final r in _allItemRequirements) {
        if (r.itemName.trim().toLowerCase() == cleanName) {
          final rProj = r.projectName.trim().toLowerCase();
          final rDesc = r.description.trim().toLowerCase();
          if ((rProj.isNotEmpty && (rProj.contains(proj) || proj.contains(rProj))) ||
              (rDesc.isNotEmpty && (rDesc.contains(proj) || proj.contains(rDesc)))) {
            return r;
          }
        }
      }
    }

    // 2. Check if cleanName has bracket/parenthesis token like (680) or [F-OL_680]
    if (cleanName.isNotEmpty) {
      final tokenMatch = RegExp(r'[\(\[]([^\)\]]+)[\)\]]').firstMatch(rawName);
      if (tokenMatch != null) {
        final token = tokenMatch.group(1)!.trim().toLowerCase();
        for (final r in _allItemRequirements) {
          if (r.itemName.trim().toLowerCase() == cleanName) {
            final rCode = r.itemCode.trim().toLowerCase();
            final rProj = r.projectName.trim().toLowerCase();
            if ((rCode.isNotEmpty && (rCode.contains(token) || token.contains(rCode))) ||
                (rProj.isNotEmpty && (rProj.contains(token) || token.contains(rProj)))) {
              return r;
            }
          }
        }
      }
    }

    // 3. Fallback: match by cleanName
    if (cleanName.isNotEmpty) {
      for (final r in _allItemRequirements) {
        if (r.itemName.trim().toLowerCase() == cleanName) return r;
      }
    }

    return _itemRequirementMap[cleanName] ?? _itemRequirementMap[rawName.toLowerCase()];
  }

  int _getNextLotNumber(String baseName, List<OrderItemModel> items) {
    final activeOrDoneCount = items.where((i) {
      final itemBase = _getBaseItemName(i.name);
      return itemBase.toLowerCase() == baseName.toLowerCase() && i.productionStatus != 'pending';
    }).length;
    return activeOrDoneCount + 1;
  }

  Map<String, dynamic> _parseIssuedMaterial(String? dbMaterialString) {
    if (dbMaterialString == null || dbMaterialString.isEmpty) {
      return {
        'name': '',
        'pieces': 1.0,
        'cutLength': 0.0,
        'unit': 'in',
      };
    }
    final parts = dbMaterialString.split('|');
    if (parts.length >= 4) {
      return {
        'name': parts[0],
        'pieces': double.tryParse(parts[1]) ?? 1.0,
        'cutLength': double.tryParse(parts[2]) ?? 0.0,
        'unit': parts[3],
      };
    } else if (parts.length == 3) {
      return {
        'name': parts[0],
        'pieces': double.tryParse(parts[1]) ?? 1.0,
        'cutLength': 0.0,
        'unit': parts[2],
      };
    } else {
      return {
        'name': dbMaterialString,
        'pieces': 1.0,
        'cutLength': 0.0,
        'unit': 'in',
      };
    }
  }

  List<Map<String, dynamic>> _extractToolsForSlip({
    List<dynamic>? toolsList,
    String? selectedToolKitName,
    String? productName,
  }) {
    List<Map<String, dynamic>> rawList = [];

    if (toolsList != null && toolsList.isNotEmpty) {
      for (final item in toolsList) {
        if (item is Map) {
          final code = item['code']?.toString() ?? item['toolCode']?.toString() ?? item['id']?.toString() ?? 'TL';
          final name = item['name']?.toString() ?? item['toolName']?.toString() ?? item['description']?.toString() ?? 'Tool Item';
          final size = item['size']?.toString() ?? item['toolSize']?.toString() ?? '';
          final sec = item['sectionName']?.toString() ?? item['toolSectionNo']?.toString() ?? item['sectionNo'] ?? '';
          final prog = item['programFileName']?.toString() ?? item['ncProgramFileName']?.toString() ?? item['programFile'] ?? item['ncProgram'] ?? '';
          if (!code.contains('Tool Kit Set') && !name.contains('Tool Kit Set') && code != '[]' && name != '[]') {
            rawList.add({
              'code': code,
              'name': name,
              'size': size,
              'sectionName': sec,
              'programFileName': prog,
              'qty': item['qty'] != null ? (int.tryParse(item['qty'].toString()) ?? 1) : 1,
            });
          }
        } else if (item is ToolModel) {
          rawList.add({
            'code': item.toolCode,
            'name': item.name,
            'size': '',
            'sectionName': '',
            'programFileName': '',
            'qty': 1,
          });
        } else if (item is ToolKitItemModel) {
          rawList.add({
            'code': item.toolCode,
            'name': item.name,
            'size': '',
            'sectionName': '',
            'programFileName': '',
            'qty': item.requiredQty,
          });
        } else if (item is ToolMasterModel) {
          rawList.add({
            'code': item.code,
            'name': item.name,
            'size': item.size,
            'sectionName': '',
            'programFileName': '',
            'qty': 1,
          });
        }
      }
    }

    if (rawList.isEmpty && selectedToolKitName != null && selectedToolKitName.trim().isNotEmpty && selectedToolKitName.trim() != '[]' && selectedToolKitName.trim() != 'null') {
      final trimmed = selectedToolKitName.trim();
      if (trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is List) {
            for (final item in decoded) {
              if (item is Map) {
                rawList.add({
                  'code': item['code']?.toString() ?? item['toolCode']?.toString() ?? 'TL',
                  'name': item['name']?.toString() ?? item['toolName']?.toString() ?? 'Tool Item',
                  'size': item['size']?.toString() ?? item['toolSize']?.toString() ?? '',
                  'sectionName': item['sectionName']?.toString() ?? item['toolSectionNo']?.toString() ?? item['sectionNo'] ?? '',
                  'programFileName': item['programFileName']?.toString() ?? item['ncProgramFileName']?.toString() ?? item['ncProgram'] ?? item['programFile'] ?? '',
                  'qty': item['qty'] != null ? (int.tryParse(item['qty'].toString()) ?? 1) : 1,
                });
              }
            }
          }
        } catch (_) {}

        if (rawList.isEmpty) {
          final regex = RegExp(r'\[([^\]]+)\]\s*([^,\[]+)');
          final matches = regex.allMatches(trimmed);
          if (matches.isNotEmpty) {
            for (final m in matches) {
              final code = m.group(1)?.trim() ?? '';
              final name = m.group(2)?.trim() ?? '';
              if (code.isNotEmpty || name.isNotEmpty) {
                rawList.add({
                  'code': code.isNotEmpty ? code : 'TL',
                  'name': name.isNotEmpty ? name : 'Tool Item',
                  'size': '',
                  'sectionName': '',
                  'programFileName': '',
                  'qty': 1,
                });
              }
            }
          }
        }
      }

      if (rawList.isEmpty && !trimmed.startsWith('[')) {
        final cleanKitName = _getBaseItemName(trimmed).trim().toLowerCase();
        final matchingKit = _allToolKits.firstWhere(
          (k) => k.productName.toLowerCase() == trimmed.toLowerCase() ||
                 _getBaseItemName(k.productName).toLowerCase() == cleanKitName ||
                 k.productId.toLowerCase() == trimmed.toLowerCase(),
          orElse: () => ToolKitModel(productId: '', productName: '', tools: []),
        );
        if (matchingKit.tools.isNotEmpty) {
          rawList = matchingKit.tools.map((t) => {
            'code': t.toolCode,
            'name': t.name,
            'size': '',
            'sectionName': '',
            'programFileName': '',
            'qty': 1,
          }).toList();
        }
      }
    }

    final prod = productName ?? '';
    final baseName = _getBaseItemName(prod).trim().toLowerCase();

    if (rawList.isEmpty) {
      // Check _productConfigs
      for (final cfg in _productConfigs) {
        if (cfg.item.name.toLowerCase() == prod.toLowerCase() ||
            _getBaseItemName(cfg.item.name).toLowerCase() == baseName) {
          if (cfg.selectedTools.isNotEmpty) {
            rawList = cfg.selectedTools.map((t) => {
              'code': t['code']?.toString() ?? t['toolCode']?.toString() ?? 'TL',
              'name': t['name']?.toString() ?? t['toolName']?.toString() ?? 'Tool Item',
              'size': t['size']?.toString() ?? t['toolSize']?.toString() ?? '',
              'sectionName': t['sectionName']?.toString() ?? t['toolSectionNo']?.toString() ?? t['sectionNo'] ?? '',
              'programFileName': t['programFileName']?.toString() ?? t['ncProgramFileName']?.toString() ?? t['programFile'] ?? t['ncProgram'] ?? '',
              'qty': t['qty'] != null ? (int.tryParse(t['qty'].toString()) ?? 1) : 1,
            }).toList();
            break;
          }
        }
      }
    }

    if (rawList.isEmpty) {
      // Check _itemRequirementMap
      final req = _itemRequirementMap[prod.trim().toLowerCase()] ?? _itemRequirementMap[baseName];
      if (req != null && req.tools.isNotEmpty) {
        rawList = req.tools.map((t) => {
          'code': t.toolCode,
          'name': t.toolName,
          'size': t.size.trim(),
          'sectionName': t.sectionName.trim(),
          'programFileName': t.programFileName.trim().isNotEmpty ? t.programFileName.trim() : req.programFileName.trim(),
          'qty': t.quantityRequired,
        }).toList();
      }
    }

    if (rawList.isEmpty && prod.trim().isNotEmpty) {
      final matchingKit = _allToolKits.firstWhere(
        (k) => k.productName.toLowerCase() == prod.trim().toLowerCase() ||
               _getBaseItemName(k.productName).toLowerCase() == baseName,
        orElse: () => ToolKitModel(productId: '', productName: '', tools: []),
      );
      if (matchingKit.tools.isNotEmpty) {
        rawList = matchingKit.tools.map((t) => {
          'code': t.toolCode,
          'name': t.name,
          'size': '',
          'sectionName': '',
          'programFileName': '',
          'qty': 1,
        }).toList();
      }
    }

    // If rawList is empty, leave it empty (no hardcoded mock tools)

    // ── Auto-enrich all tools from Item Requirements Master (Size, Section No & NC Program) ──
    ItemRequirementModel? matchedReq = _findItemRequirement(itemName: prod, projectName: _selectedOrder?.productName) ??
        _itemRequirementMap[prod.trim().toLowerCase()] ?? _itemRequirementMap[baseName];
    if (matchedReq == null) {
      for (final entry in _itemRequirementMap.values) {
        final eb = _getBaseItemName(entry.itemName).trim().toLowerCase();
        if (eb == baseName || eb == prod.trim().toLowerCase() || entry.itemName.trim().toLowerCase() == baseName || entry.itemName.trim().toLowerCase() == prod.trim().toLowerCase()) {
          matchedReq = entry;
          break;
        }
      }
    }

    final enriched = rawList.map((t) {
      final map = Map<String, dynamic>.from(t);
      final code = (map['code'] ?? map['toolCode'] ?? '').toString().trim().toLowerCase();
      final name = (map['name'] ?? map['toolName'] ?? '').toString().trim().toLowerCase();
      var size = (map['size'] ?? map['toolSize'] ?? '').toString().trim();
      var sec = (map['sectionName'] ?? map['toolSectionNo'] ?? map['sectionNo'] ?? '').toString().trim();
      var prog = (map['programFileName'] ?? map['ncProgramFileName'] ?? map['programFile'] ?? map['ncProgram'] ?? '').toString().trim();

      if (matchedReq != null) {
        for (final rt in matchedReq.tools) {
          final rCode = rt.toolCode.trim().toLowerCase();
          final rName = rt.toolName.trim().toLowerCase();
          final isCodeMatch = code.isNotEmpty && rCode.isNotEmpty && (code == rCode || code.contains(rCode) || rCode.contains(code));
          final isNameMatch = name.isNotEmpty && rName.isNotEmpty && (name == rName || name.contains(rName) || rName.contains(name));
          if (isCodeMatch || isNameMatch) {
            if (size.isEmpty && rt.size.trim().isNotEmpty) {
              size = rt.size.trim();
            }
            if (sec.isEmpty && rt.sectionName.trim().isNotEmpty) {
              sec = rt.sectionName.trim();
            }
            if (prog.isEmpty && rt.programFileName.trim().isNotEmpty) {
              prog = rt.programFileName.trim();
            }
            break;
          }
        }
        if (prog.isEmpty && matchedReq.programFileName.trim().isNotEmpty) {
          prog = matchedReq.programFileName.trim();
        }
      }

      if (size.isEmpty && _masterTools.isNotEmpty) {
        final mList = _masterTools.where((m) => m.code.trim().toLowerCase() == code);
        if (mList.isNotEmpty && mList.first.size.trim().isNotEmpty) {
          size = mList.first.size.trim();
        }
      }

      map['size'] = size;
      map['sectionName'] = sec;
      map['programFileName'] = prog;
      return map;
    }).toList();

    // Group tools sharing the same NC program together
    final sortedList = List<Map<String, dynamic>>.from(enriched);
    sortedList.sort((a, b) {
      final progA = (a['programFileName'] ?? '').toString().trim().toLowerCase();
      final progB = (b['programFileName'] ?? '').toString().trim().toLowerCase();
      if (progA.isNotEmpty && progB.isEmpty) return -1;
      if (progA.isEmpty && progB.isNotEmpty) return 1;
      final progComp = progA.compareTo(progB);
      if (progComp != 0) return progComp;

      final secA = (a['sectionName'] ?? '').toString().trim().toLowerCase();
      final secB = (b['sectionName'] ?? '').toString().trim().toLowerCase();
      final secComp = secA.compareTo(secB);
      if (secComp != 0) return secComp;

      final nameA = (a['name'] ?? '').toString().trim().toLowerCase();
      final nameB = (b['name'] ?? '').toString().trim().toLowerCase();
      return nameA.compareTo(nameB);
    });

    return sortedList;
  }

  void _printSlipHtml({
    required OrderModel order,
    required bool isToolSlip,
    required String opName,
    required String machineName,
    required String dateString,
    required String productName,
    required int quantity,
    String? selectedMaterialName,
    double? materialIssueQty,
    double? cutLength,
    String? selectedUnit,
    double? convertedQty,
    String? baseUnit,
    List<dynamic>? toolsList,
    String? selectedToolKitName,
    int? toolIssueQty,
    String? materialGrade,
    String? materialHardness,
    String? materialDimension,
    String? approvedByOverride,
  }) {
    final specs = _getProductSpecs(productName);
    final slipTitle = isToolSlip ? "TOOL KIT SLIP" : "RAW MATERIAL SLIP";
    final slipNo = isToolSlip 
        ? "TKS/${_getFinancialYearString()}/0${order.orderId.replaceAll(RegExp(r'\D'), '')}"
        : "RMS/${_getFinancialYearString()}/0${order.orderId.replaceAll(RegExp(r'\D'), '')}";

    final grade = materialGrade ?? specs['grade'] ?? 'EN 24';
    final hardness = materialHardness ?? specs['hardness'] ?? 'HRC 30-36';
    
    final sizeDim = _extractCrossSection(materialDimension ?? specs['dimension'] ?? '8 mm Round');
    final dimension = cutLength != null && cutLength > 0
        ? "$sizeDim &times; ${cutLength.toStringAsFixed(cutLength == cutLength.roundToDouble() ? 0 : 2)} ${selectedUnit ?? 'in'}"
        : materialDimension ?? specs['dimension'] ?? '8 mm Round';

    final displayMaterialName = selectedMaterialName ?? productName;
    final displayMaterialQty = materialIssueQty != null ? materialIssueQty.toStringAsFixed(materialIssueQty == materialIssueQty.roundToDouble() ? 0 : 2) : "$quantity";

    final extractedTools = _extractToolsForSlip(
      toolsList: toolsList,
      selectedToolKitName: selectedToolKitName,
      productName: productName,
    );

    final String cleanToolKitTitle;
    if (selectedToolKitName != null && !selectedToolKitName.trim().startsWith('[') && selectedToolKitName.trim().length < 50) {
      cleanToolKitTitle = selectedToolKitName.trim();
    } else {
      cleanToolKitTitle = "$productName Tool Kit Set";
    }

    final companyName = _docSettings.companyName.trim().isNotEmpty
        ? _docSettings.companyName.trim()
        : (_companyNameCtrl.text.trim().isNotEmpty ? _companyNameCtrl.text.trim() : '');
    final tagline = _docSettings.companyDealsIn.trim();
    final address = _docSettings.companyAddress.trim();
    final gstin = _docSettings.companyGstin.trim();
    final email = _docSettings.companyEmail.trim();
    final approvedBy = (approvedByOverride != null && approvedByOverride.trim().isNotEmpty)
        ? approvedByOverride.trim()
        : (isToolSlip
            ? (_toolKitApprovedByCtrl.text.trim().isNotEmpty
                ? _toolKitApprovedByCtrl.text.trim()
                : _docSettings.effectiveToolKitSignatoryName)
            : (_rmApprovedByCtrl.text.trim().isNotEmpty
                ? _rmApprovedByCtrl.text.trim()
                : _docSettings.effectiveRawMaterialSignatoryName));
    final logoLetter = _docSettings.logoText.trim().isNotEmpty
        ? _docSettings.logoText.trim().substring(0, 1).toUpperCase()
        : (companyName.isNotEmpty ? companyName[0].toUpperCase() : 'T');

    final String innerHtml;
    if (isToolSlip) {
      int printTotalQty = 0;
      final Map<String, List<Map<String, dynamic>>> progGroups = {};
      for (final t in extractedTools) {
        final prog = (t['programFileName'] ?? '').toString().trim();
        progGroups.putIfAbsent(prog, () => []).add(t);
      }

      final List<String> rowsHtmlList = [];
      int globalIdx = 0;

      progGroups.forEach((progName, groupTools) {
        final bool hasProg = progName.isNotEmpty;
        // NC Program group divider banner row
        rowsHtmlList.add("""
          <tr style="background-color: ${hasProg ? '#EAF5EF' : '#F0F0F0'};">
            <td colspan="7" style="padding: 5px 8px; border: 1px solid #0E4D34; font-weight: bold; font-size: 10px; color: #0E4D34;">
              ${hasProg ? '📁 NC Program: $progName' : '📁 General Tools (No NC Program)'} (${groupTools.length} ${groupTools.length == 1 ? 'Tool' : 'Tools'})
            </td>
          </tr>
        """);

        for (final t in groupTools) {
          final qty = int.tryParse(t['qty']?.toString() ?? '1') ?? 1;
          printTotalQty += qty;
          final bg = globalIdx % 2 == 0 ? "#ffffff" : "#F7FBF9";
          final sizeVal = (t['size'] ?? '').toString();
          final secVal = (t['sectionName'] ?? '').toString();
          final progVal = (t['programFileName'] ?? '').toString();
          globalIdx++;

          rowsHtmlList.add("""
            <tr style="background-color: $bg;">
              <td style="padding: 6px 8px; border: 1px solid rgba(14,77,52,0.25); text-align: center; font-weight: bold; color: #0E4D34;">$globalIdx</td>
              <td style="padding: 6px 8px; border: 1px solid rgba(14,77,52,0.25); font-weight: bold; color: #0E4D34;"><span style="background: rgba(14,77,52,0.08); padding: 2px 6px; border-radius: 3px; border: 0.5px solid rgba(14,77,52,0.2);">${t['code']}</span></td>
              <td style="padding: 6px 8px; border: 1px solid rgba(14,77,52,0.25); color: #222; text-align: left;">${t['name']}</td>
              <td style="padding: 6px 8px; border: 1px solid rgba(14,77,52,0.25); color: #0E4D34; text-align: center; font-weight: bold;">${sizeVal.isNotEmpty ? sizeVal : '-'}</td>
              <td style="padding: 6px 8px; border: 1px solid rgba(14,77,52,0.25); color: #0E4D34; text-align: center; font-weight: bold;">${secVal.isNotEmpty ? secVal : '-'}</td>
              <td style="padding: 6px 8px; border: 1px solid rgba(14,77,52,0.25); color: #111; text-align: left; font-family: monospace; font-size: 10px;">${progVal.isNotEmpty ? progVal : '-'}</td>
              <td style="padding: 6px 8px; border: 1px solid rgba(14,77,52,0.25); text-align: center; font-weight: bold; color: #111;">$qty</td>
            </tr>
          """);
        }
      });

      if (rowsHtmlList.isEmpty) {
        rowsHtmlList.add("""
          <tr style="background-color: #ffffff;">
            <td colspan="7" style="padding: 16px; text-align: center; font-style: italic; color: #777; font-size: 11px; border: 1px solid #0E4D34;">
              No tools required or allocated for this part
            </td>
          </tr>
        """);
      }

      final rowsHtml = rowsHtmlList.join('\n');

      final toolsTableHtml = """
        <table style="width: 100%; border-collapse: collapse; margin-top: 10px; font-size: 11px; border: 1.5px solid #0E4D34;">
          <thead>
            <tr style="background-color: #0E4D34; color: #ffffff;">
              <th style="padding: 7px 8px; border: 1px solid #0E4D34; width: 30px; text-align: center;">#</th>
              <th style="padding: 7px 8px; border: 1px solid #0E4D34; width: 85px; text-align: left;">TOOL CODE</th>
              <th style="padding: 7px 8px; border: 1px solid #0E4D34; text-align: left;">TOOL DESCRIPTION / SPECIFICATION</th>
              <th style="padding: 7px 8px; border: 1px solid #0E4D34; width: 80px; text-align: center;">TOOL SIZE</th>
              <th style="padding: 7px 8px; border: 1px solid #0E4D34; width: 85px; text-align: center;">SECTION NO.</th>
              <th style="padding: 7px 8px; border: 1px solid #0E4D34; width: 125px; text-align: left;">NC PROGRAM</th>
              <th style="padding: 7px 8px; border: 1px solid #0E4D34; width: 45px; text-align: center;">QTY</th>
            </tr>
          </thead>
          <tbody>
            $rowsHtml
          </tbody>
          <tfoot>
            <tr style="background-color: #EAF5EF; font-weight: bold; color: #0E4D34;">
              <td colspan="6" style="padding: 6px 8px; border: 1px solid #0E4D34; text-align: right;">TOTAL ALLOCATED TOOLS (${extractedTools.length} ITEMS):</td>
              <td style="padding: 6px 8px; border: 1px solid #0E4D34; text-align: center;">$printTotalQty</td>
            </tr>
          </tfoot>
        </table>
      """;

      innerHtml = """
          <!-- Tool Slip -->
          <div style="margin: 10px 0 14px 0;">
            <div style="font-size: 10px; font-weight: bold; color: #0E4D34; margin-bottom: 4px;">TOOL KIT ALLOCATION / SPECIFICATION</div>
            <div style="font-size: 16px; font-weight: bold; color: #111; border-bottom: 1.5px solid #0E4D34; display: inline-block; padding-bottom: 3px; min-width: 250px;">$cleanToolKitTitle</div>
          </div>
          <div style="width: 100%; margin: 10px auto;">
            $toolsTableHtml
          </div>
      """;
    } else {
      innerHtml = """
          <!-- Raw Material Slip -->
          <div style="display: flex; justify-content: space-around; margin-bottom: 20px;">
            <div>
              <div style="font-size: 10px; font-weight: bold; color: #0E4D34; margin-bottom: 4px;">MATERIAL GRADE</div>
              <div style="font-size: 16px; font-weight: bold; color: #111; border-bottom: 1.5px solid #0E4D34; padding-bottom: 2px; width: 110px; display: inline-block;">$grade</div>
            </div>
            <div>
              <div style="font-size: 10px; font-weight: bold; color: #0E4D34; margin-bottom: 4px;">HARDNESS</div>
              <div style="font-size: 16px; font-weight: bold; color: #111; border-bottom: 1.5px solid #0E4D34; padding-bottom: 2px; width: 110px; display: inline-block;">$hardness</div>
            </div>
          </div>

          <div style="margin-bottom: 20px;">
            <div style="font-size: 10px; font-weight: bold; color: #0E4D34; margin-bottom: 4px;">SIZE / DIMENSION</div>
            <div style="font-size: 16px; font-weight: bold; color: #111; border-bottom: 1.5px solid #0E4D34; padding-bottom: 2px; width: 240px; display: inline-block;">$dimension</div>
          </div>

          <div style="font-size: 24px; color: #0E4D34; margin: 10px 0;">&darr;</div>

          <div style="display: flex; justify-content: space-around; margin-bottom: 20px;">
            <div>
              <div style="font-size: 10px; font-weight: bold; color: #0E4D34; margin-bottom: 4px;">ACTUAL ISSUED QTY</div>
              <div style="font-size: 18px; font-weight: bold; color: #111; border-bottom: 1.5px solid #0E4D34; padding-bottom: 2px; width: 110px; display: inline-block;">
                $displayMaterialQty Nos
              </div>
            </div>
            ${cutLength != null && cutLength > 0 ? """
            <div>
              <div style="font-size: 10px; font-weight: bold; color: #0E4D34; margin-bottom: 4px;">REQUIRED LENGTH</div>
              <div style="font-size: 18px; font-weight: bold; color: #111; border-bottom: 1.5px solid #0E4D34; padding-bottom: 2px; width: 110px; display: inline-block;">
                ${cutLength.toStringAsFixed(cutLength == cutLength.roundToDouble() ? 0 : 2)} ${selectedUnit ?? 'in'}
              </div>
            </div>
            """ : ""}
            ${convertedQty != null ? """
            <div>
              <div style="font-size: 10px; font-weight: bold; color: #0E4D34; margin-bottom: 4px;">INVENTORY DEDUCTION</div>
              <div style="font-size: 18px; font-weight: bold; color: #111; border-bottom: 1.5px solid #0E4D34; padding-bottom: 2px; width: 150px; display: inline-block;">
                ${convertedQty.toStringAsFixed(2)} ${baseUnit ?? 'Kg'}
              </div>
            </div>
            """ : ""}
          </div>


          <div style="margin-bottom: 25px;">
            <div style="font-size: 10px; font-weight: bold; color: #0E4D34; margin-bottom: 4px;">MATERIAL DESCRIPTION</div>
            <div style="font-size: 18px; font-weight: bold; color: #111; border-bottom: 1.5px solid #0E4D34; padding-bottom: 2px; width: 340px; display: inline-block;">$displayMaterialName</div>
          </div>
      """;
    }

    final logoHtml = _getDocLogoHtml(logoLetter);

    final html = """
      <div style="width: 550px; border: 3px solid #0E4D34; box-sizing: border-box; overflow: hidden; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #fff; color: #111;">
        <!-- Header -->
        <div style="border-bottom: 2px solid #0E4D34; padding: 15px 20px; display: flex; justify-content: space-between; align-items: center;">
          <div style="display: flex; align-items: center;">
            $logoHtml
            <div>
              <div style="font-size: 18px; font-weight: bold; color: #0E4D34; letter-spacing: 0.5px;">$companyName</div>
              <div style="font-size: 9px; font-weight: bold; color: #555; margin-top: 2px;">$tagline</div>
            </div>
          </div>
          <div style="background-color: #0E4D34; color: #fff; padding: 8px 16px; font-size: 12px; font-weight: bold; border-radius: 4px;">$slipTitle</div>
        </div>

        <!-- Content -->
        <div style="padding: 20px; text-align: center;">
          <!-- Date / Slip -->
          <div style="display: flex; justify-content: space-between; font-size: 11.5px; font-weight: bold; color: #0E4D34; margin-bottom: 12px;">
            <div>Date : <span style="color: #111; border-bottom: 1px solid #0E4D34; padding-bottom: 2px; width: 115px; display: inline-block;">$dateString</span></div>
            <div>Slip No. : <span style="color: #111; border-bottom: 1px solid #0E4D34; padding-bottom: 2px; width: 135px; display: inline-block;">$slipNo</span></div>
          </div>

          <!-- Order & Project -->
          <div style="display: flex; justify-content: space-between; font-size: 11.5px; font-weight: bold; color: #0E4D34; margin-bottom: 12px;">
            <div>Order No. : <span style="color: #111; border-bottom: 1px solid #0E4D34; padding-bottom: 2px; width: 115px; display: inline-block;">${order.orderId}</span></div>
            <div>Project : <span style="color: #111; border-bottom: 1px solid #0E4D34; padding-bottom: 2px; width: 135px; display: inline-block;">${order.productName}</span></div>
          </div>

          <!-- Part Name -->
          <div style="display: flex; font-size: 11.5px; font-weight: bold; color: #0E4D34; margin-bottom: 22px; text-align: left;">
            <div style="white-space: nowrap;">Part Name : &nbsp;</div>
            <div style="flex: 1; color: #111; border-bottom: 1px solid #0E4D34; padding-bottom: 2px;">$productName</div>
          </div>

          $innerHtml

          <!-- Signatures -->
          <div style="display: flex; justify-content: space-between; text-align: left; margin-top: 35px; font-size: 11px;">
            <div>
              <div style="font-weight: bold; color: #0E4D34; margin-bottom: 20px;">ISSUED BY</div>
              <div style="font-weight: bold; border-bottom: 1.5px solid #0E4D34; width: 160px; padding-bottom: 4px;">O.P. - $opName</div>
            </div>
            <div style="text-align: right;">
              <div style="font-weight: bold; color: #0E4D34; margin-bottom: 15px;">APPROVED BY</div>
              <div style="font-family: Georgia, serif; font-style: italic; font-size: 16px; font-weight: bold; border-bottom: 1.5px solid #0E4D34; width: 160px; padding-bottom: 4px;">$approvedBy</div>
              <div style="font-size: 8px; color: #555; margin-top: 2px;">(Signature)</div>
            </div>
          </div>
        </div>

        <!-- Footer -->
        <div style="border-top: 2.5px solid #0E4D34; display: flex; font-size: 9px; min-height: 90px;">
          <div style="width: 50%; padding: 12px; border-right: 2px solid #0E4D34; box-sizing: border-box;">
            <div style="font-weight: bold; color: #0E4D34;">FROM: $companyName</div>
            <div style="color: #666; margin-top: 6px;">$address</div>
            <div style="color: #666;">GST: $gstin  •  $email</div>
          </div>
          <div style="width: 50%; display: flex; flex-direction: column; box-sizing: border-box;">
            <div style="background-color: #0E4D34; color: #fff; font-weight: bold; text-align: center; padding: 4px; font-size: 9px;">FOR STORE USE ONLY</div>
            <div style="border-bottom: 0.5px solid rgba(14,77,52,0.3); padding: 5px 8px; color: #0E4D34;">Received By:</div>
            <div style="border-bottom: 0.5px solid rgba(14,77,52,0.3); padding: 5px 8px; color: #0E4D34;">Date & Time:</div>
            <div style="padding: 5px 8px; color: #0E4D34;">Remarks:</div>
          </div>
        </div>
      </div>
    """;

    printHtmlDocument(slipTitle, html);
  }

  Widget _buildToolKitDataTable(List<Map<String, dynamic>> tools, Color blueColor, Color lightBlueBg) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: blueColor, width: 1.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            color: blueColor,
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: TextWidget(text: '#', fontsize: 10, fontWeight: bold, color: Colors.white, textAlign: TextAlign.center),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextWidget(text: 'TOOL CODE', fontsize: 10, fontWeight: bold, color: Colors.white),
                ),
                Expanded(
                  flex: 5,
                  child: TextWidget(text: 'TOOL DESCRIPTION / SPECIFICATION', fontsize: 10, fontWeight: bold, color: Colors.white),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: TextWidget(text: 'TOOL SIZE', fontsize: 10, fontWeight: bold, color: Colors.white, textAlign: TextAlign.center),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextWidget(text: 'SECTION NO.', fontsize: 10, fontWeight: bold, color: Colors.white, textAlign: TextAlign.center),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 4,
                  child: TextWidget(text: 'NC PROGRAM', fontsize: 10, fontWeight: bold, color: Colors.white),
                ),
                SizedBox(
                  width: 40,
                  child: TextWidget(text: 'QTY', fontsize: 10, fontWeight: bold, color: Colors.white, textAlign: TextAlign.center),
                ),
              ],
            ),
          ),
          if (tools.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              alignment: Alignment.center,
              child: TextWidget(
                text: 'No tools required or allocated for this part',
                fontsize: 11,
                fontStyle: FontStyle.italic,
                color: secText,
              ),
            ),
          ...(() {
            final Map<String, List<Map<String, dynamic>>> progGroups = {};
            for (final t in tools) {
              final prog = (t['programFileName'] ?? '').toString().trim();
              progGroups.putIfAbsent(prog, () => []).add(t);
            }

            final List<Widget> rows = [];
            int globalIdx = 0;

            progGroups.forEach((progName, groupTools) {
              final bool hasProg = progName.isNotEmpty;
              rows.add(
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: hasProg ? blueColor.withOpacity(0.08) : Colors.grey.shade100,
                    border: Border(
                      top: BorderSide(color: hasProg ? blueColor.withOpacity(0.2) : borderColor, width: 0.8),
                      bottom: BorderSide(color: hasProg ? blueColor.withOpacity(0.2) : borderColor, width: 0.8),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        hasProg ? Icons.terminal_rounded : Icons.category_rounded,
                        size: 11,
                        color: hasProg ? blueColor : secText,
                      ),
                      const SizedBox(width: 5),
                      TextWidget(
                        text: hasProg ? 'NC Program: $progName' : 'General Tools (No NC Program)',
                        fontsize: 9.5,
                        fontWeight: bold,
                        color: hasProg ? blueColor : secText,
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: hasProg ? blueColor.withOpacity(0.12) : Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: TextWidget(
                          text: '${groupTools.length} ${groupTools.length == 1 ? 'tool' : 'tools'}',
                          fontsize: 8,
                          fontWeight: bold,
                          color: hasProg ? blueColor : priText,
                        ),
                      ),
                    ],
                  ),
                ),
              );

              for (final t in groupTools) {
                final isEven = globalIdx % 2 == 0;
                final secVal = (t['sectionName'] ?? '').toString();
                final progVal = (t['programFileName'] ?? '').toString();
                globalIdx++;

                rows.add(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    color: isEven ? Colors.white : const Color(0xFFF7FBF9),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 30,
                          child: TextWidget(
                            text: '$globalIdx',
                            fontsize: 10,
                            fontWeight: bold,
                            color: blueColor,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            decoration: BoxDecoration(
                              color: blueColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(color: blueColor.withOpacity(0.2), width: 0.5),
                            ),
                            child: TextWidget(
                              text: t['code'] ?? 'TL-001',
                              fontsize: 10,
                              fontWeight: bold,
                              color: blueColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 5,
                          child: TextWidget(
                            text: t['name'] ?? 'Standard Tool',
                            fontsize: 10,
                            color: priText,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: (t['size'] ?? '').toString().trim().isNotEmpty
                              ? Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: blueColor.withOpacity(0.06),
                                      borderRadius: BorderRadius.circular(3),
                                      border: Border.all(color: blueColor.withOpacity(0.15), width: 0.5),
                                    ),
                                    child: TextWidget(
                                      text: (t['size'] ?? '').toString().trim(),
                                      fontsize: 9.5,
                                      fontWeight: bold,
                                      color: blueColor,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                )
                              : TextWidget(
                                  text: '-',
                                  fontsize: 10,
                                  color: hintColor,
                                  textAlign: TextAlign.center,
                                ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: secVal.isNotEmpty
                              ? Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: blueColor.withOpacity(0.06),
                                      borderRadius: BorderRadius.circular(3),
                                      border: Border.all(color: blueColor.withOpacity(0.15), width: 0.5),
                                    ),
                                    child: TextWidget(
                                      text: secVal,
                                      fontsize: 9.5,
                                      fontWeight: bold,
                                      color: blueColor,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                )
                              : TextWidget(
                                  text: '-',
                                  fontsize: 10,
                                  color: hintColor,
                                  textAlign: TextAlign.center,
                                ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 4,
                          child: TextWidget(
                            text: progVal.isNotEmpty ? progVal : '-',
                            fontsize: 9.5,
                            color: progVal.isNotEmpty ? priText : hintColor,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(
                          width: 40,
                          child: TextWidget(
                            text: '${t['qty'] ?? 1}',
                            fontsize: 10,
                            fontWeight: bold,
                            color: priText,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
            });

            return rows;
          })(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: lightBlueBg,
              border: Border(top: BorderSide(color: blueColor, width: 1.2)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextWidget(
                    text: 'TOTAL ALLOCATED TOOLS (${tools.length} ITEMS) :',
                    fontsize: 10,
                    fontWeight: bold,
                    color: blueColor,
                    textAlign: TextAlign.right,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 42,
                  child: TextWidget(
                    text: '${tools.fold(0, (sum, t) => sum + (int.tryParse(t['qty']?.toString() ?? '1') ?? 1))}',
                    fontsize: 11,
                    fontWeight: bold,
                    color: blueColor,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIssueSlipCard({
    required OrderModel order,
    required bool isToolSlip,
    required String opName,
    required String machineName,
    required String dateString,
    String? productNameOverride,
    int? quantityOverride,
    String? selectedMaterialName,
    double? materialIssueQty,
    double? cutLength,
    String? selectedUnit,
    double? convertedQty,
    String? baseUnit,
    List<dynamic>? toolsList,
    String? selectedToolKitName,
    int? toolIssueQty,
    String? materialGrade,
    String? materialHardness,
    String? materialDimension,
    String? approvedByOverride,
  }) {
    final productName = productNameOverride ?? order.productName;
    final quantity = quantityOverride ?? order.quantity;
    final displayMaterialName = selectedMaterialName ?? productName;
    final displayMaterialQty = materialIssueQty != null ? materialIssueQty.toStringAsFixed(materialIssueQty == materialIssueQty.roundToDouble() ? 0 : 2) : "$quantity";
    final displayToolQty = toolIssueQty ?? 1;
    final specs = _getProductSpecs(productName);
    
    final blueColor = pri;
    final lightBlueBg = const Color(0xFFEAF5EF);

    final resolvedTools = _extractToolsForSlip(
      toolsList: toolsList,
      selectedToolKitName: selectedToolKitName,
      productName: productName,
    );

    final String cleanToolKitTitle;
    if (selectedToolKitName != null && !selectedToolKitName.trim().startsWith('[') && selectedToolKitName.trim().length < 50) {
      cleanToolKitTitle = selectedToolKitName.trim();
    } else {
      cleanToolKitTitle = "$productName Tool Kit Set";
    }

    final sizeDim = _extractCrossSection(materialDimension ?? specs['dimension'] ?? '8 mm Round');
    final displayDimension = cutLength != null && cutLength > 0
        ? "$sizeDim × ${cutLength.toStringAsFixed(cutLength == cutLength.roundToDouble() ? 0 : 2)} ${selectedUnit ?? 'in'}"
        : materialDimension ?? specs['dimension'] ?? '8 mm Round';

    final displayCompanyName = _docSettings.companyName.trim().isNotEmpty
        ? _docSettings.companyName.trim()
        : (_companyNameCtrl.text.trim().isNotEmpty ? _companyNameCtrl.text.trim() : '');
    final displayTagline = _docSettings.companyDealsIn.trim();
    final displayAddress = _docSettings.companyAddress.trim();
    final displayGstin = _docSettings.companyGstin.trim();
    final displayEmail = _docSettings.companyEmail.trim();
    final logoLetter = _docSettings.logoText.trim().isNotEmpty
        ? _docSettings.logoText.trim().substring(0, 1).toUpperCase()
        : (displayCompanyName.isNotEmpty ? displayCompanyName[0].toUpperCase() : 'T');

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: blueColor, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Tech Hands Header ──────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: blueColor, width: 1.5)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      _buildCompanyLogoWidget(logoLetter: logoLetter, blueColor: blueColor, size: 40),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              text: displayCompanyName,
                              fontsize: 16,
                              fontWeight: bold,
                              color: blueColor,
                              overflow: TextOverflow.ellipsis,
                            ),
                            TextWidget(
                              text: displayTagline,
                              fontsize: 8,
                              fontWeight: bold,
                              color: secText,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: blueColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: TextWidget(
                        text: isToolSlip ? 'TOOL KIT SLIP' : 'RAW MATERIAL SLIP',
                        fontsize: 11,
                        fontWeight: bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: Icon(Icons.print_rounded, color: blueColor, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _printSlipHtml(
                        order: order,
                        isToolSlip: isToolSlip,
                        opName: opName,
                        machineName: machineName,
                        dateString: dateString,
                        productName: productName,
                        quantity: quantity,
                        selectedMaterialName: displayMaterialName,
                        materialIssueQty: materialIssueQty,
                        cutLength: cutLength,
                        selectedUnit: selectedUnit,
                        convertedQty: convertedQty,
                        baseUnit: baseUnit,
                        toolsList: resolvedTools,
                        selectedToolKitName: cleanToolKitTitle,
                        toolIssueQty: displayToolQty,
                        materialGrade: materialGrade,
                        materialHardness: materialHardness,
                        materialDimension: materialDimension,
                        approvedByOverride: approvedByOverride,
                      ),
                      tooltip: 'Print this slip',
                    ),
                  ],
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // ── Date and Slip No. ──────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        TextWidget(text: 'Date : ', fontsize: 11, fontWeight: bold, color: blueColor),
                        const SizedBox(width: 4),
                        Column(
                          children: [
                            TextWidget(text: dateString, fontsize: 11, fontWeight: bold, color: priText),
                            Container(width: 100, height: 1, color: blueColor),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        TextWidget(text: 'Slip No. : ', fontsize: 11, fontWeight: bold, color: blueColor),
                        const SizedBox(width: 4),
                        Column(
                          children: [
                            TextWidget(
                              text: isToolSlip 
                                  ? 'TKS/${_getFinancialYearString()}/0${order.orderId.replaceAll(RegExp(r'\D'), '')}' 
                                  : 'RMS/${_getFinancialYearString()}/0${order.orderId.replaceAll(RegExp(r'\D'), '')}', 
                              fontsize: 11, 
                              fontWeight: bold, 
                              color: priText,
                            ),
                            Container(width: 120, height: 1, color: blueColor),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // ── Order No & Project ─────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        TextWidget(text: 'Order No. : ', fontsize: 11, fontWeight: bold, color: blueColor),
                        const SizedBox(width: 4),
                        Column(
                          children: [
                            TextWidget(text: order.orderId, fontsize: 11, fontWeight: bold, color: priText),
                            Container(width: 100, height: 1, color: blueColor),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        TextWidget(text: 'Project : ', fontsize: 11, fontWeight: bold, color: blueColor),
                        const SizedBox(width: 4),
                        Column(
                          children: [
                            TextWidget(text: order.productName, fontsize: 11, fontWeight: bold, color: priText),
                            Container(width: 120, height: 1, color: blueColor),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // ── Part / Component ───────────────────────────────────────
                Row(
                  children: [
                    TextWidget(text: 'Part Name : ', fontsize: 11, fontWeight: bold, color: blueColor),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: productName, fontsize: 11.5, fontWeight: bold, color: priText),
                          Container(width: double.infinity, height: 1, color: blueColor),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                if (!isToolSlip) ...[
                  // ── Grade & Hardness ─────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          TextWidget(text: 'MATERIAL GRADE', fontsize: 10, fontWeight: bold, color: blueColor),
                          const SizedBox(height: 6),
                          TextWidget(text: materialGrade ?? specs['grade'] ?? 'EN 24', fontsize: 16, fontWeight: bold, color: priText),
                          Container(width: 100, height: 1.5, color: blueColor),
                        ],
                      ),
                      Column(
                        children: [
                          TextWidget(text: 'HARDNESS', fontsize: 10, fontWeight: bold, color: blueColor),
                          const SizedBox(height: 6),
                          TextWidget(text: materialHardness ?? specs['hardness'] ?? 'HRC 32-36', fontsize: 16, fontWeight: bold, color: priText),
                          Container(width: 100, height: 1.5, color: blueColor),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // ── Dimension ────────────────────────────────────────────
                  TextWidget(text: 'SIZE / DIMENSION', fontsize: 10, fontWeight: bold, color: blueColor),
                  const SizedBox(height: 6),
                  TextWidget(text: displayDimension, fontsize: 16, fontWeight: bold, color: priText),
                  Container(width: 220, height: 1.5, color: blueColor),
                  const SizedBox(height: 12),

                  Icon(Icons.arrow_downward_rounded, size: 28, color: blueColor),
                  const SizedBox(height: 12),

                  // ── Quantity ─────────────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          TextWidget(text: 'ACTUAL ISSUED QTY', fontsize: 9, fontWeight: bold, color: blueColor),
                          const SizedBox(height: 6),
                          TextWidget(
                            text: '$displayMaterialQty Nos',
                            fontsize: 16,
                            fontWeight: bold,
                            color: priText,
                          ),
                          Container(width: 130, height: 1.5, color: blueColor),
                        ],
                      ),
                      if (cutLength != null && cutLength > 0)
                        Column(
                          children: [
                            TextWidget(text: 'REQUIRED LENGTH', fontsize: 9, fontWeight: bold, color: blueColor),
                            const SizedBox(height: 6),
                            TextWidget(
                              text: '${cutLength.toStringAsFixed(cutLength == cutLength.roundToDouble() ? 0 : 2)} ${selectedUnit ?? 'in'}',
                              fontsize: 16,
                              fontWeight: bold,
                              color: priText,
                            ),
                            Container(width: 130, height: 1.5, color: blueColor),
                          ],
                        ),
                      if (convertedQty != null)
                        Column(
                          children: [
                            TextWidget(text: 'INVENTORY DEDUCTION', fontsize: 9, fontWeight: bold, color: blueColor),
                            const SizedBox(height: 6),
                            TextWidget(
                              text: '${convertedQty.toStringAsFixed(2)} ${baseUnit ?? "Kg"}',
                              fontsize: 16,
                              fontWeight: bold,
                              color: priText,
                            ),
                            Container(width: 130, height: 1.5, color: blueColor),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // ── Material Description ─────────────────────────────────
                  TextWidget(text: 'MATERIAL DESCRIPTION', fontsize: 10, fontWeight: bold, color: blueColor),
                  const SizedBox(height: 6),
                  TextWidget(text: displayMaterialName, fontsize: 16, fontWeight: bold, color: priText),
                  Container(width: 320, height: 1.5, color: blueColor),
                ] else ...[
                  // ── Tool Kit Allocations Data Table ───────────────────────
                  TextWidget(text: 'TOOL KIT ALLOCATION / SPECIFICATION', fontsize: 10, fontWeight: bold, color: blueColor),
                  const SizedBox(height: 6),
                  TextWidget(text: cleanToolKitTitle, fontsize: 16, fontWeight: bold, color: priText),
                  Container(width: 280, height: 1.5, color: blueColor),
                  const SizedBox(height: 14),

                  _buildToolKitDataTable(resolvedTools, blueColor, lightBlueBg),
                ],

                const SizedBox(height: 30),

                // ── Signatures ───────────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(text: 'ISSUED BY', fontsize: 9, fontWeight: bold, color: blueColor),
                        const SizedBox(height: 16),
                        TextWidget(text: 'O.P. - $opName', fontsize: 11, fontWeight: bold, color: priText),
                        Container(width: 140, height: 1.5, color: blueColor),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        TextWidget(text: 'APPROVED BY', fontsize: 9, fontWeight: bold, color: blueColor),
                        const SizedBox(height: 12),
                        TextWidget(
                          text: (approvedByOverride != null && approvedByOverride.trim().isNotEmpty)
                              ? approvedByOverride.trim()
                              : (isToolSlip
                                  ? (_toolKitApprovedByCtrl.text.trim().isNotEmpty
                                      ? _toolKitApprovedByCtrl.text.trim()
                                      : _docSettings.effectiveToolKitSignatoryName)
                                  : (_rmApprovedByCtrl.text.trim().isNotEmpty
                                      ? _rmApprovedByCtrl.text.trim()
                                      : _docSettings.effectiveRawMaterialSignatoryName)),
                          fontsize: 14,
                          fontWeight: bold,
                          fontStyle: FontStyle.italic,
                          color: priText,
                        ),
                        Container(width: 140, height: 1.5, color: blueColor),
                        const SizedBox(height: 2),
                        TextWidget(text: '(Signature)', fontsize: 8, color: secText),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── Footer ─────────────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: blueColor, width: 1.5),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(text: 'FROM : $displayCompanyName', fontsize: 10, fontWeight: bold, color: blueColor),
                        const SizedBox(height: 6),
                        TextWidget(text: 'Address: $displayAddress', fontsize: 8, color: secText),
                        TextWidget(text: 'Email: $displayEmail  •  GST: $displayGstin', fontsize: 8, color: secText),
                      ],
                    ),
                  ),
                ),
                Container(width: 1.5, height: 95, color: blueColor),
                Expanded(
                  flex: 5,
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        color: blueColor,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        alignment: Alignment.center,
                        child: const TextWidget(
                          text: 'FOR STORE USE ONLY', 
                          fontsize: 8, 
                          fontWeight: FontWeight.bold, 
                          color: Colors.white,
                        ),
                      ),
                      _footerCell('Received By :'),
                      _footerCell('Date & Time :'),
                      _footerCell('Remarks :'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolCheckRow(String name, bool checked) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(Icons.check_box_rounded, size: 14, color: pri),
          const SizedBox(width: 6),
          TextWidget(text: name, fontsize: 10, fontWeight: bold, color: priText),
        ],
      ),
    );
  }

  Widget _footerCell(String label) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: pri.withOpacity(0.3), width: 0.5)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          TextWidget(text: label, fontsize: 8, color: pri),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);
    return AppShell(
      pageTitle: _isOperator ? 'Shop Floor Steps' : 'Production Planning',
      userName: ApiService.username ?? 'User',
      userRole: ApiService.userRole ?? 'admin',
      selectedIndex: 6,
      hideBackButton: true,
      appBarActions: _isOperator ? null : [_buildToolBreakageNotificationBell()],
      child: Stack(
        children: [
          // ── Main Page Content ────────────────────────────────────────────
          _loading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(100.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              : SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    isMobile ? 12 : 20,
                    isMobile ? 12 : 20,
                    isMobile ? 12 : 20,
                    isMobile ? 60 : 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isMobile) ...[
                        // Sub-Tab Switcher
                        Container(
                          decoration: BoxDecoration(
                            color: borderColor.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!_isOperator) ...[
                                  GestureDetector(
                                    onTap: () => setState(() {
                                      _currentSubTab = 0;
                                      _selectedOrder = null;
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: _currentSubTab == 0 ? priBg : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: _currentSubTab == 0
                                            ? const [BoxShadow(color: shadowColor, blurRadius: 4)]
                                            : [],
                                      ),
                                      child: TextWidget(
                                        text: 'Planning Backlog',
                                        fontsize: bodySmall,
                                        fontWeight: bold,
                                        color: _currentSubTab == 0 ? pri : secText,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                if (_canViewShopFloor) ...[
                                  GestureDetector(
                                    onTap: () => setState(() {
                                      _currentSubTab = 1;
                                      bool isShopFloorItem(OrderItemModel i) {
                                        final isFinished = i.finishingDone || i.productionStatus == 'wip' || i.productionStatus == 'qc' || i.productionStatus == 'qc_passed' || i.productionStatus == 'completed';
                                        if (isFinished) return false;
                                        return i.productionStatus == 'shop_floor' || i.productionStatus == 'slip_printed';
                                      }
                                      bool isShopFloorOrder(OrderModel o) {
                                        if (o.items.isNotEmpty) return o.items.any(isShopFloorItem);
                                        return (o.status == 'in_production' || (o.currentStep >= 9 && o.currentStep < 15)) && o.status != 'wip' && o.status != 'completed';
                                      }
                                      final pool = _allOrders.where(isShopFloorOrder).toList();
                                      if (pool.isNotEmpty) {
                                        _selectedOrder = pool.first;
                                        if (_selectedOrder!.items.isNotEmpty) {
                                          final activeIdx = _selectedOrder!.items.indexWhere(isShopFloorItem);
                                          _selectedShopFloorProductItem = activeIdx != -1 ? _selectedOrder!.items[activeIdx] : null;
                                        } else {
                                          _selectedShopFloorProductItem = null;
                                        }
                                      } else {
                                        _selectedOrder = null;
                                        _selectedShopFloorProductItem = null;
                                      }
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: _currentSubTab == 1 ? priBg : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: _currentSubTab == 1
                                            ? const [BoxShadow(color: shadowColor, blurRadius: 4)]
                                            : [],
                                      ),
                                      child: TextWidget(
                                        text: 'Shop Floor Steps',
                                        fontsize: bodySmall,
                                        fontWeight: bold,
                                        color: _currentSubTab == 1 ? pri : secText,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                if (!_isOperator) ...[
                                  GestureDetector(
                                    onTap: () => setState(() {
                                      _currentSubTab = 2;
                                      _selectedOrder = null;
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: _currentSubTab == 2 ? priBg : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: _currentSubTab == 2
                                            ? const [BoxShadow(color: shadowColor, blurRadius: 4)]
                                            : [],
                                      ),
                                      child: TextWidget(
                                        text: 'Production Ready',
                                        fontsize: bodySmall,
                                        fontWeight: bold,
                                        color: _currentSubTab == 2 ? pri : secText,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => setState(() {
                                      _currentSubTab = 4;
                                      _selectedOrder = null;
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: _currentSubTab == 4 ? priBg : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: _currentSubTab == 4
                                            ? const [BoxShadow(color: shadowColor, blurRadius: 4)]
                                            : [],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TextWidget(
                                            text: 'Setup Progress & Shift Handover',
                                            fontsize: bodySmall,
                                            fontWeight: bold,
                                            color: _currentSubTab == 4 ? pri : secText,
                                          ),
                                          if (_handoverOrdersCount > 0) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: pri.withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: TextWidget(
                                                text: '$_handoverOrdersCount',
                                                fontsize: 9,
                                                fontWeight: bold,
                                                color: pri,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                GestureDetector(
                                  onTap: () => setState(() {
                                    _currentSubTab = 3;
                                    _selectedOrder = null;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _currentSubTab == 3 ? priBg : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: _currentSubTab == 3
                                          ? const [BoxShadow(color: shadowColor, blurRadius: 4)]
                                          : [],
                                    ),
                                    child: Row(
                                      children: [
                                        TextWidget(
                                          text: 'Production History',
                                          fontsize: bodySmall,
                                          fontWeight: bold,
                                          color: _currentSubTab == 3 ? pri : secText,
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: pri.withOpacity(0.12),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: TextWidget(
                                            text: '${_historyOrders.length}',
                                            fontsize: 9,
                                            fontWeight: bold,
                                            color: pri,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_isAdmin) ...[
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => setState(() {
                                      _currentSubTab = 5;
                                      _selectedOrder = null;
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: _currentSubTab == 5 ? priBg : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: _currentSubTab == 5
                                            ? const [BoxShadow(color: shadowColor, blurRadius: 4)]
                                            : [],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.engineering_rounded, size: 15, color: _currentSubTab == 5 ? pri : secText),
                                          const SizedBox(width: 6),
                                          TextWidget(
                                            text: 'Operator Performance',
                                            fontsize: bodySmall,
                                            fontWeight: bold,
                                            color: _currentSubTab == 5 ? pri : secText,
                                          ),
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
                      ],
                      if (_currentSubTab != 5) ...[
                        Container(
                          height: isMobile ? 38 : 46,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          alignment: Alignment.center,
                          child: TextField(
                            onChanged: _onSearchChanged,
                            style: TextStyle(fontSize: isMobile ? 12 : 13, color: priText),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: 'Search by Order ID, Customer, or Product...',
                              hintStyle: TextStyle(fontSize: isMobile ? 11.5 : 12.5, color: secText),
                              prefixIcon: Icon(Icons.search, size: isMobile ? 18 : 20, color: secText),
                              prefixIconConstraints: BoxConstraints(minWidth: isMobile ? 36 : 40, minHeight: isMobile ? 36 : 40),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                            ),
                          ),
                        ),
                        SizedBox(height: isMobile ? 14 : 24),
                      ],

                      if (isMobile) ...[
                        if (_isOperator)
                          ((_currentSubTab == 5 && _isAdmin) ? _buildOperatorPerformanceTab() : _buildShopFloorStepsTab())
                        else if (_currentSubTab == 1)
                          _buildShopFloorStepsTab()
                        else if (_currentSubTab == 4)
                          _buildSetupProgressAndHandoverTab()
                        else if (_currentSubTab == 5 && _isAdmin)
                          _buildOperatorPerformanceTab()
                        else
                          _buildProductionHistoryTab(),
                      ] else ...[
                        if (_isOperator)
                          (_currentSubTab == 3 ? _buildProductionHistoryTab() : ((_currentSubTab == 5 && _isAdmin) ? _buildOperatorPerformanceTab() : _buildShopFloorStepsTab()))
                        else ...[
                          if (_currentSubTab == 0)
                            _buildPlanningBacklogTab()
                          else if (_currentSubTab == 1)
                            _buildShopFloorStepsTab()
                          else if (_currentSubTab == 2)
                            _buildWipTab()
                          else if (_currentSubTab == 4)
                            _buildSetupProgressAndHandoverTab()
                          else if (_currentSubTab == 5 && _isAdmin)
                            _buildOperatorPerformanceTab()
                          else
                            _buildProductionHistoryTab(),
                        ],
                      ],
                    ],
                  ),
                ),

          // ── Full-page overlay loader (shown while _submitting) ────────────
          if (_submitting)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.55),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 24)],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            valueColor: AlwaysStoppedAnimation<Color>(pri),
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextWidget(
                          text: 'Processing Release...',
                          fontsize: bodyMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                        const SizedBox(height: 6),
                        TextWidget(
                          text: 'Updating inventory & issuing slips.\nPlease wait.',
                          fontsize: bodySmall,
                          color: secText,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],   // closes Stack children
      ),     // closes Stack
    );       // closes AppShell
  }

  Widget _buildComponentThumbnail(OrderItemModel? item, {double size = 32}) {
    if (item == null) return const SizedBox.shrink();
    final list = item.componentPhotos.isNotEmpty 
        ? item.componentPhotos 
        : (item.componentPhoto != null && item.componentPhoto!.isNotEmpty ? [item.componentPhoto!] : const <String>[]);
    if (list.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: borderColor),
        ),
        child: Icon(Icons.image_not_supported_outlined, size: size * 0.45, color: Colors.grey.shade400),
      );
    }
    final url = list.first;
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
                    ApiService.formatFileUrl(url),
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
        borderRadius: BorderRadius.circular(6),
        child: Image.network(
          ApiService.formatFileUrl(url),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            width: size,
            height: size,
            color: Colors.grey.shade200,
            child: Icon(Icons.broken_image_rounded, size: size * 0.45, color: Colors.grey),
          ),
        ),
      ),
    );
  }

  Widget _buildPlanningBacklogTab() {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    final leftSide = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(text: 'Customer Order Backlog', fontsize: titleMedium, fontWeight: bold, color: priText),
        const SizedBox(height: 16),

              if (_loadingError != null) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: error.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: error.withOpacity(0.3)),
                  ),
                  child: TextWidget(
                    text: 'Error: $_loadingError',
                    fontsize: bodySmall,
                    fontWeight: semiBold,
                    color: error,
                  ),
                ),
                const SizedBox(height: 16),
              ],

              Builder(
                builder: (context) {
                  final filteredPending = _searchQuery.isEmpty 
                    ? _pendingOrders 
                    : _pendingOrders.where((o) => 
                        o.orderId.toLowerCase().contains(_searchQuery) ||
                        o.customerName.toLowerCase().contains(_searchQuery) ||
                        o.productName.toLowerCase().contains(_searchQuery) ||
                        o.items.any((i) => i.name.toLowerCase().contains(_searchQuery))
                      ).toList();

                  if (filteredPending.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(24),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: priBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Center(
                        child: TextWidget(
                          text: _searchQuery.isNotEmpty ? 'No orders match your search.' : 'No pending orders.',
                          fontsize: bodySmall,
                          fontWeight: normal,
                          color: secText,
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredPending.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) {
                      final o = filteredPending[idx];
                    final isSel = _selectedOrder?.orderId == o.orderId;
                    final isOk = _orderAvailability[o.orderId] ?? false;
                    final badgeColor = isOk ? success : error;

                    return Container(
                      margin: EdgeInsets.zero,
                      child: Material(
                        color: isSel ? pri.withOpacity(0.08) : priBg,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: isSel ? pri : borderColor, width: isSel ? 1.8 : 1.0),
                        ),
                        child: Theme(
                          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          childrenPadding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
                          initiallyExpanded: isSel,
                          onExpansionChanged: (_) => _selectOrder(o),
                          title: Row(
                            children: [
                              Expanded(
                                child: TextWidget(text: '${o.orderId} - ${o.productName}', fontsize: bodyMedium, fontWeight: bold, color: pri),
                              ),
                              if (o.items.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(color: pri.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                                  child: TextWidget(
                                    text: '${o.items.where((i) => i.productionStatus == 'pending' || i.productionStatus == 'slip_printed').length}/${o.items.length} products  •  ${o.items.fold(0, (s, i) => (i.productionStatus == 'pending' || i.productionStatus == 'slip_printed') ? s + i.quantity : s)}/${o.items.fold(0, (s, i) => s + i.quantity)} units remaining',
                                    fontsize: 9, fontWeight: bold, color: pri,
                                  ),
                                )
                              else
                                TextWidget(text: '${o.quantity} units', fontsize: bodySmall, fontWeight: semiBold, color: secText),
                            ],
                          ),
                          subtitle: TextWidget(text: o.customerName, fontsize: bodySmall, fontWeight: normal, color: secText),
                          children: [
                            if (o.items.isNotEmpty) ...[
                              Builder(
                                builder: (context) {
                                  final Map<String, List<OrderItemModel>> grouped = {};
                                  for (var item in o.items) {
                                    grouped.putIfAbsent(_getBaseItemName(item.name), () => []).add(item);
                                  }

                                  return Column(
                                    children: grouped.entries.map((entry) {
                                      final name = entry.key;
                                      final list = entry.value;
                                      
                                      final totalQty = list.fold<int>(0, (s, i) => s + i.quantity);
                                      final totalProduced = list.fold<int>(0, (s, i) => s + i.producedQty);
                                      final totalPending = list.fold<int>(0, (s, i) => (i.productionStatus == 'pending' || i.productionStatus == 'slip_printed') ? s + i.quantity : s);
                                      final allReleased = list.every((i) => i.productionStatus != 'pending' && i.productionStatus != 'slip_printed');
                                      final isReleased = allReleased;
                                      final hasPredefined = _itemRequirementMap.containsKey(name.toLowerCase());
                                      final isItemSelected = isSel && (_productConfigs.isNotEmpty &&
                                          _selectedProductConfigIndex < _productConfigs.length &&
                                          _productConfigs[_selectedProductConfigIndex].item.name.toLowerCase() == name.toLowerCase());

                                      final firstItem = list.isNotEmpty ? list.first : null;
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: InkWell(
                                          onTap: isReleased ? null : () => _selectOrderItem(o, name),
                                          borderRadius: BorderRadius.circular(8),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: isItemSelected
                                                  ? pri.withOpacity(0.10)
                                                  : (isReleased ? Colors.transparent : secBg.withOpacity(0.5)),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isItemSelected
                                                    ? pri
                                                    : (isReleased ? Colors.transparent : borderColor),
                                                width: isItemSelected ? 1.5 : 1.0,
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 6, height: 6,
                                                  decoration: BoxDecoration(
                                                    color: isReleased ? secText.withOpacity(0.3) : (isItemSelected ? pri : pri.withOpacity(0.5)),
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                if (firstItem != null) ...[
                                                  _buildComponentThumbnail(firstItem, size: 28),
                                                  const SizedBox(width: 8),
                                                ],
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Flexible(
                                                            child: TextWidget(
                                                              text: name,
                                                              fontsize: bodySmall,
                                                              fontWeight: isItemSelected ? bold : semiBold,
                                                              color: isReleased ? secText.withOpacity(0.7) : (isItemSelected ? pri : priText),
                                                              textDecoration: isReleased ? TextDecoration.lineThrough : null,
                                                              decorationColor: error,
                                                            ),
                                                          ),
                                                          const SizedBox(width: 6),
                                                          Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                                            decoration: BoxDecoration(
                                                              color: hasPredefined ? success.withOpacity(0.12) : Colors.amber.withOpacity(0.15),
                                                              borderRadius: BorderRadius.circular(4),
                                                              border: Border.all(
                                                                color: hasPredefined ? success.withOpacity(0.3) : Colors.amber.withOpacity(0.4),
                                                              ),
                                                            ),
                                                            child: Row(
                                                              mainAxisSize: MainAxisSize.min,
                                                              children: [
                                                                Icon(
                                                                  hasPredefined ? Icons.check_circle_outline_rounded : Icons.tune_rounded,
                                                                  size: 9,
                                                                  color: hasPredefined ? success : Colors.orange.shade800,
                                                                ),
                                                                const SizedBox(width: 3),
                                                                TextWidget(
                                                                  text: hasPredefined ? 'Configured' : 'Manual',
                                                                  fontsize: 8,
                                                                  fontWeight: bold,
                                                                  color: hasPredefined ? success : Colors.orange.shade900,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      if (firstItem != null && firstItem.productName != null && firstItem.productName!.isNotEmpty)
                                                        TextWidget(
                                                          text: 'Product: ${firstItem.productName}',
                                                          fontsize: 9,
                                                          fontWeight: medium,
                                                          color: secText,
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                TextWidget(
                                                  text: totalPending < totalQty 
                                                      ? '$totalPending/$totalQty units' 
                                                      : '$totalQty units', 
                                                  fontsize: 10, 
                                                  fontWeight: semiBold, 
                                                  color: isReleased ? secText.withOpacity(0.7) : secText,
                                                  textDecoration: isReleased ? TextDecoration.lineThrough : null,
                                                  decorationColor: error,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  );
                                },
                              ),
                            ] else ...[
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  TextWidget(text: o.productName, fontsize: bodySmall, fontWeight: medium, color: priText),
                                  TextWidget(text: '${o.quantity} units', fontsize: bodySmall, fontWeight: semiBold, color: secText),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    );
                    },
              );
            },
          ),
        ],
      );

    // RIGHT SIDE: Scheduling & Check verification Panel
    final rightSide = _selectedOrder == null
        ? Container(
            padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: priBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: pri.withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.touch_app_rounded, size: 40, color: pri.withOpacity(0.5)),
                        ),
                        const SizedBox(height: 16),
                        TextWidget(
                          text: 'Select an Order to Configure',
                          fontsize: titleMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                        const SizedBox(height: 8),
                        TextWidget(
                          text: 'Click any order from the backlog on the left\nto load its Configure Run panel.',
                          fontsize: bodySmall,
                          fontWeight: normal,
                          color: secText,
                        ),
                      ],
                    ),
                  ),
                )
              : _loading
                  ? Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: priBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(),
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
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          text: 'Configure Run: ${_selectedOrder!.orderId}',
                          fontsize: titleMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 16),

                        if (_productConfigs.isNotEmpty) ...[
                          // ── MULTI-PRODUCT MODE ────────────────────────────
                          TextWidget(
                            text: 'Per-Product Material & Operator Selection',
                            fontsize: bodySmall, fontWeight: bold, color: secText,
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: priBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                isExpanded: true,
                                icon: Icon(Icons.keyboard_arrow_down_rounded, color: secText, size: 20),
                                hint: TextWidget(text: 'Select a Product to Configure', fontsize: bodyMedium, color: secText),
                                value: _productConfigs.isEmpty
                                    ? null
                                    : (_selectedProductConfigIndex < _productConfigs.length ? _selectedProductConfigIndex : 0),
                                items: List.generate(_productConfigs.length, (idx) {
                                  final c = _productConfigs[idx];
                                  return DropdownMenuItem<int>(
                                    value: idx,
                                    child: TextWidget(text: '${c.item.name} (${c.item.quantity} units)', fontsize: bodyMedium, color: priText),
                                  );
                                }),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedProductConfigIndex = val);
                                  }
                                },
                              ),
                            ),
                          ),
                          Builder(
                            builder: (context) {
                                final cfg = _productConfigs[_selectedProductConfigIndex < _productConfigs.length ? _selectedProductConfigIndex : 0];
                                final baseUnit = _getSelectedMaterialBaseUnit(cfg.selectedMaterialId);
                                final convertedVal = _calculateConvertedBaseQty(
                                  pieces: cfg.issueQty,
                                  cutLength: cfg.cutLength,
                                  lengthUnit: cfg.issueUnit,
                                  productName: cfg.item.name,
                                  baseUnit: baseUnit,
                                );
                                return Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: _canGenerate(cfg)
                                        ? success.withOpacity(0.04)
                                        : ((cfg.selectedMaterialId == null || cfg.selectedMaterialId!.isEmpty)
                                            ? priBg
                                            : error.withOpacity(0.04)),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _canGenerate(cfg)
                                          ? success.withOpacity(0.2)
                                          : ((cfg.selectedMaterialId == null || cfg.selectedMaterialId!.isEmpty)
                                              ? borderColor
                                              : error.withOpacity(0.2)),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Product header row with status
                                      Row(
                                        children: [
                                          Icon(Icons.widgets_rounded, size: 16, color: pri),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextWidget(
                                              text: '${cfg.item.name} (${cfg.item.quantity} units)',
                                              fontsize: bodyMedium, fontWeight: bold, color: priText,
                                            ),
                                          ),
                                          Builder(
                                            builder: (context) {
                                              final hasMat = cfg.selectedMaterialId != null && cfg.selectedMaterialId!.isNotEmpty;
                                              final matOk = hasMat && _isMaterialAvailableForConfig(cfg);
                                              final isReady = matOk && cfg.toolKitAvailable;
                                              final String bText = !hasMat ? 'Select Material' : (isReady ? 'Ready' : 'Shortage');
                                              final Color bColor = !hasMat ? Colors.orange : (isReady ? success : error);
                                              return Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: bColor.withOpacity(0.12),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: TextWidget(
                                                  text: bText,
                                                  fontsize: 9, fontWeight: bold,
                                                  color: bColor,
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),

                                      // ── SECTION 2: RAW MATERIAL (Full Width) ──
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(Icons.inventory_2_rounded, size: 14, color: secText),
                                              const SizedBox(width: 6),
                                              TextWidget(text: 'Raw Material', fontsize: bodySmall, fontWeight: bold, color: secText),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          _dropdown<String>(
                                            value: cfg.selectedMaterialId?.isEmpty ?? true ? null : cfg.selectedMaterialId,
                                            hint: TextWidget(
                                              text: 'Select Raw Material from Stock...',
                                              fontsize: 12,
                                              color: secText.withOpacity(0.7),
                                            ),
                                            items: _allMaterials.map((m) {
                                              final disp = _getMaterialDisplayStock(m);
                                              final double val = (disp['qty'] as num?)?.toDouble() ?? 0.0;
                                              final String unitStr = (disp['unit'] ?? m.unit ?? 'KG').toString();
                                              String qtyStr;
                                              if (unitStr == 'MT') {
                                                qtyStr = val.toStringAsFixed(3);
                                              } else if (unitStr == 'm' || unitStr == 'ft') {
                                                qtyStr = val.toStringAsFixed(2);
                                              } else {
                                                qtyStr = val == val.roundToDouble() ? val.toStringAsFixed(0) : val.toStringAsFixed(2);
                                              }

                                              final sizeStr = m.size.trim();
                                              String sizeLabel = '';
                                              if (sizeStr.isNotEmpty) {
                                                final lowerSize = sizeStr.toLowerCase();
                                                sizeLabel = (lowerSize.contains('mm') || lowerSize.contains('in') || lowerSize.contains('m'))
                                                    ? sizeStr
                                                    : '${sizeStr}mm';
                                              }
                                              final gradeStr = (m.grade ?? '').trim();

                                              String label = m.name;
                                              if (sizeLabel.isNotEmpty) label += ' ($sizeLabel)';
                                              if (gradeStr.isNotEmpty) label += ' - $gradeStr';
                                              label += ' ($qtyStr $unitStr)';

                                              return DropdownMenuItem(
                                                value: m.id,
                                                child: Row(children: [
                                                  Container(
                                                    width: 6, height: 6,
                                                    decoration: BoxDecoration(color: m.isAvailable ? success : error, shape: BoxShape.circle),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(label, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis, maxLines: 1),
                                                  ),
                                                ]),
                                              );
                                            }).toList(),
                                            onChanged: (v) {
                                              setState(() {
                                                cfg.selectedMaterialId = v;
                                              });
                                            },
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),

                                      // ── SECTION: ALLOCATED TOOLS (Full Width Below Raw Material with Search & Max 3-Item Scroll) ──
                                      _buildAllocatedToolsSection(
                                        tools: cfg.selectedTools,
                                        searchQuery: cfg.toolSearchQuery,
                                        onSearchChanged: (q) => setState(() => cfg.toolSearchQuery = q),
                                        onQtyChanged: (tool, newQty) => setState(() {
                                          tool['qty'] = newQty;
                                          cfg.selectedTools = List<Map<String, dynamic>>.from(cfg.selectedTools);
                                        }),
                                        onRemoveTool: (tool) => setState(() {
                                          cfg.selectedTools = cfg.selectedTools.where((t) => t['code'] != tool['code']).toList();
                                        }),
                                        onAddTool: (v) {
                                          if (v != null) {
                                            final selList = _masterTools.where((t) => t.code == v);
                                            if (selList.isNotEmpty) {
                                              final sel = selList.first;
                                              final targetName = cfg.item.name;
                                              final base = _getBaseItemName(targetName).trim().toLowerCase();
                                              final req = _itemRequirementMap[base];
                                              String autoSec = '';
                                              String autoProg = '';
                                              if (req != null) {
                                                for (final rt in req.tools) {
                                                  if (rt.toolCode.trim().toLowerCase() == sel.code.trim().toLowerCase()) {
                                                    autoSec = rt.sectionName.trim();
                                                    autoProg = rt.programFileName.trim();
                                                    break;
                                                  }
                                                }
                                                if (autoProg.isEmpty && req.programFileName.trim().isNotEmpty) {
                                                  autoProg = req.programFileName.trim();
                                                }
                                              }
                                              final finalSec = autoSec;
                                              final finalProg = autoProg.isNotEmpty ? autoProg : (cfg.programFileName.isNotEmpty ? cfg.programFileName : '');
                                              setState(() {
                                                cfg.selectedTools = List<Map<String, dynamic>>.from(cfg.selectedTools)..add({
                                                  'code': sel.code,
                                                  'name': sel.name,
                                                  'size': sel.size.trim(),
                                                  'sectionName': finalSec,
                                                  'programFileName': finalProg,
                                                  'qty': 1,
                                                  'condition': 'Good',
                                                });
                                              });
                                            }
                                          }
                                        },
                                        activeProductItemName: cfg.item.name,
                                      ),
                                      const SizedBox(height: 16),

                                      // ── SECTION: PRODUCT SETUPS / OPERATIONS ──
                                      _buildProductSetupsSection(
                                        setups: cfg.setups,
                                        onAddSetup: () => setState(() {
                                          cfg.setups.add(ItemSetupRequirement(
                                            setupNumber: cfg.setups.length + 1,
                                            setupName: '',
                                          ));
                                        }),
                                        onRemoveSetup: (idx) => setState(() {
                                          cfg.setups.removeAt(idx);
                                          for (int i = 0; i < cfg.setups.length; i++) {
                                            cfg.setups[i] = cfg.setups[i].copyWith(setupNumber: i + 1);
                                          }
                                        }),
                                        onUpdateSetupName: (idx, newName) {
                                          cfg.setups[idx] = cfg.setups[idx].copyWith(setupName: newName);
                                        },
                                      ),
                                      const SizedBox(height: 10),

                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                 // ── BOM Details (1-Piece Calculation) card ─────
                                                 Builder(
                                                    builder: (context) {
                                                      final cutLen = cfg.cutLength;
                                                      // Show as soon as cut length > 0 AND item requirement is set in Master
                                                      if (cutLen <= 0) return const SizedBox.shrink();
                                                      final baseName = _getBaseItemName(cfg.item.name);
                                                      final hasBomSet = _itemRequirementMap.containsKey(baseName.trim().toLowerCase());
                                                      if (!hasBomSet) return const SizedBox.shrink();
                                                      
                                                      final runQty = cfg.issueQty > 0 ? cfg.issueQty : (cfg.item.quantity > 0 ? cfg.item.quantity.toDouble() : 0.0);

                                                      double cutLenMeters = 0.0;
                                                      final lowerUnit = cfg.issueUnit.trim().toLowerCase();
                                                      if (lowerUnit == 'm' || lowerUnit == 'meter') {
                                                        cutLenMeters = cutLen;
                                                      } else if (lowerUnit == 'mm') {
                                                        cutLenMeters = cutLen / 1000.0;
                                                      } else if (lowerUnit == 'ft' || lowerUnit == 'feet') {
                                                        cutLenMeters = cutLen / 3.28084;
                                                      } else if (lowerUnit == 'in' || lowerUnit == 'inch') {
                                                        cutLenMeters = (cutLen / 12.0) / 3.28084;
                                                      } else {
                                                        cutLenMeters = cutLen;
                                                      }
                                                      final cutLenFeet = cutLenMeters * 3.28084;

                                                      final baseUnit = _getSelectedMaterialBaseUnit(cfg.selectedMaterialId);
                                                      final singleConvertedVal = _calculateConvertedBaseQty(
                                                        pieces: 1.0,
                                                        cutLength: cutLen,
                                                        lengthUnit: cfg.issueUnit,
                                                        productName: cfg.item.name,
                                                        baseUnit: baseUnit,
                                                      );
                                                      
                                                      double displaySingleVal = singleConvertedVal;
                                                      String displayUnitLabel = baseUnit.isEmpty ? 'Kgs' : baseUnit;
                                                      final lowerActiveDefault = _activeDefaultUnit.trim().toLowerCase();
                                                      final lowerBase = baseUnit.trim().toLowerCase();
                                                      if ((lowerActiveDefault == 'mt' || lowerActiveDefault.contains('metric ton')) && (lowerBase == 'kg' || lowerBase == 'kgs')) {
                                                        displaySingleVal = singleConvertedVal / 1000.0;
                                                        displayUnitLabel = 'MT';
                                                      } else if ((lowerActiveDefault == 'kg' || lowerActiveDefault == 'kgs') && (lowerBase == 'mt' || lowerBase.contains('metric ton'))) {
                                                        displaySingleVal = singleConvertedVal * 1000.0;
                                                        displayUnitLabel = 'Kgs';
                                                      }

                                                      final singleWeightStr = displayUnitLabel == 'MT' ? '${displaySingleVal.toStringAsFixed(4)} MT' : '${displaySingleVal.toStringAsFixed(3)} Kgs';

                                                      return Container(
                                                        margin: const EdgeInsets.only(top: 8, bottom: 12),
                                                        padding: const EdgeInsets.all(10),
                                                        decoration: BoxDecoration(
                                                          color: pri.withOpacity(0.04),
                                                          borderRadius: BorderRadius.circular(10),
                                                          border: Border.all(color: pri.withOpacity(0.2)),
                                                        ),
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            Row(
                                                              children: [
                                                                Icon(Icons.calculate_outlined, size: 14, color: pri),
                                                                const SizedBox(width: 6),
                                                                TextWidget(
                                                                  text: 'BOM Details (1-Piece Calculation)',
                                                                  fontsize: 10,
                                                                  fontWeight: bold,
                                                                  color: priText,
                                                                ),
                                                              ],
                                                            ),
                                                            const SizedBox(height: 6),
                                                            const Divider(height: 1),
                                                            const SizedBox(height: 6),
                                                            Row(
                                                              children: [
                                                                // Column 1: Cut Length / Piece
                                                                Expanded(
                                                                  child: Column(
                                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                                    children: [
                                                                      TextWidget(text: 'Cut Length / Piece', fontsize: 9, color: secText),
                                                                      const SizedBox(height: 2),
                                                                      TextWidget(
                                                                        text: '$cutLen ${cfg.issueUnit} (~${cutLenMeters.toStringAsFixed(3)}m / ${cutLenFeet.toStringAsFixed(2)}ft)',
                                                                        fontsize: 10,
                                                                        fontWeight: bold,
                                                                        color: pri,
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                                Container(height: 24, width: 1, color: borderColor, margin: const EdgeInsets.symmetric(horizontal: 6)),
                                                                // Column 2: Material Weight / Pc
                                                                Expanded(
                                                                  child: Column(
                                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                                    children: [
                                                                      TextWidget(text: 'Material Weight / Pc', fontsize: 9, color: secText),
                                                                      const SizedBox(height: 2),
                                                                      TextWidget(
                                                                        text: singleWeightStr,
                                                                        fontsize: 10,
                                                                        fontWeight: bold,
                                                                        color: pri,
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                               ],
                                                             ),
                                                           ],
                                                         ),
                                                       );
                                                     },
                                                   ),
                                                  const SizedBox(height: 12),
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      flex: 3,
                                                      child: SizedBox(
                                                        height: 48,
                                                        child: TextFormField(
                                                          key: ValueKey('multi_qty_${cfg.item.name}'),
                                                          initialValue: cfg.issueQty > 0 ? cfg.issueQty.toStringAsFixed(cfg.issueQty == cfg.issueQty.roundToDouble() ? 0 : 2) : '1',
                                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                                          style: TextStyle(fontSize: 12, color: priText),
                                                          decoration: InputDecoration(
                                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                                            labelText: 'Qty (Nos)',
                                                            labelStyle: TextStyle(fontSize: 10, color: secText, fontWeight: FontWeight.bold),
                                                            filled: true,
                                                            fillColor: priBg,
                                                            enabledBorder: OutlineInputBorder(
                                                              borderRadius: BorderRadius.circular(8),
                                                              borderSide: const BorderSide(color: borderColor),
                                                            ),
                                                            focusedBorder: OutlineInputBorder(
                                                              borderRadius: BorderRadius.circular(8),
                                                              borderSide: BorderSide(color: pri),
                                                            ),
                                                          ),
                                                          onChanged: (v) {
                                                            final parsed = double.tryParse(v);
                                                            if (parsed != null) {
                                                              setState(() => cfg.issueQty = parsed);
                                                            } else if (v.isEmpty) {
                                                              setState(() => cfg.issueQty = 0.0);
                                                            }
                                                            print('Qty (Nos) changed [Multi-Product - ${cfg.item.name}]: $v');
                                                          },
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Expanded(
                                                      flex: 3,
                                                      child: SizedBox(
                                                        height: 48,
                                                        child: TextFormField(
                                                          key: ValueKey('multi_cut_${cfg.item.name}'),
                                                          initialValue: cfg.cutLength.toStringAsFixed(cfg.cutLength == cfg.cutLength.roundToDouble() ? 0 : 2),
                                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                                          style: TextStyle(fontSize: 12, color: priText),
                                                          decoration: InputDecoration(
                                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                                            labelText: 'Cut Length',
                                                            labelStyle: TextStyle(fontSize: 10, color: secText, fontWeight: FontWeight.bold),
                                                            filled: true,
                                                            fillColor: priBg,
                                                            enabledBorder: OutlineInputBorder(
                                                              borderRadius: BorderRadius.circular(8),
                                                              borderSide: const BorderSide(color: borderColor),
                                                            ),
                                                            focusedBorder: OutlineInputBorder(
                                                              borderRadius: BorderRadius.circular(8),
                                                              borderSide: BorderSide(color: pri),
                                                            ),
                                                          ),
                                                          onChanged: (v) {
                                                            final parsed = double.tryParse(v);
                                                            if (parsed != null && parsed >= 0) {
                                                              setState(() => cfg.cutLength = parsed);
                                                            }
                                                          },
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Expanded(
                                                      flex: 2,
                                                      child: SizedBox(
                                                        height: 48,
                                                        child: DropdownButtonFormField<String>(
                                                          value: cfg.issueUnit,
                                                          icon: Icon(Icons.keyboard_arrow_down_rounded, color: secText, size: 20),
                                                          dropdownColor: Colors.white,
                                                          style: TextStyle(fontSize: 12, color: priText),
                                                          decoration: InputDecoration(
                                                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                                            labelText: 'Unit',
                                                            labelStyle: TextStyle(fontSize: 9, color: secText, fontWeight: FontWeight.bold),
                                                            filled: true,
                                                            fillColor: priBg,
                                                            enabledBorder: OutlineInputBorder(
                                                              borderRadius: BorderRadius.circular(8),
                                                              borderSide: const BorderSide(color: borderColor),
                                                            ),
                                                            focusedBorder: OutlineInputBorder(
                                                              borderRadius: BorderRadius.circular(8),
                                                              borderSide: BorderSide(color: pri),
                                                            ),
                                                          ),
                                                          items: (() {
                                                            final available = (_allUnits.isEmpty
                                                                ? ['mm', 'm', 'ft', 'in', 'KGS', 'Kg', 'PCS', 'Pcs']
                                                                : _allUnits.map((u) => u.name).toList());
                                                            final set = <String>{...available};
                                                            if (cfg.issueUnit.isNotEmpty) set.add(cfg.issueUnit);
                                                            return set.map((u) => DropdownMenuItem<String>(value: u, child: Text(u))).toList();
                                                          })(),
                                                          onChanged: (val) {
                                                            if (val != null) {
                                                              setState(() => cfg.issueUnit = val);
                                                            }
                                                          },
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                 ),
                                                 const SizedBox(height: 4),
                                                 // ── Multi-Product Calculation Details (Total Length & Weight to Deduct) ──
                                                 Builder(
                                                   builder: (context) {
                                                     if (cfg.issueQty <= 0) return const SizedBox.shrink();
                                                     final totalLengthVal = cfg.issueQty * cfg.cutLength;
                                                     
                                                     double lenInMeters = 0.0;
                                                     final lowerUnit = cfg.issueUnit.trim().toLowerCase();
                                                     if (lowerUnit == 'm' || lowerUnit == 'meter') {
                                                       lenInMeters = totalLengthVal;
                                                     } else if (lowerUnit == 'mm') {
                                                       lenInMeters = totalLengthVal / 1000.0;
                                                     } else if (lowerUnit == 'ft' || lowerUnit == 'feet') {
                                                       lenInMeters = totalLengthVal / 3.28084;
                                                     } else if (lowerUnit == 'in' || lowerUnit == 'inch') {
                                                       lenInMeters = (totalLengthVal / 12.0) / 3.28084;
                                                     } else {
                                                       lenInMeters = totalLengthVal;
                                                     }
                                                     final lenInFeet = lenInMeters * 3.28084;
                                                     
                                                     final totalLenStr = totalLengthVal.toStringAsFixed(2);
                                                     final mStr = lenInMeters.toStringAsFixed(2);
                                                     final ftStr = lenInFeet.toStringAsFixed(2);
                                                     
                                                     final baseUnit = _getSelectedMaterialBaseUnit(cfg.selectedMaterialId);
                                                     final convertedVal = _calculateConvertedBaseQty(
                                                       pieces: cfg.issueQty,
                                                       cutLength: cfg.cutLength > 0 ? cfg.cutLength : 1.0,
                                                       lengthUnit: cfg.issueUnit,
                                                       productName: cfg.item.name,
                                                       baseUnit: baseUnit,
                                                     );
                                                     
                                                     double displayVal = convertedVal;
                                                     String displayUnitLabel = baseUnit;
                                                     final lowerActiveDefault = _activeDefaultUnit.trim().toLowerCase();
                                                     final lowerBase = baseUnit.trim().toLowerCase();
                                                     if ((lowerActiveDefault == 'mt' || lowerActiveDefault.contains('metric ton')) && (lowerBase == 'kg' || lowerBase == 'kgs')) {
                                                       displayVal = convertedVal / 1000.0;
                                                       displayUnitLabel = 'MT';
                                                     } else if ((lowerActiveDefault == 'kg' || lowerActiveDefault == 'kgs') && (lowerBase == 'mt' || lowerBase.contains('metric ton'))) {
                                                       displayVal = convertedVal * 1000.0;
                                                       displayUnitLabel = 'Kgs';
                                                     }
                                                     
                                                     final valStr = displayUnitLabel == 'MT' ? displayVal.toStringAsFixed(4) : displayVal.toStringAsFixed(2);
                                                     return Padding(
                                                       padding: const EdgeInsets.only(top: 4),
                                                       child: Column(
                                                         crossAxisAlignment: CrossAxisAlignment.start,
                                                         children: [
                                                           TextWidget(
                                                             text: 'Total Length: $totalLenStr ${cfg.issueUnit} (~ $mStr m / $ftStr ft)',
                                                             fontsize: 11,
                                                             fontWeight: bold,
                                                             color: pri,
                                                           ),
                                                           const SizedBox(height: 2),
                                                           TextWidget(
                                                             text: 'Weight to Deduct: $valStr $displayUnitLabel',
                                                             fontsize: 10,
                                                             fontWeight: bold,
                                                             color: secText,
                                                           ),
                                                         ],
                                                       ),
                                                     );
                                                   }
                                                 ),
                                                 // ── Dynamic Calculation Summary Card (Multi-Product) ──
                                                 Builder(builder: (context) {
                                                   if (cfg.issueQty <= 0) return const SizedBox.shrink();
                                                   final baseName = _getBaseItemName(cfg.item.name);
                                                   final itemReq = _itemRequirementMap[baseName.toLowerCase()];
                                                   final runsPerPc = itemReq?.runsPerPiece ?? 1;
                                                   final totalRuns = (cfg.issueQty * runsPerPc).toInt();
                                                   final matAvail = _isMaterialAvailableForConfig(cfg);
                                                   return Container(
                                                     margin: const EdgeInsets.only(top: 10),
                                                     padding: const EdgeInsets.all(10),
                                                     decoration: BoxDecoration(
                                                       color: pri.withOpacity(0.06),
                                                       borderRadius: BorderRadius.circular(8),
                                                       border: Border.all(color: pri.withOpacity(0.2)),
                                                     ),
                                                     child: Row(
                                                       mainAxisAlignment: MainAxisAlignment.spaceAround,
                                                       children: [
                                                         Column(
                                                           crossAxisAlignment: CrossAxisAlignment.start,
                                                           children: [
                                                             TextWidget(text: 'Total Production Runs', fontsize: 9, fontWeight: medium, color: secText),
                                                             const SizedBox(height: 2),
                                                             TextWidget(
                                                               text: '$totalRuns Runs (${cfg.issueQty.toInt()} pcs × $runsPerPc)',
                                                               fontsize: 11,
                                                               fontWeight: bold,
                                                               color: pri,
                                                             ),
                                                           ],
                                                         ),
                                                         Container(height: 24, width: 1, color: borderColor),
                                                         Column(
                                                           crossAxisAlignment: CrossAxisAlignment.start,
                                                           children: [
                                                             TextWidget(text: 'Total Material Required', fontsize: 9, fontWeight: medium, color: secText),
                                                             const SizedBox(height: 2),
                                                             TextWidget(
                                                               text: cfg.cutLength > 0
                                                                   ? '${(cfg.issueQty * cfg.cutLength).toStringAsFixed(1)} ${cfg.issueUnit}'
                                                                   : '${cfg.issueQty.toStringAsFixed(0)} Nos',
                                                               fontsize: 11,
                                                               fontWeight: bold,
                                                               color: priText,
                                                             ),
                                                           ],
                                                         ),
                                                         Container(height: 24, width: 1, color: borderColor),
                                                         Column(
                                                           crossAxisAlignment: CrossAxisAlignment.start,
                                                           children: [
                                                             TextWidget(text: 'Stock Sufficiency', fontsize: 9, fontWeight: medium, color: secText),
                                                             const SizedBox(height: 2),
                                                             TextWidget(
                                                               text: matAvail ? 'Sufficient Stock ✓' : 'Shortage ⚠',
                                                               fontsize: 11,
                                                               fontWeight: bold,
                                                               color: matAvail ? success : error,
                                                             ),
                                                           ],
                                                         ),
                                                       ],
                                                     ),
                                                   );
                                                 }),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),

                                      // Assignments row: Machine & Operator
                                      Row(
                                        children: [
                                           Expanded(
                                            child: _dropdown<String>(
                                              value: cfg.machine,
                                              hint: TextWidget(
                                                text: 'Select Machine *',
                                                fontsize: 12,
                                                color: secText.withOpacity(0.7),
                                              ),
                                              items: [
                                                ..._availableMachines.map((m) => DropdownMenuItem(value: m.name, child: Text(m.status == 'Available' ? m.name : '${m.name} (${m.status})', style: TextStyle(fontSize: 12, color: priText)))),
                                                if (cfg.machine != null && cfg.machine!.isNotEmpty && !_availableMachines.any((m) => m.name == cfg.machine))
                                                  DropdownMenuItem(value: cfg.machine, child: Text(cfg.machine!, style: const TextStyle(fontSize: 12))),
                                              ],
                                              onChanged: (v) => setState(() => cfg.machine = v ?? ''),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: _dropdown<String>(
                                              value: cfg.operatorId?.isEmpty ?? true ? null : cfg.operatorId,
                                              hint: TextWidget(
                                                text: 'Select Operator *',
                                                fontsize: 12,
                                                color: secText.withOpacity(0.7),
                                              ),
                                              items: _operators.map((op) => DropdownMenuItem(value: op.employeeId, child: Text(op.name, style: const TextStyle(fontSize: 12)))).toList(),
                                              onChanged: (v) => setState(() => cfg.operatorId = v),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),

                                      // Per-product Action Button or Block Warning
                                      // Only raw material shortage blocks production.
                                      // Toolkit shortage shows a warning but does NOT block.
                                       if (cfg.selectedMaterialId == null || cfg.selectedMaterialId!.isEmpty) ...[
                                         Container(
                                           padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                           width: double.infinity,
                                           decoration: BoxDecoration(
                                             color: Colors.orange.withOpacity(0.08),
                                             borderRadius: BorderRadius.circular(8),
                                           ),
                                           child: Row(
                                             mainAxisAlignment: MainAxisAlignment.center,
                                             children: [
                                               Icon(Icons.info_outline_rounded, size: 14, color: Colors.orange),
                                               const SizedBox(width: 6),
                                               TextWidget(
                                                 text: 'Please select Raw Material to check stock availability',
                                                 fontsize: 10,
                                                 fontWeight: bold,
                                                 color: Colors.orange,
                                               ),
                                             ],
                                           ),
                                         ),
                                       ] else if (!_isMaterialAvailableForConfig(cfg)) ...[
                                         Container(
                                           padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                           width: double.infinity,
                                           decoration: BoxDecoration(
                                             color: error.withOpacity(0.08),
                                             borderRadius: BorderRadius.circular(8),
                                           ),
                                           child: Row(
                                             mainAxisAlignment: MainAxisAlignment.center,
                                             children: [
                                               Icon(Icons.warning_amber_rounded, size: 14, color: error),
                                               const SizedBox(width: 6),
                                               TextWidget(
                                                 text: 'Raw Material Shortage: Resolve to start',
                                                 fontsize: 10,
                                                 fontWeight: bold,
                                                 color: error,
                                               ),
                                             ],
                                           ),
                                         ),
                                       ] else ...[
                                        SizedBox(
                                          width: double.infinity,
                                          height: 48,
                                          child: ElevatedButton.icon(
                                            onPressed: _submitting ? null : () => _triggerReleaseFlowForProduct(cfg),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: success,
                                              foregroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                              padding: EdgeInsets.zero,
                                            ),
                                            icon: const Icon(Icons.play_circle_fill_rounded, size: 16),
                                            label: TextWidget(
                                              text: 'Start Production & Print Slips',
                                              fontsize: bodySmall,
                                              fontWeight: bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],

                                    ],
                                  ),
                                );
                            },
                          ),
                          const SizedBox(height: 16),
                        ] else ...[
                          // ── SINGLE-PRODUCT MODE ─────────────────
                          Builder(builder: (context) {
                            final baseName = _getBaseItemName(_selectedOrder?.productName ?? '');
                            final hasPredef = _itemRequirementMap.containsKey(baseName.toLowerCase());
                            final itemReq = _itemRequirementMap[baseName.toLowerCase()];
                            if (hasPredef && itemReq != null) {
                              return Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: pri.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: pri.withOpacity(0.25)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.check_circle_rounded, size: 16, color: pri),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextWidget(
                                        text: 'Predefined Requirements loaded from Item Master (Runs: ${itemReq.runsPerPiece}/pc${_cutLength > 0 ? ', Cut: $_cutLength$_issueUnit' : ''})',
                                        fontsize: 11,
                                        fontWeight: semiBold,
                                        color: pri,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            } else {
                              return Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.amber.withOpacity(0.3)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.info_outline_rounded, size: 16, color: Colors.orange.shade800),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextWidget(
                                        text: 'No predefined requirements for "$baseName". Configure details below or define in Item Master.',
                                        fontsize: 11,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pushNamed(context, '/master-data/item-requirements'),
                                      child: const Text('Item Master', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                              );
                            }
                          }),
                          TextWidget(text: 'Resource Provisioning (Raw Materials & Tool Kits)', fontsize: bodySmall, fontWeight: bold, color: secText),
                          const SizedBox(height: 12),

                          // ── RAW MATERIAL (Full Width) ──
                          Tooltip(
                            message: "Select raw material batch from active inventory stock",
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _materialsAvailable
                                    ? success.withOpacity(0.06)
                                    : ((_selectedMaterialId == null || _selectedMaterialId!.isEmpty)
                                        ? priBg
                                        : error.withOpacity(0.06)),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _materialsAvailable
                                      ? success.withOpacity(0.3)
                                      : ((_selectedMaterialId == null || _selectedMaterialId!.isEmpty)
                                          ? borderColor
                                          : error.withOpacity(0.3)),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.inventory_2_rounded, size: 14, color: secText),
                                      const SizedBox(width: 6),
                                      TextWidget(text: 'Raw Material', fontsize: bodySmall, fontWeight: bold, color: secText),
                                      const Spacer(),
                                      Container(
                                        width: 8, height: 8,
                                        decoration: BoxDecoration(
                                          color: _materialsAvailable ? success : error,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      TextWidget(
                                        text: _materialsAvailable ? 'Available' : 'Shortage',
                                        fontsize: 9, fontWeight: bold,
                                        color: _materialsAvailable ? success : error,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  _dropdown<String>(
                                    value: _selectedMaterialId,
                                    hint: TextWidget(
                                      text: 'Select Raw Material',
                                      fontsize: 12,
                                      color: secText.withOpacity(0.7),
                                    ),
                                    items: _allMaterials.map((m) {
                                      final disp = _getMaterialDisplayStock(m);
                                      final double val = (disp['qty'] as num?)?.toDouble() ?? 0.0;
                                      final String unitStr = (disp['unit'] ?? m.unit ?? 'KG').toString();
                                      String qtyStr;
                                      if (unitStr == 'MT') {
                                        qtyStr = val.toStringAsFixed(3);
                                      } else if (unitStr == 'm' || unitStr == 'ft') {
                                        qtyStr = val.toStringAsFixed(2);
                                      } else {
                                        qtyStr = val == val.roundToDouble() ? val.toStringAsFixed(0) : val.toStringAsFixed(2);
                                      }
                                      return DropdownMenuItem(
                                        value: m.id,
                                        child: Row(children: [
                                          Container(
                                            width: 8, height: 8,
                                            decoration: BoxDecoration(
                                              color: m.isAvailable ? success : error,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              '${m.name} (${m.size.isNotEmpty ? "${m.size} - " : ""}${m.grade ?? ""}) ($qtyStr $unitStr)',
                                              style: const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1,
                                            ),
                                          ),
                                        ]),
                                      );
                                    }).toList(),
                                    onChanged: (v) {
                                      setState(() {
                                        _selectedMaterialId = v;
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // ── ALLOCATED TOOLS CARD (Full Width Below Raw Material with Search & Max 3-Item Scroll) ──
                          _buildAllocatedToolsSection(
                            tools: _selectedTools,
                            searchQuery: _singleProductToolSearchQuery,
                            onSearchChanged: (q) => setState(() => _singleProductToolSearchQuery = q),
                            onQtyChanged: (tool, newQty) => setState(() {
                              tool['qty'] = newQty;
                              _selectedTools = List<Map<String, dynamic>>.from(_selectedTools);
                            }),
                            onRemoveTool: (tool) => setState(() {
                              _selectedTools = _selectedTools.where((t) => t['code'] != tool['code']).toList();
                            }),
                            onAddTool: (v) {
                              if (v != null) {
                                final selList = _masterTools.where((t) => t.code == v);
                                if (selList.isNotEmpty) {
                                  final sel = selList.first;
                                  final targetName = _selectedOrder?.productName ?? '';
                                  final base = _getBaseItemName(targetName).trim().toLowerCase();
                                  final req = _itemRequirementMap[base];
                                  String autoSec = '';
                                  String autoProg = '';
                                  if (req != null) {
                                    for (final rt in req.tools) {
                                      if (rt.toolCode.trim().toLowerCase() == sel.code.trim().toLowerCase()) {
                                        autoSec = rt.sectionName.trim();
                                        autoProg = rt.programFileName.trim();
                                        break;
                                      }
                                    }
                                    if (autoProg.isEmpty && req.programFileName.trim().isNotEmpty) {
                                      autoProg = req.programFileName.trim();
                                    }
                                  }
                                  setState(() {
                                    _selectedTools = List<Map<String, dynamic>>.from(_selectedTools)..add({
                                      'code': sel.code,
                                      'name': sel.name,
                                      'size': sel.size.trim(),
                                      'sectionName': autoSec,
                                      'programFileName': autoProg,
                                      'qty': 1,
                                      'condition': 'Good',
                                    });
                                  });
                                }
                              }
                            },
                            activeProductItemName: _selectedOrder?.productName,
                          ),
                          const SizedBox(height: 16),

                          // ── SECTION: PRODUCT SETUPS / OPERATIONS ──
                          _buildProductSetupsSection(
                            setups: _selectedSetups,
                            onUpdateSetupName: (idx, newName) {
                              _selectedSetups[idx] = _selectedSetups[idx].copyWith(setupName: newName);
                            },
                          ),
                          const SizedBox(height: 16),

                          // Issue Qty inputs for single-product mode
                          Builder(
                            builder: (context) {
                              final baseUnit = _getSelectedMaterialBaseUnit(_selectedMaterialId);
                              final convertedVal = _calculateConvertedBaseQty(
                                pieces: _issueQty,
                                cutLength: _cutLength,
                                lengthUnit: _issueUnit,
                                productName: _selectedOrder?.productName ?? '',
                                baseUnit: baseUnit,
                              );
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _buildField(
                                      label: 'Raw Material Issue Qty',
                                      tooltip: "Determine the total pieces (Nos) and cut length/unit to issue for this run",
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                           // ── BOM Details (1-Piece Calculation) card ────────
                                           Builder(
                                             builder: (context) {
                                               // Show as soon as cut length > 0 (no need for qty)
                                               if (_cutLength <= 0) return const SizedBox.shrink();

                                               final lowerUnit = _issueUnit.trim().toLowerCase();

                                               double cutLenMeters = 0.0;
                                               if (lowerUnit == 'm' || lowerUnit == 'meter') {
                                                 cutLenMeters = _cutLength;
                                               } else if (lowerUnit == 'mm') {
                                                 cutLenMeters = _cutLength / 1000.0;
                                               } else if (lowerUnit == 'ft' || lowerUnit == 'feet') {
                                                 cutLenMeters = _cutLength / 3.28084;
                                               } else if (lowerUnit == 'in' || lowerUnit == 'inch') {
                                                 cutLenMeters = (_cutLength / 12.0) / 3.28084;
                                               } else {
                                                 cutLenMeters = _cutLength;
                                               }
                                               final cutLenFeet = cutLenMeters * 3.28084;
                                               // 1-piece weight
                                               final singleBaseUnit = _getSelectedMaterialBaseUnit(_selectedMaterialId);
                                               final singleConvVal = _calculateConvertedBaseQty(
                                                 pieces: 1.0,
                                                 cutLength: _cutLength,
                                                 lengthUnit: _issueUnit,
                                                 productName: _selectedOrder?.productName ?? '',
                                                 baseUnit: singleBaseUnit,
                                               );
                                               double displaySingleVal = singleConvVal;
                                               String displaySingleUnit = singleBaseUnit.isEmpty ? 'Kgs' : singleBaseUnit;
                                               final lowerActiveDefault = _activeDefaultUnit.trim().toLowerCase();
                                               final lowerBaseU = singleBaseUnit.trim().toLowerCase();
                                               if ((lowerActiveDefault == 'mt' || lowerActiveDefault.contains('metric ton')) && (lowerBaseU == 'kg' || lowerBaseU == 'kgs')) {
                                                 displaySingleVal = singleConvVal / 1000.0;
                                                 displaySingleUnit = 'MT';
                                               } else if ((lowerActiveDefault == 'kg' || lowerActiveDefault == 'kgs') && (lowerBaseU == 'mt' || lowerBaseU.contains('metric ton'))) {
                                                 displaySingleVal = singleConvVal * 1000.0;
                                                 displaySingleUnit = 'Kgs';
                                               }
                                               final singleWeightStr = displaySingleUnit == 'MT'
                                                   ? '\${displaySingleVal.toStringAsFixed(4)} MT'
                                                   : '\${displaySingleVal.toStringAsFixed(3)} Kgs';
                                               // Column 3: Total Requirement - only when qty is entered
                                               final hasQty = _issueQty > 0;
                                               String? totalWeightStr;
                                               String? totalLenStr;
                                               if (hasQty) {
                                                 final totalConvVal = _calculateConvertedBaseQty(
                                                   pieces: _issueQty,
                                                   cutLength: _cutLength,
                                                   lengthUnit: _issueUnit,
                                                   productName: _selectedOrder?.productName ?? '',
                                                   baseUnit: singleBaseUnit,
                                                 );
                                                 double displayTotalVal = totalConvVal;
                                                 if ((lowerActiveDefault == 'mt' || lowerActiveDefault.contains('metric ton')) && (lowerBaseU == 'kg' || lowerBaseU == 'kgs')) {
                                                   displayTotalVal = totalConvVal / 1000.0;
                                                 } else if ((lowerActiveDefault == 'kg' || lowerActiveDefault == 'kgs') && (lowerBaseU == 'mt' || lowerBaseU.contains('metric ton'))) {
                                                   displayTotalVal = totalConvVal * 1000.0;
                                                 }
                                                 totalWeightStr = displaySingleUnit == 'MT'
                                                     ? '\${displayTotalVal.toStringAsFixed(4)} MT'
                                                     : '\${displayTotalVal.toStringAsFixed(2)} Kgs';
                                                 final totalLenInUnit = _issueQty * _cutLength;
                                                 totalLenStr = '\${totalLenInUnit.toStringAsFixed(1)} \$_issueUnit';
                                               }
                                               return Container(
                                                 margin: const EdgeInsets.only(top: 4, bottom: 4),
                                                 padding: const EdgeInsets.all(10),
                                                 decoration: BoxDecoration(
                                                   color: pri.withOpacity(0.04),
                                                   borderRadius: BorderRadius.circular(10),
                                                   border: Border.all(color: pri.withOpacity(0.2)),
                                                 ),
                                                 child: Column(
                                                   crossAxisAlignment: CrossAxisAlignment.start,
                                                   children: [
                                                     Row(
                                                       children: [
                                                         Icon(Icons.calculate_outlined, size: 14, color: pri),
                                                         const SizedBox(width: 6),
                                                         TextWidget(
                                                           text: 'BOM Details (1-Piece Calculation)',
                                                           fontsize: 10,
                                                           fontWeight: bold,
                                                           color: priText,
                                                         ),
                                                       ],
                                                     ),
                                                     const SizedBox(height: 6),
                                                     const Divider(height: 1),
                                                     const SizedBox(height: 6),
                                                     Row(
                                                       children: [
                                                         // Column 1: Cut Length / Piece
                                                         Expanded(
                                                           child: Column(
                                                             crossAxisAlignment: CrossAxisAlignment.start,
                                                             children: [
                                                               TextWidget(text: 'Cut Length / Piece', fontsize: 9, color: secText),
                                                               const SizedBox(height: 2),
                                                               TextWidget(
                                                                 text: '${_cutLength.toStringAsFixed(2)} $_issueUnit (~ ${cutLenMeters.toStringAsFixed(3)} m / ${cutLenFeet.toStringAsFixed(2)} ft)',
                                                                 fontsize: 10,
                                                                 fontWeight: bold,
                                                                 color: priText,
                                                               ),
                                                             ],
                                                           ),
                                                         ),
                                                         Container(height: 24, width: 1, color: borderColor, margin: const EdgeInsets.symmetric(horizontal: 6)),
                                                         // Column 2: Material Weight / Pc
                                                         Expanded(
                                                           child: Column(
                                                             crossAxisAlignment: CrossAxisAlignment.start,
                                                             children: [
                                                               TextWidget(text: 'Material Weight / Pc', fontsize: 9, color: secText),
                                                               const SizedBox(height: 2),
                                                               TextWidget(
                                                                 text: singleWeightStr,
                                                                 fontsize: 10,
                                                                 fontWeight: bold,
                                                                 color: pri,
                                                               ),
                                                             ],
                                                           ),
                                                         ),
                                                       ],
                                                     ),
                                                   ],
                                                 ),
                                               );
                                             },
                                           ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Expanded(
                                                flex: 3,
                                                child: TextFormField(
                                                  controller: _issueQtyCtrl,
                                                  focusNode: _issueQtyFocus,
                                                  autovalidateMode: AutovalidateMode.onUserInteraction,
                                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                                  style: TextStyle(fontSize: 13, color: priText),
                                                  decoration: InputDecoration(
                                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                                    labelText: 'Qty (Nos)',
                                                    labelStyle: TextStyle(fontSize: 10, color: secText, fontWeight: FontWeight.bold),
                                                    filled: true,
                                                    fillColor: priBg,
                                                    enabledBorder: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(8),
                                                      borderSide: const BorderSide(color: borderColor),
                                                    ),
                                                    focusedBorder: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(8),
                                                      borderSide: BorderSide(color: pri),
                                                    ),
                                                  ),
                                                  validator: (v) {
                                                    if (v == null || v.isEmpty) return 'Required';
                                                    final parsed = double.tryParse(v);
                                                    if (parsed == null || parsed <= 0) return 'Invalid quantity';
                                                    // Convert user-entered Nos → physical base unit (Kg/MT) before comparing
                                                    final baseUnit = _getSelectedMaterialBaseUnit(_selectedMaterialId);
                                                    final reqPhysicalQty = _calculateConvertedBaseQty(
                                                      pieces: parsed,
                                                      cutLength: _cutLength,
                                                      lengthUnit: _issueUnit,
                                                      productName: _selectedOrder?.productName ?? '',
                                                      baseUnit: baseUnit,
                                                    );
                                                    final avail = _getSelectedMaterialAvailableStock(_selectedMaterialId);
                                                    if (reqPhysicalQty > avail) {
                                                      return 'Insufficient stock. The requested quantity exceeds the available inventory.';
                                                    }
                                                    return null;
                                                  },
                                                  onChanged: (v) {
                                                    final parsed = double.tryParse(v);
                                                    if (parsed != null && parsed >= 0) {
                                                      setState(() => _issueQty = parsed);
                                                    }
                                                    print('Qty (Nos) changed [Single-Product]: $v');
                                                  },
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                flex: 3,
                                                child: SizedBox(
                                                  height: 48,
                                                  child: TextFormField(
                                                    key: const ValueKey('single_cut'),
                                                    initialValue: _cutLength.toStringAsFixed(_cutLength == _cutLength.roundToDouble() ? 0 : 2),
                                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                                    style: TextStyle(fontSize: 13, color: priText),
                                                    decoration: InputDecoration(
                                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                                      labelText: 'Cut Length',
                                                      labelStyle: TextStyle(fontSize: 10, color: secText, fontWeight: FontWeight.bold),
                                                      filled: true,
                                                      fillColor: priBg,
                                                      enabledBorder: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(8),
                                                        borderSide: const BorderSide(color: borderColor),
                                                      ),
                                                      focusedBorder: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(8),
                                                        borderSide: BorderSide(color: pri),
                                                      ),
                                                    ),
                                                    onChanged: (v) {
                                                      final parsed = double.tryParse(v);
                                                      if (parsed != null && parsed >= 0) {
                                                        setState(() => _cutLength = parsed);
                                                      }
                                                    },
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                flex: 2,
                                                child: SizedBox(
                                                  height: 48,
                                                  child: DropdownButtonFormField<String>(
                                                    value: _issueUnit,
                                                    icon: Icon(Icons.keyboard_arrow_down_rounded, color: secText, size: 20),
                                                    dropdownColor: Colors.white,
                                                    style: TextStyle(fontSize: 12, color: priText),
                                                    items: (() {
                                                       final available = (_allUnits.isEmpty
                                                           ? ['mm', 'm', 'ft', 'in', 'KGS', 'Kg', 'PCS', 'Pcs']
                                                           : _allUnits.map((u) => u.name).toList());
                                                       final set = <String>{...available};
                                                       if (_issueUnit.isNotEmpty) set.add(_issueUnit);
                                                       return set.map((u) => DropdownMenuItem<String>(value: u, child: Text(u))).toList();
                                                     })(),
                                                    decoration: InputDecoration(
                                                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                                      labelText: 'Unit',
                                                      labelStyle: TextStyle(fontSize: 9, color: secText, fontWeight: FontWeight.bold),
                                                      filled: true,
                                                      fillColor: priBg,
                                                      enabledBorder: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(8),
                                                        borderSide: const BorderSide(color: borderColor),
                                                      ),
                                                      focusedBorder: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(8),
                                                        borderSide: BorderSide(color: pri),
                                                      ),
                                                    ),
                                                    onChanged: (val) {
                                                      if (val != null) {
                                                        setState(() => _issueUnit = val);
                                                      }
                                                    },
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          // ── Available stock hint (shown below the input row) ─────
                                          if (_selectedMaterialId != null) Builder(
                                            builder: (context) {
                                              final mat = _allMaterials.firstWhere(
                                                (m) => m.id == _selectedMaterialId,
                                                orElse: () => const RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
                                              );
                                              if (mat.id.isEmpty) return const SizedBox.shrink();
                                              final physStr = mat.unit.toLowerCase() == 'mt'
                                                  ? '${mat.availableQty.toStringAsFixed(3)} MT'
                                                  : '${mat.availableQty.toStringAsFixed(2)} Kg';
                                              return Padding(
                                                padding: const EdgeInsets.only(top: 4, left: 2),
                                                child: Row(
                                                  children: [
                                                    Icon(Icons.info_outline_rounded, size: 11, color: secText),
                                                    const SizedBox(width: 4),
                                                    TextWidget(
                                                      text: 'Available: ${mat.pieces} Nos  ($physStr)',
                                                      fontsize: 10,
                                                      color: secText,
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                          Builder(
                                            builder: (context) {
                                              if (_issueQtyCtrl.text.trim().isEmpty) {
                                                return const SizedBox.shrink();
                                              }
                                              final totalLengthVal = _issueQty * _cutLength;
                                              
                                              // Convert to meters and feet
                                              double lenInMeters = 0.0;
                                              final lowerUnit = _issueUnit.trim().toLowerCase();
                                              if (lowerUnit == 'm' || lowerUnit == 'meter') {
                                                lenInMeters = totalLengthVal;
                                              } else if (lowerUnit == 'mm') {
                                                lenInMeters = totalLengthVal / 1000.0;
                                              } else if (lowerUnit == 'ft' || lowerUnit == 'feet') {
                                                lenInMeters = totalLengthVal / 3.28084;
                                              } else if (lowerUnit == 'in' || lowerUnit == 'inch') {
                                                lenInMeters = (totalLengthVal / 12.0) / 3.28084;
                                              } else {
                                                lenInMeters = totalLengthVal;
                                              }
                                              final lenInFeet = lenInMeters * 3.28084;
                                              
                                              final totalLenStr = totalLengthVal.toStringAsFixed(2);
                                              final mStr = lenInMeters.toStringAsFixed(2);
                                              final ftStr = lenInFeet.toStringAsFixed(2);
                                              
                                              double displayVal = convertedVal;
                                              String displayUnitLabel = baseUnit;
                                              final lowerActiveDefault = _activeDefaultUnit.trim().toLowerCase();
                                              final lowerBase = baseUnit.trim().toLowerCase();
                                              if ((lowerActiveDefault == 'mt' || lowerActiveDefault.contains('metric ton')) && (lowerBase == 'kg' || lowerBase == 'kgs')) {
                                                displayVal = convertedVal / 1000.0;
                                                displayUnitLabel = 'MT';
                                              } else if ((lowerActiveDefault == 'kg' || lowerActiveDefault == 'kgs') && (lowerBase == 'mt' || lowerBase.contains('metric ton'))) {
                                                displayVal = convertedVal * 1000.0;
                                                displayUnitLabel = 'Kgs';
                                              }
                                              
                                              final valStr = displayUnitLabel == 'MT' ? displayVal.toStringAsFixed(4) : displayVal.toStringAsFixed(2);
                                              return Padding(
                                                padding: const EdgeInsets.only(top: 4),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    TextWidget(
                                                      text: 'Total Length: $totalLenStr $_issueUnit (~ $mStr m / $ftStr ft)',
                                                      fontsize: 11,
                                                      fontWeight: bold,
                                                      color: pri,
                                                    ),
                                                    const SizedBox(height: 2),
                                                    TextWidget(
                                                      text: 'Weight to Deduct: $valStr $displayUnitLabel',
                                                      fontsize: 10,
                                                      fontWeight: bold,
                                                      color: secText,
                                                    ),
                                                  ],
                                                ),
                                              );
                                            }
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }
                          ),
                          // ── Real-Time Dynamic Calculation Summary ──
                          Builder(builder: (context) {
                            final parsedQty = double.tryParse(_issueQtyCtrl.text.trim()) ?? 0.0;
                            if (parsedQty <= 0) return const SizedBox.shrink();
                            final baseName = _getBaseItemName(_selectedOrder?.productName ?? '');
                            final itemReq = _itemRequirementMap[baseName.toLowerCase()];
                            final runsPerPc = itemReq?.runsPerPiece ?? 1;
                            final totalRuns = (parsedQty * runsPerPc).toInt();
                            return Container(
                              margin: const EdgeInsets.only(top: 10),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: pri.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: pri.withOpacity(0.2)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TextWidget(text: 'Total Production Runs', fontsize: 9, fontWeight: medium, color: secText),
                                      const SizedBox(height: 2),
                                      TextWidget(
                                        text: '$totalRuns Runs (${parsedQty.toInt()} pcs × $runsPerPc)',
                                        fontsize: 11,
                                        fontWeight: bold,
                                        color: pri,
                                      ),
                                    ],
                                  ),
                                  Container(height: 24, width: 1, color: borderColor),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TextWidget(text: 'Total Material Required', fontsize: 9, fontWeight: medium, color: secText),
                                      const SizedBox(height: 2),
                                      TextWidget(
                                        text: _cutLength > 0
                                            ? '${(parsedQty * _cutLength).toStringAsFixed(1)} $_issueUnit'
                                            : '${parsedQty.toStringAsFixed(0)} Nos',
                                        fontsize: 11,
                                        fontWeight: bold,
                                        color: priText,
                                      ),
                                    ],
                                  ),
                                  Container(height: 24, width: 1, color: borderColor),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TextWidget(text: 'Stock Sufficiency', fontsize: 9, fontWeight: medium, color: secText),
                                      const SizedBox(height: 2),
                                      TextWidget(
                                        text: _materialsAvailable ? 'Sufficient Stock ✓' : 'Shortage ⚠',
                                        fontsize: 11,
                                        fontWeight: bold,
                                        color: _materialsAvailable ? success : error,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }),
                          const SizedBox(height: 24),

                          if (_materialsAvailable) ...[
                            TextWidget(text: 'Resource Allocation', fontsize: bodySmall, fontWeight: bold, color: secText),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildField(
                                    label: 'Assign Machine',
                                    tooltip: "Select the target machine/CNC station for this operation",
                                    child: _dropdown<String>(
                                      value: _machineCtrl.text.isNotEmpty ? _machineCtrl.text : null,
                                      hint: TextWidget(
                                        text: 'Select Machine',
                                        fontsize: 12,
                                        color: secText.withOpacity(0.7),
                                      ),
                                      items: [
                                        ..._availableMachines.map((m) => DropdownMenuItem(value: m.name, child: Text(m.status == 'Available' ? m.name : '${m.name} (${m.status})', style: TextStyle(color: priText)))),
                                        if (_machineCtrl.text.isNotEmpty && !_availableMachines.any((m) => m.name == _machineCtrl.text))
                                          DropdownMenuItem(value: _machineCtrl.text, child: Text(_machineCtrl.text)),
                                      ],
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() => _machineCtrl.text = v);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildField(
                                    label: 'Assign Operator',
                                    tooltip: "Assign the primary machinist or employee to run this batch",
                                    child: _dropdown(
                                      value: _assignedOperator,
                                      hint: TextWidget(
                                        text: 'Select Operator',
                                        fontsize: 12,
                                        color: secText.withOpacity(0.7),
                                      ),
                                      items: _operators
                                          .map((op) => DropdownMenuItem(value: op.employeeId, child: Text(op.name)))
                                          .toList(),
                                      onChanged: (v) => setState(() => _assignedOperator = v),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildField(
                                    label: 'Target Start Date',
                                    tooltip: "Proposed date to start manufacturing on the shop floor",
                                    child: InputTextField(
                                      controller: _startCtrl,
                                      enabled: true,
                                      isValidatorEnable: true,
                                      hintText: 'DD/MM/YYYY',
                                      validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildField(
                                    label: 'Target Completion Date',
                                    tooltip: "Estimated date to complete production and quality checks",
                                    child: InputTextField(
                                      controller: _endCtrl,
                                      enabled: true,
                                      isValidatorEnable: true,
                                      hintText: 'DD/MM/YYYY',
                                      validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildField(
                                    label: 'Company Name',
                                    child: InputTextField(
                                      controller: _companyNameCtrl,
                                      enabled: true,
                                      hintText: 'e.g. Techno Hands',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildField(
                                    label: 'Proprietor Name',
                                    child: InputTextField(
                                      controller: _proprietorCtrl,
                                      enabled: true,
                                      hintText: 'e.g. Navdeep Singh Sethi',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildField(
                                    label: 'Raw Material Slip Approved By',
                                    child: InputTextField(
                                      controller: _rmApprovedByCtrl,
                                      enabled: true,
                                      hintText: 'e.g. Store Manager',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildField(
                                    label: 'Tool Kit Slip Approved By',
                                    child: InputTextField(
                                      controller: _toolKitApprovedByCtrl,
                                      enabled: true,
                                      hintText: 'e.g. Tool Room Incharge',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton.icon(
                                onPressed: _submitting ? null : _triggerReleaseFlow,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: pri,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                icon: const Icon(Icons.assignment_turned_in_rounded, size: 20),
                                label: TextWidget(
                                  text: 'Generate Slip & Release to Shop Floor',
                                  fontsize: bodyMedium,
                                  fontWeight: bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ] else ...[
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: error.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: error.withOpacity(0.3)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.warning_amber_rounded, color: error, size: 22),
                                      const SizedBox(width: 8),
                                      TextWidget(text: 'Shortage Detected', fontsize: bodyMedium, fontWeight: bold, color: error),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  TextWidget(
                                    text: 'Resource allocation is locked because raw material or tools required for "${_selectedOrder!.productName}" are out of stock. Please resolve inventory shortages.',
                                    fontsize: bodySmall,
                                    fontWeight: normal,
                                    color: priText,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                if (!_materialsAvailable)
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => Navigator.pushNamed(context, '/inventory/raw-check'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: error,
                                        side: BorderSide(color: error),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                      ),
                                      child: TextWidget(text: 'Procure Material', fontsize: bodySmall, fontWeight: bold, color: error),
                                    ),
                                  ),
                                if (!_toolkitAvailable) ...[
                                  if (!_materialsAvailable) const SizedBox(width: 12),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => Navigator.pushNamed(context, '/inventory/toolkit-list'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: error,
                                        side: BorderSide(color: error),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                      ),
                                      child: TextWidget(text: 'Manage Tool Kit', fontsize: bodySmall, fontWeight: bold, color: error),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leftSide,
          if (_selectedOrder != null) ...[
            const SizedBox(height: 20),
            rightSide,
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: leftSide),
        const SizedBox(width: 24),
        Expanded(flex: 3, child: rightSide),
      ],
    );
  }

  // Widget _buildWipTab() {
  //   return Column(
  //     crossAxisAlignment: CrossAxisAlignment.start,
  //     children: [
  //       TextWidget(text: 'Work in Progress (WIP) - Active Runs', fontsize: titleMedium, fontWeight: bold, color: priText),
  //       const SizedBox(height: 16),
  //
  //       if (_wipOrders.isEmpty)
  //         Container(
  //           padding: const EdgeInsets.all(32),
  //           width: double.infinity,
  //           decoration: BoxDecoration(
  //             color: priBg,
  //             borderRadius: BorderRadius.circular(12),
  //             border: Border.all(color: borderColor),
  //           ),
  //           child: Center(
  //             child: TextWidget(text: 'No active production runs currently.', fontsize: bodyMedium, color: secText),
  //           ),
  //         )
  //       else
  //         GridView.builder(
  //           shrinkWrap: true,
  //           physics: const NeverScrollableScrollPhysics(),
  //           itemCount: _wipOrders.length,
  //           gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
  //             crossAxisCount: 3,
  //             crossAxisSpacing: 16,
  //             mainAxisSpacing: 16,
  //             mainAxisExtent: 310,
  //           ),
  //           itemBuilder: (context, idx) {
  //             final o = _wipOrders[idx];
  //             final isMulti = o.items.isNotEmpty;
  //             final activeItems = o.items.where((i) => i.productionStatus == 'wip').toList();
  //
  //             return Container(
  //               padding: const EdgeInsets.all(16),
  //               decoration: BoxDecoration(
  //                 color: priBg,
  //                 borderRadius: BorderRadius.circular(12),
  //                 border: Border.all(color: borderColor),
  //                 boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 6)],
  //               ),
  //               child: Column(
  //                 crossAxisAlignment: CrossAxisAlignment.start,
  //                 children: [
  //                   Row(
  //                     mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //                     children: [
  //                       TextWidget(text: o.orderId, fontsize: bodyMedium, fontWeight: bold, color: pri),
  //                       Container(
  //                         padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  //                         decoration: BoxDecoration(
  //                           color: success.withOpacity(0.1),
  //                           borderRadius: BorderRadius.circular(6),
  //                         ),
  //                         child: TextWidget(text: 'IN PRODUCTION', fontsize: 8, fontWeight: bold, color: success),
  //                       ),
  //                     ],
  //                   ),
  //                   const SizedBox(height: 8),
  //                   if (!isMulti) ...[
  //                     TextWidget(text: o.productName, fontsize: bodyMedium, fontWeight: bold, color: priText),
  //                     TextWidget(text: 'Qty: ${o.quantity} | Client: ${o.customerName}', fontsize: bodySmall, color: secText),
  //                     const SizedBox(height: 12),
  //                     const Divider(height: 1),
  //                     const SizedBox(height: 8),
  //                     TextWidget(text: 'Machine: ${o.assignedMachine ?? "N/A"}', fontsize: bodySmall, fontWeight: medium, color: priText),
  //                     TextWidget(text: 'Operator: ${o.assignedOperator ?? "N/A"}', fontsize: bodySmall, fontWeight: medium, color: priText),
  //                     const Spacer(),
  //                     Row(
  //                       children: [
  //                         Expanded(
  //                           child: SizedBox(
  //                             height: 38,
  //                             child: OutlinedButton.icon(
  //                               onPressed: () => _viewActiveSlip(o),
  //                               style: OutlinedButton.styleFrom(
  //                                 side: BorderSide(color: pri),
  //                                 shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  //                                 padding: EdgeInsets.zero,
  //                               ),
  //                               icon: Icon(Icons.receipt_long_rounded, size: 14, color: pri),
  //                               label: TextWidget(text: 'View Slip', fontsize: 10, fontWeight: bold, color: pri),
  //                             ),
  //                           ),
  //                         ),
  //                         const SizedBox(width: 8),
  //                         Expanded(
  //                           child: SizedBox(
  //                             height: 38,
  //                             child: ElevatedButton.icon(
  //                               onPressed: () => _markAsDone(o),
  //                               style: ElevatedButton.styleFrom(
  //                                 backgroundColor: success,
  //                                 shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  //                                 padding: EdgeInsets.zero,
  //                               ),
  //                               icon: const Icon(Icons.check_circle_outline_rounded, size: 14, color: Colors.white),
  //                               label: TextWidget(text: 'Mark Done', fontsize: 10, fontWeight: bold, color: Colors.white),
  //                             ),
  //                           ),
  //                         ),
  //                       ],
  //                     ),
  //                   ] else ...[
  //                     TextWidget(text: 'Client: ${o.customerName}', fontsize: bodySmall, fontWeight: semiBold, color: secText),
  //                     const SizedBox(height: 6),
  //                     const Divider(height: 1),
  //                     const SizedBox(height: 6),
  //                     TextWidget(text: 'Active Product Runs:', fontsize: 10, fontWeight: bold, color: secText),
  //                     const SizedBox(height: 4),
  //                     Expanded(
  //                       child: ListView.separated(
  //                         shrinkWrap: true,
  //                         itemCount: activeItems.length,
  //                         separatorBuilder: (_, __) => const SizedBox(height: 10),
  //                         itemBuilder: (context, iIdx) {
  //                           final item = activeItems[iIdx];
  //                           return Container(
  //                             padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
  //                             decoration: BoxDecoration(
  //                               color: borderColor.withOpacity(0.15),
  //                               borderRadius: BorderRadius.circular(10),
  //                               border: Border.all(color: borderColor.withOpacity(0.5)),
  //                             ),
  //                             child: Row(
  //                               children: [
  //                                 Expanded(
  //                                   child: Column(
  //                                     crossAxisAlignment: CrossAxisAlignment.start,
  //                                     children: [
  //                                       TextWidget(
  //                                         text: item.name,
  //                                         fontsize: bodySmall,
  //                                         fontWeight: bold,
  //                                         color: priText,
  //                                       ),
  //                                       const SizedBox(height: 3),
  //                                       TextWidget(
  //                                         text: 'Qty: ${item.quantity}  •  ${item.assignedMachine ?? "N/A"}',
  //                                         fontsize: 10,
  //                                         color: secText,
  //                                       ),
  //                                       TextWidget(
  //                                         text: 'Operator: ${item.assignedOperator ?? "N/A"}',
  //                                         fontsize: 10,
  //                                         color: secText,
  //                                       ),
  //                                     ],
  //                                   ),
  //                                 ),
  //                                 const SizedBox(width: 8),
  //                                 Column(
  //                                   crossAxisAlignment: CrossAxisAlignment.end,
  //                                   children: [
  //                                     Row(
  //                                       mainAxisSize: MainAxisSize.min,
  //                                       children: [
  //                                         SizedBox(
  //                                           height: 26,
  //                                           child: OutlinedButton.icon(
  //                                             onPressed: () => _viewActiveSlip(o, productNameOverride: item.name, quantityOverride: item.quantity),
  //                                             style: OutlinedButton.styleFrom(
  //                                               side: BorderSide(color: pri),
  //                                               shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  //                                               padding: const EdgeInsets.symmetric(horizontal: 10),
  //                                             ),
  //                                             icon: Icon(Icons.receipt_long_rounded, size: 10, color: pri),
  //                                             label: TextWidget(text: 'Slip', fontsize: 9, fontWeight: bold, color: pri),
  //                                           ),
  //                                         ),
  //                                         const SizedBox(width: 6),
  //                                         SizedBox(
  //                                           height: 26,
  //                                           child: OutlinedButton.icon(
  //                                             onPressed: () => _viewActiveReport(o, item),
  //                                             style: OutlinedButton.styleFrom(
  //                                               side: BorderSide(color: secText),
  //                                               shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  //                                               padding: const EdgeInsets.symmetric(horizontal: 10),
  //                                             ),
  //                                             icon: Icon(Icons.description_rounded, size: 10, color: secText),
  //                                             label: TextWidget(text: 'Report', fontsize: 9, fontWeight: bold, color: secText),
  //                                           ),
  //                                         ),
  //                                       ],
  //                                     ),
  //                                     const SizedBox(height: 6),
  //                                     SizedBox(
  //                                       height: 26,
  //                                       child: ElevatedButton.icon(
  //                                         onPressed: () => _markAsDone(o, item: item),
  //                                         style: ElevatedButton.styleFrom(
  //                                           backgroundColor: success,
  //                                           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  //                                           padding: const EdgeInsets.symmetric(horizontal: 10),
  //                                         ),
  //                                         icon: const Icon(Icons.check_circle_rounded, size: 10, color: Colors.white),
  //                                         label: TextWidget(text: 'Done', fontsize: 9, fontWeight: bold, color: Colors.white),
  //                                       ),
  //                                     ),
  //                                   ],
  //                                 ),
  //                               ],
  //                             ),
  //                           );
  //                         },
  //                       ),
  //                     ),
  //                   ],
  //                 ],
  //               ),
  //             );
  //           },
  //         ),
  //     ],
  //   );
  // }

  //ui chnage
  Widget _buildWipTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(
          text: 'Production Ready - Active Runs',
          fontsize: titleMedium,
          fontWeight: bold,
          color: priText,
        ),
        const SizedBox(height: 16),

        Builder(
          builder: (context) {
            final filteredWip = _searchQuery.isEmpty 
              ? _wipOrders 
              : _wipOrders.where((o) => 
                  o.orderId.toLowerCase().contains(_searchQuery) ||
                  o.customerName.toLowerCase().contains(_searchQuery) ||
                  o.productName.toLowerCase().contains(_searchQuery) ||
                  o.items.any((i) => i.name.toLowerCase().contains(_searchQuery))
                ).toList();

            if (filteredWip.isEmpty) {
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
                    text: _searchQuery.isNotEmpty ? 'No WIP orders match your search.' : 'No active production runs currently.',
                    fontsize: bodyMedium,
                    color: secText,
                  ),
                ),
              );
            }

            final List<Widget> wipCards = [];
            for (final o in filteredWip) {
              final isMulti = o.items.isNotEmpty;
              final activeItems = o.items.where((i) => i.productionStatus == 'wip').toList();

              if (isMulti && activeItems.isNotEmpty) {
                for (final item in activeItems) {
                  final totalProductQty = o.items.where((i) => i.name == item.name).fold<int>(0, (s, i) => s + i.quantity);
                  final itemMachine = (item.assignedMachine != null && item.assignedMachine!.isNotEmpty)
                      ? item.assignedMachine!
                      : (o.assignedMachine ?? 'N/A');

                  // Sourced completion details & operator
                  DateTime? completionTime;
                  String? completedByOperator;
                  for (final s in item.setups) {
                    if (s.isCompleted) {
                      if (s.endTime != null) {
                        if (completionTime == null || s.endTime!.isAfter(completionTime)) {
                          completionTime = s.endTime;
                        }
                      } else if (s.startTime != null && completionTime == null) {
                        completionTime = s.startTime;
                      }
                      if (s.operatorName != null && s.operatorName!.isNotEmpty) {
                        completedByOperator = s.operatorName;
                      }
                    }
                  }

                  final itemOperator = (completedByOperator != null && completedByOperator.isNotEmpty && _isValidOperator(completedByOperator))
                      ? completedByOperator
                      : (_isValidOperator(item.assignedOperator)
                          ? item.assignedOperator!
                          : (_isValidOperator(o.assignedOperator) ? o.assignedOperator! : 'Unassigned'));

                  wipCards.add(
                    Container(
                      width: 360,
                      decoration: BoxDecoration(
                        color: priBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                        boxShadow: const [
                          BoxShadow(
                            color: shadowColor,
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Header Bar: Order ID + Status Badge ───────────
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: pri.withOpacity(0.04),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                              border: Border(bottom: BorderSide(color: borderColor.withOpacity(0.5))),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.inventory_2_outlined, size: 16, color: pri),
                                    const SizedBox(width: 6),
                                    TextWidget(
                                      text: '${o.orderId} - ${o.productName}',
                                      fontsize: bodySmall,
                                      fontWeight: bold,
                                      color: priText,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // ── Body ──────────────────────────────────────────
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          TextWidget(
                                            text: 'CLIENT: ${o.customerName.toUpperCase()}',
                                            fontsize: 11,
                                            fontWeight: bold,
                                            color: secText,
                                          ),
                                          const SizedBox(height: 4),
                                          TextWidget(
                                            text: item.name,
                                            fontsize: 16,
                                            fontWeight: bold,
                                            color: priText,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: pri.withOpacity(0.08),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Builder(
                                        builder: (context) {
                                          int setupSpareMax = item.spareProducedQty;
                                          for (final s in item.setups) {
                                            if (s.actualSpareProducedQty > setupSpareMax) setupSpareMax = s.actualSpareProducedQty;
                                            if (s.extraRequestedQty > setupSpareMax && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
                                              setupSpareMax = s.extraRequestedQty;
                                            }
                                          }
                                          final setupSpare = setupSpareMax;
                                          final totalSpare = setupSpare > 0 ? setupSpare : (item.spareProducedQty > 0 ? item.spareProducedQty : item.spareQuantity);
                                          final baseText = item.quantity < totalProductQty
                                              ? 'Qty: ${item.quantity}/$totalProductQty'
                                              : 'Qty: ${item.quantity}';
                                          return TextWidget(
                                            text: totalSpare > 0 ? '$baseText (+$totalSpare Spare)' : baseText,
                                            fontsize: 12.5,
                                            fontWeight: bold,
                                            color: pri,
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                if (item.productName != null && item.productName!.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  TextWidget(
                                    text: 'Product: ${item.productName}',
                                    fontsize: 12,
                                    fontWeight: bold,
                                    color: pri,
                                  ),
                                ],
                                const SizedBox(height: 10),

                                // Machine & Operator Chips
                                Row(
                                  children: [
                                    Icon(Icons.precision_manufacturing_outlined, size: 16, color: secText),
                                    const SizedBox(width: 5),
                                    TextWidget(
                                      text: itemMachine,
                                      fontsize: 13,
                                      fontWeight: semiBold,
                                      color: priText,
                                    ),
                                    const SizedBox(width: 16),
                                    Icon(Icons.person_outline, size: 16, color: secText),
                                    const SizedBox(width: 5),
                                    TextWidget(
                                      text: itemOperator,
                                      fontsize: 13,
                                      fontWeight: semiBold,
                                      color: priText,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                // Setups, Material & Completed Date Chips
                                Builder(
                                  builder: (context) {
                                    final setups = item.setups;
                                    final completedSetups = setups.where((s) => s.isCompleted).length;
                                    final totalSetups = setups.length;
                                    final mat = item.materialRequired;

                                    String completedDateStr = '';
                                    if (completionTime != null) {
                                      final dt = completionTime!;
                                      final day = dt.day.toString().padLeft(2, '0');
                                      final monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                                      final monthStr = monthNames[dt.month - 1];
                                      final hourVal = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
                                      final amPm = dt.hour >= 12 ? 'PM' : 'AM';
                                      final minStr = dt.minute.toString().padLeft(2, '0');
                                      completedDateStr = '$day $monthStr, $hourVal:$minStr $amPm';
                                    }

                                    return Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        Builder(
                                          builder: (context) {
                                            int setupSpareMax = item.spareProducedQty;
                                            for (final s in item.setups) {
                                              if (s.actualSpareProducedQty > setupSpareMax) setupSpareMax = s.actualSpareProducedQty;
                                              if (s.extraRequestedQty > setupSpareMax && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
                                                setupSpareMax = s.extraRequestedQty;
                                              }
                                            }
                                            final setupSpare = setupSpareMax;
                                            final totalSpare = setupSpare > 0 ? setupSpare : (item.spareProducedQty > 0 ? item.spareProducedQty : item.spareQuantity);
                                            if (totalSpare <= 0) return const SizedBox.shrink();
                                            return Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: Colors.amber.shade50,
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: Colors.amber.shade300),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.add_shopping_cart_rounded, size: 12, color: Colors.amber.shade900),
                                                  const SizedBox(width: 4),
                                                  TextWidget(
                                                    text: '+$totalSpare Spare Pcs',
                                                    fontsize: 11,
                                                    fontWeight: bold,
                                                    color: Colors.amber.shade900,
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                        ),
                                        if (totalSetups > 0)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: completedSetups == totalSetups
                                                  ? success.withOpacity(0.12)
                                                  : const Color(0xFF0A2F59).withOpacity(0.08),
                                              borderRadius: BorderRadius.circular(4),
                                              border: Border.all(
                                                color: completedSetups == totalSetups
                                                    ? success.withOpacity(0.3)
                                                    : const Color(0xFF0A2F59).withOpacity(0.2),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.tune_rounded, size: 12, color: completedSetups == totalSetups ? success : const Color(0xFF0A2F59)),
                                                const SizedBox(width: 4),
                                                TextWidget(
                                                  text: 'Setups: $completedSetups/$totalSetups',
                                                  fontsize: 11,
                                                  fontWeight: bold,
                                                  color: completedSetups == totalSetups ? success : const Color(0xFF0A2F59),
                                                ),
                                              ],
                                            ),
                                          ),
                                        if (mat.isNotEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.shade100,
                                              borderRadius: BorderRadius.circular(4),
                                              border: Border.all(color: Colors.grey.shade300),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.category_outlined, size: 12, color: secText),
                                                const SizedBox(width: 4),
                                                TextWidget(
                                                  text: mat,
                                                  fontsize: 11,
                                                  color: secText,
                                                ),
                                              ],
                                            ),
                                          ),
                                        if (completedDateStr.isNotEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: success.withOpacity(0.08),
                                              borderRadius: BorderRadius.circular(4),
                                              border: Border.all(color: success.withOpacity(0.25)),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.event_available_rounded, size: 12, color: success),
                                                const SizedBox(width: 4),
                                                TextWidget(
                                                  text: 'Completed: $completedDateStr',
                                                  fontsize: 11,
                                                  fontWeight: bold,
                                                  color: success,
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 12),

                                // Action Button: Full-width Done button
                                SizedBox(
                                  width: double.infinity,
                                  height: 38,
                                  child: ElevatedButton.icon(
                                    onPressed: () => _markAsDone(o, item: item),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: success,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      padding: EdgeInsets.zero,
                                    ),
                                    icon: const Icon(Icons.check_circle_rounded, size: 16, color: Colors.white),
                                    label: const TextWidget(text: 'Done', fontsize: 13, fontWeight: bold, color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
              } else {
                // Single order item card
                final firstItem = o.items.isNotEmpty ? o.items.first : null;
                wipCards.add(
                  Container(
                    width: 360,
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                      boxShadow: const [
                        BoxShadow(
                          color: shadowColor,
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Header Bar ──────────────────────────────────────────────
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            color: pri.withOpacity(0.04),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                            border: Border(bottom: BorderSide(color: borderColor.withOpacity(0.5))),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.inventory_2_outlined, size: 18, color: pri),
                                  const SizedBox(width: 8),
                                  TextWidget(
                                    text: '${o.orderId} - ${o.productName}',
                                    fontsize: 14,
                                    fontWeight: bold,
                                    color: priText,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(
                                text: 'CLIENT: ${o.customerName.toUpperCase()}',
                                fontsize: 9,
                                fontWeight: bold,
                                color: secText,
                              ),
                              const SizedBox(height: 6),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (firstItem != null) ...[
                                    _buildComponentThumbnail(firstItem, size: 36),
                                    const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        TextWidget(
                                          text: o.productName,
                                          fontsize: bodySmall,
                                          fontWeight: bold,
                                          color: priText,
                                        ),
                                        if (firstItem != null && firstItem.productName != null && firstItem.productName!.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          TextWidget(
                                            text: 'Product: ${firstItem.productName}',
                                            fontsize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: pri,
                                          ),
                                        ],
                                        const SizedBox(height: 2),
                                        TextWidget(
                                          text: 'Qty: ${o.quantity}',
                                          fontsize: bodySmall,
                                          color: secText,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  _buildInfoChip(Icons.precision_manufacturing_outlined, o.assignedMachine ?? 'N/A'),
                                  const SizedBox(width: 10),
                                  _buildInfoChip(Icons.person_outline, o.assignedOperator ?? 'N/A'),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                height: 32,
                                child: ElevatedButton.icon(
                                  onPressed: () => _markAsDone(o),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: success,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                    padding: EdgeInsets.zero,
                                  ),
                                  icon: const Icon(Icons.check_circle_outline_rounded, size: 14, color: Colors.white),
                                  label: const TextWidget(text: 'Done', fontsize: 10, fontWeight: bold, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
            }

            return Align(
              alignment: Alignment.topLeft,
              child: Wrap(
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.start,
                spacing: 16,
                runSpacing: 16,
                children: wipCards,
              ),
            );
          },
        ),
      ],
    );
  }

  // ── REUSABLE PRODUCT SETUPS SECTION FOR PLANNING CONFIGURATION ──
  Widget _buildProductSetupsSection({
    required List<ItemSetupRequirement> setups,
    VoidCallback? onAddSetup,
    void Function(int index)? onRemoveSetup,
    required void Function(int index, String newName) onUpdateSetupName,
  }) {
    return Container(
      width: double.infinity,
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
          // Header Row with Title & Count Badge
          Row(
            children: [
              Icon(Icons.tune_rounded, size: 15, color: pri),
              const SizedBox(width: 6),
              TextWidget(
                text: 'Product Setups / Operations',
                fontsize: bodySmall,
                fontWeight: bold,
                color: priText,
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: pri.withOpacity(0.2)),
                ),
                child: TextWidget(
                  text: '${setups.length} ${setups.length == 1 ? 'Setup' : 'Setups'}',
                  fontsize: 10,
                  fontWeight: bold,
                  color: pri,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (setups.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: secBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: Center(
                child: TextWidget(
                  text: 'No product setups defined in Item Master for this product.',
                  fontsize: 11,
                  color: hintColor,
                ),
              ),
            )
          else
            // Professional Full-Width DataTable
            LayoutBuilder(
              builder: (context, constraints) {
                return Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderColor),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minWidth: constraints.maxWidth),
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(secBg),
                          headingRowHeight: 38,
                          dataRowMinHeight: 42,
                          dataRowMaxHeight: 48,
                          columnSpacing: 28,
                          horizontalMargin: 16,
                          dividerThickness: 0.8,
                          columns: [
                            DataColumn(
                              label: TextWidget(text: '# Setup', fontsize: 11, fontWeight: bold, color: secText),
                            ),
                            DataColumn(
                              label: TextWidget(text: 'Setup / Operation Stage Name', fontsize: 11, fontWeight: bold, color: secText),
                            ),
                          ],
                          rows: List.generate(setups.length, (idx) {
                            final s = setups[idx];
                            final isEven = idx % 2 == 0;
                            return DataRow(
                              color: WidgetStateProperty.all(isEven ? Colors.white : secBg.withOpacity(0.35)),
                              cells: [
                                // Col 0: Setup # Badge
                                DataCell(
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: pri.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: pri.withOpacity(0.25)),
                                    ),
                                    child: TextWidget(
                                      text: 'Setup ${s.setupNumber}',
                                      fontsize: 10.5,
                                      fontWeight: bold,
                                      color: pri,
                                    ),
                                  ),
                                ),
                                // Col 1: Setup Name (Clean Static Text)
                                DataCell(
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                                    child: TextWidget(
                                      text: s.setupName.isNotEmpty ? s.setupName : 'Setup ${s.setupNumber}',
                                      fontsize: 12,
                                      fontWeight: bold,
                                      color: priText,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  void _showEditSetupNameDialog(
    BuildContext context,
    ItemSetupRequirement setup,
    int index,
    void Function(int index, String newName) onUpdate,
  ) {
    final ctrl = TextEditingController(text: setup.setupName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Icon(Icons.tune_rounded, size: 18, color: pri),
            const SizedBox(width: 8),
            TextWidget(text: 'Edit Setup ${setup.setupNumber} Name', fontsize: 14, fontWeight: bold, color: priText),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextWidget(text: 'Operation Stage Name:', fontsize: 11, color: secText),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color: secBg,
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: TextField(
                controller: ctrl,
                autofocus: true,
                style: TextStyle(fontSize: 13, color: priText, fontWeight: semiBold),
                decoration: InputDecoration(
                  hintText: 'e.g. Rough Milling, Final Turning...',
                  hintStyle: TextStyle(fontSize: 12, color: hintColor),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: TextWidget(text: 'Cancel', fontsize: 12, color: secText),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: pri,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final val = ctrl.text.trim();
              if (val.isNotEmpty) {
                onUpdate(index, val);
              }
              Navigator.pop(ctx);
            },
            child: const TextWidget(text: 'Save', fontsize: 12, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ],
      ),
    );
  }


  // ─── TOOL BREAKAGE NOTIFICATION BELL ────────────────────────────────────
  Widget _buildToolBreakageNotificationBell() {
    // Count pending tool requests and raw material re-requests
    final seenIds = <String>{};
    int pendingCount = 0;
    for (final o in [..._allOrders, ..._wipOrders]) {
      if (seenIds.contains(o.orderId)) continue;
      seenIds.add(o.orderId);
      for (final item in o.items) {
        for (final tr in item.toolRequests) {
          if (tr.status == 'pending') pendingCount++;
        }
        bool itemHasExtraPending = false;
        for (final setup in item.setups) {
          if (setup.reRequestStatus == 'pending') pendingCount++;
          if (setup.extraRequestStatus == 'pending') itemHasExtraPending = true;
        }
        if (itemHasExtraPending) pendingCount++;
      }
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: pendingCount > 0
              ? '$pendingCount Alert${pendingCount > 1 ? 's' : ''} / Re-Request${pendingCount > 1 ? 's' : ''} Pending'
              : 'No Shop Floor Alerts',
          icon: Icon(
            pendingCount > 0
                ? Icons.notifications_active_rounded
                : Icons.notifications_none_rounded,
            color: pendingCount > 0 ? const Color(0xFFE11D48) : null,
            size: 26,
          ),
          onPressed: pendingCount > 0
              ? () => _showToolBreakageDialog()
              : null,
        ),
        if (pendingCount > 0)
          Positioned(
            top: 6,
            right: 6,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: Color(0xFFE11D48),
                  shape: BoxShape.circle,
                ),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                child: Text(
                  pendingCount > 99 ? '99+' : '$pendingCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ─── TOOL BREAKAGE & RAW MATERIAL RE-REQUEST DIALOG ───────────────────────
  void _showToolBreakageDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Dialog header
              StatefulBuilder(
                builder: (context, setDialogState) {
                  int pendingCount = 0;
                  final seenIds = <String>{};
                  for (final o in [..._allOrders, ..._wipOrders]) {
                    if (seenIds.contains(o.orderId)) continue;
                    seenIds.add(o.orderId);
                    for (final item in o.items) {
                      for (final tr in item.toolRequests) {
                        if (tr.status == 'pending') pendingCount++;
                      }
                      bool itemHasExtraPending = false;
                      for (final setup in item.setups) {
                        if (setup.reRequestStatus == 'pending') pendingCount++;
                        if (setup.extraRequestStatus == 'pending') itemHasExtraPending = true;
                      }
                      if (itemHasExtraPending) pendingCount++;
                    }
                  }

                  return Container(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFF1F2),
                      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFE4E6),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.warning_amber_rounded,
                              color: Color(0xFFE11D48), size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const TextWidget(
                                    text: 'SHOP FLOOR ALERTS & RM RE-REQUESTS',
                                    fontsize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF9F1239),
                                  ),
                                  if (pendingCount > 0) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE11D48),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: TextWidget(
                                        text: '$pendingCount ACTION REQUIRED',
                                        fontsize: 9.5,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              const TextWidget(
                                text:
                                    'Operator requested replacement tool(s) or raw material for waste on shop floor. Approve or issue replacements to resume production.',
                                fontsize: 11,
                                color: Color(0xFF881337),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF9F1239)),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  );
                },
              ),
              // Dialog body — reuse banner content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: StatefulBuilder(
                    builder: (context, setDialogState) =>
                        _buildGlobalPendingToolRequestsBannerContent(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _approveRawMaterialReRequestFromBell(OrderModel order, OrderItemModel item, ItemSetupRequirement setup) async {
    try {
      final approver = (ApiService.username != null && ApiService.username!.trim().isNotEmpty && ApiService.username != 'TechnoHands')
          ? ApiService.username!.trim()
          : 'Admin';

      final payload = {
        'itemName': item.name,
        'setupNumber': setup.setupNumber,
        'approvedBy': approver,
      };

      final response = await ApiService.post('/orders/${order.orderId}/approve-re-request', payload);

      if (mounted) {
        if (Navigator.canPop(context)) Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: TextWidget(
              text: response?['message']?.toString() ?? 'Raw material re-request approved & issued!',
              fontsize: 13,
              fontWeight: bold,
              color: Colors.white,
            ),
          ),
        );
      }
      await _loadPlanningData();
    } catch (e) {
      debugPrint('[Approve Re-Request Error] $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: TextWidget(
              text: 'Failed to approve re-request: $e',
              fontsize: 13,
              color: Colors.white,
            ),
          ),
        );
      }
    }
  }

  Future<void> _rejectRawMaterialReRequestFromBell(OrderModel order, OrderItemModel item, ItemSetupRequirement setup) async {
    try {
      final payload = {
        'itemName': item.name,
        'setupNumber': setup.setupNumber,
        'rejectedBy': ApiService.username ?? 'Admin',
      };

      await ApiService.post('/orders/${order.orderId}/reject-re-request', payload);

      if (mounted) {
        if (Navigator.canPop(context)) Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.orange,
            content: TextWidget(
              text: 'Re-request rejected.',
              fontsize: 13,
              color: Colors.white,
            ),
          ),
        );
      }
      await _loadPlanningData();
    } catch (e) {
      debugPrint('[Reject Re-Request Error] $e');
    }
  }

  Future<void> _approveExtraSpareMaterialRequestFromBell(OrderModel order, OrderItemModel item, ItemSetupRequirement setup) async {
    try {
      final approver = (ApiService.username != null && ApiService.username!.trim().isNotEmpty && ApiService.username != 'TechnoHands')
          ? ApiService.username!.trim()
          : 'Admin';

      final payload = {
        'itemName': item.name,
        'setupNumber': setup.setupNumber,
        'approvedBy': approver,
      };

      final response = await ApiService.post('/orders/${order.orderId}/approve-extra-spare-request', payload);

      if (mounted) {
        if (Navigator.canPop(context)) Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: TextWidget(
              text: response?['message']?.toString() ?? 'Extra raw material request approved & issued!',
              fontsize: 13,
              fontWeight: bold,
              color: Colors.white,
            ),
          ),
        );
      }
      await _loadPlanningData();
    } catch (e) {
      debugPrint('[Approve Extra Request Error] $e');
    }
  }

  Future<void> _rejectExtraSpareMaterialRequestFromBell(OrderModel order, OrderItemModel item, ItemSetupRequirement setup) async {
    try {
      final payload = {
        'itemName': item.name,
        'setupNumber': setup.setupNumber,
        'rejectedBy': ApiService.username ?? 'Admin',
      };

      await ApiService.post('/orders/${order.orderId}/reject-extra-spare-request', payload);

      if (mounted) {
        if (Navigator.canPop(context)) Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.orange,
            content: TextWidget(text: 'Extra material request rejected.', fontsize: 13, color: Colors.white),
          ),
        );
      }
      await _loadPlanningData();
    } catch (e) {
      debugPrint('[Reject Extra Request Error] $e');
    }
  }

  Widget _buildGlobalPendingToolRequestsBannerContent() {
    if (_isOperator) return const SizedBox.shrink();

    final List<Map<String, dynamic>> pendingTool = [];
    final List<Map<String, dynamic>> pendingRm = [];
    final seenIds = <String>{};

    for (final o in [..._allOrders, ..._wipOrders]) {
      if (seenIds.contains(o.orderId)) continue;
      seenIds.add(o.orderId);
      for (final item in o.items) {
        for (final tr in item.toolRequests) {
          if (tr.status == 'pending') {
            pendingTool.add({
              'order': o,
              'item': item,
              'request': tr,
            });
          }
        }
        bool itemHasExtraPending = false;
        ItemSetupRequirement? firstExtraSetup;
        for (final setup in item.setups) {
          if (setup.reRequestStatus == 'pending') {
            pendingRm.add({
              'order': o,
              'item': item,
              'setup': setup,
              'isExtra': false,
            });
          }
          if (setup.extraRequestStatus == 'pending') {
            itemHasExtraPending = true;
            firstExtraSetup ??= setup;
          }
        }
        if (itemHasExtraPending && firstExtraSetup != null) {
          pendingRm.add({
            'order': o,
            'item': item,
            'setup': firstExtraSetup,
            'isExtra': true,
          });
        }
      }
    }

    if (pendingTool.isEmpty && pendingRm.isEmpty) return const SizedBox.shrink();

    // Group pending tool requests by orderId + itemName + setupNumber
    final Map<String, Map<String, dynamic>> groupedTools = {};
    for (final p in pendingTool) {
      final o = p['order'] as OrderModel;
      final item = p['item'] as OrderItemModel;
      final tr = p['request'] as ToolBreakageRequest;
      final key = '${o.orderId}__${item.name}__${tr.setupNumber}';
      if (!groupedTools.containsKey(key)) {
        groupedTools[key] = {
          'order': o,
          'item': item,
          'setupNumber': tr.setupNumber,
          'machineName': tr.machineName ?? '',
          'operatorName': tr.operatorName ?? '',
          'requests': <ToolBreakageRequest>[tr],
        };
      } else {
        (groupedTools[key]!['requests'] as List<ToolBreakageRequest>).add(tr);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...groupedTools.entries.map((entry) {
            final groupKey = entry.key;
            final g = entry.value;
            final o = g['order'] as OrderModel;
            final item = g['item'] as OrderItemModel;
            final setupNum = g['setupNumber'] as int;
            final machineName = g['machineName'] as String;
            final operatorName = g['operatorName'] as String;
            final reqs = g['requests'] as List<ToolBreakageRequest>;
            final isMulti = reqs.length > 1;
            final isExpanded = _expandedAlertGroupKeys.contains(groupKey);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDA4AF), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF43F5E).withOpacity(0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Top Summary Header (Clickable to Expand / Collapse) ──
                  InkWell(
                    onTap: () {
                      setState(() {
                        if (isExpanded) {
                          _expandedAlertGroupKeys.remove(groupKey);
                        } else {
                          _expandedAlertGroupKeys.add(groupKey);
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFE4E6),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: TextWidget(
                                        text: o.orderId,
                                        fontsize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF9F1239),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    TextWidget(
                                      text: '${item.name}  •  Setup $setupNum',
                                      fontsize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: priText,
                                    ),
                                    if (machineName.isNotEmpty) ...[
                                      const SizedBox(width: 8),
                                      TextWidget(
                                        text: '($machineName)',
                                        fontsize: 11,
                                        color: secText,
                                      ),
                                    ],
                                    if (isMulti) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE11D48),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: TextWidget(
                                          text: '${reqs.length} Tools Requested',
                                          fontsize: 9.5,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 6),
                                if (isMulti)
                                  RichText(
                                    text: TextSpan(
                                      style: TextStyle(fontSize: 12, color: priText, fontFamily: 'Plus Jakarta Sans'),
                                      children: [
                                        const TextSpan(text: 'Multiple Breakage: ', style: TextStyle(fontWeight: FontWeight.bold)),
                                        TextSpan(
                                          text: '${reqs.length} tools requested replacement',
                                          style: const TextStyle(color: Color(0xFFE11D48), fontWeight: FontWeight.bold),
                                        ),
                                        if (operatorName.isNotEmpty)
                                          TextSpan(
                                            text: ' • Operator: $operatorName',
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                        TextSpan(text: ' • Reason: "${reqs.first.reason}"'),
                                      ],
                                    ),
                                  )
                                else
                                  RichText(
                                    text: TextSpan(
                                      style: TextStyle(fontSize: 12, color: priText, fontFamily: 'Plus Jakarta Sans'),
                                      children: [
                                        const TextSpan(text: 'Tool: ', style: TextStyle(fontWeight: FontWeight.bold)),
                                        TextSpan(
                                          text: '[${reqs.first.toolCode}] ${reqs.first.toolName} ',
                                          style: const TextStyle(color: Color(0xFFE11D48), fontWeight: FontWeight.bold),
                                        ),
                                        TextSpan(text: ' • Qty: ${reqs.first.quantity} • Reason: "${reqs.first.reason}"'),
                                        if (operatorName.isNotEmpty)
                                          TextSpan(
                                            text: ' • Operator: $operatorName',
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (isMulti)
                            ElevatedButton.icon(
                              onPressed: () => _showIssueAllToolsReplacementDialog(o, item, reqs),
                              icon: const Icon(Icons.handyman_rounded, size: 15, color: Colors.white),
                              label: TextWidget(
                                text: 'Issue All Tools (${reqs.length})',
                                fontsize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFE11D48),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                elevation: 0,
                              ),
                            )
                          else
                            ElevatedButton.icon(
                              onPressed: () => _showIssueToolReplacementDialog(o, item, reqs.first),
                              icon: const Icon(Icons.handyman_rounded, size: 15, color: Colors.white),
                              label: const TextWidget(
                                text: 'Issue Tool',
                                fontsize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFE11D48),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                elevation: 0,
                              ),
                            ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF1F2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Icon(
                              isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                              color: const Color(0xFFE11D48),
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── When Multi-Tool: Show clean compact inline table of tools ──
                  if (isMulti) ...[
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 12).copyWith(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8F8),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFECDD3)),
                      ),
                      child: Column(
                        children: reqs.asMap().entries.map((reqEntry) {
                          final idx = reqEntry.key;
                          final tr = reqEntry.value;
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              border: idx < reqs.length - 1
                                  ? const Border(bottom: BorderSide(color: Color(0xFFFECDD3), width: 0.8))
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFE4E6),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: TextWidget(
                                    text: tr.toolCode,
                                    fontsize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFE11D48),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Row(
                                    children: [
                                      TextWidget(
                                        text: tr.toolName,
                                        fontsize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF0F172A),
                                      ),
                                      const SizedBox(width: 8),
                                      TextWidget(
                                        text: '•  Qty: ${tr.quantity}',
                                        fontsize: 11.5,
                                        color: const Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 8),
                                      TextWidget(
                                        text: '•  "${tr.reason}"',
                                        fontsize: 11.5,
                                        color: const Color(0xFF881337),
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _showIssueToolReplacementDialog(o, item, tr),
                                  icon: const Icon(Icons.handyman_rounded, size: 13, color: Color(0xFFE11D48)),
                                  label: const TextWidget(
                                    text: 'Issue Tool',
                                    fontsize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFE11D48),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    minimumSize: const Size(0, 30),
                                    side: const BorderSide(color: Color(0xFFFDA4AF)),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],

                  // ── Expandable Details Body ──────────────────────────
                  if (isExpanded) ...[
                    const Divider(color: Color(0xFFFECDD3), height: 1),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF8F8),
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(12),
                          bottomRight: Radius.circular(12),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Grid summary
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _buildSlipField('Breakage Reason', reqs.map((r) => r.reason).toSet().join(', '))),
                              Expanded(child: _buildSlipField('Operator', operatorName.isNotEmpty ? operatorName : 'Operator')),
                              Expanded(child: _buildSlipField('Machine', machineName.isNotEmpty ? machineName : 'N/A')),
                              Expanded(child: _buildSlipField('Requested Time', reqs.first.requestedAt != null ? '${reqs.first.requestedAt!.toLocal().day.toString().padLeft(2, '0')}/${reqs.first.requestedAt!.toLocal().month.toString().padLeft(2, '0')}/${reqs.first.requestedAt!.toLocal().year} ${reqs.first.requestedAt!.toLocal().hour.toString().padLeft(2, '0')}:${reqs.first.requestedAt!.toLocal().minute.toString().padLeft(2, '0')}' : 'Just now')),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _buildSlipField('Total Tools Needed', '${reqs.length} Tools (${reqs.fold<int>(0, (s, r) => s + r.quantity)} Nos)')),
                              Expanded(child: _buildSlipField('Setup Stage', 'Setup $setupNum')),
                              Expanded(child: _buildSlipField('Status', '⏳ Waiting for Tool Room Issue')),
                              Expanded(child: _buildSlipField('Order Ref', o.orderId)),
                            ],
                          ),
                          if (reqs.any((r) => r.notes != null && r.notes!.isNotEmpty)) ...[
                            const SizedBox(height: 10),
                            _buildSlipField('Operator Remarks', reqs.where((r) => r.notes != null && r.notes!.isNotEmpty).map((r) => '[${r.toolCode}]: ${r.notes}').join(' | ')),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          }).toList(),

          // ── Render Pending Raw Material Re-Requests ──
          ...pendingRm.map((p) {
            final o = p['order'] as OrderModel;
            final item = p['item'] as OrderItemModel;
            final setup = p['setup'] as ItemSetupRequirement;
            final isExtra = p['isExtra'] == true;

            final borderColor = isExtra ? Colors.purple.shade300 : const Color(0xFFF59E0B);
            final shadowColor = isExtra ? Colors.purple.shade50 : const Color(0xFFF59E0B).withOpacity(0.08);
            final iconBg = isExtra ? Colors.purple.shade100 : const Color(0xFFFEF3C7);
            final iconColor = isExtra ? Colors.purple.shade800 : const Color(0xFFD97706);
            final badgeText = isExtra ? 'EXTRA RM REQUEST' : 'RM RE-REQUEST';
            final badgeBg = isExtra ? Colors.purple.shade800 : const Color(0xFFF59E0B);

            final reqQtyText = isExtra
                ? '${setup.extraRequestedQty} Pcs Extra Raw Material'
                : '${setup.reRequestedQty > 0 ? setup.reRequestedQty : setup.rejectedQty} Pcs RM Replacement';

            final reasonText = isExtra ? setup.extraRequestReason : setup.reRequestReason;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: shadowColor,
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(isExtra ? Icons.add_shopping_cart_rounded : Icons.inventory_2_rounded, size: 20, color: iconColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: iconBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: TextWidget(
                                  text: o.orderId,
                                  fontsize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: iconColor,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextWidget(
                                  text: isExtra ? item.name : '${item.name}  •  Setup ${setup.setupNumber}',
                                  fontsize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: priText,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: TextWidget(
                                  text: badgeText,
                                  fontsize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          RichText(
                            text: TextSpan(
                              style: TextStyle(fontSize: 12, color: priText, fontFamily: 'Plus Jakarta Sans'),
                              children: [
                                TextSpan(text: isExtra ? 'Extra Request Qty: ' : 'Re-Request Qty: ', style: const TextStyle(fontWeight: FontWeight.bold)),
                                TextSpan(
                                  text: '$reqQtyText ',
                                  style: TextStyle(color: iconColor, fontWeight: FontWeight.bold),
                                ),
                                if (setup.operatorName != null && setup.operatorName!.isNotEmpty)
                                  TextSpan(
                                    text: ' • Operator: ${setup.operatorName}',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                if (reasonText != null && reasonText.isNotEmpty)
                                  TextSpan(text: ' • Reason: "$reasonText"'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => isExtra
                              ? _approveExtraSpareMaterialRequestFromBell(o, item, setup)
                              : _approveRawMaterialReRequestFromBell(o, item, setup),
                          icon: const Icon(Icons.check_circle_rounded, size: 15, color: Colors.white),
                          label: TextWidget(
                            text: isExtra ? 'Approve Extra RM' : 'Approve & Issue RM',
                            fontsize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            elevation: 0,
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => isExtra
                              ? _rejectExtraSpareMaterialRequestFromBell(o, item, setup)
                              : _rejectRawMaterialReRequestFromBell(o, item, setup),
                          icon: const Icon(Icons.cancel_rounded, size: 15, color: Color(0xFFEF4444)),
                          label: const TextWidget(
                            text: 'Reject',
                            fontsize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFEF4444),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ],
      );
  }

  Future<void> _showIssueAllToolsReplacementDialog(
    OrderModel order,
    OrderItemModel item,
    List<ToolBreakageRequest> requests,
  ) async {
    final dispenserCtrl = TextEditingController(
      text: ApiService.username ?? 'Programmer / Tool Crib',
    );
    final notesCtrl = TextEditingController();
    bool isSubmitting = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            backgroundColor: Colors.white,
            child: Container(
              width: 580,
              padding: const EdgeInsets.all(22),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE11D48).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.handyman_rounded, size: 22, color: Color(0xFFE11D48)),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const TextWidget(
                                      text: 'Issue All Replacement Tools',
                                      fontsize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE11D48),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: TextWidget(
                                        text: '${requests.length} TOOLS',
                                        fontsize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                TextWidget(
                                  text: 'Order #${order.orderId} • Item: ${item.name} • Setup ${requests.first.setupNumber}',
                                  fontsize: 11,
                                  color: const Color(0xFF64748B),
                                ),
                              ],
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: isSubmitting ? null : () => Navigator.of(dialogCtx).pop(),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Tools Summary Box
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFECDD3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            text: 'TOOLS TO BE ISSUED & DEDUCTED (${requests.length})',
                            fontsize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF9F1239),
                          ),
                          const SizedBox(height: 8),
                          ...requests.map((req) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFFDA4AF)),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFE4E6),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: TextWidget(
                                      text: req.toolCode,
                                      fontsize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFE11D48),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextWidget(
                                      text: req.toolName,
                                      fontsize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF0F172A),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  TextWidget(
                                    text: 'Qty: ${req.quantity}',
                                    fontsize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF0F172A),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFFBEB),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: const Color(0xFFFDE68A)),
                                    ),
                                    child: TextWidget(
                                      text: req.reason,
                                      fontsize: 9.5,
                                      color: const Color(0xFF92400E),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Dispensed By
                    TextWidget(text: 'Dispensed / Issued By', fontsize: 12, fontWeight: FontWeight.bold, color: priText),
                    const SizedBox(height: 6),
                    TextField(
                      controller: dispenserCtrl,
                      style: TextStyle(fontSize: 12, color: priText),
                      decoration: InputDecoration(
                        hintText: 'Programmer / Tool Crib Manager',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: pri, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Issue Remarks
                    TextWidget(text: 'Tool Crib Batch / Issue Notes (Optional)', fontsize: 12, fontWeight: FontWeight.bold, color: priText),
                    const SizedBox(height: 6),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      style: TextStyle(fontSize: 12, color: priText),
                      decoration: InputDecoration(
                        hintText: 'e.g. Dispensed replacement inserts and calibrated offsets...',
                        hintStyle: TextStyle(fontSize: 11, color: secText),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: pri, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Action buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: isSubmitting ? null : () => Navigator.of(dialogCtx).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: secText,
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: TextWidget(text: 'Cancel', fontsize: 12.5, fontWeight: semiBold, color: secText),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  setDialogState(() => isSubmitting = true);
                                  Navigator.of(dialogCtx).pop();

                                  await _issueMultipleToolReplacements(
                                    order: order,
                                    item: item,
                                    requests: requests,
                                    issuedBy: dispenserCtrl.text.trim().isNotEmpty
                                        ? dispenserCtrl.text.trim()
                                        : (ApiService.username ?? 'Programmer / Tool Crib'),
                                    issueNotes: notesCtrl.text.trim(),
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: success,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            elevation: 1,
                          ),
                          icon: isSubmitting
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.check_circle_rounded, size: 16, color: Colors.white),
                          label: TextWidget(
                            text: isSubmitting ? 'Issuing All Tools...' : 'Confirm Issuance (${requests.length} Tools)',
                            fontsize: 12.5,
                            fontWeight: bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _issueMultipleToolReplacements({
    required OrderModel order,
    required OrderItemModel item,
    required List<ToolBreakageRequest> requests,
    required String issuedBy,
    String? issueNotes,
  }) async {
    final reqIds = requests.map((r) => r.id).toSet();
    final updatedRequests = item.toolRequests.map((tr) {
      if (reqIds.contains(tr.id)) {
        return tr.copyWith(
          status: 'issued',
          issuedBy: issuedBy,
          issuedAt: DateTime.now(),
          notes: issueNotes != null && issueNotes.isNotEmpty
              ? '${tr.notes != null ? '${tr.notes} | ' : ''}Issue Note: $issueNotes'
              : tr.notes,
        );
      }
      return tr;
    }).toList();

    final updatedItem = item.copyWith(toolRequests: updatedRequests);
    final mutableItems = List<OrderItemModel>.from(order.items);
    final idx = mutableItems.indexWhere((i) => identical(i, item) || i.name == item.name);
    if (idx != -1) {
      mutableItems[idx] = updatedItem;
    }

    final updatedOrder = order.copyWith(items: mutableItems);

    setState(() {
      _selectedOrder = updatedOrder;
      final oIdx = _allOrders.indexWhere((o) => o.orderId == order.orderId);
      if (oIdx != -1) {
        _allOrders[oIdx] = updatedOrder;
      }
      final wIdx = _wipOrders.indexWhere((o) => o.orderId == order.orderId);
      if (wIdx != -1) {
        _wipOrders[wIdx] = updatedOrder;
      }
    });

    // Deduct stock for each tool in Tool Master Inventory
    for (final req in requests) {
      try {
        await ToolMasterService.reissueTool(
          toolCode: req.toolCode,
          toolName: req.toolName,
          quantity: req.quantity,
          orderId: order.orderId,
          operatorName: req.operatorName,
          machineName: req.machineName,
          reason: req.reason,
          issuedBy: issuedBy,
          notes: issueNotes,
        );
      } catch (toolErr) {
        print('Error updating Tool Master stock for ${req.toolCode}: $toolErr');
      }
    }

    try {
      await OrderService.updateOrder(updatedOrder);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: TextWidget(
                    text: 'All ${requests.length} replacement tools issued! Stock deducted in Tool Master.',
                    color: Colors.white,
                    fontsize: 12,
                  ),
                ),
              ],
            ),
            backgroundColor: success,
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
          ),
        );

        // Show Multi-Tool Reissue Slip
        _showMultipleToolsReissueSlipDialog(
          order: updatedOrder,
          item: updatedItem,
          requests: requests,
          issuedBy: issuedBy,
          issueNotes: issueNotes,
        );
      }
    } catch (e) {
      print('Error saving order after multi tool issue: $e');
    }
  }

  void _showMultipleToolsReissueSlipDialog({
    required OrderModel order,
    required OrderItemModel item,
    required List<ToolBreakageRequest> requests,
    required String issuedBy,
    String? issueNotes,
  }) {
    final now = DateTime.now();
    final slipNo = 'TR-BATCH-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(8)}';
    final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.all(24),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: pri.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.receipt_long_rounded, color: pri, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const TextWidget(
                              text: 'CONSOLIDATED TOOL REISSUE SLIP',
                              fontsize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                            TextWidget(
                              text: 'Slip No: $slipNo',
                              fontsize: 11,
                              fontWeight: FontWeight.w600,
                              color: secText,
                            ),
                          ],
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_circle_rounded, color: Color(0xFF059669), size: 14),
                          const SizedBox(width: 4),
                          TextWidget(
                            text: '${requests.length} TOOLS ISSUED',
                            fontsize: 10,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF059669),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Order & Context Information Table
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _buildSlipField('Order ID', order.orderId)),
                          Expanded(child: _buildSlipField('Customer', order.customerName)),
                          Expanded(child: _buildSlipField('Date & Time', dateStr)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _buildSlipField('Component / Item', item.name)),
                          Expanded(child: _buildSlipField('Setup Stage', 'Setup ${requests.first.setupNumber}')),
                          Expanded(child: _buildSlipField('Machine', requests.first.machineName.isNotEmpty ? requests.first.machineName : 'N/A')),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Reissued Tools List Box
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(
                        text: 'DISPENSED REPLACEMENT TOOLS (${requests.length})',
                        fontsize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF92400E),
                      ),
                      const SizedBox(height: 8),
                      ...requests.map((req) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: TextWidget(
                                  text: req.toolCode,
                                  fontsize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextWidget(
                                  text: req.toolName,
                                  fontsize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF78350F),
                                ),
                              ),
                              TextWidget(
                                text: 'Qty: ${req.quantity}',
                                fontsize: 11,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF1E293B),
                              ),
                              const SizedBox(width: 10),
                              TextWidget(
                                text: '• ${req.reason}',
                                fontsize: 10.5,
                                color: secText,
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Issue Metadata
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: _buildSlipField('Dispensed By', issuedBy)),
                      Expanded(child: _buildSlipField('Target CNC Machine', requests.first.machineName.isNotEmpty ? requests.first.machineName : 'Shop Floor CNC')),
                      if (issueNotes != null && issueNotes.isNotEmpty)
                        Expanded(child: _buildSlipField('Issue Notes', issueNotes)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Actions
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const TextWidget(text: 'Close Slip', color: Colors.white, fontsize: 12, fontWeight: FontWeight.bold),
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

  Future<void> _showIssueToolReplacementDialog(
    OrderModel order,
    OrderItemModel item,
    ToolBreakageRequest req,
  ) async {
    final dispenserCtrl = TextEditingController(
      text: ApiService.username ?? 'Programmer / Tool Crib',
    );
    final notesCtrl = TextEditingController();
    bool isSubmitting = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            backgroundColor: Colors.white,
            child: Container(
              width: 520,
              padding: const EdgeInsets.all(22),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: pri.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.handyman_rounded, size: 22, color: pri),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(
                                  text: 'Issue Replacement Tool',
                                  fontsize: bodyLarge,
                                  fontWeight: bold,
                                  color: priText,
                                ),
                                TextWidget(
                                  text: 'Order #${order.orderId} • Item: ${item.name}',
                                  fontsize: 11,
                                  color: secText,
                                ),
                              ],
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: isSubmitting ? null : () => Navigator.of(dialogCtx).pop(),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Details Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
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
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: 'REQUESTED TOOL', fontsize: 10, fontWeight: bold, color: secText),
                                  const SizedBox(height: 2),
                                  TextWidget(
                                    text: '[${req.toolCode}] ${req.toolName}',
                                    fontsize: 13,
                                    fontWeight: bold,
                                    color: priText,
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: warn.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: TextWidget(
                                  text: 'Qty: ${req.quantity}',
                                  fontsize: 11,
                                  fontWeight: bold,
                                  color: warn,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _buildToolRequestSummaryCol('Setup Stage', 'Setup ${req.setupNumber}'),
                              _buildToolRequestSummaryCol('Machine', req.machineName.isNotEmpty ? req.machineName : 'CNC'),
                              _buildToolRequestSummaryCol('Operator', req.operatorName.isNotEmpty ? req.operatorName : 'Shop Floor'),
                              _buildToolRequestSummaryCol('Reason', req.reason),
                            ],
                          ),
                          if (req.notes != null && req.notes!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: borderColor),
                              ),
                              child: TextWidget(
                                text: 'Operator Note: "${req.notes}"',
                                fontsize: 11,
                                color: Colors.blueGrey.shade700,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Dispensed by
                    TextWidget(text: 'Dispensed / Issued By', fontsize: 12, fontWeight: bold, color: priText),
                    const SizedBox(height: 6),
                    TextField(
                      controller: dispenserCtrl,
                      style: TextStyle(fontSize: 12, color: priText),
                      decoration: InputDecoration(
                        hintText: 'Programmer / Tool Crib Manager',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: pri, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Issue Remarks
                    TextWidget(text: 'Tool Crib Batch / Issue Notes (Optional)', fontsize: 12, fontWeight: bold, color: priText),
                    const SizedBox(height: 6),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      style: TextStyle(fontSize: 12, color: priText),
                      decoration: InputDecoration(
                        hintText: 'e.g. Dispensed new insert from Box #4, calibrated offset...',
                        hintStyle: TextStyle(fontSize: 11, color: secText),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: pri, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Action buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: isSubmitting ? null : () => Navigator.of(dialogCtx).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: secText,
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: TextWidget(text: 'Cancel', fontsize: 12.5, fontWeight: semiBold, color: secText),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  setDialogState(() => isSubmitting = true);
                                  Navigator.of(dialogCtx).pop();

                                  await _issueToolReplacement(
                                    order: order,
                                    item: item,
                                    request: req,
                                    issuedBy: dispenserCtrl.text.trim().isNotEmpty
                                        ? dispenserCtrl.text.trim()
                                        : (ApiService.username ?? 'Programmer / Tool Crib'),
                                    issueNotes: notesCtrl.text.trim(),
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: success,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            elevation: 1,
                          ),
                          icon: isSubmitting
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.check_circle_rounded, size: 16, color: Colors.white),
                          label: TextWidget(
                            text: isSubmitting ? 'Issuing...' : 'Confirm Tool Issuance',
                            fontsize: 12.5,
                            fontWeight: bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildToolRequestSummaryCol(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(text: label, fontsize: 9.5, color: secText),
        const SizedBox(height: 2),
        TextWidget(text: value, fontsize: 11, fontWeight: bold, color: priText),
      ],
    );
  }

  Future<void> _issueToolReplacement({
    required OrderModel order,
    required OrderItemModel item,
    required ToolBreakageRequest request,
    required String issuedBy,
    String? issueNotes,
  }) async {
    final updatedRequests = item.toolRequests.map((tr) {
      if (tr.id == request.id) {
        return tr.copyWith(
          status: 'issued',
          issuedBy: issuedBy,
          issuedAt: DateTime.now(),
          notes: issueNotes != null && issueNotes.isNotEmpty
              ? '${tr.notes != null ? '${tr.notes} | ' : ''}Issue Note: $issueNotes'
              : tr.notes,
        );
      }
      return tr;
    }).toList();

    final updatedItem = item.copyWith(toolRequests: updatedRequests);
    final mutableItems = List<OrderItemModel>.from(order.items);
    final idx = mutableItems.indexWhere((i) => identical(i, item) || i.name == item.name);
    if (idx != -1) {
      mutableItems[idx] = updatedItem;
    }

    final updatedOrder = order.copyWith(items: mutableItems);

    setState(() {
      _selectedOrder = updatedOrder;
      final oIdx = _allOrders.indexWhere((o) => o.orderId == order.orderId);
      if (oIdx != -1) {
        _allOrders[oIdx] = updatedOrder;
      }
      final wIdx = _wipOrders.indexWhere((o) => o.orderId == order.orderId);
      if (wIdx != -1) {
        _wipOrders[wIdx] = updatedOrder;
      }
    });

    int? remainingStock;

    // 1. Deduct stock from Tool Master Inventory & Log History
    try {
      final res = await ToolMasterService.reissueTool(
        toolCode: request.toolCode,
        toolName: request.toolName,
        quantity: request.quantity,
        orderId: order.orderId,
        operatorName: request.operatorName,
        machineName: request.machineName,
        reason: request.reason,
        issuedBy: issuedBy,
        notes: issueNotes,
      );
      if (res['success'] == true && res['remainingQty'] != null) {
        remainingStock = (res['remainingQty'] as num).toInt();
      }
    } catch (toolErr) {
      print('Error updating Tool Master stock on reissue: $toolErr');
    }

    try {
      await OrderService.updateOrder(updatedOrder);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: TextWidget(
                    text: 'Replacement tool issued for "${request.toolName}". Stock decreased in Tool Master.',
                    color: Colors.white,
                    fontsize: 12,
                  ),
                ),
              ],
            ),
            backgroundColor: success,
            duration: const Duration(seconds: 4),
          ),
        );

        // 2. Open Official Tool Reissue Slip Dialog
        _showToolReissueSlipDialog(
          order: updatedOrder,
          item: updatedItem,
          request: request,
          issuedBy: issuedBy,
          issueNotes: issueNotes,
          remainingStock: remainingStock,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Failed to issue replacement tool: $e', color: Colors.white),
            backgroundColor: error,
          ),
        );
      }
    }
  }

  void _showToolReissueSlipDialog({
    required OrderModel order,
    required OrderItemModel item,
    required ToolBreakageRequest request,
    required String issuedBy,
    String? issueNotes,
    int? remainingStock,
  }) {
    final now = DateTime.now();
    final slipNo = 'TR-SLP-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(8)}';
    final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.all(24),
        content: SizedBox(
          width: 580,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: pri.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.receipt_long_rounded, color: pri, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const TextWidget(
                              text: 'TOOL REISSUE SLIP',
                              fontsize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                            TextWidget(
                              text: 'Slip No: $slipNo',
                              fontsize: 11,
                              fontWeight: FontWeight.w600,
                              color: secText,
                            ),
                          ],
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded, color: Color(0xFF059669), size: 14),
                          SizedBox(width: 4),
                          TextWidget(
                            text: 'ISSUED & DECREASED',
                            fontsize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF059669),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Order & Context Information Table
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _buildSlipField('Order ID', order.orderId)),
                          Expanded(child: _buildSlipField('Customer', order.customerName)),
                          Expanded(child: _buildSlipField('Date & Time', dateStr)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _buildSlipField('Component / Item', item.name)),
                          Expanded(child: _buildSlipField('Setup Stage', 'Setup ${request.setupNumber}')),
                          Expanded(child: _buildSlipField('Machine', request.machineName ?? 'N/A')),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Reissued Tool Details Box
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: TextWidget(
                                  text: request.toolCode,
                                  fontsize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextWidget(
                                text: request.toolName,
                                fontsize: 14,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF78350F),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFF59E0B)),
                            ),
                            child: TextWidget(
                              text: 'Reissued Qty: ${request.quantity} Nos',
                              fontsize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Divider(color: Color(0xFFFDE68A), height: 1),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _buildSlipField('Breakage Reason', request.reason)),
                          Expanded(child: _buildSlipField('Requested By (Operator)', request.operatorName ?? 'Operator')),
                          Expanded(child: _buildSlipField('Dispensed By', issuedBy)),
                        ],
                      ),
                      if (issueNotes != null && issueNotes.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _buildSlipField('Tool Crib Notes', issueNotes),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Tool Master Stock Update Info Banner
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.inventory_2_rounded, color: Color(0xFF16A34A), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextWidget(
                          text: remainingStock != null
                              ? 'Tool Master Inventory: Decreased by ${request.quantity}. (Remaining in Stock: $remainingStock)'
                              : 'Tool Master Inventory: Stock quantity decreased by ${request.quantity} and logged in Tool History.',
                          fontsize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF15803D),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Signature acknowledgement row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(width: 140, height: 1, color: const Color(0xFF94A3B8)),
                        const SizedBox(height: 4),
                        TextWidget(
                          text: 'Operator: ${request.operatorName ?? 'Operator'}',
                          fontsize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: secText,
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(width: 140, height: 1, color: const Color(0xFF94A3B8)),
                        const SizedBox(height: 4),
                        TextWidget(
                          text: 'Authorized By: $issuedBy',
                          fontsize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: secText,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                // Actions
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          await ToolReissueSlipPrinter.printSlip(
                            order: order,
                            item: item,
                            request: request,
                            issuedBy: issuedBy,
                            slipNo: slipNo,
                            dateStr: dateStr,
                            issueNotes: issueNotes,
                            remainingStock: remainingStock,
                          );
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: TextWidget(text: 'Failed to print slip: $e', color: Colors.white),
                                backgroundColor: error,
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.print_rounded, size: 16),
                      label: const TextWidget(text: 'Print Slip', fontsize: 12, fontWeight: FontWeight.bold),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const TextWidget(
                        text: 'Done',
                        fontsize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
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

  Widget _buildSlipField(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(text: label.toUpperCase(), fontsize: 9, fontWeight: FontWeight.bold, color: secText),
        const SizedBox(height: 2),
        TextWidget(text: value, fontsize: 11.5, fontWeight: FontWeight.bold, color: priText),
      ],
    );
  }

  // ── REUSABLE ALLOCATED TOOLS CARD FOR SHOP FLOOR STEPS TAB (MATCHES SETUPS CARD DESIGN) ──
  Widget _buildShopFloorAllocatedToolsCard(OrderItemModel activeItem) {
    final list = activeItem.getIssuedTools();
    if (list.isEmpty) {
      return const SizedBox.shrink();
    }

    // Resolve section and program for each tool
    final base = _getBaseItemName(activeItem.name).trim().toLowerCase();
    final orderBase = _getBaseItemName(_selectedOrder?.productName ?? '').trim().toLowerCase();
    ItemRequirementModel? req = _itemRequirementMap[base] ?? _itemRequirementMap[orderBase];
    if (req == null) {
      for (final entry in _itemRequirementMap.values) {
        final eb = _getBaseItemName(entry.itemName).trim().toLowerCase();
        if (eb == base || eb == orderBase || entry.itemName.trim().toLowerCase() == base || entry.itemName.trim().toLowerCase() == orderBase) {
          req = entry;
          break;
        }
      }
    }

    final List<Map<String, dynamic>> resolvedTools = list.map((t) {
      final m = Map<String, dynamic>.from(t);
      final code = m['code']?.toString() ?? '';
      final name = m['name']?.toString() ?? '';
      var toolSize = (m['size'] ?? m['toolSize'] ?? '').toString().trim();
      var sectionName = (m['sectionName'] ?? m['sectionNo'] ?? m['toolSectionNo'] ?? '').toString().trim();
      var programFileName = (m['programFileName'] ?? m['ncProgramFileName'] ?? m['programFile'] ?? '').toString().trim();

      if (toolSize.isEmpty && code.isNotEmpty) {
        final mList = _masterTools.where((mt) => mt.code.trim().toLowerCase() == code.trim().toLowerCase());
        if (mList.isNotEmpty && mList.first.size.trim().isNotEmpty) {
          toolSize = mList.first.size.trim();
        }
      }

      if (req != null) {
        for (final rt in req.tools) {
          if (rt.toolCode.trim().toLowerCase() == code.trim().toLowerCase() ||
              rt.toolName.trim().toLowerCase() == name.trim().toLowerCase() ||
              name.trim().toLowerCase().contains(rt.toolName.trim().toLowerCase()) ||
              rt.toolName.trim().toLowerCase().contains(name.trim().toLowerCase())) {
            if (toolSize.isEmpty && rt.size.trim().isNotEmpty) {
              toolSize = rt.size.trim();
            }
            if (sectionName.isEmpty && rt.sectionName.trim().isNotEmpty) {
              sectionName = rt.sectionName.trim();
            }
            if (programFileName.isEmpty && rt.programFileName.trim().isNotEmpty) {
              programFileName = rt.programFileName.trim();
            }
            break;
          }
        }
        if (programFileName.isEmpty && req.programFileName.trim().isNotEmpty) {
          programFileName = req.programFileName.trim();
        }
      }
      m['resolvedSize'] = toolSize;
      m['resolvedSection'] = sectionName;
      m['resolvedProgram'] = programFileName;
      return m;
    }).toList();

    // Group tools with the same NC Program name together
    resolvedTools.sort((a, b) {
      final progA = (a['resolvedProgram'] ?? '').toString().trim().toLowerCase();
      final progB = (b['resolvedProgram'] ?? '').toString().trim().toLowerCase();

      if (progA.isNotEmpty && progB.isEmpty) return -1;
      if (progA.isEmpty && progB.isNotEmpty) return 1;

      final progComp = progA.compareTo(progB);
      if (progComp != 0) return progComp;

      final secA = (a['resolvedSection'] ?? '').toString().trim().toLowerCase();
      final secB = (b['resolvedSection'] ?? '').toString().trim().toLowerCase();
      final secComp = secA.compareTo(secB);
      if (secComp != 0) return secComp;

      final nameA = (a['name'] ?? '').toString().trim().toLowerCase();
      final nameB = (b['name'] ?? '').toString().trim().toLowerCase();
      return nameA.compareTo(nameB);
    });

    final uniquePrograms = resolvedTools
        .map((t) => (t['resolvedProgram'] ?? '').toString().trim())
        .where((p) => p.isNotEmpty)
        .toSet();

    final bool isMobileTablet = !kIsWeb || Responsive.isMobile(context) || Responsive.isTab(context);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: EdgeInsets.symmetric(horizontal: isMobileTablet ? 16 : 14, vertical: isMobileTablet ? 14 : 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: const [
          BoxShadow(
            color: shadowColor,
            blurRadius: 6,
            offset: Offset(0, 1.5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Uniform Header matching other detail cards
          Row(
            children: [
              Container(
                width: isMobileTablet ? 28 : 26,
                height: isMobileTablet ? 28 : 26,
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(Icons.handyman_rounded, size: isMobileTablet ? 17 : 15, color: pri),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextWidget(
                  text: 'ALLOCATED TOOLS & NC PROGRAMS',
                  fontsize: isMobileTablet ? 12.5 : 10.0,
                  fontWeight: bold,
                  color: secText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: isMobileTablet ? 9 : 7, vertical: isMobileTablet ? 3 : 2),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: TextWidget(
                  text: '${resolvedTools.length} ${resolvedTools.length == 1 ? 'Tool' : 'Tools'}',
                  fontsize: isMobileTablet ? 11.0 : 9.5,
                  fontWeight: bold,
                  color: pri,
                ),
              ),
              if (uniquePrograms.isNotEmpty) ...[
                const SizedBox(width: 5),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: isMobileTablet ? 9 : 7, vertical: isMobileTablet ? 3 : 2),
                  decoration: BoxDecoration(
                    color: pri.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: TextWidget(
                    text: '${uniquePrograms.length} NC ${uniquePrograms.length == 1 ? 'Program' : 'Programs'}',
                    fontsize: isMobileTablet ? 11.0 : 9.5,
                    fontWeight: bold,
                    color: pri,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),

          // Tools Data Table with distinct, properly aligned columns
          LayoutBuilder(
            builder: (context, boxConstraints) {
              final tableW = boxConstraints.maxWidth;

              return SizedBox(
                width: tableW,
                child: Container(
                  width: tableW,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      // Data Table Header
                      Container(
                        color: priBg,
                        width: tableW,
                        child: Table(
                          columnWidths: {
                            0: FixedColumnWidth(isMobileTablet ? 38.0 : 34.0),   // #
                            1: const FlexColumnWidth(2.2),   // Tool Name
                            2: const FlexColumnWidth(1.2),   // Tool Size
                            3: const FlexColumnWidth(1.2),   // Tool No.
                            4: const FlexColumnWidth(1.6),   // NC Program
                            5: FixedColumnWidth(isMobileTablet ? 44.0 : 40.0),   // Qty
                          },
                          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                          children: [
                            TableRow(
                              decoration: BoxDecoration(
                                border: Border(bottom: BorderSide(color: borderColor, width: 1.0)),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                                  child: TextWidget(text: '#', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                                  child: TextWidget(text: 'TOOL NAME', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                                  child: TextWidget(text: 'TOOL SIZE', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                                  child: TextWidget(text: 'TOOL NO.', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                                  child: TextWidget(text: 'NC PROGRAM', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                                  child: TextWidget(text: 'QTY', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Data Table Body Rows (Scrollable if > 4 items)
                      _ScrollableSetupsBox(
                        maxHeight: isMobileTablet ? 320 : 280,
                        showScrollbar: resolvedTools.length > 4,
                        child: SizedBox(
                          width: tableW,
                          child: Table(
                            columnWidths: {
                              0: FixedColumnWidth(isMobileTablet ? 38.0 : 34.0),   // #
                              1: const FlexColumnWidth(2.2),   // Tool Name
                              2: const FlexColumnWidth(1.2),   // Tool Size
                              3: const FlexColumnWidth(1.2),   // Tool No.
                              4: const FlexColumnWidth(1.6),   // NC Program
                              5: FixedColumnWidth(isMobileTablet ? 44.0 : 40.0),   // Qty
                            },
                            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        children: resolvedTools.asMap().entries.map((entry) {
                          final idx = entry.key + 1;
                          final t = entry.value;
                          final code = (t['code'] ?? '').toString().trim();
                          final name = (t['name'] ?? '').toString().trim();
                          final size = (t['resolvedSize'] ?? '').toString().trim();
                          final section = (t['resolvedSection'] ?? '').toString().trim();
                          final prog = (t['resolvedProgram'] ?? '').toString().trim();
                          final qty = (t['qty'] ?? 1).toString();

                          final isEven = entry.key % 2 == 0;

                          return TableRow(
                            decoration: BoxDecoration(
                              color: isEven ? Colors.white : const Color(0xFFFAFBFD),
                              border: Border(
                                bottom: BorderSide(color: borderColor.withOpacity(0.5), width: 0.6),
                              ),
                            ),
                            children: [
                              // #
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: isMobileTablet ? 10 : 8, horizontal: 2),
                                child: Center(
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: isMobileTablet ? 7 : 5, vertical: isMobileTablet ? 3 : 2),
                                    decoration: BoxDecoration(
                                      color: pri,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: TextWidget(
                                      text: '#$idx',
                                      fontsize: isMobileTablet ? 11.5 : 10.0,
                                      fontWeight: bold,
                                      color: Colors.white,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ),

                              // Tool Name
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: isMobileTablet ? 10 : 8, horizontal: 4),
                                child: TextWidget(
                                  text: name.isNotEmpty ? name : 'Cutting Tool #$idx',
                                  fontsize: isMobileTablet ? 13.5 : 12.0,
                                  fontWeight: bold,
                                  color: priText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),

                              // Tool Size
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: isMobileTablet ? 10 : 8, horizontal: 4),
                                child: TextWidget(
                                  text: size.isNotEmpty ? size : '-',
                                  fontsize: isMobileTablet ? 12.5 : 11.0,
                                  fontWeight: bold,
                                  color: const Color(0xFF0A2F59),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),

                              // Tool No. / Section No.
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: isMobileTablet ? 10 : 8, horizontal: 4),
                                child: TextWidget(
                                  text: section.isNotEmpty ? section : '-',
                                  fontsize: isMobileTablet ? 12.5 : 11.0,
                                  fontWeight: bold,
                                  color: pri,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),

                              // NC Program (Matching primary application theme color)
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: isMobileTablet ? 10 : 8, horizontal: 4),
                                child: TextWidget(
                                  text: prog.isNotEmpty ? prog : '-',
                                  fontsize: isMobileTablet ? 12.5 : 10.5,
                                  fontWeight: bold,
                                  color: pri,
                                  maxLines: 10,
                                ),
                              ),

                              // Qty
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: isMobileTablet ? 10 : 8, horizontal: 2),
                                child: Center(
                                  child: TextWidget(
                                    text: qty,
                                    fontsize: isMobileTablet ? 13.0 : 11.5,
                                    fontWeight: bold,
                                    color: priText,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),

      // Tool Breakage & Replacement Requests Section (Admin / Tool Room / Supervisor only)
      if (!_isOperator && activeItem.toolRequests.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Divider(color: borderColor),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 16, color: warn),
                const SizedBox(width: 6),
                TextWidget(
                  text: 'TOOL BREAKAGE & REPLACEMENT REQUESTS',
                  fontsize: 10,
                  fontWeight: bold,
                  color: secText,
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: activeItem.toolRequests.any((tr) => tr.status == 'pending')
                    ? warn.withOpacity(0.12)
                    : success.withOpacity(0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: TextWidget(
                text: activeItem.toolRequests.any((tr) => tr.status == 'pending')
                    ? '${activeItem.toolRequests.where((tr) => tr.status == 'pending').length} Pending Issue'
                    : '${activeItem.toolRequests.length} Resolved',
                fontsize: 9.5,
                fontWeight: bold,
                color: activeItem.toolRequests.any((tr) => tr.status == 'pending') ? warn : success,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...activeItem.toolRequests.map((tr) {
          final isPending = tr.status == 'pending';
          final isIssued = tr.status == 'issued';

          Color statusBg;
          Color statusColor;
          String statusLabel;
          if (isPending) {
            statusBg = warn.withOpacity(0.12);
            statusColor = warn;
            statusLabel = 'Pending Issue';
          } else if (isIssued) {
            statusBg = success.withOpacity(0.12);
            statusColor = success;
            statusLabel = 'Issued / In Transit';
          } else {
            statusBg = pri.withOpacity(0.12);
            statusColor = pri;
            statusLabel = 'Mounted & Verified';
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isPending ? warn.withOpacity(0.04) : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isPending ? warn.withOpacity(0.3) : borderColor,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: TextWidget(
                              text: statusLabel,
                              fontsize: 8.5,
                              fontWeight: bold,
                              color: statusColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextWidget(
                              text: '[${tr.toolCode}] ${tr.toolName} (Qty: ${tr.quantity})',
                              fontsize: 11.5,
                              fontWeight: bold,
                              color: priText,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TextWidget(
                        text: 'Setup ${tr.setupNumber} • Reason: ${tr.reason} • Operator: ${tr.operatorName.isNotEmpty ? tr.operatorName : 'Floor'}${tr.issuedBy != null ? ' • Issued by: ${tr.issuedBy}' : ''}',
                        fontsize: 10,
                        color: secText,
                      ),
                      if (tr.notes != null && tr.notes!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        TextWidget(
                          text: 'Note: "${tr.notes}"',
                          fontsize: 9.5,
                          color: Colors.blueGrey.shade700,
                          fontStyle: FontStyle.italic,
                        ),
                      ],
                    ],
                  ),
                ),
                if (isPending && !_isOperator && _selectedOrder != null) ...[
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _showIssueToolReplacementDialog(_selectedOrder!, activeItem, tr),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: warn,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: const Size(0, 32),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 14, color: Colors.white),
                    label: const TextWidget(
                      text: 'Issue Tool',
                      fontsize: 11,
                      fontWeight: bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ],
    ],
  ),
);
}

  // ── REUSABLE PRODUCT SETUPS EXECUTION CARD FOR SHOP FLOOR STEPS TAB ──
  Widget _buildShopFloorSetupsCard(OrderItemModel activeItem) {
    final itemSetups = activeItem.setups.isNotEmpty
        ? activeItem.setups
        : (_itemRequirementMap[_getBaseItemName(activeItem.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);

    if (itemSetups.isEmpty) {
      return const SizedBox.shrink();
    }

    final hasRunningSetup = itemSetups.any((s) => s.isRunning);
    final completedCount = itemSetups.where((s) => s.isCompleted).length;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hasRunningSetup ? warn : borderColor, width: hasRunningSetup ? 1.5 : 1.0),
        boxShadow: [
          BoxShadow(
            color: hasRunningSetup ? warn.withOpacity(0.12) : shadowColor,
            blurRadius: 6,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Uniform Header matching other detail cards
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: (hasRunningSetup ? warn : pri).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(Icons.tune_rounded, size: 15, color: hasRunningSetup ? warn : pri),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextWidget(
                  text: 'PRODUCT SETUPS / OPERATIONS',
                  fontsize: 10,
                  fontWeight: bold,
                  color: secText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: TextWidget(
                  text: '${itemSetups.length} Setups',
                  fontsize: 9.5,
                  fontWeight: bold,
                  color: pri,
                ),
              ),
              if (completedCount > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: success.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: TextWidget(
                    text: '$completedCount Completed',
                    fontsize: 9.5,
                    fontWeight: bold,
                    color: success,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),

          // Product Setups Data Table
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                // Table Header
                Container(
                  color: priBg,
                  child: Table(
                    columnWidths: const {
                      0: FixedColumnWidth(90),  // # SETUP
                      1: FlexColumnWidth(1.0),  // SETUP / OPERATION STAGE NAME
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    children: [
                      TableRow(
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: borderColor, width: 1.0)),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                            child: TextWidget(text: '# SETUP', fontsize: 10.5, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
                            child: TextWidget(text: 'SETUP / OPERATION STAGE NAME', fontsize: 10.5, fontWeight: bold, color: secText),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Table Body Rows (Scrollable if > 4 items)
                _ScrollableSetupsBox(
                  maxHeight: 280,
                  showScrollbar: itemSetups.length > 4,
                  child: SizedBox(
                    width: double.infinity,
                    child: Table(
                      columnWidths: const {
                        0: FixedColumnWidth(90),  // # SETUP
                        1: FlexColumnWidth(1.0),  // SETUP / OPERATION STAGE NAME
                      },
                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    children: itemSetups.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final s = entry.value;
                      final isEven = idx % 2 == 0;

                      return TableRow(
                        decoration: BoxDecoration(
                          color: isEven ? Colors.white : const Color(0xFFFAFBFD),
                          border: Border(
                            bottom: BorderSide(color: borderColor.withOpacity(0.5), width: 0.6),
                          ),
                        ),
                        children: [
                          // # SETUP Badge
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: pri,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: TextWidget(
                                  text: 'Setup ${s.setupNumber}',
                                  fontsize: 10.5,
                                  fontWeight: bold,
                                  color: Colors.white,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),

                          // SETUP / OPERATION STAGE NAME
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                            child: TextWidget(
                              text: s.setupName.isNotEmpty ? s.setupName : 'Setup ${s.setupNumber}',
                              fontsize: bodySmall,
                              fontWeight: bold,
                              color: priText,
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

  // ── REUSABLE ALLOCATED TOOLS SECTION (Single Table Grouped by NC Program) ──
  Widget _buildAllocatedToolsSection({
    required List<Map<String, dynamic>> tools,
    required String searchQuery,
    required ValueChanged<String> onSearchChanged,
    required Function(Map<String, dynamic> tool, int newQty) onQtyChanged,
    required Function(Map<String, dynamic> tool) onRemoveTool,
    required ValueChanged<String?> onAddTool,
    String? activeProductItemName,
  }) {
    final q = searchQuery.trim().toLowerCase();
    final filteredTools = q.isEmpty
        ? tools
        : tools.where((t) {
            final name = (t['name'] ?? '').toString().toLowerCase();
            final code = (t['code'] ?? '').toString().toLowerCase();
            final size = (t['size'] ?? '').toString().toLowerCase();
            final sec = (t['sectionName'] ?? '').toString().toLowerCase();
            final prog = (t['programFileName'] ?? '').toString().toLowerCase();
            return name.contains(q) || code.contains(q) || size.contains(q) || sec.contains(q) || prog.contains(q);
          }).toList();

    // Auto-resolve missing size, sectionName and programFileName from master
    for (final tool in filteredTools) {
      final toolCode = (tool['code'] ?? '').toString();
      final toolName = (tool['name'] ?? '').toString();
      var toolSize = (tool['size'] ?? '').toString().trim();
      var sectionName = (tool['sectionName'] ?? '').toString().trim();
      var programFileName = (tool['programFileName'] ?? '').toString().trim();

      if (toolSize.isEmpty) {
        final mList = _masterTools.where((t) => t.code.trim().toLowerCase() == toolCode.trim().toLowerCase());
        if (mList.isNotEmpty && mList.first.size.trim().isNotEmpty) {
          toolSize = mList.first.size.trim();
          tool['size'] = toolSize;
        }
      }

      if (toolSize.isEmpty || sectionName.isEmpty || programFileName.isEmpty) {
        final targetName = activeProductItemName ?? (_selectedOrder?.productName ?? '');
        final base = _getBaseItemName(targetName).trim().toLowerCase();
        ItemRequirementModel? req = _itemRequirementMap[base];
        if (req == null) {
          for (final entry in _itemRequirementMap.values) {
            final eb = _getBaseItemName(entry.itemName).trim().toLowerCase();
            if (eb == base || entry.itemName.trim().toLowerCase() == base) {
              req = entry;
              break;
            }
          }
        }
        if (req != null) {
          for (final rt in req.tools) {
            if (rt.toolCode.trim().toLowerCase() == toolCode.trim().toLowerCase() ||
                rt.toolName.trim().toLowerCase() == toolName.trim().toLowerCase() ||
                toolName.trim().toLowerCase().contains(rt.toolName.trim().toLowerCase()) ||
                rt.toolName.trim().toLowerCase().contains(toolName.trim().toLowerCase())) {
              if (toolSize.isEmpty && rt.size.trim().isNotEmpty) {
                toolSize = rt.size.trim();
                tool['size'] = toolSize;
              }
              if (sectionName.isEmpty && rt.sectionName.trim().isNotEmpty) {
                sectionName = rt.sectionName.trim();
                tool['sectionName'] = sectionName;
              }
              if (programFileName.isEmpty && rt.programFileName.trim().isNotEmpty) {
                programFileName = rt.programFileName.trim();
                tool['programFileName'] = programFileName;
              }
              break;
            }
          }
          if (programFileName.isEmpty && req.programFileName.trim().isNotEmpty) {
            programFileName = req.programFileName.trim();
            tool['programFileName'] = programFileName;
          }
        }
      }
    }

    // Group filtered tools by NC Program File Name
    final Map<String, List<Map<String, dynamic>>> groupedTools = {};
    for (final tool in filteredTools) {
      final prog = (tool['programFileName'] ?? '').toString().trim();
      final groupKey = prog.isNotEmpty ? prog : '__UNASSIGNED__';
      groupedTools.putIfAbsent(groupKey, () => []).add(tool);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: success.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: success.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row with Title, Item Count & Programs Count
          Row(
            children: [
              Icon(Icons.build_rounded, size: 14, color: secText),
              const SizedBox(width: 6),
              TextWidget(text: 'Allocated Tools', fontsize: bodySmall, fontWeight: bold, color: secText),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: pri.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: TextWidget(
                  text: '${tools.length} ${tools.length == 1 ? 'Tool' : 'Tools'}',
                  fontsize: 10,
                  fontWeight: bold,
                  color: pri,
                ),
              ),
              if (groupedTools.keys.where((k) => k != '__UNASSIGNED__').isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A2F59).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: TextWidget(
                    text: '${groupedTools.keys.where((k) => k != '__UNASSIGNED__').length} NC ${groupedTools.keys.where((k) => k != '__UNASSIGNED__').length == 1 ? 'Program' : 'Programs'}',
                    fontsize: 10,
                    fontWeight: bold,
                    color: const Color(0xFF0A2F59),
                  ),
                ),
              ],
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _showAllocatedToolPicker = !_showAllocatedToolPicker;
                  });
                },
                icon: Icon(_showAllocatedToolPicker ? Icons.keyboard_arrow_up_rounded : Icons.add_circle_outline_rounded, size: 16),
                label: Text(_showAllocatedToolPicker ? 'Close Tool Selector' : '+ Add / Browse Tools'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // INLINE MULTI-TOOL PICKER DRAWER
          if (_showAllocatedToolPicker) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF0A2F59).withValues(alpha: 0.3)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Search Bar
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Search tools by name, code, size or type...',
                      hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                      prefixIcon: Icon(Icons.search_rounded, size: 20, color: Colors.grey.shade500),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFF0A2F59), width: 1.5),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    onChanged: (val) {
                      setState(() {
                        _allocatedToolDrawerSearchQuery = val.trim();
                      });
                    },
                  ),
                  const SizedBox(height: 8),

                  // Scrollable List of Master Tools
                  SizedBox(
                    height: 280,
                    child: Builder(
                      builder: (c) {
                        Map<String, dynamic>? findMatchedSelected(String code) {
                          for (final st in tools) {
                            if ((st['code'] ?? '').toString().trim().toLowerCase() == code.trim().toLowerCase()) {
                              return st;
                            }
                          }
                          return null;
                        }

                        bool checkIsSelected(ToolMasterModel t) {
                          return findMatchedSelected(t.code) != null;
                        }

                        final filtered = _masterTools.where((t) {
                          if (_allocatedToolDrawerSearchQuery.isEmpty) return true;
                          final q = _allocatedToolDrawerSearchQuery.toLowerCase();
                          return t.name.toLowerCase().contains(q) ||
                                 t.code.toLowerCase().contains(q) ||
                                 t.size.toLowerCase().contains(q) ||
                                 t.type.toLowerCase().contains(q);
                        }).toList();

                        // Sort selected to top
                        filtered.sort((a, b) {
                          final aSel = checkIsSelected(a);
                          final bSel = checkIsSelected(b);
                          if (aSel && !bSel) return -1;
                          if (!aSel && bSel) return 1;
                          return a.code.toLowerCase().compareTo(b.code.toLowerCase());
                        });

                        if (filtered.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: TextWidget(
                                text: _masterTools.isEmpty ? 'No tools registered in Tool Master.' : 'No tools match your search.',
                                fontsize: bodySmall,
                                color: hintColor,
                              ),
                            ),
                          );
                        }

                        return Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: borderColor),
                          ),
                          child: ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => Divider(height: 1, thickness: 0.8, color: Colors.grey.shade200),
                            itemBuilder: (context, idx) {
                              final tool = filtered[idx];
                              final matchedSelected = findMatchedSelected(tool.code);
                              final isSel = matchedSelected != null;

                              return Container(
                                color: isSel ? const Color(0xFF0A2F59).withValues(alpha: 0.03) : Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: isSel,
                                      activeColor: pri,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                      onChanged: (checked) {
                                        if (checked == true) {
                                          onAddTool(tool.code);
                                        } else {
                                          if (matchedSelected != null) {
                                            onRemoveTool(matchedSelected);
                                          }
                                        }
                                      },
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: const Color(0xFF0A2F59).withValues(alpha: 0.2)),
                                      ),
                                      child: TextWidget(
                                        text: tool.code,
                                        fontsize: 10,
                                        fontWeight: bold,
                                        color: const Color(0xFF0A2F59),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          TextWidget(
                                            text: tool.name,
                                            fontsize: bodySmall,
                                            fontWeight: isSel ? bold : normal,
                                            color: const Color(0xFF1E293B),
                                          ),
                                          if (tool.type.isNotEmpty || tool.size.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2),
                                              child: TextWidget(
                                                text: [
                                                  if (tool.size.isNotEmpty) 'Size: ${tool.size}',
                                                  if (tool.type.isNotEmpty) 'Type: ${tool.type}',
                                                ].join('  •  '),
                                                fontsize: 10,
                                                color: secText,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (isSel && matchedSelected != null) ...[
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 105,
                                        height: 42,
                                        child: TextFormField(
                                          initialValue: (matchedSelected['size'] ?? tool.size).toString(),
                                          decoration: InputDecoration(
                                            hintText: 'Tool Size',
                                            hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                                            prefixIcon: Icon(Icons.straighten_outlined, size: 16, color: Colors.grey.shade500),
                                            prefixIconConstraints: const BoxConstraints(minWidth: 30, minHeight: 0),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: BorderSide(color: Colors.grey.shade300),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: const BorderSide(color: Color(0xFF0A2F59), width: 1.5),
                                            ),
                                            filled: true,
                                            fillColor: Colors.white,
                                          ),
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                                          onChanged: (val) {
                                            matchedSelected['size'] = val.trim();
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 120,
                                        height: 42,
                                        child: TextFormField(
                                          initialValue: (matchedSelected['sectionName'] ?? '').toString(),
                                          decoration: InputDecoration(
                                            hintText: 'Section No.',
                                            hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                                            prefixIcon: Icon(Icons.layers_outlined, size: 16, color: Colors.grey.shade500),
                                            prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 0),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: BorderSide(color: Colors.grey.shade300),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: const BorderSide(color: Color(0xFF0A2F59), width: 1.5),
                                            ),
                                            filled: true,
                                            fillColor: Colors.white,
                                          ),
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                                          onChanged: (val) {
                                            matchedSelected['sectionName'] = val.trim();
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 140,
                                        height: 42,
                                        child: TextFormField(
                                          initialValue: (matchedSelected['programFileName'] ?? '').toString(),
                                          decoration: InputDecoration(
                                            hintText: 'NC Program',
                                            hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                                            prefixIcon: const Icon(Icons.terminal_rounded, size: 16, color: Color(0xFF0A2F59)),
                                            prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 0),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: BorderSide(color: const Color(0xFF0A2F59).withValues(alpha: 0.3)),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: const BorderSide(color: Color(0xFF0A2F59), width: 1.5),
                                            ),
                                            filled: true,
                                            fillColor: Colors.white,
                                          ),
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0A2F59)),
                                          onChanged: (val) {
                                            matchedSelected['programFileName'] = val.trim();
                                          },
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),

                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                      onPressed: () {
                        setState(() {
                          _showAllocatedToolPicker = false;
                        });
                      },
                      child: const Text('Done Selecting'),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // In-Section Search Bar
          if (tools.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                height: 32,
                child: TextField(
                  onChanged: onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search allocated tools by name, code, size, section, or program...',
                    hintStyle: TextStyle(fontSize: 11, color: hintColor),
                    prefixIcon: Icon(Icons.search, size: 14, color: secText),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                  ),
                ),
              ),
            ),

          if (tools.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: secBg, borderRadius: BorderRadius.circular(8), border: Border.all(color: borderColor)),
              child: Center(
                child: TextWidget(text: 'No tools allocated for this item. Click "+ Add / Browse Tools" above to allocate required tools.', fontsize: 11, color: hintColor),
              ),
            )
          else if (filteredTools.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: secBg, borderRadius: BorderRadius.circular(8), border: Border.all(color: borderColor)),
              child: Center(
                child: TextWidget(text: 'No tools match "$searchQuery"', fontsize: 11, color: hintColor),
              ),
            )
          else
            // Single Unified Table with Grouped Section Banners
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Fixed Header
                    Table(
                      columnWidths: const {
                        0: FixedColumnWidth(34),
                        1: FlexColumnWidth(2.2),
                        2: FlexColumnWidth(1.2),
                        3: FlexColumnWidth(1.2),
                        4: FlexColumnWidth(1.5),
                        5: FixedColumnWidth(75),
                        6: FixedColumnWidth(55),
                      },
                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                      children: [
                        TableRow(
                          decoration: BoxDecoration(
                            color: secBg,
                            border: Border(bottom: BorderSide(color: borderColor)),
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                              child: TextWidget(text: '#', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                              child: TextWidget(text: 'Tool Name & Code', fontsize: 11, fontWeight: bold, color: secText),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                              child: TextWidget(text: 'Tool Size', fontsize: 11, fontWeight: bold, color: secText),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                              child: TextWidget(text: 'Tool Section No.', fontsize: 11, fontWeight: bold, color: secText),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                              child: TextWidget(text: 'NC Program File Name', fontsize: 11, fontWeight: bold, color: secText),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                              child: TextWidget(text: 'Required Qty', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                              child: TextWidget(text: 'Action', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                            ),
                          ],
                        ),
                      ],
                    ),

                    // Scrollable Rows Body (Groups + Rows)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: Table(
                          columnWidths: const {
                            0: FixedColumnWidth(34),
                            1: FlexColumnWidth(2.2),
                            2: FlexColumnWidth(1.2),
                            3: FlexColumnWidth(1.2),
                            4: FlexColumnWidth(1.5),
                            5: FixedColumnWidth(75),
                            6: FixedColumnWidth(55),
                          },
                          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                          children: [
                            for (final groupEntry in groupedTools.entries) ...[
                              // Group Banner Divider Row
                              TableRow(
                                decoration: BoxDecoration(
                                  color: groupEntry.key == '__UNASSIGNED__'
                                      ? const Color(0xFFF1F5F9)
                                      : const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                  border: Border(
                                    top: BorderSide(color: borderColor),
                                    bottom: BorderSide(color: borderColor),
                                  ),
                                ),
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    child: Icon(
                                      groupEntry.key == '__UNASSIGNED__' ? Icons.folder_open_outlined : Icons.terminal_rounded,
                                      size: 14,
                                      color: groupEntry.key == '__UNASSIGNED__' ? secText : const Color(0xFF0A2F59),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                                    child: TextWidget(
                                      text: groupEntry.key == '__UNASSIGNED__'
                                          ? 'General Tools (No NC Program)'
                                          : 'NC Program: ${groupEntry.key}',
                                      fontsize: 11,
                                      fontWeight: bold,
                                      color: groupEntry.key == '__UNASSIGNED__' ? secText : const Color(0xFF0A2F59),
                                    ),
                                  ),
                                  const SizedBox.shrink(),
                                  const SizedBox.shrink(),
                                  const SizedBox.shrink(),
                                  Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: groupEntry.key == '__UNASSIGNED__'
                                            ? Colors.grey.withValues(alpha: 0.15)
                                            : const Color(0xFF0A2F59).withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: TextWidget(
                                        text: '${groupEntry.value.length} ${groupEntry.value.length == 1 ? 'Tool' : 'Tools'}',
                                        fontsize: 9.5,
                                        fontWeight: bold,
                                        color: groupEntry.key == '__UNASSIGNED__' ? secText : const Color(0xFF0A2F59),
                                      ),
                                    ),
                                  ),
                                  const SizedBox.shrink(),
                                ],
                              ),

                              // Group Items
                              ...groupEntry.value.asMap().entries.map((entry) {
                                final idx = entry.key;
                                final tool = entry.value;
                                final toolCode = (tool['code'] ?? '').toString();
                                final toolName = (tool['name'] ?? '').toString();
                                final toolSize = (tool['size'] ?? '').toString().trim();
                                final sectionName = (tool['sectionName'] ?? '').toString().trim();
                                final programFileName = (tool['programFileName'] ?? '').toString().trim();

                                final masterList = _masterTools.where((t) => t.code == toolCode);
                                final master = masterList.isNotEmpty ? masterList.first : null;
                                final isLow = master != null ? master.quantity <= 1 : false;

                                return TableRow(
                                  decoration: BoxDecoration(
                                    border: Border(bottom: BorderSide(color: borderColor.withValues(alpha: 0.4))),
                                  ),
                                  children: [
                                    // 0. S.No
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                                      child: TextWidget(text: '${idx + 1}', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                    ),
                                    // 1. Tool Name & Code
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Icon(Icons.handyman_outlined, size: 12, color: Color(0xFF0A2F59)),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                TextWidget(
                                                  text: toolName.isNotEmpty ? toolName : 'Tool ${idx + 1}',
                                                  fontsize: 11,
                                                  fontWeight: bold,
                                                  color: priText,
                                                ),
                                                if (toolCode.isNotEmpty)
                                                  TextWidget(
                                                    text: 'Code: $toolCode',
                                                    fontsize: 9.5,
                                                    color: secText,
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // 2. Tool Size (Editable Input Field)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                                      child: SizedBox(
                                        height: 30,
                                        child: TextFormField(
                                          key: ValueKey('${tool['code']}_size_${tool['size']}'),
                                          initialValue: toolSize,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0A2F59),
                                          ),
                                          decoration: InputDecoration(
                                            hintText: 'Size...',
                                            hintStyle: TextStyle(
                                              fontSize: 10,
                                              color: secText.withValues(alpha: 0.4),
                                              fontWeight: FontWeight.normal,
                                            ),
                                            isDense: true,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                            filled: false,
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                          ),
                                          onChanged: (val) {
                                            tool['size'] = val.trim();
                                          },
                                        ),
                                      ),
                                    ),
                                    // 3. Section (Editable Input Field)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                                      child: SizedBox(
                                        height: 30,
                                        child: TextFormField(
                                          key: ValueKey('${tool['code']}_sec_${tool['sectionName']}'),
                                          initialValue: sectionName,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0A2F59),
                                          ),
                                          decoration: InputDecoration(
                                            hintText: 'Section...',
                                            hintStyle: TextStyle(
                                              fontSize: 10,
                                              color: secText.withValues(alpha: 0.4),
                                              fontWeight: FontWeight.normal,
                                            ),
                                            isDense: true,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                            filled: false,
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                          ),
                                          onChanged: (val) {
                                            tool['sectionName'] = val.trim();
                                          },
                                        ),
                                      ),
                                    ),
                                    // 4. NC Program File Name (Editable Input Field with auto-regroup)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                                      child: SizedBox(
                                        height: 30,
                                        child: TextFormField(
                                          key: ValueKey('${tool['code']}_prog_${tool['programFileName']}'),
                                          initialValue: programFileName,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0A2F59),
                                          ),
                                          decoration: InputDecoration(
                                            hintText: 'NC file name...',
                                            hintStyle: TextStyle(
                                              fontSize: 10,
                                              color: secText.withValues(alpha: 0.4),
                                              fontWeight: FontWeight.normal,
                                            ),
                                            isDense: true,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                            filled: false,
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                          ),
                                          onChanged: (val) {
                                            tool['programFileName'] = val.trim();
                                          },
                                          onFieldSubmitted: (val) {
                                            tool['programFileName'] = val.trim();
                                            onQtyChanged(tool, tool['qty'] ?? 1);
                                          },
                                        ),
                                      ),
                                    ),
                                    // 4. Required Qty (Display Only - No Increase/Decrease Stepper)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                                      child: Center(
                                        child: TextWidget(
                                          text: '${tool['qty'] ?? 1}',
                                          fontsize: 12,
                                          fontWeight: bold,
                                          color: priText,
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                    // 5. Action
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          if (isLow) ...[
                                            Tooltip(
                                              message: 'Low Stock in Tool Master',
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                                decoration: BoxDecoration(color: error.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
                                                child: TextWidget(text: 'Low', fontsize: 8.5, fontWeight: bold, color: error),
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                          ],
                                          GestureDetector(
                                            onTap: () => onRemoveTool(tool),
                                            child: Padding(
                                              padding: const EdgeInsets.all(4),
                                              child: Icon(Icons.delete_outline_rounded, size: 15, color: error),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              }),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 8),
          CheckboxListTile(
            title: const Text('Quality Test Run (Auto-releases tool)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            value: true,
            onChanged: null,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
        ],
      ),
    );
  }
  Widget _buildInfoChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: secText),
        const SizedBox(width: 4),
        TextWidget(text: text, fontsize: 10, color: secText),
      ],
    );
  }

  Widget _buildStockBadge({required String title, required bool isAvailable}) {
    final color = isAvailable ? success : error;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextWidget(text: title, fontsize: bodySmall, fontWeight: semiBold, color: secText),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 8, height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              TextWidget(
                text: isAvailable ? 'Available' : 'Shortage',
                fontsize: bodySmall,
                fontWeight: bold,
                color: color,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required String label,
    required Widget child,
    String? tooltip,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextWidget(text: label, fontsize: bodySmall, fontWeight: semiBold, color: secText),
            if (tooltip != null) ...[
              const SizedBox(width: 4),
              Tooltip(
                message: tooltip,
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(6),
                ),
                textStyle: const TextStyle(color: Colors.white, fontSize: 10, fontFamily: 'Outfit'),
                child: Icon(Icons.info_outline_rounded, size: 13, color: secText.withOpacity(0.6)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  Widget _buildConfigDetailItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(
          text: label,
          fontsize: 10,
          fontWeight: bold,
          color: secText.withOpacity(0.8),
        ),
        const SizedBox(height: 4),
        TextWidget(
          text: value,
          fontsize: bodySmall,
          fontWeight: semiBold,
          color: priText,
        ),
      ],
    );
  }

  Widget _dropdown<T>({
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    Widget? hint,
  }) {
    return Container(
      width: double.infinity,
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: (value != null && items.any((item) => item.value == value)) ? value : null,
          items: items,
          onChanged: onChanged,
          isExpanded: true,
          menuMaxHeight: 350,
          hint: hint,
          selectedItemBuilder: (BuildContext context) {
            return items.map<Widget>((DropdownMenuItem<T> item) {
              final child = item.child;
              Widget displayChild;
              if (child is Row) {
                displayChild = Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: child.children.map<Widget>((c) {
                    if (c is Text) {
                      return Expanded(child: c);
                    }
                    if (c is TextWidget) {
                      return Expanded(child: c);
                    }
                    return c;
                  }).toList(),
                );
              } else {
                displayChild = child;
              }
              return Align(
                alignment: Alignment.centerLeft,
                child: DefaultTextStyle(
                  style: TextStyle(
                    fontSize: 12,
                    color: priText,
                    fontFamily: 'Outfit',
                  ),
                  child: displayChild,
                ),
              );
            }).toList();
          },
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: secText, size: 20),
          style: TextStyle(fontSize: bodyMedium, color: priText, fontFamily: 'Outfit'),
          dropdownColor: priBg,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  // ─── SETUP PROGRESS & SHIFT HANDOVER TAB (PROGRAMMER / MANAGER) ──────────
  Widget _buildSetupProgressAndHandoverTab() {
    // 1. Orders strictly having incomplete shift / handed over (pending handover)
    final pendingHandoverOrders = _allOrders.where(_isOrderInShiftHandover).toList();

    // 2. All active orders in current shift (excluding handed over and fully completed orders)
    final allOrdersWithSetups = _allOrders.where((o) {
      final isFinished = o.status == 'Completed' ||
          o.status == 'QC Passed' ||
          o.status == 'Pending Dispatch' ||
          o.status == 'closed';
      if (isFinished) return false;

      // Move handed-over jobs to Pending Handover tab
      if (_isOrderInShiftHandover(o)) return false;

      final allItems = o.items.isNotEmpty ? o.items : [OrderItemModel(name: o.productName, rate: 0.0, quantity: o.quantity, amount: 0.0)];
      final lotsBaseNames = allItems.where((i) => i.name.contains('Lot#')).map((i) => _getBaseItemName(i.name)).toSet();
      final items = allItems.where((it) {
        if (!it.name.contains('Lot#') && lotsBaseNames.contains(_getBaseItemName(it.name))) return false;
        return true;
      }).toList();

      for (var it in items) {
        final isItemClosed = it.productionStatus == 'done' ||
            it.productionStatus == 'qc' ||
            it.productionStatus == 'qc_passed' ||
            it.productionStatus == 'completed' ||
            it.productionStatus == 'dispatched';
        if (isItemClosed) continue;
        final sList = it.setups.isNotEmpty
            ? it.setups
            : (_itemRequirementMap[_getBaseItemName(it.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);
        if (sList.isNotEmpty) {
          final c = sList.where((s) => s.isCompleted).length;
          final r = sList.where((s) => s.isRunning).length;
          final w = sList.where((s) => s.isWip || (!s.isCompleted && !s.isRunning && (s.completedQty > 0 || (s.remarks != null && (s.remarks!.contains('WIP') || s.remarks!.contains('pcs done')))))).length;

          final hasValidOp = _isValidOperator(it.assignedOperator) ||
              sList.any((s) => _isValidOperator(s.operatorName));

          final hasPendingHandoverFlag = it.isHandoverPending == true || it.handoverStatus == 'pending';

          if (hasValidOp && !hasPendingHandoverFlag) return true;
        }
      }
      return false;
    }).toList();

    // 3. Count lots for KPI badges accurately
    int pendingHandoverLotsCount = 0;
    for (var o in pendingHandoverOrders) {
      final allItems = o.items.isNotEmpty ? o.items : [OrderItemModel(name: o.productName, rate: 0.0, quantity: o.quantity, amount: 0.0)];
      final lotsBaseNames = allItems.where((i) => i.name.contains('Lot#')).map((i) => _getBaseItemName(i.name)).toSet();
      final items = allItems.where((it) {
        if (!it.name.contains('Lot#') && lotsBaseNames.contains(_getBaseItemName(it.name))) return false;
        return true;
      }).toList();

      for (var it in items) {
        final isItemClosed = it.productionStatus == 'done' ||
            it.productionStatus == 'qc' ||
            it.productionStatus == 'qc_passed' ||
            it.productionStatus == 'completed' ||
            it.productionStatus == 'dispatched';
        if (isItemClosed) continue;
        final sList = it.setups.isNotEmpty
            ? it.setups
            : (_itemRequirementMap[_getBaseItemName(it.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);
        if (sList.isNotEmpty && sList.where((s) => s.isCompleted).length < sList.length) {
          pendingHandoverLotsCount++;
        }
      }
    }
    if (pendingHandoverLotsCount == 0 && pendingHandoverOrders.isNotEmpty) {
      pendingHandoverLotsCount = pendingHandoverOrders.length;
    }

    int totalLotsCount = 0;
    int runningSetupsAcrossJobs = 0;

    for (var o in allOrdersWithSetups) {
      final allItems = o.items.isNotEmpty ? o.items : [OrderItemModel(name: o.productName, rate: 0.0, quantity: o.quantity, amount: 0.0)];
      final lotsBaseNames = allItems.where((i) => i.name.contains('Lot#')).map((i) => _getBaseItemName(i.name)).toSet();
      final items = allItems.where((it) {
        if (!it.name.contains('Lot#') && lotsBaseNames.contains(_getBaseItemName(it.name))) return false;
        return true;
      }).toList();

      for (var it in items) {
        final isItemClosed = it.productionStatus == 'done' ||
            it.productionStatus == 'qc' ||
            it.productionStatus == 'qc_passed' ||
            it.productionStatus == 'completed' ||
            it.productionStatus == 'dispatched';
        if (isItemClosed) continue;

        final sList = it.setups.isNotEmpty
            ? it.setups
            : (_itemRequirementMap[_getBaseItemName(it.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);
        if (sList.isNotEmpty) {
          final c = sList.where((s) => s.isCompleted).length;
          final r = sList.where((s) => s.isRunning).length;
          final w = sList.where((s) => s.isWip || (!s.isCompleted && !s.isRunning && (s.completedQty > 0 || (s.remarks != null && (s.remarks!.contains('WIP') || s.remarks!.contains('pcs done')))))).length;
          runningSetupsAcrossJobs += r;

          final hasValidOp = _isValidOperator(it.assignedOperator) ||
              sList.any((s) => _isValidOperator(s.operatorName));

          final hasPendingHandoverFlag = it.isHandoverPending == true || it.handoverStatus == 'pending';

          if (hasValidOp && !hasPendingHandoverFlag) {
            totalLotsCount++;
          }
        }
      }
    }

    // Active orders list according to selected sub-tab
    final baseOrdersList = _handoverViewMode == 0 ? pendingHandoverOrders : allOrdersWithSetups;

    final filteredOrders = _searchQuery.isEmpty
        ? baseOrdersList
        : baseOrdersList.where((o) {
            final q = _searchQuery;
            return o.orderId.toLowerCase().contains(q) ||
                   o.customerName.toLowerCase().contains(q) ||
                   o.productName.toLowerCase().contains(q) ||
                   (o.assignedOperator ?? '').toLowerCase().contains(q) ||
                   (o.assignedMachine ?? '').toLowerCase().contains(q) ||
                   o.items.any((it) => it.name.toLowerCase().contains(q) || (it.assignedOperator ?? '').toLowerCase().contains(q));
          }).toList();

    debugPrint('[Handover Tab View Rendered] Tab Mode: ${_handoverViewMode == 0 ? "Pending Handover" : "Current Process"} | Filtered Orders: ${filteredOrders.length} | Pending Lots: $pendingHandoverLotsCount | Active Lots: $totalLotsCount');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tab Header & Action
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: pri.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.published_with_changes_rounded, size: 20, color: pri),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: 'Setup Progress & Shift Handover',
                      fontsize: titleMedium,
                      fontWeight: bold,
                      color: priText,
                    ),
                    const SizedBox(height: 2),
                    TextWidget(
                      text: 'Monitor incomplete jobs from previous shifts and reassign remaining setups to the next shift operator.',
                      fontsize: bodySmall,
                      color: secText,
                    ),
                  ],
                ),
              ],
            ),
            OutlinedButton.icon(
              onPressed: _loadPlanningData,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              icon: Icon(Icons.refresh_rounded, size: 15, color: priText),
              label: TextWidget(text: 'Refresh', fontsize: 11, fontWeight: bold, color: priText),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // KPI Summary Cards
        Wrap(
          spacing: 14,
          runSpacing: 10,
          children: [
            _buildHandoverKpiCard(
              title: 'Jobs Pending Handover',
              value: '$pendingHandoverLotsCount Lots (${pendingHandoverOrders.length} Orders)',
              icon: Icons.precision_manufacturing_rounded,
              color: warn,
            ),
            _buildHandoverKpiCard(
              title: 'Live In-Progress',
              value: runningSetupsAcrossJobs > 0
                  ? '$runningSetupsAcrossJobs Running ($totalLotsCount Active)'
                  : '$totalLotsCount In-Progress (Active)',
              icon: Icons.timer_outlined,
              color: pri,
            ),
            _buildHandoverKpiCard(
              title: 'Total Active Lots',
              value: '$totalLotsCount Lots Across Orders',
              icon: Icons.layers_outlined,
              color: pri,
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Sub-Tabs Filter & Batch Expand/Collapse Bar (Application Theme)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Dual View Sub-Tabs matching App standard pill design
            Container(
              decoration: BoxDecoration(
                color: borderColor.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHandoverViewTabButton(
                    index: 0,
                    icon: Icons.warning_amber_rounded,
                    label: 'Pending Handover',
                    badgeCount: pendingHandoverLotsCount,
                    badgeColor: warn,
                  ),
                  const SizedBox(width: 4),
                  _buildHandoverViewTabButton(
                    index: 1,
                    icon: Icons.play_circle_outline_rounded,
                    label: 'Current Process',
                    badgeCount: totalLotsCount,
                    badgeColor: pri,
                  ),
                ],
              ),
            ),

            // Expand All / Collapse All Controls
            Container(
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: _expandAllLots,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.unfold_more_rounded, size: 15, color: pri),
                          const SizedBox(width: 5),
                          TextWidget(text: 'Expand All', fontsize: 11, fontWeight: bold, color: pri),
                        ],
                      ),
                    ),
                  ),
                  Container(width: 1, height: 16, color: borderColor),
                  InkWell(
                    onTap: _collapseAllLots,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.unfold_less_rounded, size: 15, color: secText),
                          const SizedBox(width: 5),
                          TextWidget(text: 'Collapse All', fontsize: 11, fontWeight: semiBold, color: secText),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Active Orders List
        if (filteredOrders.isEmpty)
          Container(
            padding: const EdgeInsets.all(36),
            width: double.infinity,
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _handoverViewMode == 0 ? Icons.check_circle_outline_rounded : Icons.inventory_2_outlined,
                    size: 40,
                    color: secText.withOpacity(0.6),
                  ),
                  const SizedBox(height: 12),
                  TextWidget(
                    text: _searchQuery.isNotEmpty
                        ? 'No orders match your search query.'
                        : (_handoverViewMode == 0
                            ? 'No jobs currently pending shift handover.\nAll active setups are either unstarted, in live execution, or 100% completed.'
                            : 'No active orders with defined setups found.'),
                    fontsize: bodyMedium,
                    color: secText,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          Column(
            children: filteredOrders.map((order) {
              return _buildHandoverOrderCard(order);
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildHandoverViewTabButton({
    required int index,
    required IconData icon,
    required String label,
    required int badgeCount,
    required Color badgeColor,
  }) {
    final isSelected = _handoverViewMode == index;
    return GestureDetector(
      onTap: () {
        debugPrint('[Handover Sub-Tab Switched] Selected Tab: "$label" (index: $index), Badge Count: $badgeCount');
        setState(() => _handoverViewMode = index);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? priBg : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? const [BoxShadow(color: shadowColor, blurRadius: 4)]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? (index == 0 ? warn : pri) : secText,
            ),
            const SizedBox(width: 8),
            TextWidget(
              text: label,
              fontsize: bodySmall,
              fontWeight: bold,
              color: isSelected ? pri : secText,
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? (index == 0 ? warn.withOpacity(0.15) : pri.withOpacity(0.12))
                    : borderColor.withOpacity(0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextWidget(
                text: '$badgeCount Lots',
                fontsize: 10,
                fontWeight: bold,
                color: isSelected
                    ? (index == 0 ? warn : pri)
                    : secText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHandoverKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return ProductionKpiCardWidget(
      title: title,
      value: value,
      icon: icon,
      color: color,
    );
  }

  String _formatShortTime(DateTime? dt) {
    if (dt == null) return '--:--';
    final localDt = dt.toLocal();
    final h = localDt.hour;
    final m = localDt.minute.toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final hour12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$hour12:$m $period';
  }

  String _formatIstDateTime(DateTime? dt) {
    if (dt == null) return '';
    final utc = dt.toUtc();
    final ist = utc.add(const Duration(hours: 5, minutes: 30));
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final day = ist.day;
    final monthStr = months[ist.month - 1];
    final year = ist.year;
    final h = ist.hour;
    final m = ist.minute.toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final hour12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$day $monthStr $year, $hour12:$m $period';
  }

  String _formatIstTimingRange(DateTime? startDt, DateTime? endDt, {bool isOngoing = false}) {
    if (startDt == null && endDt == null) return '—';

    DateTime? toIst(DateTime? dt) {
      if (dt == null) return null;
      return dt.toUtc().add(const Duration(hours: 5, minutes: 30));
    }

    String formatTimeOnly(DateTime ist) {
      final h = ist.hour;
      final m = ist.minute.toString().padLeft(2, '0');
      final period = h >= 12 ? 'PM' : 'AM';
      final hour12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
      return '$hour12:$m $period';
    }

    String formatFull(DateTime ist) {
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      final day = ist.day;
      final monthStr = months[ist.month - 1];
      final year = ist.year;
      return '$day $monthStr $year, ${formatTimeOnly(ist)}';
    }

    final startIst = toIst(startDt);
    final endIst = toIst(endDt);

    if (startIst != null && (isOngoing || endIst == null)) {
      return '${formatFull(startIst)} → In Progress';
    }

    if (startIst != null && endIst != null) {
      final isSameDate = startIst.year == endIst.year &&
          startIst.month == endIst.month &&
          startIst.day == endIst.day;

      if (isSameDate) {
        return '${formatFull(startIst)} → ${formatTimeOnly(endIst)}';
      } else {
        return '${formatFull(startIst)} → ${formatFull(endIst)}';
      }
    }

    if (endIst != null) {
      return formatFull(endIst);
    }

    return 'Pending start';
  }

  Widget _buildHandoverDetailBadge({
    required IconData icon,
    required String label,
    required String value,
    Color? iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor.withOpacity(0.8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: iconColor ?? pri),
          const SizedBox(width: 5),
          TextWidget(text: '$label: ', fontsize: 10, color: secText, fontWeight: semiBold),
          TextWidget(text: value, fontsize: 10.5, color: priText, fontWeight: bold),
        ],
      ),
    );
  }

  Widget _buildLotDetailsInfoStrip({
    required OrderModel order,
    required OrderItemModel item,
    ItemRequirementModel? req,
  }) {
    // Fuzzy resolve Item Requirement if not provided
    final base = _getBaseItemName(item.name).trim().toLowerCase();
    final orderBase = _getBaseItemName(order.productName).trim().toLowerCase();
    ItemRequirementModel? matchedReq = req ??
        _itemRequirementMap[base] ??
        _itemRequirementMap[orderBase] ??
        _itemRequirementMap[item.name.trim().toLowerCase()] ??
        _itemRequirementMap[order.productName.trim().toLowerCase()];
    if (matchedReq == null) {
      for (final entry in _itemRequirementMap.values) {
        final eb = _getBaseItemName(entry.itemName).trim().toLowerCase();
        if (eb == base || eb == orderBase || entry.itemName.trim().toLowerCase() == base || entry.itemName.trim().toLowerCase() == orderBase) {
          matchedReq = entry;
          break;
        }
      }
    }

    final itemSetups = item.setups.isNotEmpty
        ? item.setups
        : (matchedReq?.setups ?? _itemRequirementMap[_getBaseItemName(item.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);

    // 1. Machine
    final String machineDisplay = item.assignedMachine?.isNotEmpty == true
        ? item.assignedMachine!
        : (order.assignedMachine?.isNotEmpty == true
            ? order.assignedMachine!
            : (matchedReq?.machines.isNotEmpty == true ? matchedReq!.machines.map((m) => m.machineName).join(', ') : 'Not Assigned'));

    // 2. Raw Material (Check issued material, BOM requirement, and order specifications)
    final rawMatStr = (item.issuedMaterialName != null && item.issuedMaterialName!.isNotEmpty)
        ? item.issuedMaterialName!
        : (order.issuedMaterialName != null && order.issuedMaterialName!.isNotEmpty ? order.issuedMaterialName! : '');

    String rawMaterialDisplay = '';
    if (rawMatStr.isNotEmpty) {
      final parsed = _parseIssuedMaterial(rawMatStr);
      final name = (parsed['name'] ?? '').toString().trim();
      final cut = (parsed['cutLength'] as num?)?.toDouble() ?? 0.0;
      final unit = (parsed['unit'] ?? '').toString().trim();
      final pcs = (parsed['pieces'] as num?)?.toInt() ?? 0;

      final parts = <String>[];
      if (name.isNotEmpty) parts.add(name);
      if (cut > 0) parts.add('Cut: ${cut.toStringAsFixed(cut.truncateToDouble() == cut ? 0 : 1)}$unit');
      if (pcs > 0) parts.add('Qty: $pcs Pcs');
      rawMaterialDisplay = parts.join(' • ');
    }

    if (rawMaterialDisplay.isEmpty && matchedReq != null && matchedReq.rawMaterials.isNotEmpty) {
      rawMaterialDisplay = matchedReq.rawMaterials.map((rm) {
        final parts = <String>[];
        if (rm.materialName.isNotEmpty) parts.add(rm.materialName);
        if (rm.grade.isNotEmpty) parts.add(rm.grade);
        if (rm.size.isNotEmpty) parts.add(rm.size);
        if (rm.cutLength > 0) parts.add('Cut: ${rm.cutLength}${rm.unit}');
        return parts.join(' • ');
      }).join(' | ');
    }

    if (rawMaterialDisplay.isEmpty) {
      if (item.materialRequired.isNotEmpty) {
        rawMaterialDisplay = item.materialRequired;
        if (item.hrcRequirement.isNotEmpty) {
          rawMaterialDisplay += ' (HRC: ${item.hrcRequirement})';
        }
      }
    }

    if (rawMaterialDisplay.isEmpty) {
      rawMaterialDisplay = 'Not Specified';
    }

    int extraRmQty = 0;
    for (final s in itemSetups) {
      final sIssued = s.extraMaterialIssuedQty.toInt();
      if (sIssued > extraRmQty) {
        extraRmQty = sIssued;
      } else if (s.extraRequestedQty > extraRmQty && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
        extraRmQty = s.extraRequestedQty;
      }
    }

    if (extraRmQty > 0 && rawMaterialDisplay != 'Not Specified') {
      rawMaterialDisplay += ' (+$extraRmQty Extra RM Issued)';
    }

    // 3. Assigned Tools
    String toolsDisplay = '';
    if (matchedReq != null && matchedReq.tools.isNotEmpty) {
      toolsDisplay = matchedReq.tools.map((t) {
        final tName = t.toolName.isNotEmpty ? t.toolName : (t.toolCode.isNotEmpty ? t.toolCode : 'Tool');
        final tSize = t.size.isNotEmpty ? ' (${t.size})' : '';
        final qtyStr = t.quantityRequired > 1 ? ' x${t.quantityRequired}' : '';
        return '$tName$tSize$qtyStr';
      }).join(', ');
    }

    if (toolsDisplay.isEmpty) {
      if (item.programFileName != null && item.programFileName!.isNotEmpty) {
        toolsDisplay = 'Prog: ${item.programFileName}';
      } else if (order.programFileName != null && order.programFileName!.isNotEmpty) {
        toolsDisplay = 'Prog: ${order.programFileName}';
      } else if (item.issuedToolKitName != null && item.issuedToolKitName!.isNotEmpty) {
        toolsDisplay = item.issuedToolKitName!;
      } else {
        toolsDisplay = 'Standard Tooling';
      }
    }

    // 4. Lot Quantity Breakdown (Completed, Remaining, Good, Scrap)
    final totalLotQty = _parseRunPieces(item);
    int totalCompletedPcs = 0;
    int totalScrapPcs = 0;
    int setupSpareMax = item.spareProducedQty;
    for (int idx = 0; idx < itemSetups.length; idx++) {
      final s = itemSetups[idx];
      final avail = _getAvailableInputPiecesForSetup(itemSetups, idx, totalLotQty);
      final c = _getCompletedPiecesForSetup(s, avail);
      final sc = _getRejectedPiecesForSetup(s, avail);
      if (c > totalCompletedPcs) totalCompletedPcs = c;
      if (s.actualSpareProducedQty > setupSpareMax) setupSpareMax = s.actualSpareProducedQty;
      if (s.extraRequestedQty > setupSpareMax && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
        setupSpareMax = s.extraRequestedQty;
      }
      totalScrapPcs += sc;
    }
    final int goodQty = (totalCompletedPcs - totalScrapPcs).clamp(0, totalLotQty);
    final int remainingQty = (totalLotQty - totalCompletedPcs).clamp(0, totalLotQty);

    return LotDetailsInfoStripWidget(
      machineDisplay: machineDisplay,
      rawMaterialDisplay: rawMaterialDisplay,
      toolsDisplay: toolsDisplay,
      totalLotQty: totalLotQty,
      totalCompletedPcs: totalCompletedPcs,
      remainingQty: remainingQty,
      goodQty: goodQty,
      totalScrapPcs: totalScrapPcs,
      spareQty: setupSpareMax,
    );
  }

  Widget _buildHandoverSetupsTableHeader() {
    return const HandoverSetupsTableHeaderWidget();
  }

  bool _isValidOperator(String? name) {
    if (name == null) return false;
    final trimmed = name.trim();
    return trimmed.isNotEmpty;
  }

  String _formatOperatorDisplayName(String? name) {
    if (!_isValidOperator(name)) return 'Unassigned';
    return name!.trim();
  }

  String? _stripHandoverRemarks(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    final segments = value.split('|');
    final cleanedSegments = segments.where((seg) {
      final lower = seg.toLowerCase();
      return !lower.contains('shift handover') && !lower.contains('handover');
    }).toList();

    final cleaned = cleanedSegments.join(' | ').trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  int _getCompletedPiecesForSetup(ItemSetupRequirement s, int totalQty) {
    if (s.isScrapped) return 0;
    final scrap = _getRejectedPiecesForSetup(s, totalQty);
    if (s.completedQty > 0) return s.completedQty.clamp(0, totalQty);
    if (s.remarks != null && s.remarks!.contains('pieces:')) {
      final segs = s.remarks!.split('|');
      for (final seg in segs) {
        if (seg.startsWith('pieces:')) {
          final count = int.tryParse(seg.split(':').last);
          if (count != null) {
            if (count > 0) return count.clamp(0, totalQty);
            if (s.isCompleted) return (totalQty - scrap).clamp(0, totalQty);
            return 0;
          }
        }
      }
    }
    if (s.isCompleted) return (totalQty - scrap).clamp(0, totalQty);
    return 0;
  }

  int _getRejectedPiecesForSetup(ItemSetupRequirement s, int totalQty) {
    if (s.rejectedQty > 0) return s.rejectedQty.clamp(0, totalQty);
    if (s.remarks != null && s.remarks!.isNotEmpty) {
      if (s.remarks!.contains('scrap:')) {
        final segs = s.remarks!.split('|');
        for (final seg in segs) {
          if (seg.startsWith('scrap:')) {
            final count = int.tryParse(seg.split(':').last);
            if (count != null) return count.clamp(0, totalQty);
          }
        }
      }
      final match = RegExp(r'(\d+)\s*scrap', caseSensitive: false).firstMatch(s.remarks!);
      if (match != null) {
        final val = int.tryParse(match.group(1) ?? '');
        if (val != null && val > 0) return val.clamp(0, totalQty);
      }
    }
    return 0;
  }

  int _getAvailableInputPiecesForSetup(List<ItemSetupRequirement> setups, int setupIndex, int initialLotQty) {
    if (setupIndex <= 0 || setups.isEmpty) return initialLotQty;
    int currentAvailable = initialLotQty;
    for (int i = 0; i < setupIndex && i < setups.length; i++) {
      final s = setups[i];
      final scrap = _getRejectedPiecesForSetup(s, currentAvailable);
      final good = _getCompletedPiecesForSetup(s, currentAvailable);
      if (s.isCompleted || (good + scrap) >= currentAvailable) {
        currentAvailable = (good > 0 ? good : (currentAvailable - scrap)).clamp(0, currentAvailable);
      } else {
        currentAvailable = (currentAvailable - scrap).clamp(0, currentAvailable);
      }
    }
    return currentAvailable;
  }

  String _sanitizeRemarksText(String? remarks, {int totalQty = 0, bool isCompleted = false, bool isWip = false}) {
    if (remarks == null || remarks.trim().isEmpty) {
      if (isCompleted) return 'Completed';
      return '';
    }
    String clean = remarks.trim();
    clean = clean.replaceAll(RegExp(r'Handed over to (?:M/s )?Techno\s*Hands', caseSensitive: false), 'Handed over to Next Shift');
    clean = clean.replaceAll(RegExp(r'pending for (?:M/s )?Techno\s*Hands', caseSensitive: false), 'pending for Next Shift');
    clean = clean.replaceAll(RegExp(r'(?:M/s )?Techno\s*Hands', caseSensitive: false), 'Next Shift');

    // Convert raw "pieces:X|scrap:Y|reason:Z" format into clean human-friendly text
    if (clean.contains('pieces:')) {
      final segs = clean.split('|');
      int? pieces;
      int? scrap;
      String? reason;
      String extraNotes = '';
      for (final s in segs) {
        if (s.startsWith('pieces:')) {
          pieces = int.tryParse(s.split(':').last);
        } else if (s.startsWith('scrap:')) {
          scrap = int.tryParse(s.split(':').last);
        } else if (s.startsWith('reason:')) {
          reason = s.replaceFirst('reason:', '');
        } else if (s.isNotEmpty) {
          extraNotes += (extraNotes.isEmpty ? '' : ' • ') + s;
        }
      }

      if (pieces != null) {
        if (totalQty > 0 && pieces > totalQty) {
          pieces = totalQty;
        }
        String formatted;
        if (isCompleted || (totalQty > 0 && pieces >= totalQty)) {
          formatted = '$pieces pcs completed';
        } else if (pieces > 0 && totalQty > 0) {
          formatted = '$pieces/$totalQty pcs done (${totalQty - pieces} remaining)';
        } else if (pieces > 0) {
          formatted = '$pieces pcs completed';
        } else {
          formatted = 'Pending production';
        }

        if (scrap != null && scrap > 0) {
          formatted += ' • $scrap scrap';
          if (reason != null && reason.isNotEmpty) {
            formatted += ' ($reason)';
          }
        }
        if (extraNotes.isNotEmpty) {
          formatted += ' • $extraNotes';
        }
        return formatted;
      }
    }

    return clean;
  }

  int _parseRunPieces(OrderItemModel? item) {
    if (item == null) return 0;
    if (item.quantity > 0) return item.quantity;
    if (item.issuedMaterialName != null && item.issuedMaterialName!.isNotEmpty) {
      final parts = item.issuedMaterialName!.split('|');
      if (parts.length >= 2) {
        final piecesVal = double.tryParse(parts[1])?.toInt();
        if (piecesVal != null && piecesVal > 0 && piecesVal < 10000) return piecesVal;
      }
    }
    return item.quantity;
  }

  Widget _buildHandoverSetupTableRow({
    required OrderModel order,
    required OrderItemModel item,
    required ItemSetupRequirement s,
    required int index,
    required bool isLast,
  }) {
    final lotTotalQty = _parseRunPieces(item);
    final totalQty = _getAvailableInputPiecesForSetup(item.setups, index, lotTotalQty);
    final isWip = s.isWip || (!s.isCompleted && !s.isRunning && (s.completedQty > 0 || (s.remarks != null && (s.remarks!.contains('WIP') || s.remarks!.contains('pcs done') || s.remarks!.contains('done by')))));

    String? wipProgressStr;
    if (isWip) {
      if (s.completedQty > 0) {
        wipProgressStr = totalQty > 0 ? '${s.completedQty}/$totalQty pcs' : '${s.completedQty} pcs';
      } else if (s.remarks != null) {
        final match = RegExp(r'(\d+/\d+\s*pcs|\d+\s*pcs done|\d+/\d+)').firstMatch(s.remarks!);
        if (match != null) {
          wipProgressStr = match.group(0);
        }
      }
    }

    final rawOp = _isValidOperator(s.operatorName)
        ? s.operatorName
        : (_isValidOperator(item.assignedOperator)
            ? item.assignedOperator
            : null);
    final displayOp = _formatOperatorDisplayName(rawOp);
    final hasValidOp = _isValidOperator(rawOp);

    DateTime? effectiveStartTime = s.startTime;
    if (effectiveStartTime == null && s.endTime != null) {
      final dur = (s.durationSeconds ?? 0) > 0 ? s.durationSeconds! : 0;
      effectiveStartTime = dur > 0 ? s.endTime!.subtract(Duration(seconds: dur)) : s.endTime;
    }

    Color rowBg;
    if (s.isRunning) {
      rowBg = warn.withOpacity(0.08);
    } else if (s.isCompleted) {
      rowBg = success.withOpacity(0.04);
    } else if (isWip) {
      rowBg = const Color(0xFFFFFBEB);
    } else {
      rowBg = index.isEven ? Colors.white : secBg.withOpacity(0.35);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: rowBg,
        border: Border(bottom: BorderSide(color: borderColor.withOpacity(isLast ? 0.0 : 0.6))),
      ),
      child: Row(
        children: [
          // Sequence badge
          SizedBox(
            width: 88,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                decoration: BoxDecoration(
                  color: s.isCompleted
                      ? success.withOpacity(0.12)
                      : (s.isRunning ? warn.withOpacity(0.15) : (isWip ? const Color(0xFFF59E0B).withOpacity(0.15) : pri.withOpacity(0.1))),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: s.isCompleted
                        ? success.withOpacity(0.35)
                        : (s.isRunning ? warn.withOpacity(0.35) : (isWip ? const Color(0xFFF59E0B).withOpacity(0.45) : pri.withOpacity(0.25))),
                  ),
                ),
                child: TextWidget(
                  text: 'Setup ${s.setupNumber}',
                  fontsize: 12,
                  fontWeight: bold,
                  color: s.isCompleted
                      ? success
                      : (s.isRunning ? warn : (isWip ? const Color(0xFFD97706) : pri)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Setup Name & Program File
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextWidget(
                  text: s.setupName.isNotEmpty ? s.setupName : 'Standard Operation #${s.setupNumber}',
                  fontsize: 13.5,
                  fontWeight: bold,
                  color: priText,
                ),
                if (item.programFileName != null && item.programFileName!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: TextWidget(
                      text: 'NC: ${item.programFileName}',
                      fontsize: 11.5,
                      color: secText,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Status Badge
          SizedBox(
            width: 135,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                decoration: BoxDecoration(
                  color: s.isCompleted
                      ? success.withOpacity(0.12)
                      : (s.isRunning
                          ? warn.withOpacity(0.15)
                          : (isWip ? const Color(0xFFFEF3C7) : Colors.grey.withOpacity(0.15))),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: s.isCompleted
                        ? success.withOpacity(0.35)
                        : (s.isRunning
                            ? warn.withOpacity(0.35)
                            : (isWip ? const Color(0xFFF59E0B).withOpacity(0.5) : borderColor)),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      s.isCompleted
                          ? Icons.check_circle_rounded
                          : (s.isRunning
                              ? Icons.timer_outlined
                              : (isWip ? Icons.timelapse_rounded : Icons.pending_outlined)),
                      size: 13.5,
                      color: s.isCompleted
                          ? success
                          : (s.isRunning ? warn : (isWip ? const Color(0xFFD97706) : secText)),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: TextWidget(
                        text: s.isCompleted
                            ? 'COMPLETED'
                            : (s.isRunning
                                ? 'RUNNING'
                                : (isWip ? (wipProgressStr != null ? 'PARTIAL ($wipProgressStr)' : 'PARTIALLY DONE') : 'PENDING')),
                        fontsize: 10.5,
                        fontWeight: bold,
                        color: s.isCompleted
                            ? success
                            : (s.isRunning ? warn : (isWip ? const Color(0xFFD97706) : secText)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(width: 10),

          // Timings
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (s.isCompleted || (s.endTime != null && !s.isRunning)) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.schedule_rounded, size: 14, color: success),
                      const SizedBox(width: 5),
                      Flexible(
                        child: TextWidget(
                          text: _formatIstTimingRange(effectiveStartTime ?? s.startTime, s.endTime),
                          fontsize: 11.5,
                          fontWeight: semiBold,
                          color: priText,
                        ),
                      ),
                    ],
                  ),
                ] else if (s.isRunning || isWip || s.startTime != null || effectiveStartTime != null) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(s.isRunning ? Icons.play_circle_fill_rounded : Icons.history_toggle_off_rounded,
                          size: 14,
                          color: s.isRunning ? warn : const Color(0xFFD97706)),
                      const SizedBox(width: 5),
                      Flexible(
                        child: TextWidget(
                          text: _formatIstTimingRange(effectiveStartTime ?? s.startTime, s.endTime, isOngoing: true),
                          fontsize: 11.5,
                          fontWeight: bold,
                          color: s.isRunning ? warn : const Color(0xFFD97706),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  TextWidget(
                    text: 'Pending start',
                    fontsize: 12.5,
                    color: hintColor,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Cycle Time / Duration
          SizedBox(
            width: 110,
            child: Center(
              child: s.isRunning
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: warn.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.timer_outlined, size: 13, color: warn),
                          const SizedBox(width: 4),
                          TextWidget(
                            text: s.formattedDuration,
                            fontsize: 12.5,
                            fontWeight: bold,
                            color: warn,
                          ),
                        ],
                      ),
                    )
                  : TextWidget(
                      text: (s.isCompleted || (isWip && s.formattedDuration != '--:--' && s.formattedDuration != '00:00')) ? s.formattedDuration : '--:--',
                      fontsize: 12.5,
                      fontWeight: (s.isCompleted || isWip) ? bold : normal,
                      color: s.isCompleted ? success : (isWip ? const Color(0xFFD97706) : hintColor),
                    ),
            ),
          ),
          const SizedBox(width: 10),

          // Remarks / Notes (Full text display without truncation)
          Expanded(
            flex: 4,
            child: s.remarks?.isNotEmpty == true
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(Icons.notes_rounded, size: 14, color: secText),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextWidget(
                          text: _sanitizeRemarksText(
                            s.remarks,
                            totalQty: totalQty,
                            isCompleted: s.isCompleted,
                            isWip: isWip,
                          ),
                          fontsize: 12,
                          color: priText,
                          fontWeight: medium,
                        ),
                      ),
                    ],
                  )
                : TextWidget(text: '—', fontsize: 12.5, color: hintColor),
          ),
        ],
      ),
    );
  }

  Widget _buildHandoverOrderCard(OrderModel order) {
    final allRawItems = order.items.isNotEmpty
        ? order.items
        : [
            OrderItemModel(
              name: order.productName,
              rate: 0.0,
              quantity: order.quantity,
              amount: 0.0,
              materialRequired: '',
              hrcRequirement: '',
              assignedOperator: order.assignedOperator,
              assignedMachine: order.assignedMachine,
            )
          ];

    final lotsBaseNames = allRawItems.where((i) => i.name.contains('Lot#')).map((i) => _getBaseItemName(i.name)).toSet();
    final rawItems = allRawItems.where((it) {
      if (!it.name.contains('Lot#') && lotsBaseNames.contains(_getBaseItemName(it.name))) return false;
      return true;
    }).toList();

    // Compute TRUE overall order stats across ALL raw items
    final List<ItemSetupRequirement> orderAllSetups = [];
    int orderTotalQty = 0;
    int orderIncompleteLotsCount = 0;
    String? outgoingOperator;
    DateTime? lastCompletedTime;
    String? lastCompletedSetupName;

    for (final it in rawItems) {
      orderTotalQty += (it.quantity > 0 ? it.quantity : 1);
      final sList = it.setups.isNotEmpty
          ? it.setups
          : (_itemRequirementMap[_getBaseItemName(it.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);
      orderAllSetups.addAll(sList);
      final c = sList.where((s) => s.isCompleted).length;
      final r = sList.where((s) => s.isRunning).length;
      final p = sList.where((s) => s.isPending).length;
      if ((c > 0 || r > 0) && p > 0) {
        orderIncompleteLotsCount++;
      }
      for (final s in sList) {
        if (s.isCompleted) {
          if (s.operatorName != null && s.operatorName!.isNotEmpty) {
            outgoingOperator = s.operatorName;
          }
          lastCompletedTime = s.endTime ?? s.startTime;
          lastCompletedSetupName = s.setupName.isNotEmpty ? s.setupName : 'Setup #${s.setupNumber}';
        }
      }
    }

    final int orderTotalSetups = orderAllSetups.length;
    final int orderDoneSetups = orderAllSetups.where((s) => s.isCompleted).length;
    final int orderPendingSetups = orderAllSetups.where((s) => s.isPending).length;
    outgoingOperator ??= 'Unassigned';

    final assignedMachine = order.assignedMachine?.isNotEmpty == true
        ? order.assignedMachine!
        : (rawItems.first.assignedMachine?.isNotEmpty == true ? rawItems.first.assignedMachine! : 'Not Assigned');

    final itemsToDisplay = rawItems.where((item) {
      final isItemClosed = item.productionStatus == 'done' ||
          item.productionStatus == 'qc' ||
          item.productionStatus == 'qc_passed' ||
          item.productionStatus == 'completed' ||
          item.productionStatus == 'dispatched';
      if (isItemClosed) return false;

      final itemSetups = item.setups.isNotEmpty
          ? item.setups
          : (_itemRequirementMap[_getBaseItemName(item.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);
      if (itemSetups.isEmpty) return false;
      final c = itemSetups.where((s) => s.isCompleted).length;

      final hasValidOp = _isValidOperator(item.assignedOperator) ||
          itemSetups.any((s) => _isValidOperator(s.operatorName));

      final hasPendingHandoverFlag = item.isHandoverPending == true || item.handoverStatus == 'pending';
      final isPendingHandoverItem = c < itemSetups.length && hasPendingHandoverFlag;

      if (_handoverViewMode == 0) {
        return isPendingHandoverItem;
      } else {
        return hasValidOp && !isPendingHandoverItem;
      }
    }).toList();

    if (itemsToDisplay.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar with Clean Order Strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: secBg.withOpacity(0.45),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: pri,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: TextWidget(
                          text: order.orderId,
                          fontsize: 11.5,
                          fontWeight: bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: TextWidget(
                          text: order.productName,
                          fontsize: 13.5,
                          fontWeight: bold,
                          color: priText,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: borderColor),
                        ),
                        child: TextWidget(
                          text: 'CLIENT: ${order.customerName.toUpperCase()}',
                          fontsize: 10,
                          fontWeight: semiBold,
                          color: secText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Items & Setups Breakdown
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: itemsToDisplay.map((item) {
              final itemSetups = item.setups.isNotEmpty
                  ? item.setups
                  : (_itemRequirementMap[_getBaseItemName(item.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);

              if (itemSetups.isEmpty) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: priBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: secText),
                      const SizedBox(width: 8),
                      TextWidget(
                        text: 'No product setups defined for "${item.name}". Configure setups in Item Requirement Master.',
                        fontsize: 11.5,
                        color: secText,
                      ),
                    ],
                  ),
                );
              }

              final itemCompleted = itemSetups.where((s) => s.isCompleted).length;
              final itemRunning = itemSetups.where((s) => s.isRunning).length;
              final itemWip = itemSetups.where((s) => s.isWip || (!s.isCompleted && !s.isRunning && (s.completedQty > 0 || (s.remarks != null && (s.remarks!.contains('WIP') || s.remarks!.contains('pcs done')))))).length;
              final itemPending = itemSetups.where((s) => !s.isCompleted && !s.isRunning && !s.isWip && s.completedQty == 0 && (s.remarks == null || (!s.remarks!.contains('WIP') && !s.remarks!.contains('pcs done')))).length;
              final itemTotal = itemSetups.length;
              final itemPercent = itemTotal > 0 ? ((itemCompleted + (itemWip > 0 ? 0.5 * itemWip : 0.0)) / itemTotal).clamp(0.0, 1.0) : 0.0;
              final hasUnassignedRemaining = !_isValidOperator(item.assignedOperator) || itemSetups.any((s) => !s.isCompleted && !_isValidOperator(s.operatorName));
              final isPendingHandover = (itemCompleted > 0 || itemRunning > 0 || itemWip > 0) && (itemPending > 0 || itemWip > 0) && hasUnassignedRemaining;

              String? effectiveLotOp;
              for (final s in itemSetups.reversed) {
                if (_isValidOperator(s.operatorName)) {
                  effectiveLotOp = s.operatorName;
                  break;
                }
              }
              if (!_isValidOperator(effectiveLotOp) && _isValidOperator(item.assignedOperator)) {
                effectiveLotOp = item.assignedOperator;
              }
              // Do not fall back to the entire order operator here. Each lot must keep
              // its own operator assignment; otherwise all lots show the same operator.

              final lotKey = '${order.orderId}_${item.name}';
              final isExpanded = _isLotExpanded(lotKey, isPendingHandover);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                  boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 4, offset: Offset(0, 1))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Item Title & Progress Bar (Clickable for Expand / Collapse)
                    InkWell(
                      onTap: () => _toggleLotExpansion(lotKey, isPendingHandover),
                      borderRadius: BorderRadius.vertical(top: const Radius.circular(10), bottom: isExpanded ? Radius.zero : const Radius.circular(10)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: secBg.withOpacity(0.4),
                          borderRadius: BorderRadius.vertical(top: const Radius.circular(10), bottom: isExpanded ? Radius.zero : const Radius.circular(10)),
                          border: isExpanded ? Border(bottom: BorderSide(color: borderColor)) : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 10,
                                runSpacing: 6,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.layers_outlined, size: 18, color: pri),
                                      const SizedBox(width: 6),
                                      TextWidget(
                                        text: 'PART / ITEM: ${item.name}',
                                        fontsize: 14.5,
                                        fontWeight: bold,
                                        color: priText,
                                      ),
                                      Builder(
                                        builder: (context) {
                                          int itemSpareQty = item.spareProducedQty;
                                          for (final s in item.setups) {
                                            if (s.actualSpareProducedQty > itemSpareQty) itemSpareQty = s.actualSpareProducedQty;
                                            if (s.extraRequestedQty > itemSpareQty && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
                                              itemSpareQty = s.extraRequestedQty;
                                            }
                                          }
                                          if (itemSpareQty > 0) {
                                            return Padding(
                                              padding: const EdgeInsets.only(left: 6),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: Colors.purple.shade50,
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(color: Colors.purple.shade200),
                                                ),
                                                child: TextWidget(
                                                  text: '+$itemSpareQty Spare Pcs',
                                                  fontsize: 11,
                                                  fontWeight: bold,
                                                  color: Colors.purple.shade800,
                                                ),
                                              ),
                                            );
                                          }
                                          return const SizedBox.shrink();
                                        },
                                      ),
                                      if (item.quantity > 0) ...[
                                        const SizedBox(width: 6),
                                        TextWidget(
                                          text: '(Qty: ${item.quantity} Nos)',
                                          fontsize: 13,
                                          color: secText,
                                        ),
                                      ],
                                    ],
                                  ),
                                  // Lot Assigned Operator (Fallback to setup operator or Unassigned)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.person_outline, size: 15, color: _isValidOperator(effectiveLotOp) ? pri : hintColor),
                                      const SizedBox(width: 4),
                                      TextWidget(
                                        text: _handoverViewMode == 0
                                            ? 'Lot Op: ${_formatOperatorDisplayName(effectiveLotOp)}'
                                            : 'Operator: ${_formatOperatorDisplayName(effectiveLotOp)}',
                                        fontsize: 12.5,
                                        fontWeight: bold,
                                        color: _isValidOperator(effectiveLotOp) ? priText : hintColor,
                                      ),
                                    ],
                                  ),
                                  // Incomplete Shift Badge (ONLY shown in Pending Handover Tab)
                                  if (isPendingHandover && _handoverViewMode == 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: warn.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(color: warn.withOpacity(0.35)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(width: 6, height: 6, decoration: BoxDecoration(color: warn, shape: BoxShape.circle)),
                                          const SizedBox(width: 5),
                                          TextWidget(
                                            text: 'HANDOVER PENDING',
                                            fontsize: 10.5,
                                            fontWeight: bold,
                                            color: warn,
                                          ),
                                        ],
                                      ),
                                    ),
                                  // Setups Done Badge (Waiting for Return Tools & QC Submit)
                                  if (itemCompleted == itemTotal && itemTotal > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: success.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(color: success.withOpacity(0.35)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(width: 6, height: 6, decoration: BoxDecoration(color: success, shape: BoxShape.circle)),
                                          const SizedBox(width: 5),
                                          TextWidget(
                                            text: 'SETUPS DONE • READY TO SUBMIT',
                                            fontsize: 10.5,
                                            fontWeight: bold,
                                            color: success,
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextWidget(
                                  text: itemWip > 0
                                      ? '$itemCompleted of $itemTotal Setups Done • $itemWip Partial WIP (${(itemPercent * 100).toInt()}%)'
                                      : '$itemCompleted of $itemTotal Setups Done (${(itemPercent * 100).toInt()}%)',
                                  fontsize: 13,
                                  fontWeight: bold,
                                  color: itemCompleted == itemTotal && itemTotal > 0
                                      ? success
                                      : (isPendingHandover ? (itemWip > 0 ? const Color(0xFFD97706) : pri) : secText),
                                ),
                                if (itemCompleted < itemTotal && _handoverViewMode == 0) ...[
                                  const SizedBox(width: 10),
                                  ElevatedButton.icon(
                                    onPressed: () => _showShiftHandoverDialog(order, specificItem: item),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: pri,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    icon: const Icon(Icons.swap_horiz_rounded, size: 15, color: Colors.white),
                                    label: TextWidget(
                                      text: (item.assignedOperator?.isNotEmpty == true)
                                          ? 'Reassign Lot Operator'
                                          : 'Assign Operator',
                                      fontsize: 12,
                                      fontWeight: bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 10),
                                // Expand / Collapse Chevron
                                Icon(
                                  isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                  size: 22,
                                  color: priText,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                      // Setups Data Table (Visible only when expanded)
                      if (isExpanded)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final bool needsHScroll = constraints.maxWidth < 920;
                            final tableWidget = Container(
                              width: needsHScroll ? 920 : double.infinity,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Lot Metadata Strip (Machine, Raw Material, Tools)
                                  _buildLotDetailsInfoStrip(
                                    order: order,
                                    item: item,
                                    req: _itemRequirementMap[_getBaseItemName(item.name).toLowerCase()],
                                  ),
                                  // Pinned Header
                                  _buildHandoverSetupsTableHeader(),
                                  // Body Rows
                                  if (itemSetups.length <= 5)
                                    Column(
                                      children: [
                                        for (int i = 0; i < itemSetups.length; i++)
                                          _buildHandoverSetupTableRow(
                                            order: order,
                                            item: item,
                                            s: itemSetups[i],
                                            index: i,
                                            isLast: i == itemSetups.length - 1,
                                          ),
                                      ],
                                    )
                                  else
                                    _ScrollableSetupsBox(
                                      maxHeight: 340,
                                      showScrollbar: true,
                                      child: Column(
                                        children: [
                                          for (int i = 0; i < itemSetups.length; i++)
                                            _buildHandoverSetupTableRow(
                                              order: order,
                                              item: item,
                                              s: itemSetups[i],
                                              index: i,
                                              isLast: i == itemSetups.length - 1,
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            );

                            if (needsHScroll) {
                              return SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: tableWidget,
                              );
                            }
                            return tableWidget;
                          },
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  // ── SHIFT HANDOVER DIALOG (PROGRAMMER / MANAGER ACTION) ────────────────────
  void _showShiftHandoverDialog(
    OrderModel order, {
    OrderItemModel? specificItem,
    ItemSetupRequirement? specificSetup,
  }) {
    final activeItem = specificItem ?? (order.items.isNotEmpty ? order.items.first : null);
    final itemSetups = activeItem != null
        ? (activeItem.setups.isNotEmpty
            ? activeItem.setups
            : (_itemRequirementMap[_getBaseItemName(activeItem.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]))
        : (_itemRequirementMap[_getBaseItemName(order.productName).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);

    final totalQty = activeItem?.quantity != null && activeItem!.quantity > 0 ? activeItem.quantity : 1;
    final completedCount = itemSetups.where((s) => s.isCompleted || (s.completedQty + s.rejectedQty) >= totalQty).length;
    final inProgressCount = itemSetups.where((s) => !s.isCompleted && s.completedQty > 0 && (s.completedQty + s.rejectedQty) < totalQty).length;
    final pendingCount = (itemSetups.length - completedCount - inProgressCount).clamp(0, itemSetups.length);

    final isSingleSetup = specificSetup != null;

    final currentMachineName = (activeItem?.assignedMachine?.isNotEmpty == true)
        ? activeItem!.assignedMachine
        : (order.assignedMachine?.isNotEmpty == true ? order.assignedMachine : null);

    String? selectedMachineName = currentMachineName;

    // Collect available machine names
    final availableMachinesList = <String>[];
    if (_allMachines.isNotEmpty) {
      for (final m in _allMachines) {
        if (m.name.isNotEmpty && !availableMachinesList.contains(m.name)) {
          availableMachinesList.add(m.name);
        }
      }
    }
    for (final m in _machines) {
      if (!availableMachinesList.contains(m)) {
        availableMachinesList.add(m);
      }
    }
    if (selectedMachineName != null && selectedMachineName.isNotEmpty && !availableMachinesList.contains(selectedMachineName)) {
      availableMachinesList.add(selectedMachineName);
    }

    final validOps = _operators.where((op) {
      return op.name.trim().isNotEmpty;
    }).toList();

    // IMPORTANT: do not auto-pick the first employee as the handover operator.
    // If no operator was explicitly selected, the dialog must stay empty and
    // require a real choice from the operator list.
    // Lot/setup reassignment must not inherit the order's previous operator.
    // If no operator is explicitly selected for this lot/setup, keep the dialog empty.
    String? selectedOperatorName = specificSetup?.operatorName ?? activeItem?.assignedOperator;
    final hasRealSelectedOperator = selectedOperatorName != null &&
        selectedOperatorName.trim().isNotEmpty &&
        validOps.any((op) => op.name.toLowerCase().trim() == selectedOperatorName!.toLowerCase().trim());
    if (!hasRealSelectedOperator) {
      selectedOperatorName = null;
    }

    final notesCtrl = TextEditingController(text: specificSetup?.remarks ?? '');
    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            backgroundColor: Colors.white,
            child: Container(
              width: 520,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dialog Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: pri.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.swap_horiz_rounded, size: 20, color: pri),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(
                                text: isSingleSetup
                                    ? 'Assign / Handover Setup #${specificSetup.setupNumber}'
                                    : (specificItem != null
                                        ? 'Assign Operator to Lot (${activeItem?.name})'
                                        : 'Shift Handover & Assign Operator'),
                                fontsize: bodyLarge,
                                fontWeight: bold,
                                color: priText,
                              ),
                              TextWidget(
                                text: isSingleSetup
                                    ? 'Order: ${order.orderId} • Setup: ${specificSetup.setupName.isNotEmpty ? specificSetup.setupName : "Op #${specificSetup.setupNumber}"}'
                                    : 'Order: ${order.orderId} • Part / Lot: ${activeItem?.name ?? order.productName}',
                                fontsize: 10.5,
                                color: secText,
                              ),
                            ],
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: isSaving ? null : () => Navigator.of(dialogCtx).pop(),
                        icon: const Icon(Icons.close, size: 18),
                        splashRadius: 18,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Status Box
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            TextWidget(
                              text: isSingleSetup ? 'Current Setup Op' : (specificItem != null ? 'Current Lot Op' : 'Current Order Op'),
                              fontsize: 10,
                              color: secText,
                            ),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: (isSingleSetup && _isValidOperator(specificSetup.operatorName))
                                  ? specificSetup.operatorName!
                                  : (_isValidOperator(activeItem?.assignedOperator)
                                      ? activeItem!.assignedOperator!
                                      : 'Unassigned'),
                              fontsize: 11.5,
                              fontWeight: bold,
                              color: priText,
                            ),
                          ],
                        ),
                        Container(width: 1, height: 28, color: borderColor),
                        Column(
                          children: [
                            TextWidget(text: 'Current Machine', fontsize: 10, color: secText),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: currentMachineName?.isNotEmpty == true ? currentMachineName! : 'Not Assigned',
                              fontsize: 11.5,
                              fontWeight: bold,
                              color: currentMachineName?.isNotEmpty == true ? priText : hintColor,
                            ),
                          ],
                        ),
                        Container(width: 1, height: 28, color: borderColor),
                        Column(
                          children: [
                            TextWidget(text: 'Setups Done', fontsize: 10, color: success),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: inProgressCount > 0
                                  ? '$completedCount / ${itemSetups.length} (+$inProgressCount WIP)'
                                  : '$completedCount / ${itemSetups.length}',
                              fontsize: 11.5,
                              fontWeight: bold,
                              color: success,
                            ),
                          ],
                        ),
                        Container(width: 1, height: 28, color: borderColor),
                        Column(
                          children: [
                            TextWidget(text: 'Pending', fontsize: 10, color: warn),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: '$pendingCount Setups',
                              fontsize: 11.5,
                              fontWeight: bold,
                              color: warn,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Next Operator Dropdown
                  TextWidget(
                    text: isSingleSetup ? 'Select Operator for Setup *' : 'Select Next Shift Operator *',
                    fontsize: 11,
                    fontWeight: bold,
                    color: priText,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: selectedOperatorName,
                        hint: TextWidget(text: 'Select operator from list...', fontsize: 12, color: hintColor),
                        items: _operators.map((op) {
                          return DropdownMenuItem<String>(
                            value: op.name,
                            child: Row(
                              children: [
                                Icon(Icons.person_outline, size: 14, color: pri),
                                const SizedBox(width: 8),
                                TextWidget(
                                  text: '${op.name} (${op.displayCode})',
                                  fontsize: 12,
                                  color: priText,
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: isSaving ? null : (val) {
                          setDialogState(() {
                            selectedOperatorName = val;
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Reassign / Change Machine Dropdown
                  TextWidget(
                    text: 'Assigned Machine (Change / Reassign Machine)',
                    fontsize: 11,
                    fontWeight: bold,
                    color: priText,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: selectedMachineName,
                        hint: TextWidget(text: 'Select machine to assign...', fontsize: 12, color: hintColor),
                        items: availableMachinesList.map((mName) {
                          return DropdownMenuItem<String>(
                            value: mName,
                            child: Row(
                              children: [
                                Icon(Icons.precision_manufacturing_outlined, size: 14, color: pri),
                                const SizedBox(width: 8),
                                TextWidget(
                                  text: mName,
                                  fontsize: 12,
                                  color: priText,
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: isSaving ? null : (val) {
                          setDialogState(() {
                            selectedMachineName = val;
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Handover Notes / Instructions
                  TextWidget(
                    text: 'Handover Instructions / Remarks (Optional)',
                    fontsize: 11,
                    fontWeight: bold,
                    color: priText,
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: notesCtrl,
                    enabled: !isSaving,
                    maxLines: 2,
                    style: TextStyle(fontSize: 12, color: priText),
                    decoration: InputDecoration(
                      hintText: 'e.g. Setups 1 & 2 completed by Shift 1, machine cleaned, ready for Setup 3.',
                      hintStyle: TextStyle(fontSize: 11, color: hintColor),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri)),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Action Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: isSaving ? null : () => Navigator.of(dialogCtx).pop(),
                        child: TextWidget(text: 'Cancel', fontsize: 12, color: secText),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: isSaving ? null : () async {
                          if (selectedOperatorName == null || selectedOperatorName!.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const TextWidget(text: 'Please select an operator for the handover.', color: Colors.white),
                                backgroundColor: error,
                              ),
                            );
                            return;
                          }

                          setDialogState(() => isSaving = true);
                          final opName = selectedOperatorName!.trim();
                          final notes = notesCtrl.text.trim();

                          try {
                            final mutableItems = order.items.isNotEmpty
                                ? List<OrderItemModel>.from(order.items)
                                : [
                                    OrderItemModel(
                                      name: order.productName,
                                      rate: 0.0,
                                      quantity: order.quantity,
                                      amount: 0.0,
                                      materialRequired: '',
                                      hrcRequirement: '',
                                      assignedOperator: opName,
                                      assignedMachine: selectedMachineName ?? order.assignedMachine,
                                    )
                                  ];

                            final updatedItems = mutableItems.map((it) {
                              if (activeItem != null && it.name != activeItem.name) {
                                return it;
                              }

                              final currentSetups = it.setups.isNotEmpty
                                  ? List<ItemSetupRequirement>.from(it.setups)
                                  : List<ItemSetupRequirement>.from(
                                      _itemRequirementMap[_getBaseItemName(it.name).toLowerCase()]?.setups ?? [],
                                    );

                              final updatedSetups = currentSetups.map((s) {
                                if (isSingleSetup) {
                                  if (s.setupNumber == specificSetup.setupNumber) {
                                    return s.copyWith(
                                      operatorName: opName,
                                      remarks: notes.isNotEmpty ? notes : _stripHandoverRemarks(s.remarks),
                                    );
                                  }
                                  return s;
                                } else {
                                  if (!s.isCompleted) {
                                    return s.copyWith(
                                      operatorName: opName,
                                      remarks: notes.isNotEmpty ? notes : _stripHandoverRemarks(s.remarks),
                                    );
                                  }
                                  return s;
                                }
                              }).toList();

                              return it.copyWith(
                                assignedOperator: isSingleSetup ? (it.assignedOperator ?? opName) : opName,
                                assignedMachine: selectedMachineName ?? it.assignedMachine,
                                setups: updatedSetups,
                                productionStatus: 'shop_floor',
                                isHandoverPending: false,
                                handoverStatus: 'none',
                              );
                            }).toList();

                            final refreshedRemarks = _stripHandoverRemarks(order.remarks);
                            final updatedOrder = order.copyWith(
                              assignedOperator: (specificItem == null && specificSetup == null) ? opName : order.assignedOperator,
                              assignedMachine: specificItem == null && specificSetup == null
                                  ? (selectedMachineName ?? order.assignedMachine)
                                  : order.assignedMachine,
                              items: updatedItems,
                              remarks: notes.isNotEmpty ? notes : refreshedRemarks,
                            );

                            await OrderService.updateOrder(updatedOrder);

                            if (mounted) {
                              Navigator.of(dialogCtx).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: TextWidget(
                                    text: isSingleSetup
                                        ? 'Setup #${specificSetup.setupNumber} assigned to $opName for Order ${order.orderId}'
                                        : 'Shift successfully handed over to $opName for Order ${order.orderId}',
                                    color: Colors.white,
                                  ),
                                  backgroundColor: success,
                                  duration: const Duration(seconds: 3),
                                ),
                              );
                              await _loadPlanningData();
                            }
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: TextWidget(text: 'Failed to complete handover: $e', color: Colors.white),
                                  backgroundColor: error,
                                ),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: pri,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: isSaving
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.check_rounded, size: 16, color: Colors.white),
                        label: TextWidget(
                          text: isSaving
                              ? 'Saving Assignment...'
                              : (isSingleSetup ? 'Confirm Assignment for Setup #${specificSetup.setupNumber}' : 'Confirm Handover & Assign Operator'),
                          fontsize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ─── PRODUCTION HISTORY TAB ─────────────────────────────────────────────
  Widget _buildProductionHistoryTab() {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    Widget buildOrderList() {
      final filteredHistory = _searchQuery.isEmpty 
        ? _historyOrders 
        : _historyOrders.where((o) => 
            o.orderId.toLowerCase().contains(_searchQuery) ||
            o.customerName.toLowerCase().contains(_searchQuery) ||
            o.productName.toLowerCase().contains(_searchQuery) ||
            o.items.any((i) => i.name.toLowerCase().contains(_searchQuery))
          ).toList();

      if (filteredHistory.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(32),
          width: double.infinity,
          decoration: BoxDecoration(color: priBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: borderColor)),
          child: Center(child: TextWidget(text: _searchQuery.isNotEmpty ? 'No history matches your search.' : 'No production history yet.', fontsize: bodyMedium, color: secText)),
        );
      }

      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: filteredHistory.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, idx) {
          final o = filteredHistory[idx];
          final isSel = _selectedHistoryOrder?.orderId == o.orderId;

          final lineItems = o.items.isNotEmpty
              ? o.items
              : [OrderItemModel(name: o.productName, rate: 0, quantity: o.quantity, amount: 0, assignedMachine: o.assignedMachine, assignedOperator: o.assignedOperator, productionStatus: o.currentStep >= 20 ? 'done' : 'in_progress')];

          final totalPlannedQty = lineItems.fold(0, (s, i) => s + _parseRunPieces(i));
          final totalProducedQty = lineItems.fold(0, (s, i) => s + (_getItemProductionMetrics(i, o)['produced'] as int));
          final double qtyProgress = totalPlannedQty > 0 ? (totalProducedQty / totalPlannedQty).clamp(0.0, 1.0) : 0.0;
          final double progress = qtyProgress > 0 ? qtyProgress : _calculateOrderHistoryProgress(o);
          final stageInfo = _getEffectiveOrderHistoryStage(o);

          return InkWell(
            onTap: () {
              if (isMobile) {
                _showHistoryDetailsDialog(o);
              } else {
                setState(() {
                  _selectedHistoryOrder = isSel ? null : o;
                });
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isSel ? pri.withOpacity(0.06) : priBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isSel ? pri : borderColor, width: isSel ? 1.8 : 1.0),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: TextWidget(text: '${o.orderId} - ${o.productName}', fontsize: bodySmall, fontWeight: bold, color: pri, oflow: TextOverflow.ellipsis)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: (stageInfo['color'] as Color).withOpacity(0.12), borderRadius: BorderRadius.circular(6)),
                        child: TextWidget(text: stageInfo['label'], fontsize: 9, fontWeight: bold, color: stageInfo['color']),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  TextWidget(text: o.customerName, fontsize: bodySmall, fontWeight: medium, color: priText),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextWidget(text: '$totalProducedQty of $totalPlannedQty units  •  ${lineItems.length} Product${lineItems.length > 1 ? 's' : ''}', fontsize: 10, color: secText),
                      if (isMobile)
                        Icon(Icons.chevron_right_rounded, color: secText, size: 18),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                            backgroundColor: borderColor,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              progress >= 1.0 ? success : progress > 0 ? sec : hintColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextWidget(text: '${(progress * 100).toInt()}%', fontsize: 10, fontWeight: bold, color: secText),
                    ],
                  ),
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
          TextWidget(text: 'Production History', fontsize: titleMedium, fontWeight: bold, color: priText),
          const SizedBox(height: 4),
          TextWidget(text: 'Tap an order to view details.', fontsize: bodySmall, color: secText),
          const SizedBox(height: 16),
          buildOrderList(),
        ],
      );
    }

    // Desktop: two-column Row (flex 2 for list, flex 5 for detail panel)
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // LEFT: Order list
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(text: 'Production History', fontsize: titleMedium, fontWeight: bold, color: priText),
              const SizedBox(height: 4),
              TextWidget(text: 'All orders that have passed through production. Click to view details.', fontsize: bodySmall, color: secText),
              const SizedBox(height: 16),
              buildOrderList(),
            ],
          ),
        ),
        const SizedBox(width: 20),
        // RIGHT: Detail panel
        Expanded(
          flex: 5,
          child: _selectedHistoryOrder == null
              ? Container(
                  padding: const EdgeInsets.all(40),
                  decoration: BoxDecoration(color: priBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: borderColor)),
                  child: Center(
                    child: Column(children: [
                      Icon(Icons.history_rounded, size: 48, color: pri.withOpacity(0.25)),
                      const SizedBox(height: 16),
                      TextWidget(text: 'Select an order to view production details.', fontsize: bodyMedium, color: secText),
                    ]),
                  ),
                )
              : _buildHistoryDetailPanel(_selectedHistoryOrder!),
        ),
      ],
    );
  }

  void _showSetupExecutionLogsModal(
    BuildContext context,
    ItemSetupRequirement setup,
    List<dynamic> setupHistoryLogs,
    OrderItemModel item,
    OrderModel order,
  ) {
    showDialog(
      context: context,
      builder: (ctx) {
        final sName = setup.setupName.isNotEmpty ? setup.setupName : 'Setup ${setup.setupNumber}';

        return Dialog(
          backgroundColor: priBg,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700, maxHeight: 750),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Top Header Bar ──
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                  decoration: BoxDecoration(
                    color: Colors.purple.shade50,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                    border: Border(bottom: BorderSide(color: Colors.purple.shade100)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade100,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.history_edu_rounded, color: Colors.purple.shade800, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              text: 'Setup Execution & Handover History',
                              fontsize: bodyMedium,
                              fontWeight: bold,
                              color: Colors.purple.shade900,
                            ),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: 'Order #${order.orderId} • ${item.name} • Setup ${setup.setupNumber} ($sName)',
                              fontsize: 11,
                              color: secText,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        color: secText,
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),

                // ── Scrollable History List ──
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Summary Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: 'Current Setup Status', fontsize: 10.5, color: secText),
                                  const SizedBox(height: 3),
                                  TextWidget(
                                    text: setup.isCompleted
                                        ? 'Completed'
                                        : (setup.isRunning ? 'In Progress' : 'Pending'),
                                    fontsize: bodySmall,
                                    fontWeight: bold,
                                    color: setup.isCompleted ? success : (setup.isRunning ? warn : priText),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  TextWidget(text: 'Total Log Entries', fontsize: 10.5, color: secText),
                                  const SizedBox(height: 3),
                                  TextWidget(
                                    text: '${setupHistoryLogs.length} Record(s)',
                                    fontsize: bodySmall,
                                    fontWeight: bold,
                                    color: pri,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        TextWidget(
                          text: 'Execution & Transfer Log Timeline',
                          fontsize: bodySmall,
                          fontWeight: bold,
                          color: priText,
                        ),
                        const SizedBox(height: 10),

                        if (setupHistoryLogs.isEmpty && (setup.remarks == null || setup.remarks!.isEmpty))
                          Container(
                            padding: const EdgeInsets.all(24),
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: borderColor),
                            ),
                            child: Center(
                              child: TextWidget(
                                text: 'No step execution or transfer history recorded yet for this setup.',
                                fontsize: bodySmall,
                                color: secText,
                              ),
                            ),
                          )
                        else ...[
                          ...setupHistoryLogs.map((log) {
                            final isTransfer = log.actionType == 'WORK_TRANSFER' || log.actionType == 'SHIFT_HANDOVER';
                            final isCheckpoint = log.actionType == 'TRANSFER_CHECKPOINT';

                            final iconData = isTransfer
                                ? Icons.swap_horiz_rounded
                                : (isCheckpoint ? Icons.bookmark_added_rounded : Icons.check_circle_outline_rounded);
                            final iconColor = isTransfer
                                ? Colors.purple.shade700
                                : (isCheckpoint ? Colors.indigo.shade700 : success);
                            final bgCardColor = isTransfer
                                ? Colors.purple.shade50.withOpacity(0.5)
                                : (isCheckpoint ? Colors.indigo.shade50.withOpacity(0.5) : Colors.green.shade50.withOpacity(0.3));

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: bgCardColor,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: iconColor.withOpacity(0.2)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: iconColor.withOpacity(0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(iconData, size: 16, color: iconColor),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            TextWidget(
                                              text: log.operatorName.isNotEmpty ? log.operatorName : 'Operator',
                                              fontsize: bodySmall,
                                              fontWeight: bold,
                                              color: priText,
                                            ),
                                            TextWidget(
                                              text: _formatIstDateTime(log.timestamp),
                                              fontsize: 10,
                                              color: secText,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        if (log.goodQty > 0 || log.scrapQty > 0) ...[
                                          Row(
                                            children: [
                                              if (log.goodQty > 0)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  margin: const EdgeInsets.only(right: 6),
                                                  decoration: BoxDecoration(
                                                    color: success.withOpacity(0.12),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: TextWidget(
                                                    text: '${log.goodQty} Good Pcs',
                                                    fontsize: 10,
                                                    fontWeight: bold,
                                                    color: success,
                                                  ),
                                                ),
                                              if (log.scrapQty > 0)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: error.withOpacity(0.12),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: TextWidget(
                                                    text: '${log.scrapQty} Scrap Pcs',
                                                    fontsize: 10,
                                                    fontWeight: bold,
                                                    color: error,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                        ],
                                        TextWidget(
                                          text: log.remarks.isNotEmpty ? log.remarks : 'Operation recorded',
                                          fontsize: 11,
                                          color: priText,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          if (setup.remarks != null && setup.remarks!.isNotEmpty && !setupHistoryLogs.any((l) => l.remarks == setup.remarks))
                            Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.amber.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline_rounded, size: 16, color: Colors.amber.shade900),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextWidget(
                                      text: 'Remark: ${setup.remarks}',
                                      fontsize: 11,
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showHistoryDetailsDialog(OrderModel o) {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: priBg,
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 950, maxHeight: 850),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top header bar with close icon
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
                      Icon(Icons.history_rounded, color: pri, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextWidget(
                          text: 'Production History: ${o.orderId}',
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
                // Scrollable details body
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: _buildHistoryDetailPanel(o),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Map<String, dynamic> _getItemProductionMetrics(OrderItemModel item, OrderModel order) {
    final itemSetups = item.setups.isNotEmpty
        ? List<ItemSetupRequirement>.from(item.setups)
        : List<ItemSetupRequirement>.from(
            _itemRequirementMap[_getBaseItemName(item.name).toLowerCase()]?.setups ?? [],
          );

    final itemBaseName = _getBaseItemName(item.name).toLowerCase();
    int planned = _parseRunPieces(item);
    if (!item.name.contains('Lot#')) {
      final subLots = order.items.where((i) => i.name.contains('Lot#') && _getBaseItemName(i.name).toLowerCase() == itemBaseName).toList();
      if (subLots.isNotEmpty) {
        final subLotsQty = subLots.fold(0, (sum, i) => sum + _parseRunPieces(i));
        planned = (_parseRunPieces(item) - subLotsQty).clamp(0, _parseRunPieces(item));
      }
    }

    int maxSetupCompleted = 0;
    int totalScrap = item.rejectedQty;

    for (final s in itemSetups) {
      final sDone = _getCompletedPiecesForSetup(s, planned);
      if (sDone > maxSetupCompleted) {
        maxSetupCompleted = sDone;
      }
      final sRej = _getRejectedPiecesForSetup(s, planned);
      if (sRej > totalScrap) {
        totalScrap = sRej;
      }
    }

    final produced = maxSetupCompleted > item.producedQty ? maxSetupCompleted : item.producedQty;
    final scrap = totalScrap;
    final remaining = (planned - produced - scrap).clamp(0, planned);

    String statusLabel;
    Color statusColor;
    IconData statusIcon;

    final isFullyCompleted = (planned > 0 && produced >= planned) ||
        (itemSetups.isNotEmpty && itemSetups.every((s) => s.isCompleted));

    final isAnyRunning = itemSetups.any((s) => s.isRunning);
    final isAnyWip = itemSetups.any((s) => s.isWip || s.completedQty > 0 || (s.remarks != null && (s.remarks!.contains('WIP') || s.remarks!.contains('pcs done'))));
    final isAnyHandover = itemSetups.any((s) => s.status == 'handed_over' || (s.remarks != null && s.remarks!.contains('Handover')));
    final isAnyStarted = itemSetups.any((s) => s.startTime != null || (s.durationSeconds ?? 0) > 0);
    final isAssigned = _isValidOperator(item.assignedOperator) ||
        (item.assignedMachine != null && item.assignedMachine!.isNotEmpty && item.assignedMachine != 'Not Assigned');

    if (item.productionStatus == 'scrapped') {
      statusColor = Colors.red.shade700;
      statusIcon = Icons.cancel_rounded;
      statusLabel = 'Scrapped';
    } else if (item.productionStatus == 'dispatched') {
      statusColor = pri;
      statusIcon = Icons.local_shipping_rounded;
      statusLabel = 'Dispatched';
    } else if (item.productionStatus == 'qc_passed') {
      statusColor = success;
      statusIcon = Icons.verified_rounded;
      statusLabel = 'QC Passed';
    } else if (isFullyCompleted || item.productionStatus == 'done' || item.productionStatus == 'completed') {
      statusColor = success;
      statusIcon = Icons.check_circle_rounded;
      statusLabel = 'Completed';
    } else if (isAnyHandover || item.productionStatus == 'handover') {
      statusColor = Colors.purple.shade700;
      statusIcon = Icons.swap_horiz_rounded;
      statusLabel = 'Handed Over';
    } else if (isAnyRunning || item.productionStatus == 'in_progress' || item.productionStatus == 'in_production') {
      statusColor = warn;
      statusIcon = Icons.play_circle_fill_rounded;
      statusLabel = 'In Progress';
    } else if (isAnyWip || isAnyStarted || item.productionStatus == 'wip' || produced > 0) {
      statusColor = const Color(0xFFD97706);
      statusIcon = Icons.hourglass_bottom_rounded;
      statusLabel = produced > 0 ? 'Partial / In Progress' : 'Partial / In Progress';
    } else if (isAssigned || item.productionStatus == 'assigned') {
      statusColor = Colors.blue.shade700;
      statusIcon = Icons.assignment_ind_rounded;
      statusLabel = 'Assigned';
    } else if (item.productionStatus == 'shop_floor' || item.productionStatus == 'slip_printed') {
      statusColor = Colors.blue;
      statusIcon = Icons.precision_manufacturing_outlined;
      statusLabel = 'Shop Floor';
    } else {
      statusColor = hintColor;
      statusIcon = Icons.pending_outlined;
      statusLabel = 'Pending Start';
    }

    final Set<String> itemOps = {};
    if (_isValidOperator(item.assignedOperator)) {
      itemOps.add(item.assignedOperator!);
    }
    for (var s in itemSetups) {
      if (_isValidOperator(s.operatorName)) {
        itemOps.add(s.operatorName!);
      }
    }
    final isLot = item.name.contains('Lot#');
    final hasSubLots = order.items.any((i) => i.name.contains('Lot#') && _getBaseItemName(i.name).toLowerCase() == itemBaseName);

    for (var l in _productionHistoryLogs) {
      if (l.orderId != order.orderId || !_isValidOperator(l.operatorName)) continue;
      final logItemName = l.itemName.trim().toLowerCase();
      final targetItemName = item.name.trim().toLowerCase();
      bool isMatch = false;
      if (isLot || hasSubLots) {
        isMatch = logItemName == targetItemName;
      } else {
        isMatch = logItemName == targetItemName || logItemName.isEmpty || _getBaseItemName(l.itemName).toLowerCase() == itemBaseName;
      }
      if (isMatch) {
        itemOps.add(l.operatorName);
      }
    }

    String effectiveOp = itemOps.isNotEmpty ? itemOps.join(', ') : 'Not Assigned';

    final Set<String> itemMachines = {};
    if (item.assignedMachine?.isNotEmpty == true && item.assignedMachine != 'Not Assigned') {
      itemMachines.add(item.assignedMachine!);
    }
    if (order.assignedMachine?.isNotEmpty == true && order.assignedMachine != 'Not Assigned') {
      itemMachines.add(order.assignedMachine!);
    }

    final reqMachines = _itemRequirementMap[itemBaseName]?.machines ?? [];
    for (var m in reqMachines) {
      if (m.machineName.isNotEmpty && m.machineName != 'Not Assigned') {
        itemMachines.add(m.machineName);
      }
    }

    for (var l in _productionHistoryLogs) {
      if (l.orderId != order.orderId) continue;
      final logItemName = l.itemName.trim().toLowerCase();
      final targetItemName = item.name.trim().toLowerCase();
      bool isMatch = false;
      if (isLot || hasSubLots) {
        isMatch = logItemName == targetItemName;
      } else {
        isMatch = logItemName == targetItemName || logItemName.isEmpty || _getBaseItemName(l.itemName).toLowerCase() == itemBaseName;
      }
      if (isMatch && l.machineName.isNotEmpty && l.machineName != 'Not Assigned') {
        itemMachines.add(l.machineName);
      }
    }

    String effectiveMachine = itemMachines.isNotEmpty ? itemMachines.join(', ') : 'Not Assigned';

    final isOriginalLotParent = item.name.toLowerCase().contains('original lot') || (!isLot && hasSubLots);
    if (isOriginalLotParent) {
      effectiveOp = 'Not Assigned';
      effectiveMachine = 'Not Assigned';
      statusLabel = 'Pending Start';
      statusColor = hintColor;
      statusIcon = Icons.pending_outlined;
    }

    return {
      'planned': planned,
      'produced': produced,
      'scrap': scrap,
      'remaining': remaining,
      'statusLabel': statusLabel,
      'statusColor': statusColor,
      'statusIcon': statusIcon,
      'operator': effectiveOp,
      'machine': effectiveMachine,
      'setups': itemSetups,
      'isCompleted': isFullyCompleted,
    };
  }

  double _calculateOrderHistoryProgress(OrderModel o) {
    if (o.items.isEmpty) return 0.0;
    double totalProgressSum = 0.0;
    for (final item in o.items) {
      final metrics = _getItemProductionMetrics(item, o);
      final planned = metrics['planned'] as int;
      final produced = metrics['produced'] as int;
      final setups = metrics['setups'] as List<ItemSetupRequirement>;

      if (setups.isNotEmpty) {
        double setupProgressSum = 0.0;
        for (final s in setups) {
          if (s.isCompleted) {
            setupProgressSum += 1.0;
          } else if (planned > 0 && s.completedQty > 0) {
            setupProgressSum += (s.completedQty / planned).clamp(0.0, 1.0);
          } else if (s.isRunning) {
            setupProgressSum += 0.5;
          }
        }
        totalProgressSum += (setupProgressSum / setups.length);
      } else if (planned > 0) {
        totalProgressSum += (produced / planned).clamp(0.0, 1.0);
      }
    }
    return (totalProgressSum / o.items.length).clamp(0.0, 1.0);
  }

  Map<String, dynamic> _getEffectiveOrderHistoryStage(OrderModel o) {
    final progress = _calculateOrderHistoryProgress(o);
    final anyItemInProd = o.items.any((i) {
      final m = _getItemProductionMetrics(i, o);
      final setups = m['setups'] as List<ItemSetupRequirement>;
      return setups.any((s) => s.isRunning || s.completedQty > 0) || i.productionStatus == 'wip' || i.productionStatus == 'shop_floor';
    });

    if (progress >= 1.0 || o.status == 'completed' || o.currentStep >= 20) {
      return {'label': 'Completed', 'color': success};
    }
    if (anyItemInProd || o.status == 'in_production') {
      return {'label': 'In Production', 'color': warn};
    }
    if (o.items.any((i) => i.productionStatus == 'shop_floor' || i.productionStatus == 'slip_printed')) {
      return {'label': 'Shop Floor', 'color': Colors.blue};
    }
    return {'label': 'Pending', 'color': hintColor};
  }

  Widget _buildHistoryDetailPanel(OrderModel o) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);
    final lineItems = o.items.isNotEmpty
        ? o.items
        : [OrderItemModel(name: o.productName, rate: 0, quantity: o.quantity, amount: 0, assignedMachine: o.assignedMachine, assignedOperator: o.assignedOperator, productionStatus: o.currentStep >= 20 ? 'done' : 'in_progress')];

    final progress = _calculateOrderHistoryProgress(o);
    final stageInfo = _getEffectiveOrderHistoryStage(o);
    final totalPlannedQty = lineItems.fold(0, (s, i) => s + _parseRunPieces(i));
    final totalProducedQty = lineItems.fold(0, (s, i) => s + (_getItemProductionMetrics(i, o)['produced'] as int));

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 24),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(child: TextWidget(text: '${o.orderId} - ${o.productName}', fontsize: titleMedium, fontWeight: bold, color: pri, oflow: TextOverflow.ellipsis)),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: (stageInfo['color'] as Color).withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                        child: TextWidget(text: stageInfo['label'], fontsize: 10, fontWeight: bold, color: stageInfo['color']),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    TextWidget(text: o.customerName, fontsize: bodySmall, color: secText),
                  ],
                ),
              ),
              if (!isMobile)
                SizedBox(
                  width: 60,
                  height: 60,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 6,
                        backgroundColor: borderColor,
                        valueColor: AlwaysStoppedAnimation<Color>(progress >= 1.0 ? success : sec),
                      ),
                      TextWidget(text: '${(progress * 100).toInt()}%', fontsize: 9, fontWeight: bold, color: pri),
                    ],
                  ),
                ),
            ],
          ),
          if (isMobile) ...[  
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: borderColor,
                      valueColor: AlwaysStoppedAnimation<Color>(progress >= 1.0 ? success : sec),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextWidget(text: '${(progress * 100).toInt()}%', fontsize: 10, fontWeight: bold, color: secText),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Builder(
            builder: (context) {
              int orderSpareMax = 0;
              for (final it in lineItems) {
                if (it.spareProducedQty > orderSpareMax) orderSpareMax = it.spareProducedQty;
                for (final s in it.setups) {
                  if (s.actualSpareProducedQty > orderSpareMax) orderSpareMax = s.actualSpareProducedQty;
                  if (s.extraRequestedQty > orderSpareMax && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
                    orderSpareMax = s.extraRequestedQty;
                  }
                }
              }
              return TextWidget(
                text: orderSpareMax > 0
                    ? '$totalProducedQty of $totalPlannedQty units produced (+$orderSpareMax Spare)  •  ${lineItems.length} Product${lineItems.length > 1 ? 's' : ''}'
                    : '$totalProducedQty of $totalPlannedQty units produced  •  ${lineItems.length} Product${lineItems.length > 1 ? 's' : ''}',
                fontsize: bodySmall,
                color: secText,
              );
            },
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),

          // Order Details
          TextWidget(text: 'Order Details', fontsize: bodySmall, fontWeight: bold, color: secText),
          const SizedBox(height: 10),
          if (isMobile)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: priBg.withOpacity(0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor.withOpacity(0.5)),
              ),
              child: Column(
                children: [
                  _historyDetailRowMobile('Order Date', _formatIstDateTime(o.orderDate)),
                  _historyDetailRowMobile('Delivery Date', _formatIstDateTime(o.deliveryDate)),
                  _historyDetailRowMobile('Total Qty', '$totalPlannedQty units'),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(child: _historyDetailRow('Order Date', _formatIstDateTime(o.orderDate))),
                Expanded(child: _historyDetailRow('Delivery Date', _formatIstDateTime(o.deliveryDate))),
                Expanded(child: _historyDetailRow('Total Qty', '$totalPlannedQty units')),
              ],
            ),
          const SizedBox(height: 20),

          // Production Line Items
          TextWidget(text: 'Production Line Items & Setup Breakdown', fontsize: bodySmall, fontWeight: bold, color: secText),
          const SizedBox(height: 12),

          // Table header (desktop only)
          if (!isMobile) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(color: pri.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
              child: Row(children: [
                Expanded(flex: 3, child: TextWidget(text: 'Product / Lot', fontsize: 12.5, fontWeight: bold, color: secText)),
                Expanded(flex: 2, child: TextWidget(text: 'Produced / Planned', fontsize: 12.5, fontWeight: bold, color: secText)),
                Expanded(flex: 2, child: TextWidget(text: 'Machine', fontsize: 12.5, fontWeight: bold, color: secText)),
                Expanded(flex: 4, child: TextWidget(text: 'Operator', fontsize: 12.5, fontWeight: bold, color: secText)),
                Expanded(flex: 2, child: TextWidget(text: 'Status', fontsize: 12.5, fontWeight: bold, color: secText)),
                Expanded(flex: 2, child: Align(alignment: Alignment.centerRight, child: TextWidget(text: 'Documents', fontsize: 12.5, fontWeight: bold, color: secText))),
              ]),
            ),
            const SizedBox(height: 6),
          ],

          Builder(
            builder: (context) {
              final Map<String, List<OrderItemModel>> groupedItems = {};
              for (var item in lineItems) {
                groupedItems.putIfAbsent(_getBaseItemName(item.name), () => []).add(item);
              }

              return Container(
                margin: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  color: priBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: groupedItems.entries.map<Widget>((entry) {
                    final baseName = entry.key;
                    final list = entry.value;
                    final isGrouped = list.length > 1 || (list.isNotEmpty && list.first.name.contains('Lot#'));

                    if (!isGrouped) {
                      final item = list.first;
                      return _buildHistoryLineItemRow(
                        nameDisplay: baseName,
                        item: item,
                        order: o,
                        indent: false,
                        showDivider: entry.key != groupedItems.keys.last,
                      );
                    } else {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            color: pri.withOpacity(0.03),
                            child: TextWidget(
                              text: baseName,
                              fontsize: 13.5,
                              fontWeight: bold,
                              color: pri,
                            ),
                          ),
                          ...list.map((item) {
                            final lotNameDisplay = item.name.contains('Lot#') 
                                ? item.name.substring(item.name.indexOf('Lot#')) 
                                : 'Original Lot';
                            return _buildHistoryLineItemRow(
                              nameDisplay: lotNameDisplay,
                              item: item,
                              order: o,
                              indent: true,
                              showDivider: !(entry.key == groupedItems.keys.last && item == list.last),
                            );
                          }).toList(),
                        ],
                      );
                    }
                  }).toList(),
                ),
              );
            }
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryLineItemRow({
    required String nameDisplay,
    required OrderItemModel item,
    required OrderModel order,
    required bool indent,
    required bool showDivider,
  }) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);
    final metrics = _getItemProductionMetrics(item, order);

    final planned = metrics['planned'] as int;
    final produced = metrics['produced'] as int;
    final scrap = metrics['scrap'] as int;
    final remaining = metrics['remaining'] as int;
    final statusLabel = metrics['statusLabel'] as String;
    final statusColor = metrics['statusColor'] as Color;
    final statusIcon = metrics['statusIcon'] as IconData;
    final opName = metrics['operator'] as String;
    final mName = metrics['machine'] as String;
    final itemSetups = metrics['setups'] as List<ItemSetupRequirement>;

    final bool isOriginalLot = nameDisplay.trim() == 'Original Lot' || item.name.trim() == 'Original Lot';

    if (isMobile) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      if (indent) const SizedBox(width: 8),
                      Icon(statusIcon, color: statusColor, size: 13),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextWidget(
                          text: nameDisplay,
                          fontsize: 13.5,
                          fontWeight: bold,
                          color: priText,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: statusColor.withOpacity(0.15)),
                  ),
                  child: TextWidget(
                    text: statusLabel,
                    fontsize: 10.5,
                    fontWeight: bold,
                    color: statusColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextWidget(
              text: 'Produced: $produced / $planned pcs  •  Scrap: $scrap pcs  •  Remaining: $remaining pcs',
              fontsize: 12.5,
              color: priText,
              fontWeight: medium,
            ),
            const SizedBox(height: 2),
            TextWidget(
              text: 'Machine: $mName  •  Operator: $opName',
              fontsize: 12,
              color: secText,
            ),
            if (showDivider)
              const Divider(height: 16, thickness: 0.5),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    if (indent) const SizedBox(width: 12),
                    Icon(statusIcon, color: statusColor, size: 14),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            text: nameDisplay,
                            fontsize: 13.5,
                            fontWeight: bold,
                            color: priText,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (scrap > 0 || remaining > 0)
                            TextWidget(
                              text: 'Scrap: $scrap pcs  •  Remaining: $remaining pcs',
                              fontsize: 11.5,
                              color: secText,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Builder(
                  builder: (context) {
                    int itemSpare = item.spareProducedQty;
                    for (final s in itemSetups) {
                      if (s.actualSpareProducedQty > itemSpare) itemSpare = s.actualSpareProducedQty;
                      if (s.extraRequestedQty > itemSpare && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
                        itemSpare = s.extraRequestedQty;
                      }
                    }
                    return TextWidget(
                      text: itemSpare > 0 ? '$produced / $planned pcs (+$itemSpare Spare)' : '$produced / $planned pcs',
                      fontsize: 13.5,
                      fontWeight: bold,
                      color: priText,
                    );
                  },
                ),
              ),
              Expanded(
                flex: 2,
                child: TextWidget(
                  text: mName,
                  fontsize: 13,
                  color: mName != 'Not Assigned' ? priText : hintColor,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 4,
                child: TextWidget(
                  text: opName,
                  fontsize: 13,
                  color: opName != 'Not Assigned' ? priText : hintColor,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: statusColor.withOpacity(0.15)),
                    ),
                    child: TextWidget(
                      text: statusLabel,
                      fontsize: 10.5,
                      fontWeight: bold,
                      color: statusColor,
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (item.productionStatus != 'pending' && item.productionStatus.isNotEmpty && statusLabel != 'Pending Start')
                      SizedBox(
                        height: 28,
                        child: OutlinedButton.icon(
                          onPressed: () => _viewActiveSlip(
                            order,
                            productNameOverride: item.name,
                            quantityOverride: item.quantity,
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: pri),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: Icon(Icons.receipt_long_rounded, size: 13, color: pri),
                          label: TextWidget(text: 'Slip', fontsize: 11, fontWeight: bold, color: pri),
                        ),
                      )
                    else
                      TextWidget(
                        text: '—',
                        fontsize: 13,
                        color: hintColor,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (itemSetups.isNotEmpty && !(item.name.toLowerCase().contains('original lot') || (!item.name.contains('Lot#') && order.items.any((i) => i.name.contains('Lot#') && _getBaseItemName(i.name).toLowerCase() == _getBaseItemName(item.name).toLowerCase())))) ...[
          Container(
            margin: EdgeInsets.only(left: indent ? 28 : 16, right: 16, bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor.withOpacity(0.7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Builder(
                  builder: (context) {
                    final lotSummaries = _getLotOperatorSummaries(item, order);
                    if (lotSummaries.isEmpty) return const SizedBox.shrink();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: priBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor.withOpacity(0.8)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.people_alt_outlined, size: 14, color: pri),
                              const SizedBox(width: 6),
                              TextWidget(
                                text: 'Lot Operator Performance & Breakdown',
                                fontsize: 12,
                                fontWeight: bold,
                                color: priText,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            children: lotSummaries.map((LotOperatorSummary ls) {
                              final dtStr = _formatIstTimingRange(ls.minDate, ls.maxDate);
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircleAvatar(
                                      radius: 10,
                                      backgroundColor: pri.withOpacity(0.1),
                                      child: TextWidget(
                                        text: ls.operatorName.isNotEmpty ? ls.operatorName[0].toUpperCase() : 'O',
                                        fontsize: 9,
                                        fontWeight: bold,
                                        color: pri,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        TextWidget(text: ls.operatorName, fontsize: 11.5, fontWeight: bold, color: priText),
                                        TextWidget(
                                          text: ls.goodQty > planned
                                              ? 'Good: ${ls.goodQty} (+${ls.goodQty - planned} Spare)  •  Scrap: ${ls.scrapQty}${dtStr.isNotEmpty ? "  •  $dtStr" : ""}'
                                              : 'Good: ${ls.goodQty}  •  Scrap: ${ls.scrapQty}${dtStr.isNotEmpty ? "  •  $dtStr" : ""}',
                                          fontsize: 10.5,
                                          color: secText,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                TextWidget(
                  text: 'Setup Breakdown & Timings',
                  fontsize: 13,
                  fontWeight: bold,
                  color: secText,
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 800),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 800,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          decoration: BoxDecoration(color: pri.withOpacity(0.04), borderRadius: BorderRadius.circular(6)),
                          child: Row(
                            children: [
                              Expanded(flex: 3, child: TextWidget(text: 'Setup / Operation', fontsize: 11.5, fontWeight: bold, color: secText)),
                              Expanded(flex: 2, child: TextWidget(text: 'Produced', fontsize: 11.5, fontWeight: bold, color: secText)),
                              Expanded(flex: 2, child: TextWidget(text: 'Machine', fontsize: 11.5, fontWeight: bold, color: secText)),
                              Expanded(flex: 3, child: TextWidget(text: 'Operator', fontsize: 11.5, fontWeight: bold, color: secText)),
                              Expanded(flex: 2, child: TextWidget(text: 'Status', fontsize: 11.5, fontWeight: bold, color: secText)),
                              Expanded(flex: 4, child: TextWidget(text: 'Timings (IST)', fontsize: 11.5, fontWeight: bold, color: secText)),
                              Expanded(flex: 3, child: Align(alignment: Alignment.centerRight, child: TextWidget(text: 'Logs', fontsize: 11.5, fontWeight: bold, color: secText))),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        ...itemSetups.asMap().entries.expand((entry) {
                          final s = entry.value;
                          final sIdx = entry.key;

                          final setupHistoryLogs = _productionHistoryLogs.where((log) =>
                            log.orderId == order.orderId &&
                            (log.itemName == item.name || (item.name.contains('Lot#') && log.itemName == item.name) || (!item.name.contains('Lot#') && (log.itemName.isEmpty || _getBaseItemName(log.itemName) == _getBaseItemName(item.name)))) &&
                            log.setupNumber == s.setupNumber
                          ).toList();

                          final breakdowns = _getSetupOperatorBreakdowns(item, order, s);

                          if (breakdowns.isEmpty) {
                            final sDone = _getCompletedPiecesForSetup(s, planned);
                            final sRej = _getRejectedPiecesForSetup(s, planned);
                            final rawOp = _isValidOperator(s.operatorName)
                                ? s.operatorName!
                                : (_isValidOperator(item.assignedOperator) ? item.assignedOperator! : 'Not Assigned');

                            String sStatusText;
                            Color sStatusColor;
                            if (s.isCompleted || (planned > 0 && sDone >= planned)) {
                              sStatusText = 'Completed';
                              sStatusColor = success;
                            } else if (s.isRunning) {
                              sStatusText = 'In Progress';
                              sStatusColor = warn;
                            } else {
                              sStatusText = 'Pending start';
                              sStatusColor = secText;
                            }

                            return [
                              Container(
                                width: 800,
                                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                                decoration: BoxDecoration(
                                  border: Border(bottom: BorderSide(color: borderColor.withOpacity(sIdx == itemSetups.length - 1 ? 0.0 : 0.4))),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: s.isCompleted ? success.withOpacity(0.1) : (s.isRunning ? warn.withOpacity(0.12) : pri.withOpacity(0.08)),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: TextWidget(
                                              text: 'Setup ${s.setupNumber}',
                                              fontsize: 11.5,
                                              fontWeight: bold,
                                              color: s.isCompleted ? success : (s.isRunning ? warn : pri),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: TextWidget(
                                              text: s.setupName.isNotEmpty ? s.setupName : 'Operation #${s.setupNumber}',
                                              fontsize: 12.5,
                                              fontWeight: bold,
                                              color: priText,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Builder(
                                        builder: (context) {
                                          int sSpare = s.actualSpareProducedQty > 0 ? s.actualSpareProducedQty : (sDone > planned ? sDone - planned : 0);
                                          String spareText = sSpare > 0 ? " (+$sSpare Spare)" : "";
                                          String scrapText = sRej > 0 ? " ($sRej scrap)" : "";
                                          return TextWidget(
                                            text: '$sDone / $planned pcs$spareText$scrapText',
                                            fontsize: 12,
                                            color: priText,
                                          );
                                        },
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: TextWidget(
                                        text: mName,
                                        fontsize: 12,
                                        color: mName != 'Not Assigned' ? priText : hintColor,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: TextWidget(
                                        text: rawOp,
                                        fontsize: 12.5,
                                        color: rawOp != 'Not Assigned' ? priText : hintColor,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: TextWidget(
                                        text: sStatusText,
                                        fontsize: 11.5,
                                        fontWeight: bold,
                                        color: sStatusColor,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Expanded(
                                      flex: 4,
                                      child: TextWidget(
                                        text: _formatIstTimingRange(s.startTime, s.endTime, isOngoing: s.isRunning),
                                        fontsize: 11.5,
                                        fontWeight: semiBold,
                                        color: s.isRunning ? warn : priText,
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: setupHistoryLogs.isNotEmpty
                                            ? InkWell(
                                                onTap: () => _showSetupExecutionLogsModal(context, s, setupHistoryLogs, item, order),
                                                borderRadius: BorderRadius.circular(6),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: Colors.purple.shade50,
                                                    borderRadius: BorderRadius.circular(6),
                                                    border: Border.all(color: Colors.purple.shade200, width: 0.8),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons.history_rounded, size: 12, color: Colors.purple.shade700),
                                                      const SizedBox(width: 3),
                                                      TextWidget(
                                                        text: 'Logs (${setupHistoryLogs.length})',
                                                        fontsize: 10,
                                                        fontWeight: bold,
                                                        color: Colors.purple.shade700,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              )
                                            : TextWidget(text: '-', fontsize: 12, color: hintColor),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ];
                          }

                          return breakdowns.map((b) {
                            String sStatusText;
                            Color sStatusColor;

                            final isCurrentOwner = b.operatorName.toLowerCase() == (s.operatorName ?? item.assignedOperator ?? '').toLowerCase();

                            if (s.isCompleted || (planned > 0 && b.goodQty >= planned)) {
                              sStatusText = 'Completed';
                              sStatusColor = success;
                            } else if (s.isRunning && isCurrentOwner) {
                              sStatusText = 'In Progress';
                              sStatusColor = warn;
                            } else if (b.goodQty > 0) {
                              sStatusText = 'WIP';
                              sStatusColor = const Color(0xFFD97706);
                            } else {
                              sStatusText = 'Pending';
                              sStatusColor = secText;
                            }

                            final opLogs = b.logs.isNotEmpty ? b.logs : setupHistoryLogs;

                            return Container(
                              width: 800,
                              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                              decoration: BoxDecoration(
                                border: Border(bottom: BorderSide(color: borderColor.withOpacity(0.4))),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: s.isCompleted ? success.withOpacity(0.1) : (s.isRunning ? warn.withOpacity(0.12) : pri.withOpacity(0.08)),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: TextWidget(
                                            text: 'Setup ${s.setupNumber}',
                                            fontsize: 11.5,
                                            fontWeight: bold,
                                            color: s.isCompleted ? success : (s.isRunning ? warn : pri),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: TextWidget(
                                            text: s.setupName.isNotEmpty ? s.setupName : 'Operation #${s.setupNumber}',
                                            fontsize: 12.5,
                                            fontWeight: bold,
                                            color: priText,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: TextWidget(
                                      text: '${b.goodQty} / $planned pcs${b.scrapQty > 0 ? " (${b.scrapQty} scrap)" : ""}',
                                      fontsize: 12,
                                      color: priText,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: TextWidget(
                                      text: mName,
                                      fontsize: 12,
                                      color: mName != 'Not Assigned' ? priText : hintColor,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: TextWidget(
                                      text: b.operatorName,
                                      fontsize: 12.5,
                                      fontWeight: bold,
                                      color: priText,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: TextWidget(
                                      text: sStatusText,
                                      fontsize: 11.5,
                                      fontWeight: bold,
                                      color: sStatusColor,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 4,
                                    child: TextWidget(
                                      text: _formatIstTimingRange(b.startTime, b.endTime, isOngoing: s.isRunning && isCurrentOwner),
                                      fontsize: 11.5,
                                      fontWeight: semiBold,
                                      color: (s.isRunning && isCurrentOwner) ? warn : priText,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: opLogs.isNotEmpty || (s.remarks != null && s.remarks!.isNotEmpty)
                                          ? InkWell(
                                              onTap: () => _showSetupExecutionLogsModal(context, s, opLogs, item, order),
                                              borderRadius: BorderRadius.circular(6),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: Colors.purple.shade50,
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(color: Colors.purple.shade200, width: 0.8),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(Icons.history_rounded, size: 12, color: Colors.purple.shade700),
                                                    const SizedBox(width: 3),
                                                    TextWidget(
                                                      text: 'Logs (${opLogs.length})',
                                                      fontsize: 10,
                                                      fontWeight: bold,
                                                      color: Colors.purple.shade700,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            )
                                          : TextWidget(text: '-', fontsize: 12, color: hintColor),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          });
                        }).toList(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (showDivider)
          Divider(height: 1, thickness: 1, color: borderColor),
      ],
    );
  }

  Widget _historyDetailRowMobile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextWidget(text: label, fontsize: 12.5, fontWeight: semiBold, color: secText),
          TextWidget(text: value, fontsize: 13.5, fontWeight: medium, color: priText),
        ],
      ),
    );
  }

  Widget _historyDetailRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(text: label, fontsize: 12, fontWeight: bold, color: secText),
        const SizedBox(height: 2),
        TextWidget(text: value, fontsize: 13.5, fontWeight: semiBold, color: priText),
      ],
    );
  }

  Map<String, dynamic> _stageInfo(int step, String status) {
    if (step >= 24) return {'label': 'Closed',         'color': pri};
    if (step >= 20) return {'label': 'Dispatch Ready', 'color': success};
    if (step >= 14) return {'label': 'QC Check',       'color': ter};
    if (step >= 9)  return {'label': 'In Production',  'color': sec};
    return               {'label': 'Pending',          'color': hintColor};
  }

  Widget _buildShopFloorStepsTab() {
    final List<Map<String, dynamic>> steps = [
      {
        'step': 'Step 9',
        'title': 'Store Issue',
        'description': 'Store managers verify stock checklist and issue raw material to the operator.',
        'route': '/production/issue',
        'icon': Icons.inventory_2_rounded,
        'color': Color(0xFFE3F2FD),
        'textColor': Color(0xFF1E88E5),
      },
      {
        'step': 'Step 10',
        'title': 'Cutting Area',
        'description': 'Operators size and cut metal bars/materials to matching work order dimensions.',
        'route': '/production/cutting',
        'icon': Icons.content_cut_rounded,
        'color': Color(0xFFE8F5E9),
        'textColor': Color(0xFF43A047),
      },
      {
        'step': 'Step 11',
        'title': 'Machine Setup',
        'description': 'Configuring tool holding, inserts, parameters, and coolant flows on CNC center.',
        'route': '/production/setup',
        'icon': Icons.settings_rounded,
        'color': Color(0xFFFFF3E0),
        'textColor': Color(0xFFFB8C00),
      },
      {
        'step': 'Step 12',
        'title': 'Material Load',
        'description': 'Safely lock cut metal stock blocks into the machine chuck/clamps.',
        'route': '/production/load',
        'icon': Icons.unarchive_rounded,
        'color': Color(0xFFF3E5F5),
        'textColor': Color(0xFF8E24AA),
      },
      {
        'step': 'Step 13',
        'title': 'Machine Program',
        'description': 'Inspect loaded G-code, program geometry, and run dry program tests.',
        'route': '/production/program',
        'icon': Icons.code_rounded,
        'color': Color(0xFFE0F2F1),
        'textColor': Color(0xFF00897B),
      },
      {
        'step': 'Step 14',
        'title': 'Production Start',
        'description': 'Begin the physical machining cycle. Operator monitors running cycle timers.',
        'route': '/production/start',
        'icon': Icons.play_circle_outline_rounded,
        'color': Color(0xFFFFFDE7),
        'textColor': Color(0xFFFBC02D),
      },
      {
        'step': 'Step 15',
        'title': 'Finished Goods',
        'description': 'Inspect finished machined part and mark production status done to send to QC.',
        'route': '/production/finished',
        'icon': Icons.verified_rounded,
        'color': Color(0xFFFFEBEE),
        'textColor': Color(0xFFE53935),
      },
      {
        'step': 'Step 16',
        'title': 'Production Slip (Job Card)',
        'description': 'Print the physical operator Job Card slip containing specifications.',
        'route': '/production/slip',
        'icon': Icons.receipt_rounded,
        'color': Color(0xFFECEFF1),
        'textColor': Color(0xFF546E7A),
      },
    ];

    final currentOp = (ApiService.username ?? '').trim().toLowerCase();

    bool isShopFloorItem(OrderItemModel i) {
      if (i.isHandoverPending == true || i.handoverStatus == 'pending') return false;
      final isFinished = i.finishingDone || i.productionStatus == 'wip' || i.productionStatus == 'qc' || i.productionStatus == 'qc_passed' || i.productionStatus == 'completed';
      if (isFinished) return false;
      final isShopFloor = i.productionStatus == 'shop_floor' || i.productionStatus == 'slip_printed';
      if (!isShopFloor) return false;

      // If logged in as an operator, only include lots assigned to this operator
      if (_isOperator && currentOp.isNotEmpty && currentOp != 'admin') {
        final assigned = (i.assignedOperator ?? '').trim().toLowerCase();
        if (assigned.isNotEmpty && assigned != 'unassigned' && assigned != 'n/a') {
          return assigned == currentOp;
        }
      }
      return true;
    }

    bool isShopFloorOrder(OrderModel o) {
      if (o.items.isNotEmpty) {
        return o.items.any(isShopFloorItem);
      }
      if (_isOperator && currentOp.isNotEmpty && currentOp != 'admin') {
        final orderOp = (o.assignedOperator ?? '').trim().toLowerCase();
        if (orderOp.isNotEmpty && orderOp != 'unassigned' && orderOp != 'n/a' && orderOp != currentOp) {
          return false;
        }
      }
      return (o.status == 'in_production' || (o.currentStep >= 9 && o.currentStep < 15)) && o.status != 'wip' && o.status != 'completed';
    }

    // Find all orders that currently have active shop floor items (machining in progress)
    final activeOrders = _allOrders.where(isShopFloorOrder).toList();
    final orderPool = activeOrders;

    // If no order is selected, or the selected order is no longer in pool, auto-select the first order
    if (orderPool.isNotEmpty) {
      if (_selectedOrder == null || !orderPool.any((o) => o.orderId == _selectedOrder!.orderId)) {
        _selectedOrder = orderPool.first;
      }
    } else {
      _selectedOrder = null;
      _selectedShopFloorProductItem = null;
    }

    // If an active order is selected, sync the selected item with the updated order.items
    if (_selectedOrder != null) {
      if (_selectedOrder!.items.isNotEmpty) {
        final allItems = _selectedOrder!.items;
        final lotsBaseNames = allItems.where((i) => i.name.contains('Lot#')).map((i) => _getBaseItemName(i.name)).toSet();
        final validItems = allItems.where((item) {
          if (!item.name.contains('Lot#') && lotsBaseNames.contains(item.name)) return false;
          return isShopFloorItem(item);
        }).toList();

        // Sync our reference with the updated list to pick up any status changes
        if (validItems.isNotEmpty) {
          if (_selectedShopFloorProductItem != null) {
            final matchedIdx = validItems.indexWhere((i) => i.name == _selectedShopFloorProductItem!.name);
            if (matchedIdx != -1) {
              _selectedShopFloorProductItem = validItems[matchedIdx];
            } else {
              _selectedShopFloorProductItem = null;
            }
          }
        } else {
          _selectedShopFloorProductItem = null;
        }
      } else {
        if (isShopFloorOrder(_selectedOrder!)) {
          _selectedShopFloorProductItem = OrderItemModel(
            name: _selectedOrder!.productName,
            rate: 0,
            quantity: _selectedOrder!.quantity,
            amount: 0,
            assignedMachine: _selectedOrder!.assignedMachine,
            assignedOperator: _selectedOrder!.assignedOperator,
            productionStatus: 'shop_floor',
            programFileName: _selectedOrder!.programFileName,
            programmingDone: _selectedOrder!.currentStep > 9,
            cncDone: _selectedOrder!.currentStep > 10,
            millingDone: _selectedOrder!.currentStep > 11,
            turningDone: _selectedOrder!.currentStep > 12,
            drillingDone: _selectedOrder!.currentStep > 13,
            finishingDone: _selectedOrder!.currentStep > 14,
          );
        } else {
          _selectedShopFloorProductItem = null;
        }
      }
    }

    debugPrint('[Shop Floor Steps Tab Rendered] activeOrders: ${orderPool.length}, selectedOrder: ${_selectedOrder?.orderId}, selectedItem: ${_selectedShopFloorProductItem?.name}, isHandoverPending: ${_selectedShopFloorProductItem?.isHandoverPending}');

    // Dynamic completion status check based on the selected product item
    String getStepStatus(String stepCode) {
      if (_selectedOrder == null) return 'Pending';
      final item = _selectedShopFloorProductItem;
      if (item == null) return 'Pending';

      // Check product's active production status
      final status = item.productionStatus;
      if (status == 'pending') {
        return 'Pending';
      }

      final stepNum = int.tryParse(stepCode.replaceAll('Step ', '')) ?? 0;
      switch (stepNum) {
        case 9: // Store Issue
          return 'Completed';
        case 10: // Cutting Area
          return item.programmingDone ? 'Completed' : 'In Progress';
        case 11: // Machine Setup
          return item.cncDone ? 'Completed' : (item.programmingDone ? 'In Progress' : 'Pending');
        case 12: // Material Load
          return item.millingDone ? 'Completed' : (item.cncDone ? 'In Progress' : 'Pending');
        case 13: // Machine Program
          return item.turningDone ? 'Completed' : (item.millingDone ? 'In Progress' : 'Pending');
        case 14: // Production Start
          return item.drillingDone ? 'Completed' : (item.turningDone ? 'In Progress' : 'Pending');
        case 15: // Finished Goods
          return item.finishingDone ? 'Completed' : (item.drillingDone ? 'In Progress' : 'Pending');
        case 16: // Job Card
          return 'Completed';
        default:
          return 'Pending';
      }
    }

    Widget noActiveItemsWidget = Container(
      padding: const EdgeInsets.all(40),
      width: double.infinity,
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: success.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check_circle_outline_rounded, color: success, size: 28),
          ),
          const SizedBox(height: 16),
          TextWidget(
            text: 'No Active Shop Floor Items',
            fontsize: bodyLarge,
            fontWeight: bold,
            color: priText,
          ),
          const SizedBox(height: 8),
          TextWidget(
            text: 'All lots for active production runs are currently completed and moved to the Production Ready tab.',
            fontsize: bodySmall,
            color: secText,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, rootConstraints) {
        final isMobile = rootConstraints.maxWidth < 800;

        // Header Section
        final headerSection = LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 650;
            final titleWidget = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(
                        text: 'Shop Floor Stages Directory',
                        fontsize: titleMedium,
                        fontWeight: bold,
                        color: priText,
                      ),
                      const SizedBox(height: 4),
                      TextWidget(
                        text: 'Track real-time stage progress per product and launch operator controls.',
                        fontsize: bodySmall,
                        color: secText,
                      ),
                    ],
                  ),
                ),
                if (isMobile || isNarrow) ...[
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await _loadPlanningData();
                      if (mounted) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: const Text('Shop Floor lot list refreshed!'),
                            duration: const Duration(seconds: 1),
                            backgroundColor: success,
                          ),
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: pri.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: pri.withOpacity(0.2)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.refresh_rounded, size: 16, color: pri),
                          const SizedBox(width: 4),
                          TextWidget(
                            text: 'Refresh',
                            fontsize: 11,
                            fontWeight: bold,
                            color: pri,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );

            final dropdownWidget = orderPool.isNotEmpty
                ? Container(
                    height: isNarrow ? 36 : 40,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pri.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: pri.withOpacity(0.2)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isDense: true,
                        isExpanded: isNarrow,
                        value: _selectedOrder?.orderId,
                        icon: Icon(Icons.keyboard_arrow_down_rounded, color: pri, size: 18),
                        dropdownColor: Colors.white,
                        style: TextStyle(color: pri, fontSize: isNarrow ? 10.5 : 11, fontWeight: FontWeight.bold),
                        items: (() {
                          final list = <OrderModel>[];
                          final seen = <String>{};
                          for (final o in orderPool) {
                            if (seen.add(o.orderId)) list.add(o);
                          }
                          if (_selectedOrder != null && seen.add(_selectedOrder!.orderId)) {
                            list.add(_selectedOrder!);
                          }
                          return list.map((o) => DropdownMenuItem<String>(
                            value: o.orderId,
                            child: Text('Order: ${o.orderId} - ${o.customerName}', overflow: TextOverflow.ellipsis),
                          )).toList();
                        })(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              final selected = _allOrders.firstWhere((o) => o.orderId == val);
                              _selectedOrder = selected;
                              _selectedShopFloorProductItem = null;
                            });
                          }
                        },
                      ),
                    ),
                  )
                : const SizedBox.shrink();

            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  titleWidget,
                  if (orderPool.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    dropdownWidget,
                  ],
                ],
              );
            }

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: titleWidget),
                const SizedBox(width: 16),
                dropdownWidget,
              ],
            );
          },
        );

        // Gather valid shop floor items
        List<OrderItemModel> validItems = [];
        if (_selectedOrder != null && _selectedOrder!.items.isNotEmpty) {
          final allItems = _selectedOrder!.items;
          final lotsBaseNames = allItems.where((i) => i.name.contains('Lot#')).map((i) => _getBaseItemName(i.name)).toSet();
          validItems = allItems.where((item) {
            if (!item.name.contains('Lot#') && lotsBaseNames.contains(item.name)) return false;
            return isShopFloorItem(item);
          }).toList();
        }

        if (!isMobile) {
          // ══════════════════════════════════════════════════════════════
          // WEB / DESKTOP VIEW (100% UNCHANGED EXISTING UI)
          // ══════════════════════════════════════════════════════════════
          final desktopItem = _selectedShopFloorProductItem ?? (validItems.isNotEmpty ? validItems.first : null);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              headerSection,
              const SizedBox(height: 16),
              if (validItems.length > 1) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: secBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 550;
                      final chipsRow = SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: validItems.map((item) {
                            final isSelected = identical(desktopItem, item) || (desktopItem?.name == item.name);
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: TextWidget(
                                  text: item.name,
                                  fontsize: 11,
                                  fontWeight: bold,
                                  color: isSelected ? Colors.white : priText,
                                ),
                                selected: isSelected,
                                onSelected: (val) {
                                  if (val) {
                                    setState(() {
                                      _selectedShopFloorProductItem = item;
                                    });
                                  }
                                },
                                selectedColor: pri,
                                backgroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  side: BorderSide(color: isSelected ? Colors.transparent : borderColor),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      );

                      if (isNarrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              text: 'Select Product Item:',
                              fontsize: bodySmall,
                              fontWeight: bold,
                              color: priText,
                            ),
                            const SizedBox(height: 8),
                            chipsRow,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          TextWidget(
                            text: 'Select Product Item:',
                            fontsize: bodySmall,
                            fontWeight: bold,
                            color: priText,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: chipsRow),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
              ],
              if (desktopItem == null)
                noActiveItemsWidget
              else
                _buildShopFloorExecutionCard(desktopItem),
            ],
          );
        } else {
          // ══════════════════════════════════════════════════════════════
          // MOBILE VIEW (EXPANDABLE LOT ACCORDION)
          // ══════════════════════════════════════════════════════════════
          if (validItems.isEmpty && _selectedShopFloorProductItem == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                headerSection,
                const SizedBox(height: 16),
                noActiveItemsWidget,
              ],
            );
          }

          final itemsToDisplay = validItems.isNotEmpty 
              ? validItems 
              : (_selectedShopFloorProductItem != null ? [_selectedShopFloorProductItem!] : <OrderItemModel>[]);

          if (itemsToDisplay.length == 1) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                headerSection,
                const SizedBox(height: 16),
                _buildShopFloorExecutionCard(itemsToDisplay.first),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              headerSection,
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Icon(Icons.layers_rounded, size: 16, color: pri),
                    const SizedBox(width: 8),
                    TextWidget(
                      text: 'Assigned Lots (${itemsToDisplay.length}) - Tap Lot to View Details:',
                      fontsize: bodySmall,
                      fontWeight: bold,
                      color: priText,
                    ),
                  ],
                ),
              ),
              ...itemsToDisplay.map((item) {
                final isSelected = identical(_selectedShopFloorProductItem, item) || (_selectedShopFloorProductItem?.name == item.name);
                final isItemCompleted = item.productionStatus == 'wip' || 
                    item.productionStatus == 'qc' || 
                    item.productionStatus == 'qc_passed' || 
                    (item.programmingDone && item.finishingDone);
                final isItemInProgress = item.productionStatus == 'shop_floor';
                
                Color itemStatusBg = isItemCompleted ? success.withOpacity(0.12) : (isItemInProgress ? warn.withOpacity(0.12) : borderColor.withOpacity(0.3));
                Color itemStatusColor = isItemCompleted ? success : (isItemInProgress ? warn : secText);
                String itemStatusText = isItemCompleted ? 'Completed' : (isItemInProgress ? 'In Progress' : 'Pending');
                IconData itemStatusIcon = isItemCompleted ? Icons.check_circle_rounded : (isItemInProgress ? Icons.pending_rounded : Icons.radio_button_unchecked_rounded);

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? (isItemInProgress ? warn : pri) : (isItemInProgress ? warn.withOpacity(0.4) : borderColor),
                      width: isSelected ? 1.8 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isSelected ? (isItemInProgress ? warn.withOpacity(0.15) : pri.withOpacity(0.1)) : shadowColor,
                        blurRadius: isSelected ? 8 : 4,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Material(
                    color: priBg,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        key: ValueKey('shop_floor_lot_${item.name}_$isSelected'),
                        initiallyExpanded: isSelected,
                        onExpansionChanged: (expanded) {
                          setState(() {
                            if (expanded) {
                              _selectedShopFloorProductItem = item;
                            } else if (_selectedShopFloorProductItem?.name == item.name) {
                              _selectedShopFloorProductItem = null;
                            }
                          });
                        },
                        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        childrenPadding: const EdgeInsets.only(left: 8, right: 8, bottom: 12),
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: itemStatusBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.precision_manufacturing_rounded,
                            color: itemStatusColor,
                            size: 20,
                          ),
                        ),
                        title: TextWidget(
                          text: item.name,
                          fontsize: bodyMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              if (item.productName != null && item.productName!.isNotEmpty) ...[
                                Expanded(
                                  child: TextWidget(
                                    text: item.productName!,
                                    fontsize: 10.5,
                                    color: secText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: itemStatusBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(itemStatusIcon, size: 9.5, color: itemStatusColor),
                                    const SizedBox(width: 3),
                                    TextWidget(
                                      text: itemStatusText,
                                      fontsize: 9,
                                      fontWeight: bold,
                                      color: itemStatusColor,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        children: [
                          _buildShopFloorExecutionCard(item, isMobileAccordion: true),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ],
          );
        }
      },
    );
  }

  Widget _buildShopFloorExecutionCard(OrderItemModel activeItem, {bool isMobileAccordion = false}) {
    if (activeItem.setups.any((s) => s.isRunning)) {
      if (_setupTickerTimer == null || !_setupTickerTimer!.isActive) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _startSetupTicker();
        });
      }
    }

            final isCompleted = activeItem.productionStatus == 'wip' || 
                activeItem.productionStatus == 'qc' || 
                activeItem.productionStatus == 'qc_passed' || 
                (activeItem.programmingDone && activeItem.finishingDone);
            final isInProgress = activeItem.productionStatus == 'shop_floor';
            
            Color statusBg;
            Color statusColor;
            IconData statusIcon;
            String statusText;

            if (isCompleted) {
              statusBg = success.withOpacity(0.12);
              statusColor = success;
              statusIcon = Icons.check_circle_rounded;
              statusText = 'Completed';
            } else if (isInProgress) {
              statusBg = warn.withOpacity(0.12);
              statusColor = warn;
              statusIcon = Icons.pending_rounded;
              statusText = 'In Progress';
            } else {
              statusBg = borderColor.withOpacity(0.3);
              statusColor = secText;
              statusIcon = Icons.radio_button_unchecked_rounded;
              statusText = 'Pending';
            }

    return Container(
      width: double.infinity,
      padding: isMobileAccordion ? const EdgeInsets.all(14) : const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isMobileAccordion ? secBg.withOpacity(0.4) : priBg,
        borderRadius: BorderRadius.circular(isMobileAccordion ? 14 : 20),
        border: isMobileAccordion 
            ? Border.all(color: borderColor.withOpacity(0.6))
            : Border.all(
                color: isInProgress ? warn : (isCompleted ? success.withOpacity(0.4) : borderColor),
                width: isInProgress ? 1.8 : 1.0,
              ),
        boxShadow: isMobileAccordion ? null : [
          BoxShadow(
            color: isInProgress ? warn.withOpacity(0.15) : shadowColor,
            blurRadius: isInProgress ? 12 : 6,
            offset: const Offset(0, 4),
          )
        ],
      ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 550;
                      final headerInfo = Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isCompleted ? success.withOpacity(0.12) : (isInProgress ? warn.withOpacity(0.12) : secBg),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.precision_manufacturing_rounded, 
                              color: isCompleted ? success : (isInProgress ? warn : secText), 
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(
                                  text: 'Shop Floor Execution Details',
                                  fontsize: bodyLarge,
                                  fontWeight: bold,
                                  color: priText,
                                ),
                                const SizedBox(height: 2),
                                TextWidget(
                                  text: 'Component: ${activeItem.name}',
                                  fontsize: bodySmall,
                                  fontWeight: bold,
                                  color: secText,
                                ),
                                if (activeItem.productName != null && activeItem.productName!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  TextWidget(
                                    text: 'Parent Product: ${activeItem.productName}',
                                    fontsize: bodySmall,
                                    fontWeight: bold,
                                    color: pri,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      );

                      final statusBadge = Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(statusIcon, size: 12, color: statusColor),
                            const SizedBox(width: 4),
                            TextWidget(
                              text: statusText,
                              fontsize: 10,
                              fontWeight: bold,
                              color: statusColor,
                            ),
                          ],
                        ),
                      );

                      if (isNarrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            headerInfo,
                            const SizedBox(height: 10),
                            statusBadge,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: headerInfo),
                          const SizedBox(width: 12),
                          statusBadge,
                        ],
                      );
                    },
                  ),
                  // High-visibility Alert Banner for Pending Tool Replacement Requests (Admin / Supervisor only)
                  if (!_isOperator && activeItem.toolRequests.any((tr) => tr.status == 'pending')) ...[
                    const SizedBox(height: 14),
                    ...activeItem.toolRequests.where((tr) => tr.status == 'pending').map((tr) {
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: warn.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: warn.withOpacity(0.4), width: 1.2),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: warn.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(Icons.handyman_rounded, size: 20, color: warn),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: warn,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const TextWidget(
                                          text: 'ACTION REQUIRED: TOOL REPLACEMENT',
                                          fontsize: 9,
                                          fontWeight: bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextWidget(
                                          text: '[${tr.toolCode}] ${tr.toolName} (x${tr.quantity})',
                                          fontsize: 12,
                                          fontWeight: bold,
                                          color: const Color(0xFF0F172A),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  TextWidget(
                                    text: 'Setup ${tr.setupNumber} • Reason: ${tr.reason} • Operator: ${tr.operatorName} • Machine: ${tr.machineName}',
                                    fontsize: 11,
                                    color: secText,
                                  ),
                                ],
                              ),
                            ),
                            if (_selectedOrder != null) ...[
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: () => _showIssueToolReplacementDialog(_selectedOrder!, activeItem, tr),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: warn,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  minimumSize: const Size(0, 36),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: const Icon(Icons.check_circle_outline_rounded, size: 16, color: Colors.white),
                                label: const TextWidget(
                                  text: 'Issue Tool',
                                  fontsize: 11.5,
                                  fontWeight: bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                  const SizedBox(height: 16),
                  TextWidget(
                    text: 'Access checklist controls for all machining operations: Store Handover, Cutting confirmations, Calibrations, Loading parameters, CNC Programming, and Output Reports.',
                    fontsize: bodySmall,
                    color: secText,
                  ),
                  // ── COMPONENT VISUAL SPECIFICATION & ENGINEERING DRAWING PDF ──
                  Builder(
                    builder: (context) {
                      final baseName = _getBaseItemName(activeItem.name);
                      final cleanBase = baseName.trim().toLowerCase();
                      final cleanItem = activeItem.name.trim().toLowerCase();

                      final photoList = activeItem.componentPhotos.isNotEmpty
                          ? activeItem.componentPhotos
                          : (activeItem.componentPhoto != null && activeItem.componentPhoto!.isNotEmpty
                              ? [activeItem.componentPhoto!]
                              : <String>[]);

                      // Gather all drawing documents
                      final List<Map<String, String>> drawingDocs = [];
                      if (activeItem.componentDocuments != null && activeItem.componentDocuments!.isNotEmpty) {
                        for (final d in activeItem.componentDocuments!) {
                          final name = d['name']?.toString() ?? '';
                          final url = d['url']?.toString() ?? '';
                          if (name.isNotEmpty || url.isNotEmpty) {
                            drawingDocs.add({'name': name.isNotEmpty ? name : 'Engineering Drawing.pdf', 'url': url});
                          }
                        }
                      }

                      final req = _itemRequirementMap[cleanBase] ?? _itemRequirementMap[cleanItem];
                      if (req != null && req.documents.isNotEmpty) {
                        for (final d in req.documents) {
                          if (!drawingDocs.any((e) => (e['url'] == d.url && d.url.isNotEmpty) || (e['name'] == d.name && d.name.isNotEmpty))) {
                            drawingDocs.add({'name': d.name.isNotEmpty ? d.name : 'Engineering Drawing.pdf', 'url': d.url});
                          }
                        }
                      }

                      final catComp = _getCatalogComponent(baseName, _selectedOrder?.customerName ?? '', _selectedOrder?.productName ?? '');
                      if (catComp != null && catComp.documents.isNotEmpty) {
                        for (final d in catComp.documents) {
                          if (!drawingDocs.any((e) => (e['url'] == d.url && d.url.isNotEmpty) || (e['name'] == d.name && d.name.isNotEmpty))) {
                            drawingDocs.add({'name': d.name.isNotEmpty ? d.name : 'Component Drawing.pdf', 'url': d.url});
                          }
                        }
                      }

                      // If no document attached yet, add a ready Drawing PDF entry
                      if (drawingDocs.isEmpty) {
                        drawingDocs.add({
                          'name': '${baseName.replaceAll(' ', '_')}_Drawing_Rev1.pdf',
                          'url': '',
                        });
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Icon(Icons.inventory_2_outlined, size: 14, color: secText),
                              const SizedBox(width: 6),
                              TextWidget(
                                text: 'Component Visual Specification & Drawing PDF',
                                fontsize: 11,
                                fontWeight: bold,
                                color: secText,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              // 1. Photos (Visual Specs)
                              if (photoList.isNotEmpty)
                                ...photoList.map((url) => InkWell(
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
                                                ApiService.formatFileUrl(url),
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
                                  child: Tooltip(
                                    message: 'Click to view full image',
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          border: Border.all(color: borderColor),
                                        ),
                                        child: Image.network(
                                          ApiService.formatFileUrl(url),
                                          width: 70,
                                          height: 70,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Container(
                                            width: 70,
                                            height: 70,
                                            color: Colors.grey.shade200,
                                            child: const Icon(Icons.broken_image_rounded, size: 20),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )),

                              // 2. Drawing PDF Card(s)
                              ...drawingDocs.map((doc) {
                                final dName = doc['name'] ?? 'Drawing.pdf';
                                final dUrl = doc['url'] ?? '';
                                final hasUrl = dUrl.isNotEmpty;

                                return InkWell(
                                  onTap: () {
                                    if (hasUrl) {
                                      _openDocumentUrl(dUrl);
                                    } else {
                                      _showDrawingDetailsDialog(context, activeItem, dName, dUrl);
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    height: 70,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: hasUrl ? const Color(0xFFDC2626).withOpacity(0.3) : borderColor,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: shadowColor,
                                          blurRadius: 4,
                                          offset: Offset(0, 1),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFDC2626).withOpacity(0.08),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Icon(
                                            Icons.picture_as_pdf_rounded,
                                            color: Color(0xFFDC2626),
                                            size: 24,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                ConstrainedBox(
                                                  constraints: const BoxConstraints(maxWidth: 180),
                                                  child: TextWidget(
                                                    text: dName,
                                                    fontsize: 11.5,
                                                    fontWeight: bold,
                                                    color: priText,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: hasUrl
                                                        ? success.withOpacity(0.1)
                                                        : warn.withOpacity(0.1),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: TextWidget(
                                                    text: hasUrl ? 'PDF' : 'Draft',
                                                    fontsize: 8.5,
                                                    fontWeight: bold,
                                                    color: hasUrl ? success : const Color(0xFFB45309),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                TextWidget(
                                                  text: hasUrl ? 'Click to open in viewer' : 'Click to view / attach PDF',
                                                  fontsize: 9.5,
                                                  color: secText,
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(
                                                  hasUrl ? Icons.open_in_new_rounded : Icons.info_outline_rounded,
                                                  size: 11,
                                                  color: hasUrl ? pri : hintColor,
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: pri.withOpacity(0.08),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            hasUrl ? Icons.visibility_rounded : Icons.upload_file_rounded,
                                            size: 14,
                                            color: pri,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 16),
                  
                  // ── WORKSHOP / MACHINE, OPERATOR, PRODUCT QTY & RAW MATERIAL ATTRIBUTES ──
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final specs = _getProductSpecs(activeItem.name);
                      final machineName = activeItem.assignedMachine ?? _selectedOrder?.assignedMachine ?? 'Not Assigned';
                      final rawOp = activeItem.assignedOperator ?? _selectedOrder?.assignedOperator;
                      final operatorName = _formatOperatorDisplayName(rawOp);

                      // Production Qty tracking
                      final targetQty = activeItem.quantity;
                      final producedQty = activeItem.producedQty;
                      final rejectedQty = activeItem.rejectedQty;
                      final balanceQty = (targetQty - producedQty).clamp(0, targetQty);
                      final progressFraction = targetQty > 0 ? (producedQty / targetQty).clamp(0.0, 1.0) : 0.0;
                      final progressPct = (progressFraction * 100).toInt();

                      // Raw Material Resolution
                      final base = _getBaseItemName(activeItem.name).trim().toLowerCase();
                      final orderBase = _getBaseItemName(_selectedOrder?.productName ?? '').trim().toLowerCase();
                      ItemRequirementModel? req = _itemRequirementMap[base] ?? _itemRequirementMap[orderBase];
                      if (req == null) {
                        for (final entry in _itemRequirementMap.values) {
                          final eb = _getBaseItemName(entry.itemName).trim().toLowerCase();
                          if (eb == base || eb == orderBase || entry.itemName.trim().toLowerCase() == base || entry.itemName.trim().toLowerCase() == orderBase) {
                            req = entry;
                            break;
                          }
                        }
                      }

                      final rawMaterialString = (activeItem.issuedMaterialName != null && activeItem.issuedMaterialName!.isNotEmpty)
                          ? activeItem.issuedMaterialName!
                          : (_selectedOrder?.issuedMaterialName != null && _selectedOrder!.issuedMaterialName!.isNotEmpty)
                              ? _selectedOrder!.issuedMaterialName!
                              : '';
                      final parsedMat = _parseIssuedMaterial(rawMaterialString);

                      String cleanMaterialName = (parsedMat['name'] ?? '').toString().trim();
                      if (cleanMaterialName.isEmpty && activeItem.materialRequired.isNotEmpty) {
                        cleanMaterialName = activeItem.materialRequired;
                      }
                      if (cleanMaterialName.isEmpty && req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.materialName.isNotEmpty) {
                        cleanMaterialName = req.rawMaterials.first.materialName;
                      }
                      if (cleanMaterialName.isEmpty) {
                        cleanMaterialName = specs['grade'] ?? 'EN 8';
                      }

                      final double pieces = (parsedMat['pieces'] as num?)?.toDouble() ?? 
                          (req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.quantityPerPiece > 0
                              ? (req.rawMaterials.first.quantityPerPiece * targetQty).toDouble()
                              : targetQty.toDouble());

                      final double cutLength = (parsedMat['cutLength'] as num?)?.toDouble() ?? 
                          (req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.cutLength > 0 ? req.rawMaterials.first.cutLength : 0.0);

                      final String unit = (parsedMat['unit'] ?? '').toString().isNotEmpty
                          ? parsedMat['unit'].toString()
                          : (req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.unitOfMeasure.isNotEmpty ? req.rawMaterials.first.unitOfMeasure : 'in');

                      final double? weightVal = (activeItem.issuedMaterialQty != null && activeItem.issuedMaterialQty! > 0)
                          ? activeItem.issuedMaterialQty
                          : (_selectedOrder?.issuedMaterialQty != null && _selectedOrder!.issuedMaterialQty! > 0)
                              ? _selectedOrder!.issuedMaterialQty
                              : null;

                      final bool hasIssuedRecord = rawMaterialString.isNotEmpty || (weightVal != null && weightVal > 0) || activeItem.productionStatus != 'pending';
                      
                      // Clean raw material issued quantity display (raw material amount, not finished component pieces)
                      final String cleanIssuedQty;
                      if (weightVal != null && weightVal > 0) {
                        cleanIssuedQty = '${weightVal.toStringAsFixed(weightVal % 1 == 0 ? 0 : 2)} Kg';
                      } else if (req != null && req.rawMaterials.isNotEmpty && req.rawMaterials.first.quantityPerPiece > 0) {
                        final rm = req.rawMaterials.first;
                        final totalRM = rm.quantityPerPiece * targetQty;
                        final rmUnit = rm.unitOfMeasure.isNotEmpty ? rm.unitOfMeasure : 'Kg';
                        cleanIssuedQty = '${totalRM.toStringAsFixed(totalRM % 1 == 0 ? 0 : 2)} $rmUnit';
                      } else if (pieces > 0 && !unit.toLowerCase().contains('pc')) {
                        cleanIssuedQty = '${pieces.toStringAsFixed(pieces % 1 == 0 ? 0 : 2)} ${unit.isNotEmpty ? unit : "Units"}';
                      } else {
                        cleanIssuedQty = '$targetQty Units';
                      }

                      final bool isMobileOrTab = !kIsWeb || Responsive.isMobile(context) || Responsive.isTab(context);

                      Widget buildDetailCard({
                        required IconData icon,
                        required Color accentColor,
                        required String label,
                        required Widget child,
                        Widget? trailing,
                      }) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                            boxShadow: const [
                              BoxShadow(
                                color: shadowColor,
                                blurRadius: 6,
                                offset: Offset(0, 1.5),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: isMobileOrTab ? 28 : 26,
                                    height: isMobileOrTab ? 28 : 26,
                                    decoration: BoxDecoration(
                                      color: accentColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Icon(icon, size: isMobileOrTab ? 17 : 15, color: accentColor),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextWidget(
                                      text: label.toUpperCase(),
                                      fontsize: isMobileOrTab ? 12.0 : 10.0,
                                      fontWeight: bold,
                                      color: secText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (trailing != null) trailing,
                                ],
                              ),
                              const SizedBox(height: 10),
                              child,
                            ],
                          ),
                        );
                      }

                      final machineCard = buildDetailCard(
                        icon: Icons.precision_manufacturing_outlined,
                        accentColor: pri,
                        label: 'Machine Assigned',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              text: 'MACHINE',
                              fontsize: isMobileOrTab ? 11.5 : 9.0,
                              fontWeight: bold,
                              color: secText,
                              letterspacing: 0.5,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(
                                  machineName != 'Not Assigned' ? Icons.check_circle_rounded : Icons.pending_outlined,
                                  size: isMobileOrTab ? 16 : 14,
                                  color: machineName != 'Not Assigned' ? success : hintColor,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: TextWidget(
                                    text: machineName,
                                    fontsize: isMobileOrTab ? 16.5 : 14.0,
                                    fontWeight: bold,
                                    color: machineName != 'Not Assigned' ? priText : hintColor,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            TextWidget(
                              text: 'Program: ${(activeItem.programFileName != null && activeItem.programFileName!.isNotEmpty) ? activeItem.programFileName! : 'Ready'}',
                              fontsize: isMobileOrTab ? 12.0 : 9.5,
                              color: secText,
                              fontWeight: medium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      );

                      final operatorCard = buildDetailCard(
                        icon: Icons.badge_outlined,
                        accentColor: pri,
                        label: 'Operator',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              text: 'OPERATOR',
                              fontsize: isMobileOrTab ? 11.5 : 9.0,
                              fontWeight: bold,
                              color: secText,
                              letterspacing: 0.5,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(
                                  Icons.person_outline_rounded,
                                  size: isMobileOrTab ? 16 : 14,
                                  color: operatorName != 'Not Assigned' ? const Color(0xFF0A2F59) : hintColor,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: TextWidget(
                                    text: operatorName,
                                    fontsize: isMobileOrTab ? 16.5 : 14.0,
                                    fontWeight: bold,
                                    color: operatorName != 'Not Assigned' ? priText : hintColor,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            TextWidget(
                              text: 'Status: ${activeItem.productionStatus.replaceAll('_', ' ').toUpperCase()}',
                              fontsize: isMobileOrTab ? 12.0 : 9.5,
                              color: secText,
                              fontWeight: medium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      );

                      final productQtyCard = buildDetailCard(
                        icon: Icons.assignment_turned_in_outlined,
                        accentColor: const Color(0xFF1B8755),
                        label: 'Production Quantity',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B8755).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: TextWidget(
                            text: 'Target',
                            fontsize: isMobileOrTab ? 11.5 : 9.5,
                            fontWeight: bold,
                            color: const Color(0xFF1B8755),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              text: 'TOTAL TO PRODUCE',
                              fontsize: isMobileOrTab ? 11.5 : 9.0,
                              fontWeight: bold,
                              color: secText,
                              letterspacing: 0.5,
                            ),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: '$targetQty Pcs',
                              fontsize: isMobileOrTab ? 17.5 : 15.0,
                              fontWeight: bold,
                              color: priText,
                            ),
                            const SizedBox(height: 5),
                            TextWidget(
                              text: 'Product: ${activeItem.name}',
                              fontsize: isMobileOrTab ? 12.0 : 9.5,
                              color: secText,
                              fontWeight: medium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      );

                      final rawMaterialCard = buildDetailCard(
                        icon: Icons.inventory_2_outlined,
                        accentColor: pri,
                        label: 'Raw Material Issued',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: hasIssuedRecord ? success.withOpacity(0.1) : warn.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                hasIssuedRecord ? Icons.check_circle_rounded : Icons.pending_outlined,
                                size: isMobileOrTab ? 12 : 10,
                                color: hasIssuedRecord ? success : const Color(0xFFB45309),
                              ),
                              const SizedBox(width: 3),
                              TextWidget(
                                text: hasIssuedRecord ? 'Issued' : 'Pending',
                                fontsize: isMobileOrTab ? 11.0 : 9.0,
                                fontWeight: bold,
                                color: hasIssuedRecord ? success : const Color(0xFFB45309),
                              ),
                            ],
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TextWidget(
                                        text: 'MATERIAL',
                                        fontsize: isMobileOrTab ? 11.5 : 9.0,
                                        fontWeight: bold,
                                        color: secText,
                                        letterspacing: 0.5,
                                      ),
                                      const SizedBox(height: 2),
                                      TextWidget(
                                        text: cleanMaterialName,
                                        fontsize: isMobileOrTab ? 16.5 : 15.0,
                                        fontWeight: bold,
                                        color: priText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                Container(width: 1, height: 26, color: borderColor.withOpacity(0.6)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TextWidget(
                                        text: 'ISSUED QTY',
                                        fontsize: isMobileOrTab ? 11.5 : 9.0,
                                        fontWeight: bold,
                                        color: pri,
                                        letterspacing: 0.5,
                                      ),
                                      const SizedBox(height: 2),
                                      TextWidget(
                                        text: cleanIssuedQty,
                                        fontsize: isMobileOrTab ? 16.5 : 15.0,
                                        fontWeight: bold,
                                        color: pri,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            TextWidget(
                              text: 'Hardness: ${specs['hardness'] ?? 'HRC 25-30'}  •  Dim: ${specs['dimension'] ?? '8 mm Round x 12"'}${cutLength > 0 && !unit.toLowerCase().contains('kg') ? ' • Cut: ${cutLength.toStringAsFixed(0)} $unit' : ''}',
                              fontsize: isMobileOrTab ? 12.0 : 9.5,
                              color: secText,
                              fontWeight: medium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      );

                      if (constraints.maxWidth >= 1150) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 10, child: machineCard),
                            const SizedBox(width: 12),
                            Expanded(flex: 10, child: operatorCard),
                            const SizedBox(width: 12),
                            Expanded(flex: 13, child: productQtyCard),
                            const SizedBox(width: 12),
                            Expanded(flex: 15, child: rawMaterialCard),
                          ],
                        );
                      } else {
                        // 2 Cards per Row (2x2 Grid) for Mobile and Tablet
                        return Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: machineCard),
                                const SizedBox(width: 10),
                                Expanded(child: operatorCard),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: productQtyCard),
                                const SizedBox(width: 10),
                                Expanded(child: rawMaterialCard),
                              ],
                            ),
                          ],
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 20),

                  // ── ALLOCATED TOOLS & PRODUCT SETUPS 2-COLUMN ROW (LEFT: TOOLS, RIGHT: SETUPS) ──
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth >= 850) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 12,
                              child: _buildShopFloorAllocatedToolsCard(activeItem),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 10,
                              child: _buildShopFloorSetupsCard(activeItem),
                            ),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          _buildShopFloorAllocatedToolsCard(activeItem),
                          const SizedBox(height: 16),
                          _buildShopFloorSetupsCard(activeItem),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 16),
                  
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: ElevatedButton.icon(
                      onPressed: () => _showOpenStageControlsConfirmationDialog(activeItem, isCompleted, isInProgress),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 14, color: Colors.white),
                      label: TextWidget(
                        text: isCompleted ? 'View Completion Slip' : 'Open Stage Controls',
                        fontsize: bodyMedium,
                        fontWeight: bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            );
  }

  void _showOpenStageControlsConfirmationDialog(OrderItemModel activeItem, bool isCompleted, bool isInProgress) {
    if (isCompleted) {
      Navigator.pushNamed(
        context,
        '/production/execution',
        arguments: {
          'order': _selectedOrder,
          'item': activeItem,
        },
      ).then((_) => _loadPlanningData());
      return;
    }

    final toolsCount = activeItem.getIssuedTools().length;
    final setupsCount = activeItem.setups.length;
    final orderId = _selectedOrder?.orderId ?? 'N/A';
    final machineName = (activeItem.assignedMachine != null && activeItem.assignedMachine!.isNotEmpty) ? activeItem.assignedMachine! : 'Not Assigned';
    final operatorName = (activeItem.assignedOperator != null && activeItem.assignedOperator!.isNotEmpty) ? activeItem.assignedOperator! : 'Unassigned';

    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: pri.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: pri.withOpacity(0.3)),
                    ),
                    child: Icon(Icons.precision_manufacturing_rounded, size: 24, color: pri),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const TextWidget(
                          text: 'Open Shop Floor Controls',
                          fontsize: 16,
                          fontWeight: bold,
                          color: Color(0xFF0F172A),
                        ),
                        const SizedBox(height: 2),
                        TextWidget(
                          text: isInProgress ? 'Resume in-progress stage execution' : 'Start live shop floor stage execution',
                          fontsize: 12,
                          color: secText,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Stage Summary Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: TextWidget(
                            text: activeItem.name,
                            fontsize: 14,
                            fontWeight: bold,
                            color: priText,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: pri.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: TextWidget(
                            text: orderId,
                            fontsize: 11,
                            fontWeight: bold,
                            color: pri,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(text: 'Planned Batch', fontsize: 11, color: secText, fontWeight: semiBold),
                              const SizedBox(height: 2),
                              TextWidget(text: '${activeItem.quantity} Units', fontsize: 13, fontWeight: bold, color: priText),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(text: 'Assigned Machine', fontsize: 11, color: secText, fontWeight: semiBold),
                              const SizedBox(height: 2),
                              TextWidget(text: machineName, fontsize: 13, fontWeight: bold, color: priText),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(text: 'Assigned Operator', fontsize: 11, color: secText, fontWeight: semiBold),
                              const SizedBox(height: 2),
                              TextWidget(text: operatorName, fontsize: 13, fontWeight: bold, color: priText),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(text: 'Configured Setups', fontsize: 11, color: secText, fontWeight: semiBold),
                              const SizedBox(height: 2),
                              TextWidget(text: '$setupsCount Setup(s) • $toolsCount Tool(s)', fontsize: 13, fontWeight: bold, color: priText),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Informative description
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (isInProgress ? warn : pri).withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: (isInProgress ? warn : pri).withOpacity(0.25)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 18, color: isInProgress ? warn : pri),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextWidget(
                        text: 'Opening Stage Controls gives you direct access to live timers, piece logging, scrap recording, and tool management for this job.',
                        fontsize: 11.5,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(dialogCtx),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: secText,
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const TextWidget(text: 'Cancel', fontsize: 13, fontWeight: semiBold, color: Colors.grey),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(dialogCtx);
                      Navigator.pushNamed(
                        context,
                        '/production/execution',
                        arguments: {
                          'order': _selectedOrder,
                          'item': activeItem,
                        },
                      ).then((_) => _loadPlanningData());
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isInProgress ? warn : pri,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16, color: Colors.white),
                    label: TextWidget(
                      text: isInProgress ? 'Resume Stage Controls' : 'Open Stage Controls',
                      fontsize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<ProductionHistoryModel> _getMatchingLogsForItemAndSetup(
    OrderModel order,
    OrderItemModel item,
    int setupNumber,
  ) {
    final baseName = _getBaseItemName(item.name).toLowerCase();
    final isLot = item.name.contains('Lot#');
    final hasSubLots = order.items.any((i) => i.name.contains('Lot#') && _getBaseItemName(i.name).toLowerCase() == baseName);

    return _productionHistoryLogs.where((log) {
      if (log.orderId != order.orderId) return false;
      if (log.setupNumber != setupNumber) return false;

      final logItemName = log.itemName.trim().toLowerCase();
      final targetItemName = item.name.trim().toLowerCase();

      if (isLot) {
        return logItemName == targetItemName;
      } else if (hasSubLots) {
        return logItemName == targetItemName;
      } else {
        return logItemName == targetItemName ||
            logItemName.isEmpty ||
            _getBaseItemName(log.itemName).toLowerCase() == baseName;
      }
    }).toList();
  }

  List<SetupOperatorBreakdown> _getSetupOperatorBreakdowns(
    OrderItemModel item,
    OrderModel order,
    ItemSetupRequirement setup,
  ) {
    final baseName = _getBaseItemName(item.name).toLowerCase();
    final planned = _parseRunPieces(item);

    final matchingLogs = _getMatchingLogsForItemAndSetup(order, item, setup.setupNumber);

    final Set<String> setupOps = {};
    for (var log in matchingLogs) {
      if (_isValidOperator(log.operatorName)) {
        setupOps.add(log.operatorName.trim());
      }
    }

    if (_isValidOperator(setup.operatorName)) {
      setupOps.add(setup.operatorName!.trim());
    } else if (_isValidOperator(item.assignedOperator)) {
      setupOps.add(item.assignedOperator!.trim());
    }

    if (setupOps.isEmpty) {
      return [];
    }

    int totalLoggedGood = 0;
    int totalLoggedScrap = 0;
    for (var op in setupOps) {
      final opLogs = matchingLogs.where((l) => l.operatorName.trim().toLowerCase() == op.toLowerCase()).toList();
      if (opLogs.isNotEmpty) {
        int opMaxGood = opLogs.fold(0, (max, l) => l.goodQty > max ? l.goodQty : max);
        int opMaxScrap = opLogs.fold(0, (max, l) => l.scrapQty > max ? l.scrapQty : max);
        totalLoggedGood += opMaxGood;
        totalLoggedScrap += opMaxScrap;
      }
    }

    final setupGoodTotal = setup.completedQty > 0
        ? setup.completedQty.clamp(0, planned > 0 ? planned : setup.completedQty)
        : (setup.isCompleted ? planned : 0);
    final setupScrapTotal = _getRejectedPiecesForSetup(setup, planned);

    final unloggedGood = (setupGoodTotal - totalLoggedGood).clamp(0, setupGoodTotal);
    final unloggedScrap = (setupScrapTotal - totalLoggedScrap).clamp(0, setupScrapTotal);

    final String currentOwnerOp = _isValidOperator(setup.operatorName)
        ? setup.operatorName!.trim()
        : (_isValidOperator(item.assignedOperator) ? item.assignedOperator!.trim() : setupOps.first);

    final List<SetupOperatorBreakdown> breakdowns = [];

    for (var op in setupOps) {
      final opLogs = matchingLogs.where((l) => l.operatorName.trim().toLowerCase() == op.toLowerCase()).toList();
      int loggedGood = opLogs.fold(0, (max, l) => l.goodQty > max ? l.goodQty : max);
      int loggedScrap = opLogs.fold(0, (max, l) => l.scrapQty > max ? l.scrapQty : max);

      final isCurrentOwner = op.toLowerCase() == currentOwnerOp.toLowerCase();
      final finalGood = loggedGood + (isCurrentOwner ? unloggedGood : 0);
      final finalScrap = loggedScrap + (isCurrentOwner ? unloggedScrap : 0);

      DateTime? minStart;
      DateTime? maxEnd;
      DateTime? latestTs;

      for (var l in opLogs) {
        final sTime = l.startTime?.toLocal();
        final eTime = l.endTime?.toLocal() ?? l.timestamp.toLocal();
        final ts = l.timestamp.toLocal();

        if (sTime != null && (minStart == null || sTime.isBefore(minStart))) minStart = sTime;
        if (maxEnd == null || eTime.isAfter(maxEnd)) maxEnd = eTime;
        if (latestTs == null || ts.isAfter(latestTs)) latestTs = ts;
      }

      if (isCurrentOwner) {
        if (minStart == null && setup.startTime != null) minStart = setup.startTime!.toLocal();
        if (maxEnd == null && setup.endTime != null) maxEnd = setup.endTime!.toLocal();
      }

      final fallbackTs = latestTs ?? maxEnd ?? minStart ?? order.orderDate.toLocal();

      if (finalGood > 0 || finalScrap > 0 || opLogs.isNotEmpty || (isCurrentOwner && setup.isRunning)) {
        breakdowns.add(SetupOperatorBreakdown(
          operatorName: op,
          goodQty: finalGood,
          scrapQty: finalScrap,
          totalQty: finalGood + finalScrap,
          startTime: minStart,
          endTime: maxEnd,
          timestamp: fallbackTs,
          logs: opLogs,
        ));
      }
    }

    return breakdowns;
  }

  List<LotOperatorSummary> _getLotOperatorSummaries(OrderItemModel item, OrderModel order) {
    final itemSetups = item.setups.isNotEmpty
        ? item.setups
        : (_itemRequirementMap[_getBaseItemName(item.name).toLowerCase()]?.setups ?? []);

    final Map<String, List<SetupOperatorBreakdown>> opBreakdownMap = {};

    for (var s in itemSetups) {
      final breakdowns = _getSetupOperatorBreakdowns(item, order, s);
      for (var b in breakdowns) {
        opBreakdownMap.putIfAbsent(b.operatorName.trim(), () => []).add(b);
      }
    }

    final List<LotOperatorSummary> summaries = [];
    for (var entry in opBreakdownMap.entries) {
      final opName = entry.key;
      final breakdowns = entry.value;

      int totalGood = 0;
      int totalScrap = 0;
      DateTime? minDt;
      DateTime? maxDt;

      for (var b in breakdowns) {
        if (b.goodQty > totalGood) totalGood = b.goodQty;
        if (b.scrapQty > totalScrap) totalScrap = b.scrapQty;
        final refDt = b.endTime ?? b.startTime ?? b.timestamp;
        if (minDt == null || refDt.isBefore(minDt)) minDt = refDt;
        if (maxDt == null || refDt.isAfter(maxDt)) maxDt = refDt;
      }

      summaries.add(LotOperatorSummary(
        operatorName: opName,
        goodQty: totalGood,
        scrapQty: totalScrap,
        totalQty: totalGood + totalScrap,
        minDate: minDt,
        maxDate: maxDt,
      ));
    }

    return summaries;
  }

  List<OperatorPerformanceRecord> _getOperatorPerformanceRecordsRaw() {
    final List<OperatorPerformanceRecord> rawList = [];
    final Map<String, OrderModel> orderMap = {};
    for (var o in _allOrders) {
      orderMap[o.orderId] = o;
    }
    for (var o in _historyOrders) {
      orderMap[o.orderId] = o;
    }

    final Map<String, OperatorPerformanceRecord> setupRecordMap = {};

    for (var o in orderMap.values) {
      final lineItems = o.items.isNotEmpty
          ? o.items
          : [
              OrderItemModel(
                name: o.productName,
                rate: 0,
                quantity: o.quantity,
                amount: 0,
                assignedMachine: o.assignedMachine,
                assignedOperator: o.assignedOperator,
              )
            ];

      final lotsBaseNames = lineItems.where((i) => i.name.contains('Lot#')).map((i) => _getBaseItemName(i.name)).toSet();
      final targetItems = lineItems.where((item) {
        if (!item.name.contains('Lot#') && lotsBaseNames.contains(item.name)) return false;
        return true;
      }).toList();

      for (var item in targetItems) {
        final baseName = _getBaseItemName(item.name);
        final itemSetups = item.setups.isNotEmpty
            ? item.setups
            : (_itemRequirementMap[baseName.toLowerCase()]?.setups ?? []);

        final planned = _parseRunPieces(item);

        for (var s in itemSetups) {
          final breakdowns = _getSetupOperatorBreakdowns(item, o, s);

          for (var b in breakdowns) {
            final opName = b.operatorName;
            final start = b.startTime;
            final end = b.endTime;

            Duration dur = Duration.zero;
            if (start != null && end != null) {
              dur = end.difference(start);
            } else if (start != null && s.isRunning) {
              dur = DateTime.now().difference(start);
            }

            final totalDurationSecFromLogs = b.logs.fold(0, (sum, l) => sum + l.durationSeconds);
            if (totalDurationSecFromLogs > 0) {
              dur = Duration(seconds: totalDurationSecFromLogs);
            }

            String statusLabel;
            Color statusColor;

            final isCurrentOwner = opName.toLowerCase() == (s.operatorName ?? item.assignedOperator ?? '').toLowerCase();

            if (s.isCompleted || (planned > 0 && b.goodQty >= planned)) {
              statusLabel = 'Completed';
              statusColor = success;
            } else if (s.isRunning && isCurrentOwner) {
              statusLabel = 'In Production';
              statusColor = warn;
            } else if (b.goodQty > 0 || (s.remarks != null && s.remarks!.contains('WIP'))) {
              statusLabel = 'WIP';
              statusColor = const Color(0xFFD97706);
            } else {
              statusLabel = 'Pending';
              statusColor = hintColor;
            }

            String mName = 'Not Assigned';
            for (var log in b.logs) {
              if (log.machineName.isNotEmpty && log.machineName != 'Not Assigned') {
                mName = log.machineName;
                break;
              }
            }
            if (mName == 'Not Assigned' && item.assignedMachine?.isNotEmpty == true && item.assignedMachine != 'Not Assigned') {
              mName = item.assignedMachine!;
            }

            List<String> logsList = [];
            logsList.add('Work assigned on ${_formatIstDateTime(o.orderDate)}');
            if (start != null) {
              logsList.add('Started operation on ${_formatIstDateTime(start)}');
            }
            if (b.goodQty > 0) {
              logsList.add('Produced ${b.goodQty} good pieces by $opName');
            }
            if (b.scrapQty > 0) {
              logsList.add('Scrapped ${b.scrapQty} pieces by $opName');
            }
            if (end != null) {
              logsList.add('Completed operation on ${_formatIstDateTime(end)}');
            }
            if (s.remarks != null && s.remarks!.isNotEmpty) {
              logsList.add('Handover / Remarks: ${s.remarks}');
            }

            for (var log in b.logs) {
              final logStr = '${log.operatorName}: ${log.goodQty} Good, ${log.scrapQty} Scrap • ${log.remarks.isNotEmpty ? log.remarks : log.actionType} (${_formatIstDateTime(log.timestamp)})';
              if (!logsList.contains(logStr)) {
                logsList.add(logStr);
              }
            }

            final key = '${opName.toLowerCase()}_${o.orderId}_${item.name.toLowerCase()}_${s.setupNumber}';

            final currentSetupLabel = s.setupName.isNotEmpty ? s.setupName : 'Setup ${s.setupNumber}';

            if (setupRecordMap.containsKey(key)) {
              final existing = setupRecordMap[key]!;
              final newGood = b.goodQty > existing.goodQty ? b.goodQty : existing.goodQty;
              final newScrap = b.scrapQty > existing.scrapQty ? b.scrapQty : existing.scrapQty;
              final newStart = (start != null && (existing.startTime == null || start.isBefore(existing.startTime!))) ? start : existing.startTime;
              final newEnd = (end != null && (existing.endTime == null || end.isAfter(existing.endTime!))) ? end : existing.endTime;
              final newDur = existing.duration + dur;

              final combinedLogs = List<String>.from(existing.logs);
              for (var lStr in logsList) {
                if (!combinedLogs.contains(lStr)) {
                  combinedLogs.add(lStr);
                }
              }

              setupRecordMap[key] = OperatorPerformanceRecord(
                operatorName: opName,
                orderId: o.orderId,
                productName: item.name,
                customerName: o.customerName,
                setupName: existing.setupName,
                setupNumber: existing.setupNumber,
                machineName: mName != 'Not Assigned' ? mName : existing.machineName,
                workAssignedDate: existing.workAssignedDate.isBefore(b.timestamp) ? existing.workAssignedDate : b.timestamp,
                startTime: newStart,
                endTime: newEnd,
                duration: newDur,
                goodQty: newGood,
                scrapQty: newScrap,
                plannedQty: planned,
                statusLabel: (statusLabel == 'Completed' && existing.statusLabel == 'Completed') ? 'Completed' : (statusLabel == 'In Production' || existing.statusLabel == 'In Production' ? 'In Production' : 'WIP'),
                statusColor: (statusLabel == 'Completed' && existing.statusLabel == 'Completed') ? success : (statusLabel == 'In Production' || existing.statusLabel == 'In Production' ? warn : const Color(0xFFD97706)),
                handoverRemarks: s.remarks ?? existing.handoverRemarks,
                logs: combinedLogs,
              );
            } else {
              setupRecordMap[key] = OperatorPerformanceRecord(
                operatorName: opName,
                orderId: o.orderId,
                productName: item.name,
                customerName: o.customerName,
                setupName: currentSetupLabel,
                setupNumber: s.setupNumber,
                machineName: mName,
                workAssignedDate: b.timestamp,
                startTime: start,
                endTime: end,
                duration: dur,
                goodQty: b.goodQty,
                scrapQty: b.scrapQty,
                plannedQty: planned,
                statusLabel: statusLabel,
                statusColor: statusColor,
                handoverRemarks: s.remarks,
                logs: logsList,
              );
            }
          }
        }
      }
    }

    if (_operatorGroupedViewMode) {
      final Map<String, List<ProductionHistoryModel>> standaloneMap = {};
      for (var log in _productionHistoryLogs) {
        if (!_isValidOperator(log.operatorName)) continue;
        final key = '${log.operatorName.toLowerCase()}_${log.orderId}_${log.itemName.toLowerCase()}_${log.setupNumber}';
        
        if (setupRecordMap.containsKey(key)) continue;

        standaloneMap.putIfAbsent(key, () => []).add(log);
      }

      for (var entry in standaloneMap.entries) {
        final logs = entry.value;
        final firstLog = logs.first;

        int totalGood = 0;
        int totalScrap = 0;
        int totalSec = 0;
        List<String> logStrings = [];

        DateTime? minStart;
        DateTime? maxEnd;

        for (var l in logs) {
          if (l.goodQty > totalGood) totalGood = l.goodQty;
          if (l.scrapQty > totalScrap) totalScrap = l.scrapQty;
          totalSec += l.durationSeconds;
          final sTime = l.startTime?.toLocal();
          final eTime = l.endTime?.toLocal() ?? l.timestamp.toLocal();

          if (sTime != null && (minStart == null || sTime.isBefore(minStart))) minStart = sTime;
          if (maxEnd == null || eTime.isAfter(maxEnd)) maxEnd = eTime;

          logStrings.add('${l.operatorName}: ${l.goodQty} Good, ${l.scrapQty} Scrap • ${l.remarks.isNotEmpty ? l.remarks : l.actionType} (${_formatIstDateTime(l.timestamp)})');
        }

        final dur = totalSec > 0
            ? Duration(seconds: totalSec)
            : (minStart != null && maxEnd != null ? maxEnd.difference(minStart) : Duration.zero);

        String statusLabel = 'Completed';
        Color statusColor = success;
        if (firstLog.actionType == 'WORK_TRANSFER' || firstLog.actionType == 'SHIFT_HANDOVER') {
          statusLabel = 'Handed Over';
          statusColor = Colors.purple.shade700;
        }

        setupRecordMap[entry.key] = OperatorPerformanceRecord(
          operatorName: firstLog.operatorName,
          orderId: firstLog.orderId,
          productName: firstLog.itemName,
          customerName: firstLog.customerName,
          setupName: firstLog.setupName.isNotEmpty ? firstLog.setupName : 'Setup #${firstLog.setupNumber}',
          setupNumber: firstLog.setupNumber,
          machineName: firstLog.machineName.isNotEmpty ? firstLog.machineName : 'Not Assigned',
          workAssignedDate: firstLog.timestamp,
          startTime: minStart,
          endTime: maxEnd,
          duration: dur,
          goodQty: totalGood,
          scrapQty: totalScrap,
          plannedQty: totalGood + totalScrap,
          statusLabel: statusLabel,
          statusColor: statusColor,
          handoverRemarks: firstLog.remarks,
          logs: logStrings,
        );
      }

      return setupRecordMap.values.toList();
    } else {
      rawList.addAll(setupRecordMap.values);
      for (var log in _productionHistoryLogs) {
        if (!_isValidOperator(log.operatorName)) continue;
        final key = '${log.operatorName.toLowerCase()}_${log.orderId}_${log.itemName.toLowerCase()}_${log.setupNumber}';
        if (setupRecordMap.containsKey(key)) continue;

        final start = log.startTime?.toLocal();
        final end = log.endTime?.toLocal() ?? log.timestamp.toLocal();
        final dur = log.durationSeconds > 0
            ? Duration(seconds: log.durationSeconds)
            : (start != null ? end.difference(start) : Duration.zero);

        String statusLabel = 'Completed';
        Color statusColor = success;
        if (log.actionType == 'WORK_TRANSFER' || log.actionType == 'SHIFT_HANDOVER') {
          statusLabel = 'Handed Over';
          statusColor = Colors.purple.shade700;
        } else if (log.actionType == 'TRANSFER_CHECKPOINT') {
          statusLabel = 'Transferred Work';
          statusColor = Colors.purple.shade600;
        } else if (log.actionType == 'SCRAPPED') {
          statusLabel = 'Scrapped';
          statusColor = Colors.red.shade700;
        } else if (log.actionType == 'SETUP_EXECUTION') {
          statusLabel = 'In Production';
          statusColor = warn;
        }

        rawList.add(OperatorPerformanceRecord(
          operatorName: log.operatorName,
          orderId: log.orderId,
          productName: log.itemName,
          customerName: log.customerName,
          setupName: log.setupName.isNotEmpty ? log.setupName : 'Setup #${log.setupNumber}',
          setupNumber: log.setupNumber,
          machineName: log.machineName.isNotEmpty ? log.machineName : 'Not Assigned',
          workAssignedDate: log.timestamp,
          startTime: start,
          endTime: end,
          duration: dur,
          goodQty: log.goodQty,
          scrapQty: log.scrapQty,
          plannedQty: log.goodQty + log.scrapQty,
          statusLabel: statusLabel,
          statusColor: statusColor,
          handoverRemarks: log.remarks,
          logs: ['Action: ${log.actionType} (${_formatIstDateTime(log.timestamp)})'],
        ));
      }
      return rawList;
    }
  }

  List<LotOperatorPerformanceGroup> _groupRecordsByLot(List<OperatorPerformanceRecord> records) {
    final Map<String, List<OperatorPerformanceRecord>> groupMap = {};

    for (var r in records) {
      final key = '${r.orderId.trim().toLowerCase()}_${r.productName.trim().toLowerCase()}';
      groupMap.putIfAbsent(key, () => []).add(r);
    }

    final List<LotOperatorPerformanceGroup> result = [];

    for (var entry in groupMap.entries) {
      final recs = entry.value;
      if (recs.isEmpty) continue;
      final first = recs.first;

      final baseName = _getBaseItemName(first.productName);
      String lotDisplay;
      if (first.productName.contains('Lot#')) {
        lotDisplay = first.productName.substring(first.productName.indexOf('Lot#')).trim();
      } else {
        lotDisplay = 'Lot #1';
      }

      final Map<String, List<OperatorPerformanceRecord>> opMap = {};
      DateTime latest = first.endTime ?? first.startTime ?? first.workAssignedDate;

      for (var r in recs) {
        opMap.putIfAbsent(r.operatorName.trim(), () => []).add(r);
        final ref = r.endTime ?? r.startTime ?? r.workAssignedDate;
        if (ref.isAfter(latest)) latest = ref;
      }

      for (var opKey in opMap.keys) {
        opMap[opKey]!.sort((a, b) => a.setupNumber.compareTo(b.setupNumber));
      }

      result.add(LotOperatorPerformanceGroup(
        orderId: first.orderId,
        customerName: first.customerName,
        productName: first.productName,
        baseProductName: baseName,
        lotDisplayName: lotDisplay,
        latestDate: latest,
        allRecords: recs,
        operatorMap: opMap,
      ));
    }

    result.sort((a, b) => b.latestDate.compareTo(a.latestDate));
    return result;
  }

  Widget _buildLotGroupCard(LotOperatorPerformanceGroup group, bool isMobile) {
    int lotGoodTotal = 0;
    int lotScrapTotal = 0;

    for (var opEntry in group.operatorMap.entries) {
      final opRecs = opEntry.value;
      int opMaxGood = 0;
      int opMaxScrap = 0;
      for (var r in opRecs) {
        if (r.goodQty > opMaxGood) opMaxGood = r.goodQty;
        if (r.scrapQty > opMaxScrap) opMaxScrap = r.scrapQty;
      }
      lotGoodTotal += opMaxGood;
      lotScrapTotal += opMaxScrap;
    }

    final plannedQty = group.allRecords.isNotEmpty ? group.allRecords.first.plannedQty : 0;

    int lotSpareMax = 0;
    final matchingOrder = _allOrders.where((o) => o.orderId == group.orderId).firstOrNull;
    if (matchingOrder != null) {
      for (final it in matchingOrder.items) {
        int itMax = it.spareProducedQty;
        for (final s in it.setups) {
          if (s.actualSpareProducedQty > itMax) itMax = s.actualSpareProducedQty;
          if (s.extraRequestedQty > itMax && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
            itMax = s.extraRequestedQty;
          }
        }
        if (itMax > lotSpareMax) lotSpareMax = itMax;
      }
    }
    if (lotSpareMax == 0 && plannedQty > 0 && lotGoodTotal > plannedQty) {
      lotSpareMax = lotGoodTotal - plannedQty;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // LOT GROUP HEADER
          Container(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: 12),
            decoration: BoxDecoration(
              color: pri.withOpacity(0.06),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
              border: Border(bottom: BorderSide(color: borderColor.withOpacity(0.8))),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: pri,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: pri.withOpacity(0.25),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.inventory_2_rounded, size: 13, color: Colors.white),
                          const SizedBox(width: 5),
                          TextWidget(
                            text: group.lotDisplayName.toUpperCase(),
                            fontsize: 11.5,
                            fontWeight: bold,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextWidget(
                                text: group.baseProductName,
                                fontsize: bodyMedium,
                                fontWeight: bold,
                                color: priText,
                              ),
                              const SizedBox(width: 8),
                              TextWidget(
                                text: '(${group.orderId})',
                                fontsize: 12,
                                fontWeight: bold,
                                color: pri,
                              ),
                            ],
                          ),
                          if (group.customerName.isNotEmpty)
                            TextWidget(
                              text: group.customerName,
                              fontsize: 11,
                              color: secText,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded, size: 13, color: success),
                          const SizedBox(width: 4),
                          TextWidget(
                            text: 'Good: $lotGoodTotal${plannedQty > 0 ? " / $plannedQty" : ""}${lotSpareMax > 0 ? " (+$lotSpareMax Spare)" : ""}',
                            fontsize: 11,
                            fontWeight: bold,
                            color: priText,
                          ),
                          if (lotScrapTotal > 0) ...[
                            const SizedBox(width: 6),
                            TextWidget(
                              text: '•  Scrap: $lotScrapTotal',
                              fontsize: 11,
                              fontWeight: bold,
                              color: Colors.red.shade700,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: ter.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: TextWidget(
                        text: '${group.operatorMap.length} Operator${group.operatorMap.length > 1 ? "s" : ""}',
                        fontsize: 10.5,
                        fontWeight: bold,
                        color: ter,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // OPERATORS INSIDE THIS LOT GROUP
          Padding(
            padding: EdgeInsets.all(isMobile ? 10 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: group.operatorMap.entries.map<Widget>((opEntry) {
                final opName = opEntry.key;
                final opRecords = opEntry.value;

                int opGood = 0;
                int opScrap = 0;
                for (var r in opRecords) {
                  if (r.goodQty > opGood) opGood = r.goodQty;
                  if (r.scrapQty > opScrap) opScrap = r.scrapQty;
                }

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor.withOpacity(0.8)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: pri.withOpacity(0.12),
                            child: TextWidget(
                              text: opName.isNotEmpty ? opName[0].toUpperCase() : 'O',
                              fontsize: 11,
                              fontWeight: bold,
                              color: pri,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(
                                  text: opName,
                                  fontsize: 12.5,
                                  fontWeight: bold,
                                  color: priText,
                                ),
                                TextWidget(
                                  text: 'Assigned Operator  •  ${opRecords.length} Operation${opRecords.length > 1 ? "s" : ""}',
                                  fontsize: 10.5,
                                  color: secText,
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: pri.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: pri.withOpacity(0.15)),
                            ),
                            child: Builder(
                              builder: (context) {
                                final opSpare = (plannedQty > 0 && opGood > plannedQty) ? (opGood - plannedQty) : lotSpareMax;
                                return TextWidget(
                                  text: 'Good: $opGood pcs${opSpare > 0 ? " (+$opSpare Spare)" : ""}${opScrap > 0 ? "  |  Scrap: $opScrap pcs" : ""}',
                                  fontsize: 10.5,
                                  fontWeight: bold,
                                  color: priText,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      const SizedBox(height: 10),

                      Column(
                        children: opRecords.map<Widget>((r) {
                          final setupSpare = (r.plannedQty > 0 && r.goodQty > r.plannedQty) ? (r.goodQty - r.plannedQty) : (lotSpareMax > 0 ? lotSpareMax : 0);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: priBg.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderColor.withOpacity(0.6)),
                            ),
                            child: InkWell(
                              onTap: () => _showOperatorWorkDetailsDialog(r),
                              borderRadius: BorderRadius.circular(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.subdirectory_arrow_right_rounded, size: 16, color: pri.withOpacity(0.7)),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: r.statusColor.withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: TextWidget(
                                                text: 'Setup #${r.setupNumber}',
                                                fontsize: 10.5,
                                                fontWeight: bold,
                                                color: r.statusColor,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: TextWidget(
                                                text: r.setupName,
                                                fontsize: 12,
                                                fontWeight: bold,
                                                color: priText,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                        decoration: BoxDecoration(
                                          color: r.statusColor.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: TextWidget(
                                          text: r.statusLabel,
                                          fontsize: 9.5,
                                          fontWeight: bold,
                                          color: r.statusColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 22),
                                    child: Wrap(
                                      spacing: 12,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.precision_manufacturing_outlined, size: 13, color: secText),
                                            const SizedBox(width: 4),
                                            TextWidget(text: r.machineName, fontsize: 11, color: secText),
                                          ],
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.check_circle_outline, size: 13, color: success),
                                            const SizedBox(width: 4),
                                            TextWidget(
                                              text: 'Good: ${r.goodQty}${setupSpare > 0 ? " (+$setupSpare Spare)" : ""}  |  Scrap: ${r.scrapQty}  |  Total: ${r.goodQty + r.scrapQty}',
                                              fontsize: 11,
                                              fontWeight: bold,
                                              color: r.scrapQty > 0 ? Colors.red.shade700 : priText,
                                            ),
                                          ],
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.access_time_rounded, size: 13, color: secText),
                                            const SizedBox(width: 4),
                                            TextWidget(
                                              text: '${_formatIstTimingRange(r.startTime, r.endTime, isOngoing: r.statusLabel == 'In Production')} (${_formatDuration(r.duration)})',
                                              fontsize: 10.5,
                                              color: secText,
                                            ),
                                          ],
                                        ),
                                        if (r.logs.isNotEmpty)
                                          Icon(Icons.info_outline_rounded, size: 14, color: pri),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  List<OperatorPerformanceRecord> _getOperatorPerformanceRecords() {
    final rawList = _getOperatorPerformanceRecordsRaw();
    final now = DateTime.now();

    return rawList.where((r) {
      // 1. Timeframe Filter (_operatorTimeframeFilter)
      // 0 = Daily, 1 = Weekly, 2 = Monthly, 3 = Yearly, 4 = All Time, 5 = Custom Date
      if (_operatorTimeframeFilter != 4) {
        final dates = <DateTime>[
          if (r.endTime != null) r.endTime!,
          if (r.startTime != null) r.startTime!,
          r.workAssignedDate,
        ];

        bool timeframeMatch = dates.any((d) {
          if (_operatorTimeframeFilter == 0) {
            // Daily
            return d.year == now.year && d.month == now.month && d.day == now.day;
          } else if (_operatorTimeframeFilter == 1) {
            // Weekly: within last 7 days
            final weekAgo = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7));
            return d.isAfter(weekAgo) || (d.year == now.year && d.month == now.month && d.day == now.day);
          } else if (_operatorTimeframeFilter == 2) {
            // Monthly: same month & year or last 30 days
            return (d.year == now.year && d.month == now.month) || d.isAfter(now.subtract(const Duration(days: 30)));
          } else if (_operatorTimeframeFilter == 3) {
            // Yearly
            return d.year == now.year;
          } else if (_operatorTimeframeFilter == 5 && _customSingleDate != null) {
            // Custom Date
            final cd = _customSingleDate!;
            return d.year == cd.year && d.month == cd.month && d.day == cd.day;
          }
          return true;
        });

        if (!timeframeMatch) return false;
      }

      // 2. Selected Operator Filter (_selectedOperatorFilter)
      if (_selectedOperatorFilter != 'All Operators') {
        if (r.operatorName.trim().toLowerCase() != _selectedOperatorFilter.trim().toLowerCase()) {
          return false;
        }
      }

      // 3. Search Query Filter (_operatorSearchQuery)
      if (_operatorSearchQuery.isNotEmpty) {
        final q = _operatorSearchQuery;
        final matches = r.orderId.toLowerCase().contains(q) ||
            r.productName.toLowerCase().contains(q) ||
            r.machineName.toLowerCase().contains(q) ||
            r.customerName.toLowerCase().contains(q) ||
            r.operatorName.toLowerCase().contains(q) ||
            r.setupName.toLowerCase().contains(q) ||
            r.statusLabel.toLowerCase().contains(q);
        if (!matches) return false;
      }

      return true;
    }).toList();
  }

  int _calculateOperatorTotalGood(List<OperatorPerformanceRecord> records) {
    return records.fold(0, (sum, r) => sum + r.goodQty);
  }

  int _calculateOperatorTotalScrap(List<OperatorPerformanceRecord> records) {
    return records.fold(0, (sum, r) => sum + r.scrapQty);
  }

  Widget _buildOperatorPerformanceTab() {
    final isMobile = !kIsWeb || Responsive.isMobile(context);
    final records = _getOperatorPerformanceRecords();
    final lotGroups = _groupRecordsByLot(records);

    final totalGood = _calculateOperatorTotalGood(records);
    final totalScrap = _calculateOperatorTotalScrap(records);
    final totalDurationMinutes = records.fold(0, (s, r) => s + r.duration.inMinutes);
    final totalProduced = totalGood + totalScrap;
    final productivityRate = totalProduced > 0 ? (totalGood / totalProduced * 100) : 100.0;

    final Set<String> validOps = {};
    for (var op in _operators) {
      if (op.name.trim().isNotEmpty) {
        validOps.add(op.name.trim());
      }
    }
    for (var r in _getOperatorPerformanceRecordsRaw()) {
      if (_isValidOperator(r.operatorName)) {
        validOps.add(r.operatorName);
      }
    }
    final List<String> operatorOptions = ['All Operators', ...validOps.toList()..sort()];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.engineering_rounded, color: pri, size: 24),
                const SizedBox(width: 10),
                Flexible(
                  child: TextWidget(
                    text: 'Operator Performance Analytics',
                    fontsize: titleMedium,
                    fontWeight: bold,
                    color: priText,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: pri.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
              child: TextWidget(
                text: '${lotGroups.length} Lot Group${lotGroups.length != 1 ? "s" : ""}',
                fontsize: 11,
                fontWeight: bold,
                color: pri,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildTimeframePill('Daily', 0),
            _buildTimeframePill('Weekly', 1),
            _buildTimeframePill('Monthly', 2),
            _buildTimeframePill('Yearly', 3),
            _buildTimeframePill('All Time', 4),
            _buildTimeframePill('Custom Date', 5),

            Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: borderColor)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: operatorOptions.contains(_selectedOperatorFilter) ? _selectedOperatorFilter : 'All Operators',
                  icon: Icon(Icons.person_search_rounded, size: 18, color: pri),
                  style: TextStyle(fontSize: 12, fontWeight: bold, color: priText),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedOperatorFilter = val;
                      });
                    }
                  },
                  items: operatorOptions.map((op) {
                    return DropdownMenuItem<String>(
                      value: op,
                      child: TextWidget(text: op, fontsize: 12, fontWeight: bold, color: priText),
                    );
                  }).toList(),
                ),
              ),
            ),

            SizedBox(
              width: 220,
              height: 38,
              child: TextField(
                onChanged: (v) {
                  setState(() {
                    _operatorSearchQuery = v.trim().toLowerCase();
                  });
                },
                style: TextStyle(fontSize: 12, color: priText),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search order, product, machine...',
                  hintStyle: TextStyle(fontSize: 11.5, color: secText),
                  prefixIcon: Icon(Icons.search, size: 16, color: secText),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        LayoutBuilder(
          builder: (context, constraints) {
            final double cardWidth = isMobile ? (constraints.maxWidth - 12) / 2 : (constraints.maxWidth - 36) / 4;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _buildKpiCard(
                  'Lot Groups',
                  '${lotGroups.length} Groups',
                  Icons.fact_check_rounded,
                  pri,
                  cardWidth,
                ),
                _buildKpiCard('Scrap Quantity', '$totalScrap Pcs', Icons.cancel_rounded, Colors.red.shade700, cardWidth),
                _buildKpiCard('Total Hours', '${totalDurationMinutes ~/ 60}h ${totalDurationMinutes % 60}m', Icons.access_time_filled_rounded, warn, cardWidth),
                _buildKpiCard('Productivity', '${productivityRate.toStringAsFixed(1)}%', Icons.auto_graph_rounded, ter, cardWidth),
              ],
            );
          },
        ),
        const SizedBox(height: 20),

        if (lotGroups.isEmpty)
          Container(
            padding: const EdgeInsets.all(40),
            width: double.infinity,
            decoration: BoxDecoration(color: priBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: borderColor)),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.engineering_outlined, size: 48, color: hintColor),
                  const SizedBox(height: 12),
                  TextWidget(text: 'No operator performance records match the selected filters.', fontsize: bodyMedium, color: secText),
                ],
              ),
            ),
          )
        else
          Column(
            children: lotGroups.map((group) => _buildLotGroupCard(group, isMobile)).toList(),
          ),
      ],
    );
  }

  Future<void> _pickCustomSingleDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _customSingleDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: pri,
              onPrimary: Colors.white,
              onSurface: priText,
            ),
          ),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420, maxHeight: 520),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
              ),
              child: child!,
            ),
          ),
        );
      },
    );

    if (picked != null) {
      setState(() {
        _customSingleDate = picked;
        _operatorTimeframeFilter = 5;
      });
    }
  }

  String _formatShortDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Widget _buildTimeframePill(String label, int index) {
    final isSelected = _operatorTimeframeFilter == index;
    String displayLabel = label;
    if (index == 5 && _customSingleDate != null) {
      displayLabel = _formatShortDate(_customSingleDate!);
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () async {
          if (index == 5) {
            await _pickCustomSingleDate();
          } else {
            setState(() {
              _operatorTimeframeFilter = index;
            });
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected
                ? pri
                : (index == 5 ? pri.withOpacity(0.08) : Colors.white),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? pri
                  : (index == 5 ? pri.withOpacity(0.35) : const Color(0xFFCBD5E1)),
              width: 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: pri.withOpacity(0.25),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (index == 5) ...[
                Icon(
                  Icons.calendar_month_rounded,
                  size: 13,
                  color: isSelected ? Colors.white : pri,
                ),
                const SizedBox(width: 5),
              ],
              TextWidget(
                text: displayLabel,
                fontsize: 11.5,
                fontWeight: isSelected ? bold : semiBold,
                color: isSelected
                    ? Colors.white
                    : (index == 5 ? pri : priText),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKpiCard(String label, String value, IconData icon, Color color, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.25)),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 4)],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.12), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextWidget(text: label, fontsize: 10.5, fontWeight: semiBold, color: secText),
                const SizedBox(height: 2),
                TextWidget(text: value, fontsize: titleSmall, fontWeight: bold, color: priText),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOperatorRecordRow(OperatorPerformanceRecord r, bool isMobile) {
    if (isMobile) {
      return Container(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: pri.withOpacity(0.1),
                      child: TextWidget(text: r.operatorName.isNotEmpty ? r.operatorName[0].toUpperCase() : 'O', fontsize: 10, fontWeight: bold, color: pri),
                    ),
                    const SizedBox(width: 6),
                    TextWidget(text: r.operatorName, fontsize: bodySmall, fontWeight: bold, color: priText),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: r.statusColor.withOpacity(0.12), borderRadius: BorderRadius.circular(6)),
                  child: TextWidget(text: r.statusLabel, fontsize: 9.5, fontWeight: bold, color: r.statusColor),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextWidget(text: '${r.orderId} • ${_getBaseItemName(r.productName)}', fontsize: bodySmall, fontWeight: bold, color: priText),
            const SizedBox(height: 4),
            TextWidget(text: '${r.setupName}  •  ${r.machineName}', fontsize: 11, color: secText),
            const SizedBox(height: 4),
            TextWidget(text: 'Good: ${r.goodQty} pcs  •  Scrap: ${r.scrapQty} pcs  •  Time: ${_formatDuration(r.duration)}', fontsize: 11, fontWeight: semiBold, color: priText),
            const SizedBox(height: 4),
            TextWidget(text: 'Timings (IST): ${_formatIstTimingRange(r.startTime, r.endTime)}', fontsize: 10.5, color: secText),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: pri.withOpacity(0.1),
                  child: TextWidget(text: r.operatorName.isNotEmpty ? r.operatorName[0].toUpperCase() : 'O', fontsize: 11, fontWeight: bold, color: pri),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextWidget(text: r.operatorName, fontsize: bodySmall, fontWeight: bold, color: priText, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),

          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextWidget(text: r.orderId, fontsize: bodySmall, fontWeight: bold, color: priText),
                TextWidget(text: _getBaseItemName(r.productName), fontsize: 10.5, color: secText, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),

          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextWidget(text: r.setupName, fontsize: bodySmall, fontWeight: semiBold, color: priText),
                TextWidget(text: r.machineName, fontsize: 10.5, color: secText, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),

          Expanded(
            flex: 3,
            child: TextWidget(text: _formatIstDateTime(r.workAssignedDate), fontsize: 10.5, color: priText),
          ),

          Expanded(
            flex: 4,
            child: TextWidget(
              text: _formatIstTimingRange(r.startTime, r.endTime, isOngoing: r.statusLabel == 'In Production'),
              fontsize: 10.5,
              fontWeight: semiBold,
              color: r.statusLabel == 'In Production' ? warn : priText,
            ),
          ),

          Expanded(
            flex: 2,
            child: TextWidget(text: _formatDuration(r.duration), fontsize: 10.5, fontWeight: bold, color: priText),
          ),

          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextWidget(text: '${r.goodQty} Good  •  ${r.scrapQty} Scrap', fontsize: 10.5, fontWeight: bold, color: r.scrapQty > 0 ? Colors.red.shade700 : success),
                TextWidget(text: '${r.goodQty} / ${r.plannedQty} pcs Completed', fontsize: 10, color: secText),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    if (d == Duration.zero) return '-';
    if (d.inHours > 0) {
      return '${d.inHours}h ${d.inMinutes % 60}m';
    }
    return '${d.inMinutes}m';
  }

  void _showOperatorWorkDetailsDialog(OperatorPerformanceRecord r) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.engineering_rounded, color: pri, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: TextWidget(text: 'Operator Work Details - ${r.operatorName}', fontsize: titleSmall, fontWeight: bold, color: priText),
              ),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dialogDetailRow('Operator Name', r.operatorName),
                  _dialogDetailRow('Order ID', r.orderId),
                  _dialogDetailRow('Customer Name', r.customerName),
                  _dialogDetailRow('Product Name', _getBaseItemName(r.productName)),
                  _dialogDetailRow('Setup / Operation', r.setupName),
                  _dialogDetailRow('Machine', r.machineName),
                  const Divider(height: 20),
                  _dialogDetailRow('Work Assigned Date (IST)', _formatIstDateTime(r.workAssignedDate)),
                  _dialogDetailRow('Start Time (IST)', r.startTime != null ? _formatIstDateTime(r.startTime) : 'Not Started'),
                  _dialogDetailRow('End Time (IST)', r.endTime != null ? _formatIstDateTime(r.endTime) : (r.startTime != null ? 'In Progress' : '-')),
                  _dialogDetailRow('Total Time Taken', _formatDuration(r.duration)),
                  const Divider(height: 20),
                  _dialogDetailRow('Good Quantity', '${r.goodQty} pcs'),
                  _dialogDetailRow('Scrap Quantity', '${r.scrapQty} pcs'),
                  _dialogDetailRow('Total Completed Qty', '${r.goodQty} / ${r.plannedQty} pcs'),
                  _dialogDetailRow('Production Status', r.statusLabel),
                  if (r.handoverRemarks != null && r.handoverRemarks!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    TextWidget(text: 'Handover & Completion Remarks:', fontsize: 11, fontWeight: bold, color: secText),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(10),
                      width: double.infinity,
                      decoration: BoxDecoration(color: pri.withOpacity(0.05), borderRadius: BorderRadius.circular(8), border: Border.all(color: borderColor)),
                      child: TextWidget(text: r.handoverRemarks!, fontsize: 11, color: priText),
                    ),
                  ],
                  if (r.logs.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    TextWidget(text: 'Work Timeline & Audit Trail (IST):', fontsize: 11, fontWeight: bold, color: secText),
                    const SizedBox(height: 6),
                    ...r.logs.map((log) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_outline, size: 13, color: success),
                            const SizedBox(width: 6),
                            Expanded(child: TextWidget(text: log, fontsize: 11, color: priText)),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: ElevatedButton.styleFrom(backgroundColor: pri, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
              child: TextWidget(text: 'Close', fontsize: 12, fontWeight: bold, color: Colors.white),
            ),
          ],
        );
      },
    );
  }

  Widget _dialogDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextWidget(text: label, fontsize: 11, fontWeight: semiBold, color: secText),
          const SizedBox(width: 12),
          Flexible(child: TextWidget(text: value, fontsize: 11, fontWeight: bold, color: priText, textAlign: TextAlign.right)),
        ],
      ),
    );
  }
}

class SetupOperatorBreakdown {
  final String operatorName;
  final int goodQty;
  final int scrapQty;
  final int totalQty;
  final DateTime? startTime;
  final DateTime? endTime;
  final DateTime timestamp;
  final List<ProductionHistoryModel> logs;

  SetupOperatorBreakdown({
    required this.operatorName,
    required this.goodQty,
    required this.scrapQty,
    required this.totalQty,
    this.startTime,
    this.endTime,
    required this.timestamp,
    required this.logs,
  });
}

class LotOperatorSummary {
  final String operatorName;
  final int goodQty;
  final int scrapQty;
  final int totalQty;
  final DateTime? minDate;
  final DateTime? maxDate;

  LotOperatorSummary({
    required this.operatorName,
    required this.goodQty,
    required this.scrapQty,
    required this.totalQty,
    this.minDate,
    this.maxDate,
  });
}

class OperatorPerformanceRecord {
  final String operatorName;
  final String orderId;
  final String productName;
  final String customerName;
  final String setupName;
  final int setupNumber;
  final String machineName;
  final DateTime workAssignedDate;
  final DateTime? startTime;
  final DateTime? endTime;
  final Duration duration;
  final int goodQty;
  final int scrapQty;
  final int plannedQty;
  final String statusLabel;
  final Color statusColor;
  final String? handoverRemarks;
  final List<String> logs;

  OperatorPerformanceRecord({
    required this.operatorName,
    required this.orderId,
    required this.productName,
    required this.customerName,
    required this.setupName,
    required this.setupNumber,
    required this.machineName,
    required this.workAssignedDate,
    this.startTime,
    this.endTime,
    required this.duration,
    required this.goodQty,
    required this.scrapQty,
    required this.plannedQty,
    required this.statusLabel,
    required this.statusColor,
    this.handoverRemarks,
    required this.logs,
  });
}

class LotOperatorPerformanceGroup {
  final String orderId;
  final String customerName;
  final String productName;
  final String baseProductName;
  final String lotDisplayName;
  final DateTime latestDate;
  final List<OperatorPerformanceRecord> allRecords;
  final Map<String, List<OperatorPerformanceRecord>> operatorMap;

  LotOperatorPerformanceGroup({
    required this.orderId,
    required this.customerName,
    required this.productName,
    required this.baseProductName,
    required this.lotDisplayName,
    required this.latestDate,
    required this.allRecords,
    required this.operatorMap,
  });
}


/// Searchable Tool Picker widget for allocating tools directly from Tool Master
class _SearchableToolPicker extends StatefulWidget {
  final List<ToolMasterModel> masterTools;
  final List<Map<String, dynamic>> allocatedTools;
  final ValueChanged<String> onToolSelected;

  const _SearchableToolPicker({
    required this.masterTools,
    required this.allocatedTools,
    required this.onToolSelected,
  });

  @override
  State<_SearchableToolPicker> createState() => _SearchableToolPickerState();
}

class _SearchableToolPickerState extends State<_SearchableToolPicker> {
  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && _isExpanded) {
        // Keep open slightly or close when unfocused
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final availableMasterTools = widget.masterTools.where((t) {
      final isAlreadyAllocated = widget.allocatedTools.any((st) => st['code'] == t.code);
      if (isAlreadyAllocated) return false;
      if (query.isEmpty) return true;
      return t.code.toLowerCase().contains(query) ||
          t.name.toLowerCase().contains(query) ||
          t.type.toLowerCase().contains(query) ||
          t.location.toLowerCase().contains(query);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _isExpanded ? const Color(0xFF0A2F59) : const Color(0xFFCBD5E1),
              width: _isExpanded ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 12),
                child: Icon(Icons.search_rounded, size: 18, color: Color(0xFF0A2F59)),
              ),
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  focusNode: _focusNode,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                  onTap: () {
                    setState(() {
                      _isExpanded = true;
                    });
                  },
                  onChanged: (val) {
                    setState(() {
                      _isExpanded = true;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search & select tool to add from Master (code / name)...',
                    hintStyle: TextStyle(fontSize: 12, color: const Color(0xFF64748B).withOpacity(0.7)),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    filled: false,
                  ),
                ),
              ),
              if (_searchCtrl.text.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    _searchCtrl.clear();
                    setState(() {});
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(Icons.close_rounded, size: 16, color: Color(0xFF64748B)),
                  ),
                ),
              InkWell(
                onTap: () {
                  setState(() {
                    _isExpanded = !_isExpanded;
                    if (_isExpanded) {
                      _focusNode.requestFocus();
                    } else {
                      _focusNode.unfocus();
                    }
                  });
                },
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  child: Icon(
                    _isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    color: const Color(0xFF0A2F59),
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Filtered Suggestions Popup List
        if (_isExpanded) ...[
          const SizedBox(height: 6),
          Container(
            constraints: const BoxConstraints(maxHeight: 240),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFCBD5E1)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: availableMasterTools.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: Center(
                      child: Text(
                        query.isEmpty
                            ? 'All master tools are already allocated.'
                            : 'No tools found matching "$query"',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: availableMasterTools.length,
                    separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    itemBuilder: (context, index) {
                      final tool = availableMasterTools[index];
                      final isAvailable = tool.status == 'In Stock';
                      final isLow = tool.quantity <= 1;

                      return InkWell(
                        onTap: () {
                          widget.onToolSelected(tool.code);
                          _searchCtrl.clear();
                          setState(() {
                            _isExpanded = false;
                          });
                          _focusNode.unfocus();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: isAvailable ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0A2F59).withOpacity(0.08),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        tool.code,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0A2F59),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        tool.name,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1E293B),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isLow) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEF4444).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'Low Qty',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFEF4444),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A2F59),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.add, size: 12, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      'Add',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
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
      ],
    );
  }
}

// ── HELPER WIDGET: SCROLLABLE SETUPS BOX (MAX 4 VISIBLE ROWS) ──
class _ScrollableSetupsBox extends StatefulWidget {
  final Widget child;
  final double maxHeight;
  final bool showScrollbar;

  const _ScrollableSetupsBox({
    Key? key,
    required this.child,
    this.maxHeight = 340,
    this.showScrollbar = false,
  }) : super(key: key);

  @override
  State<_ScrollableSetupsBox> createState() => _ScrollableSetupsBoxState();
}

class _ScrollableSetupsBoxState extends State<_ScrollableSetupsBox> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scrollable = SingleChildScrollView(
      controller: _controller,
      physics: const AlwaysScrollableScrollPhysics(),
      child: widget.child,
    );

    return Container(
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      child: widget.showScrollbar
          ? Scrollbar(
              controller: _controller,
              thumbVisibility: true,
              child: scrollable,
            )
          : scrollable,
    );
  }
}
