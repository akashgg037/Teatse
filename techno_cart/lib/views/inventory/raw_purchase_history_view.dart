import 'package:flutter/foundation.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
// ignore: avoid_web_libraries_in_flutter
import 'package:techno_cart/utils/web_stubs.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/inventory_service.dart';
import 'package:techno_cart/services/purchase_invoice_service.dart';
import 'package:techno_cart/models/purchase_invoice_model.dart';
import 'package:techno_cart/views/purchases/create_purchase_invoice_view.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';

class RawPurchaseHistoryView extends StatefulWidget {
  const RawPurchaseHistoryView({super.key});

  @override
  State<RawPurchaseHistoryView> createState() => _RawPurchaseHistoryViewState();
}

class _RawPurchaseHistoryViewState extends State<RawPurchaseHistoryView> {
  List<Map<String, dynamic>> _purchases = [];
  List<Map<String, dynamic>> _filteredPurchases = [];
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
    final list = await InventoryService.getPurchaseOrders();
    try {
      final piList = await PurchaseInvoiceService.getPurchaseInvoices();
      final piMapped = piList.map((pi) => {
        'id': pi.id,
        '_id': pi.id,
        'isPurchaseInvoice': true,
        'poId': (pi.poNo ?? '').isNotEmpty ? pi.poNo! : ((pi.invoiceNo ?? '').isNotEmpty ? pi.invoiceNo! : 'PI-${pi.id ?? ""}'),
        'invoiceNo': pi.invoiceNo ?? '',
        'supplier': pi.partyName,
        'createdAt': pi.invoiceDate.toIso8601String(),
        'invoiceFile': pi.supplierInvoiceFile,
        'rawPiModel': pi,
        'items': pi.items.map((i) => {
          'name': i.description,
          'grade': i.material,
          'shape': i.shape,
          'qty': i.qty,
          'rate': i.rate,
          'unit': i.unit,
          'amount': i.amount,
        }).toList(),
        'totalAmount': pi.totalAmount,
      }).toList();

      final existingIds = list.map((e) => (e['id'] ?? e['_id'])?.toString()).toSet();
      for (final mapped in piMapped) {
        final mid = mapped['id']?.toString();
        if (mid == null || !existingIds.contains(mid)) {
          list.add(mapped);
        }
      }

      list.sort((a, b) {
        final dA = a['createdAt'] != null ? DateTime.tryParse(a['createdAt'].toString()) : null;
        final dB = b['createdAt'] != null ? DateTime.tryParse(b['createdAt'].toString()) : null;
        if (dA == null || dB == null) return 0;
        return dB.compareTo(dA);
      });
    } catch (_) {}

