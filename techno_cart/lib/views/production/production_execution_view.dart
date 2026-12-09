import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/auth_service.dart';
import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
// ignore: avoid_web_libraries_in_flutter
import 'package:techno_cart/utils/web_stubs.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/services/inventory_service.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/models/item_requirement_model.dart';
import 'package:techno_cart/services/item_requirement_service.dart';
import 'package:techno_cart/models/machine_model.dart' as mm;
import 'package:techno_cart/services/machine_service.dart';
import 'package:techno_cart/utils/file_picker_helper.dart';
import 'package:techno_cart/models/employee_model.dart';
import 'package:techno_cart/services/employee_service.dart';

class ProductionExecutionView extends StatefulWidget {
  const ProductionExecutionView({super.key});

  @override
  State<ProductionExecutionView> createState() => _ProductionExecutionViewState();
}

class _ProductionExecutionViewState extends State<ProductionExecutionView> {
  final _producedController = TextEditingController();
  
  OrderModel? _activeOrder;
  OrderItemModel? _activeItem;
  bool _loading = true;
  bool _submitting = false;
  bool _initialized = false;
  Timer? _setupTickerTimer;
  Timer? _autoSyncTimer;
  Map<String, ItemRequirementModel> _itemRequirementMap = {};
  int? _selectedSetupNumber;
  List<EmployeeModel> _operators = [];

  // Selected return conditions per tool: code -> 'Good' | 'Maintenance' | 'Scrapped'
  final Map<String, String> _toolConditions = {};
  String _remainingHandling = 'return'; // 'return' or 'scrap'
  bool _isToolRequestsBannerExpanded = true;

