import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:techno_cart/models/item_requirement_model.dart';
import 'package:techno_cart/models/item_master_model.dart';
import 'package:techno_cart/models/machine_model.dart';
import 'package:techno_cart/models/tool_master_model.dart';
import 'package:techno_cart/models/inventory_model.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/models/unit_master_model.dart';
import 'package:techno_cart/services/item_requirement_service.dart';
import 'package:techno_cart/services/item_master_service.dart';
import 'package:techno_cart/services/machine_service.dart';
import 'package:techno_cart/services/tool_master_service.dart';
import 'package:techno_cart/services/inventory_service.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/services/unit_master_service.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/utils/file_picker_helper.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/utils/error_dialog.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
// ignore: avoid_web_libraries_in_flutter
import 'package:techno_cart/utils/web_stubs.dart';

class ItemRequirementMasterView extends StatefulWidget {
  const ItemRequirementMasterView({super.key});

  @override
  State<ItemRequirementMasterView> createState() => _ItemRequirementMasterViewState();
}

class _ItemRequirementMasterViewState extends State<ItemRequirementMasterView> {
  List<ItemRequirementModel> _allRequirements = [];
  List<ItemRequirementModel> _filteredRequirements = [];
  List<MachineModel> _allMachines = [];
  List<ToolMasterModel> _allTools = [];
  List<RawMaterialModel> _allMaterials = [];
  List<UnitMasterModel> _allUnits = [];
  List<ItemMasterModel> _masterItems = [];
  List<ItemMasterModel> _filteredMasterItems = [];
  List<String> _suggestedItemNames = [];

  int _selectedTab = 0; // 0: Configured Requirements, 1: All Items Master
  bool _loading = true;
  final _searchCtrl = TextEditingController();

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
    setState(() => _loading = true);
    try {
      final reqsFuture = ItemRequirementService.getItemRequirements();
      final machinesFuture = MachineService.getMachines();
      final toolsFuture = ToolMasterService.getTools();
      final materialsFuture = InventoryService.getRawMaterials();
      final unitsFuture = UnitMasterService.getUnits();
      final ordersFuture = OrderService.getOrders();
      final masterItemsFuture = ItemMasterService.getItems();

      final results = await Future.wait([
        reqsFuture,
        machinesFuture,
        toolsFuture,
        materialsFuture,
        unitsFuture,
        ordersFuture,
        masterItemsFuture,
      ]);

      final reqs = results[0] as List<ItemRequirementModel>;
      final machines = results[1] as List<MachineModel>;
      final tools = results[2] as List<ToolMasterModel>;
      final materials = results[3] as List<RawMaterialModel>;
      final units = results[4] as List<UnitMasterModel>;
      final orders = results[5] as List<OrderModel>;
      final masterItems = results[6] as List<ItemMasterModel>;

      // Extract unique item names from Item Master table and existing orders
      final Set<String> itemNamesSet = {};
      for (final m in masterItems) {
        if (m.name.isNotEmpty) itemNamesSet.add(m.name.trim());
      }
      for (final o in orders) {
        if (o.productName.isNotEmpty) itemNamesSet.add(o.productName.trim());
        for (final item in o.items) {
          final baseName = item.name.replaceAll(RegExp(r'\s+Lot#\d+.*$', caseSensitive: false), '').trim();
          if (baseName.isNotEmpty) itemNamesSet.add(baseName);
        }
      }

      if (mounted) {
        setState(() {
          _allRequirements = reqs;
          _allMachines = machines;
          _allTools = tools;
          _allMaterials = materials;
          _allUnits = units;
          _masterItems = masterItems;
          _suggestedItemNames = itemNamesSet.toList()..sort();
          _loading = false;
          _applyFilters();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load item configuration data: $e'), backgroundColor: error),
        );
      }
    }
  }

  void _applyFilters() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredRequirements = _allRequirements.where((r) {
        final matchesQuery = query.isEmpty ||
            r.itemName.toLowerCase().contains(query) ||
            r.itemCode.toLowerCase().contains(query) ||
            r.description.toLowerCase().contains(query) ||
            r.rawMaterials.any((m) => m.materialName.toLowerCase().contains(query)) ||
            r.machines.any((m) => m.machineName.toLowerCase().contains(query)) ||
            r.tools.any((t) => t.toolName.toLowerCase().contains(query) || t.toolCode.toLowerCase().contains(query));
        return matchesQuery;
      }).toList();

