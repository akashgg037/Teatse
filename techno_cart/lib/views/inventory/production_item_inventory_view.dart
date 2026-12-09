import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:techno_cart/models/production_item_model.dart';
import 'package:techno_cart/models/item_requirement_model.dart';
import 'package:techno_cart/models/grade_master_model.dart';
import 'package:techno_cart/models/unit_master_model.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/production_item_service.dart';
import 'package:techno_cart/services/item_requirement_service.dart';
import 'package:techno_cart/services/grade_master_service.dart';
import 'package:techno_cart/services/unit_master_service.dart';
import 'package:techno_cart/utils/file_picker_helper.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';

class ProductionItemInventoryView extends StatefulWidget {
  const ProductionItemInventoryView({super.key});

  @override
  State<ProductionItemInventoryView> createState() => _ProductionItemInventoryViewState();
}

class _ProductionItemInventoryViewState extends State<ProductionItemInventoryView> {
  bool _isLoading = true;
  List<ProductionItemModel> _allItems = [];
  List<ProductionItemModel> _filteredItems = [];
  List<ItemRequirementModel> _allRequirements = [];
  List<GradeMasterModel> _grades = [];
  List<UnitMasterModel> _units = [];

  final TextEditingController _searchCtrl = TextEditingController();

  int _currentPage = 1;
  int _rowsPerPage = 10;
  final List<int> _availableRowsPerPage = [10, 25, 50, 100];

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
    setState(() => _isLoading = true);
    try {
      final itemsFuture = ProductionItemService.getProductionItems();
      final reqsFuture = ItemRequirementService.getItemRequirements();
      final gradesFuture = GradeMasterService.getGrades();
      final unitsFuture = UnitMasterService.getUnits();

      final results = await Future.wait([
        itemsFuture,
        reqsFuture,
        gradesFuture,
        unitsFuture,
      ]);

      if (mounted) {
        setState(() {
          _allItems = results[0] as List<ProductionItemModel>;
          _allRequirements = results[1] as List<ItemRequirementModel>;
          _grades = results[2] as List<GradeMasterModel>;
          _units = results[3] as List<UnitMasterModel>;
          _isLoading = false;
          _applyFilters();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading inventory data: $e'), backgroundColor: error),
        );
      }
    }
  }

  ItemRequirementModel? _findRequirementForItem(ProductionItemModel item) {
    try {
      return _allRequirements.firstWhere(
        (r) =>
            (r.itemCode.isNotEmpty && item.itemCode.isNotEmpty && r.itemCode.trim().toLowerCase() == item.itemCode.trim().toLowerCase()) ||
            (r.itemName.trim().toLowerCase() == item.itemName.trim().toLowerCase()),
      );
    } catch (_) {
      return null;
    }
  }

  void _applyFilters() {
    final query = _searchCtrl.text.toLowerCase().trim();

    setState(() {
      _filteredItems = _allItems.where((item) {
        return query.isEmpty ||
            item.itemName.toLowerCase().contains(query) ||
            item.itemCode.toLowerCase().contains(query) ||
            item.projectName.toLowerCase().contains(query) ||
            item.description.toLowerCase().contains(query) ||
            item.drawingNo.toLowerCase().contains(query) ||
            item.grade.toLowerCase().contains(query) ||
            item.hsn.toLowerCase().contains(query);
      }).toList();
      _currentPage = 1;
    });
  }

  // --- KPI Stats Calculation ---
  int get _totalItemsCount => _allItems.length;
  double get _totalStockQuantity => _allItems.fold(0.0, (acc, item) => acc + item.stockQty);
  double get _totalStockValuation => _allItems.fold(0.0, (acc, item) => acc + (item.stockQty * item.effectiveTotalRate));


  @override
  Widget build(BuildContext context) {
    final totalItems = _filteredItems.length;
    final totalPages = (totalItems / _rowsPerPage).ceil() == 0 ? 1 : (totalItems / _rowsPerPage).ceil();
    if (_currentPage > totalPages) {
      _currentPage = totalPages;
    }
    final startIndex = (_currentPage - 1) * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage > totalItems) ? totalItems : startIndex + _rowsPerPage;

