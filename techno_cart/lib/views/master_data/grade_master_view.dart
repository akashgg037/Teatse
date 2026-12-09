import 'package:flutter/material.dart';
import 'package:techno_cart/models/grade_master_model.dart';
import 'package:techno_cart/services/grade_master_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class GradeMasterView extends StatefulWidget {
  const GradeMasterView({super.key});

  @override
  State<GradeMasterView> createState() => _GradeMasterViewState();
}

class _GradeMasterViewState extends State<GradeMasterView> {
  List<GradeMasterModel> _allGrades = [];
  List<GradeMasterModel> _filteredGrades = [];
  bool _gradesLoading = true;
  final _gradeSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadGrades();
    _gradeSearchCtrl.addListener(_applyGradeFilter);
  }

  @override
  void dispose() {
    _gradeSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGrades() async {
    setState(() => _gradesLoading = true);
    final grades = await GradeMasterService.getGrades();
    if (mounted) {
      setState(() {
        _allGrades = grades;
        _gradesLoading = false;
        _applyGradeFilter();
      });
    }
  }

  void _applyGradeFilter() {
    final q = _gradeSearchCtrl.text.trim().toLowerCase();
    setState(() {
      _filteredGrades = _allGrades.where((g) {
        return q.isEmpty ||
            g.name.toLowerCase().contains(q) ||
            g.description.toLowerCase().contains(q);
      }).toList();
    });
  }

  void _showGradeDialog({GradeMasterModel? existing}) {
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
                            child: Icon(Icons.grade_rounded, color: pri, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: TextWidget(
                              text: existing == null ? 'Add Grade' : 'Edit Grade',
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
                      const Headingtextwidget(text1: 'Grade Name', text3: '*'),
                      const SizedBox(height: 6),
                      InputTextField(
                        controller: nameCtrl,
                        hintText: 'e.g. EN 24, SAE 4140, EN 8',
                        isValidatorEnable: true,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Grade name is required' : null,
                      ),
                      const SizedBox(height: 16),
                      const Headingtextwidget(text1: 'Description (Optional)'),
                      const SizedBox(height: 6),
                      InputTextField(
                        controller: descCtrl,
                        hintText: 'e.g. High tensile steel grade',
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
                                      GradeMasterModel? result;
                                      if (existing == null) {
                                        result = await GradeMasterService.addGrade(
                                          nameCtrl.text.trim(),
                                          description: descCtrl.text.trim(),
                                        );
                                      } else {
                                        result = await GradeMasterService.updateGrade(
                                          existing.id,
                                          nameCtrl.text.trim(),
                                          description: descCtrl.text.trim(),
                                        );
                                      }
                                      if (!ctx.mounted) return;
                                      Navigator.pop(ctx);
                                      if (result != null) {
                                        _loadGrades();
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(existing == null
                                                ? 'Grade added successfully.'
                                                : 'Grade updated successfully.'),
                                            backgroundColor: success,
                                          ),
                                        );
                                      } else {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content:
                                                Text('Failed to save grade. Name might already exist.'),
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
                                      text: existing == null ? 'Add Grade' : 'Save Changes',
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

  void _confirmDeleteGrade(GradeMasterModel grade) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Grade'),
        content: Text('Are you sure you want to delete grade "${grade.name}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: error),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await GradeMasterService.deleteGrade(grade.id);
              if (mounted) {
                if (ok) {
                  _loadGrades();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Grade "${grade.name}" deleted.'),
                        backgroundColor: success),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Failed to delete grade.'),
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
      pageTitle: 'Grade Master',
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
                      text: 'Manage material grades used in purchase orders.',
                      fontsize: 13,
                      color: secText,
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: () => _showGradeDialog(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const TextWidget(
                    text: 'Add Grade',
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
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: secText, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _gradeSearchCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Search grades...',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: TextStyle(fontSize: 13, color: priText),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Grades Data Table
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
                          _headerCell('Grade Name', flex: 3),
                          _headerCell('Description', flex: 5),
                          _headerCell('Actions', flex: 2, align: TextAlign.center),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _gradesLoading
                          ? const Center(child: CircularProgressIndicator())
                          : _filteredGrades.isEmpty
                              ? Center(
                                  child: TextWidget(
                                    text: _gradeSearchCtrl.text.isEmpty
                                        ? 'No grades found.'
                                        : 'No grades match your search.',
                                    fontsize: 14,
                                    color: secText,
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: _filteredGrades.length,
                                  separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                                  itemBuilder: (ctx, index) {
                                    final grade = _filteredGrades[index];
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                      color: index.isEven ? Colors.white : lightBg.withOpacity(0.5),
                                      child: Row(
                                        children: [
                                          _dataCell('${index + 1}', flex: 1, color: secText),
                                          _dataCell(grade.name, flex: 3, fontWeight: FontWeight.w600),
                                          _dataCell(
                                            grade.description.isEmpty ? '—' : grade.description,
                                            flex: 5,
                                            color: grade.description.isEmpty ? secText : priText,
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                IconButton(
                                                  onPressed: () => _showGradeDialog(existing: grade),
                                                  icon: Icon(Icons.edit_outlined, size: 18, color: pri),
                                                  tooltip: 'Edit',
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(),
                                                ),
                                                const SizedBox(width: 12),
                                                IconButton(
                                                  onPressed: () => _confirmDeleteGrade(grade),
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
                          TextWidget(text: 'Total: ${_filteredGrades.length} grade(s)', fontsize: 12, color: secText),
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