  Future<void> _autoFinalizeActiveSetups() async {
    if (_activeOrder == null) return;
    final runningItems = <MapEntry<OrderItemModel, int>>[];
    for (final item in _activeOrder!.items) {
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
    AuthService.onLogoutCallback = _autoFinalizeActiveSetups;
    _producedController.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadData();
        _autoSyncTimer = Timer.periodic(const Duration(seconds: 5), (_) {
          if (mounted && _activeOrder != null && !_submitting) {
            _syncLatestOrderData();
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _autoFinalizeActiveSetups();
    if (AuthService.onLogoutCallback == _autoFinalizeActiveSetups) {
      AuthService.onLogoutCallback = null;
    }
    _setupTickerTimer?.cancel();
    _autoSyncTimer?.cancel();
    _producedController.dispose();
    super.dispose();
  }

  bool get _canApproveRawMaterial {
    final role = (ApiService.userRole ?? '').toLowerCase().trim();
    if (role == 'operator') return false;
    if (role == 'admin' ||
        role == 'programmer' ||
        role == 'manager' ||
        role == 'production_manager' ||
        role == 'supervisor' ||
        role == 'owner') {
      return true;
    }
    final username = (ApiService.username ?? '').toLowerCase().trim();
    if (username.contains('operator')) return false;
    if (username.contains('admin') ||
        username.contains('programmer') ||
        username.contains('manager') ||
        username.contains('supervisor')) {
      return true;
    }
    return false;
  }

  Future<void> _syncLatestOrderData() async {
    if (_activeOrder == null) return;
    try {
      final orders = await OrderService.getOrders().timeout(
        const Duration(seconds: 4),
        onTimeout: () => [],
      );
      final match = orders.indexWhere((o) => o.orderId == _activeOrder!.orderId);
      if (match != -1 && mounted) {
        final freshOrder = orders[match];
        final freshItemMatch = freshOrder.items.indexWhere((i) => i.name == (_activeItem?.name ?? ''));
        if (freshItemMatch != -1) {
          final freshItem = freshOrder.items[freshItemMatch];
          final setupChanged = freshItem.setups.any((fs) {
            final oldS = _activeItem?.setups.firstWhere(
              (os) => os.setupNumber == fs.setupNumber,
              orElse: () => fs,
            );
            return oldS?.extraRequestStatus != fs.extraRequestStatus ||
                   oldS?.reRequestStatus != fs.reRequestStatus ||
                   oldS?.actualSpareProducedQty != fs.actualSpareProducedQty ||
                   oldS?.completedQty != fs.completedQty;
          });

          if (setupChanged ||
              freshItem.toolRequests.length != (_activeItem?.toolRequests.length ?? 0) ||
              freshItem.toolRequests.any((r) => r.status == 'issued') ||
              freshOrder.items.length != _activeOrder!.items.length) {
            setState(() {
              _activeOrder = freshOrder;
              _activeItem = freshItem;
            });
          }
        }
      }
    } catch (_) {}
  }

  String _getBaseItemName(String name) {
    final idx = name.indexOf(' Lot#');
    if (idx != -1) {
      return name.substring(0, idx);
    }
    return name;
  }

  int _parseRunPieces(OrderItemModel? item) {
    if (item == null || item.issuedMaterialName == null || item.issuedMaterialName!.isEmpty) {
      return item?.quantity ?? 0;
    }
    final parts = item.issuedMaterialName!.split('|');
    if (parts.length >= 2) {
      final piecesVal = double.tryParse(parts[1])?.toInt() ?? item.quantity;
      return piecesVal;
    }
    return item.quantity;
  }

  Future<void> _loadData({bool forceReload = false}) async {
    if (_initialized && !forceReload) return;
    
    try {
      final rawArgs = ModalRoute.of(context)?.settings.arguments;
      final args = rawArgs is Map<String, dynamic> ? rawArgs : null;
      final passedOrder = args?['order'] as OrderModel?;
      final passedItem = args?['item'] as OrderItemModel?;

      final orders = await OrderService.getOrders().timeout(
        const Duration(seconds: 4),
        onTimeout: () => [],
      );

      final currentOp = (ApiService.username ?? '').trim().toLowerCase();
      debugPrint('[Execution View _loadData] currentOp: "$currentOp", passedOrder: ${passedOrder?.orderId}, passedItem: ${passedItem?.name}');

      if (passedOrder != null) {
        final match = orders.indexWhere((o) => o.orderId == passedOrder.orderId);
        _activeOrder = match != -1 ? orders[match] : passedOrder;
        if (passedItem != null) {
          final itemMatch = _activeOrder!.items.indexWhere((i) => i.name == passedItem.name);
          final candidate = itemMatch != -1 ? _activeOrder!.items[itemMatch] : passedItem;
          debugPrint('[Execution View Candidate Check] candidate: ${candidate.name}, isHandoverPending: ${candidate.isHandoverPending}, handoverStatus: ${candidate.handoverStatus}, assignedOp: ${candidate.assignedOperator}');
          if (candidate.isHandoverPending == true || candidate.handoverStatus == 'pending') {
            debugPrint('[Execution View Item Handed Over] candidate ${candidate.name} is pending handover -> clearing _activeItem');
            _activeItem = null;
            _activeOrder = null;
          } else {
            _activeItem = candidate;
          }
        } else if (_activeOrder!.items.isNotEmpty) {
          if (currentOp.isNotEmpty && currentOp != 'admin') {
            final opItemMatch = _activeOrder!.items.indexWhere((i) =>
                (i.assignedOperator ?? '').trim().toLowerCase() == currentOp &&
                i.isHandoverPending != true &&
                i.handoverStatus != 'pending');
            _activeItem = opItemMatch != -1 ? _activeOrder!.items[opItemMatch] : null;
            if (_activeItem == null) _activeOrder = null;
          } else {
            final validItem = _activeOrder!.items.firstWhere(
              (i) => i.isHandoverPending != true && i.handoverStatus != 'pending',
              orElse: () => _activeOrder!.items.first,
            );
            if (validItem.isHandoverPending == true || validItem.handoverStatus == 'pending') {
              _activeItem = null;
              _activeOrder = null;
            } else {
              _activeItem = validItem;
            }
          }
        }
      } else {
        // Find order that has items assigned to current operator
        int match = -1;
        if (currentOp.isNotEmpty && currentOp != 'admin') {
          match = orders.indexWhere((o) =>
              (o.status == 'pending' || o.status == 'in_production' || o.status == 'Scheduled') &&
              o.items.any((i) =>
                  (i.assignedOperator ?? '').trim().toLowerCase() == currentOp &&
                  i.isHandoverPending != true &&
                  i.handoverStatus != 'pending' &&
                  i.productionStatus != 'done' &&
                  i.productionStatus != 'completed'));
        } else {
          match = orders.indexWhere((o) => o.status == 'pending' || o.status == 'in_production' || o.status == 'Scheduled');
        }

        if (match != -1) {
          _activeOrder = orders[match];
          if (_activeOrder!.items.isNotEmpty) {
            int itemMatch = -1;
            if (currentOp.isNotEmpty && currentOp != 'admin') {
              itemMatch = _activeOrder!.items.indexWhere((i) =>
                  (i.productionStatus == 'pending' || i.productionStatus == 'shop_floor') &&
                  i.isHandoverPending != true &&
                  i.handoverStatus != 'pending' &&
                  (i.assignedOperator ?? '').trim().toLowerCase() == currentOp);
            } else {
              itemMatch = _activeOrder!.items.indexWhere((i) => i.productionStatus == 'pending' || i.productionStatus == 'shop_floor');
            }
            _activeItem = itemMatch != -1 ? _activeOrder!.items[itemMatch] : (_activeOrder!.items.first.isHandoverPending == true ? null : _activeOrder!.items.first);
            if (_activeItem == null) {
              _activeOrder = null;
            }
          }
        }
      }

      debugPrint('[Execution View _loadData Final Result] _activeOrder: ${_activeOrder?.orderId}, _activeItem: ${_activeItem?.name}');

      if (_activeItem != null) {
        _producedController.text = _calculateFinalProducedOutput(_activeItem!).toString();
        
        // Initialize return conditions to 'ReUsable' for all issued tools
        final tools = _activeItem!.getIssuedTools();
        for (var t in tools) {
          final code = t['code'] ?? '';
          if (code.isNotEmpty) {
            _toolConditions[code] = 'ReUsable';
          }
        }

        // If component photos are missing, resolve from ItemRequirements / Customer Catalog
        try {
          final itemReqs = await ItemRequirementService.getItemRequirements().timeout(
            const Duration(seconds: 3),
            onTimeout: () => [],
          );
          _itemRequirementMap = {for (var r in itemReqs) r.itemName.trim().toLowerCase(): r};

          final baseName = _getBaseItemName(_activeItem!.name).trim().toLowerCase();
          final cleanItem = _activeItem!.name.trim().toLowerCase();
          final req = _itemRequirementMap[baseName] ?? _itemRequirementMap[cleanItem];

          // Populate setups from master requirements if not yet attached to item
          if (_activeItem!.setups.isEmpty && req != null && req.setups.isNotEmpty) {
            _activeItem = _activeItem!.copyWith(setups: req.setups);
            if (_activeOrder != null) {
              final mItems = List<OrderItemModel>.from(_activeOrder!.items);
              final idx = mItems.indexWhere((i) => i.name == _activeItem!.name);
              if (idx != -1) {
                mItems[idx] = _activeItem!;
                _activeOrder = _activeOrder!.copyWith(items: mItems);
              }
            }
          }

          if (_activeItem!.componentPhotos.isEmpty && (_activeItem!.componentPhoto == null || _activeItem!.componentPhoto!.isEmpty)) {
            final reqMatch = itemReqs.where((ir) {
              final irName = ir.itemName.trim().toLowerCase();
              final irCode = ir.itemCode.trim().toLowerCase();
              final irDesc = ir.description.trim().toLowerCase();
              return irName == baseName || irName == cleanItem || irCode == baseName || irCode == cleanItem || irDesc == baseName;
            });

            if (reqMatch.isNotEmpty) {
              final ir = reqMatch.first;
              final pList = ir.photos.isNotEmpty ? ir.photos : (ir.photo.isNotEmpty ? [ir.photo] : <String>[]);
              if (pList.isNotEmpty) {
                _activeItem!.componentPhotos = List<String>.from(pList);
                _activeItem!.componentPhoto = ir.photo.isNotEmpty ? ir.photo : pList.first;
              }
            }

            if (_activeItem!.componentPhotos.isEmpty && (_activeItem!.componentPhoto == null || _activeItem!.componentPhoto!.isEmpty)) {
              final customers = await CustomerService.getCustomers().timeout(
                const Duration(seconds: 3),
                onTimeout: () => [],
              );
              for (final c in customers) {
                for (final p in c.products) {
                  for (final comp in p.components) {
                    final cName = comp.name.trim().toLowerCase();
                    if (cName == baseName || cName == cleanItem || p.name.trim().toLowerCase() == baseName || p.name.trim().toLowerCase() == cleanItem) {
                      final pList = comp.photos.isNotEmpty ? comp.photos : (comp.photo.isNotEmpty ? [comp.photo] : <String>[]);
                      if (pList.isNotEmpty) {
                        _activeItem!.componentPhotos = List<String>.from(pList);
                        _activeItem!.componentPhoto = comp.photo.isNotEmpty ? comp.photo : pList.first;
                        break;
                      }
                    }
                  }
                  if (_activeItem!.componentPhotos.isNotEmpty) break;
                }
                if (_activeItem!.componentPhotos.isNotEmpty) break;
              }
            }
          }
        } catch (_) {}
      }

      try {
        _operators = await EmployeeService.getEmployees().timeout(
          const Duration(seconds: 3),
          onTimeout: () => [],
        );
      } catch (_) {}
    } catch (e) {
      debugPrint('Error loading execution view data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _initialized = true;
        });

        if (_activeItem != null && _activeItem!.setups.any((s) => s.isRunning)) {
          _startSetupTicker();
        }
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadData();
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
      final hasRunning = _activeItem?.setups.any((s) => s.isRunning) ?? false;
      if (hasRunning) {
        setState(() {});
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _startSetup(OrderItemModel activeItem, int setupNumber) async {
    if (_activeOrder == null) return;

    // Automatically stop/finalize any active setup timer before starting the new setup
    await _autoFinalizeActiveSetups();

    final opName = ApiService.username ?? _activeOrder!.assignedOperator ?? 'Operator';
    final now = DateTime.now();

    final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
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
      clearEndTime: true,
      operatorName: opName,
    );

    final updatedItem = targetItem.copyWith(setups: currentSetups);
    mutableItems[itemIdx] = updatedItem;
    final updatedOrder = _activeOrder!.copyWith(items: mutableItems);

    setState(() {
      _activeOrder = updatedOrder;
      _activeItem = updatedItem;
    });

    _startSetupTicker();

    try {
      await OrderService.updateOrder(updatedOrder);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Setup $setupNumber timer started.', color: Colors.white),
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
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _stopSetup(OrderItemModel activeItem, int setupNumber) async {
    if (_activeOrder == null) return;
    final now = DateTime.now();

    final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
    final itemIdx = mutableItems.indexWhere((i) => identical(i, activeItem) || i.name == activeItem.name);
    if (itemIdx == -1) return;

    final targetItem = mutableItems[itemIdx];
    final currentSetups = List<ItemSetupRequirement>.from(targetItem.setups);
    final setupIdx = currentSetups.indexWhere((s) => s.setupNumber == setupNumber);
    if (setupIdx == -1) return;

    final currentSetup = currentSetups[setupIdx];
    final start = currentSetup.startTime ?? now;
    final duration = now.difference(start).inSeconds;
    final existingDuration = currentSetup.durationSeconds ?? 0;
    final totalDuration = existingDuration + (duration > 0 ? duration : 0);

    final setupAvailableQty = _getAvailableInputPiecesForSetup(currentSetups, setupIdx, targetItem.quantity);
    final donePcs = _getCompletedPiecesForSetup(currentSetup, setupAvailableQty);
    final scrapPcs = _getRejectedPiecesForSetup(currentSetup, setupAvailableQty);
    final totalProcessed = donePcs + scrapPcs;
    final isDone = totalProcessed >= setupAvailableQty && setupAvailableQty > 0;
    final preservedStart = currentSetup.startTime ?? (totalDuration > 0 ? now.subtract(Duration(seconds: totalDuration)) : now);

    currentSetups[setupIdx] = currentSetup.copyWith(
      status: isDone ? 'completed' : (totalProcessed > 0 ? 'in_progress' : currentSetup.status),
      startTime: preservedStart,
      endTime: now,
      durationSeconds: totalDuration,
      completedQty: donePcs,
      rejectedQty: scrapPcs,
      remarks: 'pieces:$donePcs|scrap:$scrapPcs${currentSetup.rejectionReason != null ? '|reason:${currentSetup.rejectionReason}' : ''}',
    );

    final updatedItem = targetItem.copyWith(setups: currentSetups);
    mutableItems[itemIdx] = updatedItem;
    final updatedOrder = _activeOrder!.copyWith(items: mutableItems);

    _producedController.text = _calculateFinalProducedOutput(updatedItem).toString();

    if (currentSetups.every((s) => !s.isRunning)) {
      _setupTickerTimer?.cancel();
    }

    setState(() {
      _activeOrder = updatedOrder;
      _activeItem = updatedItem;
    });

    try {
      await OrderService.updateOrder(updatedOrder);
      if (mounted) {
        final allDone = currentSetups.isNotEmpty && currentSetups.every((s) => s.isCompleted);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(
              text: isDone
                  ? (allDone
                      ? 'All setups completed! Job is finished and ready for QC.'
                      : 'Setup $setupNumber completed in ${currentSetups[setupIdx].formattedDuration}.')
                  : 'Setup $setupNumber timer stopped/paused at $donePcs / $setupAvailableQty pieces.',
              color: Colors.white,
            ),
            backgroundColor: isDone ? success : pri,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Failed to update setup in database: $e', color: Colors.white),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  int _getCompletedPiecesForSetup(ItemSetupRequirement s, int totalQty) {
    if (s.isScrapped) return 0;
    final scrap = _getRejectedPiecesForSetup(s, totalQty);
    if (s.completedQty > 0) return s.completedQty < 0 ? 0 : s.completedQty;
    if (s.remarks != null && s.remarks!.isNotEmpty) {
      if (s.remarks!.contains('pieces:')) {
        final segments = s.remarks!.split('|');
        for (final seg in segments) {
          if (seg.startsWith('pieces:')) {
            final parts = seg.split(':');
            if (parts.length >= 2) {
              final val = int.tryParse(parts[1]);
              if (val != null) {
                if (val > 0) return val < 0 ? 0 : val;
                if (s.isCompleted) return (totalQty - scrap) < 0 ? 0 : (totalQty - scrap);
                return 0;
              }
            }
          }
        }
      }
      // Check for handover remarks format: "1/4 pcs done", "1 pcs completed", "1/4 done"
      final match = RegExp(r'(\d+)\s*/\s*\d+\s*pcs|(\d+)\s*pcs\s*(?:done|completed)|(\d+)\s*/\s*\d+').firstMatch(s.remarks!);
      if (match != null) {
        final valStr = match.group(1) ?? match.group(2) ?? match.group(3);
        if (valStr != null) {
          final val = int.tryParse(valStr);
          if (val != null && val > 0) return val < 0 ? 0 : val;
        }
      }
    }
    if (s.isCompleted) return (totalQty - scrap) < 0 ? 0 : (totalQty - scrap);
    return 0;
  }

  int _getRejectedPiecesForSetup(ItemSetupRequirement s, int totalQty) {
    if (s.rejectedQty > 0) return s.rejectedQty.clamp(0, totalQty);
    if (s.remarks != null && s.remarks!.isNotEmpty) {
      if (s.remarks!.contains('scrap:')) {
        final segments = s.remarks!.split('|');
        for (final seg in segments) {
          if (seg.startsWith('scrap:')) {
            final parts = seg.split(':');
            if (parts.length >= 2) {
              final val = int.tryParse(parts[1]);
              if (val != null) return val.clamp(0, totalQty);
            }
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

  int _calculateFinalProducedOutput(OrderItemModel item) {
    final itemSetups = item.setups.isNotEmpty
        ? item.setups
        : (_itemRequirementMap[_getBaseItemName(item.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);

    int maxSpare = item.spareProducedQty;
    for (var s in itemSetups) {
      if (s.actualSpareProducedQty > maxSpare) {
        maxSpare = s.actualSpareProducedQty;
      }
    }

    if (itemSetups.isEmpty) return item.quantity + maxSpare;

    int runningGood = item.quantity + maxSpare;
    for (int i = 0; i < itemSetups.length; i++) {
      final s = itemSetups[i];
      final scrap = _getRejectedPiecesForSetup(s, runningGood);
      final good = _getCompletedPiecesForSetup(s, runningGood);
      if (s.isCompleted || (good + scrap) >= runningGood) {
        runningGood = good > 0 ? good : runningGood;
      } else {
        runningGood = (runningGood - scrap).clamp(0, runningGood);
      }
    }
    return runningGood;
  }

  Future<void> _updateSetupPieceCount(OrderItemModel activeItem, int setupNumber, int newGoodCount, int totalQty) async {
    if (_activeOrder == null) return;
    final now = DateTime.now();

    final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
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
    final setupAvailableQty = _getAvailableInputPiecesForSetup(currentSetups, setupIdx, targetItem.quantity);
    final scrapCount = _getRejectedPiecesForSetup(currentSetup, setupAvailableQty);
    final clampedGoodCount = newGoodCount < 0 ? 0 : newGoodCount;
    final totalProcessed = clampedGoodCount + scrapCount;
    final isDone = totalProcessed >= setupAvailableQty && setupAvailableQty > 0;

    int totalDuration = currentSetup.durationSeconds;
    DateTime? newStartTime = currentSetup.startTime;
    if (isDone && currentSetup.startTime != null) {
      final elapsed = now.difference(currentSetup.startTime!).inSeconds;
      totalDuration += (elapsed > 0 ? elapsed : 0);
      newStartTime = currentSetup.startTime; // Keep original start time for tracking
    }

    final newStatus = isDone
        ? 'completed'
        : (totalProcessed > 0 || currentSetup.durationSeconds > 0
            ? 'in_progress'
            : 'pending');

    int spareCount = currentSetup.actualSpareProducedQty;
    if (clampedGoodCount > setupAvailableQty) {
      spareCount = clampedGoodCount - setupAvailableQty;
    }

    currentSetups[setupIdx] = currentSetup.copyWith(
      status: newStatus,
      startTime: newStartTime,
      endTime: isDone ? (currentSetup.endTime ?? now) : null,
      clearEndTime: !isDone,
      durationSeconds: totalDuration,
      completedQty: clampedGoodCount,
      rejectedQty: scrapCount,
      actualSpareProducedQty: spareCount,
      remarks: 'pieces:$clampedGoodCount|scrap:$scrapCount${currentSetup.rejectionReason != null ? '|reason:${currentSetup.rejectionReason}' : ''}',
    );

    // Cascade clamp any subsequent setups if they exceeded newly available good pieces
    int runningAvail = clampedGoodCount;
    for (int k = setupIdx + 1; k < currentSetups.length; k++) {
      final nextS = currentSetups[k];
      final nextGood = _getCompletedPiecesForSetup(nextS, targetItem.quantity);
      final nextScrap = _getRejectedPiecesForSetup(nextS, targetItem.quantity);
      final clampedNextGood = nextGood.clamp(0, runningAvail);
      final maxNextScrapAllowed = (runningAvail - clampedNextGood).clamp(0, runningAvail);
      final clampedNextScrap = nextScrap.clamp(0, maxNextScrapAllowed);
      final nextTotalProc = clampedNextGood + clampedNextScrap;
      final nextIsDone = nextTotalProc >= runningAvail && runningAvail > 0;
      final nextStatus = nextIsDone
          ? 'completed'
          : (nextTotalProc > 0 || nextS.durationSeconds > 0 ? 'in_progress' : 'pending');

      currentSetups[k] = nextS.copyWith(
        status: nextStatus,
        clearEndTime: !nextIsDone,
        completedQty: clampedNextGood,
        rejectedQty: clampedNextScrap,
        remarks: 'pieces:$clampedNextGood|scrap:$clampedNextScrap${nextS.rejectionReason != null ? '|reason:${nextS.rejectionReason}' : ''}',
      );
      runningAvail = clampedNextGood;
    }

    final updatedItem = targetItem.copyWith(setups: currentSetups);
    mutableItems[itemIdx] = updatedItem;
    final updatedOrder = _activeOrder!.copyWith(items: mutableItems);

    _producedController.text = _calculateFinalProducedOutput(updatedItem).toString();

    setState(() {
      _activeOrder = updatedOrder;
      _activeItem = updatedItem;
    });

    try {
      await OrderService.updateOrder(updatedOrder);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Failed to update pieces in database: $e', color: Colors.white),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _undoScrapPiece(OrderItemModel activeItem, int setupNumber, int totalQty) async {
    if (_activeOrder == null) return;
    final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
    final itemIdx = mutableItems.indexWhere((i) => identical(i, activeItem) || i.name == activeItem.name);
    if (itemIdx == -1) return;

    final targetItem = mutableItems[itemIdx];
    final currentSetups = List<ItemSetupRequirement>.from(targetItem.setups);
    final setupIdx = currentSetups.indexWhere((s) => s.setupNumber == setupNumber);
    if (setupIdx == -1) return;

    final currentSetup = currentSetups[setupIdx];
    final setupAvailableQty = _getAvailableInputPiecesForSetup(currentSetups, setupIdx, targetItem.quantity);
    final currentGood = _getCompletedPiecesForSetup(currentSetup, setupAvailableQty);
    final currentScrap = _getRejectedPiecesForSetup(currentSetup, setupAvailableQty);
    if (currentScrap <= 0) return;

    final newScrap = currentScrap - 1;
    final totalProcessed = currentGood + newScrap;
    final isDone = totalProcessed >= setupAvailableQty && setupAvailableQty > 0;

    currentSetups[setupIdx] = currentSetup.copyWith(
      status: isDone ? 'completed' : (totalProcessed > 0 || currentSetup.durationSeconds > 0 ? 'in_progress' : 'pending'),
      clearEndTime: !isDone,
      rejectedQty: newScrap,
      isScrapped: false,
      remarks: 'pieces:$currentGood|scrap:$newScrap${newScrap > 0 && currentSetup.rejectionReason != null ? '|reason:${currentSetup.rejectionReason}' : ''}',
    );

    final updatedItem = targetItem.copyWith(setups: currentSetups);
    mutableItems[itemIdx] = updatedItem;
    final updatedOrder = _activeOrder!.copyWith(items: mutableItems);

    _producedController.text = _calculateFinalProducedOutput(updatedItem).toString();

    setState(() {
      _activeOrder = updatedOrder;
      _activeItem = updatedItem;
    });

    try {
      await OrderService.updateOrder(updatedOrder);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: TextWidget(text: 'Failed to update scrap in database: $e', color: Colors.white), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showScrapEntryDialog(OrderItemModel activeItem, ItemSetupRequirement activeSetup, int totalQty) {
    final itemSetups = activeItem.setups.isNotEmpty
        ? activeItem.setups
        : (_itemRequirementMap[_getBaseItemName(activeItem.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);
    final setupIdx = itemSetups.indexWhere((s) => s.setupNumber == activeSetup.setupNumber);
    final setupAvailableQty = _getAvailableInputPiecesForSetup(itemSetups, setupIdx != -1 ? setupIdx : 0, activeItem.quantity);
    final currentGood = _getCompletedPiecesForSetup(activeSetup, setupAvailableQty);
    final currentScrap = _getRejectedPiecesForSetup(activeSetup, setupAvailableQty);
    final maxScrapAllowed = (setupAvailableQty - (currentGood + currentScrap)).clamp(0, setupAvailableQty);
    if (maxScrapAllowed <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextWidget(text: 'All available pieces for this setup have already been processed.', color: Colors.white),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    int scrapCount = 1;
    String selectedReason = 'Tool Breakage / Chipping';
    final reasons = [
      'Tool Breakage / Chipping',
      'Dimensional Out of Tolerance',
      'Surface Finish / Chatter Mark',
      'Machine Malfunction / Shift',
      'Raw Material Defect / Crack',
      'Operator Setup / Loading Error',
      'Other / Unspecified',
    ];
    final remarksController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          backgroundColor: Colors.white,
          clipBehavior: Clip.antiAlias,
          child: Container(
            width: 480,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade100),
                      ),
                      child: Icon(Icons.warning_amber_rounded, size: 24, color: Colors.red.shade700),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            text: 'Log Damaged / Scrap Pieces',
                            fontsize: 16,
                            fontWeight: bold,
                            color: priText,
                          ),
                          const SizedBox(height: 2),
                          TextWidget(
                            text: 'Setup ${activeSetup.setupNumber}: ${activeSetup.setupName.isNotEmpty ? activeSetup.setupName : "Setup ${activeSetup.setupNumber}"}',
                            fontsize: 12,
                            color: secText,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20, color: Colors.grey),
                      onPressed: () => Navigator.pop(dialogCtx),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Operator Touch Stepper Card Container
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
                          const TextWidget(
                            text: 'Quantity to Scrap',
                            fontsize: 12,
                            fontWeight: bold,
                            color: Color(0xFF0F172A),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: pri.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: TextWidget(
                              text: 'Max: $maxScrapAllowed Pcs',
                              fontsize: 11,
                              fontWeight: bold,
                              color: pri,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Large Stepper Row (Tall & Touch-Friendly)
                      Row(
                        children: [
                          // Minus Button
                          Material(
                            color: scrapCount > 1 ? Colors.white : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              onTap: scrapCount > 1 ? () => setDialogState(() => scrapCount--) : null,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: scrapCount > 1 ? Colors.red.shade300 : Colors.grey.shade300,
                                    width: 1.2,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.remove_rounded,
                                  size: 26,
                                  color: scrapCount > 1 ? Colors.red.shade700 : Colors.grey.shade400,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Count Display
                          Expanded(
                            child: Container(
                              height: 52,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.red.shade200, width: 1.2),
                              ),
                              child: TextWidget(
                                text: '$scrapCount ${scrapCount == 1 ? "Pc" : "Pcs"}',
                                fontsize: 20,
                                fontWeight: bold,
                                color: Colors.red.shade900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Plus Button
                          Material(
                            color: scrapCount < maxScrapAllowed ? Colors.white : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              onTap: scrapCount < maxScrapAllowed ? () => setDialogState(() => scrapCount++) : null,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: scrapCount < maxScrapAllowed ? Colors.red.shade300 : Colors.grey.shade300,
                                    width: 1.2,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 26,
                                  color: scrapCount < maxScrapAllowed ? Colors.red.shade700 : Colors.grey.shade400,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Quick Select Presets (Taller Touch Pills)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const TextWidget(text: 'Quick:', fontsize: 12, fontWeight: bold, color: Color(0xFF64748B)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _buildQuickPcsChip(1, scrapCount, maxScrapAllowed, (val) => setDialogState(() => scrapCount = val)),
                                if (maxScrapAllowed >= 2)
                                  _buildQuickPcsChip(2, scrapCount, maxScrapAllowed, (val) => setDialogState(() => scrapCount = val)),
                                if (maxScrapAllowed >= 5)
                                  _buildQuickPcsChip(5, scrapCount, maxScrapAllowed, (val) => setDialogState(() => scrapCount = val)),
                                if (maxScrapAllowed > 2)
                                  _buildQuickPcsChip(maxScrapAllowed, scrapCount, maxScrapAllowed, (val) => setDialogState(() => scrapCount = val), label: 'All ($maxScrapAllowed)'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Defect Reason
                const TextWidget(text: 'Rejection / Defect Reason:', fontsize: 12, fontWeight: bold, color: Color(0xFF0F172A)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: selectedReason,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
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
                  items: reasons.map((r) => DropdownMenuItem(value: r, child: TextWidget(text: r, fontsize: 13, color: const Color(0xFF0F172A)))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedReason = val);
                  },
                ),
                const SizedBox(height: 14),

                // Remarks
                const TextWidget(text: 'Remarks / Root Cause (Optional):', fontsize: 12, fontWeight: bold, color: Color(0xFF0F172A)),
                const SizedBox(height: 6),
                TextField(
                  controller: remarksController,
                  decoration: InputDecoration(
                    hintText: 'e.g., tool chipped at groove 2, insert replaced...',
                    hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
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

                // Dialog Action Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(dialogCtx),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: secText,
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const TextWidget(text: 'Cancel', fontsize: 13, fontWeight: semiBold, color: Colors.grey),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(dialogCtx);
                        _logScrapPieces(
                          activeItem: activeItem,
                          setupNumber: activeSetup.setupNumber,
                          addedScrap: scrapCount,
                          reason: selectedReason,
                          remarks: remarksController.text.trim(),
                          totalQty: totalQty,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                        minimumSize: const Size(0, 48),
                        elevation: 1,
                      ),
                      icon: const Icon(Icons.check_circle_rounded, size: 18, color: Colors.white),
                      label: const TextWidget(text: 'Confirm Scrap Log', fontsize: 13, fontWeight: bold, color: Colors.white),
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

  Widget _buildQuickPcsChip(int value, int current, int max, Function(int) onSelect, {String? label}) {
    final isSelected = current == value;
    return InkWell(
      onTap: () => onSelect(value),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? Colors.red.shade700 : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? Colors.red.shade700 : const Color(0xFFCBD5E1),
            width: 1.2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.red.shade700.withOpacity(0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  )
                ]
              : null,
        ),
        child: TextWidget(
          text: label ?? '$value Pcs',
          fontsize: 12,
          fontWeight: isSelected ? bold : semiBold,
          color: isSelected ? Colors.white : const Color(0xFF0F172A),
        ),
      ),
    );
  }

  Future<void> _logScrapPieces({
    required OrderItemModel activeItem,
    required int setupNumber,
    required int addedScrap,
    required String reason,
    required String remarks,
    required int totalQty,
  }) async {
    if (_activeOrder == null) return;
    final now = DateTime.now();

    final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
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
    final setupAvailableQty = _getAvailableInputPiecesForSetup(currentSetups, setupIdx, targetItem.quantity);
    final currentGood = _getCompletedPiecesForSetup(currentSetup, setupAvailableQty);
    final currentScrap = _getRejectedPiecesForSetup(currentSetup, setupAvailableQty);
    final newScrap = (currentScrap + addedScrap).clamp(0, setupAvailableQty);
    final totalProcessed = currentGood + newScrap;
    final isDone = totalProcessed >= setupAvailableQty && setupAvailableQty > 0;
    final isFullScrap = (newScrap >= setupAvailableQty && currentGood == 0);

    int totalDuration = currentSetup.durationSeconds;
    DateTime? newStartTime = currentSetup.startTime;
    if (isDone && currentSetup.startTime != null) {
      final elapsed = now.difference(currentSetup.startTime!).inSeconds;
      totalDuration += (elapsed > 0 ? elapsed : 0);
      newStartTime = currentSetup.startTime; // Keep original start time for tracking
    }

    currentSetups[setupIdx] = currentSetup.copyWith(
      status: isDone ? 'completed' : (currentSetup.status == 'pending' ? 'in_progress' : currentSetup.status),
      startTime: newStartTime,
      endTime: isDone ? (currentSetup.endTime ?? now) : null,
      durationSeconds: totalDuration,
      completedQty: currentGood,
      rejectedQty: newScrap,
      rejectionReason: reason,
      isScrapped: isFullScrap,
      remarks: 'pieces:$currentGood|scrap:$newScrap|reason:$reason${remarks.isNotEmpty ? '|$remarks' : ''}',
    );

    // Cascade clamp subsequent setups if they exceeded newly available good pieces
    int runningAvail = currentGood;
    for (int k = setupIdx + 1; k < currentSetups.length; k++) {
      final nextS = currentSetups[k];
      final nextGood = _getCompletedPiecesForSetup(nextS, targetItem.quantity);
      final nextScrap = _getRejectedPiecesForSetup(nextS, targetItem.quantity);
      final clampedNextGood = nextGood.clamp(0, runningAvail);
      final maxNextScrapAllowed = (runningAvail - clampedNextGood).clamp(0, runningAvail);
      final clampedNextScrap = nextScrap.clamp(0, maxNextScrapAllowed);
      final nextTotalProc = clampedNextGood + clampedNextScrap;
      final nextIsDone = nextTotalProc >= runningAvail && runningAvail > 0;

      currentSetups[k] = nextS.copyWith(
        status: nextIsDone ? 'completed' : (nextTotalProc > 0 ? 'in_progress' : nextS.status),
        completedQty: clampedNextGood,
        rejectedQty: clampedNextScrap,
        remarks: 'pieces:$clampedNextGood|scrap:$clampedNextScrap${nextS.rejectionReason != null ? '|reason:${nextS.rejectionReason}' : ''}',
      );
      runningAvail = clampedNextGood;
    }

    final updatedItem = targetItem.copyWith(setups: currentSetups);
    mutableItems[itemIdx] = updatedItem;
    final updatedOrder = _activeOrder!.copyWith(items: mutableItems);

    _producedController.text = _calculateFinalProducedOutput(updatedItem).toString();

    setState(() {
      _activeOrder = updatedOrder;
      _activeItem = updatedItem;
    });

    try {
      await OrderService.updateOrder(updatedOrder);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(
              text: 'Logged $addedScrap scrap piece(s) for Setup $setupNumber ($reason).',
              color: Colors.white,
            ),
            backgroundColor: Colors.red.shade700,
            duration: const Duration(seconds: 2),
          ),
        );

        if (isFullScrap) {
          _showFullScrapDialog(updatedItem, currentSetups[setupIdx], totalQty, reason);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Failed to update scrap in database: $e', color: Colors.white),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showReRequestMaterialDialog(OrderItemModel activeItem, ItemSetupRequirement setup) {
    if (_activeOrder == null) return;
    final order = _activeOrder!;
    final scrapQty = setup.rejectedQty > 0 ? setup.rejectedQty : (activeItem.rejectedQty > 0 ? activeItem.rejectedQty : 1);

    final reasonController = TextEditingController(text: 'Replacement raw material required due to production scrap.');
    final currentHour = DateTime.now().hour;
    String selectedShift = (currentHour >= 20 || currentHour < 8) ? 'night' : 'day';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.inventory_2_outlined, color: Colors.amber.shade900, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          text: 'Request Raw Material for Waste',
                          fontsize: 15,
                          fontWeight: bold,
                          color: const Color(0xFF0F172A),
                        ),
                        TextWidget(
                          text: '${order.orderId} • ${activeItem.name} (Setup #${setup.setupNumber})',
                          fontsize: 11,
                          color: const Color(0xFF64748B),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextWidget(text: 'Original Quantity:', fontsize: 12, color: const Color(0xFF64748B)),
                              TextWidget(text: '${activeItem.quantity} pcs', fontsize: 12, fontWeight: bold, color: const Color(0xFF0F172A)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextWidget(text: 'Good Quantity:', fontsize: 12, color: const Color(0xFF10B981)),
                              TextWidget(text: '${setup.completedQty} pcs', fontsize: 12, fontWeight: bold, color: const Color(0xFF10B981)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextWidget(text: 'Wasted/Scrapped Qty:', fontsize: 12, color: Colors.red.shade700),
                              TextWidget(text: '$scrapQty pcs', fontsize: 12, fontWeight: bold, color: Colors.red.shade700),
                            ],
                          ),
                          const Divider(height: 12, thickness: 0.5),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextWidget(text: 'Replacement Requested Qty:', fontsize: 12, fontWeight: bold, color: const Color(0xFF0A2F59)),
                              TextWidget(text: '$scrapQty pcs', fontsize: 13, fontWeight: bold, color: const Color(0xFF0A2F59)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextWidget(
                      text: 'Select Execution Shift:',
                      fontsize: 12.5,
                      fontWeight: bold,
                      color: const Color(0xFF0F172A),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => selectedShift = 'day'),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: selectedShift == 'day' ? const Color(0xFF0A2F59) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.wb_sunny_rounded,
                                      size: 15,
                                      color: selectedShift == 'day' ? Colors.white : const Color(0xFF64748B),
                                    ),
                                    const SizedBox(width: 6),
                                    TextWidget(
                                      text: 'Day Shift',
                                      fontsize: 11.5,
                                      fontWeight: selectedShift == 'day' ? bold : FontWeight.normal,
                                      color: selectedShift == 'day' ? Colors.white : const Color(0xFF64748B),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => selectedShift = 'night'),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: selectedShift == 'night' ? const Color(0xFF0F172A) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.nights_stay_rounded,
                                      size: 15,
                                      color: selectedShift == 'night' ? Colors.amber : const Color(0xFF64748B),
                                    ),
                                    const SizedBox(width: 6),
                                    TextWidget(
                                      text: 'Night Shift',
                                      fontsize: 11.5,
                                      fontWeight: selectedShift == 'night' ? bold : FontWeight.normal,
                                      color: selectedShift == 'night' ? Colors.white : const Color(0xFF64748B),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selectedShift == 'night') ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.indigo.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.bolt_rounded, size: 16, color: Colors.indigo.shade800),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextWidget(
                                text: 'Night Shift selection enables automatic raw material approval & stock issue!',
                                fontsize: 10.5,
                                color: Colors.indigo.shade900,
                                fontWeight: bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextWidget(
                      text: 'Reason / Remarks for Re-Request:',
                      fontsize: 12.5,
                      fontWeight: bold,
                      color: const Color(0xFF0F172A),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: reasonController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'Enter reason for replacement raw material request...',
                        hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        contentPadding: const EdgeInsets.all(10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const TextWidget(text: 'Cancel', fontsize: 13, color: Color(0xFF64748B)),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _executeRawMaterialReRequest(
                      activeItem: activeItem,
                      setup: setup,
                      scrapQty: scrapQty,
                      reason: reasonController.text.trim(),
                      shift: selectedShift,
                    );
                  },
                  icon: const Icon(Icons.send_rounded, size: 16, color: Colors.white),
                  label: const TextWidget(
                    text: 'Submit Re-Request',
                    fontsize: 13,
                    fontWeight: bold,
                    color: Colors.white,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _executeRawMaterialReRequest({
    required OrderItemModel activeItem,
    required ItemSetupRequirement setup,
    required int scrapQty,
    required String reason,
    String shift = 'day',
  }) async {
    if (_activeOrder == null) return;
    setState(() => _submitting = true);

    try {
      final order = _activeOrder!;
      final currentOp = (ApiService.username != null && ApiService.username!.trim().isNotEmpty && ApiService.username != 'TechnoHands' && ApiService.username != 'admin')
          ? ApiService.username!.trim()
          : (activeItem.assignedOperator ?? order.assignedOperator ?? 'Operator');

      debugPrint('[RE-REQUEST LOG] Submitting raw material re-request for Order: ${order.orderId}, Item: ${activeItem.name}, Setup: ${setup.setupNumber}, Operator: $currentOp, Scrap Qty: $scrapQty, Shift: $shift, Reason: $reason');

      final payload = {
        'itemName': activeItem.name,
        'setupNumber': setup.setupNumber,
        'operatorName': currentOp,
        'scrapQty': scrapQty,
        'reason': reason,
        'shift': shift,
      };

      final response = await ApiService.post('/orders/${order.orderId}/re-request-material', payload);

      debugPrint('[RE-REQUEST LOG SUCCESS] Raw material re-request accepted for Order: ${order.orderId}');

      final bool isAutoApproved = response != null && response['autoApproved'] == true;
      final bool isNightShift = response != null && response['isNightShift'] == true;
      final String msg = response != null && response['message'] != null
          ? response['message'].toString()
          : (isAutoApproved
              ? '⚡ Night Shift Auto-Approved! Replacement raw material issued.'
              : 'Raw material re-request submitted successfully!');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: isAutoApproved ? const Color(0xFF10B981) : (isNightShift ? Colors.orange.shade800 : const Color(0xFF10B981)),
            duration: const Duration(seconds: 4),
            content: TextWidget(
              text: msg,
              fontsize: 13,
              fontWeight: bold,
              color: Colors.white,
            ),
          ),
        );
      }

      await _loadData();
    } catch (e) {
      debugPrint('[Raw Material Re-Request Error] $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: TextWidget(
              text: 'Failed to submit re-request: $e',
              fontsize: 13,
              color: Colors.white,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _approveRawMaterialReRequest({
    required OrderItemModel activeItem,
    required ItemSetupRequirement setup,
  }) async {
    if (_activeOrder == null) return;
    setState(() => _submitting = true);
    try {
      final order = _activeOrder!;
      final approver = (ApiService.username != null && ApiService.username!.trim().isNotEmpty && ApiService.username != 'TechnoHands')
          ? ApiService.username!.trim()
          : 'Admin';

      final payload = {
        'itemName': activeItem.name,
        'setupNumber': setup.setupNumber,
        'approvedBy': approver,
      };

      final response = await ApiService.post('/orders/${order.orderId}/approve-re-request', payload);

      if (mounted) {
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
      await _loadData();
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
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _rejectRawMaterialReRequest({
    required OrderItemModel activeItem,
    required ItemSetupRequirement setup,
  }) async {
    if (_activeOrder == null) return;
    setState(() => _submitting = true);
    try {
      final order = _activeOrder!;
      final payload = {
        'itemName': activeItem.name,
        'setupNumber': setup.setupNumber,
        'rejectedBy': ApiService.username ?? 'Admin',
      };

      await ApiService.post('/orders/${order.orderId}/reject-re-request', payload);

      if (mounted) {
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
      await _loadData();
    } catch (e) {
      debugPrint('[Reject Re-Request Error] $e');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _showExtraSpareMaterialDialog(OrderItemModel activeItem, ItemSetupRequirement setup) async {
    final extraController = TextEditingController(text: '1');
    final reasonController = TextEditingController();
    String selectedShift = 'day';

    double qtyPerPiece = 1.0;
    String materialUnit = 'Kgs';
    String materialName = activeItem.issuedMaterialName ?? activeItem.materialRequired ?? 'Raw Material';

    final baseName = _getBaseItemName(activeItem.name).toLowerCase();
    final reqDoc = _itemRequirementMap[baseName];
    if (reqDoc != null && reqDoc.rawMaterials.isNotEmpty) {
      final rm = reqDoc.rawMaterials.first;
      if (rm.materialName.isNotEmpty) materialName = rm.materialName;
      if (rm.quantityPerPiece > 0) qtyPerPiece = rm.quantityPerPiece;
      if (rm.unit.isNotEmpty) materialUnit = rm.unit;
    }

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final parsedExtra = int.tryParse(extraController.text.trim()) ?? 0;
            final calculatedMatNeeded = (parsedExtra * qtyPerPiece).toStringAsFixed(2);

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.add_shopping_cart_rounded, size: 22, color: Colors.purple.shade900),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: TextWidget(
                      text: 'Request Extra / Spare Raw Material',
                      fontsize: 15,
                      fontWeight: bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: 'Enter Extra Quantity (Pieces):',
                      fontsize: 12.5,
                      fontWeight: bold,
                      color: const Color(0xFF0F172A),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: extraController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setModalState(() {}),
                      decoration: InputDecoration(
                        hintText: 'e.g. 5',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.purple.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.purple.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calculate_outlined, size: 18, color: Colors.purple.shade800),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: TextStyle(fontSize: 12, color: Colors.purple.shade900),
                                children: [
                                  const TextSpan(text: 'Required Raw Material: '),
                                  TextSpan(
                                    text: '$calculatedMatNeeded $materialUnit',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  TextSpan(
                                    text: ' ($qtyPerPiece $materialUnit/pc × $parsedExtra pcs)',
                                    style: const TextStyle(fontSize: 10.5, fontStyle: FontStyle.italic),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextWidget(
                      text: 'Select Shift:',
                      fontsize: 12.5,
                      fontWeight: bold,
                      color: const Color(0xFF0F172A),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.all(3),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => selectedShift = 'day'),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: selectedShift == 'day' ? const Color(0xFF0A2F59) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.wb_sunny_rounded,
                                      size: 15,
                                      color: selectedShift == 'day' ? Colors.white : const Color(0xFF64748B),
                                    ),
                                    const SizedBox(width: 6),
                                    TextWidget(
                                      text: 'Day Shift',
                                      fontsize: 11.5,
                                      fontWeight: selectedShift == 'day' ? bold : FontWeight.normal,
                                      color: selectedShift == 'day' ? Colors.white : const Color(0xFF64748B),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => setModalState(() => selectedShift = 'night'),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: selectedShift == 'night' ? const Color(0xFF0F172A) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.nights_stay_rounded,
                                      size: 15,
                                      color: selectedShift == 'night' ? Colors.amber : const Color(0xFF64748B),
                                    ),
                                    const SizedBox(width: 6),
                                    TextWidget(
                                      text: 'Night Shift',
                                      fontsize: 11.5,
                                      fontWeight: selectedShift == 'night' ? bold : FontWeight.normal,
                                      color: selectedShift == 'night' ? Colors.white : const Color(0xFF64748B),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selectedShift == 'night') ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.indigo.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.bolt_rounded, size: 16, color: Colors.indigo.shade800),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextWidget(
                                text: 'Night Shift selection enables automatic raw material approval & stock issue!',
                                fontsize: 10.5,
                                color: Colors.indigo.shade900,
                                fontWeight: bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextWidget(
                      text: 'Reason / Remarks for Extra Material:',
                      fontsize: 12.5,
                      fontWeight: bold,
                      color: const Color(0xFF0F172A),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: reasonController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'e.g. Extra spare piece request for customer buffer / trial...',
                        hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        contentPadding: const EdgeInsets.all(10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const TextWidget(text: 'Cancel', fontsize: 13, color: Color(0xFF64748B)),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple.shade800,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    final extraQty = int.tryParse(extraController.text.trim()) ?? 0;
                    if (extraQty <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please enter a valid extra quantity > 0')),
                      );
                      return;
                    }
                    Navigator.pop(ctx);
                    await _executeExtraSpareMaterialRequest(
                      activeItem: activeItem,
                      setup: setup,
                      extraQty: extraQty,
                      reason: reasonController.text.trim(),
                      shift: selectedShift,
                    );
                  },
                  icon: const Icon(Icons.send_rounded, size: 16, color: Colors.white),
                  label: const TextWidget(
                    text: 'Submit Request',
                    fontsize: 13,
                    fontWeight: bold,
                    color: Colors.white,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _executeExtraSpareMaterialRequest({
    required OrderItemModel activeItem,
    required ItemSetupRequirement setup,
    required int extraQty,
    required String reason,
    String shift = 'day',
  }) async {
    if (_activeOrder == null) return;
    setState(() => _submitting = true);

    try {
      final order = _activeOrder!;
      final currentOp = (ApiService.username != null && ApiService.username!.trim().isNotEmpty && ApiService.username != 'TechnoHands' && ApiService.username != 'admin')
          ? ApiService.username!.trim()
          : (activeItem.assignedOperator ?? order.assignedOperator ?? 'Operator');

      final payload = {
        'itemName': activeItem.name,
        'setupNumber': setup.setupNumber,
        'operatorName': currentOp,
        'extraQty': extraQty,
        'reason': reason,
        'shift': shift,
      };

      final response = await ApiService.post('/orders/${order.orderId}/extra-spare-request', payload);

      final bool isAutoApproved = response != null && response['autoApproved'] == true;
      final bool isNightShift = response != null && response['isNightShift'] == true;
      final String msg = response != null && response['message'] != null
          ? response['message'].toString()
          : (isAutoApproved
              ? '⚡ Night Shift Auto-Approved! Extra raw material issued.'
              : 'Extra/Spare raw material request submitted successfully!');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: isAutoApproved ? const Color(0xFF10B981) : (isNightShift ? Colors.orange.shade800 : Colors.purple.shade800),
            duration: const Duration(seconds: 4),
            content: TextWidget(
              text: msg,
              fontsize: 13,
              fontWeight: bold,
              color: Colors.white,
            ),
          ),
        );
      }

      await _loadData(forceReload: true);
    } catch (e) {
      debugPrint('[Extra Spare Request Error] $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: TextWidget(
              text: 'Failed to submit extra material request: $e',
              fontsize: 13,
              color: Colors.white,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _approveExtraSpareMaterialRequest({
    required OrderItemModel activeItem,
    required ItemSetupRequirement setup,
  }) async {
    if (_activeOrder == null) return;
    setState(() => _submitting = true);
    try {
      final order = _activeOrder!;
      final approver = (ApiService.username != null && ApiService.username!.trim().isNotEmpty && ApiService.username != 'TechnoHands')
          ? ApiService.username!.trim()
          : 'Admin';

      final payload = {
        'itemName': activeItem.name,
        'setupNumber': setup.setupNumber,
        'approvedBy': approver,
      };

      final response = await ApiService.post('/orders/${order.orderId}/approve-extra-spare-request', payload);

      if (mounted) {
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
      await _loadData(forceReload: true);
    } catch (e) {
      debugPrint('[Approve Extra Request Error] $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: TextWidget(
              text: 'Failed to approve extra request: $e',
              fontsize: 13,
              color: Colors.white,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _rejectExtraSpareMaterialRequest({
    required OrderItemModel activeItem,
    required ItemSetupRequirement setup,
  }) async {
    if (_activeOrder == null) return;
    setState(() => _submitting = true);
    try {
      final order = _activeOrder!;
      final payload = {
        'itemName': activeItem.name,
        'setupNumber': setup.setupNumber,
        'rejectedBy': ApiService.username ?? 'Admin',
      };

      await ApiService.post('/orders/${order.orderId}/reject-extra-spare-request', payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.orange,
            content: TextWidget(
              text: 'Extra material request rejected.',
              fontsize: 13,
              color: Colors.white,
            ),
          ),
        );
      }
      await _loadData(forceReload: true);
    } catch (e) {
      debugPrint('[Reject Extra Request Error] $e');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _cancelExtraSpareMaterialRequest({
    required OrderItemModel activeItem,
    required ItemSetupRequirement setup,
  }) async {
    if (_activeOrder == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.cancel_outlined, size: 22, color: Colors.red.shade700),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: TextWidget(
                text: 'Cancel Extra Material Request?',
                fontsize: 15,
                fontWeight: bold,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextWidget(
              text: 'Are you sure you want to cancel and clear this pending extra raw material request?',
              fontsize: 13,
              color: secText,
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Icon(Icons.inventory_2_outlined, size: 16, color: pri),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextWidget(
                      text: 'Requested Extra: ${setup.extraRequestedQty} Pcs${setup.extraRequestReason != null && setup.extraRequestReason!.isNotEmpty ? " (${setup.extraRequestReason})" : ""}',
                      fontsize: 12,
                      fontWeight: FontWeight.w600,
                      color: priText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const TextWidget(text: 'No, Keep Pending', fontsize: 13, color: Color(0xFF64748B)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.white),
            label: const TextWidget(
              text: 'Yes, Cancel Request',
              fontsize: 13,
              fontWeight: bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _submitting = true);
    try {
      final order = _activeOrder!;
      final currentOp = (ApiService.username != null && ApiService.username!.trim().isNotEmpty && ApiService.username != 'TechnoHands')
          ? ApiService.username!.trim()
          : (activeItem.assignedOperator ?? order.assignedOperator ?? 'Operator');

      final payload = {
        'itemName': activeItem.name,
        'setupNumber': setup.setupNumber,
        'cancelledBy': currentOp,
      };

      await ApiService.post('/orders/${order.orderId}/cancel-extra-spare-request', payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 4),
            content: TextWidget(
              text: 'Extra raw material request cancelled and cleared.',
              fontsize: 13,
              fontWeight: bold,
              color: Colors.white,
            ),
          ),
        );
      }
      await _loadData(forceReload: true);
    } catch (e) {
      debugPrint('[Cancel Extra Request Error] $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: TextWidget(
              text: 'Failed to cancel request: $e',
              fontsize: 13,
              color: Colors.white,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _showPendingExtraSpareDetailsDialog(OrderItemModel activeItem, ItemSetupRequirement setup) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.hourglass_top_rounded, size: 22, color: Colors.amber.shade900),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: TextWidget(
                text: 'Extra Material Request Pending',
                fontsize: 15,
                fontWeight: bold,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextWidget(text: 'Requested Extra Pieces:', fontsize: 12, color: secText),
                      TextWidget(
                        text: '${setup.extraRequestedQty} Pcs',
                        fontsize: 13,
                        fontWeight: bold,
                        color: Colors.amber.shade900,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextWidget(text: 'Status:', fontsize: 12, color: secText),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: TextWidget(
                          text: 'Pending Admin / Store Approval',
                          fontsize: 11,
                          fontWeight: bold,
                          color: Colors.amber.shade900,
                        ),
                      ),
                    ],
                  ),
                  if (setup.extraRequestReason != null && setup.extraRequestReason!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    TextWidget(
                      text: 'Reason: ${setup.extraRequestReason}',
                      fontsize: 11.5,
                      color: const Color(0xFF334155),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextWidget(
              text: 'If this was requested by mistake or is no longer needed, you can cancel and clear it below.',
              fontsize: 12,
              color: secText,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const TextWidget(text: 'Close', fontsize: 13, color: Color(0xFF64748B)),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade700,
              side: BorderSide(color: Colors.red.shade300),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _cancelExtraSpareMaterialRequest(activeItem: activeItem, setup: setup);
            },
            icon: const Icon(Icons.cancel_outlined, size: 16),
            label: const TextWidget(
              text: 'Cancel / Clear Request',
              fontsize: 12.5,
              fontWeight: bold,
              color: Colors.red,
            ),
          ),
          if (_canApproveRawMaterial) ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _approveExtraSpareMaterialRequest(activeItem: activeItem, setup: setup);
              },
              icon: const Icon(Icons.check_circle_outline, size: 16, color: Colors.white),
              label: const TextWidget(
                text: 'Approve & Issue',
                fontsize: 12.5,
                fontWeight: bold,
                color: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _updateActualSpareProducedQty({
    required OrderItemModel activeItem,
    required ItemSetupRequirement setup,
    required int newSpareQty,
  }) async {
    if (_activeOrder == null) return;
    final targetExtra = setup.extraRequestedQty;
    final clampedSpareQty = targetExtra > 0 ? newSpareQty.clamp(0, targetExtra) : newSpareQty;

    setState(() => _submitting = true);
    try {
      final order = _activeOrder!;
      final updatedSetups = activeItem.setups.map((s) {
        if (s.setupNumber == setup.setupNumber) {
          final newCompleted = s.completedQty + 1;
          return s.copyWith(
            completedQty: newCompleted,
            actualSpareProducedQty: clampedSpareQty,
          ).toMap();
        }
        return s.toMap();
      }).toList();

      final updatedItems = order.items.map((i) {
        if (i.name == activeItem.name) {
          final newProduced = i.producedQty + 1;
          return i.copyWith(
            producedQty: newProduced,
            setups: updatedSetups.map((st) => ItemSetupRequirement.fromMap(st)).toList(),
          ).toMap();
        }
        return i.toMap();
      }).toList();

      final payload = {'items': updatedItems};
      await ApiService.put('/orders/${order.orderId}', payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: TextWidget(
              text: 'Recorded $clampedSpareQty Pcs Extra/Spare Processed at Setup #${setup.setupNumber}!',
              fontsize: 13,
              fontWeight: bold,
              color: Colors.white,
            ),
          ),
        );
      }
      await _loadData(forceReload: true);
    } catch (e) {
      debugPrint('[Update Actual Spare Error] $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: TextWidget(text: 'Failed to record spare production: $e', fontsize: 13, color: Colors.white),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }


  Future<void> _showToolReplacementRequestDialog(OrderItemModel activeItem, int setupNumber) async {
    // Gather all tool options from issued tools and item master
    final issuedTools = activeItem.getIssuedTools();
    final masterReq = _itemRequirementMap[_getBaseItemName(activeItem.name).toLowerCase()];
    final masterTools = masterReq?.tools ?? [];

    final Set<String> toolKeys = {};
    final List<Map<String, String>> toolOptions = [];

    for (final t in issuedTools) {
      final code = (t['code'] ?? '').toString().trim();
      final name = (t['name'] ?? '').toString().trim();
      final key = '$code-$name';
      if ((code.isNotEmpty || name.isNotEmpty) && !toolKeys.contains(key)) {
        toolKeys.add(key);
        toolOptions.add({
          'code': code.isNotEmpty ? code : 'TL',
          'name': name.isNotEmpty ? name : code,
        });
      }
    }

    for (final mt in masterTools) {
      final code = mt.toolCode.trim();
      final name = mt.toolName.trim();
      final key = '$code-$name';
      if ((code.isNotEmpty || name.isNotEmpty) && !toolKeys.contains(key)) {
        toolKeys.add(key);
        toolOptions.add({
          'code': code.isNotEmpty ? code : 'TL',
          'name': name.isNotEmpty ? name : code,
        });
      }
    }

    if (toolOptions.isEmpty) {
      toolOptions.add({'code': 'TL-01', 'name': 'Standard Endmill / Insert'});
      toolOptions.add({'code': 'TL-02', 'name': 'Drill Bit / Reamer'});
      toolOptions.add({'code': 'TL-03', 'name': 'Turning Insert (CNMG / WNMG)'});
    }

    final Set<String> selectedToolKeys = {
      if (toolOptions.isNotEmpty) '${toolOptions.first['code']}-${toolOptions.first['name']}',
    };
    final currentHour = DateTime.now().hour;
    String selectedShift = (currentHour >= 20 || currentHour < 8) ? 'night' : 'day';

    final searchCtrl = TextEditingController();
    String toolSearchQuery = '';
    String selectedReason = 'Insert Chipped';
    int requestedQty = 1;
    final notesCtrl = TextEditingController();
    bool isSubmitting = false;

    final reasons = [
      'Insert Chipped',
      'Tool Snapped / Broken',
      'Excessive Wear & Tear',
      'Dimensional Tolerance Loss',
      'Surface Finish Degradation',
      'Incorrect Geometry / Burn Marks',
      'Other',
    ];

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final filteredTools = toolOptions.where((opt) {
            if (toolSearchQuery.isEmpty) return true;
            final q = toolSearchQuery.toLowerCase();
            return (opt['code'] ?? '').toLowerCase().contains(q) ||
                   (opt['name'] ?? '').toLowerCase().contains(q);
          }).toList();

          final selectedToolList = toolOptions.where((opt) {
            final key = '${opt['code']}-${opt['name']}';
            return selectedToolKeys.contains(key);
          }).toList();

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
                                color: warn.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.handyman_rounded, size: 22, color: warn),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(
                                  text: 'Request Tool Replacement',
                                  fontsize: bodyLarge,
                                  fontWeight: bold,
                                  color: priText,
                                ),
                                TextWidget(
                                  text: 'Setup $setupNumber • ${activeItem.name}',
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
                    const SizedBox(height: 16),

                    // Shift Selection Toggle
                    TextWidget(text: 'Select Shift Context', fontsize: 12, fontWeight: bold, color: priText),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: isSubmitting ? null : () => setDialogState(() => selectedShift = 'day'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                              decoration: BoxDecoration(
                                color: selectedShift == 'day' ? const Color(0xFF0A2F59) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selectedShift == 'day' ? const Color(0xFF0A2F59) : const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.wb_sunny_rounded, size: 16, color: selectedShift == 'day' ? Colors.white : const Color(0xFF64748B)),
                                  const SizedBox(width: 6),
                                  TextWidget(
                                    text: 'Day Shift (Approval Req.)',
                                    fontsize: 11,
                                    fontWeight: selectedShift == 'day' ? bold : FontWeight.normal,
                                    color: selectedShift == 'day' ? Colors.white : const Color(0xFF64748B),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: isSubmitting ? null : () => setDialogState(() => selectedShift = 'night'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                              decoration: BoxDecoration(
                                color: selectedShift == 'night' ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selectedShift == 'night' ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.nights_stay_rounded, size: 16, color: selectedShift == 'night' ? Colors.amber : const Color(0xFF64748B)),
                                  const SizedBox(width: 6),
                                  TextWidget(
                                    text: 'Night Shift (Auto-Approved)',
                                    fontsize: 11,
                                    fontWeight: selectedShift == 'night' ? bold : FontWeight.normal,
                                    color: selectedShift == 'night' ? Colors.white : const Color(0xFF64748B),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: selectedShift == 'night' ? const Color(0xFFFFFBEB) : const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selectedShift == 'night' ? const Color(0xFFFCD34D) : const Color(0xFFBFDBFE),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selectedShift == 'night' ? Icons.bolt_rounded : Icons.notifications_active_rounded,
                            size: 16,
                            color: selectedShift == 'night' ? Colors.amber.shade900 : const Color(0xFF1D4ED8),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextWidget(
                              text: selectedShift == 'night'
                                  ? '🌙 Night Shift: Replacement tool will be AUTO-APPROVED & INSTANTLY ISSUED from Tool Room inventory so production is not halted!'
                                  : '☀️ Day Shift: Request will trigger Notification Bell alert for Programmer / Tool Room approval & manual dispense.',
                              fontsize: 10.5,
                              color: selectedShift == 'night' ? Colors.amber.shade900 : const Color(0xFF1E40AF),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Multi-Tool selector header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            TextWidget(text: 'Select Broken / Worn Tools', fontsize: 12, fontWeight: bold, color: priText),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: selectedToolKeys.isEmpty ? Colors.red.shade50 : warn.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: selectedToolKeys.isEmpty ? Colors.red.shade300 : warn.withOpacity(0.35),
                                ),
                              ),
                              child: TextWidget(
                                text: '${selectedToolKeys.length} Selected',
                                fontsize: 10.5,
                                fontWeight: bold,
                                color: selectedToolKeys.isEmpty ? Colors.red.shade700 : warn,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            InkWell(
                              onTap: isSubmitting
                                  ? null
                                  : () {
                                      setDialogState(() {
                                        selectedToolKeys.addAll(toolOptions.map((o) => '${o['code']}-${o['name']}'));
                                      });
                                    },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                child: TextWidget(text: 'Select All', fontsize: 11, fontWeight: bold, color: pri),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: isSubmitting
                                  ? null
                                  : () {
                                      setDialogState(() {
                                        selectedToolKeys.clear();
                                      });
                                    },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                child: TextWidget(text: 'Clear', fontsize: 11, fontWeight: bold, color: secText),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Search field if many tools
                    if (toolOptions.length > 4) ...[
                      Container(
                        height: 36,
                        margin: const EdgeInsets.only(bottom: 6),
                        child: TextField(
                          controller: searchCtrl,
                          onChanged: (val) => setDialogState(() => toolSearchQuery = val.trim()),
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            hintText: 'Search tools by code or name...',
                            hintStyle: TextStyle(fontSize: 11, color: secText),
                            prefixIcon: const Icon(Icons.search, size: 16),
                            suffixIcon: toolSearchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 14),
                                    onPressed: () {
                                      searchCtrl.clear();
                                      setDialogState(() => toolSearchQuery = '');
                                    },
                                  )
                                : null,
                            contentPadding: EdgeInsets.zero,
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                            ),
                          ),
                        ),
                      ),
                    ],

                    // Scrollable multi-select tool list
                    Container(
                      constraints: const BoxConstraints(maxHeight: 180),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selectedToolKeys.isEmpty ? Colors.red.shade300 : const Color(0xFFCBD5E1),
                        ),
                      ),
                      child: filteredTools.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(16),
                              alignment: Alignment.center,
                              child: TextWidget(text: 'No tools match "$toolSearchQuery"', fontsize: 11.5, color: secText),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filteredTools.length,
                              separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFE2E8F0)),
                              itemBuilder: (ctx, idx) {
                                final opt = filteredTools[idx];
                                final key = '${opt['code']}-${opt['name']}';
                                final isSelected = selectedToolKeys.contains(key);

                                return InkWell(
                                  onTap: isSubmitting
                                      ? null
                                      : () {
                                          setDialogState(() {
                                            if (isSelected) {
                                              selectedToolKeys.remove(key);
                                            } else {
                                              selectedToolKeys.add(key);
                                            }
                                          });
                                        },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: Checkbox(
                                            value: isSelected,
                                            activeColor: warn,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                            onChanged: isSubmitting
                                                ? null
                                                : (v) {
                                                    setDialogState(() {
                                                      if (v == true) {
                                                        selectedToolKeys.add(key);
                                                      } else {
                                                        selectedToolKeys.remove(key);
                                                      }
                                                    });
                                                  },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0A2F59),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: TextWidget(
                                            text: opt['code'] ?? 'TL',
                                            fontsize: 10.5,
                                            fontWeight: bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextWidget(
                                            text: opt['name'] ?? '',
                                            fontsize: 12,
                                            fontWeight: isSelected ? bold : semiBold,
                                            color: priText,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),

                    // Selected chips preview
                    if (selectedToolList.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: selectedToolList.map((tool) {
                          final key = '${tool['code']}-${tool['name']}';
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: warn.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: warn.withOpacity(0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextWidget(
                                  text: '[${tool['code']}] ${tool['name']}',
                                  fontsize: 11,
                                  fontWeight: bold,
                                  color: const Color(0xFFB45309),
                                ),
                                const SizedBox(width: 4),
                                InkWell(
                                  onTap: isSubmitting
                                      ? null
                                      : () => setDialogState(() => selectedToolKeys.remove(key)),
                                  child: const Icon(Icons.close, size: 13, color: Color(0xFFB45309)),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ] else ...[
                      const SizedBox(height: 4),
                      TextWidget(
                        text: '* Please check at least one tool to request replacement.',
                        fontsize: 11,
                        color: Colors.red.shade700,
                        fontWeight: semiBold,
                      ),
                    ],
                    const SizedBox(height: 14),

                    // Reason Selector
                    TextWidget(text: 'Breakage / Replacement Reason', fontsize: 12, fontWeight: bold, color: priText),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedReason,
                          isExpanded: true,
                          icon: Icon(Icons.arrow_drop_down, color: secText),
                          items: reasons.map((r) {
                            return DropdownMenuItem<String>(
                              value: r,
                              child: TextWidget(
                                text: r,
                                fontsize: 12.5,
                                fontWeight: semiBold,
                                color: priText,
                              ),
                            );
                          }).toList(),
                          onChanged: isSubmitting
                              ? null
                              : (val) {
                                  if (val != null) {
                                    setDialogState(() => selectedReason = val);
                                  }
                                },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Quantity Stepper
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              text: selectedToolKeys.length > 1 ? 'Quantity Needed (Per Tool)' : 'Quantity Needed',
                              fontsize: 12,
                              fontWeight: bold,
                              color: priText,
                            ),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: selectedToolKeys.length > 1
                                  ? '$requestedQty pcs each • Total: ${requestedQty * selectedToolKeys.length} tools'
                                  : 'Number of inserts / tools required',
                              fontsize: 10.5,
                              color: secText,
                            ),
                          ],
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: (isSubmitting || requestedQty <= 1)
                                    ? null
                                    : () => setDialogState(() => requestedQty--),
                                icon: const Icon(Icons.remove, size: 16),
                                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                padding: EdgeInsets.zero,
                              ),
                              Container(
                                constraints: const BoxConstraints(minWidth: 32),
                                alignment: Alignment.center,
                                child: TextWidget(
                                  text: '$requestedQty',
                                  fontsize: 13,
                                  fontWeight: bold,
                                  color: priText,
                                ),
                              ),
                              IconButton(
                                onPressed: isSubmitting
                                    ? null
                                    : () => setDialogState(() => requestedQty++),
                                icon: const Icon(Icons.add, size: 16),
                                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                padding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Operator Notes / Remarks
                    TextWidget(text: 'Operator Notes / Remarks (Optional)', fontsize: 12, fontWeight: bold, color: priText),
                    const SizedBox(height: 6),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      style: TextStyle(fontSize: 12, color: priText),
                      decoration: InputDecoration(
                        hintText: 'e.g. Broke on roughing pass at 80% feed...',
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
                          onPressed: (isSubmitting || selectedToolKeys.isEmpty)
                              ? null
                              : () async {
                                  setDialogState(() => isSubmitting = true);
                                  Navigator.of(dialogCtx).pop();

                                  // If timer running on active setup, stop/pause it
                                  if (activeItem.setups.any((s) => s.isRunning && s.setupNumber == setupNumber)) {
                                    await _stopSetup(activeItem, setupNumber);
                                  }

                                  await _submitMultipleToolReplacementRequests(
                                    activeItem: activeItem,
                                    setupNumber: setupNumber,
                                    selectedTools: selectedToolList,
                                    reason: selectedReason,
                                    quantityPerTool: requestedQty,
                                    notes: notesCtrl.text.trim(),
                                    shift: selectedShift,
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: selectedShift == 'night' ? const Color(0xFF0F172A) : warn,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            elevation: 1,
                          ),
                          icon: isSubmitting
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : Icon(selectedShift == 'night' ? Icons.bolt_rounded : Icons.send_rounded, size: 16, color: Colors.white),
                          label: TextWidget(
                            text: isSubmitting
                                ? 'Sending Request...'
                                : selectedShift == 'night'
                                    ? 'Auto-Issue Tool (Night Shift)'
                                    : selectedToolKeys.length > 1
                                        ? 'Send Request (${selectedToolKeys.length} Tools) to Programmer'
                                        : 'Send Request to Programmer',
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

  Future<void> _submitMultipleToolReplacementRequests({
    required OrderItemModel activeItem,
    required int setupNumber,
    required List<Map<String, String>> selectedTools,
    required String reason,
    required int quantityPerTool,
    String? notes,
    String shift = 'day',
  }) async {
    if (_activeOrder == null || selectedTools.isEmpty) return;

    final now = DateTime.now();
    final isNightShift = shift == 'night';
    final List<ToolBreakageRequest> newRequests = [];

    for (int i = 0; i < selectedTools.length; i++) {
      final tool = selectedTools[i];
      newRequests.add(ToolBreakageRequest(
        id: 'TR-${now.millisecondsSinceEpoch}-$i',
        toolCode: tool['code'] ?? '',
        toolName: tool['name'] ?? '',
        setupNumber: setupNumber,
        operatorName: ApiService.username ?? activeItem.assignedOperator ?? 'Operator',
        machineName: activeItem.assignedMachine ?? 'CNC Mill - 01',
        reason: reason,
        quantity: quantityPerTool,
        requestedAt: now,
        status: isNightShift ? 'issued' : 'pending',
        shift: shift,
        issuedBy: isNightShift ? 'Night Shift Auto-Dispense' : null,
        issuedAt: isNightShift ? now : null,
        notes: notes != null && notes.isNotEmpty ? notes : null,
      ));
    }

    final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
    final itemIdx = mutableItems.indexWhere((i) => identical(i, activeItem) || i.name == activeItem.name);
    if (itemIdx == -1) return;

    final targetItem = mutableItems[itemIdx];
    final updatedRequests = List<ToolBreakageRequest>.from(targetItem.toolRequests)..addAll(newRequests);
    final updatedItem = targetItem.copyWith(toolRequests: updatedRequests);
    mutableItems[itemIdx] = updatedItem;
    final updatedOrder = _activeOrder!.copyWith(items: mutableItems);

    setState(() {
      _activeOrder = updatedOrder;
      _activeItem = updatedItem;
    });

    try {
      await OrderService.updateOrder(updatedOrder);
      if (mounted) {
        final toolNames = selectedTools.map((t) => '[${t['code']}] ${t['name']}').join(', ');
        if (isNightShift) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.bolt_rounded, color: Colors.amber, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextWidget(
                      text: '⚡ [Night Shift Auto-Approved] Replacement tool ($toolNames) issued automatically from Tool Room stock! Production can resume immediately.',
                      color: Colors.white,
                      fontsize: 12,
                      fontWeight: bold,
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF0F172A),
              duration: const Duration(seconds: 5),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextWidget(
                      text: 'Replacement requested for ${selectedTools.length} tool(s): $toolNames. Notification sent to Programmer & Tool Room.',
                      color: Colors.white,
                      fontsize: 12,
                    ),
                  ),
                ],
              ),
              backgroundColor: warn,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Failed to submit tool request: $e', color: Colors.white),
            backgroundColor: error,
          ),
        );
      }
    }
  }

  Future<void> _submitToolReplacementRequest({
    required OrderItemModel activeItem,
    required int setupNumber,
    required String toolCode,
    required String toolName,
    required String reason,
    required int quantity,
    String? notes,
  }) async {
    return _submitMultipleToolReplacementRequests(
      activeItem: activeItem,
      setupNumber: setupNumber,
      selectedTools: [{'code': toolCode, 'name': toolName}],
      reason: reason,
      quantityPerTool: quantity,
      notes: notes,
    );
  }

  Future<void> _acknowledgeToolMounted(OrderItemModel activeItem, ToolBreakageRequest request) async {
    if (_activeOrder == null) return;

    final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
    final itemIdx = mutableItems.indexWhere((i) => identical(i, activeItem) || i.name == activeItem.name);
    if (itemIdx == -1) return;

    final targetItem = mutableItems[itemIdx];
    final updatedRequests = targetItem.toolRequests.map((tr) {
      if (tr.id == request.id) {
        return tr.copyWith(status: 'mounted');
      }
      return tr;
    }).toList();

    final updatedItem = targetItem.copyWith(toolRequests: updatedRequests);
    mutableItems[itemIdx] = updatedItem;
    final updatedOrder = _activeOrder!.copyWith(items: mutableItems);

    setState(() {
      _activeOrder = updatedOrder;
      _activeItem = updatedItem;
    });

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
                    text: 'New tool verified & mounted! You may now resume Setup ${request.setupNumber}.',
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
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Failed to update tool state: $e', color: Colors.white),
            backgroundColor: error,
          ),
        );
      }
    }
  }

  void _showFullScrapDialog(OrderItemModel activeItem, ItemSetupRequirement currentSetup, int totalQty, String reason) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Colors.white,
        child: Container(
          width: 480,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade100),
                    ),
                    child: Icon(Icons.report_problem_rounded, size: 24, color: Colors.red.shade800),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          text: '100% Batch Scrapped / Damaged',
                          fontsize: 16,
                          fontWeight: bold,
                          color: Colors.red.shade900,
                        ),
                        const SizedBox(height: 2),
                        TextWidget(
                          text: '${activeItem.name} • Setup ${currentSetup.setupNumber}',
                          fontsize: 12,
                          color: secText,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: 'All $totalQty pieces in this batch were damaged during setup.',
                      fontsize: 13,
                      fontWeight: bold,
                      color: Colors.red.shade900,
                    ),
                    const SizedBox(height: 4),
                    TextWidget(
                      text: 'Logged Reason: $reason',
                      fontsize: 12,
                      color: Colors.red.shade800,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextWidget(
                text: 'Closing this job will save the scrap record and automatically archive this lot into Production History.',
                fontsize: 12,
                color: secText,
              ),
              const SizedBox(height: 22),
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
                    child: const TextWidget(text: 'Dismiss', fontsize: 13, fontWeight: semiBold, color: Colors.grey),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(dialogCtx);
                      _closeItemAsScrapped(activeItem, reason);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      minimumSize: const Size(0, 44),
                      elevation: 1,
                    ),
                    icon: const Icon(Icons.archive_outlined, size: 18, color: Colors.white),
                    label: const TextWidget(text: 'Close Job as Scrapped', fontsize: 13, fontWeight: bold, color: Colors.white),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _closeItemAsScrapped(OrderItemModel activeItem, String reason) async {
    if (_activeOrder == null) return;
    final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
    final itemIdx = mutableItems.indexWhere((i) => identical(i, activeItem) || i.name == activeItem.name);
    if (itemIdx == -1) return;

    final targetItem = mutableItems[itemIdx];
    final updatedItem = targetItem.copyWith(
      productionStatus: 'scrapped',
      producedQty: 0,
    );
    mutableItems[itemIdx] = updatedItem;

    // Automatically re-add a pending replacement item into Planning Backlog for the scrapped quantity
    final baseName = _getBaseItemName(targetItem.name);
    final masterSetups = _itemRequirementMap[baseName.toLowerCase()]?.setups ?? targetItem.setups;
    final freshSetups = masterSetups.map((s) => s.copyWith(
      status: 'pending',
      startTime: null,
      endTime: null,
      durationSeconds: 0,
      completedQty: 0,
      rejectedQty: 0,
      rejectionReason: null,
      isScrapped: false,
      remarks: 'pieces:0',
    )).toList();

    final replacementPendingItem = targetItem.copyWith(
      name: baseName,
      quantity: targetItem.quantity,
      producedQty: 0,
      rejectedQty: 0,
      assignedMachine: '',
      assignedOperator: '',
      productionStatus: 'pending',
      programFileName: '',
      issuedMaterialName: '',
      issuedMaterialQty: 0.0,
      issuedToolKitName: '',
      issuedToolQty: 0,
      setups: freshSetups,
    );
    mutableItems.add(replacementPendingItem);

    final updatedOrder = _activeOrder!.copyWith(
      items: mutableItems,
      status: 'in_production',
    );

    setState(() {
      _activeOrder = updatedOrder;
      _activeItem = updatedItem;
    });

    try {
      await OrderService.updateOrder(updatedOrder);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(
              text: 'Scrapped ${targetItem.quantity} Pcs ($reason). Replacement re-added to Planning Backlog & archived in History.',
              color: Colors.white,
            ),
            backgroundColor: Colors.red.shade800,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: TextWidget(text: 'Error closing job: $e', color: Colors.white), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showSetupsListDialog(OrderItemModel activeItem, List<ItemSetupRequirement> itemSetups) {
    final totalQty = activeItem.quantity;

    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        backgroundColor: Colors.white,
        child: Container(
          width: 580,
          padding: const EdgeInsets.all(22),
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
                          color: pri.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.list_alt_rounded, size: 20, color: pri),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            text: 'Select Setup / Operation Stage',
                            fontsize: bodyLarge,
                            fontWeight: bold,
                            color: priText,
                          ),
                          TextWidget(
                            text: 'Item: ${activeItem.name} • Planned Batch: ${activeItem.quantity} units',
                            fontsize: 11,
                            color: secText,
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(dialogCtx).pop(),
                    icon: Icon(Icons.close_rounded, size: 20, color: secText),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Setup Items List
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: itemSetups.map((s) {
                      final sIdx = itemSetups.indexOf(s);
                      final sAvailableQty = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
                      final donePcs = _getCompletedPiecesForSetup(s, sAvailableQty);
                      final scrapPcs = _getRejectedPiecesForSetup(s, sAvailableQty);
                      final isSelected = (_selectedSetupNumber ?? 1) == s.setupNumber;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? pri.withOpacity(0.06)
                              : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? pri : borderColor,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: ListTile(
                          onTap: () async {
                            if (_activeItem != null) {
                              for (final setup in itemSetups) {
                                if (setup.isRunning) {
                                  await _stopSetup(_activeItem!, setup.setupNumber);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: TextWidget(
                                          text: 'Paused timer for Setup ${setup.setupNumber} before switching stage.',
                                          color: Colors.white,
                                        ),
                                        backgroundColor: warn,
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                }
                              }
                            }
                            Navigator.of(dialogCtx).pop();
                            if (_selectedSetupNumber != s.setupNumber) {
                              setState(() {
                                _selectedSetupNumber = s.setupNumber;
                              });
                            }
                          },
                          leading: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: pri,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: TextWidget(
                              text: 'Setup ${s.setupNumber}',
                              fontsize: 11,
                              fontWeight: bold,
                              color: Colors.white,
                            ),
                          ),
                          title: TextWidget(
                            text: s.setupName.isNotEmpty ? s.setupName : 'Setup ${s.setupNumber}',
                            fontsize: bodySmall,
                            fontWeight: bold,
                            color: priText,
                          ),
                          subtitle: TextWidget(
                            text: 'Completed Qty: $donePcs / $sAvailableQty Pcs${scrapPcs > 0 ? " • $scrapPcs Scrap" : ""}',
                            fontsize: 11,
                            color: secText,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (s.isRunning)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: warn.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: warn.withOpacity(0.3)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.timer_outlined, size: 13, color: warn),
                                      const SizedBox(width: 4),
                                      TextWidget(text: s.formattedDuration, fontsize: 10.5, fontWeight: bold, color: warn),
                                    ],
                                  ),
                                )
                              else if (s.isCompleted)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: success.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: success.withOpacity(0.35)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check_circle_rounded, size: 13, color: success),
                                      const SizedBox(width: 4),
                                      TextWidget(text: 'Done', fontsize: 10.5, fontWeight: bold, color: success),
                                    ],
                                  ),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: TextWidget(text: 'Pending', fontsize: 10.5, color: secText),
                                ),
                              const SizedBox(width: 10),
                              Icon(
                                isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                                color: isSelected ? pri : Colors.grey,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAssignToOperatorDialog(OrderItemModel activeItem, List<ItemSetupRequirement> itemSetups) {
    if (_activeOrder == null) return;
    if (itemSetups.any((s) => s.isRunning)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextWidget(
            text: 'Please stop the active timer before transferring work.',
            color: Colors.white,
          ),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }
    final order = _activeOrder!;

    final String outgoingOperator = (() {
      if (ApiService.username != null &&
          ApiService.username!.trim().isNotEmpty &&
          ApiService.username != 'TechnoHands' &&
          ApiService.username != 'admin') {
        return ApiService.username!.trim();
      }
      if (activeItem.assignedOperator != null &&
          activeItem.assignedOperator!.trim().isNotEmpty &&
          activeItem.assignedOperator != 'N/A' &&
          activeItem.assignedOperator != 'TechnoHands') {
        return activeItem.assignedOperator!.trim();
      }
      if (order.assignedOperator != null &&
          order.assignedOperator!.trim().isNotEmpty &&
          order.assignedOperator != 'N/A' &&
          order.assignedOperator != 'TechnoHands') {
        return order.assignedOperator!.trim();
      }
      return ApiService.username ?? 'Unassigned';
    })();

    final availableOperators = <String>[];
    for (final op in _operators) {
      if (!op.isActive) continue;
      final name = op.name.trim();
      final lower = name.toLowerCase();
      if (name.isNotEmpty &&
          lower != outgoingOperator.toLowerCase() &&
          lower != 'technohands' &&
          lower != 'techno hands' &&
          lower != 'admin' &&
          !availableOperators.contains(name)) {
        availableOperators.add(name);
      }
    }

    if (availableOperators.isEmpty) {
      availableOperators.add('Next Shift Operator');
    }

    String selectedTargetOperator = availableOperators.first;
    final remarksController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 12,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
            actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A2F59).withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.swap_horiz_rounded, color: Color(0xFF0A2F59), size: 24),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: TextWidget(
                    text: 'Transfer Work Assignment',
                    fontsize: 17,
                    fontWeight: bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          )
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.inventory_2_outlined, size: 16, color: Color(0xFF475569)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextWidget(
                                  text: 'Lot / Item: ${activeItem.name}',
                                  fontsize: 13.5,
                                  fontWeight: bold,
                                  color: const Color(0xFF1E293B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE0F2FE),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: TextWidget(
                                  text: 'Order: ${order.orderId}',
                                  fontsize: 11,
                                  fontWeight: semiBold,
                                  color: const Color(0xFF0369A1),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Row(
                                  children: [
                                    const Icon(Icons.person_outline_rounded, size: 14, color: Color(0xFF64748B)),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: TextWidget(
                                        text: 'Current: $outgoingOperator',
                                        fontsize: 11.5,
                                        fontWeight: semiBold,
                                        color: const Color(0xFF0A2F59),
                                        oflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const TextWidget(
                      text: 'Select Target Operator',
                      fontsize: 12.5,
                      fontWeight: bold,
                      color: Color(0xFF334155),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: selectedTargetOperator,
                      isExpanded: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.person_pin_rounded, color: Color(0xFF0A2F59), size: 20),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFF0A2F59), width: 1.5),
                        ),
                      ),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                      items: availableOperators.map((opName) {
                        return DropdownMenuItem<String>(
                          value: opName,
                          child: Text(
                            opName,
                            style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedTargetOperator = val);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    const TextWidget(
                      text: 'Transfer Remarks (Optional)',
                      fontsize: 12.5,
                      fontWeight: bold,
                      color: Color(0xFF334155),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: remarksController,
                      maxLines: 2,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                      decoration: InputDecoration(
                        hintText: 'Enter reason or notes for incoming operator...',
                        hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        contentPadding: const EdgeInsets.all(12),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFF0A2F59), width: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const TextWidget(
                  text: 'Cancel',
                  fontsize: 13,
                  fontWeight: semiBold,
                  color: Color(0xFF64748B),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A2F59),
                  foregroundColor: Colors.white,
                  elevation: 2,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18, color: Colors.white),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _executeOperatorTransfer(
                    activeItem: activeItem,
                    outgoingOperator: outgoingOperator,
                    newOperator: selectedTargetOperator,
                    remarks: remarksController.text.trim(),
                  );
                },
                label: const TextWidget(
                  text: 'Confirm Transfer',
                  fontsize: 13,
                  fontWeight: bold,
                  color: Colors.white,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _executeOperatorTransfer({
    required OrderItemModel activeItem,
    required String outgoingOperator,
    required String newOperator,
    required String remarks,
  }) async {
    if (_activeOrder == null) return;
    setState(() => _submitting = true);

    try {
      final order = _activeOrder!;
      debugPrint('[Operator-to-Operator Transfer] Transferring ${activeItem.name} from $outgoingOperator to $newOperator');

      final originalProg = order.originalProgrammer.isNotEmpty
          ? order.originalProgrammer
          : ((order.assignedOperator != null && order.assignedOperator!.isNotEmpty) ? order.assignedOperator! : outgoingOperator);

      final updatedSetups = activeItem.setups.map((s) {
        if (s.isCompleted) {
          return s;
        }
        return s.copyWith(
          operatorName: newOperator,
        );
      }).toList();

      final updatedItem = activeItem.copyWith(
        assignedOperator: newOperator,
        isHandoverPending: false,
        handoverStatus: 'none',
        setups: updatedSetups,
      );

      final itemIdx = order.items.indexWhere((i) => i.name == activeItem.name);
      final updatedItems = List<OrderItemModel>.from(order.items);
      if (itemIdx != -1) {
        updatedItems[itemIdx] = updatedItem;
      }

      final updatedOrder = order.copyWith(
        assignedOperator: newOperator,
        originalProgrammer: originalProg,
        items: updatedItems,
      );

      final payload = updatedOrder.toMap();
      payload['isOperatorTransfer'] = true;
      payload['outgoingOperator'] = outgoingOperator;
      payload['newOperator'] = newOperator;
      payload['remarks'] = remarks;

      debugPrint('[WORK TRANSFER LOG] Transferring work for Order: ${order.orderId}, Item: ${activeItem.name} from Outgoing Operator: $outgoingOperator to New Operator: $newOperator');

      await ApiService.put('/orders/${order.orderId}', payload);

      debugPrint('[WORK TRANSFER LOG SUCCESS] Work transfer saved for Order: ${order.orderId}');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: TextWidget(
              text: 'Work successfully transferred to $newOperator!',
              fontsize: 13,
              fontWeight: bold,
              color: Colors.white,
            ),
          ),
        );

        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        } else {
          setState(() {
            _initialized = false;
            _activeOrder = null;
            _activeItem = null;
            _loading = true;
          });
          await _loadData();
        }
      }
    } catch (e) {
      debugPrint('[Operator Transfer Error] $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: TextWidget(
              text: 'Failed to transfer work: $e',
              fontsize: 13,
              color: Colors.white,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _showOperatorShiftSubmitDialog(OrderItemModel activeItem, List<ItemSetupRequirement> itemSetups) {
    if (_activeOrder == null) return;
    if (itemSetups.any((s) => s.isRunning)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextWidget(
            text: 'Please stop the active setup timer before starting End Shift / Handover.',
            color: Colors.white,
          ),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }
    final order = _activeOrder!;
    final totalQty = activeItem.quantity > 0 ? activeItem.quantity : 1;
    debugPrint('[End Shift / Handover Clicked] Item: ${activeItem.name}, OrderId: ${order.orderId}');

    // 1. Fully Completed Setups
    final completedSetups = itemSetups.where((s) {
      final sIdx = itemSetups.indexOf(s);
      final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
      final done = _getCompletedPiecesForSetup(s, sAvail);
      final scrap = _getRejectedPiecesForSetup(s, sAvail);
      return s.isCompleted || (done + scrap) >= sAvail;
    }).toList();

    // 2. In-Progress / WIP Setups (partially done in this shift)
    final inProgressSetups = itemSetups.where((s) {
      final sIdx = itemSetups.indexOf(s);
      final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
      final isDone = s.isCompleted || (_getCompletedPiecesForSetup(s, sAvail) + _getRejectedPiecesForSetup(s, sAvail)) >= sAvail;
      final done = _getCompletedPiecesForSetup(s, sAvail);
      return !isDone && done > 0;
    }).toList();

    // 3. Pending / Untouched Setups
    final pendingSetups = itemSetups.where((s) {
      final sIdx = itemSetups.indexOf(s);
      final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
      final isDone = s.isCompleted || (_getCompletedPiecesForSetup(s, sAvail) + _getRejectedPiecesForSetup(s, sAvail)) >= sAvail;
      final done = _getCompletedPiecesForSetup(s, sAvail);
      return !isDone && done == 0;
    }).toList();

    // Outgoing operator is locked to authenticated session / assigned operator
    final String outgoingOperator = (() {
      if (ApiService.username != null &&
          ApiService.username!.trim().isNotEmpty &&
          ApiService.username != 'TechnoHands' &&
          ApiService.username != 'admin') {
        return ApiService.username!.trim();
      }
      if (activeItem.assignedOperator != null &&
          activeItem.assignedOperator!.trim().isNotEmpty &&
          activeItem.assignedOperator != 'N/A' &&
          activeItem.assignedOperator != 'TechnoHands') {
        return activeItem.assignedOperator!.trim();
      }
      if (order.assignedOperator != null &&
          order.assignedOperator!.trim().isNotEmpty &&
          order.assignedOperator != 'N/A' &&
          order.assignedOperator != 'TechnoHands') {
        return order.assignedOperator!.trim();
      }
      for (final s in completedSetups.reversed) {
        if (s.operatorName != null &&
            s.operatorName!.trim().isNotEmpty &&
            s.operatorName != 'TechnoHands') {
          return s.operatorName!.trim();
        }
      }
      return ApiService.username ?? 'Unassigned';
    })();

    // Collect available operator options for handover transfer (excluding company superadmin accounts)
    final availableOperatorNames = <String>['Next Shift Operator'];
    for (final op in _operators) {
      if (!op.isActive) continue;
      final name = op.name.trim();
      final lower = name.toLowerCase();
      if (name.isNotEmpty &&
          lower != 'technohands' &&
          lower != 'techno hands' &&
          lower != 'm/s techno hands' &&
          lower != 'admin' &&
          !availableOperatorNames.contains(name)) {
        availableOperatorNames.add(name);
      }
    }

    String selectedIncomingOperator = 'Next Shift Operator';

    // Initial selected setups in this shift
    final Set<int> selectedCompletedSetupNumbers = completedSetups.isNotEmpty
        ? completedSetups.map((s) => s.setupNumber).toSet()
        : <int>{};
    final Set<int> selectedWipSetupNumbers = inProgressSetups.isNotEmpty
        ? inProgressSetups.map((s) => s.setupNumber).toSet()
        : <int>{};

    int calculateTotalOperations() {
      int total = 0;
      for (final s in completedSetups) {
        if (selectedCompletedSetupNumbers.contains(s.setupNumber)) {
          final sIdx = itemSetups.indexOf(s);
          final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
          total += _getCompletedPiecesForSetup(s, sAvail);
        }
      }
      for (final s in inProgressSetups) {
        if (selectedWipSetupNumbers.contains(s.setupNumber)) {
          final sIdx = itemSetups.indexOf(s);
          final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
          total += _getCompletedPiecesForSetup(s, sAvail);
        }
      }
      return total > 0 ? total : totalQty;
    }

    final notesCtrl = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {

          final List<String> selectedBreakdown = [];
          for (final s in completedSetups) {
            if (selectedCompletedSetupNumbers.contains(s.setupNumber)) {
              final sIdx = itemSetups.indexOf(s);
              final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
              final done = _getCompletedPiecesForSetup(s, sAvail);
              selectedBreakdown.add('Setup ${s.setupNumber}: $done pcs');
            }
          }
          for (final s in inProgressSetups) {
            if (selectedWipSetupNumbers.contains(s.setupNumber)) {
              final sIdx = itemSetups.indexOf(s);
              final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
              final done = _getCompletedPiecesForSetup(s, sAvail);
              selectedBreakdown.add('Setup ${s.setupNumber}: $done pc WIP');
            }
          }
          final breakdownStr = selectedBreakdown.isNotEmpty ? selectedBreakdown.join(' • ') : '0 pcs';

          final nextQueuedSetup = inProgressSetups.isNotEmpty
              ? inProgressSetups.first
              : (pendingSetups.isNotEmpty ? pendingSetups.first : null);

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            backgroundColor: Colors.white,
            child: Container(
              width: 560,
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

                    // Top Summary Card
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
                              TextWidget(text: outgoingOperator, fontsize: 11.5, fontWeight: bold, color: priText),
                            ],
                          ),
                          Container(width: 1, height: 26, color: borderColor),
                          Column(
                            children: [
                              TextWidget(text: 'Overall Progress', fontsize: 10, color: success),
                              const SizedBox(height: 2),
                              TextWidget(
                                text: inProgressSetups.isNotEmpty
                                    ? '${completedSetups.length}/${itemSetups.length} Done (+${inProgressSetups.length} WIP)'
                                    : '${completedSetups.length}/${itemSetups.length} Done',
                                fontsize: 11.5,
                                fontWeight: bold,
                                color: success,
                              ),
                            ],
                          ),
                          Container(width: 1, height: 26, color: borderColor),
                          Column(
                            children: [
                              TextWidget(text: 'Next in Queue', fontsize: 10, color: warn),
                              const SizedBox(height: 2),
                              TextWidget(
                                text: nextQueuedSetup != null
                                    ? 'Setup ${nextQueuedSetup.setupNumber}${inProgressSetups.isNotEmpty ? " (WIP)" : ""}'
                                    : 'All Done',
                                fontsize: 11.5,
                                fontWeight: bold,
                                color: warn,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Section 1: Fully Completed Setups in THIS Shift
                    if (completedSetups.isNotEmpty) ...[
                      Row(
                        children: [
                          Icon(Icons.check_circle_outline_rounded, size: 15, color: success),
                          const SizedBox(width: 6),
                          TextWidget(
                            text: '1. Fully Completed Setup(s) in THIS Shift:',
                            fontsize: 11,
                            fontWeight: bold,
                            color: priText,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: completedSetups.map((s) {
                          final done = _getCompletedPiecesForSetup(s, totalQty);

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: success.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: success,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 14,
                                  color: success,
                                ),
                                const SizedBox(width: 6),
                                TextWidget(
                                  text: 'Setup ${s.setupNumber}: ${s.setupName.isEmpty ? 'Op #${s.setupNumber}' : s.setupName} ($done/$totalQty Pcs)',
                                  fontsize: 10.5,
                                  fontWeight: bold,
                                  color: success,
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(color: success, borderRadius: BorderRadius.circular(4)),
                                  child: const TextWidget(text: 'Done', fontsize: 8.5, color: Colors.white, fontWeight: bold),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Section 2: In-Progress (WIP) Setups Worked On in THIS Shift
                    if (inProgressSetups.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.timelapse_rounded, size: 15, color: Color(0xFF2563EB)),
                                const SizedBox(width: 6),
                                const TextWidget(
                                  text: '2. In-Progress (WIP) Setup(s) Worked on THIS Shift:',
                                  fontsize: 11,
                                  fontWeight: bold,
                                  color: Color(0xFF1E40AF),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: inProgressSetups.map((s) {
                                final done = _getCompletedPiecesForSetup(s, totalQty);

                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDBEAFE),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFF2563EB),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.timelapse_rounded,
                                        size: 14,
                                        color: Color(0xFF2563EB),
                                      ),
                                      const SizedBox(width: 6),
                                      TextWidget(
                                        text: 'Setup ${s.setupNumber}: ${s.setupName.isEmpty ? 'Op #${s.setupNumber}' : s.setupName} • $done/$totalQty Done (${totalQty - done} Remaining)',
                                        fontsize: 10.5,
                                        fontWeight: bold,
                                        color: const Color(0xFF1E40AF),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                        decoration: BoxDecoration(color: const Color(0xFF2563EB), borderRadius: BorderRadius.circular(4)),
                                        child: const TextWidget(text: 'WIP', fontsize: 8.5, color: Colors.white, fontWeight: bold),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Section 3: Handover to Next Shift (Pending Setups Preview)
                    if (pendingSetups.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: warn.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: warn.withOpacity(0.25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.arrow_forward_rounded, size: 14, color: warn),
                                const SizedBox(width: 6),
                                TextWidget(
                                  text: '3. Handover Queue to Next Operator (Pending Setups):',
                                  fontsize: 10.5,
                                  fontWeight: bold,
                                  color: warn,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: pendingSetups.map((s) {
                                final isImmediateNext = s.setupNumber == pendingSetups.first.setupNumber && inProgressSetups.isEmpty;
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: isImmediateNext ? warn.withOpacity(0.18) : Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: isImmediateNext ? warn : borderColor),
                                  ),
                                  child: TextWidget(
                                    text: isImmediateNext
                                        ? 'Next: Setup ${s.setupNumber} (${s.setupName.isEmpty ? 'Op #${s.setupNumber}' : s.setupName})'
                                        : 'Setup ${s.setupNumber} (${s.setupName.isEmpty ? 'Op #${s.setupNumber}' : s.setupName})',
                                    fontsize: 9.5,
                                    fontWeight: isImmediateNext ? bold : medium,
                                    color: isImmediateNext ? warn : secText,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Shift Handover Notes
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
                        hintText: inProgressSetups.isNotEmpty
                            ? 'e.g. Setup ${completedSetups.map((s) => s.setupNumber).join(", ")} finished. Setup ${inProgressSetups.first.setupNumber} partially processed (${_getCompletedPiecesForSetup(inProgressSetups.first, totalQty)}/$totalQty pcs). Handing over to $selectedIncomingOperator.'
                            : (nextQueuedSetup != null
                                ? 'e.g. Finished current setup. Machine clean, workpiece clamped, ready for Setup ${nextQueuedSetup.setupNumber}.'
                                : 'e.g. Workpiece stored on pallet, ready for next step.'),
                        hintStyle: TextStyle(fontSize: 10.5, color: hintColor),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri)),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Bottom Action Buttons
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
                                  final processedParts = calculateTotalOperations();
                                  if (processedParts <= 0) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: const TextWidget(text: 'Please select at least one setup operation worked on in this shift.', color: Colors.white), backgroundColor: error),
                                    );
                                    return;
                                  }

                                  setDialogState(() => isSubmitting = true);
                                  final notes = notesCtrl.text.trim();

                                  try {
                                    final mutableItems = List<OrderItemModel>.from(order.items);
                                    final itemIdx = mutableItems.indexWhere((i) => i.name == activeItem.name);
                                    if (itemIdx != -1) {
                                      final currentSetups = List<ItemSetupRequirement>.from(mutableItems[itemIdx].setups);
                                      final targetIncOpLabel = (selectedIncomingOperator == 'Next Shift Operator' || selectedIncomingOperator.isEmpty)
                                          ? 'Next Shift'
                                          : selectedIncomingOperator;
                                      for (int i = 0; i < currentSetups.length; i++) {
                                        final sNum = currentSetups[i].setupNumber;
                                        final sAvail = _getAvailableInputPiecesForSetup(currentSetups, i, totalQty);
                                        // 1. Completed Setups
                                        if (selectedCompletedSetupNumbers.contains(sNum)) {
                                          final d = _getCompletedPiecesForSetup(currentSetups[i], sAvail);
                                          currentSetups[i] = currentSetups[i].copyWith(
                                            remarks: '$d pcs completed by $outgoingOperator (Handed over to $targetIncOpLabel)',
                                            operatorName: outgoingOperator,
                                          );
                                        }
                                        // 2. In-Progress WIP Setups
                                        else if (selectedWipSetupNumbers.contains(sNum)) {
                                          final d = _getCompletedPiecesForSetup(currentSetups[i], sAvail);
                                          currentSetups[i] = currentSetups[i].copyWith(
                                            status: 'in_progress',
                                            completedQty: d,
                                            remarks: '$d/$sAvail pcs done by $outgoingOperator (WIP • ${sAvail - d} pending for $targetIncOpLabel)',
                                            operatorName: outgoingOperator, // Operator who performed the WIP operations
                                          );
                                        }
                                        // 3. Next pending setup
                                        else if (nextQueuedSetup != null && sNum == nextQueuedSetup.setupNumber) {
                                          currentSetups[i] = currentSetups[i].copyWith(
                                            operatorName: targetIncOpLabel == 'Next Shift' ? outgoingOperator : targetIncOpLabel,
                                            remarks: notes.isNotEmpty ? notes : currentSetups[i].remarks,
                                          );
                                        }
                                      }
                                      mutableItems[itemIdx] = mutableItems[itemIdx].copyWith(
                                        setups: currentSetups,
                                        assignedOperator: (selectedIncomingOperator.isNotEmpty && selectedIncomingOperator != 'Next Shift Operator') ? selectedIncomingOperator : outgoingOperator,
                                        productionStatus: 'shop_floor',
                                        isHandoverPending: true,
                                        handoverStatus: 'pending',
                                      );
                                    }

                                    final completedSummary = selectedCompletedSetupNumbers.isNotEmpty
                                        ? selectedCompletedSetupNumbers.map((n) {
                                            final sIdx = itemSetups.indexWhere((x) => x.setupNumber == n);
                                            final s = sIdx != -1 ? itemSetups[sIdx] : itemSetups.first;
                                            final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
                                            final d = _getCompletedPiecesForSetup(s, sAvail);
                                            return 'Setup $n ($d/$sAvail done)';
                                          }).join(', ')
                                        : 'None';

                                    final wipSummary = selectedWipSetupNumbers.isNotEmpty
                                        ? selectedWipSetupNumbers.map((n) {
                                            final sIdx = itemSetups.indexWhere((x) => x.setupNumber == n);
                                            final s = sIdx != -1 ? itemSetups[sIdx] : itemSetups.first;
                                            final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, totalQty);
                                            final d = _getCompletedPiecesForSetup(s, sAvail);
                                            return 'Setup $n ($d/$sAvail WIP, ${sAvail - d} remaining)';
                                          }).join(', ')
                                        : '';

                                    final handoverSummary = 'Shift Handover: $outgoingOperator -> $selectedIncomingOperator | Completed: $completedSummary${wipSummary.isNotEmpty ? " | In-Progress: $wipSummary" : ""} | Total Ops: $processedParts pcs${notes.isNotEmpty ? " | Notes: $notes" : ""}'.trim();
                                    debugPrint('[Confirm Shift Handover Clicked] Submitting Handover: $handoverSummary, Item: ${activeItem.name}, isHandoverPending: true');

                                    final updatedOrder = order.copyWith(
                                      status: (order.status == 'pending' || order.status == 'Order Received') ? 'in_production' : order.status,
                                      assignedOperator: selectedIncomingOperator.isNotEmpty ? selectedIncomingOperator : order.assignedOperator,
                                      items: mutableItems,
                                      remarks: handoverSummary,
                                    );

                                    await OrderService.updateOrder(updatedOrder);

                                    if (mounted) {
                                      Navigator.of(dialogCtx).pop();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: TextWidget(
                                            text: 'Shift Handover submitted! ($breakdownStr • $processedParts operations recorded). Handed over to $selectedIncomingOperator.',
                                            color: Colors.white,
                                          ),
                                          backgroundColor: success,
                                          duration: const Duration(seconds: 4),
                                        ),
                                      );

                                      if (Navigator.of(context).canPop()) {
                                        Navigator.of(context).pop(true);
                                      } else {
                                        setState(() {
                                          _initialized = false;
                                          _activeOrder = null;
                                          _activeItem = null;
                                          _loading = true;
                                        });
                                        _loadData();
                                      }
                                    }
                                  } catch (e) {
                                    setDialogState(() => isSubmitting = false);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: TextWidget(text: 'Error submitting shift: $e', color: Colors.white), backgroundColor: Colors.red),
                                      );
                                    }
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: warn,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.schedule_send_rounded, size: 16, color: Colors.white),
                          label: TextWidget(
                            text: isSubmitting ? 'Submitting...' : 'Confirm Shift Handover',
                            fontsize: 12,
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

  Widget _buildToolRequestsBanner(OrderItemModel activeItem, ItemSetupRequirement activeSetup) {
    final relevantRequests = activeItem.toolRequests.where(
      (tr) => (tr.setupNumber == activeSetup.setupNumber || activeItem.toolRequests.length == 1) &&
              (tr.status == 'pending' || tr.status == 'issued'),
    ).toList();

    if (relevantRequests.isEmpty) return const SizedBox.shrink();

    // If only 1 request: show the original compact single-tool card
    if (relevantRequests.length == 1) {
      final tr = relevantRequests.first;
      final isIssued = tr.status == 'issued';
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isIssued ? success.withOpacity(0.08) : warn.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isIssued ? success.withOpacity(0.4) : warn.withOpacity(0.4),
            width: 1.2,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: isIssued ? success.withOpacity(0.15) : warn.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isIssued ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                size: 20,
                color: isIssued ? success : warn,
              ),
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
                          color: isIssued ? success : warn,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: TextWidget(
                          text: isIssued ? 'TOOL ISSUED' : 'REPLACEMENT REQUESTED',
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
                    text: isIssued
                        ? 'Issued by: ${tr.issuedBy ?? 'Tool Room / Programmer'} • Ready to mount in CNC machine!'
                        : 'Reason: ${tr.reason} • Waiting for Programmer / Tool Room to issue replacement.',
                    fontsize: 11,
                    color: secText,
                  ),
                  if (tr.notes != null && tr.notes!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    TextWidget(
                      text: 'Note: "${tr.notes}"',
                      fontsize: 10.5,
                      color: Colors.blueGrey.shade700,
                      fontStyle: FontStyle.italic,
                    ),
                  ],
                ],
              ),
            ),
            if (isIssued) ...[
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => _acknowledgeToolMounted(activeItem, tr),
                style: ElevatedButton.styleFrom(
                  backgroundColor: success,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  minimumSize: const Size(0, 36),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  elevation: 1,
                ),
                icon: const Icon(Icons.build_circle_rounded, size: 16, color: Colors.white),
                label: const TextWidget(
                  text: 'Tool Mounted & Ready',
                  fontsize: 11,
                  fontWeight: bold,
                  color: Colors.white,
                ),
              ),
            ],
          ],
        ),
      );
    }

    // MULTIPLE requests: show a single consolidated card
    final pendingCount = relevantRequests.where((r) => r.status == 'pending').length;
    final issuedCount = relevantRequests.where((r) => r.status == 'issued').length;
    final allPending = issuedCount == 0;
    final allIssued = pendingCount == 0;

    // Header color logic
    final Color headerBg = allIssued
        ? success.withOpacity(0.08)
        : warn.withOpacity(0.08);
    final Color headerBorder = allIssued
        ? success.withOpacity(0.4)
        : warn.withOpacity(0.35);
    final Color headerIconColor = allIssued ? success : warn;
    final IconData headerIcon = allIssued
        ? Icons.check_circle_rounded
        : Icons.warning_amber_rounded;
    final String headerBadgeText = allIssued
        ? 'ALL TOOLS ISSUED (${relevantRequests.length})'
        : allPending
            ? 'TOOL REPLACEMENT IN-PROGRESS (${relevantRequests.length} TOOLS)'
            : '$issuedCount ISSUED • $pendingCount PENDING (${relevantRequests.length} TOTAL)';
    final Color badgeBg = allIssued ? success : warn;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: headerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: headerBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Collapsible Header ──
          InkWell(
            onTap: () => setState(() => _isToolRequestsBannerExpanded = !_isToolRequestsBannerExpanded),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: headerIconColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(headerIcon, size: 18, color: headerIconColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: TextWidget(
                            text: headerBadgeText,
                            fontsize: 9.5,
                            fontWeight: bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 3),
                        TextWidget(
                          text: allIssued
                              ? 'All replacement tools are issued. Mount each tool to resume setup.'
                              : 'Waiting for Programmer / Tool Room to issue ${pendingCount > 1 ? "$pendingCount" : "a"} replacement tool${pendingCount > 1 ? 's' : ''}.',
                          fontsize: 10.5,
                          color: secText,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Mount All button if any are issued
                  if (issuedCount > 0)
                    ElevatedButton.icon(
                      onPressed: () async {
                        for (final tr in relevantRequests.where((r) => r.status == 'issued')) {
                          await _acknowledgeToolMounted(activeItem, tr);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: success,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: const Size(0, 32),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                        elevation: 1,
                      ),
                      icon: const Icon(Icons.build_circle_rounded, size: 14, color: Colors.white),
                      label: TextWidget(
                        text: issuedCount == relevantRequests.length
                            ? 'Mount All Tools'
                            : 'Mount All Ready ($issuedCount)',
                        fontsize: 10.5,
                        fontWeight: bold,
                        color: Colors.white,
                      ),
                    ),
                  const SizedBox(width: 6),
                  Icon(
                    _isToolRequestsBannerExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: headerIconColor,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),

          // ── Compact Tool Rows List (collapsible) ──
          if (_isToolRequestsBannerExpanded) ...[
            Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.65),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: headerBorder.withOpacity(0.7), width: 0.8),
              ),
              child: Column(
                children: relevantRequests.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final tr = entry.value;
                  final isIssued = tr.status == 'issued';
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      border: idx < relevantRequests.length - 1
                          ? Border(bottom: BorderSide(color: headerBorder.withOpacity(0.5), width: 0.7))
                          : null,
                    ),
                    child: Row(
                      children: [
                        // Status dot
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: isIssued ? success : warn,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Tool code badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: isIssued ? success.withOpacity(0.12) : warn.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: TextWidget(
                            text: tr.toolCode,
                            fontsize: 10.5,
                            fontWeight: bold,
                            color: isIssued ? success : warn,
                          ),
                        ),
                        const SizedBox(width: 7),
                        // Tool name
                        Expanded(
                          child: TextWidget(
                            text: tr.toolName,
                            fontsize: 11.5,
                            fontWeight: bold,
                            color: const Color(0xFF0F172A),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // Qty
                        TextWidget(
                          text: 'x${tr.quantity}',
                          fontsize: 11,
                          color: secText,
                          fontWeight: FontWeight.w600,
                        ),
                        const SizedBox(width: 8),
                        // Status badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: isIssued ? success : warn,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: TextWidget(
                            text: isIssued ? 'ISSUED' : 'PENDING',
                            fontsize: 8.5,
                            fontWeight: bold,
                            color: Colors.white,
                          ),
                        ),
                        // Per-tool mount button if issued
                        if (isIssued) ...[
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _acknowledgeToolMounted(activeItem, tr),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: success,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: const TextWidget(
                                text: 'Mount ✓',
                                fontsize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRawMaterialReRequestBanner(OrderItemModel activeItem, ItemSetupRequirement activeSetup) {
    final scrapQty = activeSetup.rejectedQty > 0 ? activeSetup.rejectedQty : activeItem.rejectedQty;
    if (scrapQty <= 0) return const SizedBox.shrink();

    final status = activeSetup.reRequestStatus;

    if (status == 'none' || status.isEmpty) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.amber.shade300, width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.warning_amber_rounded, size: 20, color: Colors.amber.shade900),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    text: 'Scrap / Wasted Quantity Recorded ($scrapQty pcs)',
                    fontsize: 12.5,
                    fontWeight: bold,
                    color: Colors.amber.shade900,
                  ),
                  const SizedBox(height: 2),
                  TextWidget(
                    text: 'You may request replacement raw material to reproduce the wasted quantity.',
                    fontsize: 11,
                    color: Colors.amber.shade900,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber.shade900,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => _showReRequestMaterialDialog(activeItem, activeSetup),
              icon: const Icon(Icons.inventory_2_outlined, size: 15, color: Colors.white),
              label: const TextWidget(
                text: 'Request Raw Material for Waste',
                fontsize: 11.5,
                fontWeight: bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    if (status == 'pending') {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.orange.shade300, width: 1.2),
        ),
        child: Row(
          children: [
            Icon(Icons.hourglass_top_rounded, size: 20, color: Colors.orange.shade900),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    text: 'Raw Material Re-Request Pending Approval',
                    fontsize: 12.5,
                    fontWeight: bold,
                    color: Colors.orange.shade900,
                  ),
                  const SizedBox(height: 2),
                  TextWidget(
                    text: 'Replacement requested for ${activeSetup.reRequestedQty > 0 ? activeSetup.reRequestedQty : scrapQty} pcs. Reason: ${activeSetup.reRequestReason ?? "Production scrap"}',
                    fontsize: 11,
                    color: Colors.orange.shade900,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (_canApproveRawMaterial) ...[
              ElevatedButton.icon(
                onPressed: _submitting
                    ? null
                    : () => _approveRawMaterialReRequest(
                          activeItem: activeItem,
                          setup: activeSetup,
                        ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const TextWidget(
                  text: 'Approve & Issue',
                  fontsize: 11,
                  fontWeight: bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: _submitting
                    ? null
                    : () => _rejectRawMaterialReRequest(
                          activeItem: activeItem,
                          setup: activeSetup,
                        ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade300),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: TextWidget(
                  text: 'Reject',
                  fontsize: 11,
                  fontWeight: bold,
                  color: Colors.red.shade700,
                ),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.amber.shade400),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.admin_panel_settings_outlined, size: 14, color: Colors.amber.shade900),
                    const SizedBox(width: 4),
                    TextWidget(
                      text: 'Awaiting Admin / Manager Approval',
                      fontsize: 11,
                      fontWeight: bold,
                      color: Colors.amber.shade900,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (status == 'approved' || status == 'issued') {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: success.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: success.withOpacity(0.4), width: 1.2),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle_rounded, size: 20, color: success),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    text: 'Replacement Raw Material Issued — Ready for Replacement Production',
                    fontsize: 12.5,
                    fontWeight: bold,
                    color: success,
                  ),
                  const SizedBox(height: 2),
                  TextWidget(
                    text: 'Replacement raw material issued for ${activeSetup.reRequestedQty > 0 ? activeSetup.reRequestedQty : scrapQty} pcs. You may now continue production.',
                    fontsize: 11,
                    color: priText,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildExtraSpareMaterialBanner(OrderItemModel activeItem, ItemSetupRequirement activeSetup) {
    final lotExtraSetup = activeItem.setups.firstWhere(
      (s) => s.extraRequestStatus != 'none' && s.extraRequestStatus.isNotEmpty,
      orElse: () => activeSetup,
    );
    final status = lotExtraSetup.extraRequestStatus;

    if (status == 'none' || status.isEmpty) {
      return const SizedBox.shrink();
    }

    if (status == 'pending') {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.purple.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.purple.shade300, width: 1.2),
        ),
        child: Row(
          children: [
            Icon(Icons.hourglass_top_rounded, size: 20, color: Colors.purple.shade900),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    text: 'Extra / Spare Material Request Pending Approval',
                    fontsize: 12.5,
                    fontWeight: bold,
                    color: Colors.purple.shade900,
                  ),
                  const SizedBox(height: 2),
                  TextWidget(
                    text: 'Extra material requested for ${activeSetup.extraRequestedQty} pcs. Reason: ${activeSetup.extraRequestReason ?? "Extra spare piece request"}',
                    fontsize: 11,
                    color: Colors.purple.shade900,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (_canApproveRawMaterial) ...[
              ElevatedButton.icon(
                onPressed: _submitting
                    ? null
                    : () => _approveExtraSpareMaterialRequest(
                          activeItem: activeItem,
                          setup: activeSetup,
                        ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const TextWidget(
                  text: 'Approve & Issue Extra RM',
                  fontsize: 11,
                  fontWeight: bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: _submitting
                    ? null
                    : () => _rejectExtraSpareMaterialRequest(
                          activeItem: activeItem,
                          setup: activeSetup,
                        ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade300),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: TextWidget(
                  text: 'Reject',
                  fontsize: 11,
                  fontWeight: bold,
                  color: Colors.red.shade700,
                ),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.purple.shade100,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.purple.shade300),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.admin_panel_settings_outlined, size: 14, color: Colors.purple.shade900),
                    const SizedBox(width: 4),
                    TextWidget(
                      text: 'Awaiting Admin / Store Approval',
                      fontsize: 11,
                      fontWeight: bold,
                      color: Colors.purple.shade900,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _submitting
                    ? null
                    : () => _cancelExtraSpareMaterialRequest(
                          activeItem: activeItem,
                          setup: activeSetup,
                        ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade300),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                icon: const Icon(Icons.cancel_outlined, size: 14),
                label: TextWidget(
                  text: 'Cancel Request',
                  fontsize: 11,
                  fontWeight: bold,
                  color: Colors.red.shade700,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (status == 'approved' || status == 'issued') {
      final currentActualSpare = activeSetup.actualSpareProducedQty;
      final targetExtra = lotExtraSetup.extraRequestedQty > 0 ? lotExtraSetup.extraRequestedQty : activeSetup.extraRequestedQty;
      final bool isTargetReached = targetExtra > 0 && currentActualSpare >= targetExtra;

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isTargetReached ? Colors.grey.shade100 : const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isTargetReached ? Colors.grey.shade400 : const Color(0xFF10B981), width: 1.2),
        ),
        child: Row(
          children: [
            Icon(
              isTargetReached ? Icons.check_circle_rounded : Icons.verified_rounded,
              size: 22,
              color: isTargetReached ? Colors.grey.shade700 : const Color(0xFF10B981),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    text: isTargetReached
                        ? 'Extra / Spare Production Completed — Target Reached'
                        : 'Extra / Spare Raw Material Issued — Ready for Production',
                    fontsize: 12.5,
                    fontWeight: bold,
                    color: isTargetReached ? Colors.grey.shade800 : const Color(0xFF047857),
                  ),
                  const SizedBox(height: 2),
                  TextWidget(
                    text: 'Authorized Extra Target: $targetExtra Pcs | Actual Manufactured Extra Spare: $currentActualSpare / $targetExtra Pcs',
                    fontsize: 11,
                    fontWeight: bold,
                    color: isTargetReached ? Colors.grey.shade700 : const Color(0xFF065F46),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isTargetReached ? Colors.grey.shade600 : const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: (_submitting || isTargetReached)
                  ? null
                  : () => _updateActualSpareProducedQty(
                        activeItem: activeItem,
                        setup: activeSetup,
                        newSpareQty: currentActualSpare + 1,
                      ),
              icon: Icon(isTargetReached ? Icons.task_alt_rounded : Icons.add_rounded, size: 16, color: Colors.white),
              label: TextWidget(
                text: isTargetReached
                    ? 'Target Reached ($currentActualSpare/$targetExtra)'
                    : '+1 Spare Produced (${currentActualSpare + 1}/$targetExtra)',
                fontsize: 11.5,
                fontWeight: bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  // ── REUSABLE ALLOCATED TOOLS CARD FOR SHOP FLOOR EXECUTION ──
  Widget _buildShopFloorAllocatedToolsCard(OrderItemModel activeItem) {
    final list = activeItem.getIssuedTools();
    if (list.isEmpty) {
      return const SizedBox.shrink();
    }

    final bool isMobileTablet = !kIsWeb || Responsive.isMobile(context) || Responsive.isTab(context);

    // Resolve section and program for each tool
    final base = _getBaseItemName(activeItem.name).trim().toLowerCase();
    final orderBase = _getBaseItemName(_activeOrder?.productName ?? '').trim().toLowerCase();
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

    // Group tools with the SAME NC Program name together
    resolvedTools.sort((a, b) {
      final progA = (a['resolvedProgram'] ?? '').toString().trim().toLowerCase();
      final progB = (b['resolvedProgram'] ?? '').toString().trim().toLowerCase();

      if (progA.isEmpty && progB.isNotEmpty) return 1;
      if (progA.isNotEmpty && progB.isEmpty) return -1;
      final cmp = progA.compareTo(progB);
      if (cmp != 0) return cmp;

      final nameA = (a['name'] ?? '').toString().trim();
      final nameB = (b['name'] ?? '').toString().trim();
      return nameA.compareTo(nameB);
    });

    final uniquePrograms = resolvedTools
        .map((t) => (t['resolvedProgram'] ?? '').toString().trim())
        .where((p) => p.isNotEmpty)
        .toSet();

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
                width: isMobileTablet ? 30 : 26,
                height: isMobileTablet ? 30 : 26,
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
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
                          columnWidths: const {
                            0: FixedColumnWidth(38),   // #
                            1: FlexColumnWidth(2.2),   // Tool Name
                            2: FlexColumnWidth(1.2),   // Tool Size
                            3: FlexColumnWidth(1.2),   // Tool No.
                            4: FlexColumnWidth(1.6),   // NC Program
                            5: FixedColumnWidth(44),   // Qty
                          },
                          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                          children: [
                            TableRow(
                              decoration: BoxDecoration(
                                border: Border(bottom: BorderSide(color: borderColor, width: 1.0)),
                              ),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                                  child: TextWidget(text: '#', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                  child: TextWidget(text: 'TOOL NAME', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                  child: TextWidget(text: 'TOOL SIZE', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                  child: TextWidget(text: 'TOOL NO.', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                  child: TextWidget(text: 'NC PROGRAM', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                                  child: TextWidget(text: 'QTY', fontsize: isMobileTablet ? 12.0 : 10.5, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Data Table Body Rows (Scrollable if > 4 items)
                      _ScrollableSetupsBox(
                        maxHeight: 280,
                        showScrollbar: resolvedTools.length > 4,
                        child: SizedBox(
                          width: tableW,
                          child: Table(
                            columnWidths: const {
                              0: FixedColumnWidth(38),   // #
                              1: FlexColumnWidth(2.2),   // Tool Name
                              2: FlexColumnWidth(1.2),   // Tool Size
                              3: FlexColumnWidth(1.2),   // Tool No.
                              4: FlexColumnWidth(1.6),   // NC Program
                              5: FixedColumnWidth(44),   // Qty
                            },
                            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                            children: resolvedTools.asMap().entries.map((entry) {
                              final idx = entry.key + 1;
                              final t = entry.value;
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
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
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
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TextWidget(
                                          text: name.isNotEmpty ? name : 'Cutting Tool #$idx',
                                          fontsize: isMobileTablet ? 13.5 : 11.5,
                                          fontWeight: bold,
                                          color: priText,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (t['isReplacement'] == true) ...[
                                          const SizedBox(height: 3),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                            decoration: BoxDecoration(
                                              color: (t['status'] == 'mounted' ? success : warn).withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(4),
                                              border: Border.all(color: (t['status'] == 'mounted' ? success : warn).withOpacity(0.35)),
                                            ),
                                            child: TextWidget(
                                              text: t['status'] == 'mounted' ? 'Replacement • Mounted' : 'Replacement • Pickup Ready',
                                              fontsize: isMobileTablet ? 10.5 : 9.5,
                                              fontWeight: bold,
                                              color: t['status'] == 'mounted' ? success : warn,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),

                                  // Tool Size
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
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
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                    child: TextWidget(
                                      text: section.isNotEmpty ? section : '-',
                                      fontsize: isMobileTablet ? 12.5 : 11.0,
                                      fontWeight: bold,
                                      color: priText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),

                                  // NC Program (Grouped together with same program names, matching theme color)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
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
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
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
        ],
      ),
    );
  }

  Widget _buildShopFloorSetupsCard(OrderItemModel activeItem) {
    final itemSetups = activeItem.setups.isNotEmpty
        ? activeItem.setups
        : (_itemRequirementMap[_getBaseItemName(activeItem.name).toLowerCase()]?.setups ?? <ItemSetupRequirement>[]);

    if (itemSetups.isEmpty) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(Icons.tune_rounded, size: 20, color: secText),
            const SizedBox(width: 10),
            TextWidget(
              text: 'No product setups / operations configured for this item.',
              fontsize: bodySmall,
              color: secText,
            ),
          ],
        ),
      );
    }

    final hasRunningSetup = itemSetups.any((s) => s.isRunning);
    final completedCount = itemSetups.where((s) => s.isCompleted).length;
    final activeOrCompletedSetups = itemSetups.where((s) {
      final sIdx = itemSetups.indexOf(s);
      final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, activeItem.quantity);
      final donePcs = _getCompletedPiecesForSetup(s, sAvail);
      final scrapPcs = _getRejectedPiecesForSetup(s, sAvail);
      return s.isCompleted || s.isRunning || s.isWip || s.isScrapped || (donePcs + scrapPcs) > 0 || (s.completedQty > 0);
    }).toList();

    // Auto-select initial active/pending setup if not set or invalid
    if (_selectedSetupNumber == null || !itemSetups.any((s) => s.setupNumber == _selectedSetupNumber)) {
      final activeOrPending = itemSetups.firstWhere(
        (s) => s.isRunning,
        orElse: () => itemSetups.firstWhere((s) => s.isPending, orElse: () => itemSetups.first),
      );
      _selectedSetupNumber = activeOrPending.setupNumber;
    }

    final activeSetup = itemSetups.firstWhere(
      (s) => s.setupNumber == _selectedSetupNumber,
      orElse: () => itemSetups.first,
    );
    final activeSetupIdx = itemSetups.indexWhere((s) => s.setupNumber == activeSetup.setupNumber);
    final baseTotalQty = _getAvailableInputPiecesForSetup(itemSetups, activeSetupIdx != -1 ? activeSetupIdx : 0, activeItem.quantity);
    final reRequestedQty = (activeSetup.reRequestStatus == 'issued' || activeSetup.reRequestStatus == 'approved')
        ? (activeSetup.reRequestedQty > 0 ? activeSetup.reRequestedQty : activeSetup.rejectedQty)
        : 0;
    final extraQty = (activeSetup.extraRequestStatus == 'issued' || activeSetup.extraRequestStatus == 'approved')
        ? (activeSetup.extraRequestedQty > 0 ? activeSetup.extraRequestedQty : 0)
        : 0;
    final totalQty = baseTotalQty + reRequestedQty + extraQty;
    final donePcs = _getCompletedPiecesForSetup(activeSetup, totalQty);
    final scrapPcs = _getRejectedPiecesForSetup(activeSetup, totalQty);
    final totalProcessed = donePcs + scrapPcs;
    final canProcessMore = totalProcessed < totalQty;

    Color rowBg;
    Color borderC;
    if (activeSetup.isRunning) {
      rowBg = warn.withOpacity(0.06);
      borderC = warn.withOpacity(0.4);
    } else if (activeSetup.isScrapped) {
      rowBg = Colors.red.shade50.withOpacity(0.5);
      borderC = Colors.red.shade300;
    } else if (activeSetup.isCompleted) {
      rowBg = success.withOpacity(0.05);
      borderC = success.withOpacity(0.3);
    } else {
      rowBg = priBg;
      borderC = borderColor;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header Row: Title on Left, Large Select Setup Stage Button on Right (OUTSIDE Container)
        LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 600;
            final headerTitle = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: pri.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.tune_rounded, size: 20, color: pri),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(
                        text: 'Product Setups / Operations',
                        fontsize: 15,
                        fontWeight: bold,
                        color: priText,
                      ),
                      TextWidget(
                        text: 'Select setup stage and record cycle execution & piece counts.',
                        fontsize: 11.5,
                        color: secText,
                      ),
                    ],
                  ),
                ),
              ],
            );

            final lotExtraSetup = activeItem.setups.firstWhere(
              (s) => s.extraRequestStatus != 'none' && s.extraRequestStatus.isNotEmpty,
              orElse: () => activeSetup,
            );
            final extraStatus = lotExtraSetup.extraRequestStatus;

            final extraSpareButton = ElevatedButton.icon(
              onPressed: () {
                if (extraStatus == 'pending') {
                  _showPendingExtraSpareDetailsDialog(activeItem, lotExtraSetup);
                } else {
                  _showExtraSpareMaterialDialog(activeItem, activeSetup);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: extraStatus == 'pending'
                    ? Colors.amber.shade800
                    : (extraStatus == 'approved' || extraStatus == 'issued')
                        ? const Color(0xFF10B981)
                        : Colors.purple.shade800,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                elevation: 1,
              ),
              icon: Icon(
                extraStatus == 'pending'
                    ? Icons.hourglass_top_rounded
                    : (extraStatus == 'approved' || extraStatus == 'issued')
                        ? Icons.verified_rounded
                        : Icons.post_add_rounded,
                size: 16,
                color: Colors.white,
              ),
              label: TextWidget(
                text: extraStatus == 'pending'
                    ? 'Extra Material Pending'
                    : (extraStatus == 'approved' || extraStatus == 'issued')
                        ? 'Extra Material Active'
                        : 'Request Extra / Spare Raw Material',
                fontsize: 12.5,
                fontWeight: bold,
                color: Colors.white,
              ),
            );

            final selectButton = ElevatedButton.icon(
              onPressed: () => _showSetupsListDialog(activeItem, itemSetups),
              style: ElevatedButton.styleFrom(
                backgroundColor: pri,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                elevation: 1,
              ),
              icon: const Icon(Icons.swap_horiz_rounded, size: 18, color: Colors.white),
              label: const TextWidget(
                text: 'Select Setup Stage',
                fontsize: 12.5,
                fontWeight: bold,
                color: Colors.white,
              ),
            );

            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  headerTitle,
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      extraSpareButton,
                      selectButton,
                    ],
                  ),
                ],
              );
            }

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: headerTitle),
                const SizedBox(width: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    extraSpareButton,
                    const SizedBox(width: 8),
                    selectButton,
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),

        // Status Badges Row (OUTSIDE Container)
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: pri.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextWidget(
                text: '${itemSetups.length} Setups Configured',
                fontsize: 11,
                fontWeight: bold,
                color: pri,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: completedCount == itemSetups.length
                    ? success.withOpacity(0.12)
                    : pri.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextWidget(
                text: '$completedCount/${itemSetups.length} Completed',
                fontsize: 11,
                fontWeight: bold,
                color: completedCount == itemSetups.length ? success : pri,
              ),
            ),
            if (completedCount == itemSetups.length && itemSetups.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: success.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: success.withOpacity(0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_rounded, size: 14, color: success),
                    const SizedBox(width: 4),
                    TextWidget(
                      text: 'All Setups Done • Ready for QC',
                      fontsize: 11,
                      fontWeight: bold,
                      color: success,
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // Active Extra/Spare Material Status Banner (Pending or Approved)
        _buildExtraSpareMaterialBanner(activeItem, activeSetup),

        // Single Selected Setup Execution Card Container (Simple & Operator-Friendly)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: activeSetup.isRunning ? warn.withOpacity(0.5) : const Color(0xFFE2E8F0),
              width: activeSetup.isRunning ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: activeSetup.isRunning ? warn.withOpacity(0.08) : Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header: Setup Tag + Operation Title + Live Status Badge
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: pri,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: TextWidget(
                      text: 'SETUP ${activeSetup.setupNumber}',
                      fontsize: 11,
                      fontWeight: bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          text: activeSetup.setupName.isNotEmpty ? activeSetup.setupName : 'Setup ${activeSetup.setupNumber}',
                          fontsize: 14.5,
                          fontWeight: bold,
                          color: const Color(0xFF0F172A),
                        ),
                        if (activeSetup.operatorName != null && activeSetup.operatorName!.isNotEmpty)
                          TextWidget(
                            text: 'Operator: ${activeSetup.operatorName}',
                            fontsize: 11,
                            color: secText,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Status / Live Timer Pill
                  if (activeSetup.isRunning)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: warn.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: warn.withOpacity(0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.timer_rounded, size: 15, color: warn),
                          const SizedBox(width: 5),
                          TextWidget(
                            text: 'Live: ${activeSetup.formattedDuration}',
                            fontsize: 12,
                            fontWeight: bold,
                            color: warn,
                          ),
                        ],
                      ),
                    )
                  else if (activeSetup.isScrapped)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.red.shade300),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cancel_rounded, size: 15, color: Colors.red.shade800),
                          const SizedBox(width: 5),
                          TextWidget(
                            text: 'Scrapped',
                            fontsize: 12,
                            fontWeight: bold,
                            color: Colors.red.shade900,
                          ),
                        ],
                      ),
                    )
                  else if (activeSetup.isCompleted)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: success.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: success.withOpacity(0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded, size: 15, color: success),
                          const SizedBox(width: 5),
                          TextWidget(
                            text: 'Completed',
                            fontsize: 12,
                            fontWeight: bold,
                            color: success,
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: pri.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: pri.withOpacity(0.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.pause_circle_outline_rounded, size: 15, color: pri),
                          const SizedBox(width: 5),
                          TextWidget(
                            text: 'Ready to Start',
                            fontsize: 12,
                            fontWeight: bold,
                            color: pri,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Active Tool Replacement Banner (if any tool breakage requested or replacement issued)
              _buildToolRequestsBanner(activeItem, activeSetup),
              _buildRawMaterialReRequestBanner(activeItem, activeSetup),

              // 2. 4 Clean Metric Cards for Operator
              LayoutBuilder(
                builder: (context, metricConstraints) {
                  final isNarrow = metricConstraints.maxWidth < 650;

                  final plannedCard = Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 13, color: Colors.blueGrey.shade600),
                            const SizedBox(width: 4),
                            Expanded(
                              child: TextWidget(
                                text: 'PLANNED',
                                fontsize: 10,
                                fontWeight: bold,
                                color: Colors.blueGrey.shade600,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        TextWidget(
                          text: '$baseTotalQty Pcs',
                          fontsize: 15,
                          fontWeight: bold,
                          color: const Color(0xFF0F172A),
                        ),
                      ],
                    ),
                  );

                  final goodCard = Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: BoxDecoration(
                      color: success.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: success.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.check_circle_outline_rounded, size: 13, color: success),
                            const SizedBox(width: 4),
                            Expanded(
                              child: TextWidget(
                                text: 'GOOD / PASSED',
                                fontsize: 10,
                                fontWeight: bold,
                                color: success,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        TextWidget(
                          text: '$donePcs Pcs',
                          fontsize: 15,
                          fontWeight: bold,
                          color: success,
                        ),
                      ],
                    ),
                  );

                  final scrapCard = Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: BoxDecoration(
                      color: scrapPcs > 0 ? Colors.red.shade50 : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: scrapPcs > 0 ? Colors.red.shade200 : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 13,
                              color: scrapPcs > 0 ? Colors.red.shade700 : Colors.grey.shade500,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: TextWidget(
                                text: 'SCRAP / DEFECT',
                                fontsize: 10,
                                fontWeight: bold,
                                color: scrapPcs > 0 ? Colors.red.shade700 : Colors.grey.shade600,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        TextWidget(
                          text: '$scrapPcs Pcs',
                          fontsize: 15,
                          fontWeight: bold,
                          color: scrapPcs > 0 ? Colors.red.shade800 : Colors.grey.shade700,
                        ),
                      ],
                    ),
                  );

                  final remainingCard = Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: BoxDecoration(
                      color: (totalQty - totalProcessed) > 0
                          ? pri.withOpacity(0.06)
                          : success.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (totalQty - totalProcessed) > 0
                            ? pri.withOpacity(0.25)
                            : success.withOpacity(0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              (totalQty - totalProcessed) > 0 ? Icons.timelapse_rounded : Icons.task_alt_rounded,
                              size: 13,
                              color: (totalQty - totalProcessed) > 0 ? pri : success,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: TextWidget(
                                text: (totalQty - totalProcessed) > 0 ? 'REMAINING' : 'BALANCE',
                                fontsize: 10,
                                fontWeight: bold,
                                color: (totalQty - totalProcessed) > 0 ? pri : success,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        TextWidget(
                          text: '${(totalQty - totalProcessed).clamp(0, totalQty)} Pcs',
                          fontsize: 15,
                          fontWeight: bold,
                          color: (totalQty - totalProcessed) > 0 ? pri : success,
                        ),
                      ],
                    ),
                  );

                  if (isNarrow) {
                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: plannedCard),
                            const SizedBox(width: 8),
                            Expanded(child: goodCard),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: scrapCard),
                            const SizedBox(width: 8),
                            Expanded(child: remainingCard),
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: plannedCard),
                      const SizedBox(width: 10),
                      Expanded(child: goodCard),
                      const SizedBox(width: 10),
                      Expanded(child: scrapCard),
                      const SizedBox(width: 10),
                      Expanded(child: remainingCard),
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),

              // Operator Action Buttons Bar
              LayoutBuilder(
                builder: (context, btnConstraints) {
                  final isNarrow = btnConstraints.maxWidth < 650;

                  Widget timerBtn;
                  if (activeSetup.isRunning) {
                    timerBtn = ElevatedButton.icon(
                      onPressed: () => _stopSetup(activeItem, activeSetup.setupNumber),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        minimumSize: const Size(0, 42),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 1,
                      ),
                      icon: const Icon(Icons.stop_circle_rounded, size: 17, color: Colors.white),
                      label: const TextWidget(
                        text: 'Stop Timer',
                        fontsize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    );
                  } else if (activeSetup.isCompleted) {
                    timerBtn = OutlinedButton.icon(
                      onPressed: () => _startSetup(activeItem, activeSetup.setupNumber),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: success,
                        backgroundColor: success.withOpacity(0.06),
                        side: BorderSide(color: success.withOpacity(0.35)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        minimumSize: const Size(0, 42),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 16,
                        color: success,
                      ),
                      label: TextWidget(
                        text: 'Resume Timer',
                        fontsize: 12,
                        fontWeight: semiBold,
                        color: success,
                      ),
                    );
                  } else {
                    final isPausedOrStopped = (activeSetup.durationSeconds ?? 0) > 0 ||
                        totalProcessed > 0 ||
                        activeSetup.startTime != null ||
                        activeSetup.endTime != null ||
                        activeSetup.status == 'in_progress';

                    timerBtn = ElevatedButton.icon(
                      onPressed: () => _startSetup(activeItem, activeSetup.setupNumber),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: success,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        minimumSize: const Size(0, 42),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 1,
                      ),
                      icon: const Icon(Icons.play_circle_fill_rounded, size: 17, color: Colors.white),
                      label: TextWidget(
                        text: isPausedOrStopped ? 'Resume Setup' : 'Start Setup',
                        fontsize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    );
                  }

                  final isSetupStarted = activeSetup.startTime != null ||
                      activeSetup.isRunning ||
                      activeSetup.status == 'in_progress' ||
                      (activeSetup.durationSeconds ?? 0) > 0 ||
                      totalProcessed > 0 ||
                      activeSetup.isCompleted;

                  final isSetupCompleted = ((activeSetup.isCompleted || activeSetup.isScrapped) && reRequestedQty == 0) || !canProcessMore;

                  final canRequestTool = isSetupStarted && !isSetupCompleted;
                  final toolRequestBtn = OutlinedButton.icon(
                    onPressed: canRequestTool ? () => _showToolReplacementRequestDialog(activeItem, activeSetup.setupNumber) : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: canRequestTool ? warn : Colors.grey.shade400,
                      side: BorderSide(color: canRequestTool ? warn.withOpacity(0.5) : Colors.grey.shade300),
                      backgroundColor: canRequestTool ? warn.withOpacity(0.06) : Colors.grey.shade100.withOpacity(0.5),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: Icon(Icons.handyman_rounded, size: 15, color: canRequestTool ? warn : Colors.grey.shade400),
                    label: TextWidget(
                      text: 'Request Tool',
                      fontsize: 12,
                      fontWeight: bold,
                      color: canRequestTool ? warn : Colors.grey.shade400,
                    ),
                  );

                  final canReworkGood = isSetupStarted && donePcs > 0 && !isSetupCompleted;
                  final undoGoodBtn = OutlinedButton.icon(
                    onPressed: canReworkGood
                        ? () => _updateSetupPieceCount(activeItem, activeSetup.setupNumber, donePcs - 1, totalQty)
                        : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: canReworkGood ? Colors.blueGrey.shade700 : Colors.grey.shade400,
                      side: BorderSide(color: canReworkGood ? Colors.blueGrey.shade300 : Colors.grey.shade300),
                      backgroundColor: canReworkGood ? Colors.transparent : Colors.grey.shade100.withOpacity(0.5),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: Icon(
                      Icons.remove_circle_outline_rounded,
                      size: 15,
                      color: canReworkGood ? Colors.blueGrey.shade700 : Colors.grey.shade400,
                    ),
                    label: TextWidget(
                      text: 'Rework',
                      fontsize: 12,
                      fontWeight: bold,
                      color: canReworkGood ? Colors.blueGrey.shade700 : Colors.grey.shade400,
                    ),
                  );

                  final canReworkScrap = isSetupStarted && scrapPcs > 0 && !isSetupCompleted;
                  final undoScrapBtn = OutlinedButton.icon(
                    onPressed: canReworkScrap
                        ? () => _undoScrapPiece(activeItem, activeSetup.setupNumber, totalQty)
                        : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: canReworkScrap ? Colors.red.shade700 : Colors.grey.shade400,
                      side: BorderSide(color: canReworkScrap ? Colors.red.shade200 : Colors.grey.shade300),
                      backgroundColor: canReworkScrap ? Colors.transparent : Colors.grey.shade100.withOpacity(0.5),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: Icon(
                      Icons.undo_rounded,
                      size: 15,
                      color: canReworkScrap ? Colors.red.shade700 : Colors.grey.shade400,
                    ),
                    label: TextWidget(
                      text: 'Rework Scrap',
                      fontsize: 12,
                      fontWeight: bold,
                      color: canReworkScrap ? Colors.red.shade700 : Colors.grey.shade400,
                    ),
                  );

                  final canLogScrap = isSetupStarted && canProcessMore;
                  final logScrapBtn = OutlinedButton.icon(
                    onPressed: canLogScrap
                        ? () => _showScrapEntryDialog(activeItem, activeSetup, totalQty)
                        : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: canLogScrap ? Colors.red.shade800 : Colors.grey,
                      side: BorderSide(color: canLogScrap ? Colors.red.shade300 : borderColor),
                      backgroundColor: canLogScrap ? Colors.red.shade50.withOpacity(0.6) : Colors.transparent,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: Icon(
                      Icons.warning_amber_rounded,
                      size: 15,
                      color: canLogScrap ? Colors.red.shade800 : Colors.grey,
                    ),
                    label: TextWidget(
                      text: 'Log Scrap',
                      fontsize: 12,
                      fontWeight: bold,
                      color: canLogScrap ? Colors.red.shade800 : Colors.grey,
                    ),
                  );

                  final canAddPiece = isSetupStarted && canProcessMore;
                  final addPieceBtn = ElevatedButton.icon(
                    onPressed: canAddPiece
                        ? () => _updateSetupPieceCount(activeItem, activeSetup.setupNumber, donePcs + 1, totalQty)
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: canAddPiece ? pri : Colors.grey.shade400,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: canAddPiece ? 2 : 0,
                    ),
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 17, color: Colors.white),
                    label: TextWidget(
                      text: canProcessMore ? '+1 Good Piece' : 'All Processed',
                      fontsize: 12,
                      fontWeight: bold,
                      color: Colors.white,
                    ),
                  );

                  if (isNarrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: timerBtn),
                            const SizedBox(width: 8),
                            Expanded(child: toolRequestBtn),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: logScrapBtn),
                            const SizedBox(width: 8),
                            Expanded(child: addPieceBtn),
                          ],
                        ),
                        if (donePcs > 0 || scrapPcs > 0) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (donePcs > 0) ...[
                                Expanded(child: undoGoodBtn),
                                if (scrapPcs > 0) const SizedBox(width: 8),
                              ],
                              if (scrapPcs > 0) Expanded(child: undoScrapBtn),
                            ],
                          ),
                        ],
                      ],
                    );
                  }

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          timerBtn,
                          const SizedBox(width: 10),
                          toolRequestBtn,
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (donePcs > 0) ...[
                            undoGoodBtn,
                            const SizedBox(width: 8),
                          ],
                          if (scrapPcs > 0) ...[
                            undoScrapBtn,
                            const SizedBox(width: 8),
                          ],
                          logScrapBtn,
                          const SizedBox(width: 10),
                          addPieceBtn,
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),

        // Setup Operations Summary Data Table (Show when setups have started or completed)
        if (activeOrCompletedSetups.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Table Title Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                    border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_rounded, size: 16, color: success),
                            const SizedBox(width: 8),
                            Flexible(
                              child: TextWidget(
                                text: 'Completed Setup Operations',
                                fontsize: 12,
                                fontWeight: bold,
                                color: priText,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: success.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: TextWidget(
                          text: '$completedCount / ${itemSetups.length} Completed',
                          fontsize: 10.5,
                          fontWeight: bold,
                          color: success,
                        ),
                      ),
                    ],
                  ),
                ),

                // Data Table (Desktop) / Vertical List (Mobile)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 650;

                    // Mobile / Tablet: Clean vertical list (No horizontal scrolling, No overflow)
                    if (isNarrow) {
                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: activeOrCompletedSetups.length,
                        separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFE2E8F0)),
                        itemBuilder: (context, idx) {
                          final s = activeOrCompletedSetups[idx];
                          final sIdx = itemSetups.indexOf(s);
                          final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, activeItem.quantity);
                          final donePcs = _getCompletedPiecesForSetup(s, sAvail);
                          final scrapPcs = _getRejectedPiecesForSetup(s, sAvail);
                          final isFullyDone = s.isCompleted || (donePcs + scrapPcs) >= sAvail;

                          String statusLabel = 'Not Started';
                          Color statusBg = const Color(0xFFF1F5F9);
                          Color statusText = secText;

                          if (s.isScrapped) {
                            statusLabel = 'Scrapped';
                            statusBg = Colors.red.shade100;
                            statusText = Colors.red.shade900;
                          } else if (isFullyDone) {
                            statusLabel = 'Completed';
                            statusBg = success.withOpacity(0.12);
                            statusText = success;
                          } else if (s.isRunning) {
                            statusLabel = 'Running';
                            statusBg = pri.withOpacity(0.12);
                            statusText = pri;
                          } else if (donePcs > 0 || scrapPcs > 0 || s.isWip || s.completedQty > 0) {
                            statusLabel = 'In Progress';
                            statusBg = Colors.amber.shade100;
                            statusText = Colors.amber.shade900;
                          } else {
                            statusLabel = 'Not Started';
                            statusBg = const Color(0xFFF1F5F9);
                            statusText = secText;
                          }

                          String formattedDate = '-';
                          final displayDate = s.endTime ?? s.startTime;
                          if (displayDate != null) {
                            final dt = displayDate.toLocal();
                            final day = dt.day.toString().padLeft(2, '0');
                            final monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                            final monthStr = monthNames[dt.month - 1];
                            final hourVal = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
                            final amPm = dt.hour >= 12 ? 'PM' : 'AM';
                            final minuteStr = dt.minute.toString().padLeft(2, '0');
                            formattedDate = '$day $monthStr, $hourVal:$minuteStr $amPm';
                          }

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            color: s.isScrapped
                                ? Colors.red.shade50.withOpacity(0.3)
                                : (idx % 2 == 0 ? Colors.white : const Color(0xFFF8FAFC)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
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
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextWidget(
                                        text: s.setupName.isNotEmpty ? s.setupName : 'Setup ${s.setupNumber}',
                                        fontsize: 12.5,
                                        fontWeight: bold,
                                        color: priText,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: statusBg,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: TextWidget(
                                        text: statusLabel,
                                        fontsize: 10,
                                        fontWeight: bold,
                                        color: statusText,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            color: success.withOpacity(0.12),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: TextWidget(
                                            text: '$donePcs Good',
                                            fontsize: 10.5,
                                            fontWeight: bold,
                                            color: success,
                                          ),
                                        ),
                                        if (scrapPcs > 0) ...[
                                          const SizedBox(width: 5),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                            decoration: BoxDecoration(
                                              color: Colors.red.shade50,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: Colors.red.shade200),
                                            ),
                                            child: TextWidget(
                                              text: '$scrapPcs Scrap',
                                              fontsize: 10.5,
                                              fontWeight: bold,
                                              color: Colors.red.shade800,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0A2F59).withOpacity(0.08),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.timer_outlined, size: 12, color: Color(0xFF0A2F59)),
                                              const SizedBox(width: 3),
                                              TextWidget(
                                                text: s.formattedDuration,
                                                fontsize: 10.5,
                                                fontWeight: bold,
                                                color: const Color(0xFF0A2F59),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.schedule_rounded, size: 13, color: secText),
                                        const SizedBox(width: 4),
                                        TextWidget(
                                          text: formattedDate,
                                          fontsize: 11,
                                          fontWeight: semiBold,
                                          color: secText,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    }

                    // Desktop / Web: Full horizontal data table
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minWidth: constraints.maxWidth),
                        child: DataTable(
                          headingRowHeight: 38,
                          dataRowMinHeight: 42,
                          dataRowMaxHeight: 46,
                          horizontalMargin: 16,
                          columnSpacing: 28,
                          headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
                          columns: [
                            DataColumn(label: TextWidget(text: 'Setup Stage #', fontsize: 11, fontWeight: FontWeight.bold, color: priText)),
                            DataColumn(label: TextWidget(text: 'Operation Name', fontsize: 11, fontWeight: FontWeight.bold, color: priText)),
                            DataColumn(label: TextWidget(text: 'Yield (Good / Scrap)', fontsize: 11, fontWeight: FontWeight.bold, color: priText)),
                            DataColumn(label: TextWidget(text: 'Time Taken', fontsize: 11, fontWeight: FontWeight.bold, color: priText)),
                            DataColumn(label: TextWidget(text: 'Completion Time', fontsize: 11, fontWeight: FontWeight.bold, color: priText)),
                            DataColumn(label: TextWidget(text: 'Status', fontsize: 11, fontWeight: FontWeight.bold, color: priText)),
                          ],
                          rows: activeOrCompletedSetups.map((s) {
                            final sIdx = itemSetups.indexOf(s);
                            final sAvail = _getAvailableInputPiecesForSetup(itemSetups, sIdx != -1 ? sIdx : 0, activeItem.quantity);
                            final donePcs = _getCompletedPiecesForSetup(s, sAvail);
                            final scrapPcs = _getRejectedPiecesForSetup(s, sAvail);
                            final isFullyDone = s.isCompleted || (donePcs + scrapPcs) >= sAvail;

                            String statusLabel = 'Not Started';
                            Color statusBg = const Color(0xFFF1F5F9);
                            Color statusText = secText;

                            if (s.isScrapped) {
                              statusLabel = 'Scrapped';
                              statusBg = Colors.red.shade100;
                              statusText = Colors.red.shade900;
                            } else if (isFullyDone) {
                              statusLabel = 'Completed';
                              statusBg = success.withOpacity(0.12);
                              statusText = success;
                            } else if (s.isRunning) {
                              statusLabel = 'Running';
                              statusBg = pri.withOpacity(0.12);
                              statusText = pri;
                            } else if (donePcs > 0 || scrapPcs > 0 || s.isWip || s.completedQty > 0) {
                              statusLabel = 'In Progress';
                              statusBg = Colors.amber.shade100;
                              statusText = Colors.amber.shade900;
                            } else {
                              statusLabel = 'Not Started';
                              statusBg = const Color(0xFFF1F5F9);
                              statusText = secText;
                            }

                            String formattedDate = '-';
                            final displayDate = s.endTime ?? s.startTime;
                            if (displayDate != null) {
                              final dt = displayDate.toLocal();
                              final day = dt.day.toString().padLeft(2, '0');
                              final monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                              final monthStr = monthNames[dt.month - 1];
                              final hourVal = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
                              final amPm = dt.hour >= 12 ? 'PM' : 'AM';
                              final minuteStr = dt.minute.toString().padLeft(2, '0');
                              formattedDate = '$day $monthStr, $hourVal:$minuteStr $amPm';
                            }

                            return DataRow(
                              color: WidgetStateProperty.all(
                                s.isScrapped
                                    ? Colors.red.shade50.withOpacity(0.3)
                                    : (isFullyDone
                                        ? success.withOpacity(0.04)
                                        : (s.isRunning ? pri.withOpacity(0.04) : Colors.amber.shade50.withOpacity(0.2))),
                              ),
                              cells: [
                                DataCell(
                                  Container(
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
                                    ),
                                  ),
                                ),
                                DataCell(
                                  TextWidget(
                                    text: s.setupName.isNotEmpty ? s.setupName : 'Setup ${s.setupNumber}',
                                    fontsize: 11.5,
                                    fontWeight: bold,
                                    color: priText,
                                  ),
                                ),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: success.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: TextWidget(
                                          text: '$donePcs Good',
                                          fontsize: 10.5,
                                          fontWeight: bold,
                                          color: success,
                                        ),
                                      ),
                                      if (scrapPcs > 0) ...[
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.red.shade50,
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: Colors.red.shade200),
                                          ),
                                          child: TextWidget(
                                            text: '$scrapPcs Scrap',
                                            fontsize: 10.5,
                                            fontWeight: bold,
                                            color: Colors.red.shade800,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                DataCell(
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0A2F59).withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.timer_outlined, size: 12, color: Color(0xFF0A2F59)),
                                        const SizedBox(width: 4),
                                        TextWidget(
                                          text: s.formattedDuration,
                                          fontsize: 10.5,
                                          fontWeight: bold,
                                          color: const Color(0xFF0A2F59),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                DataCell(
                                  TextWidget(
                                    text: formattedDate,
                                    fontsize: 10.5,
                                    color: s.isScrapped ? Colors.red.shade800 : (isFullyDone ? success : secText),
                                    fontWeight: bold,
                                  ),
                                ),
                                DataCell(
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: statusBg,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: TextWidget(
                                      text: statusLabel,
                                      fontsize: 10.5,
                                      fontWeight: bold,
                                      color: statusText,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _loadMachineAndStart() async {
    if (_activeOrder == null || _activeItem == null) return;
    setState(() => _submitting = true);

    try {
      final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
      final idx = mutableItems.indexWhere((i) => i.name == _activeItem!.name);
      if (idx != -1) {
        final existing = mutableItems[idx];
        mutableItems[idx] = existing.copyWith(
          productionStatus: 'shop_floor', // WIP / In Progress status on shop floor
          programmingDone: true,
          cncDone: true,
          millingDone: true,
          turningDone: true,
          drillingDone: true,
          finishingDone: true,
        );
        _activeOrder = _activeOrder!.copyWith(items: mutableItems);
        await OrderService.updateOrder(_activeOrder!);
      }

      // Mark the assigned machine as 'In Use'
      final machineName = _activeItem!.assignedMachine;
      if (machineName != null && machineName.isNotEmpty) {
        final machines = await MachineService.getMachines();
        final selectedMachine = machines.firstWhere((m) => m.name == machineName, orElse: () => const mm.MachineModel(code: '', name: ''));
        if (selectedMachine.id.isNotEmpty) {
          await MachineService.updateMachineStatus(selectedMachine.id, 'In Use');
        }
      }

      setState(() {
        _activeItem = _activeOrder!.items.firstWhere((i) => i.name == _activeItem!.name);
        _submitting = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Machine loaded successfully! Run is now In Progress.')),
        );
      }
    } catch (e) {
      setState(() => _submitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  void _showSubmitCompletionConfirmationDialog(int produced) {
    if (_activeItem == null || _activeOrder == null) return;

    final itemSetups = _activeItem!.setups;
    if (itemSetups.any((s) => s.isRunning)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextWidget(
            text: 'Please stop the active setup timer before submitting completion report.',
            color: Colors.white,
          ),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }
    final completedCount = itemSetups.where((s) => s.isCompleted).length;
    if (itemSetups.isNotEmpty && completedCount < itemSetups.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: 'Cannot submit final completion report: ${itemSetups.length - completedCount} setup(s) are still pending. Please complete all setups across the batch or use "End Shift / Handover".',
            color: Colors.white,
          ),
          backgroundColor: error,
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    final baseQty = _activeItem!.quantity;
    int maxSpare = _activeItem!.spareProducedQty;
    for (var s in _activeItem!.setups) {
      if (s.actualSpareProducedQty > maxSpare) maxSpare = s.actualSpareProducedQty;
      if (s.extraRequestedQty > maxSpare && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
        maxSpare = s.extraRequestedQty;
      }
    }
    final maxAllowedQty = baseQty + maxSpare;
    final plannedQty = maxAllowedQty;

    if (produced > maxAllowedQty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: 'Total parts produced cannot exceed the target batch size of $maxAllowedQty units.',
            color: Colors.white,
          ),
          backgroundColor: error,
        ),
      );
      return;
    }

    final issuedTools = _activeItem!.getIssuedTools();
    int reusableCount = 0;
    int maintenanceCount = 0;
    int scrapCount = 0;

    for (final t in issuedTools) {
      final code = t['code'] ?? '';
      final toolKey = t['requestId'] != null ? '${code}_${t['requestId']}' : code;
      final cond = _toolConditions[toolKey] ?? _toolConditions[code] ?? 'ReUsable';
      if (cond == 'Maintenance') {
        maintenanceCount++;
      } else if (cond == 'Scrap' || cond == 'Scrapped') {
        scrapCount++;
      } else {
        reusableCount++;
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          backgroundColor: Colors.white,
          clipBehavior: Clip.antiAlias,
          child: Container(
            width: 520,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: success.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: success.withOpacity(0.35)),
                      ),
                      child: Icon(Icons.assignment_turned_in_rounded, size: 26, color: success),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TextWidget(
                            text: 'Confirm Production Completion',
                            fontsize: 16,
                            fontWeight: bold,
                            color: Color(0xFF0F172A),
                          ),
                          const SizedBox(height: 2),
                          TextWidget(
                            text: 'Review completion details & tool return summary',
                            fontsize: 12,
                            color: secText,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Item & Production Overview Card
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
                              text: _activeItem!.name,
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
                              text: _activeOrder!.orderId,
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
                                TextWidget(text: 'Produced Output', fontsize: 11, color: secText, fontWeight: semiBold),
                                const SizedBox(height: 2),
                                TextWidget(
                                  text: '$produced / $plannedQty Pcs',
                                  fontsize: 15,
                                  fontWeight: bold,
                                  color: produced >= plannedQty ? success : warn,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(text: 'Setups Executed', fontsize: 11, color: secText, fontWeight: semiBold),
                                const SizedBox(height: 2),
                                TextWidget(
                                  text: '$completedCount / ${itemSetups.length} Setups',
                                  fontsize: 15,
                                  fontWeight: bold,
                                  color: success,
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

                // Tool Return Status Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.handyman_rounded, size: 15, color: pri),
                          const SizedBox(width: 6),
                          TextWidget(
                            text: 'Tools Return Summary (${issuedTools.length} Total)',
                            fontsize: 12,
                            fontWeight: bold,
                            color: priText,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: success.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: success.withOpacity(0.3)),
                            ),
                            child: TextWidget(
                              text: '$reusableCount Reusable / Good',
                              fontsize: 11.5,
                              fontWeight: bold,
                              color: success,
                            ),
                          ),
                          if (maintenanceCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: warn.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: warn.withOpacity(0.3)),
                              ),
                              child: TextWidget(
                                text: '$maintenanceCount Maintenance',
                                fontsize: 11.5,
                                fontWeight: bold,
                                color: warn,
                              ),
                            ),
                          if (scrapCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.red.shade300),
                              ),
                              child: TextWidget(
                                text: '$scrapCount Scrapped',
                                fontsize: 11.5,
                                fontWeight: bold,
                                color: Colors.red.shade700,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Notice Banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: success.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: success.withOpacity(0.25)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 18, color: success),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextWidget(
                          text: 'Upon confirmation, all tools will be returned to store inventory and this lot will be moved directly to QC Inspection.',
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
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const TextWidget(text: 'Review Again', fontsize: 13, fontWeight: semiBold, color: Colors.grey),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(dialogCtx);
                        _submitReport(produced, 0);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: success,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.check_circle_rounded, size: 18, color: Colors.white),
                      label: const TextWidget(
                        text: 'Confirm & Submit Report',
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
      ),
    );
  }

  Future<void> _submitReport(int produced, int rejected) async {
    final itemSetups = _activeItem?.setups ?? [];
    final completedCount = itemSetups.where((s) => s.isCompleted).length;
    if (itemSetups.isNotEmpty && completedCount < itemSetups.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: 'Cannot submit final completion report: ${itemSetups.length - completedCount} setup(s) are still pending. Please complete all setups across the batch or use "End Shift / Handover".',
            color: Colors.white,
          ),
          backgroundColor: error,
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      if (_activeOrder != null && _activeItem != null) {
        // Return tools with chosen status
        final tools = _activeItem!.getIssuedTools();
        for (final t in tools) {
          final code = t['code'] ?? '';
          final toolKey = t['requestId'] != null ? '${code}_${t['requestId']}' : code;
          final condition = _toolConditions[toolKey] ?? _toolConditions[code] ?? 'ReUsable';
          await InventoryService.returnToolkitFromProduction(
            toolName: code,
            operatorId: _activeItem!.assignedOperator,
            orderId: _activeOrder!.orderId,
            condition: condition,
          );
        }

        final mutableItems = List<OrderItemModel>.from(_activeOrder!.items);
        final idx = mutableItems.indexWhere((i) => i.name == _activeItem!.name && i.productionStatus == 'shop_floor');
        if (idx != -1) {
          final originalPlannedQty = _activeItem!.quantity;
          int maxSpare = _activeItem!.spareProducedQty;
          for (var s in _activeItem!.setups) {
            if (s.actualSpareProducedQty > maxSpare) maxSpare = s.actualSpareProducedQty;
            if (s.extraRequestedQty > maxSpare && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
              maxSpare = s.extraRequestedQty;
            }
          }
          final targetTotalQty = originalPlannedQty + maxSpare;

          int totalSetupScrap = 0;
          for (var s in _activeItem!.setups) {
            totalSetupScrap += _getRejectedPiecesForSetup(s, targetTotalQty);
          }
          final finalSetupRejected = rejected > totalSetupScrap ? rejected : totalSetupScrap;
          final processedQtySum = produced + finalSetupRejected;
          final unprocessedPieces = targetTotalQty - processedQtySum;

          if (unprocessedPieces > 0 && _remainingHandling == 'return') {
            // Option 1: Return to Raw Material (Early Closure)
            final rawMaterial = _activeItem!.issuedMaterialName;
            final totalIssuedQty = _activeItem!.issuedMaterialQty ?? 0.0;
            if (rawMaterial != null && rawMaterial.isNotEmpty && totalIssuedQty > 0) {
              final parts = rawMaterial.split('|');
              final materialCleanName = parts[0];
              final returnedQty = (unprocessedPieces / originalPlannedQty) * totalIssuedQty;
              
              final originalPiecesPlanned = parts.length > 1 ? (double.tryParse(parts[1]) ?? originalPlannedQty.toDouble()) : originalPlannedQty.toDouble();
              final returnedPieces = (unprocessedPieces / originalPlannedQty) * originalPiecesPlanned;

              await InventoryService.returnMaterialFromProduction(
                materialName: materialCleanName,
                qty: returnedQty,
                pieces: returnedPieces,
                operatorName: 'Return: Unused Material (Early Closure)',
                orderId: _activeOrder!.orderId,
                slipNumber: _activeItem!.programFileName ?? 'N/A',
              );
            }

            // Update active WIP lot size to processed amount
            mutableItems[idx] = _activeItem!.copyWith(
              quantity: processedQtySum,
              amount: _activeItem!.rate * processedQtySum,
              assignedMachine: '',
              assignedOperator: '',
              productionStatus: 'wip', // Moved to finished WIP stage, ready for QC
              programmingDone: true,
              cncDone: true,
              millingDone: true,
              turningDone: true,
              drillingDone: true,
              finishingDone: true,
              issuedToolKitName: '',
              issuedToolQty: 0,
              issuedMaterialName: '',
              issuedMaterialQty: 0.0,
              producedQty: _activeItem!.producedQty + produced,
              rejectedQty: _activeItem!.rejectedQty + finalSetupRejected,
              spareProducedQty: maxSpare,
            );

            // Add or merge remaining balance lot back to backlog
            final baseName = _getBaseItemName(_activeItem!.name);
            final existingPendingIdx = mutableItems.indexWhere((i) =>
              _getBaseItemName(i.name).toLowerCase() == baseName.toLowerCase() &&
              i.productionStatus == 'pending'
            );

            if (existingPendingIdx != -1) {
              final existing = mutableItems[existingPendingIdx];
              mutableItems[existingPendingIdx] = existing.copyWith(
                quantity: existing.quantity + unprocessedPieces,
                amount: existing.amount + (_activeItem!.rate * unprocessedPieces),
              );
            } else {
              mutableItems.add(_activeItem!.copyWith(
                name: baseName,
                quantity: unprocessedPieces,
                amount: _activeItem!.rate * unprocessedPieces,
                assignedMachine: '',
                assignedOperator: '',
                productionStatus: 'pending',
                programFileName: '',
                programmingDone: false,
                cncDone: false,
                millingDone: false,
                turningDone: false,
                drillingDone: false,
                finishingDone: false,
                issuedToolKitName: '',
                issuedToolQty: 0,
                issuedMaterialName: '',
                issuedMaterialQty: 0.0,
                producedQty: 0,
                rejectedQty: 0,
              ));
            }
          } else {
            // Option 2: Scrap remaining OR no remaining pieces
            final finalRejectedCount = (_remainingHandling == 'scrap' && unprocessedPieces > 0)
                ? finalSetupRejected + unprocessedPieces
                : finalSetupRejected;

            mutableItems[idx] = _activeItem!.copyWith(
              quantity: originalPlannedQty, // Keep full original planned lot size
              amount: _activeItem!.rate * originalPlannedQty,
              assignedMachine: '',
              assignedOperator: '',
              productionStatus: 'wip', // Moved to finished WIP stage, ready for QC
              programmingDone: true,
              cncDone: true,
              millingDone: true,
              turningDone: true,
              drillingDone: true,
              finishingDone: true,
              issuedToolKitName: '',
              issuedToolQty: 0,
              issuedMaterialName: '',
              issuedMaterialQty: 0.0,
              producedQty: _activeItem!.producedQty + produced,
              rejectedQty: _activeItem!.rejectedQty + finalRejectedCount,
              spareProducedQty: maxSpare,
            );
          }

          await OrderService.updateOrder(_activeOrder!.copyWith(items: mutableItems));
        }

        // Release Machine
        String? machineToRelease = _activeItem!.assignedMachine ?? _activeOrder!.assignedMachine;
        if (machineToRelease != null && machineToRelease.isNotEmpty) {
          final machines = await MachineService.getMachines();
          final selectedMachine = machines.firstWhere((m) => m.name == machineToRelease, orElse: () => const mm.MachineModel(code: '', name: ''));
          if (selectedMachine.id.isNotEmpty) {
            await MachineService.updateMachineStatus(selectedMachine.id, 'Available');
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Output report submitted successfully. Tooling released.')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() => _submitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return AppShell(
        pageTitle: 'Shop Floor Execution',
        userName: 'Operator',
        userRole: 'operator',
        selectedIndex: 6,
        onBack: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            Navigator.pushReplacementNamed(context, '/orders/planning');
          }
        },
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    final isWip = _activeItem?.productionStatus == 'shop_floor';
    final tools = _activeItem?.getIssuedTools() ?? [];
    final itemSetups = _activeItem?.setups ?? [];
    final completedCount = itemSetups.where((s) => s.isCompleted).length;
    final allSetupsCompleted = itemSetups.isEmpty || completedCount == itemSetups.length;

    debugPrint('[Shop Floor Execution Screen Build] activeOrder: ${_activeOrder?.orderId}, activeItem: ${_activeItem?.name}, assignedOp: ${_activeItem?.assignedOperator}, status: ${_activeItem?.productionStatus}, isHandoverPending: ${_activeItem?.isHandoverPending}');

    return AppShell(
      pageTitle: 'Shop Floor Execution',
      userName: _activeItem?.assignedOperator ?? 'Operator',
      userRole: 'operator',
      selectedIndex: 6,
      onBack: () {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacementNamed(context, '/orders/planning');
        }
      },
      child: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: priBg,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: pri.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(Icons.precision_manufacturing_rounded, size: 22, color: pri),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TextWidget(
                                        text: 'Production Run: ${_activeItem?.name ?? 'Product'}',
                                        fontsize: headlinelittleSmall,
                                        fontWeight: bold,
                                        color: priText,
                                      ),
                                      if (_activeOrder != null && _activeOrder!.orderId.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        TextWidget(
                                          text: 'Order #${_activeOrder!.orderId} • Customer: ${_activeOrder!.customerName}',
                                          fontsize: 11,
                                          color: secText,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isWip ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isWip ? const Color(0xFF86EFAC) : const Color(0xFFFCD34D),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: isWip ? const Color(0xFF16A34A) : const Color(0xFFD97706),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                TextWidget(
                                  text: isWip ? 'In Progress (WIP)' : 'Pending Handover & Loading',
                                  fontsize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: isWip ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      /*
                      const SizedBox(height: 16),
                      const Divider(height: 1),
                      const SizedBox(height: 16),
                      Builder(
                        builder: (context) {
                          // Assigned Machine
                          final machineVal = (_activeItem?.assignedMachine != null && _activeItem!.assignedMachine!.trim().isNotEmpty)
                              ? _activeItem!.assignedMachine!.trim()
                              : ((_activeOrder?.assignedMachine != null && _activeOrder!.assignedMachine!.trim().isNotEmpty)
                                  ? _activeOrder!.assignedMachine!.trim()
                                  : 'CNC Mill - 01');

                          // CNC G-Code Program
                          final programVal = (_activeItem?.programFileName != null && _activeItem!.programFileName!.trim().isNotEmpty)
                              ? _activeItem!.programFileName!.trim()
                              : ((_activeOrder?.programFileName != null && _activeOrder!.programFileName!.trim().isNotEmpty)
                                  ? _activeOrder!.programFileName!.trim()
                                  : 'Ready (N/A)');

                          // Target Operator
                          final operatorVal = (_activeItem?.assignedOperator != null && _activeItem!.assignedOperator!.trim().isNotEmpty)
                              ? _activeItem!.assignedOperator!.trim()
                              : ((_activeOrder?.assignedOperator != null && _activeOrder!.assignedOperator!.trim().isNotEmpty)
                                  ? _activeOrder!.assignedOperator!.trim()
                                  : 'Akash Gupta');

                          // Target Qty
                          final targetQty = _activeItem?.quantity ?? _activeOrder?.quantity ?? 0;

                          // Produced Qty
                          final producedQty = _activeItem?.producedQty ?? 0;
                          final pct = (targetQty > 0) ? ((producedQty / targetQty) * 100).toInt() : 0;
                          final producedVal = '$producedQty / $targetQty Pcs ($pct% Made)';
                          final balanceQty = (targetQty - producedQty).clamp(0, targetQty);
                          final balanceVal = '$balanceQty Pcs';

                          // Raw Material Issued (clean formatted string)
                          final rawMatVal = (() {
                            final rawMat = (_activeItem?.issuedMaterialName != null && _activeItem!.issuedMaterialName!.isNotEmpty)
                                ? _activeItem!.issuedMaterialName!
                                : (_activeOrder?.issuedMaterialName ?? '');
                            final weight = _activeItem?.issuedMaterialQty ?? _activeOrder?.issuedMaterialQty;
                            final weightStr = (weight != null && weight > 0) ? '${weight.toStringAsFixed(1)} Kg' : '';

                            if (rawMat.contains('|')) {
                              final parts = rawMat.split('|');
                              final name = parts[0].trim();
                              final pcs = parts.length > 1 ? parts[1].trim() : '';
                              final cut = parts.length > 2 ? parts[2].trim() : '';
                              final unit = parts.length > 3 ? parts[3].trim() : '';

                              final List<String> segments = [];
                              if (name.isNotEmpty) segments.add(name);
                              if (pcs.isNotEmpty && pcs != '0') segments.add('$pcs Pcs');
                              if (weightStr.isNotEmpty) {
                                segments.add('($weightStr)');
                              } else if (cut.isNotEmpty && cut != '0') {
                                segments.add('($cut $unit)');
                              }
                              return segments.join(' • ');
                            }
                            if (rawMat.isNotEmpty) {
                              return weightStr.isNotEmpty ? '$rawMat • $weightStr' : rawMat;
                            }
                            final req = _activeItem?.materialRequired;
                            if (req != null && req.isNotEmpty) {
                              return weightStr.isNotEmpty ? '$req • $weightStr' : req;
                            }
                            return 'EN 8 • Store Issued Stock';
                          })();

                          return LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              // 2 Cards per Row (2 Columns)
                              final int cols = width < 340 ? 1 : (width >= 1150 ? 3 : 2);
                              final double gap = 12;
                              final double cardWidth = (width - ((cols - 1) * gap)) / cols;

                              return Wrap(
                                spacing: gap,
                                runSpacing: gap,
                                children: [
                                  SizedBox(
                                    width: cardWidth,
                                    child: _buildExecutionParamCard(
                                      icon: Icons.precision_manufacturing_rounded,
                                      iconColor: const Color(0xFF2563EB),
                                      iconBg: const Color(0xFFEFF6FF),
                                      label: 'Assigned Machine',
                                      value: machineVal,
                                    ),
                                  ),
                                  SizedBox(
                                    width: cardWidth,
                                    child: _buildExecutionParamCard(
                                      icon: Icons.person_rounded,
                                      iconColor: const Color(0xFF0D9488),
                                      iconBg: const Color(0xFFCCFBF1),
                                      label: 'Target Operator',
                                      value: operatorVal,
                                    ),
                                  ),
                                  SizedBox(
                                    width: cardWidth,
                                    child: _buildExecutionParamCard(
                                      icon: Icons.inventory_2_outlined,
                                      iconColor: const Color(0xFFE11D48),
                                      iconBg: const Color(0xFFFFE4E6),
                                      label: 'Raw Material Issued',
                                      value: rawMatVal,
                                    ),
                                  ),
                                  SizedBox(
                                    width: cardWidth,
                                    child: _buildExecutionParamCard(
                                      icon: Icons.track_changes_rounded,
                                      iconColor: const Color(0xFFD97706),
                                      iconBg: const Color(0xFFFEF3C7),
                                      label: 'Product Target Qty',
                                      value: '$targetQty Pcs',
                                    ),
                                  ),
                                  SizedBox(
                                    width: cardWidth,
                                    child: _buildExecutionParamCard(
                                      icon: Icons.task_alt_rounded,
                                      iconColor: const Color(0xFF059669),
                                      iconBg: const Color(0xFFD1FAE5),
                                      label: 'Produced / Output Qty',
                                      value: producedVal,
                                    ),
                                  ),
                                  SizedBox(
                                    width: cardWidth,
                                    child: _buildExecutionParamCard(
                                      icon: Icons.pending_actions_rounded,
                                      iconColor: const Color(0xFFEA580C),
                                      iconBg: const Color(0xFFFFF7ED),
                                      label: 'Pending / Balance Qty',
                                      value: balanceVal,
                                    ),
                                  ),
                                ],
                              );
                            },
                          );
                        },
                      ),
                      */

                      if (_activeItem != null) ...[
                        const SizedBox(height: 20),
                        const Divider(color: Color(0xFFE2E8F0)),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Icon(Icons.picture_as_pdf_rounded, size: 16, color: Color(0xFF2563EB)),
                            const SizedBox(width: 8),
                            TextWidget(
                              text: 'Component Visual Specification & Drawing PDF',
                              fontsize: bodySmall,
                              fontWeight: bold,
                              color: priText,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Builder(
                          builder: (context) {
                            final baseName = _getBaseItemName(_activeItem!.name);
                            final photoList = <String>[];
                            if (_activeItem!.componentPhotos.isNotEmpty) {
                              photoList.addAll(_activeItem!.componentPhotos);
                            } else if (_activeItem!.componentPhoto != null && _activeItem!.componentPhoto!.isNotEmpty) {
                              photoList.add(_activeItem!.componentPhoto!);
                            }

                            final List<Map<String, String>> drawingDocs = [];
                            if (_activeItem!.componentDocuments != null && _activeItem!.componentDocuments!.isNotEmpty) {
                              for (final doc in _activeItem!.componentDocuments!) {
                                final dName = doc['name']?.toString() ?? '';
                                final dUrl = doc['url']?.toString() ?? '';
                                if (dName.isNotEmpty || dUrl.isNotEmpty) {
                                  drawingDocs.add({'name': dName.isNotEmpty ? dName : 'Component Drawing.pdf', 'url': dUrl});
                                }
                              }
                            }

                            final cleanBase = baseName.trim().toLowerCase();
                            final cleanItem = _activeItem!.name.trim().toLowerCase();
                            final req = _itemRequirementMap[cleanBase] ?? _itemRequirementMap[cleanItem];
                            if (req != null && req.documents.isNotEmpty) {
                              for (final d in req.documents) {
                                if (!drawingDocs.any((e) => (e['url'] == d.url && d.url.isNotEmpty) || (e['name'] == d.name && d.name.isNotEmpty))) {
                                  drawingDocs.add({'name': d.name.isNotEmpty ? d.name : 'Engineering Drawing.pdf', 'url': d.url});
                                }
                              }
                            }

                            if (drawingDocs.isEmpty) {
                              drawingDocs.add({
                                'name': '${baseName.replaceAll(' ', '_')}_Drawing_Rev1.pdf',
                                'url': '',
                              });
                            }

                            return Wrap(
                              spacing: 14,
                              runSpacing: 14,
                              crossAxisAlignment: WrapCrossAlignment.start,
                              children: [
                                // Photos preview if available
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
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        width: 100,
                                        height: 80,
                                        decoration: BoxDecoration(
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                        ),
                                        child: Image.network(
                                          url.startsWith('http') ? url : ApiService.formatFileUrl(url),
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Container(
                                            color: Colors.grey.shade100,
                                            child: const Icon(Icons.broken_image_rounded, size: 24, color: Colors.grey),
                                          ),
                                        ),
                                      ),
                                    ),
                                  )),

                                // Drawing PDF tiles
                                ...drawingDocs.map((doc) {
                                  final name = doc['name'] ?? 'Drawing.pdf';
                                  final url = doc['url'] ?? '';
                                  return InkWell(
                                    onTap: () {
                                      if (url.isNotEmpty) {
                                        _openDocumentUrl(url);
                                      } else {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('No PDF document file has been attached for this component yet.'),
                                            backgroundColor: Colors.orange,
                                          ),
                                        );
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: const Color(0xFFBFDBFE)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFDBEAFE),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Icon(Icons.picture_as_pdf_rounded, size: 18, color: Color(0xFF1D4ED8)),
                                          ),
                                          const SizedBox(width: 10),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              TextWidget(
                                                text: name,
                                                fontsize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: const Color(0xFF1E3A8A),
                                              ),
                                              const SizedBox(height: 2),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    url.isNotEmpty ? Icons.open_in_new_rounded : Icons.info_outline_rounded,
                                                    size: 11,
                                                    color: url.isNotEmpty ? success : const Color(0xFF6B7280),
                                                  ),
                                                  const SizedBox(width: 3),
                                                  TextWidget(
                                                    text: url.isNotEmpty ? 'Click to open in viewer' : 'Click to view specification',
                                                    fontsize: 10,
                                                    color: url.isNotEmpty ? success : const Color(0xFF6B7280),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            );
                          },
                        ),
                      ],
                  
                  const SizedBox(height: 24),

                  if (_activeItem != null) ...[
                    _buildShopFloorAllocatedToolsCard(_activeItem!),
                    _buildShopFloorSetupsCard(_activeItem!),
                    const SizedBox(height: 20),
                  ],
                  
                  if (!isWip) ...[
                    // Phase 1: Machine Setup & Load
                    TextWidget(
                      text: 'Phase 1: Handover & Machine Loading',
                      fontsize: bodyMedium,
                      fontWeight: bold,
                      color: priText,
                    ),
                    const SizedBox(height: 8),
                    TextWidget(
                      text: 'Confirm that raw materials and tools are received from inventory, G-code program is configured, and metal stock is loaded securely in the chuck.',
                      fontsize: 11,
                      color: secText,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _submitting ? null : _loadMachineAndStart,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: warn,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.precision_manufacturing_rounded, size: 18),
                      label: TextWidget(
                        text: _submitting ? 'Initiating...' : 'Load Machine & Start Process',
                        fontsize: bodyMedium,
                        fontWeight: bold,
                        color: Colors.white,
                      ),
                    ),
                  ] else if (!allSetupsCompleted) ...[
                    /*
                    // Setups In Progress • Current Shift Status Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: pri.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: pri.withOpacity(0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: pri.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(Icons.precision_manufacturing_rounded, size: 20, color: pri),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TextWidget(
                                      text: 'Setups In Progress • Multi-Setup Execution',
                                      fontsize: bodyMedium,
                                      fontWeight: bold,
                                      color: priText,
                                    ),
                                    const SizedBox(height: 2),
                                    TextWidget(
                                      text: '$completedCount of ${itemSetups.length} Setups Completed • Planned Batch: ${_activeItem?.quantity ?? 0} units',
                                      fontsize: 11,
                                      color: secText,
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: warn.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: warn.withOpacity(0.3)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.schedule_rounded, size: 13, color: warn),
                                    const SizedBox(width: 5),
                                    TextWidget(
                                      text: '${itemSetups.length - completedCount} Setup(s) Pending',
                                      fontsize: 10.5,
                                      fontWeight: bold,
                                      color: warn,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          // Individual Setup Live Progress Breakdown
                          if (itemSetups.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            ...itemSetups.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final s = entry.value;
                              final sAvail = _getAvailableInputPiecesForSetup(itemSetups, idx, _activeItem?.quantity ?? 0);
                              final sDone = _getCompletedPiecesForSetup(s, sAvail);
                              final sScrap = _getRejectedPiecesForSetup(s, sAvail);
                              final sProcessed = sDone + sScrap;
                              final sRemaining = (sAvail - sProcessed).clamp(0, sAvail);
                              final isCurrentFullyDone = s.isCompleted || (sProcessed >= sAvail && sAvail > 0);
                              final isCurrentRunning = s.isRunning;

                              Color statusColor;
                              String statusText;
                              IconData statusIcon;

                              if (isCurrentFullyDone) {
                                statusColor = success;
                                statusText = 'Completed ($sDone/$sAvail Pcs)';
                                statusIcon = Icons.check_circle_rounded;
                              } else if (sProcessed > 0 || isCurrentRunning) {
                                statusColor = warn;
                                statusText = 'In Progress ($sProcessed/$sAvail Pcs Logged)';
                                statusIcon = Icons.timelapse_rounded;
                              } else {
                                statusColor = secText;
                                statusText = 'Pending (0/$sAvail Pcs)';
                                statusIcon = Icons.hourglass_empty_rounded;
                              }

                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isCurrentRunning
                                        ? warn.withOpacity(0.6)
                                        : (isCurrentFullyDone ? success.withOpacity(0.4) : borderColor),
                                    width: isCurrentRunning ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0A2F59),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: TextWidget(
                                            text: 'Setup ${s.setupNumber}',
                                            fontsize: 10.5,
                                            fontWeight: bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextWidget(
                                            text: s.setupName.isNotEmpty ? s.setupName : 'Setup ${s.setupNumber}',
                                            fontsize: 12,
                                            fontWeight: bold,
                                            color: priText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            color: statusColor.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: statusColor.withOpacity(0.3)),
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
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(4),
                                            child: LinearProgressIndicator(
                                              value: sAvail > 0 ? (sDone / sAvail).clamp(0.0, 1.0) : 0.0,
                                              minHeight: 6,
                                              backgroundColor: Colors.grey.shade200,
                                              valueColor: AlwaysStoppedAnimation<Color>(isCurrentFullyDone ? success : (sDone > 0 ? success : warn)),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        TextWidget(
                                          text: '$sDone Good • $sScrap Scrap • $sRemaining Remaining of $sAvail Pcs',
                                          fontsize: 10.5,
                                          fontWeight: bold,
                                          color: sProcessed > 0 ? priText : secText,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],

                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline_rounded, size: 16, color: pri),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextWidget(
                                    text: 'Parts are currently in-process. All setups must be completed across the batch before final QC submission & tool return. If your shift is ending, click "End Shift / Handover" below to record pieces processed and hand over this job to the incoming operator.',
                                    fontsize: 11,
                                    color: priText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    */
                    Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: ElevatedButton.icon(
                            onPressed: (_submitting || _activeItem == null)
                                ? null
                                : () => _showOperatorShiftSubmitDialog(_activeItem!, itemSetups),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: warn,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 50),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              elevation: 1,
                            ),
                            icon: const Icon(Icons.schedule_send_rounded, size: 18, color: Colors.white),
                            label: const TextWidget(
                              text: 'End Shift / Handover',
                              fontsize: bodyMedium,
                              fontWeight: bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 1,
                          child: ElevatedButton.icon(
                            onPressed: (_submitting || _activeItem == null)
                                ? null
                                : () => _showAssignToOperatorDialog(_activeItem!, itemSetups),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0A2F59),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 50),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              elevation: 1,
                            ),
                            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18, color: Colors.white),
                            label: const TextWidget(
                              text: 'Transfer Work',
                              fontsize: bodyMedium,
                              fontWeight: bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    // Phase 2: Output Report & Tool Return
                    TextWidget(
                      text: 'Phase 2: Output & Tooling Return Report',
                      fontsize: bodyMedium,
                      fontWeight: bold,
                      color: priText,
                    ),
                    const SizedBox(height: 16),
                    Headingtextwidget(text1: 'Total Parts Produced', text3: '*'),
                    const SizedBox(height: 8),
                    InputTextField(
                      controller: _producedController,
                      hintText: 'e.g. 200',
                      keyboardType: TextInputType.number,
                    ),
                    Builder(
                      builder: (context) {
                        final baseQty = _activeItem?.quantity ?? 0;
                        int maxSpare = _activeItem?.spareProducedQty ?? 0;
                        for (var s in (_activeItem?.setups ?? [])) {
                          if (s.actualSpareProducedQty > maxSpare) maxSpare = s.actualSpareProducedQty;
                        }
                        if (maxSpare > 0) {
                          return Container(
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFF10B981).withOpacity(0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_outline_rounded, size: 18, color: Color(0xFF10B981)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextWidget(
                                    text: 'Bifurcation: $baseQty Main Target Pcs + $maxSpare Extra/Spare Pcs = ${baseQty + maxSpare} Total Parts Produced',
                                    fontsize: 11.5,
                                    fontWeight: bold,
                                    color: const Color(0xFF065F46),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                    const SizedBox(height: 16),
                    const SizedBox(height: 24),
                    Builder(
                      builder: (context) {
                        final produced = int.tryParse(_producedController.text.trim()) ?? 0;
                        final baseQty = _activeItem?.quantity ?? 0;
                        int maxSpare = _activeItem?.spareProducedQty ?? 0;
                        for (var s in (_activeItem?.setups ?? [])) {
                          if (s.actualSpareProducedQty > maxSpare) maxSpare = s.actualSpareProducedQty;
                          if (s.extraRequestedQty > maxSpare && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
                            maxSpare = s.extraRequestedQty;
                          }
                        }
                        final targetTotal = baseQty + maxSpare;

                        final itemSetups = _activeItem?.setups ?? [];
                        int totalSetupScrap = 0;
                        for (var s in itemSetups) {
                          totalSetupScrap += _getRejectedPiecesForSetup(s, targetTotal);
                        }
                        final remaining = targetTotal - (produced + totalSetupScrap);

                        if (remaining > 0) {
                           return Container(
                             margin: const EdgeInsets.only(bottom: 24),
                             padding: const EdgeInsets.all(16),
                             decoration: BoxDecoration(
                               color: warn.withOpacity(0.06),
                               borderRadius: BorderRadius.circular(12),
                               border: Border.all(color: warn.withOpacity(0.3)),
                             ),
                             child: Column(
                               crossAxisAlignment: CrossAxisAlignment.start,
                               children: [
                                 TextWidget(
                                   text: 'Remaining Balance Handling ($remaining Units)',
                                   fontsize: bodyMedium,
                                   fontWeight: bold,
                                   color: warn,
                                 ),
                                 const SizedBox(height: 6),
                                 TextWidget(
                                   text: maxSpare > 0
                                       ? 'Since parts produced ($produced units) is less than the target planned quantity of $targetTotal units ($baseQty Main + $maxSpare Extra/Spare), please choose how to handle the remaining $remaining units:'
                                       : 'Since parts produced ($produced units) is less than the planned quantity of $baseQty units, please choose how to handle the remaining $remaining units:',
                                   fontsize: 11,
                                   color: secText,
                                 ),
                                 const SizedBox(height: 12),
                                 
                                 // Option 1: Return to Raw Material
                                 InkWell(
                                   onTap: () => setState(() => _remainingHandling = 'return'),
                                   child: Row(
                                     crossAxisAlignment: CrossAxisAlignment.start,
                                     children: [
                                       Radio<String>(
                                         value: 'return',
                                         groupValue: _remainingHandling,
                                         activeColor: warn,
                                         onChanged: (val) => setState(() => _remainingHandling = val!),
                                       ),
                                       Expanded(
                                         child: Column(
                                           crossAxisAlignment: CrossAxisAlignment.start,
                                           children: [
                                             TextWidget(
                                               text: 'Return to Raw Material (Early Closure)',
                                               fontsize: bodySmall,
                                               fontWeight: semiBold,
                                               color: priText,
                                             ),
                                             const SizedBox(height: 2),
                                             TextWidget(
                                               text: 'Returns proportionate raw materials back to inventory and adds a pending lot of $remaining units in the planning backlog to run later.',
                                               fontsize: 10,
                                               color: secText,
                                             ),
                                           ],
                                         ),
                                       ),
                                     ],
                                   ),
                                 ),
                                 const SizedBox(height: 12),
                                 
                                 // Option 2: Scrap Remaining
                                 InkWell(
                                   onTap: () => setState(() => _remainingHandling = 'scrap'),
                                   child: Row(
                                     crossAxisAlignment: CrossAxisAlignment.start,
                                     children: [
                                       Radio<String>(
                                         value: 'scrap',
                                         groupValue: _remainingHandling,
                                         activeColor: warn,
                                         onChanged: (val) => setState(() => _remainingHandling = val!),
                                       ),
                                       Expanded(
                                         child: Column(
                                           crossAxisAlignment: CrossAxisAlignment.start,
                                           children: [
                                             TextWidget(
                                               text: 'Scrap / Reject Remaining',
                                               fontsize: bodySmall,
                                               fontWeight: semiBold,
                                               color: priText,
                                             ),
                                             const SizedBox(height: 2),
                                             TextWidget(
                                               text: 'Marks the remaining $remaining units as rejected (scrap). No raw materials are credited back, and the run completes fully with no backlog split.',
                                               fontsize: 10,
                                               color: secText,
                                             ),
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
                         return const SizedBox.shrink();
                       },
                     ),
                     const Divider(),
                     const SizedBox(height: 16),
                    // ── Section Header ──
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            TextWidget(
                              text: 'Confirm Tools Return & Conditions',
                              fontsize: 16,
                              fontWeight: bold,
                              color: priText,
                            ),
                            if (tools.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: pri.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: pri.withOpacity(0.2), width: 0.5),
                                ),
                                child: TextWidget(
                                  text: '${tools.length} Tools',
                                  fontsize: 12,
                                  fontWeight: bold,
                                  color: pri,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (tools.isNotEmpty)
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                for (var t in tools) {
                                  final code = t['code'] ?? '';
                                  final toolKey = t['requestId'] != null ? '${code}_${t['requestId']}' : code;
                                  if (toolKey.isNotEmpty) {
                                    _toolConditions[toolKey] = 'ReUsable';
                                  }
                                }
                              });
                            },
                            style: TextButton.styleFrom(
                              backgroundColor: success.withOpacity(0.1),
                              foregroundColor: success,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              minimumSize: Size.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                            ),
                            icon: Icon(Icons.done_all_rounded, size: 16, color: success),
                            label: TextWidget(
                              text: 'Mark All as ReUsable',
                              fontsize: 12,
                              fontWeight: FontWeight.bold,
                              color: success,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (tools.isEmpty)
                      TextWidget(text: 'No tools allocated for this run.', fontsize: 13, color: secText)
                    else
                      LayoutBuilder(
                        builder: (context, tableConstraints) {
                          final bool isNarrow = tableConstraints.maxWidth < 750;

                          if (isNarrow) {
                            return _buildMobileToolsCardView(tools);
                          }

                          return Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderColor),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                // Table Header
                                Container(
                                  color: pri,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  child: Row(
                                    children: [
                                      const SizedBox(
                                        width: 36,
                                        child: TextWidget(
                                          text: '#',
                                          fontsize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      Container(width: 1, height: 16, color: Colors.white30, margin: const EdgeInsets.symmetric(horizontal: 8)),
                                      const SizedBox(
                                        width: 110,
                                        child: TextWidget(
                                          text: 'TOOL CODE',
                                          fontsize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      Container(width: 1, height: 16, color: Colors.white30, margin: const EdgeInsets.symmetric(horizontal: 8)),
                                      const Expanded(
                                        child: TextWidget(
                                          text: 'TOOL DESCRIPTION / SPECIFICATION',
                                          fontsize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Container(width: 1, height: 16, color: Colors.white30, margin: const EdgeInsets.symmetric(horizontal: 8)),
                                      const SizedBox(
                                        width: 140,
                                        child: TextWidget(
                                          text: 'TOOL NO.',
                                          fontsize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      Container(width: 1, height: 16, color: Colors.white30, margin: const EdgeInsets.symmetric(horizontal: 8)),
                                      const SizedBox(
                                        width: 290,
                                        child: TextWidget(
                                          text: 'RETURN CONDITION',
                                          fontsize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Scrollable Table Body
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxHeight: 340),
                                  child: SingleChildScrollView(
                                    child: Column(
                                      children: tools.asMap().entries.map((entry) {
                                        final idx = entry.key + 1;
                                        final t = entry.value;
                                        final code = (t['code'] ?? '').toString();
                                        final name = (t['name'] ?? '').toString();
                                        final sectionName = (t['sectionName'] ?? t['sectionNo'] ?? t['toolSectionNo'] ?? '').toString();
                                        final isEven = entry.key % 2 == 0;
                                        final toolKey = t['requestId'] != null ? '${code}_${t['requestId']}' : code;
                                        final condition = _toolConditions[toolKey] ?? _toolConditions[code] ?? 'Good';

                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: isEven ? Colors.white : secBg.withOpacity(0.5),
                                            border: Border(
                                              bottom: BorderSide(color: borderColor.withOpacity(0.5), width: 0.5),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: 36,
                                                child: TextWidget(
                                                  text: '$idx',
                                                  fontsize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: secText,
                                                  textAlign: TextAlign.center,
                                                ),
                                              ),
                                              Container(width: 1, height: 18, color: borderColor.withOpacity(0.5), margin: const EdgeInsets.symmetric(horizontal: 8)),
                                              SizedBox(
                                                width: 110,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                                  decoration: BoxDecoration(
                                                    color: pri.withOpacity(0.08),
                                                    borderRadius: BorderRadius.circular(4),
                                                    border: Border.all(color: pri.withOpacity(0.25), width: 0.5),
                                                  ),
                                                  child: TextWidget(
                                                    text: code,
                                                    fontsize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: pri,
                                                    textAlign: TextAlign.center,
                                                  ),
                                                ),
                                              ),
                                              Container(width: 1, height: 18, color: borderColor.withOpacity(0.5), margin: const EdgeInsets.symmetric(horizontal: 8)),
                                              Expanded(
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: TextWidget(
                                                        text: name,
                                                        fontsize: 13,
                                                        fontWeight: FontWeight.w500,
                                                        color: priText,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                    if (t['isReplacement'] == true) ...[
                                                      const SizedBox(width: 6),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: (t['status'] == 'mounted' ? success : warn).withOpacity(0.12),
                                                          borderRadius: BorderRadius.circular(4),
                                                          border: Border.all(color: (t['status'] == 'mounted' ? success : warn).withOpacity(0.35)),
                                                        ),
                                                        child: TextWidget(
                                                          text: t['status'] == 'mounted' ? 'Repl. Mounted' : 'Repl. Ready',
                                                          fontsize: 10,
                                                          fontWeight: bold,
                                                          color: t['status'] == 'mounted' ? success : warn,
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              Container(width: 1, height: 18, color: borderColor.withOpacity(0.5), margin: const EdgeInsets.symmetric(horizontal: 8)),
                                              // Tool Section No.
                                              SizedBox(
                                                width: 140,
                                                child: sectionName.isNotEmpty
                                                    ? Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                                        decoration: BoxDecoration(
                                                          color: pri.withOpacity(0.06),
                                                          borderRadius: BorderRadius.circular(4),
                                                          border: Border.all(color: pri.withOpacity(0.2), width: 0.5),
                                                        ),
                                                        child: TextWidget(
                                                          text: sectionName,
                                                          fontsize: 12,
                                                          fontWeight: FontWeight.w600,
                                                          color: pri,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          textAlign: TextAlign.center,
                                                        ),
                                                      )
                                                    : TextWidget(text: '—', fontsize: 12, color: Colors.grey.shade400, textAlign: TextAlign.center),
                                              ),
                                              Container(width: 1, height: 18, color: borderColor.withOpacity(0.5), margin: const EdgeInsets.symmetric(horizontal: 8)),
                                              SizedBox(
                                                width: 290,
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    _conditionButton(toolKey, 'Good', 'Good', Icons.check_circle_rounded, success, condition == 'Good' || condition == 'ReUsable'),
                                                    const SizedBox(width: 6),
                                                    _conditionButton(toolKey, 'Maintenance', 'Maintenance', Icons.build_circle_rounded, warn, condition == 'Maintenance'),
                                                    const SizedBox(width: 6),
                                                    _conditionButton(toolKey, 'Scrapped', 'Scrap', Icons.cancel_rounded, error, condition == 'Scrapped' || condition == 'Scrap'),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ),
                                // Summary Footer
                                Builder(
                                  builder: (context) {
                                    int goodCount = 0;
                                    int maintCount = 0;
                                    int scrapCount = 0;
                                    for (var t in tools) {
                                      final code = t['code'] ?? '';
                                      final toolKey = t['requestId'] != null ? '${code}_${t['requestId']}' : code;
                                      final cond = _toolConditions[toolKey] ?? _toolConditions[code] ?? 'Good';
                                      if (cond == 'Good' || cond == 'ReUsable') goodCount++;
                                      if (cond == 'Maintenance') maintCount++;
                                      if (cond == 'Scrapped' || cond == 'Scrap') scrapCount++;
                                    }
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      color: secBg,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          TextWidget(
                                            text: 'Total Tools: ${tools.length}',
                                            fontsize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: priText,
                                          ),
                                          Row(
                                            children: [
                                              _statusBadge('Good', goodCount, success),
                                              const SizedBox(width: 8),
                                              _statusBadge('Maintenance', maintCount, warn),
                                              const SizedBox(width: 8),
                                              _statusBadge('Scrap', scrapCount, error),
                                            ],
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
                      ),
                    const SizedBox(height: 28),
                    Builder(
                      builder: (context) {
                        final itemSetups = _activeItem?.setups ?? [];
                        final completedCount = itemSetups.where((s) => s.isCompleted).length;
                        final allSetupsCompleted = itemSetups.isEmpty || completedCount == itemSetups.length;

                        if (!allSetupsCompleted) {
                          return Row(
                            children: [
                              Expanded(
                                flex: 1,
                                child: ElevatedButton.icon(
                                  onPressed: (_submitting || _activeItem == null)
                                      ? null
                                      : () => _showOperatorShiftSubmitDialog(_activeItem!, itemSetups),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: warn,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(double.infinity, 50),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    elevation: 1,
                                  ),
                                  icon: const Icon(Icons.schedule_send_rounded, size: 18, color: Colors.white),
                                  label: const TextWidget(
                                    text: 'End Shift / Handover',
                                    fontsize: bodyMedium,
                                    fontWeight: bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 1,
                                child: ElevatedButton.icon(
                                  onPressed: (_submitting || _activeItem == null)
                                      ? null
                                      : () => _showAssignToOperatorDialog(_activeItem!, itemSetups),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF0A2F59),
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(double.infinity, 50),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    elevation: 1,
                                  ),
                                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18, color: Colors.white),
                                  label: const TextWidget(
                                    text: 'Transfer Work',
                                    fontsize: bodyMedium,
                                    fontWeight: bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }

                        // When ALL setups are completed, only show the final Submit Completion Report button
                        return SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _submitting
                                ? null
                                : () {
                                    final produced = int.tryParse(_producedController.text.trim()) ?? 0;
                                    
                                    if (_activeItem != null) {
                                      final baseQty = _activeItem!.quantity;
                                      int maxSpare = _activeItem!.spareProducedQty;
                                      for (var s in _activeItem!.setups) {
                                        if (s.actualSpareProducedQty > maxSpare) maxSpare = s.actualSpareProducedQty;
                                        if (s.extraRequestedQty > maxSpare && (s.extraRequestStatus == 'issued' || s.extraRequestStatus == 'approved')) {
                                          maxSpare = s.extraRequestedQty;
                                        }
                                      }
                                      final maxAllowedQty = baseQty + maxSpare;

                                      if (produced > maxAllowedQty) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: TextWidget(
                                              text: 'Total parts produced cannot exceed the target batch size of $maxAllowedQty units.',
                                              color: Colors.white,
                                            ),
                                            backgroundColor: error,
                                          ),
                                        );
                                        return;
                                      }
                                    }
                                    
                                    _showSubmitCompletionConfirmationDialog(produced);
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: success,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 50),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.check_circle_rounded, size: 20),
                            label: TextWidget(
                              text: _submitting ? 'Submitting...' : 'Submit Completion Report & Return Tools',
                              fontsize: bodyMedium,
                              fontWeight: bold,
                              color: Colors.white,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      if (_submitting)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.55),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 28),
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
                        const SizedBox(height: 18),
                        TextWidget(
                          text: 'Submitting Completion Report...',
                          fontsize: bodyMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                        const SizedBox(height: 6),
                        TextWidget(
                          text: 'Please wait while tools are returned and data is saved.',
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
      ),
    );
  }

  Widget _statusBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.3), width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          TextWidget(
            text: '$label: $count',
            fontsize: 12,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ],
      ),
    );
  }

  Widget _mobileCompactConditionButton(String toolCode, String value, String label, IconData icon, Color color, bool isSelected) {
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _toolConditions[toolCode] = value),
        borderRadius: BorderRadius.circular(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.14) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isSelected ? color : const Color(0xFFCBD5E1),
              width: isSelected ? 1.4 : 0.8,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: isSelected ? color : secText),
              const SizedBox(width: 4),
              TextWidget(
                text: label,
                fontsize: 12,
                fontWeight: isSelected ? bold : FontWeight.w500,
                color: isSelected ? color : priText,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileToolsCardView(List<Map<String, dynamic>> tools) {
    int goodCount = 0;
    int maintCount = 0;
    int scrapCount = 0;
    for (var t in tools) {
      final code = t['code'] ?? '';
      final toolKey = t['requestId'] != null ? '${code}_${t['requestId']}' : code;
      final cond = _toolConditions[toolKey] ?? _toolConditions[code] ?? 'Good';
      if (cond == 'Good' || cond == 'ReUsable') goodCount++;
      if (cond == 'Maintenance') maintCount++;
      if (cond == 'Scrapped' || cond == 'Scrap') scrapCount++;
    }

    final List<Widget> listWidgets = tools.asMap().entries.map((entry) {
      final idx = entry.key + 1;
      final t = entry.value;
      final code = (t['code'] ?? '').toString();
      final name = (t['name'] ?? '').toString();
      final sectionName = (t['sectionName'] ?? t['sectionNo'] ?? t['toolSectionNo'] ?? '').toString();
      final toolKey = t['requestId'] != null ? '${code}_${t['requestId']}' : code;
      final condition = _toolConditions[toolKey] ?? _toolConditions[code] ?? 'Good';

      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: (condition == 'Maintenance')
                ? warn.withOpacity(0.5)
                : ((condition == 'Scrapped' || condition == 'Scrap') ? error.withOpacity(0.5) : borderColor),
            width: condition != 'Good' && condition != 'ReUsable' ? 1.2 : 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: Index, Tool Code, Description, Slot/Section
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: pri.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: TextWidget(
                    text: '#$idx',
                    fontsize: 11,
                    fontWeight: bold,
                    color: pri,
                  ),
                ),
                const SizedBox(width: 8),
                TextWidget(
                  text: code.isNotEmpty ? code : 'Tool #$idx',
                  fontsize: 13,
                  fontWeight: bold,
                  color: priText,
                ),
                if (t['isReplacement'] == true) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: (t['status'] == 'mounted' ? success : warn).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: (t['status'] == 'mounted' ? success : warn).withOpacity(0.35)),
                    ),
                    child: TextWidget(
                      text: t['status'] == 'mounted' ? 'Repl. Mounted' : 'Repl. Ready',
                      fontsize: 10,
                      fontWeight: bold,
                      color: t['status'] == 'mounted' ? success : warn,
                    ),
                  ),
                ],
                if (name.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextWidget(
                      text: '• $name',
                      fontsize: 12.5,
                      color: secText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ] else
                  const Spacer(),
                if (sectionName.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFFCBD5E1), width: 0.5),
                    ),
                    child: TextWidget(
                      text: sectionName,
                      fontsize: 11,
                      fontWeight: semiBold,
                      color: secText,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // Bottom row: Condition selector buttons
            Row(
              children: [
                _mobileCompactConditionButton(toolKey, 'Good', 'Good', Icons.check_circle_rounded, success, condition == 'Good' || condition == 'ReUsable'),
                const SizedBox(width: 6),
                _mobileCompactConditionButton(toolKey, 'Maintenance', 'Maint', Icons.build_circle_rounded, warn, condition == 'Maintenance'),
                const SizedBox(width: 6),
                _mobileCompactConditionButton(toolKey, 'Scrapped', 'Scrap', Icons.cancel_rounded, error, condition == 'Scrapped' || condition == 'Scrap'),
              ],
            ),
          ],
        ),
      );
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Scrollable tool list box (easy handling for 14-15+ tools)
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: listWidgets,
            ),
          ),
        ),
        const SizedBox(height: 6),
        // Compact Summary Footer
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: secBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(
                text: 'Total: ${tools.length} Tools',
                fontsize: 12.5,
                fontWeight: bold,
                color: priText,
              ),
              Row(
                children: [
                  _statusBadge('Good', goodCount, success),
                  const SizedBox(width: 6),
                  _statusBadge('Maint', maintCount, warn),
                  const SizedBox(width: 6),
                  _statusBadge('Scrap', scrapCount, error),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _conditionButton(String toolCode, String value, String label, IconData icon, Color color, bool isSelected) {
    return InkWell(
      onTap: () => setState(() => _toolConditions[toolCode] = value),
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? color : borderColor,
            width: isSelected ? 1.4 : 0.9,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isSelected ? color : secText),
            const SizedBox(width: 4),
            TextWidget(
              text: label,
              fontsize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? color : secText,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExecutionParamCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String label,
    required String value,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextWidget(
                  text: label.toUpperCase(),
                  fontsize: 9,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF64748B),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                TextWidget(
                  text: value,
                  fontsize: 12,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Future<void> _openDocumentUrl(String url) async {
    if (url.isEmpty) return;
    final formatted = url.startsWith('http') ? url : ApiService.formatFileUrl(url);
    try {
      final uri = Uri.parse(formatted);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {}
    try {
      final uri = Uri.parse(formatted);
      await launchUrl(uri, mode: LaunchMode.platformDefault);
    } catch (_) {
      try {
        html.window.open(formatted, '_blank');
      } catch (_) {}
    }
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

  Widget _buildSpecRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextWidget(text: label, fontsize: 11, color: secText),
        TextWidget(text: value, fontsize: 11, fontWeight: bold, color: priText),
      ],
    );
  }



  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextWidget(text: label, fontsize: bodySmall, color: secText),
          TextWidget(text: value, fontsize: bodySmall, fontWeight: bold, color: priText),
        ],
      ),
    );
  }
}

// ── HELPER WIDGET: SCROLLABLE SETUPS BOX (MAX 4 VISIBLE ROWS) ──
class _ScrollableSetupsBox extends StatefulWidget {
  final Widget child;
  final double maxHeight;
  final bool showScrollbar;

  const _ScrollableSetupsBox({
    super.key,
    required this.child,
    this.maxHeight = 340,
    this.showScrollbar = false,
  });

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
    return Container(
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      child: Scrollbar(
        controller: _controller,
        thumbVisibility: widget.showScrollbar,
        child: SingleChildScrollView(
          controller: _controller,
          physics: const AlwaysScrollableScrollPhysics(),
          child: widget.child,
        ),
      ),
    );
  }
}