      _filteredMasterItems = _masterItems.where((m) {
        final matchesQuery = query.isEmpty ||
            m.name.toLowerCase().contains(query) ||
            m.itemCode.toLowerCase().contains(query) ||
            m.customerName.toLowerCase().contains(query) ||
            m.productName.toLowerCase().contains(query) ||
            m.grade.toLowerCase().contains(query);
        return matchesQuery;
      }).toList();
    });
  }

  ItemRequirementModel? _findRequirementForMasterItem(ItemMasterModel master) {
    try {
      if (master.itemCode.trim().isNotEmpty) {
        final matchByCode = _allRequirements.where(
          (r) => r.itemCode.trim().toLowerCase() == master.itemCode.trim().toLowerCase(),
        ).firstOrNull;
        if (matchByCode != null) return matchByCode;
      }
      return _allRequirements.firstWhere(
        (r) => r.itemName.trim().toLowerCase() == master.name.trim().toLowerCase() &&
               (master.itemCode.isEmpty || r.itemCode.isEmpty || r.itemCode.trim().toLowerCase() == master.itemCode.trim().toLowerCase()),
      );
    } catch (_) {
      return null;
    }
  }

  int get _configuredMasterCount => _masterItems.where((m) => _findRequirementForMasterItem(m) != null).length;
  int get _pendingMasterCount => _masterItems.where((m) => _findRequirementForMasterItem(m) == null).length;

  void _previewImage(BuildContext context, String url) {
    if (url.isEmpty) return;
    final fullUrl = url.startsWith('http') ? url : url.startsWith('http') ? url : ApiService.formatFileUrl(url);
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 850, maxHeight: 680),
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with Title and distinct Close Icon button
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.photo_library_outlined, size: 18, color: Colors.blue),
                        const SizedBox(width: 8),
                        TextWidget(
                          text: 'Drawing / Photo Preview',
                          fontsize: titleSmall,
                          fontWeight: bold,
                          color: priText,
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Open in new tab',
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          onPressed: () {
                            try {
                              html.window.open(fullUrl, '_blank');
                            } catch (_) {}
                          },
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: IconButton(
                            tooltip: 'Close (Esc)',
                            icon: const Icon(Icons.close_rounded, color: Colors.red, size: 20),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Image Container with Zoom & Pan support
              Flexible(
                child: Container(
                  width: double.infinity,
                  color: Colors.black.withOpacity(0.04),
                  padding: const EdgeInsets.all(16),
                  child: InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 4.0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        fullUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.broken_image_outlined, size: 48, color: secText.withOpacity(0.5)),
                              const SizedBox(height: 12),
                              TextWidget(
                                text: 'Failed to load drawing or image',
                                fontsize: bodyMedium,
                                color: secText,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Footer with Close Button
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
                      label: const TextWidget(text: 'Close Preview', fontsize: 12, fontWeight: bold, color: Colors.white),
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

  void _showAllSetupsDialog(BuildContext context, ItemRequirementModel req) {
    String searchQuery = '';
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final filteredSetups = req.setups.where((s) {
            final q = searchQuery.toLowerCase().trim();
            if (q.isEmpty) return true;
            return s.setupName.toLowerCase().contains(q) ||
                'setup ${s.setupNumber}'.toLowerCase().contains(q) ||
                's${s.setupNumber}'.toLowerCase().contains(q);
          }).toList();

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              width: 700,
              constraints: const BoxConstraints(maxHeight: 620),
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Dialog Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    decoration: BoxDecoration(
                      color: pri,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.layers_outlined, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(
                                text: 'Product Setups • ${req.itemName}',
                                fontsize: titleMedium,
                                fontWeight: bold,
                                color: Colors.white,
                              ),
                              const SizedBox(height: 2),
                              TextWidget(
                                text: 'Total ${req.setups.length} setups configured for this item',
                                fontsize: 12,
                                color: Colors.white70,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  // Search Bar
                  if (req.setups.length > 6)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Search setups by name or number...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          filled: true,
                          fillColor: lightBg,
                          isDense: true,
                        ),
                        onChanged: (val) {
                          setDialogState(() {
                            searchQuery = val;
                          });
                        },
                      ),
                    ),

                  // Setups List
                  Expanded(
                    child: filteredSetups.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.search_off_rounded, size: 40, color: hintColor),
                                const SizedBox(height: 8),
                                TextWidget(text: 'No setups match search query', fontsize: bodyMedium, color: secText),
                              ],
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.all(16),
                            child: ListView.separated(
                              itemCount: filteredSetups.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final s = filteredSetups[index];
                                final hasCustomName = s.setupName.isNotEmpty &&
                                    s.setupName.toLowerCase() != 'setup ${s.setupNumber}'.toLowerCase();
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: secBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: pri,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: TextWidget(
                                          text: 'Setup ${s.setupNumber}',
                                          fontsize: 12,
                                          fontWeight: bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: TextWidget(
                                          text: hasCustomName ? s.setupName : 'Setup ${s.setupNumber}',
                                          fontsize: 13,
                                          fontWeight: semiBold,
                                          color: priText,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                  ),

                  // Footer Close Button
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: lightBg,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                      border: Border(top: BorderSide(color: borderColor)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: pri,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
    );
  }

  void _showAllToolsDialog(BuildContext context, ItemRequirementModel req) {
    String searchQuery = '';
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final filteredTools = req.tools.where((t) {
            final q = searchQuery.toLowerCase().trim();
            if (q.isEmpty) return true;
            return t.toolName.toLowerCase().contains(q) ||
                t.toolCode.toLowerCase().contains(q) ||
                t.sectionName.toLowerCase().contains(q);
          }).toList();

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              width: 750,
              constraints: const BoxConstraints(maxHeight: 650),
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Dialog Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    decoration: BoxDecoration(
                      color: pri,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.handyman_rounded, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(
                                text: 'Tools Required • ${req.itemName}',
                                fontsize: titleMedium,
                                fontWeight: bold,
                                color: Colors.white,
                              ),
                              const SizedBox(height: 2),
                              TextWidget(
                                text: 'Total ${req.tools.length} tools configured for this item',
                                fontsize: 12,
                                color: Colors.white70,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  // Search Bar
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search tools by name, code or section...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        filled: true,
                        fillColor: lightBg,
                      ),
                      onChanged: (val) {
                        setDialogState(() {
                          searchQuery = val;
                        });
                      },
                    ),
                  ),

                  // Tools List
                  Expanded(
                    child: filteredTools.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.search_off_rounded, size: 40, color: hintColor),
                                const SizedBox(height: 8),
                                TextWidget(text: 'No tools match search query', fontsize: bodyMedium, color: secText),
                              ],
                            ),
                          )
                        : Builder(
                            builder: (context) {
                              // Group tools by NC Program
                              final Map<String, List<ItemToolRequirement>> progGroups = {};
                              for (final t in filteredTools) {
                                final prog = t.programFileName.trim();
                                progGroups.putIfAbsent(prog, () => []).add(t);
                              }

                              final List<Widget> listItems = [];
                              int globalIdx = 0;

                              progGroups.forEach((progName, groupTools) {
                                final bool hasProg = progName.isNotEmpty;
                                // NC Program Group Banner
                                listItems.add(
                                  Container(
                                    margin: const EdgeInsets.only(top: 8, bottom: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: hasProg ? pri.withValues(alpha: 0.08) : Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: hasProg ? pri.withValues(alpha: 0.25) : borderColor),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          hasProg ? Icons.terminal_rounded : Icons.category_rounded,
                                          size: 14,
                                          color: hasProg ? pri : secText,
                                        ),
                                        const SizedBox(width: 8),
                                        TextWidget(
                                          text: hasProg ? 'NC Program: $progName' : 'General Tools (No NC Program)',
                                          fontsize: 11,
                                          fontWeight: bold,
                                          color: hasProg ? pri : secText,
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: hasProg ? pri.withValues(alpha: 0.15) : Colors.grey.shade300,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: TextWidget(
                                            text: '${groupTools.length} ${groupTools.length == 1 ? 'tool' : 'tools'}',
                                            fontsize: 9.5,
                                            fontWeight: bold,
                                            color: hasProg ? pri : priText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );

                                for (final t in groupTools) {
                                  globalIdx++;
                                  listItems.add(
                                    Container(
                                      margin: const EdgeInsets.symmetric(vertical: 3),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: secBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          Container(
                                            width: 28,
                                            height: 28,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: pri.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: TextWidget(
                                              text: '$globalIdx',
                                              fontsize: 11,
                                              fontWeight: bold,
                                              color: pri,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          if (t.toolCode.isNotEmpty) ...[
                                            Container(
                                              width: 78,
                                              height: 28,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: pri,
                                                borderRadius: BorderRadius.circular(5),
                                              ),
                                              child: TextWidget(
                                                text: t.toolCode,
                                                fontsize: 11,
                                                fontWeight: bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                          ],
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                TextWidget(
                                                  text: t.toolName,
                                                  fontsize: bodyMedium,
                                                  fontWeight: bold,
                                                  color: priText,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                if (t.sectionName.isNotEmpty || t.programFileName.isNotEmpty) ...[
                                                  const SizedBox(height: 3),
                                                  Wrap(
                                                    spacing: 8,
                                                    children: [
                                                      if (t.sectionName.isNotEmpty)
                                                        TextWidget(
                                                          text: 'Section: ${t.sectionName}',
                                                          fontsize: 11,
                                                          color: secText,
                                                        ),
                                                      if (t.programFileName.isNotEmpty)
                                                        TextWidget(
                                                          text: 'NC: ${t.programFileName}',
                                                          fontsize: 11,
                                                          fontWeight: semiBold,
                                                          color: pri,
                                                        ),
                                                    ],
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                              if (t.size.isNotEmpty) ...[
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                                    borderRadius: BorderRadius.circular(5),
                                                    border: Border.all(color: const Color(0xFF0A2F59).withValues(alpha: 0.2)),
                                                  ),
                                                  child: TextWidget(
                                                    text: 'Size: ${t.size.trim()}',
                                                    fontsize: 11,
                                                    fontWeight: bold,
                                                    color: const Color(0xFF0A2F59),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                              ],
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: sec.withValues(alpha: 0.15),
                                                  borderRadius: BorderRadius.circular(5),
                                                  border: Border.all(color: sec),
                                                ),
                                                child: TextWidget(
                                                  text: 'Qty: ${t.quantityRequired}',
                                                  fontsize: 11.5,
                                                  fontWeight: bold,
                                                  color: priText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }
                              });

                              return ListView(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                children: listItems,
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openDocument(String url) {
    if (url.isEmpty) return;
    final fullUrl = url.startsWith('http') ? url : url.startsWith('http') ? url : ApiService.formatFileUrl(url);
    try {
      html.window.open(fullUrl, '_blank');
    } catch (_) {}
  }

  void _showRequirementDetailsDialog(BuildContext context, ItemRequirementModel req) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Container(
          width: (MediaQuery.maybeOf(context)?.size.width ?? 1200) * 0.90,
          constraints: BoxConstraints(
            maxWidth: 1200,
            maxHeight: (MediaQuery.maybeOf(context)?.size.height ?? 900) * 0.92,
          ),
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                decoration: BoxDecoration(
                  color: pri,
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
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.rule_folder_outlined, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(
                            text: req.itemName,
                            fontsize: titleMedium,
                            fontWeight: bold,
                            color: Colors.white,
                          ),
                          const SizedBox(height: 2),
                          TextWidget(
                            text: 'Code: ${req.itemCode.isNotEmpty ? req.itemCode : "NA"}  |  Description: ${req.description.isNotEmpty ? req.description : "NA"}',
                            fontsize: 12,
                            color: Colors.white70,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),

              // Body content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Raw Materials Section
                      TextWidget(text: 'Raw Materials Required (${req.rawMaterials.length})', fontsize: bodyMedium, fontWeight: bold, color: priText),
                      const SizedBox(height: 8),
                      if (req.rawMaterials.isEmpty)
                        TextWidget(text: 'No raw materials configured', fontsize: bodySmall, color: hintColor)
                      else
                        ...req.rawMaterials.map((m) {
                          final cutStr = m.cutLength > 0 ? ' • Cut: ${m.cutLength}${m.unitOfMeasure}' : '';
                          final gradeStr = m.grade.isNotEmpty ? ' (${m.grade})' : '';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: secBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.category_outlined, size: 16, color: pri),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextWidget(
                                    text: '${m.materialName}$gradeStr$cutStr (${m.quantityPerPiece} ${m.unit}/pc)',
                                    fontsize: bodyMedium,
                                    fontWeight: semiBold,
                                    color: priText,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      const SizedBox(height: 18),

                      // Machines Section
                      TextWidget(text: 'Machines Required (${req.machines.length})', fontsize: bodyMedium, fontWeight: bold, color: priText),
                      const SizedBox(height: 8),
                      if (req.machines.isEmpty)
                        TextWidget(text: 'Any available machine', fontsize: bodySmall, color: hintColor)
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: req.machines.map((m) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: pri.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: pri.withValues(alpha: 0.2)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.precision_manufacturing_rounded, size: 14, color: pri),
                                  const SizedBox(width: 6),
                                  TextWidget(text: m.machineName, fontsize: 12, fontWeight: bold, color: pri),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      // Setups Section
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextWidget(text: 'Product Setups (${req.setups.length})', fontsize: bodyMedium, fontWeight: bold, color: priText),
                          if (req.setups.length > 5)
                            TextButton.icon(
                              onPressed: () => _showAllSetupsDialog(context, req),
                              icon: const Icon(Icons.open_in_new_rounded, size: 14),
                              label: const Text('View All Setups', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              style: TextButton.styleFrom(foregroundColor: const Color(0xFF0A2F59)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (req.setups.isEmpty)
                        TextWidget(text: 'No product setups defined', fontsize: bodySmall, color: hintColor)
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: req.setups.map((s) {
                            final hasCustomName = s.setupName.isNotEmpty &&
                                s.setupName.toLowerCase() != 'setup ${s.setupNumber}'.toLowerCase();
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: pri.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: pri.withValues(alpha: 0.25)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: pri,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: TextWidget(
                                      text: 'Setup ${s.setupNumber}',
                                      fontsize: 10,
                                      fontWeight: bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  if (hasCustomName) ...[
                                    const SizedBox(width: 8),
                                    TextWidget(text: s.setupName, fontsize: 12, fontWeight: bold, color: priText),
                                  ],
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 18),

                      // Tools Section
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextWidget(text: 'Tools Required (${req.tools.length})', fontsize: bodyMedium, fontWeight: bold, color: priText),
                          if (req.tools.length > 4)
                            TextButton.icon(
                              onPressed: () => _showAllToolsDialog(context, req),
                              icon: const Icon(Icons.open_in_new_rounded, size: 14),
                              label: const Text('Open Searchable Tool Table', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              style: TextButton.styleFrom(foregroundColor: pri),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (req.tools.isEmpty)
                        TextWidget(text: 'No specific tools', fontsize: bodySmall, color: hintColor)
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: req.tools.map((t) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: pri.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: pri.withValues(alpha: 0.2)),
                              ),
                              child: TextWidget(
                                text: () {
                                  final sec = t.sectionName.isNotEmpty ? ' (${t.sectionName})' : '';
                                  final nc = t.programFileName.isNotEmpty ? ' [NC: ${t.programFileName}]' : '';
                                  return '[${t.toolCode}] ${t.toolName} × ${t.quantityRequired}$sec$nc';
                                }(),
                                fontsize: 11,
                                fontWeight: bold,
                                color: pri,
                              ),
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 18),

                      // Technical Documents & Drawings Bar
                      if (req.documents.isNotEmpty || req.photos.isNotEmpty) ...[
                        TextWidget(text: 'Drawings & Attachments', fontsize: bodyMedium, fontWeight: bold, color: priText),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: secBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (req.photos.isNotEmpty) ...[
                                Row(
                                  children: [
                                    Icon(Icons.photo_library_outlined, size: 16, color: pri),
                                    const SizedBox(width: 8),
                                    TextWidget(text: 'Photos & Drawings (${req.photos.length}):', fontsize: 12, fontWeight: bold, color: priText),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: req.photos.map((p) => GestureDetector(
                                    onTap: () => _previewImage(context, p),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: pri.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: pri.withValues(alpha: 0.3)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.image_outlined, size: 12, color: pri),
                                          const SizedBox(width: 4),
                                          TextWidget(text: 'View Image', fontsize: 11, fontWeight: bold, color: pri),
                                        ],
                                      ),
                                    ),
                                  )).toList(),
                                ),
                              ],
                              if (req.documents.isNotEmpty) ...[
                                if (req.photos.isNotEmpty) const Divider(height: 16),
                                Row(
                                  children: [
                                    const Icon(Icons.picture_as_pdf_outlined, size: 16, color: Colors.red),
                                    const SizedBox(width: 8),
                                    TextWidget(text: 'PDF Documents (${req.documents.length}):', fontsize: 12, fontWeight: bold, color: priText),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: req.documents.map((d) => GestureDetector(
                                    onTap: () => _openDocument(d.url),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.red.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.picture_as_pdf_rounded, size: 12, color: Colors.red),
                                          const SizedBox(width: 4),
                                          TextWidget(
                                            text: d.name.isNotEmpty ? d.name : 'Open PDF',
                                            fontsize: 11,
                                            fontWeight: bold,
                                            color: Colors.red.shade800,
                                          ),
                                        ],
                                      ),
                                    ),
                                  )).toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Footer
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        setState(() {
                          _selectedTab = 0;
                        });
                      },
                      icon: const Icon(Icons.tab_rounded, size: 16),
                      label: const Text('Go to Configured List Tab', style: TextStyle(fontWeight: FontWeight.bold)),
                      style: TextButton.styleFrom(foregroundColor: secText),
                    ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _showAddEditModal(existing: req);
                          },
                          icon: Icon(Icons.edit_outlined, size: 16, color: pri),
                          label: Text('Edit Recipe', style: TextStyle(fontWeight: FontWeight.bold, color: pri)),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: pri),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
                          label: const Text('Close', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: pri,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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

  double _calculateMaterialWeightPerMeter(RawMaterialModel mat) {
    final sizeStr = '${mat.size} ${mat.dimension ?? ''} ${mat.name}'.toLowerCase();

    // Check for flat / rectangular bar: e.g. "32 mm w x 16 mm thk" or "32x16" or "32 x 16"
    final rectMatch = RegExp(r'(\d+(?:\.\d+)?)\s*(?:mm)?\s*(?:w|width)?\s*(?:x|\*)\s*(\d+(?:\.\d+)?)\s*(?:mm)?\s*(?:thk|t|thickness)?').firstMatch(sizeStr);
    if (rectMatch != null) {
      final w = double.tryParse(rectMatch.group(1) ?? '') ?? 0.0;
      final t = double.tryParse(rectMatch.group(2) ?? '') ?? 0.0;
      if (w > 0 && t > 0) {
        return (w * t * 7.85) / 1000.0; // standard steel flat bar kg/m
      }
    }

    // Check for round bar: e.g. "32 mm" or "dia 32" or "32mm round"
    final roundMatch = RegExp(r'(?:dia|ø|round)?\s*(\d+(?:\.\d+)?)\s*(?:mm|dia|ø)?').firstMatch(sizeStr);
    if (roundMatch != null) {
      final d = double.tryParse(roundMatch.group(1) ?? '') ?? 0.0;
      if (d > 0) {
        return (d * d) / 162.0; // standard round bar formula kg/m
      }
    }

    return 1.0;
  }

  // ─── ADD / EDIT MODAL ───────────────────────────────────────────────────
  void _showAddEditModal({ItemRequirementModel? existing, ItemMasterModel? prefillMasterItem, bool isNew = false}) {
    final formKey = GlobalKey<FormState>();
    final isEditing = existing != null;

    final itemNameCtrl = TextEditingController(
      text: existing?.itemName ?? prefillMasterItem?.name ?? '',
    );
    final itemCodeCtrl = TextEditingController(
      text: existing?.itemCode ?? prefillMasterItem?.itemCode ?? '',
    );
    final descCtrl = TextEditingController(
      text: existing?.description ?? prefillMasterItem?.productName ?? '',
    );
    final hrcCtrl = TextEditingController(
      text: existing?.hrcRequirement ?? prefillMasterItem?.hrcRequirement ?? '',
    );
    final notesCtrl = TextEditingController(
      text: existing?.notes ?? prefillMasterItem?.notes ?? '',
    );
    final runsPerPieceCtrl = TextEditingController(
      text: (existing?.runsPerPiece ?? 1).toString(),
    );

    // Raw Material inputs (primary raw material)
    String? selectedMaterialId = existing?.rawMaterials.isNotEmpty == true ? existing!.rawMaterials.first.materialId : null;
    String selectedMaterialName = existing?.rawMaterials.isNotEmpty == true
        ? existing!.rawMaterials.first.materialName
        : (prefillMasterItem?.grade.isNotEmpty == true ? prefillMasterItem!.grade : '');
    final cutLengthCtrl = TextEditingController(
      text: existing?.rawMaterials.isNotEmpty == true && existing!.rawMaterials.first.cutLength > 0
          ? existing.rawMaterials.first.cutLength.toString()
          : '0',
    );
    final qtyPerPieceCtrl = TextEditingController(
      text: existing?.rawMaterials.isNotEmpty == true && existing!.rawMaterials.first.quantityPerPiece > 0
          ? existing.rawMaterials.first.quantityPerPiece.toString()
          : '1',
    );
    String selectedUnit = existing?.rawMaterials.isNotEmpty == true && existing!.rawMaterials.first.unit.isNotEmpty
        ? existing.rawMaterials.first.unit
        : 'Kg';
    String selectedMeasureUnit = existing?.rawMaterials.isNotEmpty == true && existing!.rawMaterials.first.unitOfMeasure.isNotEmpty
        ? existing.rawMaterials.first.unitOfMeasure
        : 'in';

    // Selected Machines list
    List<String> selectedMachineNames = existing?.machines.map((m) => m.machineName).toList() ?? [];

    // Selected Tools list: Map of code -> {id, code, name, size, type, qty, sectionName, programFileName}
    List<Map<String, dynamic>> selectedTools = (existing?.tools ?? [])
        .map<Map<String, dynamic>>((t) => <String, dynamic>{
              'id': '',
              'code': t.toolCode,
              'name': t.toolName,
              'size': t.size,
              'qty': t.quantityRequired,
              'sectionName': t.sectionName,
              'programFileName': t.programFileName,
            })
        .toList();

    // Selected Setups list: Map of {setupNumber, setupName}
    List<Map<String, dynamic>> selectedSetups = (existing?.setups ?? [])
        .map<Map<String, dynamic>>((s) => <String, dynamic>{
              'setupNumber': s.setupNumber,
              'setupName': s.setupName.toLowerCase() == 'setup ${s.setupNumber}'.toLowerCase() ? '' : s.setupName,
            })
        .toList();

    // Photos & PDF Documents lists
    List<String> uploadedPhotos = List<String>.from(
      existing?.photos ??
          (existing?.photo.isNotEmpty == true
              ? [existing!.photo]
              : (prefillMasterItem?.photos.isNotEmpty == true
                  ? prefillMasterItem!.photos
                  : (prefillMasterItem?.photo.isNotEmpty == true ? [prefillMasterItem!.photo] : []))),
    );
    List<ItemRequirementDocument> uploadedDocs = List<ItemRequirementDocument>.from(
      existing?.documents ??
          (prefillMasterItem?.documents
                  .map((d) => ItemRequirementDocument(name: d.name, url: d.url))
                  .toList() ??
              []),
    );
    bool uploadingPhoto = false;
    bool uploadingDoc = false;

    bool saving = false;

    bool isNewItemMode = false;
    final newItemNameCtrl = TextEditingController(
      text: existing?.itemName ?? prefillMasterItem?.name ?? '',
    );

    bool showMachinePicker = false;
    String machineSearchQuery = '';
    bool showToolPicker = false;
    String toolSearchQuery = '';
    String defaultToolProgramName = existing?.programFileName ?? '';
    String defaultToolSectionName = '';

    // Ensure tools are fresh from Tool Master
    if (_allTools.isEmpty) {
      ToolMasterService.getTools().then((tList) {
        if (tList.isNotEmpty) {
          _allTools = tList;
        }
      });
    }

    debugPrint('═══════════════════════════════════════════════════════════════');
    debugPrint('📌 [ItemRequirementMaster] Modal Opened: ${isEditing ? "EDIT RECIPE" : "NEW RECIPE"}');
    debugPrint('   Item: ${existing?.itemName ?? prefillMasterItem?.name ?? "New"}');
    debugPrint('   Pre-loaded Tools (${selectedTools.length}):');
    for (int i = 0; i < selectedTools.length; i++) {
      debugPrint('     #${i + 1} Code: "${selectedTools[i]['code']}" | Name: "${selectedTools[i]['name']}" | Qty: ${selectedTools[i]['qty']} | Sec: "${selectedTools[i]['sectionName']}"');
    }
    debugPrint('   Tool Master Total Available Tools: ${_allTools.length}');
    debugPrint('═══════════════════════════════════════════════════════════════');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: priBg,
          elevation: 16,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                Container(
            width: (MediaQuery.maybeOf(context)?.size.width ?? 1200) * 0.90,
            constraints: BoxConstraints(
              maxWidth: 1200,
              maxHeight: (MediaQuery.maybeOf(context)?.size.height ?? 900) * 0.92,
            ),
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  // Title Bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: pri.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.rule_folder_outlined, color: pri, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(
                                text: isEditing ? 'Edit Item Configuration' : 'Predefine Item Requirements',
                                fontsize: titleMedium,
                                fontWeight: bold,
                                color: priText,
                              ),
                              TextWidget(
                                text: 'Define BOM recipe, raw material, machines, tools & drawings',
                                fontsize: bodySmall,
                                color: secText,
                              ),
                            ],
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 12),

                  // ── SECTION 1: ITEM IDENTIFICATION ───────────────────────────
                  TextWidget(text: 'Item Identification', fontsize: bodySmall, fontWeight: bold, color: secText),
                  const SizedBox(height: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isEditing || prefillMasterItem != null) ...[
                        // Prefilled or Editing Item Banner (Read-only / Locked)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: pri.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: pri.withValues(alpha: 0.2)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: pri,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.inventory_2_rounded, size: 20, color: Colors.white),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextWidget(
                                            text: isEditing ? existing.itemName : prefillMasterItem!.name,
                                            fontsize: bodyLarge,
                                            fontWeight: bold,
                                            color: priText,
                                          ),
                                        ),
                                        if (isEditing)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.shade200,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.lock_outline_rounded, size: 12, color: Colors.grey.shade700),
                                                const SizedBox(width: 4),
                                                TextWidget(text: 'Locked', fontsize: 10, fontWeight: bold, color: Colors.grey.shade700),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    TextWidget(
                                      text: isEditing
                                          ? 'Code: ${existing.itemCode.isNotEmpty ? existing.itemCode : (prefillMasterItem?.itemCode ?? "-")}  |  HRC: ${existing.hrcRequirement.isNotEmpty ? existing.hrcRequirement : "-"}'
                                          : 'Code: ${prefillMasterItem!.itemCode.isNotEmpty ? prefillMasterItem.itemCode : "-"}  |  Grade: ${prefillMasterItem.grade.isNotEmpty ? prefillMasterItem.grade : "-"}  |  Customer: ${prefillMasterItem.customerName.isNotEmpty ? prefillMasterItem.customerName : "-"}',
                                      fontsize: 11,
                                      color: secText,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        const Headingtextwidget(
                          text1: 'Select Item from Master',
                          text3: '*',
                        ),
                      const SizedBox(height: 6),
                      Autocomplete<ItemMasterModel>(
                          initialValue: TextEditingValue(text: itemNameCtrl.text),
                          displayStringForOption: (ItemMasterModel item) => item.name,
                          optionsBuilder: (TextEditingValue textEditingValue) {
                            if (textEditingValue.text.isEmpty) {
                              return _masterItems;
                            }
                            final q = textEditingValue.text.toLowerCase();
                            return _masterItems.where((m) =>
                                m.name.toLowerCase().contains(q) ||
                                m.itemCode.toLowerCase().contains(q) ||
                                m.projectName.toLowerCase().contains(q) ||
                                m.productName.toLowerCase().contains(q));
                          },
                          optionsViewBuilder: (BuildContext context, AutocompleteOnSelected<ItemMasterModel> onSelected, Iterable<ItemMasterModel> options) {
                            return Align(
                              alignment: Alignment.topLeft,
                              child: Material(
                                elevation: 6.0,
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  width: 440,
                                  constraints: const BoxConstraints(maxHeight: 280),
                                  decoration: BoxDecoration(
                                    color: priBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: ListView(
                                    padding: EdgeInsets.zero,
                                    shrinkWrap: true,
                                    children: [
                                      ...options.map((ItemMasterModel masterItem) {
                                        final hasCode = masterItem.itemCode.isNotEmpty;
                                        final hasCustomer = masterItem.customerName.isNotEmpty;
                                        final proj = masterItem.projectName.isNotEmpty
                                            ? masterItem.projectName
                                            : (masterItem.productName.isNotEmpty && masterItem.productName != masterItem.name ? masterItem.productName : '');
                                        return InkWell(
                                          onTap: () => onSelected(masterItem),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                            decoration: BoxDecoration(
                                              border: Border(bottom: BorderSide(color: borderColor.withOpacity(0.4))),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(Icons.inventory_2_outlined, size: 16, color: secText),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      TextWidget(
                                                        text: masterItem.name,
                                                        fontsize: bodyMedium,
                                                        fontWeight: bold,
                                                        color: priText,
                                                      ),
                                                      if (proj.isNotEmpty || hasCode || hasCustomer)
                                                        TextWidget(
                                                          text: [
                                                            if (proj.isNotEmpty) proj,
                                                            if (hasCode) 'Code: ${masterItem.itemCode}',
                                                            if (hasCustomer) masterItem.customerName,
                                                          ].join('  •  '),
                                                          fontsize: 11,
                                                          color: secText,
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                          onSelected: (ItemMasterModel selection) {
                            setModalState(() {
                              isNewItemMode = false;
                              itemNameCtrl.text = selection.name;
                              newItemNameCtrl.text = selection.name;
                              itemCodeCtrl.text = selection.itemCode;
                              final proj = selection.projectName.isNotEmpty ? selection.projectName : selection.productName;
                              if (proj.isNotEmpty) {
                                descCtrl.text = proj;
                              }
                              if (selection.hrcRequirement.isNotEmpty && hrcCtrl.text.isEmpty) {
                                hrcCtrl.text = selection.hrcRequirement;
                              }
                              if (selection.grade.isNotEmpty && selectedMaterialId == null) {
                                final matchedMat = _allMaterials.firstWhere(
                                  (m) => (m.grade ?? '').toLowerCase() == selection.grade.toLowerCase() ||
                                         m.name.toLowerCase().contains(selection.grade.toLowerCase()),
                                  orElse: () => const RawMaterialModel(id: '', name: '', unit: '', availableQty: 0, minStockLevel: 0),
                                );
                                if (matchedMat.id.isNotEmpty) {
                                  selectedMaterialId = matchedMat.id;
                                  selectedMaterialName = matchedMat.name;
                                  if (matchedMat.unit.isNotEmpty) selectedUnit = matchedMat.unit;
                                }
                              }
                              if (uploadedPhotos.isEmpty && selection.photos.isNotEmpty) {
                                uploadedPhotos.addAll(selection.photos);
                              }
                              if (uploadedDocs.isEmpty && selection.documents.isNotEmpty) {
                                uploadedDocs.addAll(selection.documents.map((d) => ItemRequirementDocument(name: d.name, url: d.url)));
                              }
                            });
                          },
                          fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                            if (controller.text.isEmpty && itemNameCtrl.text.isNotEmpty && !isNewItemMode) {
                              controller.text = itemNameCtrl.text;
                            }
                            controller.addListener(() {
                              if (!isNewItemMode) {
                                itemNameCtrl.text = controller.text;
                              }
                            });
                            return TextFormField(
                              controller: controller,
                              focusNode: focusNode,
                              style: TextStyle(fontSize: bodyMedium, color: priText),
                              decoration: InputDecoration(
                                hintText: 'Search or select existing item...',
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                suffixIcon: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (controller.text.isNotEmpty)
                                      IconButton(
                                        icon: const Icon(Icons.clear_rounded, size: 18, color: Colors.grey),
                                        onPressed: () {
                                          controller.clear();
                                          setModalState(() {
                                            itemNameCtrl.clear();
                                            newItemNameCtrl.clear();
                                            itemCodeCtrl.clear();
                                          });
                                        },
                                      ),
                                    const SizedBox(width: 4),
                                  ],
                                ),
                              ),
                              validator: (val) {
                                if ((val == null || val.trim().isEmpty) && itemNameCtrl.text.trim().isEmpty) {
                                  return 'Please select an item from Master';
                                }
                                return null;
                              },
                            );
                          },
                        ),
                        if (itemCodeCtrl.text.isNotEmpty || descCtrl.text.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: pri.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: pri.withValues(alpha: 0.2)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle_outline_rounded, size: 14, color: pri),
                                const SizedBox(width: 6),
                                TextWidget(
                                  text: [
                                    if (itemCodeCtrl.text.isNotEmpty) 'Item Code: ${itemCodeCtrl.text}',
                                    if (descCtrl.text.isNotEmpty) 'Project: ${descCtrl.text}',
                                  ].join('  •  '),
                                  fontsize: 11,
                                  fontWeight: bold,
                                  color: pri,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ── SECTION 2: PRODUCTION RUNS ─────────────────────────────────
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Headingtextwidget(text1: 'Item Qty (Nos)', text3: '*'),
                      const SizedBox(height: 6),
                      InputTextField(
                        controller: runsPerPieceCtrl,
                        hintText: 'e.g. 1',
                        keyboardType: TextInputType.number,
                        isValidatorEnable: true,
                        onChanged: (_) => setModalState(() {}),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) return 'Required';
                          final parsed = int.tryParse(val.trim());
                          if (parsed == null || parsed < 1) return 'Min 1';
                          return null;
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ── SECTION 3: RAW MATERIAL REQUIREMENTS ──────────────────────
                  TextWidget(text: 'Raw Material Requirements', fontsize: bodySmall, fontWeight: bold, color: secText),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: secBg.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Headingtextwidget(text1: 'Select Raw Material', text3: '*'),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: priBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              hint: Text('Choose Raw Material', style: TextStyle(fontSize: bodySmall, color: hintColor)),
                              value: selectedMaterialId,
                              items: _allMaterials.map((m) {
                                final gradeText = m.grade?.isNotEmpty == true ? ' (${m.grade})' : '';
                                final sizeText = m.size.isNotEmpty ? ' [${m.size}]' : '';
                                return DropdownMenuItem(
                                  value: m.id,
                                  child: Text(
                                    '${m.name}$gradeText$sizeText',
                                    style: TextStyle(fontSize: bodySmall, color: priText),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  final match = _allMaterials.firstWhere((m) => m.id == val);
                                  setModalState(() {
                                    selectedMaterialId = val;
                                    selectedMaterialName = match.name;
                                    if (match.unit.isNotEmpty) selectedUnit = match.unit;
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Headingtextwidget(text1: 'Cut Length per Piece'),
                                  const SizedBox(height: 6),
                                  InputTextField(
                                    controller: cutLengthCtrl,
                                    hintText: 'e.g. 1',
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    onChanged: (_) => setModalState(() {}),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Headingtextwidget(text1: 'Length / Measure Unit'),
                                  const SizedBox(height: 6),
                                  Builder(
                                    builder: (context) {
                                      final unitOptions = <String>['in', 'mm', 'm', 'ft', 'cm'];
                                      final currentVal = unitOptions.contains(selectedMeasureUnit)
                                          ? selectedMeasureUnit
                                          : (unitOptions.isNotEmpty ? unitOptions.first : 'in');

                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                        decoration: BoxDecoration(
                                          color: priBg,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: borderColor),
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            isExpanded: true,
                                            value: currentVal,
                                            items: unitOptions.map((u) {
                                              return DropdownMenuItem(
                                                value: u,
                                                child: Text(u, style: TextStyle(fontSize: bodySmall, color: priText)),
                                              );
                                            }).toList(),
                                            onChanged: (val) {
                                              if (val != null) {
                                                setModalState(() => selectedMeasureUnit = val);
                                              }
                                            },
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Headingtextwidget(text1: 'Material Qty / Piece'),
                                  const SizedBox(height: 6),
                                  InputTextField(
                                    controller: qtyPerPieceCtrl,
                                    hintText: 'e.g. 1.0',
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    onChanged: (_) => setModalState(() {}),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // ── LIVE MATERIAL REQUIREMENT CALCULATION BOX ──────────────
                        Builder(
                          builder: (context) {
                            final cutLen = double.tryParse(cutLengthCtrl.text.trim()) ?? 0.0;
                            final qtyPcs = double.tryParse(qtyPerPieceCtrl.text.trim()) ?? 1.0;
                            final itemQtyNos = int.tryParse(runsPerPieceCtrl.text.trim()) ?? 1;

                            if (selectedMaterialId == null || (cutLen <= 0 && qtyPcs <= 0)) {
                              return const SizedBox.shrink();
                            }

                            final mat = _allMaterials.firstWhere(
                              (m) => m.id == selectedMaterialId,
                              orElse: () => RawMaterialModel(id: '', name: selectedMaterialName, unit: selectedUnit, availableQty: 0, minStockLevel: 0),
                            );

                            // Convert cut length to meters & feet
                            double cutLenMeters = 0.0;
                            final unitLower = selectedMeasureUnit.trim().toLowerCase();
                            if (unitLower == 'mm') {
                              cutLenMeters = cutLen / 1000.0;
                            } else if (unitLower == 'cm') {
                              cutLenMeters = cutLen / 100.0;
                            } else if (unitLower == 'in' || unitLower == 'inch') {
                              cutLenMeters = cutLen * 0.0254;
                            } else if (unitLower == 'ft' || unitLower == 'feet') {
                              cutLenMeters = cutLen * 0.3048;
                            } else if (unitLower == 'm' || unitLower == 'meter') {
                              cutLenMeters = cutLen;
                            } else {
                              cutLenMeters = cutLen;
                            }

                            final cutLenFeet = cutLenMeters * 3.28084;
                            final totalCutLenSelectedUnit = cutLen * qtyPcs * itemQtyNos;

                            // Calculate weight per piece & batch weight
                            final weightPerMeter = _calculateMaterialWeightPerMeter(mat);
                            final weightPerPieceKg = cutLen > 0 ? (cutLenMeters * weightPerMeter * qtyPcs) : qtyPcs;
                            final totalWeightKg = weightPerPieceKg * itemQtyNos;

                            final matUnitLower = mat.unit.toLowerCase();
                            String weightPerPieceStr;
                            String totalWeightStr;
                            if (matUnitLower == 'mt' || matUnitLower.contains('ton')) {
                              weightPerPieceStr = '${(weightPerPieceKg / 1000.0).toStringAsFixed(4)} MT';
                              totalWeightStr = '${(totalWeightKg / 1000.0).toStringAsFixed(4)} MT';
                            } else if (matUnitLower == 'kg' || matUnitLower == 'kgs') {
                              weightPerPieceStr = '${weightPerPieceKg.toStringAsFixed(3)} Kgs';
                              totalWeightStr = '${totalWeightKg.toStringAsFixed(3)} Kgs';
                            } else {
                              weightPerPieceStr = '${weightPerPieceKg.toStringAsFixed(2)} ${mat.unit}';
                              totalWeightStr = '${totalWeightKg.toStringAsFixed(2)} ${mat.unit}';
                            }

                            return Container(
                              margin: const EdgeInsets.only(top: 14),
                              padding: const EdgeInsets.all(14),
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
                                      Icon(Icons.calculate_outlined, size: 16, color: pri),
                                      const SizedBox(width: 6),
                                      TextWidget(
                                        text: 'Raw Material Calculation Details',
                                        fontsize: 12,
                                        fontWeight: bold,
                                        color: priText,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  const Divider(height: 1),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      if (cutLen > 0) ...[
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              TextWidget(text: 'Cut Length / Piece', fontsize: 10, color: secText),
                                              const SizedBox(height: 2),
                                              TextWidget(
                                                text: '$cutLen $selectedMeasureUnit (~${cutLenMeters.toStringAsFixed(3)}m / ${cutLenFeet.toStringAsFixed(2)}ft)',
                                                fontsize: 11,
                                                fontWeight: bold,
                                                color: priText,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(height: 28, width: 1, color: borderColor, margin: const EdgeInsets.symmetric(horizontal: 8)),
                                      ],
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            TextWidget(text: 'Material Weight / Pc', fontsize: 10, color: secText),
                                            const SizedBox(height: 2),
                                            TextWidget(
                                              text: weightPerPieceStr,
                                              fontsize: 11,
                                              fontWeight: bold,
                                              color: pri,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(height: 28, width: 1, color: borderColor, margin: const EdgeInsets.symmetric(horizontal: 8)),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            TextWidget(
                                              text: 'Total Requirement ($itemQtyNos Nos)',
                                              fontsize: 10,
                                              color: secText,
                                            ),
                                            const SizedBox(height: 2),
                                            TextWidget(
                                              text: cutLen > 0
                                                  ? '$totalWeightStr (${totalCutLenSelectedUnit.toStringAsFixed(1)} $selectedMeasureUnit)'
                                                  : totalWeightStr,
                                              fontsize: 11,
                                              fontWeight: bold,
                                              color: ter,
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── SECTION 4: MACHINES REQUIRED ────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          TextWidget(text: 'Machines Required', fontsize: bodySmall, fontWeight: bold, color: secText),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0A2F59).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: TextWidget(
                              text: '${selectedMachineNames.length} ${selectedMachineNames.length == 1 ? "machine" : "machines"}',
                              fontsize: 10,
                              fontWeight: bold,
                              color: const Color(0xFF0A2F59),
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setModalState(() {
                            showMachinePicker = !showMachinePicker;
                          });
                        },
                        icon: Icon(showMachinePicker ? Icons.keyboard_arrow_up_rounded : Icons.add_circle_outline_rounded, size: 16),
                        label: Text(showMachinePicker ? 'Close Machine Selector' : '+ Add / Browse Machines'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 2. INLINE MULTI-MACHINE PICKER DRAWER
                  if (showMachinePicker) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: secBg,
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
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextWidget(text: 'Select Machines from Machine Master', fontsize: bodySmall, fontWeight: bold, color: const Color(0xFF0A2F59)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A2F59).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: TextWidget(
                                  text: '${selectedMachineNames.length} Selected',
                                  fontsize: 11,
                                  fontWeight: bold,
                                  color: const Color(0xFF0A2F59),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Search Bar
                          TextField(
                            decoration: InputDecoration(
                              hintText: 'Search machines by name or code...',
                              prefixIcon: const Icon(Icons.search, size: 18),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            onChanged: (val) {
                              setModalState(() {
                                machineSearchQuery = val.trim();
                              });
                            },
                          ),
                          const SizedBox(height: 8),

                          // Scrollable Machines List
                          SizedBox(
                            height: 200,
                            child: Builder(builder: (c) {
                              final filteredMachines = _allMachines.where((m) {
                                if (machineSearchQuery.isEmpty) return true;
                                final q = machineSearchQuery.toLowerCase();
                                return m.name.toLowerCase().contains(q) || m.code.toLowerCase().contains(q);
                              }).toList();

                              if (filteredMachines.isEmpty) {
                                return Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: TextWidget(
                                      text: _allMachines.isEmpty ? 'No machines registered in Machine Master.' : 'No machines match your search.',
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
                                  itemCount: filteredMachines.length,
                                  separatorBuilder: (_, __) => const Divider(height: 1),
                                  itemBuilder: (context, index) {
                                    final m = filteredMachines[index];
                                    final isSelected = selectedMachineNames.contains(m.name);

                                    void toggle() {
                                      setModalState(() {
                                        if (isSelected) {
                                          selectedMachineNames.remove(m.name);
                                        } else {
                                          selectedMachineNames.add(m.name);
                                        }
                                      });
                                    }

                                    return Material(
                                      color: isSelected ? const Color(0xFF0A2F59).withValues(alpha: 0.08) : Colors.transparent,
                                      child: InkWell(
                                        onTap: toggle,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Row(
                                                  children: [
                                                    if (m.code.isNotEmpty) ...[
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                                          borderRadius: BorderRadius.circular(4),
                                                        ),
                                                        child: Text(
                                                          m.code,
                                                          style: const TextStyle(
                                                            fontSize: 11,
                                                            fontWeight: FontWeight.bold,
                                                            color: Color(0xFF0A2F59),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                    ],
                                                    Expanded(
                                                      child: TextWidget(
                                                        text: m.name,
                                                        fontsize: bodySmall,
                                                        fontWeight: isSelected ? bold : semiBold,
                                                        color: isSelected ? const Color(0xFF0A2F59) : priText,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Checkbox(
                                                value: isSelected,
                                                activeColor: pri,
                                                checkColor: Colors.white,
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                                onChanged: (_) => toggle(),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            }),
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
                                setModalState(() {
                                  showMachinePicker = false;
                                });
                              },
                              child: const Text('Done Selecting'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),

                  // 3. Selected Machines List / Table
                  if (selectedMachineNames.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: secBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Center(
                        child: TextWidget(
                          text: 'No machines allocated yet. Click "+ Add / Browse Machines" above to allocate required machines.',
                          fontsize: bodySmall,
                          color: hintColor,
                        ),
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Fixed Table Header
                        Container(
                          decoration: BoxDecoration(
                            color: secBg,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                            border: Border.all(color: borderColor),
                          ),
                          child: Table(
                            columnWidths: const {
                              0: FixedColumnWidth(36),
                              1: FlexColumnWidth(3.0),
                              2: FixedColumnWidth(48),
                            },
                            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                            children: [
                              TableRow(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                    child: TextWidget(text: '#', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                                    child: TextWidget(text: 'Machine Name & Code', fontsize: 11, fontWeight: bold, color: secText),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                    child: TextWidget(text: 'Action', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Scrollable Rows Container (shows ~4 rows, scrolls for more)
                        Container(
                          constraints: const BoxConstraints(maxHeight: 180),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
                            border: Border(
                              left: BorderSide(color: borderColor),
                              right: BorderSide(color: borderColor),
                              bottom: BorderSide(color: borderColor),
                            ),
                          ),
                          child: Scrollbar(
                            thumbVisibility: selectedMachineNames.length > 4,
                            child: SingleChildScrollView(
                              child: Table(
                                columnWidths: const {
                                  0: FixedColumnWidth(36),
                                  1: FlexColumnWidth(3.0),
                                  2: FixedColumnWidth(48),
                                },
                                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                                children: [
                                  ...selectedMachineNames.asMap().entries.map((entry) {
                                    final index = entry.key;
                                    final mName = entry.value;
                                    final mObj = _allMachines.firstWhere(
                                      (m) => m.name.toLowerCase().trim() == mName.toLowerCase().trim(),
                                      orElse: () => MachineModel(code: '', name: mName, status: ''),
                                    );

                                    return TableRow(
                                      decoration: BoxDecoration(
                                        border: Border(bottom: BorderSide(color: borderColor.withValues(alpha: 0.5))),
                                      ),
                                      children: [
                                        // 0. S.No
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                          child: TextWidget(
                                            text: '${index + 1}',
                                            fontsize: 11,
                                            fontWeight: bold,
                                            color: secText,
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                        // 1. Machine Name & Code
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                                          child: Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(5),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: const Icon(Icons.precision_manufacturing_outlined, size: 13, color: Color(0xFF0A2F59)),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    TextWidget(
                                                      text: mName,
                                                      fontsize: bodySmall,
                                                      fontWeight: bold,
                                                      color: priText,
                                                    ),
                                                    if (mObj.code.isNotEmpty)
                                                      TextWidget(
                                                        text: 'Code: ${mObj.code}',
                                                        fontsize: 10,
                                                        color: secText,
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        // 2. Action (Delete)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                                          child: Center(
                                            child: IconButton(
                                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 18),
                                              tooltip: 'Remove machine',
                                              onPressed: () {
                                                debugPrint('🗑️ [ItemRequirementMaster] Removed Machine: $mName');
                                                setModalState(() {
                                                  selectedMachineNames.remove(mName);
                                                });
                                                debugPrint('📊 [ItemRequirementMaster] Total Selected Machines: ${selectedMachineNames.length}');
                                              },
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),

                  // ── SECTION: PRODUCT SETUPS ────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          TextWidget(text: 'Product Setups', fontsize: bodyMedium, fontWeight: bold, color: secText),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: pri.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: TextWidget(
                              text: '${selectedSetups.length} ${selectedSetups.length == 1 ? "setup" : "setups"}',
                              fontsize: 10,
                              fontWeight: bold,
                              color: pri,
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setModalState(() {
                            selectedSetups.add({
                              'setupNumber': selectedSetups.length + 1,
                              'setupName': '',
                            });
                          });
                        },
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                        label: const Text('+ Add Setup'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (selectedSetups.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: secBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Center(
                        child: TextWidget(
                          text: 'No setups defined yet. Click "+ Add Setup" above to add product setups.',
                          fontsize: bodySmall,
                          color: secText,
                        ),
                      ),
                    )
                  else
                    Container(
                      constraints: BoxConstraints(
                        maxHeight: selectedSetups.length > 4 ? 240 : double.infinity,
                      ),
                      child: Scrollbar(
                        thumbVisibility: selectedSetups.length > 4,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.only(right: selectedSetups.length > 4 ? 6 : 0),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth > 650;
                              final cardWidth = isWide ? (constraints.maxWidth - 12) / 2 : constraints.maxWidth;
                              return Wrap(
                                spacing: 12,
                                runSpacing: 8,
                                children: List.generate(selectedSetups.length, (index) {
                                  final setup = selectedSetups[index];
                                  final setupNum = index + 1;
                                  setup['setupNumber'] = setupNum;
                                  return SizedBox(
                                    width: cardWidth,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: secBg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: pri,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: TextWidget(
                                              text: 'Setup $setupNum',
                                              fontsize: 11,
                                              fontWeight: bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextFormField(
                                              key: ValueKey('setup_${index}_${setup['setupNumber']}'),
                                              initialValue: setup['setupName'] ?? '',
                                              style: TextStyle(fontSize: bodySmall, color: priText),
                                              decoration: InputDecoration(
                                                hintText: 'Setup / process name (optional)',
                                                hintStyle: TextStyle(fontSize: 11, color: hintColor),
                                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                                                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: pri, width: 1.5)),
                                                isDense: true,
                                                filled: true,
                                                fillColor: Colors.white,
                                              ),
                                              onChanged: (v) {
                                                setup['setupName'] = v;
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          IconButton(
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 19),
                                            tooltip: 'Remove Setup',
                                            onPressed: () {
                                              setModalState(() {
                                                selectedSetups.removeAt(index);
                                              });
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),

                  // Tools allocation
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          TextWidget(text: 'Tools Required (with Quantities)', fontsize: bodySmall, fontWeight: bold, color: secText),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0A2F59).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: TextWidget(
                              text: '${selectedTools.length} ${selectedTools.length == 1 ? "tool" : "tools"}',
                              fontsize: 10,
                              fontWeight: bold,
                              color: const Color(0xFF0A2F59),
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setModalState(() {
                            showToolPicker = !showToolPicker;
                          });
                        },
                        icon: Icon(showToolPicker ? Icons.keyboard_arrow_up_rounded : Icons.add_circle_outline_rounded, size: 16),
                        label: Text(showToolPicker ? 'Close Tool Selector' : '+ Add / Browse Tools'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // INLINE TOOL PICKER DRAWER
                  if (showToolPicker) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: secBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF0A2F59).withOpacity(0.3)),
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
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextWidget(text: 'Select Tools from Tool Master', fontsize: bodySmall, fontWeight: bold, color: const Color(0xFF0A2F59)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A2F59).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: TextWidget(
                                  text: '${selectedTools.length} Selected',
                                  fontsize: 11,
                                  fontWeight: bold,
                                  color: const Color(0xFF0A2F59),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Search Bar
                          TextField(
                            decoration: InputDecoration(
                              hintText: 'Search tools by name, code or type...',
                              prefixIcon: const Icon(Icons.search, size: 18),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            onChanged: (val) {
                              setModalState(() {
                                toolSearchQuery = val.trim();
                              });
                            },
                          ),
                          const SizedBox(height: 8),

                          // Scrollable List
                          SizedBox(
                            height: 340,
                            child: Builder(builder: (c) {
                              bool checkIsSelected(ToolMasterModel t) {
                                final tCode = t.code.trim().toLowerCase();
                                final tName = t.name.trim().toLowerCase();
                                final tId = t.id.trim().toLowerCase();
                                final tSize = t.size.trim().toLowerCase();

                                return selectedTools.any((st) {
                                  final sCode = (st['code'] ?? '').toString().trim().toLowerCase();
                                  final sName = (st['name'] ?? '').toString().trim().toLowerCase();
                                  final sId = (st['id'] ?? '').toString().trim().toLowerCase();
                                  final sSize = (st['size'] ?? '').toString().trim().toLowerCase();

                                  // Direct ID match
                                  if (sId.isNotEmpty && tId.isNotEmpty && sId == tId) return true;

                                  // Direct Code match (primary unique key)
                                  if (sCode.isNotEmpty && tCode.isNotEmpty) {
                                    return sCode == tCode;
                                  }

                                  // Pattern matches for bracketed codes e.g. "[TH-0010]" or "(TH-0010)"
                                  if (tCode.isNotEmpty && (sName.contains('[$tCode]') || sName.contains('($tCode)') || sName.endsWith(' $tCode') || sName.endsWith('($tCode)'))) return true;
                                  if (sCode.isNotEmpty && (tName.contains('[$sCode]') || tName.contains('($sCode)') || tName.endsWith(' $sCode') || tName.endsWith('($sCode)'))) return true;

                                  // If both items have different non-empty codes, they do not match
                                  if (sCode.isNotEmpty && tCode.isNotEmpty && sCode != tCode) return false;

                                  // Fallback only when code is missing on both: match by name AND size
                                  if (sName.isNotEmpty && tName.isNotEmpty && sName == tName) {
                                    if (sSize.isNotEmpty && tSize.isNotEmpty) return sSize == tSize;
                                    if (sCode.isEmpty && tCode.isEmpty) return true;
                                  }

                                  return false;
                                });
                              }

                              final filtered = _allTools.where((t) {
                                if (toolSearchQuery.isEmpty) return true;
                                final q = toolSearchQuery.toLowerCase();
                                return t.name.toLowerCase().contains(q) ||
                                       t.code.toLowerCase().contains(q) ||
                                       t.size.toLowerCase().contains(q) ||
                                       t.type.toLowerCase().contains(q);
                              }).toList();

                              // Sort selected tools to the top
                              filtered.sort((a, b) {
                                final aSelected = checkIsSelected(a);
                                final bSelected = checkIsSelected(b);
                                if (aSelected && !bSelected) return -1;
                                if (!aSelected && bSelected) return 1;
                                return a.code.toLowerCase().compareTo(b.code.toLowerCase());
                              });

                              if (filtered.isEmpty) {
                                return Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(20.0),
                                    child: TextWidget(
                                      text: _allTools.isEmpty ? 'No tools registered in Tool Master.' : 'No tools match your search.',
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
                                  separatorBuilder: (_, __) => const Divider(height: 1),
                                  itemBuilder: (context, index) {
                                    final t = filtered[index];
                                    final isSelected = checkIsSelected(t);
                                    Map<String, dynamic>? selectedMap;
                                    if (isSelected) {
                                      final tCode = t.code.trim().toLowerCase();
                                      final tName = t.name.trim().toLowerCase();
                                      final tId = t.id.trim().toLowerCase();
                                      final tSize = t.size.trim().toLowerCase();
                                      for (final st in selectedTools) {
                                        final sCode = (st['code'] ?? '').toString().trim().toLowerCase();
                                        final sName = (st['name'] ?? '').toString().trim().toLowerCase();
                                        final sId = (st['id'] ?? '').toString().trim().toLowerCase();
                                        final sSize = (st['size'] ?? '').toString().trim().toLowerCase();

                                        if (sId.isNotEmpty && tId.isNotEmpty && sId == tId) {
                                          selectedMap = st;
                                          break;
                                        }
                                        if (sCode.isNotEmpty && tCode.isNotEmpty) {
                                          if (sCode == tCode) {
                                            selectedMap = st;
                                            break;
                                          }
                                          continue;
                                        }
                                        if (tCode.isNotEmpty && (sName.contains('[$tCode]') || sName.contains('($tCode)') || sName.endsWith(' $tCode') || sName.endsWith('($tCode)'))) {
                                          selectedMap = st;
                                          break;
                                        }
                                        if (sCode.isNotEmpty && (tName.contains('[$sCode]') || tName.contains('($sCode)') || tName.endsWith(' $sCode') || tName.endsWith('($sCode)'))) {
                                          selectedMap = st;
                                          break;
                                        }
                                        if (sCode.isEmpty && tCode.isEmpty && sName.isNotEmpty && tName.isNotEmpty && sName == tName) {
                                          if (sSize.isEmpty || tSize.isEmpty || sSize == tSize) {
                                            selectedMap = st;
                                            break;
                                          }
                                        }
                                      }
                                    }

                                    void toggle() {
                                      setModalState(() {
                                        if (isSelected) {
                                          selectedTools.removeWhere((st) {
                                            final sCode = (st['code'] ?? '').toString().trim().toLowerCase();
                                            final sName = (st['name'] ?? '').toString().trim().toLowerCase();
                                            final sId = (st['id'] ?? '').toString().trim().toLowerCase();
                                            final sSize = (st['size'] ?? '').toString().trim().toLowerCase();
                                            final tCode = t.code.trim().toLowerCase();
                                            final tName = t.name.trim().toLowerCase();
                                            final tId = t.id.trim().toLowerCase();
                                            final tSize = t.size.trim().toLowerCase();

                                            if (sId.isNotEmpty && tId.isNotEmpty && sId == tId) return true;
                                            if (sCode.isNotEmpty && tCode.isNotEmpty) return sCode == tCode;
                                            if (tCode.isNotEmpty && (sName.contains('[$tCode]') || sName.contains('($tCode)') || sName.endsWith(' $tCode') || sName.endsWith('($tCode)'))) return true;
                                            if (sCode.isNotEmpty && (tName.contains('[$sCode]') || tName.contains('($sCode)') || tName.endsWith(' $sCode') || tName.endsWith('($sCode)'))) return true;
                                            if (sCode.isEmpty && tCode.isEmpty && sName.isNotEmpty && tName.isNotEmpty && sName == tName) {
                                              if (sSize.isNotEmpty && tSize.isNotEmpty) return sSize == tSize;
                                              return true;
                                            }
                                            return false;
                                          });
                                        } else {
                                          selectedTools.add(<String, dynamic>{
                                            'id': t.id,
                                            'code': t.code.trim().isNotEmpty ? t.code.trim() : t.name.trim(),
                                            'name': t.name.trim(),
                                            'size': t.size.trim(),
                                            'type': t.type.trim(),
                                            'qty': 1,
                                            'sectionName': '',
                                            'programFileName': '',
                                          });
                                        }
                                      });
                                    }

                                    return Material(
                                      color: isSelected ? const Color(0xFF0A2F59).withOpacity(0.06) : Colors.transparent,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            InkWell(
                                              onTap: toggle,
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Row(
                                                          children: [
                                                            Expanded(
                                                              child: TextWidget(
                                                                text: '${t.name} (${t.code})',
                                                                fontsize: bodySmall,
                                                                fontWeight: isSelected ? bold : semiBold,
                                                                color: isSelected ? const Color(0xFF0A2F59) : priText,
                                                              ),
                                                            ),
                                                            if (t.size.trim().isNotEmpty)
                                                              Container(
                                                                margin: const EdgeInsets.only(left: 6),
                                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                                decoration: BoxDecoration(
                                                                  color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                                                  borderRadius: BorderRadius.circular(4),
                                                                  border: Border.all(color: const Color(0xFF0A2F59).withValues(alpha: 0.2)),
                                                                ),
                                                                child: TextWidget(
                                                                  text: 'Size: ${t.size.trim()}',
                                                                  fontsize: 10,
                                                                  fontWeight: bold,
                                                                  color: const Color(0xFF0A2F59),
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                        const SizedBox(height: 2),
                                                        Wrap(
                                                          spacing: 8,
                                                          children: [
                                                            TextWidget(
                                                              text: 'Type: ${t.type}',
                                                              fontsize: 11,
                                                              color: secText,
                                                            ),
                                                            if (t.size.trim().isNotEmpty)
                                                              TextWidget(
                                                                text: '• Size: ${t.size.trim()}',
                                                                fontsize: 11,
                                                                fontWeight: semiBold,
                                                                color: const Color(0xFF0A2F59),
                                                              ),
                                                            if (t.location.isNotEmpty && t.location != 'N/A')
                                                              TextWidget(
                                                                text: '• Loc: ${t.location}',
                                                                fontsize: 11,
                                                                color: secText,
                                                              ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Transform.scale(
                                                    scale: 1.1,
                                                    child: Checkbox(
                                                      value: isSelected,
                                                      activeColor: pri,
                                                      checkColor: Colors.white,
                                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                                      onChanged: (_) => toggle(),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (isSelected && selectedMap != null) ...[
                                              const SizedBox(height: 8),
                                              Container(
                                                padding: const EdgeInsets.all(8),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: const Color(0xFF0A2F59).withOpacity(0.2)),
                                                ),
                                                child: Row(
                                                  children: [
                                                    // Qty Stepper
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: secBg,
                                                        borderRadius: BorderRadius.circular(6),
                                                        border: Border.all(color: borderColor),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          InkWell(
                                                            onTap: () {
                                                              setModalState(() {
                                                                final currentQty = int.tryParse(selectedMap!['qty'].toString()) ?? 1;
                                                                if (currentQty > 1) {
                                                                  selectedMap['qty'] = currentQty - 1;
                                                                }
                                                              });
                                                            },
                                                            child: Padding(
                                                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                                              child: Icon(Icons.remove, size: 14, color: priText),
                                                            ),
                                                          ),
                                                          Padding(
                                                            padding: const EdgeInsets.symmetric(horizontal: 6),
                                                            child: TextWidget(
                                                              text: '${selectedMap['qty'] ?? 1}',
                                                              fontsize: 11,
                                                              fontWeight: bold,
                                                              color: priText,
                                                            ),
                                                          ),
                                                          InkWell(
                                                            onTap: () {
                                                              setModalState(() {
                                                                final currentQty = int.tryParse(selectedMap!['qty'].toString()) ?? 1;
                                                                selectedMap['qty'] = currentQty + 1;
                                                              });
                                                            },
                                                            child: Padding(
                                                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                                              child: Icon(Icons.add, size: 14, color: priText),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),

                                                    // Tool Section No.
                                                    Expanded(
                                                      flex: 3,
                                                      child: SizedBox(
                                                        height: 32,
                                                        child: TextFormField(
                                                          key: ValueKey('tool_sec_${t.id}_${t.code}'),
                                                          initialValue: selectedMap['sectionName'] ?? '',
                                                          style: const TextStyle(fontSize: 11),
                                                          decoration: InputDecoration(
                                                            hintText: 'Section No. (e.g. SEC-01)',
                                                            hintStyle: TextStyle(fontSize: 10, color: hintColor),
                                                            prefixIcon: Icon(Icons.layers_outlined, size: 13, color: secText),
                                                            isDense: true,
                                                            contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                                                            filled: true,
                                                            fillColor: Colors.white,
                                                          ),
                                                          onChanged: (val) {
                                                            selectedMap!['sectionName'] = val.trim();
                                                          },
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),

                                                    // NC Program File Name
                                                    Expanded(
                                                      flex: 4,
                                                      child: SizedBox(
                                                        height: 32,
                                                        child: TextFormField(
                                                          key: ValueKey('tool_prog_${t.id}_${t.code}'),
                                                          initialValue: selectedMap['programFileName'] ?? '',
                                                          style: const TextStyle(fontSize: 11),
                                                          decoration: InputDecoration(
                                                            hintText: 'NC Program File (e.g. PROG_1.NC)',
                                                            hintStyle: TextStyle(fontSize: 10, color: hintColor),
                                                            prefixIcon: const Icon(Icons.terminal_rounded, size: 13, color: Color(0xFF0A2F59)),
                                                            isDense: true,
                                                            contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                                                            filled: true,
                                                            fillColor: Colors.white,
                                                          ),
                                                          onChanged: (val) {
                                                            selectedMap!['programFileName'] = val.trim();
                                                          },
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            }),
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
                                setModalState(() {
                                  showToolPicker = false;
                                });
                              },
                              child: const Text('Done Selecting'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  if (selectedTools.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: secBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Center(
                        child: TextWidget(
                          text: 'No tools allocated yet. Click "+ Add / Browse Tools" above to allocate required tools.',
                          fontsize: bodySmall,
                          color: hintColor,
                        ),
                      ),
                    )
                  else
                    Builder(
                      builder: (context) {
                        // Group selected tools by NC Program File Name
                        final Map<String, List<Map<String, dynamic>>> groupedItemReqTools = {};
                        for (final tool in selectedTools) {
                          final prog = (tool['programFileName'] ?? '').toString().trim();
                          final groupKey = prog.isNotEmpty ? prog : '__UNASSIGNED__';
                          groupedItemReqTools.putIfAbsent(groupKey, () => []).add(tool);
                        }

                        return Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Fixed Table Header
                              Table(
                                columnWidths: const {
                                  0: FixedColumnWidth(36),
                                  1: FlexColumnWidth(2.0),
                                  2: FixedColumnWidth(110),
                                  3: FlexColumnWidth(1.6),
                                  4: FlexColumnWidth(2.0),
                                  5: FixedColumnWidth(44),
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
                                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                        child: TextWidget(text: '#', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                                        child: TextWidget(text: 'Tool Name & Code', fontsize: 11, fontWeight: bold, color: secText),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                        child: TextWidget(text: 'Required Qty', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                                        child: TextWidget(text: 'Tool Section No.', fontsize: 11, fontWeight: bold, color: secText),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                                        child: TextWidget(text: 'NC Program File Name', fontsize: 11, fontWeight: bold, color: secText),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                        child: TextWidget(text: 'Action', fontsize: 11, fontWeight: bold, color: secText, textAlign: TextAlign.center),
                                      ),
                                    ],
                                  ),
                                ],
                              ),

                              // Scrollable Body Rows (Groups + Tools)
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxHeight: 280),
                                child: SingleChildScrollView(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  child: Table(
                                    columnWidths: const {
                                      0: FixedColumnWidth(36),
                                      1: FlexColumnWidth(2.0),
                                      2: FixedColumnWidth(110),
                                      3: FlexColumnWidth(1.6),
                                      4: FlexColumnWidth(2.0),
                                      5: FixedColumnWidth(44),
                                    },
                                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                                    children: [
                                      for (final groupEntry in groupedItemReqTools.entries) ...[
                                        // Group Section Header Row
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
                                              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                              child: TextWidget(
                                                text: groupEntry.key == '__UNASSIGNED__'
                                                    ? 'General Tools (No NC Program)'
                                                    : 'NC Program: ${groupEntry.key}',
                                                fontsize: 11.5,
                                                fontWeight: bold,
                                                color: groupEntry.key == '__UNASSIGNED__' ? secText : const Color(0xFF0A2F59),
                                              ),
                                            ),
                                            Center(
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: groupEntry.key == '__UNASSIGNED__'
                                                      ? Colors.grey.withValues(alpha: 0.15)
                                                      : const Color(0xFF0A2F59).withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: TextWidget(
                                                  text: '${groupEntry.value.length} ${groupEntry.value.length == 1 ? 'Tool' : 'Tools'}',
                                                  fontsize: 10,
                                                  fontWeight: bold,
                                                  color: groupEntry.key == '__UNASSIGNED__' ? secText : const Color(0xFF0A2F59),
                                                ),
                                              ),
                                            ),
                                            const SizedBox.shrink(),
                                            const SizedBox.shrink(),
                                            const SizedBox.shrink(),
                                          ],
                                        ),

                                        // Tool Rows for this program group
                                        ...groupEntry.value.asMap().entries.map((entry) {
                                          final index = entry.key;
                                          final t = entry.value;

                                          return TableRow(
                                            decoration: BoxDecoration(
                                              border: Border(bottom: BorderSide(color: borderColor.withValues(alpha: 0.5))),
                                            ),
                                            children: [
                                              // 0. S.No
                                              Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                                child: TextWidget(
                                                  text: '${index + 1}',
                                                  fontsize: 11,
                                                  fontWeight: bold,
                                                  color: secText,
                                                  textAlign: TextAlign.center,
                                                ),
                                              ),
                                              // 1. Tool Name & Code
                                              Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      padding: const EdgeInsets.all(5),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: const Icon(Icons.handyman_outlined, size: 13, color: Color(0xFF0A2F59)),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          TextWidget(
                                                            text: t['name'] ?? '',
                                                            fontsize: bodySmall,
                                                            fontWeight: bold,
                                                            color: priText,
                                                          ),
                                                          const SizedBox(height: 2),
                                                          Wrap(
                                                            spacing: 8,
                                                            crossAxisAlignment: WrapCrossAlignment.center,
                                                            children: [
                                                              if ((t['code'] ?? '').toString().isNotEmpty)
                                                                TextWidget(
                                                                  text: 'Code: ${t['code']}',
                                                                  fontsize: 10,
                                                                  color: secText,
                                                                ),
                                                              if ((t['size'] ?? '').toString().isNotEmpty)
                                                                Container(
                                                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                                                  decoration: BoxDecoration(
                                                                    color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                                                    borderRadius: BorderRadius.circular(4),
                                                                    border: Border.all(color: const Color(0xFF0A2F59).withValues(alpha: 0.2)),
                                                                  ),
                                                                  child: TextWidget(
                                                                    text: 'Size: ${t['size']}',
                                                                    fontsize: 9.5,
                                                                    fontWeight: bold,
                                                                    color: const Color(0xFF0A2F59),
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
                                              // 2. Quantity Stepper
                                              Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                                                child: Center(
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      borderRadius: BorderRadius.circular(6),
                                                      border: Border.all(color: borderColor),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        InkWell(
                                                          onTap: () {
                                                            setModalState(() {
                                                              final current = (t['qty'] as int?) ?? 1;
                                                              if (current > 1) {
                                                                t['qty'] = current - 1;
                                                              }
                                                            });
                                                          },
                                                          borderRadius: const BorderRadius.horizontal(left: Radius.circular(5)),
                                                          child: Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                                            child: Icon(Icons.remove, size: 12, color: secText),
                                                          ),
                                                        ),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                          color: secBg.withValues(alpha: 0.5),
                                                          constraints: const BoxConstraints(minWidth: 24),
                                                          alignment: Alignment.center,
                                                          child: TextWidget(
                                                            text: '${t['qty'] ?? 1}',
                                                            fontsize: 11,
                                                            fontWeight: bold,
                                                            color: priText,
                                                          ),
                                                        ),
                                                        InkWell(
                                                          onTap: () {
                                                            setModalState(() {
                                                              final current = (t['qty'] as int?) ?? 1;
                                                              t['qty'] = current + 1;
                                                            });
                                                          },
                                                          borderRadius: const BorderRadius.horizontal(right: Radius.circular(5)),
                                                          child: Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                                            child: Icon(Icons.add, size: 12, color: secText),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              // 3. Tool Section No. TextFormField
                                              Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                                child: TextFormField(
                                                  key: ValueKey('${t['code']}_sec_${t['sectionName']}'),
                                                  initialValue: t['sectionName'] ?? '',
                                                  style: const TextStyle(fontSize: 12),
                                                  decoration: InputDecoration(
                                                    hintText: 'e.g. OP-1 / Sec-1',
                                                    hintStyle: TextStyle(fontSize: 11, color: hintColor),
                                                    isDense: true,
                                                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                                                    border: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(6),
                                                      borderSide: BorderSide(color: borderColor),
                                                    ),
                                                    enabledBorder: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(6),
                                                      borderSide: BorderSide(color: borderColor),
                                                    ),
                                                    focusedBorder: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(6),
                                                      borderSide: const BorderSide(color: Color(0xFF0A2F59)),
                                                    ),
                                                    filled: true,
                                                    fillColor: Colors.white,
                                                  ),
                                                  onChanged: (val) {
                                                    t['sectionName'] = val.trim();
                                                  },
                                                ),
                                              ),
                                              // 4. NC Program File Name TextFormField
                                              Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                                child: TextFormField(
                                                  key: ValueKey('${t['code']}_prog_${t['programFileName']}'),
                                                  initialValue: t['programFileName'] ?? '',
                                                  style: const TextStyle(fontSize: 12),
                                                  decoration: InputDecoration(
                                                    hintText: 'e.g. PROG_CNC_SHAFT_REV1.NC',
                                                    hintStyle: TextStyle(fontSize: 11, color: hintColor),
                                                    isDense: true,
                                                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                                                    border: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(6),
                                                      borderSide: BorderSide(color: borderColor),
                                                    ),
                                                    enabledBorder: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(6),
                                                      borderSide: BorderSide(color: borderColor),
                                                    ),
                                                    focusedBorder: OutlineInputBorder(
                                                      borderRadius: BorderRadius.circular(6),
                                                      borderSide: const BorderSide(color: Color(0xFF0A2F59)),
                                                    ),
                                                    filled: true,
                                                    fillColor: Colors.white,
                                                  ),
                                                  onChanged: (val) {
                                                    t['programFileName'] = val.trim();
                                                  },
                                                  onFieldSubmitted: (val) {
                                                    t['programFileName'] = val.trim();
                                                    setModalState(() {});
                                                  },
                                                ),
                                              ),
                                              // 5. Action (Delete)
                                              Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                                                child: Center(
                                                  child: IconButton(
                                                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 18),
                                                    tooltip: 'Remove tool',
                                                    onPressed: () {
                                                      debugPrint('🗑️ [ItemRequirementMaster] Removed Tool: [${t['code']}] ${t['name']}');
                                                      setModalState(() {
                                                        selectedTools.remove(t);
                                                      });
                                                      debugPrint('📊 [ItemRequirementMaster] Total Selected Tools now: ${selectedTools.length}');
                                                    },
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        }).toList(),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 16),

                  // ── SECTION 5: DRAWINGS & TECHNICAL DOCUMENTS (UPLOAD ROW) ─────
                  TextWidget(text: 'Drawings & Technical Documents', fontsize: bodySmall, fontWeight: bold, color: secText),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Container 1: Photo / Drawing Upload
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: priBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.photo_library_outlined, size: 16, color: pri),
                                  const SizedBox(width: 6),
                                  TextWidget(text: 'Part Photo / Drawing', fontsize: bodySmall, fontWeight: bold, color: priText),
                                ],
                              ),
                              const SizedBox(height: 4),
                              TextWidget(text: 'Upload part photo or drawing image', fontsize: 10, color: secText),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  ...uploadedPhotos.map((phUrl) {
                                    final fullUrl = phUrl.startsWith('http') ? phUrl : ApiService.formatFileUrl(phUrl);
                                    return Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        GestureDetector(
                                          onTap: () => _previewImage(context, phUrl),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: Image.network(
                                              fullUrl,
                                              width: 60,
                                              height: 60,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => Container(
                                                width: 60,
                                                height: 60,
                                                color: secBg,
                                                child: Icon(Icons.image_not_supported_outlined, size: 18, color: secText),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: -4,
                                          right: -4,
                                          child: GestureDetector(
                                            onTap: () {
                                              setModalState(() {
                                                uploadedPhotos.remove(phUrl);
                                              });
                                            },
                                            child: Container(
                                              decoration: const BoxDecoration(
                                                color: Colors.red,
                                                shape: BoxShape.circle,
                                              ),
                                              padding: const EdgeInsets.all(2),
                                              child: const Icon(Icons.close, size: 10, color: Colors.white),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  }),
                                  InkWell(
                                    onTap: uploadingPhoto ? null : () async {
                                      final picked = await pickFileBytes();
                                      if (picked == null) return;
                                      setModalState(() => uploadingPhoto = true);
                                      try {
                                        final res = await ApiService.uploadFile(
                                          '/upload-basic',
                                          picked['name']!,
                                          picked['bytes'] as List<int>,
                                        );
                                        if (res != null && res['url'] != null) {
                                          setModalState(() {
                                            uploadedPhotos.add(res['url'].toString());
                                            uploadingPhoto = false;
                                          });
                                        } else {
                                          setModalState(() => uploadingPhoto = false);
                                        }
                                      } catch (e) {
                                        setModalState(() => uploadingPhoto = false);
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      width: 60,
                                      height: 60,
                                      decoration: BoxDecoration(
                                        color: pri.withOpacity(0.04),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: pri.withOpacity(0.3)),
                                      ),
                                      alignment: Alignment.center,
                                      child: uploadingPhoto
                                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                          : Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(Icons.add_a_photo_outlined, size: 18, color: pri),
                                                const SizedBox(height: 2),
                                                TextWidget(text: '+ Photo', fontsize: 9, fontWeight: bold, color: pri),
                                              ],
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Container 2: PDF Document Upload
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: priBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.picture_as_pdf_outlined, size: 16, color: Colors.red),
                                  const SizedBox(width: 6),
                                  TextWidget(text: 'PDF / CAD Document', fontsize: bodySmall, fontWeight: bold, color: priText),
                                ],
                              ),
                              const SizedBox(height: 4),
                              TextWidget(text: 'Upload PDF spec sheet, drawing, or certificate', fontsize: 10, color: secText),
                              const SizedBox(height: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ...uploadedDocs.map((doc) {
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.red.withOpacity(0.06),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.red.withOpacity(0.2)),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.picture_as_pdf_rounded, size: 16, color: Colors.red),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: InkWell(
                                              onTap: () => _openDocument(doc.url),
                                              child: TextWidget(
                                                text: doc.name.isNotEmpty ? doc.name : 'Technical Document.pdf',
                                                fontsize: 11,
                                                fontWeight: medium,
                                                color: priText,
                                                maxline: 1,
                                                oflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => _openDocument(doc.url),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 4),
                                              child: Icon(Icons.open_in_new_rounded, size: 14, color: pri),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () {
                                              setModalState(() {
                                                uploadedDocs.remove(doc);
                                              });
                                            },
                                            child: const Padding(
                                              padding: EdgeInsets.symmetric(horizontal: 4),
                                              child: Icon(Icons.close_rounded, size: 14, color: Colors.red),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                  InkWell(
                                    onTap: uploadingDoc ? null : () async {
                                      final picked = await pickFileBytes();
                                      if (picked == null) return;
                                      setModalState(() => uploadingDoc = true);
                                      try {
                                        final res = await ApiService.uploadFile(
                                          '/upload-basic',
                                          picked['name']!,
                                          picked['bytes'] as List<int>,
                                        );
                                        if (res != null && res['url'] != null) {
                                          setModalState(() {
                                            uploadedDocs.add(ItemRequirementDocument(
                                              name: picked['name']!,
                                              url: res['url'].toString(),
                                            ));
                                            uploadingDoc = false;
                                          });
                                        } else {
                                          setModalState(() => uploadingDoc = false);
                                        }
                                      } catch (e) {
                                        setModalState(() => uploadingDoc = false);
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: Colors.red.withOpacity(0.04),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.red.withOpacity(0.3)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          uploadingDoc
                                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.red))
                                              : const Icon(Icons.upload_file_rounded, size: 16, color: Colors.red),
                                          const SizedBox(width: 6),
                                          TextWidget(
                                            text: uploadingDoc ? 'Uploading...' : '+ Upload PDF Document',
                                            fontsize: 11,
                                            fontWeight: bold,
                                            color: Colors.red.shade700,
                                          ),
                                        ],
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
                  ),
                  const SizedBox(height: 16),

                  // ── SECTION 6: HARDNESS SPEC & NOTES ─────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Hardness / HRC Spec'),
                            const SizedBox(height: 6),
                            InputTextField(
                              controller: hrcCtrl,
                              hintText: 'e.g. 58-62 HRC',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Notes / Remarks'),
                            const SizedBox(height: 6),
                            InputTextField(
                              controller: notesCtrl,
                              hintText: 'e.g. Deburr edges, special chamfering',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Action Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: TextWidget(text: 'Cancel', fontsize: bodyMedium, color: secText),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: saving
                            ? null
                            : () async {
                                if (isNewItemMode) {
                                  itemNameCtrl.text = newItemNameCtrl.text.trim();
                                }
                                if (!formKey.currentState!.validate()) return;
                                if (selectedMaterialName.isEmpty && selectedMaterialId == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Please select a required Raw Material')),
                                  );
                                  return;
                                }

                                setModalState(() => saving = true);

                                try {
                                  final rawMaterialReqs = <ItemRawMaterialRequirement>[];
                                  if (selectedMaterialName.isNotEmpty || selectedMaterialId != null) {
                                    final matObj = _allMaterials.firstWhere(
                                      (m) => m.id == selectedMaterialId,
                                      orElse: () => RawMaterialModel(
                                        id: selectedMaterialId ?? '',
                                        name: selectedMaterialName,
                                        unit: selectedUnit,
                                        availableQty: 0,
                                        minStockLevel: 0,
                                      ),
                                    );

                                    rawMaterialReqs.add(ItemRawMaterialRequirement(
                                      materialId: matObj.id,
                                      materialName: matObj.name,
                                      grade: matObj.grade ?? '',
                                      size: matObj.size,
                                      unit: selectedUnit,
                                      quantityPerPiece: double.tryParse(qtyPerPieceCtrl.text.trim()) ?? 1.0,
                                      cutLength: double.tryParse(cutLengthCtrl.text.trim()) ?? 0.0,
                                      unitOfMeasure: selectedMeasureUnit,
                                    ));
                                  }

                                  final machineReqs = selectedMachineNames.map((name) {
                                    final mObj = _allMachines.firstWhere((m) => m.name == name, orElse: () => MachineModel(code: '', name: name, status: ''));
                                    return ItemMachineRequirement(
                                      machineCode: mObj.code,
                                      machineName: name,
                                    );
                                  }).toList();

                                  final toolReqs = selectedTools.map((t) {
                                    return ItemToolRequirement(
                                      toolCode: t['code'] ?? '',
                                      toolName: t['name'] ?? '',
                                      size: (t['size'] ?? '').toString().trim(),
                                      quantityRequired: (t['qty'] as int?) ?? 1,
                                      sectionName: (t['sectionName'] ?? '').toString().trim(),
                                      programFileName: (t['programFileName'] ?? '').toString().trim(),
                                    );
                                  }).toList();

                                  final setupReqs = selectedSetups.asMap().entries.map((entry) {
                                    final idx = entry.key;
                                    final s = entry.value;
                                    final name = (s['setupName'] ?? '').toString().trim();
                                    return ItemSetupRequirement(
                                      setupNumber: idx + 1,
                                      setupName: name.isNotEmpty ? name : 'Setup ${idx + 1}',
                                    );
                                  }).toList();

                                  final model = ItemRequirementModel(
                                    id: existing?.id ?? '',
                                    itemName: itemNameCtrl.text.trim(),
                                    itemCode: itemCodeCtrl.text.trim(),
                                    projectName: descCtrl.text.trim(),
                                    description: descCtrl.text.trim(),
                                    hrcRequirement: hrcCtrl.text.trim(),
                                    rawMaterials: rawMaterialReqs,
                                    machines: machineReqs,
                                    tools: toolReqs,
                                    setups: setupReqs,
                                    runsPerPiece: int.tryParse(runsPerPieceCtrl.text.trim()) ?? 1,
                                    programFileName: toolReqs.isNotEmpty ? toolReqs.first.programFileName : '',
                                    photos: uploadedPhotos,
                                    photo: uploadedPhotos.isNotEmpty ? uploadedPhotos.first : '',
                                    documents: uploadedDocs,
                                    notes: notesCtrl.text.trim(),
                                  );

                                  debugPrint('═══════════════════════════════════════════════════════════════');
                                  debugPrint('💾 [ItemRequirementMaster] Saving "${model.itemName}" with ${model.tools.length} tools:');
                                  for (int i = 0; i < model.tools.length; i++) {
                                    debugPrint('     #${i + 1} Code: "${model.tools[i].toolCode}" | Name: "${model.tools[i].toolName}" | Qty: ${model.tools[i].quantityRequired} | Sec: "${model.tools[i].sectionName}"');
                                  }
                                  debugPrint('═══════════════════════════════════════════════════════════════');

                                  if (isEditing) {
                                    await ItemRequirementService.updateItemRequirement(model);
                                    debugPrint('✅ [ItemRequirementMaster] updateItemRequirement SUCCESS!');
                                  } else {
                                    await ItemRequirementService.addItemRequirement(model);
                                    debugPrint('✅ [ItemRequirementMaster] addItemRequirement SUCCESS!');
                                    try {
                                      await ItemMasterService.addItem(ItemMasterModel(
                                        name: model.itemName,
                                        itemCode: model.itemCode,
                                        hrcRequirement: model.hrcRequirement,
                                        grade: rawMaterialReqs.isNotEmpty ? rawMaterialReqs.first.grade : '',
                                        photos: uploadedPhotos,
                                        photo: uploadedPhotos.isNotEmpty ? uploadedPhotos.first : '',
                                        documents: uploadedDocs.map((d) => ItemMasterDocument(name: d.name, url: d.url)).toList(),
                                        notes: model.notes,
                                      ));
                                    } catch (_) {}
                                  }

                                  if (mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(isEditing
                                            ? 'Item configuration updated successfully!'
                                            : 'Item requirements predefined successfully!'),
                                        backgroundColor: success,
                                      ),
                                    );
                                    _loadData();
                                  }
                                } catch (err) {
                                  setModalState(() => saving = false);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(err.toString()), backgroundColor: error),
                                  );
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: pri,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : TextWidget(
                                text: isEditing ? 'Save Changes' : 'Create Configuration',
                                fontsize: bodyMedium,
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
          ),
          if (saving)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.55),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 30),
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: CircularProgressIndicator(
                            strokeWidth: 3.5,
                            valueColor: AlwaysStoppedAnimation<Color>(pri),
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextWidget(
                          text: isEditing ? 'Updating Item Configuration...' : 'Saving Item Configuration...',
                          fontsize: bodyLarge,
                          fontWeight: bold,
                          color: priText,
                        ),
                        const SizedBox(height: 6),
                        TextWidget(
                          text: 'Please wait, updating database...',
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
      ),
    ),
  ),
);
  }

  // ─── DELETE CONFIRMATION ────────────────────────────────────────────────
  void _confirmDelete(ItemRequirementModel req) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: TextWidget(text: 'Delete Item Configuration', fontsize: titleSmall, fontWeight: bold, color: error),
        content: TextWidget(
          text: 'Are you sure you want to remove the predefined requirements for "${req.itemName}"?',
          fontsize: bodyMedium,
          color: priText,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: error),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await ItemRequirementService.deleteItemRequirement(req.id);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: const Text('Configuration deleted successfully'), backgroundColor: success),
                  );
                  _loadData();
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Delete failed: $e'), backgroundColor: error),
                  );
                }
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Item Requirement Master',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 1, // Master Data
      hideBackButton: true,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ─── TOP ACTION BAR: SEARCH BAR & CONFIGURE BUTTON ─────────────────
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          decoration: BoxDecoration(
                            color: priBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: TextField(
                            controller: _searchCtrl,
                            decoration: InputDecoration(
                              hintText: _selectedTab == 0
                                  ? 'Search requirements by name, code, material, machine, tool...'
                                  : 'Search master items by name, code, customer, grade...',
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              icon: Icon(Icons.search_rounded, color: secText),
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded, size: 18),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        _applyFilters();
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // ─── TAB SWITCHER ───────────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: lightBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildTabButton(
                          index: 0,
                          label: 'Configured Requirements',
                          count: _allRequirements.length,
                          icon: Icons.fact_check_outlined,
                        ),
                        const SizedBox(width: 4),
                        _buildTabButton(
                          index: 1,
                          label: 'All Items Master',
                          count: _masterItems.length,
                          icon: Icons.inventory_2_outlined,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ─── TAB 0: CONFIGURATION RECIPES LIST ───────────────────────
                  if (_selectedTab == 0) ...[
                    if (_filteredRequirements.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(48),
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: priBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(Icons.fact_check_outlined, size: 48, color: secText.withValues(alpha: 0.4)),
                            const SizedBox(height: 12),
                            TextWidget(
                              text: _allRequirements.isEmpty
                                  ? 'No item requirements configured yet.'
                                  : 'No matching item configurations found.',
                              fontsize: bodyLarge,
                              fontWeight: bold,
                              color: secText,
                            ),
                            const SizedBox(height: 6),
                            TextWidget(
                              text: 'Switch to "All Items Master" tab to configure recipes for items.',
                              fontsize: bodySmall,
                              color: hintColor,
                            ),
                          ],
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _filteredRequirements.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final req = _filteredRequirements[index];
                          return _buildRequirementCard(req);
                        },
                      ),
                  ],

                  // ─── TAB 1: ALL ITEMS MASTER LIST ───────────────────────────
                  if (_selectedTab == 1) ...[
                    _buildMasterSummaryBanner(),
                    const SizedBox(height: 16),
                    if (_filteredMasterItems.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(48),
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: priBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 48, color: secText.withValues(alpha: 0.4)),
                            const SizedBox(height: 12),
                            TextWidget(
                              text: _masterItems.isEmpty
                                  ? 'No items found in Item Master database.'
                                  : 'No matching items found in Item Master.',
                              fontsize: bodyLarge,
                              fontWeight: bold,
                              color: secText,
                            ),
                            const SizedBox(height: 6),
                            TextWidget(
                              text: 'Items created in Master Data will show up here for recipe setup.',
                              fontsize: bodySmall,
                              color: hintColor,
                            ),
                          ],
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _filteredMasterItems.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final master = _filteredMasterItems[index];
                          return _buildMasterItemCard(master);
                        },
                      ),
                  ],
                ],
              ),
            ),
    );
  }

  // ─── TAB BUTTON WIDGET ───────────────────────────────────────────────────
  Widget _buildTabButton({
    required int index,
    required String label,
    required int count,
    required IconData icon,
  }) {
    final isSelected = _selectedTab == index;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? pri : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: isSelected
              ? [BoxShadow(color: pri.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 2))]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isSelected ? Colors.white : secText),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Colors.white : secText,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white.withValues(alpha: 0.22) : borderColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : priText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── MASTER KPI BANNER ───────────────────────────────────────────────────
  Widget _buildMasterSummaryBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          _buildMasterKpiPill(
            label: 'Total Items in Master',
            value: '${_masterItems.length}',
            icon: Icons.inventory_2_rounded,
            color: pri,
          ),
          const SizedBox(width: 12),
          _buildMasterKpiPill(
            label: 'Configured Requirements',
            value: '$_configuredMasterCount',
            icon: Icons.check_circle_rounded,
            color: success,
          ),
          const SizedBox(width: 12),
          _buildMasterKpiPill(
            label: 'Pending Setup',
            value: '$_pendingMasterCount',
            icon: Icons.pending_actions_rounded,
            color: const Color(0xFFE65100),
          ),
        ],
      ),
    );
  }

  Widget _buildMasterKpiPill({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: lightBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(text: label, fontsize: 10, color: secText),
                  TextWidget(text: value, fontsize: 14, fontWeight: bold, color: priText),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── MASTER ITEM CARD ────────────────────────────────────────────────────
  Widget _buildMasterItemCard(ItemMasterModel master) {
    final req = _findRequirementForMasterItem(master);
    final isConfigured = req != null;
    final firstPhoto = master.photo.isNotEmpty
        ? master.photo
        : (master.photos.isNotEmpty ? master.photos.first : '');
    final hasPhoto = firstPhoto.isNotEmpty;
    final fullPhotoUrl = hasPhoto
        ? (firstPhoto.startsWith('http') ? firstPhoto : ApiService.formatFileUrl(firstPhoto))
        : '';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isConfigured ? borderColor : const Color(0xFFFDE68A)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Photo Thumbnail or Box Icon
              if (hasPhoto)
                GestureDetector(
                  onTap: () => _previewImage(context, firstPhoto),
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: pri.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: pri.withValues(alpha: 0.2)),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.network(
                        fullPhotoUrl,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(Icons.inventory_2_outlined, color: pri, size: 24),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: pri.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: pri.withValues(alpha: 0.2)),
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.inventory_2_outlined, color: pri, size: 24),
                ),
              const SizedBox(width: 14),

              // Title and Chips
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextWidget(
                            text: master.name,
                            fontsize: bodyLarge,
                            fontWeight: bold,
                            color: priText,
                          ),
                        ),
                        // Status Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isConfigured ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isConfigured ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isConfigured ? Icons.check_circle_rounded : Icons.pending_rounded,
                                size: 12,
                                color: isConfigured ? const Color(0xFF15803D) : const Color(0xFFB45309),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isConfigured ? 'Configured' : 'Pending Setup',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: isConfigured ? const Color(0xFF15803D) : const Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Badges Row (Code, Grade, Customer, etc.)
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (master.itemCode.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: secBg,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: borderColor),
                            ),
                            child: TextWidget(text: 'Code: ${master.itemCode}', fontsize: 10, fontWeight: bold, color: secText),
                          ),
                        if (master.grade.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: pri.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: pri.withValues(alpha: 0.2)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.grain_rounded, size: 11, color: pri),
                                const SizedBox(width: 3),
                                TextWidget(text: master.grade, fontsize: 10, fontWeight: bold, color: pri),
                              ],
                            ),
                          ),
                        if (master.customerName.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.business_rounded, size: 12, color: secText),
                              const SizedBox(width: 4),
                              TextWidget(text: master.customerName, fontsize: 10.5, color: secText),
                            ],
                          ),
                        if (master.hrcRequirement.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shield_outlined, size: 12, color: hintColor),
                              const SizedBox(width: 3),
                              TextWidget(text: 'HRC: ${master.hrcRequirement}', fontsize: 10, color: hintColor),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),

              // Action Buttons
              if (isConfigured) ...[
                OutlinedButton.icon(
                  onPressed: () => _showAddEditModal(existing: req),
                  icon: const Icon(Icons.edit_note_rounded, size: 16),
                  label: const Text('Edit Recipe', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: pri,
                    side: BorderSide(color: pri.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ] else ...[
                ElevatedButton.icon(
                  onPressed: () => _showAddEditModal(prefillMasterItem: master),
                  icon: const Icon(Icons.add_task_rounded, size: 16, color: Colors.white),
                  label: const Text('Configure Recipe', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pri,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ],
          ),

          // Configured summary preview row if requirement exists
          if (isConfigured) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: lightBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.layers_outlined, size: 14, color: secText),
                      const SizedBox(width: 6),
                      TextWidget(
                        text: 'Materials: ${req.rawMaterials.length} | Machines: ${req.machines.length} | Setups: ${req.setups.length} | Tools: ${req.tools.length}',
                        fontsize: 10.5,
                        color: secText,
                      ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: () {
                      _showRequirementDetailsDialog(context, req);
                    },
                    icon: const Icon(Icons.visibility_outlined, size: 14),
                    label: const Text('View Detailed Card', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    style: TextButton.styleFrom(
                      foregroundColor: pri,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── METRIC CARD WIDGET ──────────────────────────────────────────────────
  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(18),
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
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(text: value, fontsize: titleLarge, fontWeight: bold, color: priText),
                  const SizedBox(height: 2),
                  TextWidget(text: title, fontsize: 11, color: secText, fontWeight: medium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── ITEM REQUIREMENT CARD ───────────────────────────────────────────────
  Widget _buildRequirementCard(ItemRequirementModel req) {
    final hasPhoto = req.photos.isNotEmpty || req.photo.isNotEmpty;
    final firstPhoto = req.photos.isNotEmpty ? req.photos.first : req.photo;
    final fullPhotoUrl = firstPhoto.startsWith('http') ? firstPhoto : ApiService.formatFileUrl(firstPhoto);

    return Container(
      padding: const EdgeInsets.all(20),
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
          // Header Row: Photo Thumbnail, Item Name, Tags, Edit/Delete
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasPhoto)
                GestureDetector(
                  onTap: () => _previewImage(context, firstPhoto),
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: pri.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: pri.withOpacity(0.2)),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.network(
                        fullPhotoUrl,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(Icons.precision_manufacturing_outlined, color: pri, size: 24),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: pri.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.precision_manufacturing_outlined, color: pri, size: 24),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TextWidget(text: req.itemName, fontsize: bodyLarge, fontWeight: bold, color: priText),
                        if (req.itemCode.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: secBg,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: borderColor),
                            ),
                            child: TextWidget(text: req.itemCode, fontsize: 10, fontWeight: bold, color: secText),
                          ),
                        ],
                        if (req.projectName.isNotEmpty || req.description.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: pri.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: pri.withValues(alpha: 0.25)),
                            ),
                            child: TextWidget(
                              text: req.projectName.isNotEmpty ? req.projectName : req.description,
                              fontsize: 10,
                              fontWeight: bold,
                              color: pri,
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: ter.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: ter.withOpacity(0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.tag_rounded, size: 12, color: ter),
                              const SizedBox(width: 4),
                              TextWidget(
                                text: '${req.runsPerPiece} Qty (Nos)',
                                fontsize: 10,
                                fontWeight: bold,
                                color: ter,
                              ),
                            ],
                          ),
                        ),
                        if (req.setups.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: pri.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: pri.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.layers_outlined, size: 12, color: pri),
                                const SizedBox(width: 4),
                                TextWidget(
                                  text: '${req.setups.length} ${req.setups.length == 1 ? "Setup" : "Setups"}',
                                  fontsize: 10,
                                  fontWeight: bold,
                                  color: pri,
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (req.photos.length > 1) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.blue.withOpacity(0.3)),
                            ),
                            child: TextWidget(
                              text: '${req.photos.length} Photos',
                              fontsize: 10,
                              fontWeight: bold,
                              color: Colors.blue.shade700,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (req.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      TextWidget(text: req.description, fontsize: bodySmall, color: secText),
                    ],
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.edit_outlined, size: 18, color: pri),
                    tooltip: 'Edit Configuration',
                    onPressed: () => _showAddEditModal(existing: req),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded, size: 18, color: error),
                    tooltip: 'Delete Configuration',
                    onPressed: () => _confirmDelete(req),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),

          // Middle Grid: Raw Material, Machine, Tools
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Raw Materials
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.category_outlined, size: 14, color: secText),
                        const SizedBox(width: 4),
                        TextWidget(text: 'Raw Material Required', fontsize: 11, fontWeight: bold, color: secText),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (req.rawMaterials.isEmpty)
                      TextWidget(text: 'None configured', fontsize: bodySmall, color: hintColor)
                    else
                      ...req.rawMaterials.map((m) {
                        final cutStr = m.cutLength > 0 ? ' • Cut: ${m.cutLength}${m.unitOfMeasure}' : '';
                        final gradeStr = m.grade.isNotEmpty ? ' (${m.grade})' : '';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: secBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor),
                          ),
                          child: TextWidget(
                            text: '${m.materialName}$gradeStr$cutStr (${m.quantityPerPiece} ${m.unit}/pc)',
                            fontsize: 11,
                            fontWeight: semiBold,
                            color: priText,
                          ),
                        );
                      }),
                  ],
                ),
              ),
              const SizedBox(width: 16),

              // Machines
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.precision_manufacturing_rounded, size: 14, color: secText),
                        const SizedBox(width: 4),
                        TextWidget(text: 'Machines Required', fontsize: 11, fontWeight: bold, color: secText),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (req.machines.isEmpty)
                      TextWidget(text: 'Any available machine', fontsize: bodySmall, color: hintColor)
                    else
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: req.machines.map((m) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: pri.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: pri.withOpacity(0.2)),
                            ),
                            child: TextWidget(text: m.machineName, fontsize: 10, fontWeight: bold, color: pri),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 16),

              // Setups
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.layers_outlined, size: 14, color: secText),
                            const SizedBox(width: 4),
                            TextWidget(
                              text: 'Setups (${req.setups.length})',
                              fontsize: 11,
                              fontWeight: bold,
                              color: secText,
                            ),
                          ],
                        ),
                        if (req.setups.length > 5)
                          InkWell(
                            onTap: () => _showAllSetupsDialog(context, req),
                            borderRadius: BorderRadius.circular(4),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Row(
                                children: [
                                  TextWidget(
                                    text: 'View All (${req.setups.length})',
                                    fontsize: 12,
                                    fontWeight: bold,
                                    color: Colors.red,
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(Icons.open_in_new_rounded, size: 12, color: const Color(0xFF0A2F59)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (req.setups.isEmpty)
                      TextWidget(text: 'No setups defined', fontsize: bodySmall, color: hintColor)
                    else
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: req.setups.take(5).map((s) {
                          final hasCustomName = s.setupName.isNotEmpty &&
                              s.setupName.toLowerCase() != 'setup ${s.setupNumber}'.toLowerCase();
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: pri.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: pri.withValues(alpha: 0.2)),
                            ),
                            child: TextWidget(
                              text: hasCustomName ? 'S${s.setupNumber}: ${s.setupName}' : 'Setup ${s.setupNumber}',
                              fontsize: 10,
                              fontWeight: bold,
                              color: pri,
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 16),

              // Tools
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.handyman_rounded, size: 14, color: secText),
                            const SizedBox(width: 4),
                            TextWidget(
                              text: 'Tools Required (${req.tools.length})',
                              fontsize: 11,
                              fontWeight: bold,
                              color: secText,
                            ),
                          ],
                        ),
                        if (req.tools.length > 4)
                          InkWell(
                            onTap: () => _showAllToolsDialog(context, req),
                            borderRadius: BorderRadius.circular(4),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Row(
                                children: [
                                  TextWidget(
                                    text: 'View All (${req.tools.length})',
                                    fontsize: 11,
                                    fontWeight: bold,
                                    color: pri,
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(Icons.open_in_new_rounded, size: 12, color: pri),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (req.tools.isEmpty)
                      TextWidget(text: 'No specific tools', fontsize: bodySmall, color: hintColor)
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...req.tools.take(4).map((t) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                              decoration: BoxDecoration(
                                color: pri.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: pri.withValues(alpha: 0.2)),
                              ),
                              child: TextWidget(
                                text: () {
                                  final sec = t.sectionName.isNotEmpty ? ' (${t.sectionName})' : '';
                                  final nc = t.programFileName.isNotEmpty ? ' [NC: ${t.programFileName}]' : '';
                                  return '[${t.toolCode}] ${t.toolName} × ${t.quantityRequired}$sec$nc';
                                }(),
                                fontsize: 10.5,
                                fontWeight: bold,
                                color: pri,
                              ),
                            );
                          }),
                          if (req.tools.length > 4)
                            InkWell(
                              onTap: () => _showAllToolsDialog(context, req),
                              borderRadius: BorderRadius.circular(5),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: sec,
                                  borderRadius: BorderRadius.circular(5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: sec.withValues(alpha: 0.25),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.handyman_rounded, size: 11, color: Colors.white),
                                    const SizedBox(width: 4),
                                    TextWidget(
                                      text: '+${req.tools.length - 4} More Tools',
                                      fontsize: 10.5,
                                      fontWeight: bold,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),

          // Technical Documents & Drawings Bar
          if (req.documents.isNotEmpty || req.photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: secBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  if (req.photos.isNotEmpty) ...[
                    Icon(Icons.photo_library_outlined, size: 14, color: pri),
                    const SizedBox(width: 6),
                    TextWidget(text: 'Photos:', fontsize: 11, fontWeight: bold, color: priText),
                    const SizedBox(width: 6),
                    ...req.photos.map((p) => GestureDetector(
                          onTap: () => _previewImage(context, p),
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: pri.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: pri.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.image_outlined, size: 12, color: pri),
                                const SizedBox(width: 4),
                                TextWidget(text: 'View Image', fontsize: 10, fontWeight: bold, color: pri),
                              ],
                            ),
                          ),
                        )),
                    const SizedBox(width: 12),
                  ],
                  if (req.documents.isNotEmpty) ...[
                    const Icon(Icons.picture_as_pdf_outlined, size: 14, color: Colors.red),
                    const SizedBox(width: 6),
                    TextWidget(text: 'PDFs:', fontsize: 11, fontWeight: bold, color: priText),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: req.documents.map((d) => InkWell(
                              onTap: () => _openDocument(d.url),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.picture_as_pdf_rounded, size: 12, color: Colors.red),
                                    const SizedBox(width: 4),
                                    TextWidget(
                                      text: d.name.isNotEmpty ? d.name : 'View PDF',
                                      fontsize: 10,
                                      fontWeight: bold,
                                      color: Colors.red.shade700,
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.open_in_new_rounded, size: 10, color: Colors.red.shade700),
                                  ],
                                ),
                              ),
                            )).toList(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          if (req.hrcRequirement.isNotEmpty || req.notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (req.hrcRequirement.isNotEmpty)
                  Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 12, color: secText),
                      const SizedBox(width: 4),
                      TextWidget(text: 'HRC: ${req.hrcRequirement}', fontsize: 10, fontWeight: medium, color: secText),
                    ],
                  ),
                if (req.hrcRequirement.isNotEmpty && req.notes.isNotEmpty)
                  TextWidget(text: '  •  ', fontsize: 10, color: secText),
                if (req.notes.isNotEmpty)
                  Expanded(
                    child: TextWidget(
                      text: 'Notes: ${req.notes}',
                      fontsize: 10,
                      fontWeight: medium,
                      color: secText,
                      maxline: 1,
                      oflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Searchable Tool Picker widget for Item Requirement Master
class _ItemReqToolSearchPicker extends StatefulWidget {
  final List<ToolMasterModel> allTools;
  final List<Map<String, dynamic>> selectedTools;
  final ValueChanged<ToolMasterModel> onToolAdded;

  const _ItemReqToolSearchPicker({
    required this.allTools,
    required this.selectedTools,
    required this.onToolAdded,
  });

  @override
  State<_ItemReqToolSearchPicker> createState() => _ItemReqToolSearchPickerState();
}

class _ItemReqToolSearchPickerState extends State<_ItemReqToolSearchPicker> {
  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();
  bool _isExpanded = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool _checkIsSelected(ToolMasterModel t) {
    final tCode = t.code.trim().toLowerCase();
    final tName = t.name.trim().toLowerCase();
    final tId = t.id.trim().toLowerCase();
    final tSize = t.size.trim().toLowerCase();

    return widget.selectedTools.any((st) {
      final sCode = (st['code'] ?? '').toString().trim().toLowerCase();
      final sName = (st['name'] ?? '').toString().trim().toLowerCase();
      final sId = (st['id'] ?? '').toString().trim().toLowerCase();
      final sSize = (st['size'] ?? '').toString().trim().toLowerCase();

      if (sId.isNotEmpty && tId.isNotEmpty && sId == tId) return true;
      if (sCode.isNotEmpty && tCode.isNotEmpty) return sCode == tCode;
      if (tCode.isNotEmpty && (sName.contains('[$tCode]') || sName.contains('($tCode)') || sName.endsWith(' $tCode') || sName.endsWith('($tCode)'))) return true;
      if (sCode.isNotEmpty && (tName.contains('[$sCode]') || tName.contains('($sCode)') || tName.endsWith(' $sCode') || tName.endsWith('($sCode)'))) return true;
      if (sCode.isNotEmpty && tCode.isNotEmpty && sCode != tCode) return false;
      if (sCode.isEmpty && tCode.isEmpty && sName.isNotEmpty && tName.isNotEmpty && sName == tName) {
        if (sSize.isNotEmpty && tSize.isNotEmpty) return sSize == tSize;
        return true;
      }
      return false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final availableTools = widget.allTools.where((t) {
      final isAlreadySelected = _checkIsSelected(t);
      if (isAlreadySelected) return false;
      if (query.isEmpty) return true;
      return t.code.toLowerCase().contains(query) ||
          t.name.toLowerCase().contains(query) ||
          t.size.toLowerCase().contains(query) ||
          t.type.toLowerCase().contains(query);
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
                    hintText: 'Search & add tool from Master by code, name or size...',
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

        // Dropdown List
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
            child: availableTools.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: Center(
                      child: Text(
                        query.isEmpty
                            ? 'All tools from Tool Master are already assigned.'
                            : 'No unassigned tools found matching "$query"',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: availableTools.length,
                    separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    itemBuilder: (context, index) {
                      final tool = availableTools[index];
                      final isAvailable = tool.status == 'In Stock';

                      return InkWell(
                        onTap: () {
                          widget.onToolAdded(tool);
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
                                    if (tool.size.trim().isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: const Color(0xFF0A2F59).withValues(alpha: 0.2)),
                                        ),
                                        child: Text(
                                          'Size: ${tool.size.trim()}',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0A2F59),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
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

/// Searchable Machine Picker widget for Item Requirement Master
class _ItemReqMachineSearchPicker extends StatefulWidget {
  final List<MachineModel> allMachines;
  final List<String> selectedMachineNames;
  final ValueChanged<MachineModel> onMachineAdded;

  const _ItemReqMachineSearchPicker({
    required this.allMachines,
    required this.selectedMachineNames,
    required this.onMachineAdded,
  });

  @override
  State<_ItemReqMachineSearchPicker> createState() => _ItemReqMachineSearchPickerState();
}

class _ItemReqMachineSearchPickerState extends State<_ItemReqMachineSearchPicker> {
  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();
  bool _isExpanded = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final availableMachines = widget.allMachines.where((m) {
      final isAlreadySelected = widget.selectedMachineNames.any(
        (name) => name.trim().toLowerCase() == m.name.trim().toLowerCase(),
      );
      if (isAlreadySelected) return false;
      if (query.isEmpty) return true;
      return m.name.toLowerCase().contains(query) ||
          m.code.toLowerCase().contains(query);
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
                child: Icon(Icons.precision_manufacturing_outlined, size: 18, color: Color(0xFF0A2F59)),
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
                    hintText: 'Search & add machine from Master by name or code...',
                    hintStyle: TextStyle(fontSize: 12, color: const Color(0xFF64748B).withValues(alpha: 0.7)),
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

        // Dropdown List
        if (_isExpanded) ...[
          const SizedBox(height: 6),
          Container(
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFCBD5E1)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: availableMachines.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: Center(
                      child: Text(
                        query.isEmpty
                            ? 'All machines from Machine Master are already assigned.'
                            : 'No unassigned machines found matching "$query"',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: availableMachines.length,
                    separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    itemBuilder: (context, index) {
                      final machine = availableMachines[index];

                      return InkWell(
                        onTap: () {
                          widget.onMachineAdded(machine);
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
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(Icons.precision_manufacturing_outlined, size: 14, color: Color(0xFF0A2F59)),
                              ),
                              const SizedBox(width: 10),
                              if (machine.code.isNotEmpty) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0A2F59).withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    machine.code,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0A2F59),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: Text(
                                  machine.name,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1E293B),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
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
