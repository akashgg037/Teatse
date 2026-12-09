import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';
import 'package:techno_cart/services/production_service.dart';
import 'package:techno_cart/models/production_model.dart';

import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/services/order_service.dart';

class ProductionSlipView extends StatefulWidget {
  const ProductionSlipView({super.key});

  @override
  State<ProductionSlipView> createState() => _ProductionSlipViewState();
}

class _ProductionSlipViewState extends State<ProductionSlipView> {
  final _operatorController = TextEditingController();
  List<MachineModel> _machines = [];
  MachineModel? _selectedMachine;
  bool _loading = true;
  bool _submitting = false;
  bool _initialized = false;
  OrderModel? _activeOrder;
  OrderItemModel? _activeItem;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      final OrderModel? order = args?['order'];
      final OrderItemModel? item = args?['item'];
      _loadMachinesAndData(item, order);
    }
  }

  @override
  void dispose() {
    _operatorController.dispose();
    super.dispose();
  }

  Future<void> _loadMachinesAndData(OrderItemModel? item, OrderModel? order) async {
    if (_initialized) return;
    
    final data = await ProductionService.getMachines();
    
    _activeOrder = order;
    _activeItem = item;

    if (_activeOrder == null) {
      final orders = await OrderService.getOrders();
      final match = orders.indexWhere((o) => o.status == 'pending' || o.status == 'in_production');
      if (match != -1) {
        _activeOrder = orders[match];
        if (_activeOrder!.items.isNotEmpty) {
          final itemMatch = _activeOrder!.items.indexWhere((i) => i.productionStatus == 'pending' || i.productionStatus == 'shop_floor');
          _activeItem = itemMatch != -1 ? _activeOrder!.items[itemMatch] : _activeOrder!.items.first;
        }
      }
    }

    setState(() {
      _machines = data.where((m) => m.isSetup).toList();
      
      // Auto-fill values
      final op = _activeItem?.assignedOperator ?? _activeOrder?.assignedOperator ?? 'Ramesh Patel';
      _operatorController.text = op;

      final machineName = _activeItem?.assignedMachine ?? _activeOrder?.assignedMachine;
      if (machineName != null && _machines.isNotEmpty) {
        final idx = _machines.indexWhere((m) => m.name.toLowerCase() == machineName.toLowerCase());
        if (idx != -1) {
          _selectedMachine = _machines[idx];
        } else {
          _selectedMachine = _machines.first;
        }
      } else if (_machines.isNotEmpty) {
        _selectedMachine = _machines.first;
      }
      
      _loading = false;
      _initialized = true;
    });
  }

  Future<void> _submit(OrderModel? order, OrderItemModel? item) async {
    // If no order was passed, we look up the fallback
    OrderModel? activeOrder = order;
    OrderItemModel? activeItem = item;

    if (activeOrder == null) {
      final orders = await OrderService.getOrders();
      final match = orders.indexWhere((o) => o.status == 'pending' || o.status == 'in_production');
      if (match != -1) {
        activeOrder = orders[match];
        if (activeOrder.items.isNotEmpty) {
          final itemMatch = activeOrder.items.indexWhere((i) => i.productionStatus == 'pending' || i.productionStatus == 'shop_floor');
          activeItem = itemMatch != -1 ? activeOrder.items[itemMatch] : activeOrder.items.first;
        }
      }
    }

    if (_operatorController.text.trim().isEmpty || _selectedMachine == null) return;
    setState(() => _submitting = true);

    await ProductionService.generateSlip(
      activeOrder?.orderId ?? 'ORD-001',
      _operatorController.text.trim(),
      _selectedMachine!.id,
    );

    if (activeOrder != null) {
      if (activeItem != null) {
        final mutableItems = List<OrderItemModel>.from(activeOrder.items);
        final idx = mutableItems.indexWhere((i) => i.name == activeItem!.name);
        if (idx != -1) {
          final existing = mutableItems[idx];
          mutableItems[idx] = existing.copyWith(
            assignedMachine: _selectedMachine!.name,
            assignedOperator: _operatorController.text.trim(),
            productionStatus: 'shop_floor',
          );
          await OrderService.updateOrder(activeOrder.copyWith(items: mutableItems));
        }
      } else {
        await OrderService.updateOrderPlanningDetails(
          orderId: activeOrder.orderId,
          step: 9,
          status: 'in_production',
          machine: _selectedMachine!.name,
          operator: _operatorController.text.trim(),
          startDate: activeOrder.targetStartDate ?? '',
          endDate: activeOrder.targetEndDate ?? '',
        );
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Production Slip & Material Issue Slip generated successfully.')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Production Slip',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 6,
      hideBackButton: false,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(text: 'Generate Production & Material Issue Slip', fontsize: headlinelittleSmall, fontWeight: bold, color: priText),
                        const SizedBox(height: 20),
                        Headingtextwidget(text1: 'Operator Name', text3: '*'),
                        const SizedBox(height: 8),
                        InputTextField(
                          controller: _operatorController,
                          hintText: 'e.g. Ramesh Patel',
                        ),
                        const SizedBox(height: 16),
                        Headingtextwidget(text1: 'Assign Machine', text3: '*'),
                        const SizedBox(height: 8),
                        if (_machines.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              border: Border.all(color: borderColor),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<MachineModel>(
                                value: _selectedMachine,
                                isExpanded: true,
                                onChanged: (val) => setState(() => _selectedMachine = val),
                                items: _machines.map((m) {
                                  return DropdownMenuItem(
                                    value: m,
                                    child: TextWidget(
                                      text: '${m.name} (${m.type})',
                                      fontsize: bodyMedium,
                                      fontWeight: normal,
                                      color: priText,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        const SizedBox(height: 28),
                        GestureDetector(
                          onTap: _submitting ? null : () => _submit(_activeOrder, _activeItem),
                          child: BttnIconWidget(
                            height: 50,
                            width: double.infinity,
                            containerColor: pri,
                            text: _submitting ? 'Generating...' : 'Generate & Issue Materials',
                            icon: Icons.assignment_turned_in_rounded,
                            txtColor: Colors.white,
                            iconColor: Colors.white,
                            fontSize: bodyMedium,
                            iconSize: 18,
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
