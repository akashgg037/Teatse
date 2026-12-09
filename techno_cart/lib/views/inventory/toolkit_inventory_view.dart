import 'package:flutter/material.dart';
import 'package:techno_cart/models/tool_model.dart';
import 'package:techno_cart/models/tool_master_model.dart';
import 'package:techno_cart/services/tool_service.dart';
import 'package:techno_cart/services/tool_master_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class ToolKitsInventoryView extends StatefulWidget {
  const ToolKitsInventoryView({super.key});

  @override
  State<ToolKitsInventoryView> createState() => _ToolKitsInventoryViewState();
}

class _ToolKitsInventoryViewState extends State<ToolKitsInventoryView> {
  List<ToolKitModel> _allKits = [];
  List<ToolKitModel> _filteredKits = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();
  final Set<String> _expandedKitIds = {};

  List<ToolMasterModel> _masterTools = [];

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchCtrl.addListener(_onSearch);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final kits = await ToolService.getToolKits();
    final tools = await ToolMasterService.getTools();
    if (mounted) {
      setState(() {
        _allKits = kits;
        _filteredKits = kits;
        _masterTools = tools;
        _loading = false;
      });
    }
  }

  void _onSearch() {
    final q = _searchCtrl.text.toLowerCase();
    if (q.isEmpty) {
      setState(() => _filteredKits = _allKits);
      return;
    }
    setState(() {
      _filteredKits = _allKits.where((kit) {
        final matchProduct = kit.productName.toLowerCase().contains(q);
        final matchTools = kit.tools.any((t) =>
            t.name.toLowerCase().contains(q) ||
            t.toolCode.toLowerCase().contains(q));
        return matchProduct || matchTools;
      }).toList();
    });
  }

  void _toggleExpand(String id) {
    setState(() {
      if (_expandedKitIds.contains(id)) {
        _expandedKitIds.remove(id);
      } else {
        _expandedKitIds.add(id);
      }
    });
  }

  void _showAddEditKitModal({ToolKitModel? kit}) {
    final formKey = GlobalKey<FormState>();
    final productCtrl = TextEditingController(text: kit?.productName ?? '');
    List<ToolKitItemModel> requiredTools = kit != null ? List.from(kit.tools) : [];
    bool saving = false;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: priBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Container(
            width: 500,
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextWidget(
                          text: kit == null ? 'Create Tool Kit' : 'Edit Tool Kit',
                          fontsize: titleMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        )
                      ],
                    ),
                    const SizedBox(height: 16),

                    Headingtextwidget(text1: 'Product Name', text3: '*'),
                    const SizedBox(height: 6),
                    InputTextField(
                      controller: productCtrl,
                      hintText: 'e.g. Screw, Valve, Product A',
                    ),
                    const SizedBox(height: 24),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextWidget(text: 'Required Tools', fontsize: bodyMedium, fontWeight: bold, color: priText),
                        TextButton.icon(
                          icon: const Icon(Icons.add, size: 18),
                          label: TextWidget(text: 'Add Tool', fontsize: bodySmall, color: pri),
                          onPressed: () {
                            _showToolSelector(ctx, (selectedTool) {
                              if (requiredTools.any((t) => t.toolId == selectedTool.id)) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Tool already added to kit')));
                                return;
                              }
                              setModalState(() {
                                requiredTools.add(ToolKitItemModel(
                                  toolId: selectedTool.id,
                                  toolCode: selectedTool.code,
                                  name: selectedTool.name,
                                  requiredQty: 1,
                                ));
                              });
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (requiredTools.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: secBg, borderRadius: BorderRadius.circular(8)),
                        child: Center(
                          child: TextWidget(text: 'No tools added yet.', fontsize: bodySmall, color: secText),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: requiredTools.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final t = requiredTools[idx];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(color: borderColor),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TextWidget(text: t.name, fontsize: bodySmall, fontWeight: bold, color: priText),
                                      Builder(
                                        builder: (context) {
                                          final m = _masterTools.firstWhere((x) => x.id == t.toolId, orElse: () => const ToolMasterModel(code: '', name: ''));
                                          return TextWidget(text: 'Code: ${t.toolCode} • Loc: ${m.location} • Size: ${m.size.isEmpty ? "N/A" : m.size} • Type: ${m.type}', fontsize: 10, color: secText);
                                        }
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove, size: 16),
                                      onPressed: () {
                                        if (t.requiredQty > 1) {
                                          setModalState(() {
                                            requiredTools[idx] = ToolKitItemModel(
                                              toolId: t.toolId, toolCode: t.toolCode, name: t.name, requiredQty: t.requiredQty - 1
                                            );
                                          });
                                        }
                                      },
                                    ),
                                    TextWidget(text: '${t.requiredQty}', fontsize: bodyMedium, fontWeight: bold, color: priText),
                                    IconButton(
                                      icon: const Icon(Icons.add, size: 16),
                                      onPressed: () {
                                        setModalState(() {
                                          requiredTools[idx] = ToolKitItemModel(
                                            toolId: t.toolId, toolCode: t.toolCode, name: t.name, requiredQty: t.requiredQty + 1
                                          );
                                        });
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.red, size: 18),
                                      onPressed: () {
                                        setModalState(() {
                                          requiredTools.removeAt(idx);
                                        });
                                      },
                                    ),
                                  ],
                                )
                              ],
                            ),
                          );
                        },
                      ),

                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: saving
                            ? null
                            : () async {
                                 if (productCtrl.text.trim().isEmpty) {
                                   ScaffoldMessenger.of(context).showSnackBar(
                                       const SnackBar(content: Text('Product name is required.')));
                                   return;
                                 }
                                 setModalState(() => saving = true);
                                 try {
                                   final newKit = ToolKitModel(
                                     mongoId: kit?.mongoId ?? '',
                                     productId: kit?.productId ?? '',
                                     productName: productCtrl.text.trim(),
                                     tools: requiredTools,
                                   );
                                   if (kit == null) {
                                     await ToolService.addToolKit(newKit);
                                   } else {
                                     await ToolService.updateToolKit(newKit);
                                   }
                                   if (ctx.mounted) Navigator.pop(ctx);
                                   _loadData();
                                 } catch (e) {
                                   if (context.mounted) {
                                     ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                   }
                                 } finally {
                                   if (mounted) setModalState(() => saving = false);
                                 }
                               },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: pri,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: saving
                            ? const CircularProgressIndicator(color: Colors.white)
                            : TextWidget(
                                text: kit == null ? 'Create Tool Kit' : 'Save Changes',
                                fontsize: bodyMedium,
                                fontWeight: bold,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showToolSelector(BuildContext context, Function(ToolMasterModel) onSelected) {
    final searchCtrl = TextEditingController();
    List<ToolMasterModel> filteredTools = List.from(_masterTools);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: priBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextWidget(text: 'Select Tool', fontsize: titleMedium, fontWeight: bold, color: priText),
                const SizedBox(height: 12),
                TextFormField(
                  controller: searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search tool by name or code...',
                    prefixIcon: Icon(Icons.search, size: 20, color: pri),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (val) {
                    setDialogState(() {
                      filteredTools = _masterTools.where((t) {
                        final term = val.toLowerCase().trim();
                        return t.name.toLowerCase().contains(term) ||
                            t.code.toLowerCase().contains(term);
                      }).toList();
                    });
                  },
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 300,
              child: filteredTools.isEmpty
                  ? Center(
                      child: TextWidget(
                        text: 'No tools match search term',
                        fontsize: bodySmall,
                        color: secText,
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: filteredTools.length,
                      itemBuilder: (c, i) {
                        final t = filteredTools[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: TextWidget(text: t.name, fontsize: bodySmall, fontWeight: bold, color: priText),
                          subtitle: TextWidget(text: '${t.code} • ${t.status}', fontsize: 10, color: secText),
                          trailing: t.status != 'In Stock'
                              ? const Icon(Icons.block, color: Colors.red, size: 16)
                              : Icon(Icons.add_circle, color: pri, size: 20),
                          onTap: () {
                            if (t.status == 'In Stock') {
                              Navigator.pop(ctx);
                              onSelected(t);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Tool is currently in use/maintenance')));
                            }
                          },
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: TextWidget(text: 'Cancel', fontsize: bodyMedium, fontWeight: bold, color: secText),
              )
            ],
          );
        },
      ),
    );
  }

  void _deleteKit(String id) async {
    final conf = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Tool Kit'),
        content: const Text('Are you sure you want to delete this toolkit?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (conf == true) {
      setState(() => _loading = true);
      await ToolService.deleteToolKit(id);
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Tool Kit Inventory',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 3,
      hideBackButton: true,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextWidget(
                        text: 'Tool Kits',
                        fontsize: titleLarge,
                        fontWeight: bold,
                        color: priText,
                      ),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => Navigator.pushNamed(context, '/inventory/toolkit-history'),
                            icon: Icon(Icons.history_rounded, color: pri, size: 20),
                            label: TextWidget(
                              text: 'View History',
                              fontsize: bodySmall,
                              fontWeight: semiBold,
                              color: pri,
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: pri),
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () => _showAddEditKitModal(),
                            icon: const Icon(Icons.add, color: Colors.white, size: 20),
                            label: TextWidget(
                              text: 'Add Tool Kit',
                              fontsize: bodySmall,
                              fontWeight: semiBold,
                              color: Colors.white,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: pri,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  InputTextField(
                    controller: _searchCtrl,
                    hintText: 'Search by Product Name, Tool Name or Code...',
                    prefixIcon: Icons.search,
                  ),
                  const SizedBox(height: 24),
                  if (_filteredKits.isEmpty)
                    Expanded(
                      child: Center(
                        child: TextWidget(text: 'No tool kits found.', fontsize: bodyMedium, color: secText),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        itemCount: _filteredKits.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 16),
                        itemBuilder: (context, idx) {
                          final kit = _filteredKits[idx];
                          final isExpanded = _expandedKitIds.contains(kit.mongoId);
                          return Material(
                            color: priBg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(color: borderColor),
                            ),
                            child: Column(
                              children: [
                                ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                                  title: TextWidget(
                                    text: kit.productName,
                                    fontsize: bodyMedium,
                                    fontWeight: bold,
                                    color: priText,
                                  ),
                                  subtitle: TextWidget(
                                    text: '${kit.tools.length} Required Tools',
                                    fontsize: bodySmall,
                                    color: secText,
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.edit, size: 20, color: Colors.blue),
                                        onPressed: () => _showAddEditKitModal(kit: kit),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete, size: 20, color: Colors.red),
                                        onPressed: () => _deleteKit(kit.mongoId),
                                      ),
                                      Icon(isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: secText),
                                    ],
                                  ),
                                  onTap: () => _toggleExpand(kit.mongoId),
                                ),
                                if (isExpanded)
                                  Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: secBg,
                                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        TextWidget(text: 'Required Tools', fontsize: bodySmall, fontWeight: bold, color: priText),
                                        const SizedBox(height: 12),
                                        if (kit.tools.isEmpty)
                                          TextWidget(text: 'No tools in this kit.', fontsize: 12, color: secText)
                                        else
                                          ...kit.tools.map((t) {
                                            // Check availability against _masterTools
                                            final masterTool = _masterTools.firstWhere(
                                                (m) => m.id == t.toolId, 
                                                orElse: () => const ToolMasterModel(code: '', name: '', type: ''));
                                            final isAvailable = masterTool.status == 'In Stock';

                                            return Padding(
                                              padding: const EdgeInsets.only(bottom: 8.0),
                                              child: Row(
                                                children: [
                                                  Container(width: 6, height: 6, decoration: BoxDecoration(color: pri, shape: BoxShape.circle)),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        TextWidget(text: t.name, fontsize: bodySmall, fontWeight: bold, color: priText),
                                                        TextWidget(text: 'Code: ${t.toolCode} • Loc: ${masterTool.location} • Size: ${masterTool.size.isEmpty ? "N/A" : masterTool.size} • Type: ${masterTool.type}', fontsize: 10, color: secText),
                                                      ],
                                                    ),
                                                  ),
                                                  TextWidget(text: '${t.requiredQty} Qty', fontsize: bodySmall, fontWeight: bold, color: priText),
                                                  const SizedBox(width: 16),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: isAvailable ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: TextWidget(
                                                      text: isAvailable ? 'Available' : 'In Use',
                                                      fontsize: 10,
                                                      fontWeight: bold,
                                                      color: isAvailable ? Colors.green : Colors.red,
                                                    ),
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
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