    if (!_canShowActions) {
      return AppShell(
        pageTitle: 'Inventory Items',
        userName: ApiService.username ?? 'User',
        userRole: ApiService.userRole ?? 'admin',
        hideBackButton: true,
        child: Scaffold(
          backgroundColor: secBg,
          body: Center(
            child: Container(
              padding: const EdgeInsets.all(32),
              margin: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 56, color: Colors.orange.shade700),
                  const SizedBox(height: 16),
                  Text(
                    'Access Restricted',
                    style: TextStyle(fontSize: titleLarge, fontWeight: bold, color: priText),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You do not have permission to view or manage Inventory Items.',
                    style: TextStyle(fontSize: bodyMedium, color: secText),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return AppShell(
      pageTitle: 'Inventory Items',
      userName: ApiService.username ?? 'Admin User',
      userRole: ApiService.userRole ?? 'admin',
      hideBackButton: true,
      child: Scaffold(
        backgroundColor: secBg,
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadData,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 20),
                            _buildKpiMetricsCards(),
                            const SizedBox(height: 24),
                            _buildFilterAndSearchBar(),
                            const SizedBox(height: 20),
                            _buildItemsList(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _buildPagination(totalItems, totalPages, startIndex, endIndex),
                ],
              ),
      ),
    );
  }

  bool get _canShowActions {
    final role = (ApiService.userRole ?? '').toLowerCase().trim();
    return role != 'programmer' && role != 'programer' && role != 'quality' && role != 'operator';
  }

  // --- Header ---
  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 650;
        if (isMobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Manage item catalog, drawing numbers, pricing, stock levels & BOM recipe links',
                style: TextStyle(fontSize: bodySmall, color: secText),
              ),
            ],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                'Manage item catalog, drawing numbers, pricing, stock levels & BOM recipe links',
                style: TextStyle(fontSize: bodySmall, color: secText),
              ),
            ),
            if (_canShowActions) ...[
              const SizedBox(width: 16),
              _buildAddBtn(),
            ],
          ],
        );
      },
    );
  }

  Widget _buildAddBtn() {
    return ElevatedButton.icon(
      onPressed: () => _showAddEditModal(),
      icon: const Icon(Icons.add_rounded, size: 20, color: Colors.white),
      label: const Text(
        'Add Inventory Item',
        style: TextStyle(color: Colors.white, fontWeight: semiBold),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: pri,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 1,
      ),
    );
  }

  // --- KPI Metric Cards (Compact 2-Card Layout) ---
  Widget _buildKpiMetricsCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = constraints.maxWidth < 650;

        final card1 = _buildMetricCard(
          title: 'Total Items',
          value: '$_totalItemsCount',
          subtitle: 'In Catalog',
          icon: Icons.category_rounded,
          accentColor: pri,
        );

        final card2 = _buildMetricCard(
          title: 'Total Stock Valuation',
          value: '₹${_formatCurrency(_totalStockValuation)}',
          subtitle: '${_totalStockQuantity.toStringAsFixed(0)} Units in Stock',
          icon: Icons.account_balance_wallet_rounded,
          accentColor: Colors.blueAccent,
        );

        if (isMobile) {
          return Column(
            children: [
              card1,
              const SizedBox(height: 12),
              card2,
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: card1),
            const SizedBox(width: 16),
            Expanded(child: card2),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accentColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 12, color: secText, fontWeight: medium),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(fontSize: titleSmall, fontWeight: bold, color: priText),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11, color: secText),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Search Bar ---
  Widget _buildFilterAndSearchBar() {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchCtrl,
        style: TextStyle(fontSize: bodyMedium, color: priText),
        decoration: InputDecoration(
          hintText: 'Search by Item Name, Code, Drawing No, Grade, Customer...',
          hintStyle: TextStyle(fontSize: bodySmall, color: hintColor),
          prefixIcon: Icon(Icons.search_rounded, color: pri, size: 20),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () => _searchCtrl.clear(),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        ),
      ),
    );
  }

  // --- Items List / Table View ---
  Widget _buildItemsList() {
    if (_filteredItems.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: priBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            Icon(Icons.inventory_2_outlined, size: 64, color: secText.withOpacity(0.4)),
            const SizedBox(height: 16),
            Text(
              'No Inventory Items Found',
              style: TextStyle(fontSize: titleMedium, fontWeight: bold, color: priText),
            ),
            const SizedBox(height: 8),
            Text(
              _searchCtrl.text.isNotEmpty
                  ? 'No results match "${_searchCtrl.text}". Try clearing your search.'
                  : 'Start by adding your first inventory item using the button in the top header.',
              style: TextStyle(fontSize: bodySmall, color: secText),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;
        if (isWide) {
          return _buildDesktopTable();
        } else {
          return _buildMobileCardsList();
        }
      },
    );
  }

  // Desktop Table Presentation (Matching Tool Master / Modern Flat UI)
  Widget _buildDesktopTable() {
    final totalItems = _filteredItems.length;
    final totalPages = (totalItems / _rowsPerPage).ceil().clamp(1, 999999);
    if (_currentPage > totalPages) {
      _currentPage = totalPages;
    }
    final startIndex = (_currentPage - 1) * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage < totalItems) ? startIndex + _rowsPerPage : totalItems;
    final pagedItems = totalItems > 0 ? _filteredItems.sublist(startIndex, endIndex) : <ProductionItemModel>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Table Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Expanded(
                flex: 2,
                child: Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('Item Code', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
                ),
              ),
              const Expanded(
                flex: 4,
                child: Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: Text('Item Name', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
                ),
              ),
              const Expanded(
                flex: 2,
                child: Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('Drawing No.', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
                ),
              ),
              const Expanded(
                flex: 2,
                child: Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('Grade', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
                ),
              ),
              const Expanded(
                flex: 1,
                child: Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('Unit', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
                ),
              ),
              const Expanded(
                flex: 2,
                child: Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('Sale Price', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
                ),
              ),
              const Expanded(
                flex: 2,
                child: Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('Total Rate', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
                ),
              ),
              const Expanded(
                flex: 1,
                child: Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('Qty', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
                ),
              ),
              const Expanded(
                flex: 3,
                child: Text('Technical Drawing', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151))),
              ),
              if (_canShowActions)
                const SizedBox(width: 80, child: Text('Actions', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF374151)))),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),

        // Table Rows
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: pagedItems.length,
          separatorBuilder: (_, __) => const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),
          itemBuilder: (context, idx) {
            final item = pagedItems[idx];
            final req = _findRequirementForItem(item);

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  // 1. Item Code (Mint Green Badge Chip)
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F4EA),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.itemCode.isNotEmpty ? item.itemCode : '—',
                            style: const TextStyle(
                              color: Color(0xFF0F9D58),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 2. Item Name (Bold Black Text)
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Row(
                        children: [
                          _buildThumbnail(item),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.itemName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF111827),
                                    fontSize: 13,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (item.projectName.isNotEmpty || item.description.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF3F4F6),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: const Color(0xFFE5E7EB)),
                                    ),
                                    child: Text(
                                      item.projectName.isNotEmpty ? item.projectName : item.description,
                                      style: const TextStyle(fontSize: 10.5, color: Color(0xFF4B5563), fontWeight: FontWeight.w600),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3. Drawing No. (Dedicated Column)
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        item.drawingNo.isNotEmpty ? item.drawingNo : '—',
                        style: TextStyle(
                          color: item.drawingNo.isNotEmpty ? const Color(0xFF111827) : const Color(0xFF9CA3AF),
                          fontSize: 13,
                          fontWeight: item.drawingNo.isNotEmpty ? FontWeight.w500 : FontWeight.normal,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),

                  // 4. Grade
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        item.grade.isNotEmpty ? item.grade : '—',
                        style: const TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),

                  // 5. Unit
                  Expanded(
                    flex: 1,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        item.unit.isNotEmpty ? item.unit : 'PCS',
                        style: const TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),

                  // 6. Sale Price
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        item.sellingPrice > 0 ? '₹${item.sellingPrice.toStringAsFixed(2)}' : '—',
                        style: const TextStyle(
                          color: Color(0xFF111827),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),

                  // 7. Total Rate
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        item.effectiveTotalRate > 0 ? '₹${item.effectiveTotalRate.toStringAsFixed(2)}' : '—',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111827),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),

                  // 8. Stock Qty (Bold Number)
                  Expanded(
                    flex: 1,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        '${item.stockQty.toInt()} ${item.unit}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111827),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),

                  // 9. Technical Drawing (PDF Icon + File Name)
                  Expanded(
                    flex: 3,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: item.documents.isNotEmpty
                          ? Tooltip(
                              message: item.documents.length == 1
                                  ? 'Open ${item.documents.first.name}'
                                  : '${item.documents.first.name} (+${item.documents.length - 1} more)',
                              child: InkWell(
                                onTap: () {
                                  if (item.documents.length == 1) {
                                    final fullUrl = ApiService.formatFileUrl(item.documents.first.url);
                                    if (fullUrl.isNotEmpty) {
                                      html.window.open(fullUrl, '_blank');
                                    } else {
                                      _showDocumentsDialog(item);
                                    }
                                  } else {
                                    _showDocumentsDialog(item);
                                  }
                                },
                                borderRadius: BorderRadius.circular(4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.picture_as_pdf_rounded, color: Colors.red, size: 14),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          item.documents.first.name.isNotEmpty ? item.documents.first.name : 'Drawing.pdf',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.red.shade700,
                                          ),
                                        ),
                                      ),
                                      if (item.documents.length > 1) ...[
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: Colors.red.shade100,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            '+${item.documents.length - 1}',
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.red.shade700,
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(width: 4),
                                      Icon(Icons.open_in_new_rounded, size: 11, color: Colors.red.shade700),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : const Text('—', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13)),
                    ),
                  ),

                  // 10. Actions (Edit & Delete) - Only for Authorized Roles
                  if (_canShowActions)
                    SizedBox(
                      width: 80,
                      child: _buildActionButtons(item, req),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  // Mobile Cards List
  Widget _buildMobileCardsList() {
    final totalItems = _filteredItems.length;
    final totalPages = (totalItems / _rowsPerPage).ceil().clamp(1, 999999);
    if (_currentPage > totalPages) {
      _currentPage = totalPages;
    }
    final startIndex = (_currentPage - 1) * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage < totalItems) ? startIndex + _rowsPerPage : totalItems;
    final pagedItems = totalItems > 0 ? _filteredItems.sublist(startIndex, endIndex) : <ProductionItemModel>[];

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: pagedItems.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = pagedItems[index];
        final req = _findRequirementForItem(item);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildThumbnail(item),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.itemName,
                          style: TextStyle(fontSize: bodyLarge, fontWeight: bold, color: priText),
                        ),
                        if (item.itemCode.isNotEmpty)
                          Text('Code: ${item.itemCode}', style: TextStyle(fontSize: bodySmall, color: secText)),
                        if (item.drawingNo.isNotEmpty)
                          Text('Dwg: ${item.drawingNo}', style: TextStyle(fontSize: bodySmall, color: secText)),
                        if (item.grade.isNotEmpty)
                          Text('Grade: ${item.grade}', style: TextStyle(fontSize: bodySmall, color: secText)),
                      ],
                    ),
                  ),
                  if (_canShowActions)
                    _buildActionButtons(item, req, isMobile: true),
                ],
              ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildStockBadge(item),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Total Rate: ₹${item.effectiveTotalRate.toStringAsFixed(2)} / ${item.unit}',
                        style: TextStyle(fontWeight: bold, color: pri, fontSize: bodyLarge),
                      ),
                      Text(
                        'Sale: ₹${item.sellingPrice.toStringAsFixed(2)}',
                        style: TextStyle(fontSize: 11, color: secText),
                      ),
                    ],
                  ),
                ],
              ),
              if (item.documents.isNotEmpty) ...[
                const SizedBox(height: 10),
                InkWell(
                  onTap: () {
                    if (item.documents.length == 1) {
                      final fullUrl = ApiService.formatFileUrl(item.documents.first.url);
                      if (fullUrl.isNotEmpty) {
                        html.window.open(fullUrl, '_blank');
                      } else {
                        _showDocumentsDialog(item);
                      }
                    } else {
                      _showDocumentsDialog(item);
                    }
                  },
                  child: Row(
                    children: [
                      const Icon(Icons.picture_as_pdf_rounded, size: 16, color: Colors.red),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.documents.first.name.isNotEmpty
                              ? (item.documents.length > 1
                                  ? '${item.documents.first.name} (+${item.documents.length - 1} more)'
                                  : item.documents.first.name)
                              : 'Attached Drawing (${item.documents.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.red.shade700, fontWeight: semiBold),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.open_in_new_rounded, size: 12, color: Colors.red.shade700),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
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
                      ? 'Showing 0 items'
                      : 'Showing ${startIndex + 1} to $endIndex of $totalItems items',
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
                    ? 'Showing 0 items'
                    : 'Showing ${startIndex + 1} to $endIndex of $totalItems items',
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

  // --- Thumbnail Widget ---
  Widget _buildThumbnail(ProductionItemModel item) {
    final photoUrl = item.photo.isNotEmpty ? item.photo : (item.photos.isNotEmpty ? item.photos.first : '');

    if (photoUrl.isEmpty) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: pri.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Icon(Icons.image_not_supported_outlined, size: 20, color: secText.withOpacity(0.6)),
      );
    }

    final formattedUrl = ApiService.formatFileUrl(photoUrl);

    return InkWell(
      onTap: () => _showImageZoomModal(formattedUrl),
      borderRadius: BorderRadius.circular(8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          formattedUrl,
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            width: 44,
            height: 44,
            color: secBg,
            child: Icon(Icons.broken_image_rounded, size: 20, color: secText),
          ),
        ),
      ),
    );
  }

  // --- Stock Badge ---
  Widget _buildStockBadge(ProductionItemModel item) {
    Color bg;
    Color fg;
    String label;
    IconData icon;

    if (item.stockQty <= 0) {
      bg = Colors.red.withOpacity(0.12);
      fg = Colors.red.shade700;
      label = '0 ${item.unit}';
      icon = Icons.cancel_outlined;
    } else {
      bg = success.withOpacity(0.12);
      fg = success;
      label = '${item.stockQty.toStringAsFixed(0)} ${item.unit}';
      icon = Icons.check_circle_outline_rounded;
    }

    return InkWell(
      onTap: () => _showQuickStockAdjustDialog(item),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: semiBold, color: fg),
            ),
            const SizedBox(width: 4),
            Icon(Icons.edit_note_rounded, size: 14, color: fg.withOpacity(0.8)),
          ],
        ),
      ),
    );
  }

  // --- BOM Status Badge & Bridge ---
  Widget _buildBomStatusBadge(ProductionItemModel item, ItemRequirementModel? req) {
    final bool hasBom = req != null;

    if (hasBom) {
      return InkWell(
        onTap: () => _showBomDetailsDialog(item, req),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: success.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: success.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_rounded, size: 14, color: success),
              const SizedBox(width: 6),
              Text(
                'BOM Configured (${req.rawMaterials.length} Mat, ${req.tools.length} Tools, ${req.machines.length} Mach)',
                style: TextStyle(fontSize: 11, fontWeight: semiBold, color: success),
              ),
              const SizedBox(width: 4),
              Icon(Icons.visibility_outlined, size: 14, color: success),
            ],
          ),
        ),
      );
    } else {
      return InkWell(
        onTap: () => _navigateToBomConfig(item),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: ter.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: ter.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.pending_actions_rounded, size: 14, color: ter),
              const SizedBox(width: 6),
              Text(
                'Pending BOM • Click to Configure',
                style: TextStyle(fontSize: 11, fontWeight: semiBold, color: ter),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_forward_rounded, size: 14, color: ter),
            ],
          ),
        ),
      );
    }
  }

  // --- Action Buttons ---
  Widget _buildActionButtons(ProductionItemModel item, ItemRequirementModel? req, {bool isMobile = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isMobile) ...[
          IconButton(
            icon: Icon(Icons.edit_outlined, size: 20, color: pri),
            tooltip: 'Edit Item',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () => _showAddEditModal(existing: item),
          ),
          const SizedBox(width: 8),
        ],
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Colors.red),
          tooltip: 'Delete Item',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          onPressed: () => _confirmDelete(item),
        ),
      ],
    );
  }

  // --- Quick Stock Adjustment Modal ---
  void _showQuickStockAdjustDialog(ProductionItemModel item) {
    final qtyCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    String type = 'ADD'; // 'ADD', 'DEDUCT', 'SET'

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Icon(Icons.inventory_rounded, color: pri),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Adjust Stock', style: TextStyle(fontSize: titleMedium, fontWeight: bold)),
                      Text(item.itemName, style: TextStyle(fontSize: bodySmall, color: secText)),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: secBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Current Stock Level:', style: TextStyle(fontSize: bodyMedium, color: secText)),
                        Text(
                          '${item.stockQty.toStringAsFixed(0)} ${item.unit}',
                          style: TextStyle(fontSize: bodyLarge, fontWeight: bold, color: priText),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Adjustment Type', style: TextStyle(fontSize: bodySmall, fontWeight: bold, color: secText)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('+ Add')),
                          selected: type == 'ADD',
                          selectedColor: success.withOpacity(0.2),
                          onSelected: (val) => setModalState(() => type = 'ADD'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('- Deduct')),
                          selected: type == 'DEDUCT',
                          selectedColor: ter.withOpacity(0.2),
                          onSelected: (val) => setModalState(() => type = 'DEDUCT'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('= Set Exact')),
                          selected: type == 'SET',
                          selectedColor: Colors.blueAccent.withOpacity(0.2),
                          onSelected: (val) => setModalState(() => type = 'SET'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: type == 'SET' ? 'New Exact Stock' : 'Quantity (${item.unit})',
                      hintText: 'e.g. 50',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Reason / Remarks',
                      hintText: 'e.g. Production Completed, Physical Audit, Wastage',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
                  if (qty <= 0 && type != 'SET') {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please enter a valid positive quantity')),
                    );
                    return;
                  }

                  Navigator.pop(ctx);
                  setState(() => _isLoading = true);
                  final success = await ProductionItemService.adjustStock(
                    id: item.id,
                    changeQty: qty,
                    type: type,
                    reason: reasonCtrl.text.trim(),
                  );
                  if (success) {
                    await _loadData();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Stock updated successfully!'), backgroundColor: Colors.green),
                    );
                  } else {
                    setState(() => _isLoading = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Failed to update stock'), backgroundColor: Colors.red),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: pri),
                child: const Text('Save Stock', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- Add / Edit Production Item Modal ---
  void _showAddEditModal({ProductionItemModel? existing}) {
    final isEditing = existing != null;
    bool isSubmitting = false;
    String? modalError;
    final itemCodeCtrl = TextEditingController(text: existing?.itemCode ?? '');
    final projectNameCtrl = TextEditingController(
        text: existing != null ? (existing.projectName.isNotEmpty ? existing.projectName : existing.description) : '');
    final drawingNoCtrl = TextEditingController(text: existing?.drawingNo ?? '');
    final itemNameCtrl = TextEditingController(text: existing?.itemName ?? '');
    final hsnCtrl = TextEditingController(text: existing?.hsn ?? '');
    final sellingPriceCtrl = TextEditingController(
        text: existing != null && existing.sellingPrice > 0 ? existing.sellingPrice.toString() : '');
    final discountCtrl = TextEditingController(
        text: existing != null && existing.discount > 0 ? existing.discount.toString() : '0');
    final stockQtyCtrl = TextEditingController(
        text: existing != null ? existing.stockQty.toString() : '0');
    final gstRateCtrl = TextEditingController(
        text: existing != null ? existing.gstRate.toStringAsFixed(0) : '18');
    final totalRateCtrl = TextEditingController(
        text: existing != null ? existing.effectiveTotalRate.toStringAsFixed(2) : '0.00');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    String selectedUnit = (existing != null && existing.unit.isNotEmpty && ['PCS', 'NOS'].contains(existing.unit.toUpperCase()))
        ? existing.unit.toUpperCase()
        : 'PCS';
    String selectedGrade = existing?.grade ?? '';
    String discountType = existing?.discountType ?? '%';
    String gstType = existing?.gstType ?? 'without_gst';

    List<String> photos = List<String>.from(existing?.photos ?? []);
    if (photos.isEmpty && existing?.photo != null && existing!.photo.isNotEmpty) {
      photos.add(existing.photo);
    }
    List<ProductionItemDocument> documents = List<ProductionItemDocument>.from(existing?.documents ?? []);

    void recalculateRate() {
      final sp = double.tryParse(sellingPriceCtrl.text.trim()) ?? 0.0;
      final disc = double.tryParse(discountCtrl.text.trim()) ?? 0.0;
      double base = sp;
      if (discountType == '%') {
        base -= (base * (disc / 100.0));
      } else {
        base -= disc;
      }
      if (base < 0) base = 0;
      if (gstType == 'with_gst') {
        final gRate = double.tryParse(gstRateCtrl.text.trim()) ?? 18.0;
        base += (base * (gRate / 100.0));
      }
      totalRateCtrl.text = base.toStringAsFixed(2);
    }

    // Initial calculation if empty
    if (!isEditing) {
      recalculateRate();
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Dialog(
            backgroundColor: priBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 850, maxHeight: 750),
              child: Column(
                children: [
                  // Modal Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: borderColor)),
                      color: secBg,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(isEditing ? Icons.edit_rounded : Icons.add_circle_outline_rounded, color: pri),
                            const SizedBox(width: 10),
                            Text(
                              isEditing ? 'Edit Inventory Item' : 'New Inventory Item',
                              style: TextStyle(fontSize: titleMedium, fontWeight: bold, color: priText),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  // Modal Body Form
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // SECTION 1: Item Identification
                          _buildSectionTitle('1. Item Identification & Details'),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: itemNameCtrl,
                                  style: TextStyle(fontSize: bodyMedium, color: priText),
                                  decoration: _modalInputDecoration(
                                    labelText: 'Item Name *',
                                    hintText: 'e.g. FORESIGHT',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: itemCodeCtrl,
                                  style: TextStyle(fontSize: bodyMedium, color: priText),
                                  decoration: _modalInputDecoration(
                                    labelText: 'Item Code',
                                    hintText: 'e.g. F-OL_700',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: projectNameCtrl,
                                  style: TextStyle(fontSize: bodyMedium, color: priText),
                                  decoration: _modalInputDecoration(
                                    labelText: 'Project / Description',
                                    hintText: 'e.g. PROJECT-OL_700',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: drawingNoCtrl,
                                  style: TextStyle(fontSize: bodyMedium, color: priText),
                                  decoration: _modalInputDecoration(
                                    labelText: 'Drawing No.',
                                    hintText: 'e.g. DWG-1029',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  value: selectedGrade.isNotEmpty && _grades.any((g) => g.name == selectedGrade)
                                      ? selectedGrade
                                      : null,
                                  hint: Text('Please Select Grade', style: TextStyle(fontSize: bodySmall, color: hintColor)),
                                  decoration: _modalInputDecoration(
                                    labelText: 'Material Grade',
                                    hintText: 'Please Select Grade',
                                  ),
                                  items: _grades
                                      .map((g) => DropdownMenuItem(value: g.name, child: Text(g.name, overflow: TextOverflow.ellipsis)))
                                      .toList(),
                                  onChanged: (val) => setModalState(() => selectedGrade = val ?? ''),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  value: ['PCS', 'NOS'].contains(selectedUnit) ? selectedUnit : 'PCS',
                                  hint: Text('Please Select Unit', style: TextStyle(fontSize: bodySmall, color: hintColor)),
                                  decoration: _modalInputDecoration(
                                    labelText: 'Unit (PCS / NOS)',
                                    hintText: 'Please Select Unit',
                                  ),
                                  items: ['PCS', 'NOS']
                                      .map((u) => DropdownMenuItem(value: u, child: Text(u, overflow: TextOverflow.ellipsis)))
                                      .toList(),
                                  onChanged: (val) => setModalState(() => selectedUnit = val ?? 'PCS'),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: TextField(
                                  controller: hsnCtrl,
                                  style: TextStyle(fontSize: bodyMedium, color: priText),
                                  decoration: _modalInputDecoration(
                                    labelText: 'HSN / SAC Code',
                                    hintText: 'e.g. 8483',
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 24),
                          // SECTION 2: Pricing, Quantity, Discount & GST
                          _buildSectionTitle('2. Pricing, Quantity & Rate Calculation'),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: sellingPriceCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  style: TextStyle(fontSize: bodyMedium, color: priText),
                                  onChanged: (_) => setModalState(() => recalculateRate()),
                                  decoration: _modalInputDecoration(
                                    labelText: 'Sale Price (₹) *',
                                    hintText: 'e.g. 450.00',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: stockQtyCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  style: TextStyle(fontSize: bodyMedium, color: priText),
                                  onChanged: (_) => setModalState(() => recalculateRate()),
                                  decoration: _modalInputDecoration(
                                    labelText: 'Quantity (Qty)',
                                    hintText: 'e.g. 1',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                flex: 3,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: TextField(
                                            controller: discountCtrl,
                                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                            style: TextStyle(fontSize: bodyMedium, color: priText),
                                            onChanged: (_) => setModalState(() => recalculateRate()),
                                            decoration: _modalInputDecoration(
                                              labelText: 'Discount',
                                              hintText: '0',
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        ToggleButtons(
                                          isSelected: [discountType == '%', discountType == 'flat'],
                                          onPressed: (index) {
                                            setModalState(() {
                                              discountType = index == 0 ? '%' : 'flat';
                                              recalculateRate();
                                            });
                                          },
                                          borderRadius: BorderRadius.circular(10),
                                          borderWidth: 1.0,
                                          borderColor: borderColor,
                                          selectedBorderColor: pri,
                                          selectedColor: Colors.white,
                                          fillColor: pri,
                                          color: secText,
                                          constraints: const BoxConstraints(minWidth: 42, minHeight: 46),
                                          children: const [
                                            Text('%', style: TextStyle(fontWeight: FontWeight.bold)),
                                            Text('₹', style: TextStyle(fontWeight: FontWeight.bold)),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Builder(
                                      builder: (_) {
                                        final spVal = double.tryParse(sellingPriceCtrl.text.trim()) ?? 0.0;
                                        final discVal = double.tryParse(discountCtrl.text.trim()) ?? 0.0;
                                        final calcDisc = discountType == '%' ? (spVal * discVal / 100.0) : discVal;
                                        return Padding(
                                          padding: const EdgeInsets.only(left: 4),
                                          child: Text(
                                            '(₹ ${calcDisc.toStringAsFixed(2)})',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF475569),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  value: gstType,
                                  decoration: _modalInputDecoration(labelText: 'GST Status'),
                                  items: const [
                                    DropdownMenuItem(value: 'without_gst', child: Text('Without GST (0%)', overflow: TextOverflow.ellipsis)),
                                    DropdownMenuItem(value: 'with_gst', child: Text('With GST', overflow: TextOverflow.ellipsis)),
                                  ],
                                  onChanged: (val) {
                                    setModalState(() {
                                      gstType = val ?? 'without_gst';
                                      recalculateRate();
                                    });
                                  },
                                ),
                              ),
                              if (gstType == 'with_gst') ...[
                                const SizedBox(width: 14),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    isExpanded: true,
                                    value: ['0', '5', '12', '18', '28'].contains(gstRateCtrl.text.trim())
                                        ? gstRateCtrl.text.trim()
                                        : '18',
                                    decoration: _modalInputDecoration(labelText: 'GST Rate (%)'),
                                    items: const [
                                      DropdownMenuItem(value: '5', child: Text('5% GST', overflow: TextOverflow.ellipsis)),
                                      DropdownMenuItem(value: '12', child: Text('12% GST', overflow: TextOverflow.ellipsis)),
                                      DropdownMenuItem(value: '18', child: Text('18% GST', overflow: TextOverflow.ellipsis)),
                                      DropdownMenuItem(value: '28', child: Text('28% GST', overflow: TextOverflow.ellipsis)),
                                    ],
                                    onChanged: (val) {
                                      setModalState(() {
                                        gstRateCtrl.text = val ?? '18';
                                        recalculateRate();
                                      });
                                    },
                                  ),
                                ),
                              ],
                              const SizedBox(width: 14),
                              Expanded(
                                child: TextField(
                                  controller: totalRateCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  style: TextStyle(fontSize: bodyMedium, fontWeight: bold, color: pri),
                                  decoration: _modalInputDecoration(
                                    labelText: 'Total Rate per Piece (₹)',
                                    hintText: 'Auto-calculated',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Builder(
                            builder: (_) {
                              final spVal = double.tryParse(sellingPriceCtrl.text.trim()) ?? 0.0;
                              final discVal = double.tryParse(discountCtrl.text.trim()) ?? 0.0;
                              final qtyVal = double.tryParse(stockQtyCtrl.text.trim()) ?? 0.0;
                              double unitRate = spVal;
                              if (discountType == '%') {
                                unitRate -= (unitRate * (discVal / 100.0));
                              } else {
                                unitRate -= discVal;
                              }
                              if (unitRate < 0) unitRate = 0;
                              if (gstType == 'with_gst') {
                                final gRate = double.tryParse(gstRateCtrl.text.trim()) ?? 18.0;
                                unitRate += (unitRate * (gRate / 100.0));
                              }
                              final totalAmountVal = unitRate * (qtyVal > 0 ? qtyVal : 1.0);

                              if (unitRate <= 0) return const SizedBox.shrink();

                              return Container(
                                margin: const EdgeInsets.only(top: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: pri.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: pri.withOpacity(0.2)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.info_outline_rounded, size: 16, color: pri),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Rate / Pc: ₹${unitRate.toStringAsFixed(2)} • Total Amount (${qtyVal > 0 ? qtyVal.toStringAsFixed(0) : '1'} ${selectedUnit.isNotEmpty ? selectedUnit : 'PCS'}): ₹${totalAmountVal.toStringAsFixed(2)}',
                                        style: TextStyle(fontSize: 12, fontWeight: semiBold, color: pri),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 24),
                          // SECTION 3: Images & Technical Drawings
                          _buildSectionTitle('3. Images & Drawing Upload'),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              ElevatedButton.icon(
                                onPressed: () async {
                                  final picked = await pickFileBytes();
                                  if (picked != null && picked['bytes'] != null) {
                                    try {
                                      final uploadRes = await ApiService.uploadFile(
                                        '/upload-basic',
                                        picked['name'] ?? 'photo.jpg',
                                        picked['bytes'] as List<int>,
                                      );
                                      if (uploadRes != null && uploadRes['url'] != null) {
                                        setModalState(() {
                                          photos.add(uploadRes['url'].toString());
                                        });
                                      }
                                    } catch (e) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Upload failed: $e'), backgroundColor: error),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(Icons.add_a_photo_rounded, size: 16),
                                label: const Text('Upload Image'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: pri.withOpacity(0.1),
                                  foregroundColor: pri,
                                  elevation: 0,
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  final picked = await pickFileBytes();
                                  if (picked != null && picked['bytes'] != null) {
                                    try {
                                      final uploadRes = await ApiService.uploadFile(
                                        '/upload-basic',
                                        picked['name'] ?? 'drawing.pdf',
                                        picked['bytes'] as List<int>,
                                      );
                                      if (uploadRes != null && uploadRes['url'] != null) {
                                        setModalState(() {
                                          final docName = picked['name'] ?? 'Document';
                                          documents.add(ProductionItemDocument(
                                            name: docName,
                                            url: uploadRes['url'].toString(),
                                          ));
                                        });
                                      }
                                    } catch (e) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Upload failed: $e'), backgroundColor: error),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                                label: const Text('Attach Drawing / PDF'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blueAccent.withOpacity(0.1),
                                  foregroundColor: Colors.blueAccent,
                                  elevation: 0,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Thumbnails preview
                          if (photos.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: photos.map((url) {
                                final fullUrl = ApiService.formatFileUrl(url);
                                return Stack(
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        if (fullUrl.isNotEmpty) {
                                          html.window.open(fullUrl, '_blank');
                                        }
                                      },
                                      borderRadius: BorderRadius.circular(8),
                                      child: Tooltip(
                                        message: 'Click to view image',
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
                                              color: Colors.grey.shade200,
                                              child: const Icon(Icons.broken_image_rounded, size: 20, color: Colors.grey),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 0,
                                      right: 0,
                                      child: InkWell(
                                        onTap: () => setModalState(() => photos.remove(url)),
                                        child: Container(
                                          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                          padding: const EdgeInsets.all(2),
                                          child: const Icon(Icons.close, size: 14, color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),

                          // Attached Documents list
                          if (documents.isNotEmpty)
                            Column(
                              children: documents.map((doc) {
                                final fullUrl = ApiService.formatFileUrl(doc.url);
                                return Container(
                                  margin: const EdgeInsets.only(top: 8),
                                  decoration: BoxDecoration(
                                    color: secBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(8),
                                      onTap: () {
                                        if (fullUrl.isNotEmpty) {
                                          html.window.open(fullUrl, '_blank');
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        child: Row(
                                          children: [
                                            Icon(Icons.attachment_rounded, size: 18, color: pri),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                doc.name,
                                                style: TextStyle(
                                                  fontSize: bodySmall,
                                                  color: priText,
                                                  decoration: TextDecoration.underline,
                                                  decorationColor: pri.withOpacity(0.5),
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            IconButton(
                                              icon: Icon(Icons.open_in_new_rounded, size: 18, color: pri),
                                              tooltip: 'Open in new tab',
                                              onPressed: () {
                                                if (fullUrl.isNotEmpty) {
                                                  html.window.open(fullUrl, '_blank');
                                                }
                                              },
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                              tooltip: 'Remove',
                                              onPressed: () => setModalState(() => documents.remove(doc)),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),

                          const SizedBox(height: 24),
                          // SECTION 4: Notes
                          _buildSectionTitle('4. Notes'),
                          const SizedBox(height: 12),
                          TextField(
                            controller: notesCtrl,
                            maxLines: 2,
                            style: TextStyle(fontSize: bodyMedium, color: priText),
                            decoration: _modalInputDecoration(
                              labelText: 'Notes',
                              hintText: 'Additional notes or manufacturing instructions...',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (modalError != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.shade300),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline_rounded, color: Colors.red.shade700, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              modalError!,
                              style: TextStyle(
                                color: Colors.red.shade900,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close_rounded, size: 16, color: Colors.red.shade700),
                            onPressed: () => setModalState(() => modalError = null),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                    ),

                  // Modal Footer
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: borderColor)),
                      color: secBg,
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final name = itemNameCtrl.text.trim();
                                  if (name.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Item Name is required')),
                                    );
                                    return;
                                  }

                                  final sp = double.tryParse(sellingPriceCtrl.text.trim()) ?? 0.0;
                                  final disc = double.tryParse(discountCtrl.text.trim()) ?? 0.0;
                                  final gRate = double.tryParse(gstRateCtrl.text.trim()) ?? 18.0;
                                  final tRate = double.tryParse(totalRateCtrl.text.trim()) ?? 0.0;

                                  final itemModel = ProductionItemModel(
                                    id: existing?.id ?? '',
                                    itemName: name,
                                    itemCode: itemCodeCtrl.text.trim(),
                                    projectName: projectNameCtrl.text.trim(),
                                    description: projectNameCtrl.text.trim(),
                                    drawingNo: drawingNoCtrl.text.trim(),
                                    grade: selectedGrade,
                                    unit: selectedUnit.isNotEmpty ? selectedUnit : 'PCS',
                                    hsn: hsnCtrl.text.trim(),
                                    sellingPrice: sp,
                                    discount: disc,
                                    discountType: discountType,
                                    gstType: gstType,
                                    gstRate: gRate,
                                    totalRate: tRate,
                                    stockQty: double.tryParse(stockQtyCtrl.text.trim()) ?? 0.0,
                                    photos: photos,
                                    photo: photos.isNotEmpty ? photos.first : '',
                                    documents: documents,
                                    notes: notesCtrl.text.trim(),
                                  );

                                  setModalState(() {
                                    isSubmitting = true;
                                    modalError = null;
                                  });

                                  try {
                                    if (isEditing) {
                                      await ProductionItemService.updateProductionItem(itemModel);
                                    } else {
                                      await ProductionItemService.addProductionItem(itemModel);
                                    }

                                    if (ctx.mounted) Navigator.pop(ctx);
                                    await _loadData();
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Inventory Item ${isEditing ? 'updated' : 'created'} successfully!'),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    }
                                  } catch (err) {
                                    setModalState(() {
                                      isSubmitting = false;
                                      modalError = err.toString();
                                    });
                                  }
                                },
                          style: ElevatedButton.styleFrom(backgroundColor: pri),
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : Text(
                                  isEditing ? 'Save Changes' : 'Create Item',
                                  style: const TextStyle(color: Colors.white, fontWeight: bold),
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
    );
  }

  InputDecoration _modalInputDecoration({
    required String labelText,
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      isDense: true,
      labelText: labelText,
      labelStyle: TextStyle(fontSize: bodySmall, color: secText, fontWeight: medium),
      hintText: hintText,
      hintStyle: TextStyle(fontSize: bodySmall, color: hintColor),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: priBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: pri, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: error, width: 1.2),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: bodyLarge,
        fontWeight: bold,
        color: priText,
        letterSpacing: 0.2,
      ),
    );
  }

  // --- Document Viewer Dialog ---
  void _showDocumentsDialog(ProductionItemModel item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${item.itemName} — Attached Documents'),
        content: SizedBox(
          width: 450,
          child: item.documents.isEmpty
              ? const Text('No documents attached.')
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: item.documents.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, idx) {
                    final doc = item.documents[idx];
                    final fullUrl = ApiService.formatFileUrl(doc.url);
                    return ListTile(
                      leading: Icon(Icons.picture_as_pdf_rounded, color: pri),
                      title: Text(doc.name),
                      trailing: IconButton(
                        icon: const Icon(Icons.open_in_new_rounded),
                        onPressed: () {
                          if (fullUrl.isNotEmpty) {
                            html.window.open(fullUrl, '_blank');
                          }
                        },
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  // --- BOM Details Preview Dialog ---
  void _showBomDetailsDialog(ProductionItemModel item, ItemRequirementModel req) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.schema_rounded, color: pri),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('BOM Recipe — ${item.itemName}', style: TextStyle(fontSize: titleMedium, fontWeight: bold)),
                  if (req.itemCode.isNotEmpty) Text('Code: ${req.itemCode}', style: TextStyle(fontSize: bodySmall, color: secText)),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildBomSectionHeader('Raw Materials (${req.rawMaterials.length})', Icons.raw_on_rounded),
                if (req.rawMaterials.isEmpty)
                  const Text('No raw materials assigned', style: TextStyle(fontSize: 12, color: Colors.grey))
                else
                  ...req.rawMaterials.map((m) => ListTile(
                        dense: true,
                        title: Text(m.materialName, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('Grade: ${m.grade} • Cut Length: ${m.cutLength} ${m.unitOfMeasure} • Qty: ${m.quantityPerPiece}'),
                      )),
                const Divider(),
                _buildBomSectionHeader('Machines (${req.machines.length})', Icons.precision_manufacturing_rounded),
                if (req.machines.isEmpty)
                  const Text('No machines assigned', style: TextStyle(fontSize: 12, color: Colors.grey))
                else
                  ...req.machines.map((mach) => ListTile(
                        dense: true,
                        title: Text(mach.machineName, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('Code: ${mach.machineCode}'),
                      )),
                const Divider(),
                _buildBomSectionHeader('Tooling Requirements (${req.tools.length})', Icons.handyman_rounded),
                if (req.tools.isEmpty)
                  const Text('No tools assigned', style: TextStyle(fontSize: 12, color: Colors.grey))
                else
                  ...req.tools.map((t) => ListTile(
                        dense: true,
                        title: Text(t.toolName, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('Code: ${t.toolCode} • Qty: ${t.quantityRequired} • Section: ${t.sectionName}'),
                      )),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pushNamed(context, '/master-data/item-requirements');
            },
            icon: const Icon(Icons.edit, size: 16, color: Colors.white),
            label: const Text('Open Recipe Master', style: TextStyle(color: Colors.white)),
            style: ElevatedButton.styleFrom(backgroundColor: pri),
          ),
        ],
      ),
    );
  }

  Widget _buildBomSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: pri),
        const SizedBox(width: 8),
        Text(title, style: TextStyle(fontSize: bodyMedium, fontWeight: bold, color: priText)),
      ],
    );
  }

  // --- Navigate to BOM Config ---
  void _navigateToBomConfig(ProductionItemModel item) {
    Navigator.pushNamed(context, '/master-data/item-requirements');
  }

  // --- Delete Item ---
  void _confirmDelete(ProductionItemModel item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Inventory Item'),
        content: Text('Are you sure you want to remove "${item.itemName}" from inventory?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _isLoading = true);
              final ok = await ProductionItemService.deleteProductionItem(item.id);
              if (ok) {
                await _loadData();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Item deleted successfully'), backgroundColor: Colors.green),
                );
              } else {
                setState(() => _isLoading = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to delete item'), backgroundColor: Colors.red),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- Image Zoom Modal ---
  void _showImageZoomModal(String fullUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(fullUrl, fit: BoxFit.contain),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 28),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  String _formatCurrency(double amount) {
    if (amount >= 10000000) {
      return '${(amount / 10000000).toStringAsFixed(2)} Cr';
    } else if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(2)} Lakh';
    } else {
      return amount.toStringAsFixed(2);
    }
  }
}
