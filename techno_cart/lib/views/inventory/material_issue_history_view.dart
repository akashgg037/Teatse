import 'package:flutter/material.dart';
import 'package:techno_cart/models/material_issue_model.dart';
import 'package:techno_cart/services/inventory_service.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';

class MaterialIssueHistoryView extends StatefulWidget {
  const MaterialIssueHistoryView({super.key});

  @override
  State<MaterialIssueHistoryView> createState() => _MaterialIssueHistoryViewState();
}

class _MaterialIssueHistoryViewState extends State<MaterialIssueHistoryView> {
  List<MaterialIssueModel> _history = [];
  List<MaterialIssueModel> _filteredHistory = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _searchCtrl.addListener(_applyFilter);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    setState(() => _loading = true);
    final historyList = await InventoryService.getMaterialIssueHistory();
    if (mounted) {
      setState(() {
        _history = historyList;
        _loading = false;
        _applyFilter();
      });
    }
  }

  void _applyFilter() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredHistory = _history.where((item) {
        return query.isEmpty ||
            item.materialName.toLowerCase().contains(query) ||
            item.productionOrderId.toLowerCase().contains(query) ||
            item.slipNumber.toLowerCase().contains(query) ||
            item.operatorName.toLowerCase().contains(query);
      }).toList();
    });
  }

  String _formatQty(double qty) {
    if (qty == 0) return '0';
    if (qty % 1 == 0) return qty.toInt().toString();
    String s = qty.toStringAsFixed(3);
    while (s.contains('.') && (s.endsWith('0') || s.endsWith('.'))) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final isMobileScreen = Responsive.isMobile(context);
    return AppShell(
      pageTitle: 'Material Issue History',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 4,
      child: Padding(
        padding: EdgeInsets.all(isMobileScreen ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Page Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(
                        text: 'Material Issue History',
                        fontsize: isMobileScreen ? 18 : 20,
                        fontWeight: FontWeight.bold,
                        color: priText,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Track released raw material stock logs issued to operators.',
                        style: TextStyle(fontSize: isMobileScreen ? 12 : 13, color: secText),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  color: pri,
                  tooltip: 'Refresh History',
                  onPressed: _loadHistory,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Search Bar
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: TextField(
                controller: _searchCtrl,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Search by material, order id, slip number...',
                  hintStyle: TextStyle(color: secText, fontSize: 13),
                  prefixIcon: Icon(Icons.search_rounded, color: secText, size: 20),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Content Layout
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredHistory.isEmpty
                      ? Center(
                          child: TextWidget(
                            text: _searchCtrl.text.isEmpty
                                ? 'No issue logs found.'
                                : 'No issue logs match your search.',
                            fontsize: 14,
                            color: secText,
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final isMobile = isMobileScreen || constraints.maxWidth < 800;

                            // ── Mobile View: Cards List ──
                            if (isMobile) {
                              return Column(
                                children: [
                                  Expanded(
                                    child: ListView.separated(
                                      itemCount: _filteredHistory.length,
                                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                                      itemBuilder: (ctx, index) {
                                        final log = _filteredHistory[index];
                                        final d = log.issueDate.toLocal();
                                        final formattedDate = '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
                                        return Container(
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(color: borderColor),
                                            boxShadow: const [
                                              BoxShadow(color: shadowColor, blurRadius: 4, offset: Offset(0, 2)),
                                            ],
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: pri.withOpacity(0.1),
                                                      borderRadius: BorderRadius.circular(6),
                                                      border: Border.all(color: pri.withOpacity(0.3)),
                                                    ),
                                                    child: Text(
                                                      log.slipNumber,
                                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: pri),
                                                    ),
                                                  ),
                                                  Text(
                                                    formattedDate,
                                                    style: TextStyle(fontSize: 11, color: secText),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 10),
                                              Text(
                                                log.materialName,
                                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: priText),
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  if (log.grade.isNotEmpty) ...[
                                                    Text('Grade: ${log.grade}', style: TextStyle(fontSize: 12, color: secText)),
                                                    const SizedBox(width: 8),
                                                  ],
                                                  if (log.size.isNotEmpty) ...[
                                                    Text('•  Size: ${log.size}', style: TextStyle(fontSize: 12, color: secText)),
                                                  ],
                                                ],
                                              ),
                                              const Divider(height: 16),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text('Order ID', style: TextStyle(fontSize: 10, color: secText)),
                                                      const SizedBox(height: 2),
                                                      Text(log.productionOrderId, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: priText)),
                                                    ],
                                                  ),
                                                  Column(
                                                    crossAxisAlignment: CrossAxisAlignment.center,
                                                    children: [
                                                      Text('Operator', style: TextStyle(fontSize: 10, color: secText)),
                                                      const SizedBox(height: 2),
                                                      Text(log.operatorName.isNotEmpty ? log.operatorName : 'N/A', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: priText)),
                                                    ],
                                                  ),
                                                  Column(
                                                    crossAxisAlignment: CrossAxisAlignment.end,
                                                    children: [
                                                      Text('Qty Issued', style: TextStyle(fontSize: 10, color: secText)),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '${_formatQty(log.issuedQty)} ${log.unit}',
                                                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: error),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Total: ${_filteredHistory.length} release log(s)',
                                    style: TextStyle(fontSize: 12, color: secText),
                                  ),
                                ],
                              );
                            }

                            // ── Desktop / Tablet View: Table ──
                            return Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                children: [
                                  // Table Header Row
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                    decoration: BoxDecoration(
                                      color: lightBg,
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                                      border: Border(bottom: BorderSide(color: borderColor)),
                                    ),
                                    child: Row(
                                      children: [
                                        _headerCell('Issue Date', flex: 2),
                                        _headerCell('Prod Order ID', flex: 2),
                                        _headerCell('Slip No', flex: 2),
                                        _headerCell('Material Name', flex: 3),
                                        _headerCell('Grade', flex: 2),
                                        _headerCell('Size', flex: 1),
                                        _headerCell('Qty Issued', flex: 2, align: TextAlign.right),
                                        _headerCell('Operator', flex: 2, align: TextAlign.right),
                                      ],
                                    ),
                                  ),

                                  // Table Body Logs list
                                  Expanded(
                                    child: ListView.separated(
                                      itemCount: _filteredHistory.length,
                                      separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                                      itemBuilder: (ctx, index) {
                                        final log = _filteredHistory[index];
                                        final d = log.issueDate.toLocal();
                                        final formattedDate = '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                          color: index.isEven ? Colors.white : lightBg.withOpacity(0.5),
                                          child: Row(
                                            children: [
                                              _dataCell(formattedDate, flex: 2, color: secText),
                                              _dataCell(log.productionOrderId, flex: 2, fontWeight: FontWeight.w600),
                                              _dataCell(log.slipNumber, flex: 2, color: pri),
                                              _dataCell(log.materialName, flex: 3, fontWeight: FontWeight.w600),
                                              _dataCell(log.grade, flex: 2),
                                              _dataCell(log.size, flex: 1),
                                              _dataCell('${_formatQty(log.issuedQty)} ${log.unit}', flex: 2, align: TextAlign.right, color: error, fontWeight: FontWeight.bold),
                                              _dataCell(log.operatorName, flex: 2, align: TextAlign.right),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ),

                                  // Footer count row
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: lightBg,
                                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                                      border: Border(top: BorderSide(color: borderColor)),
                                    ),
                                    child: Row(
                                      children: [
                                        TextWidget(
                                          text: 'Total: ${_filteredHistory.length} release log(s)',
                                          fontsize: 12,
                                          color: secText,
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
          ],
        ),
      ),
    );
  }

  Widget _headerCell(String text, {required int flex, TextAlign align = TextAlign.left}) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: secText,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _dataCell(
    String text, {
    required int flex,
    Color? color,
    FontWeight fontWeight = FontWeight.w400,
    TextAlign align = TextAlign.left,
  }) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 13,
          color: color ?? priText,
          fontWeight: fontWeight,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
