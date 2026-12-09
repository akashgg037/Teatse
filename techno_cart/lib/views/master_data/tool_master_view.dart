import 'dart:async';
import 'package:techno_cart/services/api_service.dart';
import 'dart:convert';
import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:techno_cart/models/tool_master_model.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/services/tool_master_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/utils/error_dialog.dart';
import 'package:techno_cart/utils/web_stubs.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class ToolMasterView extends StatefulWidget {
  const ToolMasterView({super.key});

  @override
  State<ToolMasterView> createState() => _ToolMasterViewState();
}

class _ToolMasterViewState extends State<ToolMasterView> {
  List<ToolMasterModel> _allTools = [];
  List<ToolMasterModel> _filteredTools = [];
  List<OrderModel> _allOrders = [];
  bool _loading = true;
  String _selectedStatusFilter = 'All';
  final _searchCtrl = TextEditingController();
  int _currentPage = 1;
  int _rowsPerPage = 15;
  final List<int> _availableRowsPerPage = [10, 15, 25, 50, 100];
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _loadTools();
    _searchCtrl.addListener(_applyFilters);
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && !_loading) {
        _loadTools(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTools({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ToolMasterService.getTools(),
        OrderService.getOrders(),
      ]);
      final tools = results[0] as List<ToolMasterModel>;
      final orders = results[1] as List<OrderModel>;
      if (mounted) {
        setState(() {
          _allTools = tools;
          _allOrders = orders;
          _loading = false;
          _applyFilters();
        });
      }
    } catch (_) {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  int _getInUseCount(String toolCode) {
    int count = 0;
    for (final order in _allOrders) {
      for (final item in order.items) {
        if (item.productionStatus == 'shop_floor') {
          final hasReplacement = item.toolRequests.any((tr) =>
              tr.toolCode.trim().toLowerCase() == toolCode.trim().toLowerCase() &&
              (tr.status == 'issued' || tr.status == 'mounted'));

          final tools = item.getIssuedTools();
          for (final t in tools) {
            final tCode = (t['code'] ?? '').toString().trim().toLowerCase();
            if (tCode == toolCode.trim().toLowerCase()) {
              if (hasReplacement) {
                if (t['isReplacement'] == true) {
                  count += (t['qty'] as num?)?.toInt() ?? 1;
                }
              } else {
                count += (t['qty'] as num?)?.toInt() ?? 1;
              }
            }
          }
        }
      }
    }
    return count;
  }

  void _applyFilters() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredTools = _allTools.where((t) {
        final matchesQuery = query.isEmpty ||
            t.code.toLowerCase().contains(query) ||
            t.name.toLowerCase().contains(query) ||
            t.type.toLowerCase().contains(query) ||
            t.location.toLowerCase().contains(query);
        if (!matchesQuery) return false;

        if (_selectedStatusFilter == 'In Stock') {
          final inUseCount = _getInUseCount(t.code);
          final availQty = t.quantity - t.maintenanceQty - inUseCount;
          return availQty > 0 || (t.status == 'In Stock' && t.maintenanceQty == 0 && t.scrappedQty == 0 && inUseCount == 0);
        } else if (_selectedStatusFilter == 'In Use') {
          final inUseCount = _getInUseCount(t.code);
          return inUseCount > 0 || t.status == 'In Use';
        } else if (_selectedStatusFilter == 'Maintenance') {
          return t.maintenanceQty > 0 || t.status == 'Maintenance';
        } else if (_selectedStatusFilter == 'Scrap') {
          return t.scrappedQty > 0 || t.status == 'Scrap';
        }

        return true;
      }).toList();
      _currentPage = 1;
    });
  }

  String _detectToolCategory(String name) {
    final upper = name.toUpperCase();
    if (upper.contains('CCMT') || upper.contains('CNMG') || upper.contains('DCMT') ||
        upper.contains('DNMG') || upper.contains('TNMG') || upper.contains('VNMG') ||
        upper.contains('SNMX') || upper.contains('SPGT') || upper.contains('SPMG') ||
        upper.contains('APMT') || upper.contains('RPMT') || upper.contains('RDKW') ||
        upper.contains('SOMT') || upper.contains('INSERT') || upper.contains('TDC') ||
        upper.contains('TDJ') || upper.contains('16 ER') || upper.contains('16 IRM') ||
        upper.contains('VBMT') || upper.contains('VVMT') || upper.contains('RPMW')) {
      return 'Insert';
    }
    if (upper.contains('BALL NOSE') || upper.contains('BALLNOSE')) {
      return 'Ball Nose';
    }
    if (upper.contains('ENDMILL') || upper.contains('ENDMILLL')) {
      return 'Endmill';
    }
    if (upper.contains('DRILL') || upper.contains('CENTRAIL') || upper.contains('CENTRAL') || upper.contains('CENTRAI') || upper.contains('CD ')) {
      return 'Drill';
    }
    if (upper.contains('CUTTER') || upper.contains('DOVE MILL') || upper.contains('PICATANNY') || upper.contains('FACE MILL') || upper.contains('GROOVING')) {
      return 'Cutter';
    }
    if (upper.contains('COLLET') || upper.contains('MANDIL')) {
      return 'Collet';
    }
    if (upper.contains('TAP') || upper.contains('DIE') || upper.contains('TOTEM') || upper.contains('CHAMBER COD') || upper.contains('REMER')) {
      return 'Tap & Die';
    }
    if (upper.contains('ALLEN') || upper.contains('BOLT') || upper.contains('KEY') || upper.contains('TORX') || upper.contains('SCREW')) {
      return 'Hardware';
    }
    return 'General';
  }

  void _downloadExcelTemplate() {
    html.AnchorElement(href: '${ApiService.baseUrl}/tools/template')
      ..setAttribute('download', 'Tool_Master_Template.xlsx')
      ..target = '_blank'
      ..click();
  }

  void _downloadSampleCsv() {
    const sampleData = "Code,Name,Category,Size,Location,Quantity,Condition,Status\n"
        "TL-001,16 ER AG60-TC 4230,Insert,,Rack A-1,5,Good,In Stock\n"
        "TL-002,CCMT 060204-PA 120,Insert,,Rack A-2,5,Good,In Stock\n"
        "TL-003,CNMG 120408EN-M70,Insert,,Rack A-3,8,Good,In Stock\n"
        "TL-004,APMT 1135,Insert,,Rack B-1,13,Good,In Stock\n"
        "TL-005,APMT 1604,Insert,,Rack B-2,21,Good,In Stock\n"
        "TL-006,BALL NOSE 02 MM,Ball Nose,2mm,Rack C-1,10,Good,In Stock\n"
        "TL-007,ENDMILL 06 MM,Endmill,6mm,Rack D-1,10,Good,In Stock\n"
        "TL-008,3MM DRILL CARBIDE,Drill,3mm,Rack E-1,7,Good,In Stock\n"
        "TL-009,ER32-6 MM COLLET,Collet,6mm,Rack F-1,4,Good,In Stock\n"
        "TL-010,M10*1.5 MM TAP,Tap & Die,M10,Rack G-1,7,Good,In Stock\n";

    final bytes = utf8.encode(sampleData);
    final blob = html.Blob([bytes], 'text/csv');
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute('download', 'tools_master_sample_template.csv')
      ..click();
    html.Url.revokeObjectUrl(url);
  }

  Map<String, String> _parseSizeAndCleanName(String rawName) {
    if (rawName.isEmpty) return {'name': '', 'size': ''};
    String name = rawName.trim();
    String size = '';

    // 1. Range match: "9-8 MM", "8-10 MM"
    final rangeMatch = RegExp(r'(\b\d+(?:\.\d+)?\s*[-–—]\s*\d+(?:\.\d+)?\s*(?:MM|mm|M|INCH|inch|")?)', caseSensitive: false).firstMatch(name);
    if (rangeMatch != null && size.isEmpty) {
      size = rangeMatch.group(0)?.trim() ?? '';
      name = name.replaceFirst(size, ' ');
    }

    // 2. Dim match: "4.5*12", "04x50 MM", "3 x 100 MM"
    final dimMatch = RegExp(r'(\b\d+(?:\.\d+)?\s*[xX*]\s*\d+(?:\.\d+)?(?:\s*[xX*]\s*\d+(?:\.\d+)?)?\s*(?:MM|mm|M|INCH|inch|")?)', caseSensitive: false).firstMatch(name);
    if (dimMatch != null && size.isEmpty) {
      size = dimMatch.group(0)?.trim() ?? '';
      name = name.replaceFirst(size, ' ');
    }

    // 3. Metric thread: "M10*1.5", "M10"
    final mMatch = RegExp(r'(\bM\d+(?:\*\d+(?:\.\d+)?)?\s*(?:MM|mm)?)', caseSensitive: false).firstMatch(name);
    if (mMatch != null && size.isEmpty) {
      size = mMatch.group(0)?.trim() ?? '';
      name = name.replaceFirst(size, ' ');
    }

    // 4. Collet size: "ER32-6", "ER25 8MM"
    final erMatch = RegExp(r'(\bER\d+(?:[-\s]\d+(?:\.\d+)?)?\s*(?:MM|mm)?)', caseSensitive: false).firstMatch(name);
    if (erMatch != null && size.isEmpty) {
      size = erMatch.group(0)?.trim() ?? '';
      name = name.replaceFirst(size, ' ');
    }

    // 5. Standard numeric: "20 MM", "100 MM", "5 MM", "3.4 MM", "01.5 MM", "01 MM", "2.5mm", "3MM"
    final numMatch = RegExp(r'(\b\d+(?:\.\d+)?\s*(?:MM|mm|INCH|inch|")\b|\b\d+(?:\.\d+)?(?:MM|mm)\b)', caseSensitive: false).firstMatch(name);
    if (numMatch != null && size.isEmpty) {
      size = numMatch.group(0)?.trim() ?? '';
      name = name.replaceFirst(size, ' ');
    }

    name = name.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[-/,\s]+|[-/,\s]+$'), '').trim();
    if (name.isEmpty) name = rawName.trim();

    return {'name': name, 'size': size};
  }

  List<Map<String, dynamic>> _parseCsv(String csvText) {
    final List<Map<String, dynamic>> result = [];
    final lines = csvText.split(RegExp(r'\r\n|\n|\r')).where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return result;

    int headerRowIdx = -1;
    int nameIdx = -1;
    int qtyIdx = -1;
    int codeIdx = -1;
    int typeIdx = -1;
    int sizeIdx = -1;
    int locIdx = -1;
    int condIdx = -1;
    int statIdx = -1;

    for (int r = 0; r < lines.length && r < 15; r++) {
      final rawLine = lines[r];
      final headers = rawLine.split(',').map((h) => h.replaceAll('"', '').trim().toUpperCase()).toList();
      final hasKeywords = headers.any((h) =>
          h.contains('NAME') || h.contains('STOCK') || h.contains('TOOL') ||
          h.contains('ITEM') || h.contains('PARTICULAR') || h.contains('DESCRIPTION') ||
          h.contains('QTY') || h.contains('CLOSING') || h.contains('OPENING') || h.contains('BALANCE'));

      if (hasKeywords) {
        headerRowIdx = r;
        for (int i = 0; i < headers.length; i++) {
          final h = headers[i];
          if (h.contains('STOCK NAME') || h.contains('TOOL NAME') || h.contains('ITEM NAME') ||
              h.contains('PARTICULAR') || h.contains('TOOL SPEC') || h.contains('DESCRIPTION') ||
              h == 'NAME' || h == 'ITEM' || h == 'TOOL' || h == 'STOCK ITEM') {
            if (nameIdx == -1) nameIdx = i;
          } else if (h.contains('OPENING') || h.contains('CLOSING') || h.contains('QTY') ||
                     h.contains('QUANTITY') || h.contains('STOCK QTY') || h == 'STOCK' ||
                     h.contains('BALANCE') || h.contains('BAL') || h.contains('NOS') || h.contains('PCS') || h.contains('AVAIL')) {
            if (qtyIdx == -1) qtyIdx = i;
          } else if (h.contains('TOOL CODE') || h.contains('ITEM CODE') || h == 'CODE' ||
                     h.contains('SR.NO') || h.contains('SR NO') || h.contains('SR. NO.') || h == 'ID') {
            if (codeIdx == -1) codeIdx = i;
          } else if (h.contains('CATEGORY') || h.contains('TYPE') || h.contains('GROUP')) {
            if (typeIdx == -1) typeIdx = i;
          } else if (h.contains('SIZE') || h.contains('DIMENSION') || h.contains('SPEC')) {
            if (sizeIdx == -1) sizeIdx = i;
          } else if (h.contains('LOCATION') || h.contains('RACK') || h.contains('BIN') || h.contains('STORAGE')) {
            if (locIdx == -1) locIdx = i;
          } else if (h.contains('CONDITION')) {
            if (condIdx == -1) condIdx = i;
          } else if (h.contains('STATUS')) {
            if (statIdx == -1) statIdx = i;
          }
        }
        break;
      }
    }

    if (headerRowIdx == -1) {
      headerRowIdx = 0;
      nameIdx = 0;
      qtyIdx = 1;
    }

    if (nameIdx == -1) nameIdx = 0;

    for (int i = headerRowIdx + 1; i < lines.length; i++) {
      final rawLine = lines[i].trim();
      if (rawLine.isEmpty) continue;

      final parts = <String>[];
      final regex = RegExp(r'(?:^|,)(?:"([^"]*)"|([^,]*))');
      for (final match in regex.allMatches(rawLine)) {
        parts.add(match.group(1) ?? match.group(2) ?? '');
      }

      if (parts.isEmpty) continue;

      String rawName = '';
      if (nameIdx >= 0 && nameIdx < parts.length) {
        rawName = parts[nameIdx].trim();
      } else if (parts.isNotEmpty) {
        rawName = parts[0].trim();
      }

      if (rawName.isEmpty || rawName.toUpperCase() == 'TOTAL' || rawName.toUpperCase().startsWith('GRAND TOTAL')) continue;

      String type = '';
      if (typeIdx >= 0 && typeIdx < parts.length && parts[typeIdx].trim().isNotEmpty) {
        type = parts[typeIdx].trim();
      } else {
        type = _detectToolCategory(rawName);
      }

      final parsed = _parseSizeAndCleanName(rawName);
      String name = parsed['name'] ?? rawName;
      String size = sizeIdx >= 0 && sizeIdx < parts.length && parts[sizeIdx].trim().isNotEmpty
          ? parts[sizeIdx].trim()
          : (parsed['size'] ?? '');

      double qty = 1;
      if (qtyIdx >= 0 && qtyIdx < parts.length) {
        final parsedQty = double.tryParse(parts[qtyIdx].trim().replaceAll(',', '').replaceAll(RegExp(r'[^0-9.]'), ''));
        if (parsedQty != null) qty = parsedQty;
      }

      String code = '';
      if (codeIdx >= 0 && codeIdx < parts.length) {
        code = parts[codeIdx].trim();
        if (RegExp(r'^\d+$').hasMatch(code)) code = '';
      }

      String loc = locIdx >= 0 && locIdx < parts.length && parts[locIdx].trim().isNotEmpty ? parts[locIdx].trim() : 'Tool Crib';
      String cond = condIdx >= 0 && condIdx < parts.length && parts[condIdx].trim().isNotEmpty ? parts[condIdx].trim() : 'Good';
      String status = statIdx >= 0 && statIdx < parts.length && parts[statIdx].trim().isNotEmpty ? parts[statIdx].trim() : 'In Stock';

      result.add({
        'code': code,
        'name': name,
        'type': type,
        'size': size,
        'location': loc,
        'quantity': qty.toInt(),
        'condition': cond,
        'status': status,
      });
    }

    return result;
  }

  void _showBulkImportModal() {
    List<Map<String, dynamic>> parsedTools = [];
    String fileName = '';
    bool parsing = false;
    bool importing = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              backgroundColor: priBg,
              child: Container(
                width: 920,
                height: 670,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.teal.shade50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.table_view_rounded, color: Colors.teal.shade800, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextWidget(text: 'Bulk Import Tools (Excel / CSV)', fontsize: titleMedium, fontWeight: bold, color: priText),
                              const SizedBox(height: 2),
                              TextWidget(text: 'Upload Excel (.xlsx, .xls) or CSV file, or paste stock tool rows to load tools in bulk.', fontsize: bodySmall, color: secText),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: (importing || parsing) ? null : () => Navigator.pop(dialogCtx),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // Actions Bar: Download Template & Choose File
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _downloadExcelTemplate,
                          icon: const Icon(Icons.description_outlined, size: 16, color: Colors.green),
                          label: const Text('Download Excel Template (.xlsx)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.green.shade800,
                            side: BorderSide(color: Colors.green.shade300),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: parsing
                              ? null
                              : () {
                                  final uploadInput = html.FileUploadInputElement();
                                  uploadInput.accept = '.xlsx,.xls,.csv,.txt';
                                  uploadInput.click();

                                  uploadInput.onChange.listen((e) {
                                    final files = uploadInput.files;
                                    if (files != null && files.isNotEmpty) {
                                      final file = files.first;
                                      final nameLower = file.name.toLowerCase();

                                      if (nameLower.endsWith('.xlsx') || nameLower.endsWith('.xls')) {
                                        setDlgState(() {
                                          parsing = true;
                                          fileName = file.name;
                                        });

                                        final reader = html.FileReader();
                                        reader.readAsDataUrl(file);
                                        reader.onLoadEnd.listen((loadEvent) async {
                                          try {
                                            final base64 = reader.result as String;
                                            final tools = await ToolMasterService.parseToolFile(
                                              fileName: file.name,
                                              base64: base64,
                                            );
                                            setDlgState(() {
                                              parsing = false;
                                              parsedTools = tools;
                                            });
                                          } catch (err) {
                                            setDlgState(() => parsing = false);
                                            if (mounted) {
                                              showCustomErrorDialog(
                                                context,
                                                title: 'File Read / Parse Error',
                                                error: err,
                                              );
                                            }
                                          }
                                        });
                                      } else {
                                        // CSV / TXT
                                        final reader = html.FileReader();
                                        reader.readAsText(file);
                                        reader.onLoadEnd.listen((loadEvent) {
                                          final content = reader.result as String;
                                          final tools = _parseCsv(content);
                                          setDlgState(() {
                                            fileName = file.name;
                                            parsedTools = tools;
                                          });
                                        });
                                      }
                                    }
                                  });
                                },
                          icon: parsing
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.file_upload_outlined, size: 16, color: Colors.white),
                          label: TextWidget(
                            text: parsing
                                ? 'Reading File...'
                                : (fileName.isNotEmpty ? 'Change File ($fileName)' : 'Choose Excel / CSV File'),
                            fontsize: bodySmall,
                            fontWeight: bold,
                            color: Colors.white,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Preview Summary Header
                    if (parsedTools.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.teal.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.teal.withOpacity(0.2)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_outline_rounded, color: Colors.teal.shade800, size: 16),
                            const SizedBox(width: 8),
                            TextWidget(
                              text: 'Detected ${parsedTools.length} Tool items',
                              fontsize: 12,
                              fontWeight: bold,
                              color: Colors.teal.shade900,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Table Preview
                    Expanded(
                      child: parsedTools.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.file_copy_outlined, size: 48, color: hintColor),
                                  const SizedBox(height: 12),
                                  TextWidget(text: 'No tools loaded yet.', fontsize: bodyMedium, color: secText, fontWeight: bold),
                                  const SizedBox(height: 4),
                                  TextWidget(text: 'Click "Choose CSV File" to select your Excel CSV tool register.', fontsize: 11, color: hintColor),
                                ],
                              ),
                            )
                          : Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: borderColor),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SingleChildScrollView(
                                  child: Table(
                                    border: TableBorder(
                                      horizontalInside: BorderSide(color: borderColor.withOpacity(0.4), width: 0.5),
                                    ),
                                    columnWidths: const {
                                      0: FlexColumnWidth(0.8),
                                      1: FlexColumnWidth(1.2),
                                      2: FlexColumnWidth(3.5),
                                      3: FlexColumnWidth(1.5),
                                      4: FlexColumnWidth(1.2),
                                    },
                                    children: [
                                      TableRow(
                                        decoration: BoxDecoration(color: lightBg),
                                        children: [
                                          _tableHeader('#'),
                                          _tableHeader('Tool Code'),
                                          _tableHeader('Tool Name / Spec'),
                                          _tableHeader('Category'),
                                          _tableHeader('Opening Qty'),
                                        ],
                                      ),
                                      ...parsedTools.asMap().entries.map((entry) {
                                        final idx = entry.key;
                                        final t = entry.value;
                                        final cat = t['type']?.toString() ?? 'General';
                                        return TableRow(
                                          decoration: BoxDecoration(color: idx % 2 == 1 ? lightBg.withOpacity(0.3) : Colors.white),
                                          children: [
                                            _tableDataCell((idx + 1).toString(), align: TextAlign.center),
                                            _tableDataCell(t['code']?.toString().isNotEmpty == true ? t['code'] : 'Auto (TL-XXX)', color: hintColor),
                                            _tableDataCell(t['name'] ?? '', fontWeight: bold),
                                            TableCell(
                                              verticalAlignment: TableCellVerticalAlignment.middle,
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.blue.withOpacity(0.08),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: TextWidget(text: cat, fontsize: 10, fontWeight: bold, color: Colors.blue.shade800),
                                                ),
                                              ),
                                            ),
                                            _tableDataCell('${t['quantity']} pcs', align: TextAlign.center, fontWeight: bold, color: success),
                                          ],
                                        );
                                      }).toList(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),

                    // Footer Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: importing ? null : () => Navigator.pop(dialogCtx),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade800,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: (parsedTools.isEmpty || importing)
                              ? null
                              : () async {
                                  setDlgState(() => importing = true);
                                  try {
                                    final res = await ToolMasterService.bulkImportTools(parsedTools);
                                    if (mounted) {
                                      Navigator.pop(dialogCtx);
                                      _loadTools();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(res['message'] ?? 'Tools imported successfully!'),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    setDlgState(() => importing = false);
                                    if (mounted) {
                                      showCustomErrorDialog(
                                        context,
                                        title: 'Duplicate File / Import Failed',
                                        error: e,
                                      );
                                    }
                                  }
                                },
                          icon: importing
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                          label: TextWidget(
                            text: importing ? 'Importing Tools...' : 'Confirm & Import (${parsedTools.length} Tools)',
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
            );
          },
        );
      },
    );
  }

  Widget _tableHeader(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: TextWidget(text: text, fontsize: 11, fontWeight: bold, color: priText),
    );
  }

  Widget _tableDataCell(String text, {TextAlign align = TextAlign.left, FontWeight fontWeight = normal, Color? color}) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Text(
          text,
          textAlign: align,
          style: TextStyle(fontSize: 11, fontWeight: fontWeight, color: color ?? priText),
        ),
      ),
    );
  }

  // ─── ADD TOOL MODAL ──────────────────────────────────────────────────────
  void _showAddToolModal() {
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final typeCtrl = TextEditingController();
    final sizeCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    String addCondition = 'Good';
    String addStatus = 'In Stock';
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
                            decoration: BoxDecoration(color: ter.withOpacity(0.12), shape: BoxShape.circle),
                            child: Icon(Icons.handyman_rounded, color: ter, size: 22),
                          ),
                          const SizedBox(width: 10),
                          TextWidget(text: 'Add Tool Details', fontsize: titleMedium, fontWeight: bold, color: priText),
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
                            const Headingtextwidget(text1: 'Tool Code', text3: '*'),
                            const SizedBox(height: 6),
                            InputTextField(
                              controller: codeCtrl,
                              hintText: 'e.g. TL-101',
                              isValidatorEnable: true,
                              validator: (val) => val == null || val.trim().isEmpty ? 'Enter tool code' : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Tool Name', text3: '*'),
                            const SizedBox(height: 6),
                            InputTextField(
                              controller: nameCtrl,
                              hintText: 'e.g. Carbide Insert Milling Cutter',
                              isValidatorEnable: true,
                              validator: (val) => val == null || val.trim().isEmpty ? 'Enter tool name' : null,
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
                            const Headingtextwidget(text1: 'Category / Type'),
                            const SizedBox(height: 6),
                            InputTextField(controller: typeCtrl, hintText: 'e.g. Cutting Tool'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Size / Specs'),
                            const SizedBox(height: 6),
                            InputTextField(controller: sizeCtrl, hintText: 'e.g. 12mm'),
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
                            const Headingtextwidget(text1: 'Storage Location / Rack'),
                            const SizedBox(height: 6),
                            InputTextField(controller: locationCtrl, hintText: 'e.g. Rack B-4'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Headingtextwidget(text1: 'Quantity In Stock'),
                            const SizedBox(height: 6),
                            InputTextField(controller: qtyCtrl, hintText: 'e.g. 5', keyboardType: TextInputType.number),
                          ],
                        ),
                      ),
                    ],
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
                                final newTool = ToolMasterModel(
                                  code: codeCtrl.text.trim(),
                                  name: nameCtrl.text.trim(),
                                  type: typeCtrl.text.trim().isEmpty ? 'General' : typeCtrl.text.trim(),
                                  size: sizeCtrl.text.trim(),
                                  location: locationCtrl.text.trim().isEmpty ? 'N/A' : locationCtrl.text.trim(),
                                  quantity: int.tryParse(qtyCtrl.text.trim()) ?? 1,
                                  condition: addCondition,
                                  status: addStatus,
                                );
                                await ToolMasterService.addTool(newTool);
                                if (mounted) {
                                  Navigator.pop(ctx);
                                  await _loadTools();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: const Text('Tool added successfully!'), backgroundColor: accentGreen),
                                  );
                                }
                              } catch (e) {
                                setModalState(() => saving = false);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error adding tool: $e'), backgroundColor: accentRed),
                                );
                              }
                            },
                      child: saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : TextWidget(text: 'Save Tool Details', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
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

  // ─── EDIT TOOL MODAL ────────────────────────────────────────────────────
  void _showEditModal(ToolMasterModel tool) {
    final codeC = TextEditingController(text: tool.code);
    final nameC = TextEditingController(text: tool.name);
    final typeC = TextEditingController(text: tool.type);
    final sizeC = TextEditingController(text: tool.size);
    final locationC = TextEditingController(text: tool.location);
    final qtyC = TextEditingController(text: tool.quantity.toString());
    String currentCondition = tool.condition;
    String currentStatus = tool.status;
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
                    TextWidget(text: 'Edit Tool Details', fontsize: titleMedium, fontWeight: bold, color: priText),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 12),
                const Headingtextwidget(text1: 'Tool Code'),
                const SizedBox(height: 6),
                InputTextField(controller: codeC, hintText: 'e.g. TL-101'),
                const SizedBox(height: 12),
                const Headingtextwidget(text1: 'Tool Name'),
                const SizedBox(height: 6),
                InputTextField(controller: nameC, hintText: 'e.g. Carbide Insert Milling Cutter'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Headingtextwidget(text1: 'Category / Type'),
                          const SizedBox(height: 6),
                          InputTextField(controller: typeC, hintText: 'e.g. Cutting Tool'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Headingtextwidget(text1: 'Size / Dimension'),
                          const SizedBox(height: 6),
                          InputTextField(controller: sizeC, hintText: 'e.g. 12mm'),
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
                          const Headingtextwidget(text1: 'Location / Rack'),
                          const SizedBox(height: 6),
                          InputTextField(controller: locationC, hintText: 'e.g. Rack B-4'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Headingtextwidget(text1: 'Quantity'),
                          const SizedBox(height: 6),
                          InputTextField(controller: qtyC, hintText: 'e.g. 5'),
                        ],
                      ),
                    ),
                  ],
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
                              final updated = tool.copyWith(
                                code: codeC.text.trim(),
                                name: nameC.text.trim(),
                                type: typeC.text.trim(),
                                size: sizeC.text.trim(),
                                location: locationC.text.trim(),
                                quantity: int.tryParse(qtyC.text.trim()) ?? tool.quantity,
                                condition: currentCondition,
                                status: currentStatus,
                              );
                              await ToolMasterService.updateTool(updated);
                              if (mounted) {
                                Navigator.pop(ctx);
                                _loadTools();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Tool updated successfully!')),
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

  Future<void> _markToolRepaired(ToolMasterModel tool) async {
    try {
      final updatedTool = tool.copyWith(
        maintenanceQty: tool.maintenanceQty > 0 ? tool.maintenanceQty - 1 : 0,
      );
      final success = await ToolMasterService.updateTool(updatedTool);
      if (success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: TextWidget(text: 'Tool ${tool.code} marked as Repaired and returned to Stock', color: Colors.white), backgroundColor: accentGreen),
          );
          _loadTools();
        }
      }
    } catch (e) {
      if (mounted) showCustomErrorDialog(context, title: 'Failed to update tool', error: e);
    }
  }

  void _confirmDelete(ToolMasterModel tool) {
    final isCurrentlyInUse = tool.status == 'In Use';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: TextWidget(
          text: isCurrentlyInUse ? 'Release Tool' : 'Delete Tool',
          fontsize: titleSmall,
          fontWeight: bold,
          color: priText,
        ),
        content: TextWidget(
          text: isCurrentlyInUse
              ? 'Are you sure you want to release tool "${tool.name}" (${tool.code}) back to stock?'
              : 'Are you sure you want to delete tool "${tool.name}" (${tool.code})?',
          fontsize: bodyMedium,
          color: secText,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isCurrentlyInUse ? accentBlue : accentRed,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                if (isCurrentlyInUse) {
                  final updated = tool.copyWith(status: 'In Stock');
                  await ToolMasterService.updateTool(updated);
                } else {
                  await ToolMasterService.deleteTool(tool.id);
                }
                if (mounted) {
                  _loadTools();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(isCurrentlyInUse ? 'Tool returned to In Stock' : 'Tool deleted'),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  showCustomErrorDialog(
                    context,
                    title: 'Cannot Delete Tool',
                    error: e,
                  );
                }
              }
            },
            child: Text(
              isCurrentlyInUse ? 'Release' : 'Delete',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Tool Master',
      userName: 'Admin',
      userRole: 'admin',
      selectedIndex: 11,
      hideBackButton: true,
      child: Column(
        children: [
          // Search & Filter Header with Add Tool Details Button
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
                          hintText: 'Search tool by code, name, category, location...',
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
                        backgroundColor: const Color(0xFF0F172A),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _loadTools(),
                      icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 18),
                      label: TextWidget(text: 'Refresh', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: secText,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.pushNamed(context, '/inventory/tool-history'),
                      icon: const Icon(Icons.history_rounded, color: Colors.white),
                      label: TextWidget(text: 'View History', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _showBulkImportModal,
                      icon: const Icon(Icons.upload_file_rounded, color: Colors.white),
                      label: TextWidget(text: 'Import CSV / Excel', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _showAddToolModal,
                      icon: const Icon(Icons.add_rounded, color: Colors.white),
                      label: TextWidget(text: 'Add Tool Details', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'In Stock', 'In Use', 'Maintenance', 'Scrap'].map((status) {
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
                              _selectedStatusFilter = selected ? status : 'All';
                              _currentPage = 1;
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

          // Main Tool List View
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _filteredTools.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.construction_rounded, size: 64, color: hintColor),
                            const SizedBox(height: 12),
                            TextWidget(text: 'No Tools Found', fontsize: titleSmall, fontWeight: bold, color: priText),
                            const SizedBox(height: 6),
                            TextWidget(text: 'Try adjusting search query or add a tool master record.', fontsize: bodySmall, color: secText),
                          ],
                        ),
                      )
                    : _buildToolTable(),
          ),
        ],
      ),
    );
  }

  List<DataColumn> _getColumnsForStatus(String status) {
    List<String> colNames = [];
    switch (status) {
      case 'All':
        colNames = ['Tool Code', 'Tool Name', 'Category', 'Size', 'Location', 'Total Qty', 'In Use', 'Available', 'Maintenance', 'Scrap', 'Status'];
        break;
      case 'In Stock':
        colNames = ['Tool Code', 'Tool Name', 'Category', 'Size', 'Location', 'Available Qty', 'Status', 'Actions'];
        break;
      case 'In Use':
        colNames = ['Tool Code', 'Tool Name', 'Category', 'Size', 'Location', 'Issued Qty', 'Status', 'Actions'];
        break;
      case 'Maintenance':
        colNames = ['Tool Code', 'Tool Name', 'Category', 'Size', 'Location', 'Maint. Qty', 'Status', 'Actions'];
        break;
      case 'Scrap':
        colNames = ['Tool Code', 'Tool Name', 'Category', 'Size', 'Location', 'Scrap Qty', 'Status'];
        break;
      default:
        colNames = ['Tool Code', 'Tool Name', 'Category', 'Size', 'Location', 'Qty', 'Status', 'Actions'];
    }
    return colNames.map((name) {
      final isCentered = name.contains('Qty') || name == 'In Use' || name == 'Available' || name == 'Maintenance' || name == 'Scrap' || name == 'Status' || name == 'Actions';
      return DataColumn(
        label: isCentered
            ? Center(child: TextWidget(text: name, fontsize: bodySmall, fontWeight: bold, color: priText))
            : TextWidget(text: name, fontsize: bodySmall, fontWeight: bold, color: priText),
      );
    }).toList();
  }

  Widget _buildToolTable() {
    final totalItems = _filteredTools.length;
    final totalPages = (totalItems / _rowsPerPage).ceil() == 0 ? 1 : (totalItems / _rowsPerPage).ceil();
    if (_currentPage > totalPages) {
      _currentPage = totalPages;
    }
    final startIndex = (_currentPage - 1) * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage > totalItems) ? totalItems : startIndex + _rowsPerPage;
    final pagedTools = totalItems > 0 ? _filteredTools.sublist(startIndex, endIndex) : <ToolMasterModel>[];

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: DataTable(
                headingRowColor: MaterialStateProperty.all(secBg),
                columnSpacing: 24,
                columns: _getColumnsForStatus(_selectedStatusFilter),
                rows: pagedTools.expand((t) {
            final isCurrentlyInUse = t.status == 'In Use';
            final inUseQty = _getInUseCount(t.code);
            final isLegacyMaintenance = t.status == 'Maintenance';
            final isLegacyScrapped = t.status == 'Scrap';
            final maintQty = t.maintenanceQty > 0 ? t.maintenanceQty : (isLegacyMaintenance ? t.quantity : 0);
            final scrapQty = t.scrappedQty > 0 ? t.scrappedQty : (isLegacyScrapped ? t.quantity : 0);
            final availQty = t.quantity - t.maintenanceQty - inUseQty;

            List<DataRow> generatedRows = [];

            void addRow({
              required int displayQty,
              required String conditionText,
              required Color conditionColor,
              required String statusText,
              required Color statusColor,
              required String rowType,
            }) {
              // Only add the row if it matches the current filter, or if filter is All
              if (_selectedStatusFilter != 'All' && _selectedStatusFilter != rowType) return;
              if (displayQty <= 0 && !isLegacyScrapped && !isLegacyMaintenance) return;

              String formatDate(DateTime? date) {
                if (date == null) return '—';
                return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
              }

              List<DataCell> cells = [];

              // Common columns for all
              cells.add(DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: pri.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                  child: TextWidget(text: t.code, fontsize: 11, fontWeight: bold, color: pri),
                ),
              ));
              cells.add(DataCell(TextWidget(text: t.name, fontsize: 12, fontWeight: semiBold, color: priText)));
              cells.add(DataCell(TextWidget(text: t.type, fontsize: 12, color: secText)));
              cells.add(DataCell(TextWidget(text: t.size.isNotEmpty ? t.size : '—', fontsize: 12, color: secText)));

              if (rowType == 'All') {
                cells.add(DataCell(TextWidget(text: t.location, fontsize: 12, color: secText)));
                cells.add(DataCell(Center(child: TextWidget(text: '${t.quantity}', fontsize: 12, fontWeight: bold, color: priText))));
                cells.add(DataCell(Center(child: TextWidget(text: '$inUseQty', fontsize: 12, fontWeight: bold, color: accentBlue))));
                cells.add(DataCell(Center(child: TextWidget(text: '$availQty', fontsize: 12, fontWeight: bold, color: accentGreen))));
                cells.add(DataCell(Center(child: TextWidget(text: '$maintQty', fontsize: 12, fontWeight: bold, color: accentAmber))));
                cells.add(DataCell(Center(child: TextWidget(text: '$scrapQty', fontsize: 12, fontWeight: bold, color: accentRed))));
                cells.add(DataCell(
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: statusColor.withOpacity(0.3)),
                      ),
                      child: TextWidget(text: statusText, fontsize: 10, fontWeight: bold, color: statusColor),
                    ),
                  ),
                ));
              } else if (rowType == 'In Stock') {
                cells.add(DataCell(TextWidget(text: t.location, fontsize: 12, color: secText)));
                cells.add(DataCell(Center(child: TextWidget(text: '$availQty', fontsize: 12, fontWeight: bold, color: priText))));
                cells.add(DataCell(
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: statusColor.withOpacity(0.3)),
                      ),
                      child: TextWidget(text: statusText, fontsize: 10, fontWeight: bold, color: statusColor),
                    ),
                  ),
                ));
              } else if (rowType == 'In Use') {
                cells.add(DataCell(TextWidget(text: t.location, fontsize: 12, color: secText)));
                cells.add(DataCell(Center(child: TextWidget(text: '$inUseQty', fontsize: 12, fontWeight: bold, color: priText))));
                cells.add(DataCell(
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: statusColor.withOpacity(0.3)),
                      ),
                      child: TextWidget(text: statusText, fontsize: 10, fontWeight: bold, color: statusColor),
                    ),
                  ),
                ));
              } else if (rowType == 'Maintenance') {
                cells.add(DataCell(TextWidget(text: t.location, fontsize: 12, color: secText)));
                cells.add(DataCell(Center(child: TextWidget(text: '$maintQty', fontsize: 12, fontWeight: bold, color: priText))));
                cells.add(DataCell(
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: statusColor.withOpacity(0.3)),
                      ),
                      child: TextWidget(text: statusText, fontsize: 10, fontWeight: bold, color: statusColor),
                    ),
                  ),
                ));
              } else if (rowType == 'Scrap') {
                cells.add(DataCell(TextWidget(text: t.location, fontsize: 12, color: secText)));
                cells.add(DataCell(Center(child: TextWidget(text: '$scrapQty', fontsize: 12, fontWeight: bold, color: priText))));
                cells.add(DataCell(
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: statusColor.withOpacity(0.3)),
                      ),
                      child: TextWidget(text: statusText, fontsize: 10, fontWeight: bold, color: statusColor),
                    ),
                  ),
                ));
              }

              if (rowType != 'All' && rowType != 'Scrap') {
                cells.add(DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (rowType == 'Maintenance') ...[
                        IconButton(
                          icon: Icon(Icons.build_circle_rounded, color: success, size: 22),
                          onPressed: () => _markToolRepaired(t),
                          tooltip: 'Mark as Repaired & Available',
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(6),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (rowType == 'In Stock') ...[
                        IconButton(
                          icon: Icon(Icons.edit_outlined, color: accentBlue, size: 22),
                          onPressed: () => _showEditModal(t),
                          tooltip: 'Edit Tool',
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(6),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                            isCurrentlyInUse ? Icons.swap_horiz_rounded : Icons.delete_outline_rounded,
                            color: isCurrentlyInUse ? accentBlue : accentRed,
                            size: 22,
                          ),
                          onPressed: () => _confirmDelete(t),
                          tooltip: isCurrentlyInUse ? 'Release Tool' : 'Delete Tool',
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(6),
                        ),
                      ],
                      if (rowType == 'In Use') ...[
                        IconButton(
                          icon: Icon(Icons.swap_horiz_rounded, color: accentBlue, size: 22),
                          onPressed: () => _confirmDelete(t),
                          tooltip: 'Release Tool',
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(6),
                        ),
                      ],
                    ],
                  ),
                ));
              }

              generatedRows.add(DataRow(cells: cells));
            }

            if (_selectedStatusFilter == 'All') {
              List<String> statuses = [];
              if (availQty > 0) statuses.add('$availQty Avail');
              if (inUseQty > 0) statuses.add('$inUseQty In Use');
              if (maintQty > 0) statuses.add('$maintQty Maint');
              if (scrapQty > 0 || isLegacyScrapped) statuses.add('${scrapQty > 0 ? scrapQty : 0} Scrap');
              
              String summaryStatus = statuses.join(' | ');
              if (summaryStatus.isEmpty) summaryStatus = '0 Avail';
              
              addRow(
                displayQty: t.quantity,
                conditionText: 'Mixed',
                conditionColor: pri,
                statusText: summaryStatus,
                statusColor: pri,
                rowType: 'All',
              );
            } else {
              if (availQty > 0 || (t.status == 'In Stock' && maintQty == 0 && scrapQty == 0 && inUseQty == 0)) {
                addRow(
                  displayQty: availQty,
                  conditionText: 'Good',
                  conditionColor: accentGreen,
                  statusText: '$availQty Avail.',
                  statusColor: accentGreen,
                  rowType: 'In Stock',
                );
              }
              if (inUseQty > 0) {
                addRow(
                  displayQty: inUseQty,
                  conditionText: 'Good',
                  conditionColor: accentGreen,
                  statusText: '$inUseQty In Use',
                  statusColor: accentBlue,
                  rowType: 'In Use',
                );
              }
              if (maintQty > 0 || isLegacyMaintenance) {
                addRow(
                  displayQty: maintQty,
                  conditionText: '$maintQty in Maint.',
                  conditionColor: accentAmber,
                  statusText: 'Maintenance',
                  statusColor: accentAmber,
                  rowType: 'Maintenance',
                );
              }
              if (scrapQty > 0 || isLegacyScrapped) {
                addRow(
                  displayQty: scrapQty,
                  conditionText: '$scrapQty Scrapped',
                  conditionColor: accentRed,
                  statusText: 'Scrap',
                  statusColor: error,
                  rowType: 'Scrap',
                );
              }
            }

            return generatedRows;
          }).toList(),
        ),
      ),
    ),
  ),
  // Modern Pagination Footer
  Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          // Showing X to Y of Z
          TextWidget(
            text: totalItems == 0
                ? 'Showing 0 tools'
                : 'Showing ${startIndex + 1} to $endIndex of $totalItems tools',
            fontsize: 12,
            fontWeight: semiBold,
            color: secText,
          ),
          const Spacer(),

          // Rows per page selector
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextWidget(text: 'Rows per page:', fontsize: 12, color: secText),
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
            child: TextWidget(
              text: 'Page $_currentPage of $totalPages',
              fontsize: 12,
              fontWeight: bold,
              color: pri,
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
      ),
    ),
  ],
);
  }
}
