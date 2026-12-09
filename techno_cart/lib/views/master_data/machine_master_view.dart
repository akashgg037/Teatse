import 'package:flutter/material.dart';
import 'package:techno_cart/models/machine_model.dart';
import 'package:techno_cart/services/machine_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/utils/error_dialog.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class MachineMasterView extends StatefulWidget {
  const MachineMasterView({super.key});

  @override
  State<MachineMasterView> createState() => _MachineMasterViewState();
}

class _MachineMasterViewState extends State<MachineMasterView> {
  List<MachineModel> _allMachines = [];
  List<MachineModel> _filteredMachines = [];
  bool _loading = true;
  String _selectedStatusFilter = 'All';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadMachines();
    _searchCtrl.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMachines() async {
    setState(() => _loading = true);
    final machines = await MachineService.getMachines();
    if (mounted) {
      setState(() {
        _allMachines = machines;
        _loading = false;
        _applyFilters();
      });
    }
  }

  void _applyFilters() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredMachines = _allMachines.where((m) {
        final matchesQuery = query.isEmpty ||
            m.code.toLowerCase().contains(query) ||
            m.name.toLowerCase().contains(query) ||
            m.type.toLowerCase().contains(query) ||
            m.location.toLowerCase().contains(query) ||
            m.serialNumber.toLowerCase().contains(query);

        final mStatus = m.status.toLowerCase().trim();
        final fStatus = _selectedStatusFilter.toLowerCase().trim();

        bool matchesStatus = false;
        if (_selectedStatusFilter == 'All') {
          matchesStatus = true;
        } else if (_selectedStatusFilter == 'Available') {
          matchesStatus = mStatus == 'available' || mStatus == 'active' || mStatus == 'idle' || mStatus == '';
        } else if (_selectedStatusFilter == 'In Use') {
          matchesStatus = mStatus == 'in use' || mStatus == 'in_use' || mStatus == 'running' || mStatus == 'busy';
        } else if (_selectedStatusFilter == 'Maintenance') {
          matchesStatus = mStatus == 'maintenance' || mStatus.contains('maint') || mStatus.contains('breakdown') || mStatus.contains('repair');
        } else if (_selectedStatusFilter == 'Scrap') {
          matchesStatus = mStatus == 'scrap' || mStatus.contains('scrap') || mStatus == 'inactive' || mStatus == 'retired';
        } else {
          matchesStatus = mStatus == fStatus;
        }

        return matchesQuery && matchesStatus;
      }).toList();
    });
  }

  // ─── ADD MACHINE MODAL ───────────────────────────────────────────────────
  void _showAddMachineModal() {
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final typeCtrl = TextEditingController();
    final serialCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final capacityCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String addStatus = 'Available';
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: EdgeInsets.only(
            left: 24, right: 24, top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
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
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: pri.withOpacity(0.1), shape: BoxShape.circle),
                            child: Icon(Icons.precision_manufacturing_rounded, color: pri, size: 22),
                          ),
                          const SizedBox(width: 10),
                          TextWidget(text: 'Add Machine Details', fontsize: titleMedium, fontWeight: bold, color: priText),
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
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Machine Code', text3: '*'),
                            const SizedBox(height: 6),
                            InputTextField(
                              controller: codeCtrl,
                              hintText: 'e.g. MCH-001',
                              isValidatorEnable: true,
                              validator: (val) => val == null || val.trim().isEmpty ? 'Enter machine code' : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Machine Name', text3: '*'),
                            const SizedBox(height: 6),
                            InputTextField(
                              controller: nameCtrl,
                              hintText: 'e.g. CNC Lathe Alpha',
                              isValidatorEnable: true,
                              validator: (val) => val == null || val.trim().isEmpty ? 'Enter machine name' : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Machine Type'),
                            const SizedBox(height: 6),
                            InputTextField(controller: typeCtrl, hintText: 'e.g. CNC'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Serial Number'),
                            const SizedBox(height: 6),
                            InputTextField(controller: serialCtrl, hintText: 'e.g. SN-9942'),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Location'),
                            const SizedBox(height: 6),
                            InputTextField(controller: locationCtrl, hintText: 'e.g. Shop Floor Bay 1'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Capacity / Specs'),
                            const SizedBox(height: 6),
                            InputTextField(controller: capacityCtrl, hintText: 'e.g. 5000 RPM'),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Headingtextwidget(text1: 'Status'),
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
                        value: addStatus,
                        isExpanded: true,
                        items: ['Available', 'In Use', 'Maintenance', 'Scrap'].map((s) {
                          return DropdownMenuItem<String>(
                            value: s,
                            child: TextWidget(text: s, fontsize: bodyMedium, color: priText),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => addStatus = val);
                          }
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: saving
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setModalState(() => saving = true);
                              try {
                                final newMachine = MachineModel(
                                  code: codeCtrl.text.trim(),
                                  name: nameCtrl.text.trim(),
                                  type: typeCtrl.text.trim().isEmpty ? 'General' : typeCtrl.text.trim(),
                                  serialNumber: serialCtrl.text.trim(),
                                  location: locationCtrl.text.trim().isEmpty ? 'Factory Floor' : locationCtrl.text.trim(),
                                  capacity: capacityCtrl.text.trim(),
                                  status: addStatus,
                                  notes: notesCtrl.text.trim(),
                                );
                                await MachineService.addMachine(newMachine);
                                if (mounted) {
                                  Navigator.pop(ctx);
                                  await _loadMachines();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: const Text('Machine added successfully!'), backgroundColor: accentGreen),
                                  );
                                }
                              } catch (e) {
                                setModalState(() => saving = false);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error adding machine: $e'), backgroundColor: accentRed),
                                );
                              }
                            },
                      child: saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : TextWidget(text: 'Save Machine Details', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── EDIT MACHINE MODAL ──────────────────────────────────────────────────
  void _showEditModal(MachineModel machine) {
    final codeC = TextEditingController(text: machine.code);
    final nameC = TextEditingController(text: machine.name);
    final typeC = TextEditingController(text: machine.type);
    final serialC = TextEditingController(text: machine.serialNumber);
    final locationC = TextEditingController(text: machine.location);
    final capacityC = TextEditingController(text: machine.capacity);
    final notesC = TextEditingController(text: machine.notes);
    String currentStatus = machine.status;
    bool modalSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: EdgeInsets.only(
            left: 24, right: 24, top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextWidget(text: 'Edit Machine Details', fontsize: titleMedium, fontWeight: bold, color: priText),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 12),
                const Headingtextwidget(text1: 'Machine Code'),
                const SizedBox(height: 6),
                InputTextField(controller: codeC, hintText: 'e.g. MCH-001'),
                const SizedBox(height: 12),
                const Headingtextwidget(text1: 'Machine Name'),
                const SizedBox(height: 6),
                InputTextField(controller: nameC, hintText: 'e.g. CNC Lathe Alpha'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Headingtextwidget(text1: 'Machine Type'),
                          const SizedBox(height: 6),
                          InputTextField(controller: typeC, hintText: 'e.g. CNC'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Headingtextwidget(text1: 'Serial Number'),
                          const SizedBox(height: 6),
                          InputTextField(controller: serialC, hintText: 'e.g. SN-9942'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Headingtextwidget(text1: 'Location'),
                          const SizedBox(height: 6),
                          InputTextField(controller: locationC, hintText: 'e.g. Bay 2'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Headingtextwidget(text1: 'Capacity / Specs'),
                          const SizedBox(height: 6),
                          InputTextField(controller: capacityC, hintText: 'e.g. 5000 RPM'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Headingtextwidget(text1: 'Machine Status'),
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
                      value: ['Available', 'In Use', 'Maintenance', 'Scrap'].contains(currentStatus) ? currentStatus : 'Available',
                      isExpanded: true,
                      items: ['Available', 'In Use', 'Maintenance', 'Scrap'].map((s) {
                        return DropdownMenuItem<String>(
                          value: s,
                          child: TextWidget(text: s, fontsize: bodyMedium, color: priText),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => currentStatus = val);
                        }
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: pri,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: modalSaving
                        ? null
                        : () async {
                            setModalState(() => modalSaving = true);
                            try {
                              final updated = machine.copyWith(
                                code: codeC.text.trim(),
                                name: nameC.text.trim(),
                                type: typeC.text.trim(),
                                serialNumber: serialC.text.trim(),
                                location: locationC.text.trim(),
                                capacity: capacityC.text.trim(),
                                status: currentStatus,
                                notes: notesC.text.trim(),
                              );
                              await MachineService.updateMachine(updated);
                              if (mounted) {
                                Navigator.pop(ctx);
                                _loadMachines();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Machine updated successfully!')),
                                );
                              }
                            } catch (e) {
                              setModalState(() => modalSaving = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error updating: $e'), backgroundColor: accentRed),
                              );
                            }
                          },
                    child: modalSaving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : TextWidget(text: 'Save Changes', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(MachineModel machine) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: TextWidget(text: 'Delete Machine', fontsize: titleSmall, fontWeight: bold, color: priText),
        content: TextWidget(
          text: 'Are you sure you want to delete machine "${machine.name}" (${machine.code})?',
          fontsize: bodyMedium,
          color: secText,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: accentRed),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await MachineService.deleteMachine(machine.id);
                if (mounted) {
                  _loadMachines();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Machine deleted')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  showCustomErrorDialog(
                    context,
                    title: 'Cannot Delete Machine',
                    error: e,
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

  void _markStatus(MachineModel machine, String newStatus) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: TextWidget(text: 'Change Machine Status', fontsize: titleSmall, fontWeight: bold, color: priText),
        content: TextWidget(
          text: 'Are you sure you want to mark "${machine.name}" as $newStatus?',
          fontsize: bodyMedium,
          color: secText,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: pri),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await MachineService.updateMachineStatus(machine.id, newStatus);
                if (mounted) {
                  _loadMachines();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Machine marked as $newStatus')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  showCustomErrorDialog(
                    context,
                    title: 'Cannot Update Status',
                    error: e,
                  );
                }
              }
            },
            child: const Text('Confirm', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Machine Master',
      userName: 'Admin',
      userRole: 'admin',
      selectedIndex: 10,
      hideBackButton: true,
      child: Column(
        children: [
          // Search & Filter Header with Add Machine Details Button
          Container(
            padding: const EdgeInsets.all(16),
            color: lightBg,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText: 'Search machine by code, name, type, location...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    _applyFilters();
                                  },
                                )
                              : null,
                          fillColor: Colors.white,
                          filled: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: secText,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.pushNamed(context, '/inventory/machine-history'),
                      icon: const Icon(Icons.history_rounded, color: Colors.white),
                      label: TextWidget(text: 'View History', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _showAddMachineModal,
                      icon: const Icon(Icons.add_rounded, color: Colors.white),
                      label: TextWidget(text: 'Add Machine Details', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'Available', 'In Use', 'Maintenance', 'Scrap'].map((status) {
                      final isSelected = _selectedStatusFilter == status;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: isSelected,
                          label: Text(status),
                          selectedColor: pri.withOpacity(0.15),
                          checkmarkColor: pri,
                          labelStyle: TextStyle(
                            color: isSelected ? pri : priText,
                            fontWeight: isSelected ? bold : normal,
                          ),
                          onSelected: (selected) {
                            setState(() {
                              _selectedStatusFilter = status;
                              _applyFilters();
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          // Main Machine List View
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _filteredMachines.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.precision_manufacturing_outlined, size: 64, color: hintColor),
                            const SizedBox(height: 12),
                            TextWidget(text: 'No Machines Found', fontsize: titleSmall, fontWeight: bold, color: priText),
                            const SizedBox(height: 6),
                            TextWidget(text: 'Try adjusting your search or add a new machine.', fontsize: bodySmall, color: secText),
                          ],
                        ),
                      )
                    : _buildMachineTable(),
          ),
        ],
      ),
    );
  }

  Widget _buildMachineTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(secBg),
          columnSpacing: 24,
          columns: [
            DataColumn(label: TextWidget(text: 'Machine Code', fontsize: bodySmall, fontWeight: bold, color: priText)),
            DataColumn(label: TextWidget(text: 'Machine Name', fontsize: bodySmall, fontWeight: bold, color: priText)),
            DataColumn(label: TextWidget(text: 'Type', fontsize: bodySmall, fontWeight: bold, color: priText)),
            DataColumn(label: TextWidget(text: 'Serial Number', fontsize: bodySmall, fontWeight: bold, color: priText)),
            DataColumn(label: TextWidget(text: 'Location', fontsize: bodySmall, fontWeight: bold, color: priText)),
            DataColumn(label: TextWidget(text: 'Specs / Capacity', fontsize: bodySmall, fontWeight: bold, color: priText)),
            DataColumn(label: TextWidget(text: 'Status', fontsize: bodySmall, fontWeight: bold, color: priText)),
            DataColumn(label: TextWidget(text: 'Actions', fontsize: bodySmall, fontWeight: bold, color: priText)),
          ],
          rows: _filteredMachines.map((m) {
            Color statusColor;
            IconData statusIcon;
            switch (m.status) {
              case 'Available':
                statusColor = accentGreen;
                statusIcon = Icons.check_circle_outline_rounded;
                break;
              case 'In Use':
                statusColor = Colors.blue;
                statusIcon = Icons.autorenew_rounded;
                break;
              case 'Maintenance':
                statusColor = accentAmber;
                statusIcon = Icons.build_rounded;
                break;
              default:
                statusColor = accentRed;
                statusIcon = Icons.cancel_outlined;
            }

            return DataRow(cells: [
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: ter.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: TextWidget(text: m.code, fontsize: 11, fontWeight: bold, color: ter),
                ),
              ),
              DataCell(TextWidget(text: m.name, fontsize: 12, fontWeight: semiBold, color: priText)),
              DataCell(TextWidget(text: m.type.isNotEmpty ? m.type : '—', fontsize: 12, color: secText)),
              DataCell(TextWidget(text: m.serialNumber.isNotEmpty ? m.serialNumber : '—', fontsize: 12, color: secText)),
              DataCell(TextWidget(text: m.location.isNotEmpty ? m.location : '—', fontsize: 12, color: secText)),
              DataCell(TextWidget(text: m.capacity.isNotEmpty ? m.capacity : '—', fontsize: 12, color: secText)),
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 12, color: statusColor),
                      const SizedBox(width: 4),
                      TextWidget(text: m.status, fontsize: 10, fontWeight: bold, color: statusColor),
                    ],
                  ),
                ),
              ),
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (m.status == 'Available' || m.status == 'In Use') ...[
                      IconButton(
                        icon: Icon(Icons.build_circle_outlined, color: accentAmber, size: 22),
                        onPressed: () => _markStatus(m, 'Maintenance'),
                        tooltip: 'Move to Maintenance',
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(6),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: Icon(Icons.power_settings_new_rounded, color: hintColor, size: 22),
                        onPressed: () => _markStatus(m, 'Scrap'),
                        tooltip: 'Mark as Scrap',
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(6),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (m.status == 'Maintenance' || m.status == 'Scrap') ...[
                      IconButton(
                        icon: Icon(Icons.check_circle_outline_rounded, color: accentGreen, size: 22),
                        onPressed: () => _markStatus(m, 'Available'),
                        tooltip: 'Mark as Available',
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(6),
                      ),
                      const SizedBox(width: 8),
                    ],
                    IconButton(
                      icon: Icon(Icons.edit_outlined, color: pri, size: 22),
                      onPressed: () => _showEditModal(m),
                      tooltip: 'Edit Machine',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(6),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(Icons.delete_outline_rounded, color: accentRed, size: 22),
                      onPressed: () => _confirmDelete(m),
                      tooltip: 'Delete Machine',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(6),
                    ),
                  ],
                ),
              ),
            ]);
          }).toList(),
        ),
      ),
    );
  }
}
