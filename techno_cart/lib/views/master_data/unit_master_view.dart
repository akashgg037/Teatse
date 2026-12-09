import 'package:flutter/material.dart';
import 'package:techno_cart/models/unit_master_model.dart';
import 'package:techno_cart/services/unit_master_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class UnitMasterView extends StatefulWidget {
  const UnitMasterView({super.key});

  @override
  State<UnitMasterView> createState() => _UnitMasterViewState();
}

class _UnitMasterViewState extends State<UnitMasterView> {
  List<UnitMasterModel> _allUnits = [];
  List<UnitMasterModel> _filteredUnits = [];
  bool _unitsLoading = true;
  final _unitSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUnits();
    _unitSearchCtrl.addListener(_applyUnitFilter);
  }

  @override
  void dispose() {
    _unitSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUnits() async {
    setState(() => _unitsLoading = true);
    final units = await UnitMasterService.getUnits();
    if (mounted) {
      setState(() {
        _allUnits = units;
        _unitsLoading = false;
        _applyUnitFilter();
      });
    }
  }

  void _applyUnitFilter() {
    final q = _unitSearchCtrl.text.trim().toLowerCase();
    setState(() {
      _filteredUnits = _allUnits.where((u) {
        return q.isEmpty ||
            u.name.toLowerCase().contains(q) ||
            u.description.toLowerCase().contains(q);
      }).toList();
    });
  }

  Future<void> _toggleDefaultUnit(UnitMasterModel unit) async {
    if (unit.isDefault) return; // Already default
    final ok = await UnitMasterService.setDefaultUnit(unit.id);
    if (mounted) {
      if (ok) {
        _loadUnits();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${unit.name}" is now the default unit.'),
            backgroundColor: success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to set default unit.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showUnitDialog({UnitMasterModel? existing}) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    bool saving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              backgroundColor: Colors.white,
              child: Container(
                width: 420,
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: pri.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.straighten_rounded, color: pri, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: TextWidget(
                              text: existing == null ? 'Add Unit' : 'Edit Unit',
                              fontsize: 18,
                              fontWeight: FontWeight.w600,
                              color: priText,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close_rounded),
                            iconSize: 20,
                            color: secText,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Headingtextwidget(text1: 'Unit Symbol/Name', text3: '*'),
                      const SizedBox(height: 6),
                      InputTextField(
                        controller: nameCtrl,
                        hintText: 'e.g. Kgs, MT, Nos, m',
                        isValidatorEnable: true,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Unit name is required' : null,
                      ),
                      const SizedBox(height: 16),
                      const Headingtextwidget(text1: 'Description (Optional)'),
                      const SizedBox(height: 6),
                      InputTextField(
                        controller: descCtrl,
                        hintText: 'e.g. Kilograms, Metric Tons, Pieces',
                        maxLines: 2,
                      ),
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                side: BorderSide(color: borderColor),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: TextWidget(text: 'Cancel', fontsize: 14, color: secText),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: saving
                                  ? null
                                  : () async {
                                      if (!formKey.currentState!.validate()) return;
                                      setLocal(() => saving = true);
                                      UnitMasterModel? result;
                                      if (existing == null) {
                                        result = await UnitMasterService.addUnit(
                                          nameCtrl.text.trim(),
                                          description: descCtrl.text.trim(),
                                        );
                                      } else {
                                        result = await UnitMasterService.updateUnit(
                                          existing.id,
                                          nameCtrl.text.trim(),
                                          description: descCtrl.text.trim(),
                                        );
                                      }
                                      if (!ctx.mounted) return;
                                      Navigator.pop(ctx);
                                      if (result != null) {
                                        _loadUnits();
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(existing == null
                                                ? 'Unit added successfully.'
                                                : 'Unit updated successfully.'),
                                            backgroundColor: success,
                                          ),
                                        );
                                      } else {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content:
                                                Text('Failed to save unit. Symbol/Name might already exist.'),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                      }
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: pri,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: saving
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white))
                                  : TextWidget(
                                      text: existing == null ? 'Add Unit' : 'Save Changes',
                                      fontsize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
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
        );
      },
    );
  }

  void _confirmDeleteUnit(UnitMasterModel unit) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Unit'),
        content: Text('Are you sure you want to delete unit "${unit.name}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: error),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await UnitMasterService.deleteUnit(unit.id);
              if (mounted) {
                if (ok) {
                  _loadUnits();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Unit "${unit.name}" deleted.'),
                        backgroundColor: success),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Failed to delete unit.'),
                        backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _buildDefaultToggle(UnitMasterModel unit) {
    return Center(
      child: Tooltip(
        message: unit.isDefault
            ? 'Current default unit'
            : 'Click to set "${unit.name}" as default unit',
        child: MouseRegion(
          cursor: unit.isDefault ? SystemMouseCursors.basic : SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => _toggleDefaultUnit(unit),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: unit.isDefault ? pri.withOpacity(0.08) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Compact modern toggle switch (36x20)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    width: 36,
                    height: 20,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: unit.isDefault ? pri : const Color(0xffD1D5DB),
                      boxShadow: unit.isDefault
                          ? [
                              BoxShadow(
                                color: pri.withOpacity(0.25),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      alignment: unit.isDefault ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x1F000000),
                              blurRadius: 2,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (unit.isDefault) ...[
                    const SizedBox(width: 8),
                    TextWidget(
                      text: 'Default',
                      fontsize: 11,
                      fontWeight: FontWeight.w600,
                      color: pri,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _headerCell(String label, {required int flex, TextAlign align = TextAlign.left}) {
    return Expanded(
      flex: flex,
      child: TextWidget(
        text: label,
        fontsize: 12,
        fontWeight: FontWeight.bold,
        color: priText,
        textAlign: align,
      ),
    );
  }

  Widget _dataCell(String value,
      {required int flex,
      FontWeight fontWeight = FontWeight.normal,
      Color? color,
      TextAlign align = TextAlign.left}) {
    return Expanded(
      flex: flex,
      child: TextWidget(
        text: value,
        fontsize: 13,
        fontWeight: fontWeight,
        color: color ?? priText,
        textAlign: align,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Unit Master',
      userName: 'Admin',
      userRole: 'admin',
      selectedIndex: 1,
      hideBackButton: true,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Page Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    TextWidget(
                      text: 'Manage units of measurement and toggle default display unit.',
                      fontsize: 13,
                      color: secText,
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: () => _showUnitDialog(),
                  icon: const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                  label: const TextWidget(
                    text: 'Add Unit',
                    fontsize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: pri,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Search Filter
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: TextField(
                controller: _unitSearchCtrl,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Search units...',
                  hintStyle: TextStyle(color: secText, fontSize: 14),
                  prefixIcon: Icon(Icons.search_rounded, color: secText, size: 20),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Units Data Table with Default Unit Switch Toggle
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      decoration: BoxDecoration(
                        color: lightBg,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                        border: Border(bottom: BorderSide(color: borderColor)),
                      ),
                      child: Row(
                        children: [
                          _headerCell('#', flex: 1),
                          _headerCell('Unit Name', flex: 3),
                          _headerCell('Description', flex: 4),
                          _headerCell('Default Unit', flex: 2, align: TextAlign.center),
                          _headerCell('Actions', flex: 2, align: TextAlign.center),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _unitsLoading
                          ? const Center(child: CircularProgressIndicator())
                          : _filteredUnits.isEmpty
                              ? Center(
                                  child: TextWidget(
                                    text: _unitSearchCtrl.text.isEmpty
                                        ? 'No units found.'
                                        : 'No units match your search.',
                                    fontsize: 14,
                                    color: secText,
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: _filteredUnits.length,
                                  separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                                  itemBuilder: (ctx, index) {
                                    final unit = _filteredUnits[index];
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                      color: index.isEven ? Colors.white : lightBg.withOpacity(0.5),
                                      child: Row(
                                        children: [
                                          _dataCell('${index + 1}', flex: 1, color: secText),
                                          _dataCell(unit.name, flex: 3, fontWeight: FontWeight.w600),
                                          _dataCell(
                                            unit.description.isEmpty ? '—' : unit.description,
                                            flex: 4,
                                            color: unit.description.isEmpty ? secText : priText,
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: _buildDefaultToggle(unit),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                IconButton(
                                                  onPressed: () => _showUnitDialog(existing: unit),
                                                  icon: Icon(Icons.edit_outlined, size: 18, color: pri),
                                                  tooltip: 'Edit',
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(),
                                                ),
                                                const SizedBox(width: 12),
                                                IconButton(
                                                  onPressed: () => _confirmDeleteUnit(unit),
                                                  icon: Icon(Icons.delete_outline, size: 18, color: error),
                                                  tooltip: 'Delete',
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(
                        color: lightBg,
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                        border: Border(top: BorderSide(color: borderColor)),
                      ),
                      child: Row(
                        children: [
                          TextWidget(text: 'Total: ${_filteredUnits.length} unit(s)', fontsize: 12, color: secText),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
