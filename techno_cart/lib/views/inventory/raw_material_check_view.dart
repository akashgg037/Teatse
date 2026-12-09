import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:techno_cart/responsive.dart';
// ignore: avoid_web_libraries_in_flutter
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/step_progress_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/services/unit_master_service.dart';
import 'package:techno_cart/services/grade_master_service.dart';
import 'package:techno_cart/services/inventory_service.dart';
import 'package:techno_cart/models/inventory_model.dart';
import 'package:techno_cart/utils/error_dialog.dart';

class RawMaterialCheckView extends StatefulWidget {
  const RawMaterialCheckView({super.key});

  @override
  State<RawMaterialCheckView> createState() => _RawMaterialCheckViewState();
}

class _RawMaterialCheckViewState extends State<RawMaterialCheckView> {
  List<RawMaterialModel> _materials = [];
  bool _loading = true;
  String _defaultUnit = 'Kgs';
  List<String> _unitMasterOptions = [];
  List<String> _gradeOptions = [];
  String _searchQuery = '';
  int _currentPage = 1;
  int _rowsPerPage = 10;
  final List<int> _availableRowsPerPage = [10, 25, 50, 100];

  @override
  void initState() {
    super.initState();
    _loadMaterials();
  }

  Future<void> _loadMaterials() async {
    setState(() => _loading = true);
    
    // Fetch default unit & unit list from Unit Master
    final units = await UnitMasterService.getUnits();
    if (units.isNotEmpty) {
      _unitMasterOptions = units.map((u) => u.name).toList();
      final defaultUnitObj = units.where((u) => u.isDefault).firstOrNull;
      if (defaultUnitObj != null) {
        _defaultUnit = defaultUnitObj.name;
      }
    } else {
      _unitMasterOptions = ['Kgs', 'M', 'FT', 'IN', 'MM', 'CM', 'Nos', 'PCS', 'MT'];
    }

    // Fetch grades from Grade Master
    final grades = await GradeMasterService.getGrades();
    _gradeOptions = grades.map((g) => g.name).toList();

    var data = await InventoryService.getRawMaterials();
    if (data.isEmpty) {
      // If collection is empty, trigger sync of existing POs automatically
      await InventoryService.syncFromPOs();
      data = await InventoryService.getRawMaterials();
    }
    setState(() {
      _materials = data;
      _loading = false;
    });
  }

  void _proceed() {
    Navigator.pushNamed(context, '/inventory/kit-check');
  }

  bool get _canShowActions {
    final role = (ApiService.userRole ?? '').toLowerCase().trim();
    return role == 'admin' || role == 'manager';
  }

  @override
  Widget build(BuildContext context) {
    final isMobileOrTab = !kIsWeb || Responsive.isMobile(context) || Responsive.isTab(context);
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    final filtered = _searchQuery.isEmpty 
      ? _materials 
      : _materials.where((m) {
          final nameMatch = m.name.toLowerCase().contains(_searchQuery);
          final supMatch = (m.supplier ?? '').toLowerCase().contains(_searchQuery);
          final gradeMatch = (m.grade ?? '').toLowerCase().contains(_searchQuery);
          return nameMatch || supMatch || gradeMatch;
        }).toList();

    final totalItems = filtered.length;
    final totalPages = (totalItems / _rowsPerPage).ceil() == 0 ? 1 : (totalItems / _rowsPerPage).ceil();
    if (_currentPage > totalPages) {
      _currentPage = totalPages;
    }
    final startIndex = (_currentPage - 1) * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage > totalItems) ? totalItems : startIndex + _rowsPerPage;
    final pagedMaterials = totalItems > 0 ? filtered.sublist(startIndex, endIndex) : <RawMaterialModel>[];