    if (mounted) {
      setState(() {
        _purchases = list;
        _loading = false;
        _applyFilter();
      });
    }
  }

  void _applyFilter() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredPurchases = _purchases.where((po) {
        final supplier = (po['supplier'] ?? '').toString().toLowerCase();
        final poId = (po['poId'] ?? '').toString().toLowerCase();
        final invoiceNo = (po['invoiceNo'] ?? '').toString().toLowerCase();
        return query.isEmpty ||
            supplier.contains(query) ||
            poId.contains(query) ||
            invoiceNo.contains(query);
      }).toList();
    });
  }

  void _showPoItemsDialog(Map<String, dynamic> po) {
    final List items = po['items'] is List ? po['items'] as List : [];
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    String formatSpecs(Map item) {
      final width = (item['width'] ?? '').toString().trim();
      final thickness = (item['thickness'] ?? '').toString().trim();
      final radius = (item['radius'] ?? '').toString().trim();
      final size = (item['size'] ?? item['diameter'] ?? item['specs'] ?? item['specification'] ?? item['spec'] ?? item['dimension'] ?? item['itemDescription'] ?? '').toString().trim();
      final description = (item['description'] ?? item['name'] ?? '').toString().trim();
      final grade = (item['grade'] ?? '').toString().trim();
      final shape = (item['shape'] ?? '').toString().trim().toLowerCase();

      List<String> specs = [];

      // 1. Direct width & thickness
      if (width.isNotEmpty && thickness.isNotEmpty) {
        specs.add('$width × $thickness mm');
      } else if (width.isNotEmpty) {
        specs.add('W: $width mm');
      } else if (thickness.isNotEmpty) {
        specs.add('Thk: $thickness mm');
      }

      // 2. Direct radius
      if (radius.isNotEmpty) {
        specs.add('Radius: $radius mm');
      }

      // 3. Direct size or dimension
      if (specs.isEmpty && size.isNotEmpty) {
        specs.add(size.toLowerCase().contains('mm') ? size : '$size mm');
      }

      // 4. Fallback: Parse dimension pattern (e.g. 50x12 or 50 x 12 or 50mm) from grade/description text
      if (specs.isEmpty) {
        final combinedText = '$grade $description';
        final match = RegExp(r'(\d+(?:\.\d+)?\s*(?:x|\*|×)\s*\d+(?:\.\d+)?(?:\s*mm)?)', caseSensitive: false).firstMatch(combinedText);
        if (match != null) {
          final found = match.group(1)!;
          specs.add(found.toLowerCase().contains('mm') ? found : '$found mm');
        }
      }

      // 5. Fallback: Parse single mm pattern (e.g. 50mm or 50 mm)
      if (specs.isEmpty) {
        final combinedText = '$grade $description';
        final matchMm = RegExp(r'(\d+(?:\.\d+)?\s*mm)', caseSensitive: false).firstMatch(combinedText);
        if (matchMm != null) {
          specs.add(matchMm.group(1)!);
        }
      }

      if (specs.isEmpty) {
        return 'N/A';
      }

      return specs.join(' | ');
    }

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 10,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.inventory_2_rounded, color: pri, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: 'Purchase Order Items',
                      fontsize: isMobile ? 15 : 17,
                      fontWeight: bold,
                      color: priText,
                    ),
                    const SizedBox(height: 2),
                    TextWidget(
                      text: 'PO Ref: ${po['poId'] ?? po['invoiceNo'] ?? 'N/A'}',
                      fontsize: 12,
                      color: secText,
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: isMobile ? double.maxFinite : 750,
            child: items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Center(child: TextWidget(text: 'No items found in this purchase order.', fontsize: 14, color: secText)),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (ctx, index) {
                      final item = items[index] as Map;
                      final name = (item['name'] ?? 'Unnamed Item').toString();
                      final shape = (item['shape'] ?? '').toString();
                      final grade = (item['grade'] ?? '').toString();
                      final qty = item['qty'] ?? 0;
                      final unit = item['unit'] ?? 'KGS';
                      final rate = (item['rate'] ?? 0).toDouble();
                      final amount = (item['amount'] ?? (rate * (qty is num ? qty : 0))).toDouble();
                      final formattedSpecs = formatSpecs(item);

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: const Color(0xFFA7F3D0)),
                                  ),
                                  child: Text(
                                    '$qty $unit',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF047857)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                if (shape.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: const Color(0xFFD1D5DB)),
                                    ),
                                    child: Text(
                                      'Shape: $shape',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF374151)),
                                    ),
                                  ),
                                if (grade.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: const Color(0xFFD1D5DB)),
                                    ),
                                    child: Text(
                                      'Grade: $grade',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF374151)),
                                    ),
                                  ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F4F6),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFFE5E7EB)),
                                  ),
                                  child: Text(
                                    'Specs: $formattedSpecs',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1F2937)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Rate: ₹${rate.toStringAsFixed(2)} / $unit',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                                ),
                                Text(
                                  'Line Total: ₹${amount.toStringAsFixed(2)}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: pri,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              ),
              child: const Text('Close', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    return AppShell(
      pageTitle: 'Purchase History',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 4,
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Page Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextWidget(
                        text: 'Raw Material Purchase History',
                        fontsize: isMobile ? 18 : 22,
                        fontWeight: FontWeight.bold,
                        color: priText,
                      ),
                      const SizedBox(height: 4),
                      TextWidget(
                        text: 'Reference log of all invoice document uploads and manual purchases.',
                        fontsize: isMobile ? 12 : 13,
                        color: secText,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  color: pri,
                  tooltip: 'Refresh Purchase History',
                  onPressed: _loadHistory,
                ),
              ],
            ),
            const SizedBox(height: 16),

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
                  hintText: isMobile ? 'Search supplier, PO, invoice...' : 'Search by supplier name, PO number, or invoice number...',
                  hintStyle: TextStyle(color: secText, fontSize: 13),
                  prefixIcon: Icon(Icons.search_rounded, color: secText, size: 20),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            _applyFilter();
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Purchases Table (Web) or Cards (Mobile)
            Expanded(
              child: isMobile
                  ? _buildMobileCards()
                  : _buildDesktopTable(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopTable() {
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
                _headerCell('Purchase Date', flex: 2),
                _headerCell('PO ID / Reference', flex: 2),
                _headerCell('Supplier', flex: 3),
                _headerCell('Invoice No', flex: 2),
                _headerCell('Total Items', flex: 1, align: TextAlign.center),
                _headerCell('Total Amount', flex: 2, align: TextAlign.right),
                _headerCell('Actions', flex: 3, align: TextAlign.right),
              ],
            ),
          ),

          // Table Body Logs list
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _filteredPurchases.isEmpty
                    ? Center(
                        child: TextWidget(
                          text: _searchCtrl.text.isEmpty
                              ? 'No purchase history found.'
                              : 'No purchase logs match your search.',
                          fontsize: 14,
                          color: secText,
                        ),
                      )
                    : ListView.separated(
                        itemCount: _filteredPurchases.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                        itemBuilder: (ctx, index) {
                          final po = _filteredPurchases[index];
                          final dt = po['createdAt'] != null ? DateTime.tryParse(po['createdAt']) : null;
                          final formattedDate = dt != null
                              ? '${dt.day.toString().padLeft(2, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.year}'
                              : 'N/A';

                          final itemsCount = List.from(po['items'] ?? []).length;
                          final invoiceFile = po['invoiceFile'] as String?;

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            color: index.isEven ? Colors.white : lightBg.withOpacity(0.5),
                            child: Row(
                              children: [
                                _dataCell(formattedDate, flex: 2, color: secText),
                                _dataCell(po['poId'] ?? '', flex: 2, fontWeight: FontWeight.w600),
                                _dataCell(po['supplier'] ?? 'Not Specified', flex: 3, fontWeight: FontWeight.w600),
                                _dataCell(po['invoiceNo'] ?? 'N/A', flex: 2, color: pri),
                                _dataCell(itemsCount.toString(), flex: 1, align: TextAlign.center),
                                _dataCell('₹${(po['totalAmount'] ?? 0.0).toStringAsFixed(2)}', flex: 2, align: TextAlign.right, color: Colors.green, fontWeight: FontWeight.bold),
                                
                                // Action Buttons
                                Expanded(
                                  flex: 3,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      IconButton(
                                        icon: Icon(Icons.list_alt_rounded, color: pri, size: 18),
                                        onPressed: () => _showPoItemsDialog(po),
                                        tooltip: 'Purchase Items Details',
                                        constraints: const BoxConstraints(),
                                        padding: const EdgeInsets.all(6),
                                      ),
                                      const SizedBox(width: 8),
                                      Builder(
                                        builder: (context) {
                                          final rawPiModel = po['rawPiModel'] as PurchaseInvoiceModel?;
                                          final hasDoc = (invoiceFile != null && invoiceFile.trim().isNotEmpty) || rawPiModel != null;

                                          return IconButton(
                                            icon: Icon(
                                              Icons.file_present_rounded,
                                              color: hasDoc ? Colors.indigo : Colors.grey.shade400,
                                              size: 18,
                                            ),
                                            onPressed: !hasDoc
                                                ? null
                                                : () {
                                                    if (invoiceFile != null && invoiceFile.trim().isNotEmpty) {
                                                      final fullUrl = ApiService.formatFileUrl(invoiceFile);
                                                      html.window.open(fullUrl, '_blank');
                                                    } else if (rawPiModel != null) {
                                                      Navigator.push(
                                                        context,
                                                        MaterialPageRoute(
                                                          builder: (_) => CreatePurchaseInvoiceView(
                                                            existingInvoice: rawPiModel,
                                                            readOnlyPreview: true,
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  },
                                            tooltip: hasDoc ? 'View Invoice Document' : 'No Document Attached',
                                            constraints: const BoxConstraints(),
                                            padding: const EdgeInsets.all(6),
                                          );
                                        },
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
                  text: 'Total: ${_filteredPurchases.length} purchase record(s)',
                  fontsize: 12,
                  color: secText,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileCards() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_filteredPurchases.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Center(
          child: TextWidget(
            text: _searchCtrl.text.isEmpty
                ? 'No purchase history found.'
                : 'No purchase logs match your search.',
            fontsize: 14,
            color: secText,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: _filteredPurchases.length,
            itemBuilder: (ctx, index) {
              final po = _filteredPurchases[index];
              final dt = po['createdAt'] != null ? DateTime.tryParse(po['createdAt']) : null;
              final formattedDate = dt != null
                  ? '${dt.day.toString().padLeft(2, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.year}'
                  : 'N/A';

              final itemsCount = List.from(po['items'] ?? []).length;
              final invoiceFile = po['invoiceFile'] as String?;
              final rawPiModel = po['rawPiModel'] as PurchaseInvoiceModel?;
              final hasDoc = (invoiceFile != null && invoiceFile.trim().isNotEmpty) || rawPiModel != null;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                  boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 4, offset: Offset(0, 1))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: TextWidget(
                            text: po['poId'] ?? 'N/A',
                            fontsize: 14,
                            fontWeight: bold,
                            color: pri,
                            oflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextWidget(
                          text: formattedDate,
                          fontsize: 11,
                          color: secText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextWidget(
                      text: po['supplier'] ?? 'Not Specified',
                      fontsize: 13,
                      fontWeight: semiBold,
                      color: priText,
                      oflow: TextOverflow.ellipsis,
                    ),
                    if ((po['invoiceNo'] ?? '').toString().isNotEmpty && po['invoiceNo'] != po['poId']) ...[
                      const SizedBox(height: 2),
                      TextWidget(
                        text: 'Invoice: ${po['invoiceNo']}',
                        fontsize: 11,
                        color: secText,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: priBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor),
                          ),
                          child: TextWidget(
                            text: '$itemsCount Item${itemsCount == 1 ? "" : "s"}',
                            fontsize: 11,
                            fontWeight: medium,
                            color: secText,
                          ),
                        ),
                        TextWidget(
                          text: '₹${(po['totalAmount'] ?? 0.0).toStringAsFixed(2)}',
                          fontsize: 14,
                          fontWeight: bold,
                          color: Colors.green.shade700,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _showPoItemsDialog(po),
                          icon: Icon(Icons.list_alt_rounded, size: 15, color: pri),
                          label: const Text('Items Spec', style: TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: pri,
                            side: BorderSide(color: pri.withOpacity(0.3)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.centerLeft,
          child: TextWidget(
            text: 'Total: ${_filteredPurchases.length} purchase record(s)',
            fontsize: 11,
            color: secText,
          ),
        ),
      ],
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