    return AppShell(
      pageTitle: 'Inventory',
      userName: 'Admin User',
      userRole: ApiService.userRole ?? 'admin',
      selectedIndex: 4,
      hideBackButton: true,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(isMobileOrTab ? 14 : 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isMobileOrTab) ...[
                          Text(
                            'Raw Material Stock Availability',
                            style: TextStyle(
                              fontSize: titleMedium,
                              fontWeight: bold,
                              color: priText,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blueGrey.shade700,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                ),
                                icon: const Icon(Icons.history_rounded, size: 16),
                                label: const Text(
                                  'Material Issue History',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                                onPressed: () => Navigator.pushNamed(context, '/inventory/raw-history'),
                              ),
                              if (_canShowActions)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: pri,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  ),
                                  icon: const Icon(Icons.add_circle_rounded, size: 16),
                                  label: const Text(
                                    'Add Raw Material',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                  ),
                                  onPressed: () => _showAddEditMaterialDialog(null),
                                ),
                            ],
                          ),
                        ] else ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Text(
                                  'Raw Material Stock Availability',
                                  style: TextStyle(
                                    fontSize: titleMedium,
                                    fontWeight: bold,
                                    color: priText,
                                  ),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.blueGrey.shade700,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                                    ),
                                    icon: const Icon(Icons.history_rounded, size: 16),
                                    label: const Text(
                                      'Material Issue History',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                    onPressed: () => Navigator.pushNamed(context, '/inventory/raw-history'),
                                  ),
                                  if (_canShowActions) ...[
                                    const SizedBox(width: 10),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: pri,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                                      ),
                                      icon: const Icon(Icons.add_circle_rounded, size: 16),
                                      label: const Text(
                                        'Add Raw Material',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                      onPressed: () => _showAddEditMaterialDialog(null),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: priBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                            boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 6)],
                          ),
                          child: TextField(
                            style: TextStyle(fontSize: bodyMedium, color: priText),
                            decoration: InputDecoration(
                              hintText: 'Search by Material Name, Supplier, or Grade...',
                              hintStyle: TextStyle(fontSize: bodySmall, color: hintColor),
                              prefixIcon: Icon(Icons.search_rounded, color: secText, size: 20),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onChanged: (val) {
                              setState(() {
                                _searchQuery = val.toLowerCase();
                                _currentPage = 1;
                              });
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            if (isMobile || constraints.maxWidth < 700) {
                              if (pagedMaterials.isEmpty) {
                                return const Padding(
                                  padding: EdgeInsets.all(32.0),
                                  child: Center(child: Text('No materials found matching your search.', style: TextStyle(color: hintColor))),
                                );
                              }
                              return Column(
                                children: pagedMaterials.map((m) {
                                  final isOutOfStock = m.availableQty <= 0;
                                  final isLow = m.minStockLevel > 0 && m.availableQty < m.minStockLevel;
                                  String statusText = 'Available';
                                  Color statusColor = success;
                                  if (isOutOfStock) {
                                    statusText = 'Out of Stock';
                                    statusColor = Colors.red;
                                  } else if (isLow) {
                                    statusText = 'Low Stock';
                                    statusColor = Colors.orange;
                                  }
                                  final converted = _getConvertedQty(m);
                                  final approxWeight = _calculateWeightApprox(m);

                                  return InkWell(
                                    onTap: () => _showMaterialViewDialog(m),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 10),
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
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                m.name,
                                                style: TextStyle(
                                                  fontSize: bodyMedium,
                                                  fontWeight: bold,
                                                  color: priText,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: statusColor.withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                statusText,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: bold,
                                                  color: statusColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                'Supplier: ${m.supplier ?? 'Not Specified'}',
                                                style: TextStyle(fontSize: bodySmall, color: secText),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (m.grade != null && m.grade!.isNotEmpty) ...[
                                              const SizedBox(width: 8),
                                              Text(
                                                'Grade: ${m.grade}',
                                                style: TextStyle(fontSize: bodySmall, color: secText),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Qty: ${converted.toStringAsFixed(converted % 1 == 0 ? 0 : 2)} $_defaultUnit (${m.pieces} Nos)',
                                              style: TextStyle(
                                                fontSize: bodySmall,
                                                fontWeight: bold,
                                                color: priText,
                                              ),
                                            ),
                                            if (approxWeight > 0)
                                              Text(
                                                '≈ ${approxWeight.toStringAsFixed(approxWeight % 1 == 0 ? 0 : 2)} kg',
                                                style: TextStyle(fontSize: 11, color: secText),
                                              ),
                                          ],
                                        ),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              );
                            }

                            // Wide screen flat table (No outer container card)
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  child: Row(
                                    children: [
                                      const Expanded(flex: 3, child: Text('Material Name', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151)))),
                                      const Expanded(flex: 4, child: Text('Supplier', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151)))),
                                      const Expanded(flex: 2, child: Text('Grade', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151)))),
                                      const Expanded(flex: 2, child: Text('Size', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151)))),
                                      const Expanded(flex: 2, child: Text('Available Qty', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151)))),
                                      const Expanded(flex: 2, child: Text('Pieces', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151)))),
                                      const Expanded(flex: 2, child: Text('Status', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151)))),
                                      if (_canShowActions)
                                        const SizedBox(width: 120, child: Text('Actions', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151)))),
                                    ],
                                  ),
                                ),
                                const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),
                                if (pagedMaterials.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.all(40.0),
                                    child: Center(
                                      child: Text(
                                        'No materials found matching your search.',
                                        style: TextStyle(color: hintColor, fontSize: 13),
                                      ),
                                    ),
                                  )
                                else
                                  ListView.separated(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemCount: pagedMaterials.length,
                                    separatorBuilder: (_, __) => const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),
                                    itemBuilder: (_, i) {
                                      final m = pagedMaterials[i];
                                      final converted = _getConvertedQty(m);
                                      final approxWeight = _calculateWeightApprox(m);
                                      final isOutOfStock = m.availableQty <= 0;
                                      final isLow = m.minStockLevel > 0 && m.availableQty < m.minStockLevel;

                                      return InkWell(
                                        onTap: () => _showMaterialViewDialog(m),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                          child: Row(
                                            children: [
                                              // Material Name (Bold Dark Text)
                                              Expanded(
                                                flex: 3,
                                                child: Text(
                                                  m.name,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF111827)),
                                                ),
                                              ),
                                              // Supplier (Full text, dark readable color)
                                              Expanded(
                                                flex: 4,
                                                child: Text(
                                                  m.supplier ?? 'Not Specified',
                                                  style: const TextStyle(color: Color(0xFF374151), fontSize: 13),
                                                ),
                                              ),
                                              // Grade
                                              Expanded(
                                                flex: 2,
                                                child: Text(
                                                  m.grade?.isNotEmpty == true ? m.grade! : '—',
                                                  style: const TextStyle(color: Color(0xFF374151), fontSize: 13),
                                                ),
                                              ),
                                              // Size
                                              Expanded(
                                                flex: 2,
                                                child: Text(
                                                  m.size.isNotEmpty ? m.size : '—',
                                                  style: const TextStyle(color: Color(0xFF374151), fontSize: 13),
                                                ),
                                              ),
                                              // Available Qty
                                              Expanded(
                                                flex: 2,
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    Text(
                                                      '${converted.toStringAsFixed(converted % 1 == 0 ? 0 : 2)} $_defaultUnit',
                                                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF111827), fontSize: 13),
                                                    ),
                                                    if (approxWeight > 0)
                                                      Text(
                                                        '≈ ${approxWeight.toStringAsFixed(approxWeight % 1 == 0 ? 0 : 2)} Kgs',
                                                        style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              // Pieces
                                              Expanded(
                                                flex: 2,
                                                child: Text(
                                                  '${m.pieces} Nos',
                                                  style: const TextStyle(color: Color(0xFF374151), fontSize: 13),
                                                ),
                                              ),
                                              // Status Capsule Pill
                                              Expanded(
                                                flex: 2,
                                                child: Align(
                                                  alignment: Alignment.centerLeft,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: isOutOfStock
                                                          ? const Color(0xFFFEE2E2)
                                                          : (isLow ? const Color(0xFFFEF3C7) : const Color(0xFFE6F4EA)),
                                                      borderRadius: BorderRadius.circular(16),
                                                    ),
                                                    child: Text(
                                                      isOutOfStock ? 'Out of Stock' : (isLow ? 'Low Stock' : 'Available'),
                                                      style: TextStyle(
                                                        color: isOutOfStock
                                                            ? const Color(0xFFDC2626)
                                                            : (isLow ? const Color(0xFFD97706) : const Color(0xFF0F9D58)),
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              // Actions
                                              if (_canShowActions)
                                                SizedBox(
                                                  width: 120,
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      IconButton(
                                                        icon: Icon(Icons.visibility_outlined, size: 19, color: pri),
                                                        tooltip: 'View Details',
                                                        padding: EdgeInsets.zero,
                                                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                                        onPressed: () => _showMaterialViewDialog(m),
                                                      ),
                                                      IconButton(
                                                        icon: const Icon(Icons.edit_outlined, size: 19, color: Color(0xFF2563EB)),
                                                        tooltip: 'Edit Details',
                                                        padding: EdgeInsets.zero,
                                                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                                        onPressed: () => _showAddEditMaterialDialog(m),
                                                      ),
                                                      IconButton(
                                                        icon: const Icon(Icons.delete_outline_rounded, size: 19, color: Color(0xFFDC2626)),
                                                        tooltip: 'Delete Material',
                                                        padding: EdgeInsets.zero,
                                                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                                        onPressed: () => _confirmDelete(m),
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
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                _buildPagination(totalItems, totalPages, startIndex, endIndex),
              ],
            ),
    );
  }

  // --- Pagination Widget (Matching Tool Master Bottom Bar) ---
  Widget _buildPagination(int totalItems, int totalPages, int startIndex, int endIndex) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isSmall = constraints.maxWidth < 650;
          if (isSmall) {
            return Column(
              children: [
                Text(
                  totalItems == 0
                      ? 'Showing 0 materials'
                      : 'Showing ${startIndex + 1} to $endIndex of $totalItems materials',
                  style: TextStyle(fontSize: 12, fontWeight: semiBold, color: secText),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.first_page_rounded, size: 20),
                      color: _currentPage > 1 ? pri : hintColor,
                      onPressed: _currentPage > 1 ? () => setState(() => _currentPage = 1) : null,
                      tooltip: 'First Page',
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded, size: 20),
                      color: _currentPage > 1 ? pri : hintColor,
                      onPressed: _currentPage > 1 ? () => setState(() => _currentPage--) : null,
                      tooltip: 'Previous Page',
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: pri.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Page $_currentPage of $totalPages',
                        style: TextStyle(fontSize: 12, fontWeight: bold, color: pri),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded, size: 20),
                      color: _currentPage < totalPages ? pri : hintColor,
                      onPressed: _currentPage < totalPages ? () => setState(() => _currentPage++) : null,
                      tooltip: 'Next Page',
                    ),
                    IconButton(
                      icon: const Icon(Icons.last_page_rounded, size: 20),
                      color: _currentPage < totalPages ? pri : hintColor,
                      onPressed: _currentPage < totalPages ? () => setState(() => _currentPage = totalPages) : null,
                      tooltip: 'Last Page',
                    ),
                  ],
                ),
              ],
            );
          }

          return Row(
            children: [
              // Left: Showing X to Y of Z
              Text(
                totalItems == 0
                    ? 'Showing 0 materials'
                    : 'Showing ${startIndex + 1} to $endIndex of $totalItems materials',
                style: TextStyle(fontSize: 12, fontWeight: semiBold, color: secText),
              ),
              const Spacer(),

              // Right: Rows per page selector
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Rows per page:', style: TextStyle(fontSize: 12, color: secText)),
                  const SizedBox(width: 8),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: borderColor),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _rowsPerPage,
                        isDense: true,
                        style: TextStyle(fontSize: 12, fontWeight: bold, color: priText),
                        items: _availableRowsPerPage.map((n) {
                          return DropdownMenuItem<int>(
                            value: n,
                            child: Text('$n'),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _rowsPerPage = val;
                              _currentPage = 1;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 20),

              // First & Prev
              IconButton(
                icon: const Icon(Icons.first_page_rounded, size: 20),
                color: _currentPage > 1 ? pri : hintColor,
                onPressed: _currentPage > 1 ? () => setState(() => _currentPage = 1) : null,
                tooltip: 'First Page',
              ),
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                color: _currentPage > 1 ? pri : hintColor,
                onPressed: _currentPage > 1 ? () => setState(() => _currentPage--) : null,
                tooltip: 'Previous Page',
              ),

              // Page Number Indicator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Page $_currentPage of $totalPages',
                  style: TextStyle(fontSize: 12, fontWeight: bold, color: pri),
                ),
              ),

              // Next & Last
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                color: _currentPage < totalPages ? pri : hintColor,
                onPressed: _currentPage < totalPages ? () => setState(() => _currentPage++) : null,
                tooltip: 'Next Page',
              ),
              IconButton(
                icon: const Icon(Icons.last_page_rounded, size: 20),
                color: _currentPage < totalPages ? pri : hintColor,
                onPressed: _currentPage < totalPages ? () => setState(() => _currentPage = totalPages) : null,
                tooltip: 'Last Page',
              ),
            ],
          );
        },
      ),
    );
  }

  // ── Delete confirmation ───────────────────────────────────────────────────
  void _confirmDelete(RawMaterialModel m) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white,
        constraints: const BoxConstraints(maxWidth: 480),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: error.withOpacity(0.12), shape: BoxShape.circle),
              child: Icon(Icons.delete_forever_rounded, color: error, size: 24),
            ),
            const SizedBox(width: 12),
            const Text('Delete Raw Material', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF111827))),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Are you sure you want to permanently remove this raw material item?', style: TextStyle(fontSize: 13, color: Color(0xFF4B5563))),
              const SizedBox(height: 12),
              Container(
                width: double.maxFinite,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF111827))),
                    const SizedBox(height: 4),
                    Text('${m.availableQty} ${m.unit} | Grade: ${m.grade ?? 'N/A'}', style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFD1D5DB)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              setState(() => _loading = true);
              try {
                await InventoryService.deleteRawMaterial(m.id);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('"${m.name}" deleted successfully'),
                      backgroundColor: Colors.green,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  showCustomErrorDialog(
                    context,
                    title: 'Cannot Delete Raw Material',
                    error: e,
                  );
                }
              } finally {
                if (mounted) {
                  await _loadMaterials();
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: error,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Delete', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ── View Material Details Dialog (Read-only UI) ──────────────────────────
  void _showMaterialViewDialog(RawMaterialModel m) {
    final isOutOfStock = m.availableQty <= 0;
    final isLow = m.minStockLevel > 0 && m.availableQty < m.minStockLevel;
    final converted = _getConvertedQty(m);
    final approxWeight = _calculateWeightApprox(m);

    String statusText = 'Available';
    Color statusColor = const Color(0xFF0F9D58);
    Color statusBg = const Color(0xFFE6F4EA);
    if (isOutOfStock) {
      statusText = 'Out of Stock';
      statusColor = const Color(0xFFDC2626);
      statusBg = const Color(0xFFFEE2E2);
    } else if (isLow) {
      statusText = 'Low Stock';
      statusColor = const Color(0xFFD97706);
      statusBg = const Color(0xFFFEF3C7);
    }

    final shapeVal = (m.shape ?? '').trim().toLowerCase();
    final radVal = double.tryParse(m.radius ?? '') ?? 0.0;
    final wdVal = double.tryParse(m.width ?? '') ?? 0.0;
    final thVal = double.tryParse(m.thickness ?? '') ?? 0.0;
    final szVal = double.tryParse(m.size.replaceAll(RegExp(r'[^\d\.]'), '')) ?? 0.0;

    double weightPerMeter = 0.0;
    if (shapeVal == 'round') {
      final dia = radVal > 0 ? (radVal * 2.0) : szVal;
      if (dia > 0) weightPerMeter = (dia * dia) / 162.0;
    } else if (shapeVal == 'flat') {
      if (wdVal > 0 && thVal > 0) weightPerMeter = wdVal * thVal * 0.00785;
    } else {
      if (szVal > 0) weightPerMeter = (szVal * szVal) / 162.0;
    }

    double liveMeters = 0.0;
    double liveFeet = 0.0;
    double liveInches = 0.0;
    double liveCm = 0.0;

    final normUnit = m.unit.trim().toUpperCase();
    final unitIsWeight = (normUnit == 'KGS' || normUnit == 'KG' || normUnit == 'MT' || normUnit == 'METRIC TON' || normUnit == 'TON');
    final unitIsLength = (normUnit == 'M' || normUnit == 'FT' || normUnit == 'IN' || normUnit == 'MM' || normUnit == 'CM');

    if (unitIsWeight) {
      final weightKgs = (normUnit == 'MT' || normUnit == 'METRIC TON' || normUnit == 'TON') ? m.availableQty * 1000.0 : m.availableQty;
      if (weightPerMeter > 0) {
        liveMeters = weightKgs / weightPerMeter;
        liveFeet = liveMeters * 3.28084;
        liveInches = liveMeters * 39.3701;
        liveCm = liveMeters * 100.0;
      }
    } else if (unitIsLength) {
      if (normUnit == 'M') liveMeters = m.availableQty;
      else if (normUnit == 'FT') liveMeters = m.availableQty * 0.3048;
      else if (normUnit == 'IN') liveMeters = m.availableQty * 0.0254;
      else if (normUnit == 'MM') liveMeters = m.availableQty / 1000.0;
      else if (normUnit == 'CM') liveMeters = m.availableQty / 100.0;

      liveFeet = liveMeters / 0.3048;
      liveInches = liveMeters * 39.3701;
      liveCm = liveMeters * 100.0;
    }

    final isMobile = !kIsWeb || Responsive.isMobile(context);

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: priBg,
          elevation: 10,
          insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 40, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          contentPadding: EdgeInsets.all(isMobile ? 16 : 24),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.inventory_2_outlined, color: pri, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(text: 'Material Details', fontsize: titleMedium, fontWeight: bold, color: priText),
                    const SizedBox(height: 2),
                    TextWidget(text: m.name, fontsize: bodySmall, fontWeight: semiBold, color: secText, oflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20),
                color: secText,
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: isMobile ? double.maxFinite : 680,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Divider(height: 1, color: Color(0xFFE5E7EB)),
                  const SizedBox(height: 16),

                  // 1. Stock Highlight Cards
                  if (isMobile)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: lightBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Available Stock', style: TextStyle(fontSize: 11, color: secText, fontWeight: FontWeight.w500)),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${m.availableQty.toStringAsFixed(m.availableQty % 1 == 0 ? 0 : 2)} ${m.unit}',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: priText),
                                    ),
                                    if (approxWeight > 0)
                                      Text('≈ ${approxWeight.toStringAsFixed(2)} Kgs', style: TextStyle(fontSize: 11, color: secText)),
                                  ],
                                ),
                              ),
                              Container(width: 1, height: 40, color: borderColor),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Standard Units', style: TextStyle(fontSize: 11, color: secText, fontWeight: FontWeight.w500)),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${converted.toStringAsFixed(converted % 1 == 0 ? 0 : 2)} $_defaultUnit',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: pri),
                                    ),
                                    Text('${m.pieces} Nos Pieces', style: TextStyle(fontSize: 11, color: secText)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (m.minStockLevel > 0) ...[
                            const Divider(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Min Stock Level', style: TextStyle(fontSize: 11, color: secText, fontWeight: FontWeight.w500)),
                                Text(
                                  '${m.minStockLevel} ${m.unit}',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isLow ? Colors.orange : priText),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: lightBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Available Stock', style: TextStyle(fontSize: 11, color: secText, fontWeight: FontWeight.w500)),
                                const SizedBox(height: 4),
                                Text(
                                  '${m.availableQty.toStringAsFixed(m.availableQty % 1 == 0 ? 0 : 2)} ${m.unit}',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: priText),
                                ),
                                if (approxWeight > 0)
                                  Text('≈ ${approxWeight.toStringAsFixed(2)} Kgs', style: TextStyle(fontSize: 11, color: secText)),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 44, color: borderColor),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Standard Units', style: TextStyle(fontSize: 11, color: secText, fontWeight: FontWeight.w500)),
                                const SizedBox(height: 4),
                                Text(
                                  '${converted.toStringAsFixed(converted % 1 == 0 ? 0 : 2)} $_defaultUnit',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: pri),
                                ),
                                Text('${m.pieces} Nos Pieces', style: TextStyle(fontSize: 11, color: secText)),
                              ],
                            ),
                          ),
                          if (m.minStockLevel > 0) ...[
                            Container(width: 1, height: 44, color: borderColor),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Min Stock Level', style: TextStyle(fontSize: 11, color: secText, fontWeight: FontWeight.w500)),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${m.minStockLevel} ${m.unit}',
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isLow ? Colors.orange : priText),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),

                  // 2. Material Specifications Section
                  Text('Material Specifications', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: priText)),
                  const SizedBox(height: 12),
                  if (isMobile)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: priBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 3, child: _buildDetailField('Material Name', m.name)),
                              const SizedBox(width: 10),
                              Expanded(flex: 2, child: _buildDetailField('Grade', m.grade?.isNotEmpty == true ? m.grade! : '—')),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _buildDetailField('Supplier / Manufacturer', m.supplier?.isNotEmpty == true ? m.supplier! : 'Not Specified'),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _buildDetailField('Shape', m.shape?.isNotEmpty == true ? m.shape! : '—')),
                              const SizedBox(width: 10),
                              Expanded(child: _buildDetailField('Size / Dimensions', m.size.isNotEmpty ? m.size : '—')),
                              const SizedBox(width: 10),
                              Expanded(child: _buildDetailField('HSN Code', m.hsn?.isNotEmpty == true ? m.hsn! : '—')),
                            ],
                          ),
                          if ((m.radius?.isNotEmpty == true) || (m.width?.isNotEmpty == true) || (m.thickness?.isNotEmpty == true) || (m.hardness?.isNotEmpty == true) || (m.dimension?.isNotEmpty == true)) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 16,
                              runSpacing: 8,
                              children: [
                                if (m.width?.isNotEmpty == true) SizedBox(width: 75, child: _buildDetailField('Width', m.width!)),
                                if (m.thickness?.isNotEmpty == true) SizedBox(width: 75, child: _buildDetailField('Thickness', m.thickness!)),
                                if (m.radius?.isNotEmpty == true) SizedBox(width: 75, child: _buildDetailField('Radius', m.radius!)),
                                if (m.dimension?.isNotEmpty == true) SizedBox(width: 75, child: _buildDetailField('Dimension', m.dimension!)),
                                if (m.hardness?.isNotEmpty == true) SizedBox(width: 75, child: _buildDetailField('Hardness', m.hardness!)),
                              ],
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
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
                              Expanded(flex: 3, child: _buildDetailField('Material Name', m.name)),
                              const SizedBox(width: 14),
                              Expanded(flex: 2, child: _buildDetailField('Grade', m.grade?.isNotEmpty == true ? m.grade! : '—')),
                              const SizedBox(width: 14),
                              Expanded(flex: 3, child: _buildDetailField('Supplier / Manufacturer', m.supplier?.isNotEmpty == true ? m.supplier! : 'Not Specified')),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(flex: 2, child: _buildDetailField('Shape', m.shape?.isNotEmpty == true ? m.shape! : '—')),
                              const SizedBox(width: 14),
                              Expanded(flex: 3, child: _buildDetailField('Size / Dimensions', m.size.isNotEmpty ? m.size : '—')),
                              const SizedBox(width: 14),
                              Expanded(flex: 2, child: _buildDetailField('HSN Code', m.hsn?.isNotEmpty == true ? m.hsn! : '—')),
                            ],
                          ),
                          if ((m.radius?.isNotEmpty == true) || (m.width?.isNotEmpty == true) || (m.thickness?.isNotEmpty == true) || (m.hardness?.isNotEmpty == true) || (m.dimension?.isNotEmpty == true)) ...[
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                if (m.width?.isNotEmpty == true) ...[
                                  Expanded(child: _buildDetailField('Width', m.width!)),
                                  const SizedBox(width: 14),
                                ],
                                if (m.thickness?.isNotEmpty == true) ...[
                                  Expanded(child: _buildDetailField('Thickness', m.thickness!)),
                                  const SizedBox(width: 14),
                                ],
                                if (m.radius?.isNotEmpty == true) ...[
                                  Expanded(child: _buildDetailField('Radius', m.radius!)),
                                  const SizedBox(width: 14),
                                ],
                                if (m.dimension?.isNotEmpty == true) ...[
                                  Expanded(child: _buildDetailField('Dimension', m.dimension!)),
                                  const SizedBox(width: 14),
                                ],
                                if (m.hardness?.isNotEmpty == true) ...[
                                  Expanded(child: _buildDetailField('Hardness', m.hardness!)),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                  // 3. Dimensional Conversions
                  if (liveMeters > 0 || liveFeet > 0) ...[
                    const SizedBox(height: 18),
                    Text('Live Dimensional Conversions', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: priText)),
                    const SizedBox(height: 12),
                    if (isMobile)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: lightBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: _buildDetailField('Meters', '${liveMeters.toStringAsFixed(2)} m')),
                                const SizedBox(width: 12),
                                Expanded(child: _buildDetailField('Feet', '${liveFeet.toStringAsFixed(2)} ft')),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(child: _buildDetailField('Inches', '${liveInches.toStringAsFixed(2)} in')),
                                const SizedBox(width: 12),
                                Expanded(child: _buildDetailField('Centimeters', '${liveCm.toStringAsFixed(2)} cm')),
                              ],
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: lightBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Expanded(child: _buildDetailField('Meters', '${liveMeters.toStringAsFixed(2)} m')),
                            const SizedBox(width: 14),
                            Expanded(child: _buildDetailField('Feet', '${liveFeet.toStringAsFixed(2)} ft')),
                            const SizedBox(width: 14),
                            Expanded(child: _buildDetailField('Inches', '${liveInches.toStringAsFixed(2)} in')),
                            const SizedBox(width: 14),
                            Expanded(child: _buildDetailField('Centimeters', '${liveCm.toStringAsFixed(2)} cm')),
                          ],
                        ),
                      ),
                  ],

                  // 4. Invoice Reference (Only show if invoice data exists)
                  if ((m.invoiceNo != null && m.invoiceNo!.trim().isNotEmpty) ||
                      m.invoiceDate != null ||
                      (m.invoiceFile != null && m.invoiceFile!.trim().isNotEmpty)) ...[
                    const SizedBox(height: 18),
                    Text('Invoice & Purchase Reference', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: priText)),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: priBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          if (m.invoiceNo != null && m.invoiceNo!.trim().isNotEmpty) ...[
                            Expanded(child: _buildDetailField('Invoice No', m.invoiceNo!)),
                            const SizedBox(width: 14),
                          ],
                          if (m.invoiceDate != null) ...[
                            Expanded(child: _buildDetailField('Invoice Date', '${m.invoiceDate!.day.toString().padLeft(2, '0')}-${m.invoiceDate!.month.toString().padLeft(2, '0')}-${m.invoiceDate!.year}')),
                            const SizedBox(width: 14),
                          ],
                          if (m.invoiceFile != null && m.invoiceFile!.trim().isNotEmpty)
                            Expanded(
                              child: InkWell(
                                onTap: () {
                                  final fileUrl = m.invoiceFile!.trim();
                                  final fullUrl = fileUrl.startsWith('http')
                                      ? fileUrl
                                      : '${ApiService.baseUrl.replaceAll('/api', '')}${fileUrl.startsWith('/') ? '' : '/'}$fileUrl';
                                  if (kIsWeb) {
                                    html.window.open(fullUrl, '_blank');
                                  }
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.description_rounded, size: 16, color: pri),
                                    const SizedBox(width: 4),
                                    Text(
                                      'View Invoice Document',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: pri, decoration: TextDecoration.underline),
                                    ),
                                  ],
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
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: pri,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text('Close', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  // ── Add / Edit Material Dialog ─────────────────────────────────────────────
  void _showAddEditMaterialDialog(RawMaterialModel? m) {
    final isEdit        = m != null;
    final generatedCode = 'RM-${DateTime.now().millisecondsSinceEpoch}';
    final codeId        = m?.id ?? generatedCode;

    final nameCtrl      = TextEditingController(text: m?.name ?? '');
    final stockCtrl     = TextEditingController(text: isEdit ? (m!.availableQty % 1 == 0 ? m.availableQty.toInt().toString() : m.availableQty.toString()) : '');
    final piecesCtrl    = TextEditingController(text: isEdit ? (m!.pieces > 0 ? m.pieces.toString() : '') : '');
    final minAlertCtrl  = TextEditingController(text: isEdit ? (m!.minStockLevel % 1 == 0 ? m.minStockLevel.toInt().toString() : m.minStockLevel.toString()) : '');
    final supplierCtrl  = TextEditingController(text: m?.supplier ?? '');
    final gradeCtrl     = TextEditingController(text: m?.grade ?? '');
    final sizeCtrl      = TextEditingController(text: m?.size ?? '');
    final shapeCtrl     = TextEditingController(text: m?.shape ?? 'Round');
    final radiusCtrl    = TextEditingController(text: m?.radius ?? '');
    final widthCtrl     = TextEditingController(text: m?.width ?? '');
    final thicknessCtrl = TextEditingController(text: m?.thickness ?? '');
    final hsnCtrl       = TextEditingController(text: m?.hsn ?? '');
    final hardnessCtrl  = TextEditingController(text: m?.hardness ?? '');
    final dimensionCtrl = TextEditingController(text: m?.dimension ?? '');

    String selectedUnit = m?.unit ?? _defaultUnit;
    final masterList = _unitMasterOptions.isNotEmpty 
        ? _unitMasterOptions 
        : ['Kgs', 'M', 'FT', 'IN', 'MM', 'CM', 'Nos', 'PCS', 'MT'];

    final unitOptions = <String>[];
    for (final u in masterList) {
      if (!unitOptions.any((existing) => existing.toLowerCase() == u.toLowerCase())) {
        unitOptions.add(u);
      }
    }
    if (selectedUnit.isNotEmpty) {
      final existingIndex = unitOptions.indexWhere((u) => u.toLowerCase() == selectedUnit.toLowerCase());
      if (existingIndex != -1) {
        selectedUnit = unitOptions[existingIndex];
      } else {
        unitOptions.add(selectedUnit);
      }
    }

    final shapeOptions = ['Round', 'Flat', 'Square', 'Hexagon', 'Sheet', 'Tube', 'Angle', 'Channel', 'Other'];
    final gradeList = <String>{..._gradeOptions, if (gradeCtrl.text.isNotEmpty) gradeCtrl.text, 'EN 24', 'MS', 'SS 304', 'OHNS', 'C45', 'D2', 'H13'}.toList();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Live Length Calculations:
            final stockVal = double.tryParse(stockCtrl.text) ?? 0.0;
            final shapeVal = shapeCtrl.text.trim();
            final radVal = double.tryParse(radiusCtrl.text) ?? 0.0;
            final wdVal = double.tryParse(widthCtrl.text) ?? 0.0;
            final thVal = double.tryParse(thicknessCtrl.text) ?? 0.0;
            final szVal = double.tryParse(sizeCtrl.text.replaceAll(RegExp(r'[^\d\.]'), '')) ?? 0.0;

            double weightPerMeter = 0.0;
            if (shapeVal.toLowerCase() == 'round') {
              final dia = radVal > 0 ? (radVal * 2.0) : szVal;
              if (dia > 0) weightPerMeter = (dia * dia) / 162.0;
            } else if (shapeVal.toLowerCase() == 'flat') {
              if (wdVal > 0 && thVal > 0) weightPerMeter = wdVal * thVal * 0.00785;
            } else {
              if (szVal > 0) weightPerMeter = (szVal * szVal) / 162.0;
            }

            double liveMeters = 0.0;
            double liveFeet = 0.0;
            double liveInches = 0.0;
            double liveCm = 0.0;

            final normUnit = selectedUnit.trim().toUpperCase();
            final unitIsWeight = (normUnit == 'KGS' || normUnit == 'KG' || normUnit == 'MT' || normUnit == 'METRIC TON' || normUnit == 'TON');
            final unitIsLength = (normUnit == 'M' || normUnit == 'FT' || normUnit == 'IN' || normUnit == 'MM' || normUnit == 'CM');

            if (unitIsWeight) {
              final weightKgs = (normUnit == 'MT' || normUnit == 'METRIC TON' || normUnit == 'TON') ? stockVal * 1000.0 : stockVal;
              if (weightPerMeter > 0) {
                liveMeters = weightKgs / weightPerMeter;
                liveFeet = liveMeters * 3.28084;
                liveInches = liveMeters * 39.3701;
                liveCm = liveMeters * 100.0;
              }
            } else if (unitIsLength) {
              if (normUnit == 'M') liveMeters = stockVal;
              else if (normUnit == 'FT') liveMeters = stockVal * 0.3048;
              else if (normUnit == 'IN') liveMeters = stockVal * 0.0254;
              else if (normUnit == 'MM') liveMeters = stockVal / 1000.0;
              else if (normUnit == 'CM') liveMeters = stockVal / 100.0;

              liveFeet = liveMeters / 0.3048;
              liveInches = liveMeters * 39.3701;
              liveCm = liveMeters * 100.0;
            }

            final isMobileOrTab = !kIsWeb || Responsive.isMobile(context) || Responsive.isTab(context);
            final isMobile = !kIsWeb || Responsive.isMobile(context);

            InputDecoration customInputDecoration({String? hintText}) {
              return InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                hintText: hintText,
                hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
                filled: true,
                fillColor: Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: pri, width: 1.5),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                ),
              );
            }

            Widget buildLabel(String text, {bool isRequired = false}) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        text,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF374151),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isRequired)
                      const Text(
                        ' *',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.red),
                      ),
                  ],
                ),
              );
            }

            Widget buildNameField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('Item Name / Description', isRequired: true),
                  RawAutocomplete<RawMaterialModel>(
                    initialValue: TextEditingValue(text: nameCtrl.text),
                    optionsBuilder: (TextEditingValue textEditingValue) {
                      final query = textEditingValue.text.trim().toLowerCase();
                      if (query.isEmpty) {
                        return _materials;
                      }
                      return _materials.where((m) => m.name.toLowerCase().contains(query));
                    },
                    displayStringForOption: (RawMaterialModel option) => option.name,
                    onSelected: (RawMaterialModel selected) {
                      setDialogState(() {
                        nameCtrl.text = selected.name;
                        hsnCtrl.text = selected.hsn ?? '';
                        gradeCtrl.text = selected.grade ?? '';
                        sizeCtrl.text = selected.size ?? '';
                        if ((selected.shape ?? '').isNotEmpty) {
                          shapeCtrl.text = selected.shape!;
                        }
                        radiusCtrl.text = selected.radius ?? '';
                        widthCtrl.text = selected.width ?? '';
                        thicknessCtrl.text = selected.thickness ?? '';
                        hardnessCtrl.text = selected.hardness ?? '';
                        dimensionCtrl.text = selected.dimension ?? '';
                        supplierCtrl.text = selected.supplier ?? '';
                        if (selected.unit.isNotEmpty) {
                          final matchIndex = unitOptions.indexWhere((u) => u.toLowerCase() == selected.unit.toLowerCase());
                          if (matchIndex != -1) {
                            selectedUnit = unitOptions[matchIndex];
                          } else {
                            unitOptions.add(selected.unit);
                            selectedUnit = selected.unit;
                          }
                        }
                        if (selected.minStockLevel > 0) {
                          minAlertCtrl.text = selected.minStockLevel % 1 == 0
                              ? selected.minStockLevel.toInt().toString()
                              : selected.minStockLevel.toString();
                        }
                        if (selected.pieces > 0) {
                          piecesCtrl.text = selected.pieces.toString();
                        }
                        if (selected.availableQty > 0) {
                          stockCtrl.text = selected.availableQty % 1 == 0
                              ? selected.availableQty.toInt().toString()
                              : selected.availableQty.toString();
                        }
                      });
                    },
                    fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
                      if (textEditingController.text != nameCtrl.text && nameCtrl.text.isNotEmpty && textEditingController.text.isEmpty) {
                        textEditingController.text = nameCtrl.text;
                      }
                      return TextFormField(
                        controller: textEditingController,
                        focusNode: focusNode,
                        style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                        onChanged: (val) {
                          nameCtrl.text = val;
                        },
                        decoration: customInputDecoration(hintText: 'Type or select existing material...'),
                      );
                    },
                    optionsViewBuilder: (context, onSelected, options) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          elevation: 8,
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.white,
                          child: Container(
                            width: isMobileOrTab ? (MediaQuery.of(context).size.width - 64).clamp(240.0, 440.0) : 440,
                            constraints: const BoxConstraints(maxHeight: 220),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE5E7EB)),
                            ),
                            child: ListView.separated(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              itemCount: options.length,
                              separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF3F4F6)),
                              itemBuilder: (BuildContext context, int index) {
                                final RawMaterialModel option = options.elementAt(index);
                                return InkWell(
                                  onTap: () => onSelected(option),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                option.name,
                                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
                                              ),
                                              if ((option.grade ?? '').isNotEmpty || (option.size ?? '').isNotEmpty)
                                                Text(
                                                  '${option.grade ?? ''} ${option.size ?? ''}'.trim(),
                                                  style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFECFDF5),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            '${option.availableQty % 1 == 0 ? option.availableQty.toInt() : option.availableQty} ${option.unit}',
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF059669)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              );
            }

            Widget buildHsnField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('HSN Code'),
                  TextFormField(
                    controller: hsnCtrl,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(hintText: 'HSN Code'),
                  ),
                ],
              );
            }

            Widget buildGradeField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('Grade'),
                  RawAutocomplete<String>(
                    initialValue: TextEditingValue(text: gradeCtrl.text),
                    optionsBuilder: (TextEditingValue textEditingValue) {
                      final query = textEditingValue.text.trim().toLowerCase();
                      if (query.isEmpty) {
                        return gradeList;
                      }
                      return gradeList.where((g) => g.toLowerCase().contains(query));
                    },
                    onSelected: (String selectedGrade) {
                      setDialogState(() {
                        gradeCtrl.text = selectedGrade;
                      });
                    },
                    fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
                      if (textEditingController.text != gradeCtrl.text && gradeCtrl.text.isNotEmpty && textEditingController.text.isEmpty) {
                        textEditingController.text = gradeCtrl.text;
                      }
                      return TextFormField(
                        controller: textEditingController,
                        focusNode: focusNode,
                        style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                        onChanged: (val) {
                          gradeCtrl.text = val;
                        },
                        decoration: customInputDecoration(hintText: 'Select or type grade...'),
                      );
                    },
                    optionsViewBuilder: (context, onSelected, options) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          elevation: 8,
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.white,
                          child: Container(
                            width: isMobileOrTab ? (MediaQuery.of(context).size.width - 64).clamp(200.0, 300.0) : 240,
                            constraints: const BoxConstraints(maxHeight: 200),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE5E7EB)),
                            ),
                            child: ListView.separated(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              itemCount: options.length,
                              separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF3F4F6)),
                              itemBuilder: (BuildContext context, int index) {
                                final String option = options.elementAt(index);
                                return InkWell(
                                  onTap: () => onSelected(option),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    child: Text(
                                      option,
                                      style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              );
            }

            Widget buildShapeField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('Shape'),
                  DropdownButtonFormField<String>(
                    value: shapeOptions.contains(shapeCtrl.text) ? shapeCtrl.text : 'Round',
                    isExpanded: true,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(),
                    items: shapeOptions.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                    onChanged: (v) => setDialogState(() {
                      shapeCtrl.text = v ?? 'Round';
                    }),
                  ),
                ],
              );
            }

            Widget buildSizeField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('Specs (mm) / Size(mm)', isRequired: true),
                  TextFormField(
                    controller: sizeCtrl,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(hintText: 'Size(mm)'),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                ],
              );
            }

            Widget buildRadiusField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('Radius (mm)'),
                  TextFormField(
                    controller: radiusCtrl,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(hintText: 'Radius'),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                ],
              );
            }

            Widget buildWidthField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('Width (mm)'),
                  TextFormField(
                    controller: widthCtrl,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(hintText: 'Width'),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                ],
              );
            }

            Widget buildThicknessField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('Thickness (mm)'),
                  TextFormField(
                    controller: thicknessCtrl,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(hintText: 'Thickness'),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                ],
              );
            }

            Widget buildHardnessField({String hint = 'e.g. 28-32 HRC'}) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('Hardness'),
                  TextFormField(
                    controller: hardnessCtrl,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(hintText: hint),
                  ),
                ],
              );
            }

            Widget buildDimensionField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('Dimension'),
                  TextFormField(
                    controller: dimensionCtrl,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(hintText: 'Dimension'),
                  ),
                ],
              );
            }

            Widget buildPiecesField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('NOS (Pieces Count)'),
                  TextFormField(
                    controller: piecesCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(hintText: 'e.g. 10'),
                  ),
                ],
              );
            }

            Widget buildStockField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('QTY (Stock Qty)', isRequired: true),
                  TextFormField(
                    controller: stockCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 13, color: Color(0xFF111827)),
                    decoration: customInputDecoration(hintText: 'e.g. 50.00'),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                ],
              );
            }

            Widget buildUnitField() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildLabel('UNIT', isRequired: true),
                  DropdownButtonFormField<String>(
                    value: selectedUnit,
                    isExpanded: true,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
                    decoration: customInputDecoration(),
                    items: unitOptions.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() {
                          selectedUnit = v;
                        });
                      }
                    },
                  ),
                ],
              );
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              elevation: 12,
              constraints: const BoxConstraints(maxWidth: 720),
              surfaceTintColor: Colors.transparent,
              insetPadding: EdgeInsets.symmetric(horizontal: isMobileOrTab ? 12 : 32, vertical: 20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              contentPadding: EdgeInsets.all(isMobileOrTab ? 14 : 24),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: pri.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(isEdit ? Icons.edit_note_rounded : Icons.add_circle_outline_rounded, color: pri, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEdit ? 'Edit Raw Material Details' : 'Add New Raw Material',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isEdit ? (m?.name ?? '') : 'Enter item description, specs, quantity and unit details',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: const Color(0xFF6B7280),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: isMobileOrTab ? double.maxFinite : 660,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(height: 1, color: Color(0xFFE5E7EB)),
                      const SizedBox(height: 20),

                      // ── Section 1: Item Description & Specifications ──
                      Container(
                        padding: EdgeInsets.all(isMobileOrTab ? 14 : 18),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.inventory_2_outlined, size: 18, color: pri),
                                const SizedBox(width: 8),
                                const Text(
                                  'Item Description & Specifications',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1F2937)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            if (isMobileOrTab) ...[
                              // Mobile/Tablet: Item Name Full Width
                              buildNameField(),
                              const SizedBox(height: 12),
                              // HSN Code & Grade (2 clean columns)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: buildHsnField()),
                                  const SizedBox(width: 12),
                                  Expanded(child: buildGradeField()),
                                ],
                              ),
                              const SizedBox(height: 12),
                              // Shape & Specs / Size (2 clean columns)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: buildShapeField()),
                                  const SizedBox(width: 12),
                                  Expanded(child: buildSizeField()),
                                ],
                              ),
                              const SizedBox(height: 12),
                              // Dimensions based on shape (2 clean columns)
                              if (shapeCtrl.text.toLowerCase() == 'round') ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: buildRadiusField()),
                                    const SizedBox(width: 12),
                                    Expanded(child: buildHardnessField()),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                buildDimensionField(),
                              ] else if (shapeCtrl.text.toLowerCase() == 'flat') ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: buildWidthField()),
                                    const SizedBox(width: 12),
                                    Expanded(child: buildThicknessField()),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                buildHardnessField(hint: 'Hardness'),
                              ] else ...[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: buildHardnessField()),
                                    const SizedBox(width: 12),
                                    Expanded(child: buildDimensionField()),
                                  ],
                                ),
                              ],
                            ] else ...[
                              // Desktop Web: Original Multi-Column Layout
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: buildNameField(),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 3,
                                    child: buildHsnField(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: buildGradeField(),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 3,
                                    child: buildShapeField(),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 3,
                                    child: buildSizeField(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (shapeCtrl.text.toLowerCase() == 'round') ...[
                                    Expanded(child: buildRadiusField()),
                                    const SizedBox(width: 14),
                                    Expanded(child: buildHardnessField()),
                                    const SizedBox(width: 14),
                                    Expanded(child: buildDimensionField()),
                                  ] else if (shapeCtrl.text.toLowerCase() == 'flat') ...[
                                    Expanded(child: buildWidthField()),
                                    const SizedBox(width: 14),
                                    Expanded(child: buildThicknessField()),
                                    const SizedBox(width: 14),
                                    Expanded(child: buildHardnessField(hint: 'Hardness')),
                                  ] else ...[
                                    Expanded(child: buildHardnessField()),
                                    const SizedBox(width: 14),
                                    Expanded(child: buildDimensionField()),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // ── Section 2: Stock Quantity & Unit Details ──
                      Container(
                        padding: EdgeInsets.all(isMobileOrTab ? 14 : 18),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.all_inbox_outlined, size: 18, color: pri),
                                const SizedBox(width: 8),
                                const Text(
                                  'Quantity & Stock Details',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1F2937)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (isMobileOrTab) ...[
                              // Mobile/Tablet: QTY and UNIT side-by-side
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: buildStockField(),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 2,
                                    child: buildUnitField(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              // Pieces full width
                              buildPiecesField(),
                            ] else ...[
                              // Desktop Web: Original 3-Column Layout
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: buildPiecesField(),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 3,
                                    child: buildStockField(),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 2,
                                    child: buildUnitField(),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // ── Section 3: Live Dimensional Calculations ──
                      Container(
                        padding: EdgeInsets.all(isMobileOrTab ? 14 : 18),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.calculate_outlined, size: 18, color: pri),
                                const SizedBox(width: 8),
                                const Text(
                                  'Live Dimensional Calculations',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1F2937)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (isMobileOrTab)
                              Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(child: _buildDetailField('Meters', '${liveMeters.toStringAsFixed(2)} m')),
                                      const SizedBox(width: 12),
                                      Expanded(child: _buildDetailField('Feet', '${liveFeet.toStringAsFixed(2)} ft')),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(child: _buildDetailField('Inches', '${liveInches.toStringAsFixed(2)} in')),
                                      const SizedBox(width: 12),
                                      Expanded(child: _buildDetailField('Centimeters', '${liveCm.toStringAsFixed(2)} cm')),
                                    ],
                                  ),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  Expanded(child: _buildDetailField('Meters', '${liveMeters.toStringAsFixed(2)} m')),
                                  const SizedBox(width: 12),
                                  Expanded(child: _buildDetailField('Feet', '${liveFeet.toStringAsFixed(2)} ft')),
                                  const SizedBox(width: 12),
                                  Expanded(child: _buildDetailField('Inches', '${liveInches.toStringAsFixed(2)} in')),
                                  const SizedBox(width: 12),
                                  Expanded(child: _buildDetailField('Centimeters', '${liveCm.toStringAsFixed(2)} cm')),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFD1D5DB)),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Cancel', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF4B5563))),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please enter raw material name'), backgroundColor: Colors.orange),
                      );
                      return;
                    }

                    final stock = double.tryParse(stockCtrl.text.trim()) ?? 0;
                    final minAlert = isEdit ? (m?.minStockLevel ?? 100.0) : 100.0;
                    final pcs = int.tryParse(piecesCtrl.text.trim()) ?? 0;
                    final supplier = supplierCtrl.text.trim();
                    final grade = gradeCtrl.text.trim();
                    final size = sizeCtrl.text.trim();
                    final hsn = hsnCtrl.text.trim();
                    final hardness = hardnessCtrl.text.trim();
                    final dimension = dimensionCtrl.text.trim();
                    final shape = shapeCtrl.text.trim();
                    final radius = radiusCtrl.text.trim();
                    final width = widthCtrl.text.trim();
                    final thickness = thicknessCtrl.text.trim();

                    final confirmSave = await showDialog<bool>(
                      context: ctx,
                      builder: (confirmCtx) => AlertDialog(
                        constraints: const BoxConstraints(maxWidth: 480),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        title: Row(
                          children: [
                            Icon(Icons.help_outline_rounded, color: pri, size: 24),
                            const SizedBox(width: 10),
                            Text(isEdit ? 'Confirm Update' : 'Confirm Save', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                        content: Text(
                          isEdit 
                            ? 'Are you sure you want to update "$name"?' 
                            : 'Are you sure you want to add this raw material data?',
                          style: const TextStyle(fontSize: 13, color: Color(0xFF374151)),
                        ),
                        actions: [
                          OutlinedButton(
                            onPressed: () => Navigator.pop(confirmCtx, false),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFD1D5DB)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: const Text('Cancel', style: TextStyle(color: Color(0xFF4B5563))),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(confirmCtx, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: pri,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: Text(isEdit ? 'Confirm Update' : 'Confirm & Save', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );

                    if (confirmSave != true) return;

                    Navigator.pop(ctx);
                    setState(() => _loading = true);

                    try {
                      final success = await InventoryService.updateRawMaterial(
                        id: codeId,
                        name: name,
                        unit: selectedUnit,
                        stock: stock,
                        minStockLevel: minAlert,
                        supplier: supplier,
                        grade: grade,
                        size: size,
                        hsn: hsn,
                        hardness: hardness,
                        dimension: dimension,
                        shape: shape,
                        radius: radius,
                        width: width,
                        thickness: thickness,
                        pieces: pcs,
                      );
                      if (mounted) {
                        if (success) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isEdit ? 'Material updated successfully!' : 'Raw material added successfully!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isEdit ? 'Failed to update material.' : 'Failed to add raw material.'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                        );
                      }
                    } finally {
                      if (mounted) {
                        await _loadMaterials();
                      }
                    }
                  },
                  icon: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
                  label: Text(isEdit ? 'Save Changes' : 'Add Material', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pri,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ── Stock Adjustment / Update Qty Dialog ──────────────────────────────────
  void _showAdjustStockDialog(RawMaterialModel m) {
    bool isDirectMode = true; // true = set absolute total, false = relative (+/-)
    final qtyCtrl = TextEditingController(text: (m.availableQty % 1 == 0 ? m.availableQty.toInt().toString() : m.availableQty.toString()));
    final piecesCtrl = TextEditingController(text: m.pieces.toString());

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final enteredVal = double.tryParse(qtyCtrl.text.trim()) ?? 0.0;
            final enteredPcs = int.tryParse(piecesCtrl.text.trim()) ?? m.pieces;

            double targetStock = 0.0;
            double deltaQty = 0.0;
            if (isDirectMode) {
              targetStock = enteredVal;
              deltaQty = targetStock - m.availableQty;
            } else {
              deltaQty = enteredVal;
              targetStock = m.availableQty + deltaQty;
            }

            final isMobile = !kIsWeb || Responsive.isMobile(context);

            return AlertDialog(
              backgroundColor: priBg,
              elevation: 10,
              insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 40, vertical: 24),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              contentPadding: EdgeInsets.all(isMobile ? 16 : 24),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.tune_rounded, color: Colors.orange, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(text: 'Update Raw Material Stock', fontsize: titleMedium, fontWeight: bold, color: priText),
                        const SizedBox(height: 2),
                        TextWidget(text: m.name, fontsize: bodySmall, fontWeight: bold, color: pri, oflow: TextOverflow.ellipsis),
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
              content: SingleChildScrollView(
                child: SizedBox(
                  width: isMobile ? double.maxFinite : 460,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(height: 1, color: Color(0xFFE5E7EB)),
                      const SizedBox(height: 16),

                      // Current Stock Display Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: lightBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Current Stock', style: TextStyle(fontSize: 11, color: secText, fontWeight: FontWeight.w500)),
                                const SizedBox(height: 2),
                                Text(
                                  '${m.availableQty.toStringAsFixed(m.availableQty % 1 == 0 ? 0 : 2)} ${m.unit}',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: priText),
                                ),
                              ],
                            ),
                            Container(width: 1, height: 32, color: borderColor),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('Current Pieces', style: TextStyle(fontSize: 11, color: secText, fontWeight: FontWeight.w500)),
                                const SizedBox(height: 2),
                                Text(
                                  '${m.pieces} Nos',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: priText),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Mode Switcher Toggle
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => setDialogState(() {
                                isDirectMode = true;
                                qtyCtrl.text = m.availableQty % 1 == 0 ? m.availableQty.toInt().toString() : m.availableQty.toString();
                              }),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: isDirectMode ? pri.withOpacity(0.1) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: isDirectMode ? pri : borderColor),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Set Total Stock Qty',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDirectMode ? pri : secText),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: () => setDialogState(() {
                                isDirectMode = false;
                                qtyCtrl.text = '0';
                              }),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: !isDirectMode ? Colors.orange.withOpacity(0.1) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: !isDirectMode ? Colors.orange : borderColor),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Add / Deduct Qty (+/-)',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: !isDirectMode ? Colors.orange : secText),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Input Fields
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(
                                  text: isDirectMode ? 'New Total Stock (${m.unit}) *' : 'Quantity Adjustment (${m.unit}) *',
                                  fontsize: 11,
                                  fontWeight: semiBold,
                                  color: secText,
                                ),
                                const SizedBox(height: 6),
                                InputTextField(
                                  controller: qtyCtrl,
                                  hintText: isDirectMode ? 'e.g. 150' : 'e.g. +20 or -10',
                                  keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                                  onChanged: (_) => setDialogState(() {}),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TextWidget(text: 'Updated Pieces', fontsize: 11, fontWeight: semiBold, color: secText),
                                const SizedBox(height: 6),
                                InputTextField(
                                  controller: piecesCtrl,
                                  hintText: 'Pieces',
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setDialogState(() {}),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Preset Quick Adjustment Buttons (for Add/Deduct mode)
                      if (!isDirectMode) ...[
                        Text('Quick Adjustment Presets:', style: TextStyle(fontSize: 11, color: secText, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [5.0, 10.0, 50.0, 100.0, -5.0, -10.0].map((val) {
                            final label = val > 0 ? '+$val' : '$val';
                            return InkWell(
                              onTap: () => setDialogState(() {
                                qtyCtrl.text = (val % 1 == 0 ? val.toInt() : val).toString();
                              }),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: val > 0 ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: val > 0 ? Colors.green.withOpacity(0.3) : Colors.red.withOpacity(0.3)),
                                ),
                                child: Text(
                                  label,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: val > 0 ? Colors.green.shade800 : Colors.red.shade800),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Live Calculation Summary Banner
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: (targetStock >= m.availableQty ? Colors.green : Colors.amber).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: (targetStock >= m.availableQty ? Colors.green : Colors.amber).withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Updated Total Stock:',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: priText),
                            ),
                            Text(
                              '${targetStock.toStringAsFixed(targetStock % 1 == 0 ? 0 : 2)} ${m.unit} (${deltaQty >= 0 ? '+' : ''}${deltaQty.toStringAsFixed(deltaQty % 1 == 0 ? 0 : 2)})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: deltaQty >= 0 ? Colors.green.shade800 : Colors.red.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: TextWidget(text: 'Cancel', fontsize: bodyMedium, fontWeight: semiBold, color: secText),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    setState(() => _loading = true);

                    try {
                      final success = await InventoryService.updateRawMaterial(
                        id: m.id,
                        name: m.name,
                        unit: m.unit,
                        stock: targetStock,
                        minStockLevel: m.minStockLevel,
                        supplier: m.supplier ?? 'Not Specified',
                        grade: m.grade,
                        size: m.size,
                        hsn: m.hsn,
                        hardness: m.hardness,
                        dimension: m.dimension,
                        shape: m.shape,
                        radius: m.radius,
                        width: m.width,
                        thickness: m.thickness,
                        pieces: enteredPcs,
                      );

                      if (mounted) {
                        if (success) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Stock quantity for "${m.name}" updated to ${targetStock.toStringAsFixed(targetStock % 1 == 0 ? 0 : 2)} ${m.unit}!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Failed to update stock quantity.'), backgroundColor: Colors.red),
                          );
                        }
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error updating stock: $e'), backgroundColor: Colors.red),
                        );
                      }
                    } finally {
                      if (mounted) {
                        await _loadMaterials();
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade800,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  child: const TextWidget(text: 'Update Qty', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDetailField(String label, String value, {Color? color}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(text: label, fontsize: 11, fontWeight: semiBold, color: secText),
        const SizedBox(height: 3),
        TextWidget(text: value, fontsize: bodyMedium, fontWeight: bold, color: color ?? priText),
      ],
    );
  }

  double _getConvertedQty(RawMaterialModel m) {
    final ou = m.unit.trim().toLowerCase();
    final nu = _defaultUnit.trim().toLowerCase();
    if (ou == nu) return m.availableQty;

    final ouIsWeight = (ou == 'kgs' || ou == 'kg' || ou == 'mt');
    final ouIsLength = (ou == 'm' || ou == 'ft' || ou == 'mm' || ou == 'in' || ou == 'cm');

    final nuIsWeight = (nu == 'kgs' || nu == 'kg' || nu == 'mt');
    final nuIsLength = (nu == 'm' || nu == 'ft' || nu == 'mm' || nu == 'in' || nu == 'cm');

    // 1. Normalize source to base units: Kgs (weight) or Meters (length)
    double kgsVal = 0;
    double metersVal = 0;

    if (ouIsWeight) {
      kgsVal = (ou == 'mt') ? m.availableQty * 1000.0 : m.availableQty;
    } else if (ouIsLength) {
      if (ou == 'm') metersVal = m.availableQty;
      if (ou == 'ft') metersVal = m.availableQty * 0.3048;
      if (ou == 'mm') metersVal = m.availableQty / 1000.0;
      if (ou == 'cm') metersVal = m.availableQty / 100.0;
      if (ou == 'in') metersVal = m.availableQty * 0.0254;
    } else {
      return m.availableQty; // e.g. Nos
    }

    // 2. Cross-conversion (weight <=> length) using shape-specific weightPerMeter
    double weightPerMeter = 0.0;
    final sShape = (m.shape ?? '').trim().toLowerCase();
    if (sShape == 'round') {
      final radiusVal = double.tryParse(m.radius ?? '') ?? 0.0;
      final dia = radiusVal > 0 ? (radiusVal * 2) : (double.tryParse(m.size.replaceAll(RegExp(r'[^\d\.]'), '')) ?? 0.0);
      if (dia > 0) {
        weightPerMeter = (dia * dia) / 162.0;
      }
    } else if (sShape == 'flat') {
      final w = double.tryParse(m.width ?? '') ?? 0.0;
      final t = double.tryParse(m.thickness ?? '') ?? 0.0;
      if (w > 0 && t > 0) {
        weightPerMeter = w * t * 0.00785;
      }
    } else {
      double sizeVal = 0.0;
      final match = RegExp(r'\d+(\.\d+)?').firstMatch(m.size);
      if (match != null) {
        sizeVal = double.tryParse(match.group(0)!) ?? 0.0;
      }
      if (sizeVal > 0) {
        weightPerMeter = (sizeVal * sizeVal) / 162.0;
      }
    }

    if (weightPerMeter > 0) {
      if (ouIsWeight && nuIsLength) {
        metersVal = kgsVal / weightPerMeter;
      } else if (ouIsLength && nuIsWeight) {
        kgsVal = metersVal * weightPerMeter;
      }
    } else {
      // If no size exists to convert cross-types, fall back
      if (ouIsWeight && nuIsLength) return m.meter > 0 ? m.meter : m.availableQty;
      if (ouIsLength && nuIsWeight) return m.availableQty;
    }

    // 3. Convert base unit to target unit
    if (nuIsWeight) {
      return (nu == 'mt') ? kgsVal / 1000.0 : kgsVal;
    } else if (nuIsLength) {
      if (nu == 'm') return metersVal;
      if (nu == 'ft') return metersVal / 0.3048;
      if (nu == 'mm') return metersVal * 1000.0;
      if (nu == 'cm') return metersVal * 100.0;
      if (nu == 'in') return metersVal / 0.0254;
    }

    return m.availableQty;
  }

  double _calculateWeightApprox(RawMaterialModel m) {
    final ou = m.unit.trim().toLowerCase();
    final ouIsWeight = (ou == 'kgs' || ou == 'kg' || ou == 'mt');
    final ouIsLength = (ou == 'm' || ou == 'ft' || ou == 'mm' || ou == 'in' || ou == 'cm');

    double kgsVal = 0.0;
    double metersVal = 0.0;

    if (ouIsWeight) {
      kgsVal = (ou == 'mt') ? m.availableQty * 1000.0 : m.availableQty;
      return kgsVal;
    } 
    
    if (ouIsLength) {
      if (ou == 'm') metersVal = m.availableQty;
      if (ou == 'ft') metersVal = m.availableQty * 0.3048;
      if (ou == 'mm') metersVal = m.availableQty / 1000.0;
      if (ou == 'cm') metersVal = m.availableQty / 100.0;
      if (ou == 'in') metersVal = m.availableQty * 0.0254;
    } else {
      metersVal = m.meter > 0 ? m.meter : 0.0;
      if (metersVal == 0.0 && m.feet > 0) {
        metersVal = m.feet * 0.3048;
      }
    }

    double weightPerMeter = 0.0;
    final sShape = (m.shape ?? '').trim().toLowerCase();
    if (sShape == 'round') {
      final radiusVal = double.tryParse(m.radius ?? '') ?? 0.0;
      final dia = radiusVal > 0 ? (radiusVal * 2) : (double.tryParse(m.size.replaceAll(RegExp(r'[^\d\.]'), '')) ?? 0.0);
      if (dia > 0) {
        weightPerMeter = (dia * dia) / 162.0;
      }
    } else if (sShape == 'flat') {
      final w = double.tryParse(m.width ?? '') ?? 0.0;
      final t = double.tryParse(m.thickness ?? '') ?? 0.0;
      if (w > 0 && t > 0) {
        weightPerMeter = w * t * 0.00785;
      }
    } else {
      double sizeVal = 0.0;
      final match = RegExp(r'\d+(\.\d+)?').firstMatch(m.size);
      if (match != null) {
        sizeVal = double.tryParse(match.group(0)!) ?? 0.0;
      }
      if (sizeVal > 0) {
        weightPerMeter = (sizeVal * sizeVal) / 162.0;
      }
    }

    if (weightPerMeter > 0) {
      return metersVal * weightPerMeter;
    }
    
    return m.availableQty;
  }

  Widget _th(String label, int flex, {TextAlign align = TextAlign.left}) {
    return Expanded(
      flex: flex,
      child: TextWidget(
        text: label,
        fontsize: bodySmall,
        fontWeight: bold,
        color: secText,
        textAlign: align,
      ),
    );
  }
}
