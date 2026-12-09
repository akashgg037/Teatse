import 'package:techno_cart/utils/file_picker_helper.dart';
import 'dart:async';
import 'package:techno_cart/utils/web_stubs.dart';
import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/services/inventory_service.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/grade_master_service.dart';
import 'package:techno_cart/services/unit_master_service.dart';
import 'package:techno_cart/models/grade_master_model.dart';

double _cleanParseDouble(dynamic input) {
  if (input == null) return 0.0;
  String s = input.toString().replaceAll(RegExp(r'[^\d\.-]'), '').trim();
  if (s.isEmpty) return 0.0;
  return double.tryParse(s) ?? 0.0;
}

// ─── Model for one material row ───────────────────────────────────────────────
class _MaterialRow {
  final TextEditingController name = TextEditingController();
  final TextEditingController hsn = TextEditingController();
  final TextEditingController grade = TextEditingController();
  final TextEditingController size = TextEditingController();
  final TextEditingController shape = TextEditingController();
  final TextEditingController radius = TextEditingController();
  final TextEditingController width = TextEditingController();
  final TextEditingController thickness = TextEditingController();
  final TextEditingController unit = TextEditingController();
  final TextEditingController qty = TextEditingController();
  final TextEditingController pieces = TextEditingController();
  final TextEditingController feet = TextEditingController();
  final TextEditingController meter = TextEditingController();
  final TextEditingController rate = TextEditingController();
  final TextEditingController amount = TextEditingController();

  double? baseQty; // Stores quantity in base standard unit (Kgs or Meters)
  String? baseUnit; // Stores the unit associated with baseQty

  // ... existing controllers
  String? selectedGrade;
  String? selectedUnit = 'Kgs';

  void dispose() {
    name.dispose();
    hsn.dispose();
    grade.dispose();
    size.dispose();
    shape.dispose();
    radius.dispose();
    width.dispose();
    thickness.dispose();
    unit.dispose();
    qty.dispose();
    pieces.dispose();
    feet.dispose();
    meter.dispose();
    rate.dispose();
    amount.dispose();
  }

  double get parsedQty {
    return _cleanParseDouble(qty.text);
  }

  double get lineTotal {
    return _cleanParseDouble(amount.text);
  }

  void updateCalculatedAmount() {
    final calculated = parsedQty * _cleanParseDouble(rate.text);
    if (calculated > 0) {
      amount.text = calculated.toStringAsFixed(2);
    } else {
      amount.clear();
    }
  }
}

// ─── Widget ───────────────────────────────────────────────────────────────────
class PurchaseRawMaterialView extends StatefulWidget {
  const PurchaseRawMaterialView({super.key});

  @override
  State<PurchaseRawMaterialView> createState() =>
      _PurchaseRawMaterialViewState();
}

class _PurchaseRawMaterialViewState extends State<PurchaseRawMaterialView>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  // Invoice Details
  final _supplierController = TextEditingController();
  final _invoiceNoController = TextEditingController();
  DateTime? _invoiceDate;
  String? _uploadedInvoiceFile;

  // Material rows — draft row for the inline form
  final List<_MaterialRow> _addedItems = []; // confirmed items shown in list
  final _draftRow = _MaterialRow();            // the inline input row

  // Charges & Tax
  final _igstPercentController    = TextEditingController();
  final _loadingChargesController  = TextEditingController();
  final _testingChargesController  = TextEditingController();
  final _taxableAmountController   = TextEditingController();
  final _igstAmountController      = TextEditingController();
  final _totalAmountController     = TextEditingController();

  bool _submitting = false;
  bool _scanning = false;
  bool _invoiceUploaded = false;
  bool _isCalculating = false;

  // Grade Master
  List<GradeMasterModel> _grades = [];
  // Unit Master Options
  List<String> _unitOptions = ['MT', 'Kgs', 'm', 'ft', 'in', 'cm', 'mm', 'Nos'];
  // Draft row selections (for dropdowns)
  String? _draftSelectedGrade;
  String? _draftSelectedUnit = 'Kgs';
  // Per-saved-item selections (parallel lists)
  final List<String?> _itemSelectedGrades = [];
  final List<String?> _itemSelectedUnits = [];

  late AnimationController _scanAnimController;
  late Animation<double> _scanAnimation;

// Function to format quantity without clipping trailing precision
  String formatConvertedQty(double value, String unit) {
    final u = unit.trim().toLowerCase();
    // MT needs more decimal precision (e.g., 0.0354 MT = 35.4 Kgs)
    if (u == 'mt') {
      return value.toStringAsFixed(5).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    if (value % 1 == 0) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(3).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }

  void _setupRowListeners(_MaterialRow row) {
    double getWeightPerMeter() {
      final sShape = row.shape.text.trim().toLowerCase();
      if (sShape == 'round') {
        final radiusVal = double.tryParse(row.radius.text) ?? 0.0;
        final dia = radiusVal > 0 ? (radiusVal * 2) : (double.tryParse(row.size.text.replaceAll(RegExp(r'[^\d\.]'), '')) ?? 0.0);
        if (dia > 0) {
          return (dia * dia) / 162.0;
        }
      } else if (sShape == 'flat') {
        final w = double.tryParse(row.width.text) ?? 0.0;
        final t = double.tryParse(row.thickness.text) ?? 0.0;
        if (w > 0 && t > 0) {
          return w * t * 0.00785;
        }
      } else {
        final sizeVal = double.tryParse(row.size.text.replaceAll(RegExp(r'[^\d\.]'), '')) ?? 0.0;
        if (sizeVal > 0) {
          return (sizeVal * sizeVal) / 162.0;
        }
      }
      return 0.0;
    }

    void updateFromMeter() {
      if (_isCalculating) return;
      _isCalculating = true;
      try {
        final meterVal = double.tryParse(row.meter.text) ?? 0.0;
        if (meterVal > 0) {
          if (row.feet.text.trim().isEmpty) {
            row.feet.text = (meterVal * 3.28084).toStringAsFixed(2);
          }

          final weightPerMeter = getWeightPerMeter();
          if (weightPerMeter > 0 && row.qty.text.trim().isEmpty) {
            final weight = weightPerMeter * meterVal;
            row.qty.text = weight.toStringAsFixed(3);
            row.updateCalculatedAmount();
          }
        }
      } catch (_) {}
      _isCalculating = false;
    }

    void updateFromFeet() {
      if (_isCalculating) return;
      _isCalculating = true;
      try {
        final feetVal = double.tryParse(row.feet.text) ?? 0.0;
        if (feetVal > 0) {
          if (row.meter.text.trim().isEmpty) {
            final meterVal = feetVal / 3.28084;
            row.meter.text = meterVal.toStringAsFixed(2);
          }

          final weightPerMeter = getWeightPerMeter();
          if (weightPerMeter > 0 && row.qty.text.trim().isEmpty) {
            final weight = weightPerMeter * (feetVal / 3.28084);
            row.qty.text = weight.toStringAsFixed(3);
            row.updateCalculatedAmount();
          }
        }
      } catch (_) {}
      _isCalculating = false;
    }

    void updateFromQty() {
      if (_isCalculating) return;
      _isCalculating = true;
      try {
        final qtyVal = double.tryParse(row.qty.text) ?? 0.0;
        if (qtyVal > 0) {
          if (row.meter.text.trim().isEmpty || row.meter.text == '0' || row.meter.text == '0.00') {
            final weightPerMeter = getWeightPerMeter();
            if (weightPerMeter > 0) {
              final meterVal = qtyVal / weightPerMeter;
              row.meter.text = meterVal.toStringAsFixed(2);
              row.feet.text = (meterVal * 3.28084).toStringAsFixed(2);
            }
          }
        }
      } catch (_) {}
      _isCalculating = false;
    }

    void updateFromSpecs() {
      if (_isCalculating) return;
      _isCalculating = true;
      try {
        final qtyVal = double.tryParse(row.qty.text) ?? 0.0;
        final weightPerMeter = getWeightPerMeter();
        if (qtyVal > 0 && weightPerMeter > 0) {
          final meterVal = qtyVal / weightPerMeter;
          row.meter.text = meterVal.toStringAsFixed(2);
          row.feet.text = (meterVal * 3.28084).toStringAsFixed(2);
        } else {
          final meterVal = double.tryParse(row.meter.text) ?? 0.0;
          if (meterVal > 0 && weightPerMeter > 0 && row.qty.text.trim().isEmpty) {
            final weight = weightPerMeter * meterVal;
            row.qty.text = weight.toStringAsFixed(3);
            row.updateCalculatedAmount();
          }
        }
      } catch (_) {}
      _isCalculating = false;
    }

    row.meter.addListener(updateFromMeter);
    row.feet.addListener(updateFromFeet);
    row.qty.addListener(updateFromQty);
    row.shape.addListener(updateFromSpecs);
    row.radius.addListener(updateFromSpecs);
    row.width.addListener(updateFromSpecs);
    row.thickness.addListener(updateFromSpecs);
    row.size.addListener(updateFromSpecs);
  }

  @override
  void initState() {
    super.initState();
    _scanAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _scanAnimation =
        Tween<double>(begin: 0.3, end: 1.0).animate(_scanAnimController);

    _igstPercentController.addListener(_recalculate);
    _loadingChargesController.addListener(_recalculate);
    _testingChargesController.addListener(_recalculate);
    _draftRow.qty.addListener(() {
      _draftRow.updateCalculatedAmount();
      _recalculate();
    });
    _draftRow.rate.addListener(() {
      _draftRow.updateCalculatedAmount();
      _recalculate();
    });
    _draftRow.amount.addListener(_recalculate);
    
    _setupRowListeners(_draftRow);
    // Load grades from Grade Master
    GradeMasterService.getGrades().then((g) {
      if (mounted) setState(() => _grades = g);
    });
    // Load units from Unit Master
    UnitMasterService.getUnits().then((uList) {
      if (mounted && uList.isNotEmpty) {
        setState(() {
          _unitOptions = uList.map((u) => u.name).toList();
          // Find the active default unit set in settings
          final defaultUnitObj = uList.where((u) => u.isDefault).firstOrNull;
          if (defaultUnitObj != null) {
            _draftSelectedUnit = defaultUnitObj.name;
          } else if (!_unitOptions.contains(_draftSelectedUnit)) {
            _draftSelectedUnit = _unitOptions.firstOrNull;
          }
          _draftRow.unit.text = _draftSelectedUnit ?? '';
        });
      }
    });
  }

  double _convertQty(double qty, String oldUnit, String newUnit, {
    String? shape,
    double? radius,
    double? width,
    double? thickness,
    double? sizeVal,
  }) {
    final ou = oldUnit.trim().toLowerCase();
    final nu = newUnit.trim().toLowerCase();
    if (ou == nu) return qty;

    final ouIsWeight = (ou == 'kgs' || ou == 'kg' || ou == 'mt');
    final ouIsLength = (ou == 'm' || ou == 'ft' || ou == 'mm' || ou == 'in' || ou == 'cm');

    final nuIsWeight = (nu == 'kgs' || nu == 'kg' || nu == 'mt');
    final nuIsLength = (nu == 'm' || nu == 'ft' || nu == 'mm' || nu == 'in' || nu == 'cm');

    // 1. Normalize source to base units: Kgs (weight) or Meters (length)
    double kgsVal = 0;
    double metersVal = 0;

    if (ouIsWeight) {
      kgsVal = (ou == 'mt') ? qty * 1000.0 : qty;
    } else if (ouIsLength) {
      if (ou == 'm') metersVal = qty;
      if (ou == 'ft') metersVal = qty * 0.3048;
      if (ou == 'mm') metersVal = qty / 1000.0;
      if (ou == 'cm') metersVal = qty / 100.0; // Added cm conversion
      if (ou == 'in') metersVal = qty * 0.0254;
    }

    // 2. Cross-conversion (weight <=> length) using shape-specific weightPerMeter
    double weightPerMeter = 0.0;
    final sShape = (shape ?? '').trim().toLowerCase();
    if (sShape == 'round') {
      final dia = (radius != null && radius > 0) ? (radius * 2) : (sizeVal ?? 0.0);
      if (dia > 0) {
        weightPerMeter = (dia * dia) / 162.0;
      }
    } else if (sShape == 'flat') {
      final w = width ?? 0.0;
      final t = thickness ?? 0.0;
      if (w > 0 && t > 0) {
        weightPerMeter = w * t * 0.00785;
      }
    } else {
      final dia = sizeVal ?? 0.0;
      if (dia > 0) {
        weightPerMeter = (dia * dia) / 162.0;
      }
    }

    if (weightPerMeter > 0) {
      if (ouIsWeight && nuIsLength) {
        metersVal = kgsVal / weightPerMeter;
      } else if (ouIsLength && nuIsWeight) {
        kgsVal = metersVal * weightPerMeter;
      }
    }

    // 3. Convert base unit to target unit
    if (nuIsWeight) {
      if (ouIsLength && (sizeVal == null || sizeVal <= 0)) return qty;
      return (nu == 'mt') ? kgsVal / 1000.0 : kgsVal;
    }

    if (nuIsLength) {
      if (ouIsWeight && (sizeVal == null || sizeVal <= 0)) return qty;
      if (nu == 'm') return metersVal;
      if (nu == 'ft') return metersVal / 0.3048;
      if (nu == 'mm') return metersVal * 1000.0;
      if (nu == 'cm') return metersVal * 100.0; // Added cm conversion
      if (nu == 'in') return metersVal / 0.0254;
    }

    return qty;
  }

  void _updateDraftAmount() => setState(() {});

  void _recalculate() {
    // User requested no auto-calculation. We just let them edit.
  }

  void _confirmDraftItem() {
    final nameText = _draftRow.name.text.trim();
    if (nameText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an item name.'), backgroundColor: Colors.orange),
      );
      return;
    }
    // Clone draft into a saved row
    final saved = _MaterialRow();
    saved.name.text = nameText;
    saved.hsn.text = _draftRow.hsn.text;
    saved.grade.text = _draftSelectedGrade ?? '';
    saved.size.text = _draftRow.size.text;
    saved.shape.text = _draftRow.shape.text;
    saved.radius.text = _draftRow.radius.text;
    saved.width.text = _draftRow.width.text;
    saved.thickness.text = _draftRow.thickness.text;
    saved.pieces.text = _draftRow.pieces.text;
    saved.feet.text = _draftRow.feet.text;
    saved.meter.text = _draftRow.meter.text;
    saved.unit.text = _draftSelectedUnit ?? 'Kgs';
    saved.qty.text = _draftRow.qty.text;
    saved.rate.text = _draftRow.rate.text;
    saved.amount.text = _draftRow.amount.text;
    _itemSelectedGrades.add(_draftSelectedGrade);
    _itemSelectedUnits.add(_draftSelectedUnit ?? 'Kgs');
    // Attach listeners so totals stay live when edited
    saved.qty.addListener(_recalculate);
    saved.rate.addListener(_recalculate);

    // Clear the draft fields
    _draftRow.name.clear();
    _draftRow.hsn.clear();
    _draftRow.grade.clear();
    _draftRow.size.clear();
    _draftRow.shape.clear();
    _draftRow.radius.clear();
    _draftRow.width.clear();
    _draftRow.thickness.clear();
    _draftRow.pieces.clear();
    _draftRow.feet.clear();
    _draftRow.meter.clear();
    _draftRow.unit.clear();
    _draftRow.qty.clear();
    _draftRow.rate.clear();
    _draftRow.amount.clear();

    setState(() {
      _addedItems.add(saved);
    });
    _recalculate();
  }

  void _removeAddedItem(int index) {
    _addedItems[index].dispose();
    if (_itemSelectedGrades.length > index) _itemSelectedGrades.removeAt(index);
    if (_itemSelectedUnits.length > index) _itemSelectedUnits.removeAt(index);
    setState(() => _addedItems.removeAt(index));
    _recalculate();
  }

    Future<bool> _checkDuplicateAndMerge(List<Map<String, dynamic>> items) async {
    final List<Map<String, dynamic>> duplicatesToMerge = [];

    for (final item in items) {
      final payload = {
        'name': item['name'],
        'grade': item['grade'],
        'size': item['size'],
        'hsn': item['hsn'],
        'unit': (item['unit']?.toString().toLowerCase() == 'kgs' || item['unit']?.toString().toLowerCase() == 'kg') ? 'KGS' : item['unit'],
        'shape': item['shape'],
        'radius': item['radius'],
        'width': item['width'],
        'thickness': item['thickness'],
      };
      
      final resp = await InventoryService.checkDuplicateRawMaterial(payload);
      if (resp['exists'] == true) {
        final existingQty = resp['totalQty'] ?? 0;
        final existingPieces = resp['totalPieces'] ?? (resp['material'] != null ? resp['material']['pieces'] : 0) ?? 0;
        final newQty = item['qty'] ?? 0;
        final newPieces = item['pieces'] ?? 0;

        final finalQty = (existingQty as num) + (newQty as num);
        final finalPieces = (existingPieces as num) + (newPieces as num);

        duplicatesToMerge.add({
          'itemRef': item,
          'name': item['name'] ?? '',
          'grade': item['grade'] ?? '',
          'size': item['size'] ?? '',
          'unit': item['unit'] ?? 'Kgs',
          'existingQty': existingQty,
          'existingPieces': existingPieces,
          'newQty': newQty,
          'newPieces': newPieces,
          'finalQty': finalQty,
          'finalPieces': finalPieces,
        });
      }
    }

    if (duplicatesToMerge.isNotEmpty) {
      final confirm = await _showMultiDuplicateDialog(duplicatesToMerge);
      if (!confirm) return false;

      // User confirmed merging into existing material stock.
      // Backend automatically increments existing stock by purchasing item['qty'].
    }

    return true;
  }

  Future<bool> _showMultiDuplicateDialog(List<Map<String, dynamic>> duplicates) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: priBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.merge_type_rounded, color: pri, size: 24),
            const SizedBox(width: 8),
            TextWidget(
              text: 'Confirm Inventory Merge',
              fontsize: titleMedium,
              fontWeight: bold,
              color: priText,
            ),
          ],
        ),
        content: Container(
          width: 700,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(
                text: 'The following ${duplicates.length} item(s) already exist in your inventory. Do you want to merge these purchases into existing records?',
                fontsize: bodySmall,
                fontWeight: normal,
                color: secText,
              ),
              const SizedBox(height: 16),
              // Scrollable table container
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: SingleChildScrollView(
                  child: Table(
                    border: TableBorder.all(color: borderColor, width: 1, borderRadius: BorderRadius.circular(8)),
                    columnWidths: const {
                      0: FlexColumnWidth(2), // Material specs
                      1: FlexColumnWidth(1), // Existing
                      2: FlexColumnWidth(1), // New
                      3: FlexColumnWidth(1), // Final
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: lightBg),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            child: TextWidget(text: 'Material specs', fontsize: 10, fontWeight: bold, color: priText),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            child: TextWidget(text: 'Existing', fontsize: 10, fontWeight: bold, color: priText),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            child: TextWidget(text: 'New Qty', fontsize: 10, fontWeight: bold, color: priText),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            child: TextWidget(text: 'Final Qty', fontsize: 10, fontWeight: bold, color: priText),
                          ),
                        ],
                      ),
                      ...duplicates.map((dup) {
                        final String unit = dup['unit'];
                        final int exPcs = (dup['existingPieces'] as num).toInt();
                        final int newPcs = (dup['newPieces'] as num).toInt();
                        final int finPcs = (dup['finalPieces'] as num).toInt();

                        return TableRow(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: dup['name'], fontsize: 10, fontWeight: bold, color: priText),
                                  const SizedBox(height: 2),
                                  TextWidget(text: 'Grade: ${dup['grade']} | Size: ${dup['size']}', fontsize: 9, fontWeight: normal, color: secText),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: '${dup['existingQty']} $unit', fontsize: 10, fontWeight: normal, color: priText),
                                  if (exPcs > 0)
                                    TextWidget(text: '$exPcs Pcs', fontsize: 9, color: secText),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: '+${dup['newQty']} $unit', fontsize: 10, fontWeight: medium, color: success),
                                  if (newPcs > 0)
                                    TextWidget(text: '+$newPcs Pcs', fontsize: 9, color: success),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: '${dup['finalQty']} $unit', fontsize: 10, fontWeight: bold, color: pri),
                                  if (finPcs > 0)
                                    TextWidget(text: '$finPcs Pcs', fontsize: 9, fontWeight: bold, color: pri),
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: TextWidget(text: 'Cancel', fontsize: bodyMedium, fontWeight: bold, color: secText),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: pri, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const TextWidget(text: 'Merge All', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
          ),
        ],
      ),
    ) ?? false;
  }

  Future<bool> _showDuplicateDialog(num existingQty, num newQty, num finalQty, String matName, String grade, String size, String unit) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: priBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.merge_type_rounded, color: pri, size: 24),
            const SizedBox(width: 8),
            TextWidget(
              text: 'Confirm Inventory Merge',
              fontsize: titleMedium,
              fontWeight: bold,
              color: priText,
            ),
          ],
        ),
        content: Container(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(
                text: 'An existing inventory record with matching specs was found. Do you want to merge this purchase?',
                fontsize: bodySmall,
                fontWeight: normal,
                color: secText,
              ),
              const SizedBox(height: 16),
              // Material Details Summary Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: lightBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(text: 'Material: $matName', fontsize: bodySmall, fontWeight: bold, color: priText),
                    const SizedBox(height: 4),
                    TextWidget(text: 'Grade: $grade | Size: $size | Unit: $unit', fontsize: 11, fontWeight: normal, color: secText),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Merge Quantities Table
              Table(
                border: TableBorder.all(color: borderColor, width: 1, borderRadius: BorderRadius.circular(8)),
                columnWidths: const {
                  0: FlexColumnWidth(2),
                  1: FlexColumnWidth(1),
                },
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: lightBg),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: TextWidget(text: 'Item Metric', fontsize: 11, fontWeight: bold, color: priText),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: TextWidget(text: 'Quantity', fontsize: 11, fontWeight: bold, color: priText),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: TextWidget(text: 'Existing Quantity', fontsize: 11, fontWeight: normal, color: priText),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: TextWidget(text: '$existingQty $unit', fontsize: 11, fontWeight: medium, color: priText),
                      ),
                    ],
                  ),
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: TextWidget(text: 'New Quantity', fontsize: 11, fontWeight: normal, color: priText),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: TextWidget(text: '+$newQty $unit', fontsize: 11, fontWeight: medium, color: success),
                      ),
                    ],
                  ),
                  TableRow(
                    decoration: BoxDecoration(color: pri.withOpacity(0.05)),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: TextWidget(text: 'Final Quantity (Merged)', fontsize: 11, fontWeight: bold, color: priText),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: TextWidget(text: '$finalQty $unit', fontsize: 11, fontWeight: bold, color: pri),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: TextWidget(text: 'Cancel', fontsize: bodyMedium, fontWeight: bold, color: secText),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: pri, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const TextWidget(text: 'Merge', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
          ),
        ],
      ),
    ) ?? false;
  }

  Future<void> _pickInvoiceDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.light(
            primary: pri,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _invoiceDate = picked);
  }

  Future<void> _pickAndScan() async {
    final fileData = await pickFileData();
    if (fileData == null) return;

    setState(() => _scanning = true);

    final fileName = fileData['name']!;
    final base64Data = fileData['base64']!;

    // Read file as base64 and upload to backend for storage
    try {

      final resData = await ApiService.post('/upload', {
        'filename': fileName,
        'base64Data': base64Data,
      });

      if (resData != null) {
        _uploadedInvoiceFile = resData['url'];
      }

      if (resData != null && resData['error'] != null) {
        // Gemini API exhausted / fallback OCR triggered — show clear message to user
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(resData['error'].toString()),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
              action: SnackBarAction(
                label: 'OK',
                textColor: Colors.white,
                onPressed: () {},
              ),
            ),
          );
        }
        setState(() {
          _scanning = false;
          _invoiceUploaded = false;
        });
        return;
      }

      if (resData != null && resData['extractedData'] != null) {
          final data = resData['extractedData'];
          if (data['customerName'] != null) {
              _supplierController.text = data['customerName'];
          }
          if (data['invoiceNo'] != null) {
              _invoiceNoController.text = data['invoiceNo'];
          }
          if (data['date'] != null) {
              try {
                  final parts = data['date'].toString().split('-');
                  if (parts.length == 3) {
                      final day = int.parse(parts[0]);
                      final month = int.parse(parts[1]);
                      final year = int.parse(parts[2]);
                      _invoiceDate = DateTime(year, month, day);
                  }
              } catch (_) {}
          }
          
          if (data['items'] != null && data['items'] is List) {
              for (final item in _addedItems) {
                item.dispose();
              }
              _addedItems.clear();
              _itemSelectedGrades.clear();
              _itemSelectedUnits.clear();

              for (var item in data['items']) {
                  final r = _MaterialRow();
                  r.name.text = item['name']?.toString() ?? '';
                  r.hsn.text = item['hsn']?.toString() ?? '';
                  final extractedGrade = item['grade']?.toString() ?? '';
                  r.grade.text = extractedGrade;
                  r.size.text = item['size']?.toString().replaceAll('Ø', '').trim() ?? '';
                  r.shape.text = item['shape']?.toString() ?? '';
                  r.radius.text = item['radius']?.toString() ?? '';
                  r.width.text = item['width']?.toString() ?? '';
                  r.thickness.text = item['thickness']?.toString() ?? '';
                  final extractedUnit = item['unit']?.toString() ?? 'Kgs';
                  r.unit.text = extractedUnit;
                  r.pieces.text = item['nos']?.toString() ?? item['pieces']?.toString() ?? '0';
                  r.feet.text = item['feet']?.toString() ?? '0';
                  r.meter.text = item['meter']?.toString() ?? '0';
                  r.qty.text = item['qty']?.toString() ?? '0';
                  r.rate.text = item['rate']?.toString() ?? '0';
                  r.amount.text = item['amount']?.toString() ?? '0';

                  _setupRowListeners(r);

                  // Perform initial bidirectional calculation to populate feet/meter if possible
                  try {
                    final qtyVal = double.tryParse(r.qty.text) ?? 0.0;
                    final sizeVal = double.tryParse(r.size.text.replaceAll(RegExp(r'[^\d\.]'), '')) ?? 0.0;
                    if (qtyVal > 0 && sizeVal > 0) {
                      final weightPerMeter = (sizeVal * sizeVal) / 162.0;
                      final meterVal = qtyVal / weightPerMeter;
                      r.meter.text = meterVal.toStringAsFixed(2);
                      r.feet.text = (meterVal * 3.28084).toStringAsFixed(2);
                    }
                  } catch (_) {}

                  r.qty.addListener(_recalculate);
                  r.rate.addListener(_recalculate);
                  r.amount.addListener(_recalculate);

                  // Match grade to Grade Master (case-insensitive)
                  final gradeMatch = _grades.where((g) =>
                    g.name.toLowerCase() == extractedGrade.toLowerCase()).firstOrNull;
                  _itemSelectedGrades.add(gradeMatch?.name);

                  // Match unit
                  final unitMatch = _unitOptions.where((u) =>
                    u.toLowerCase() == extractedUnit.toLowerCase()).firstOrNull;
                  _itemSelectedUnits.add(unitMatch ?? 'Kgs');

                  _addedItems.add(r);
              }
          }
          
          if (data['subTotal'] != null) {
              _taxableAmountController.text = data['subTotal'].toString();
          }
          if (data['gst'] != null) {
              _igstAmountController.text = data['gst'].toString();
          }
          if (data['gstPercentage'] != null) {
              _igstPercentController.text = data['gstPercentage'].toString();
          }
          if (data['loadingCharges'] != null) {
              _loadingChargesController.text = data['loadingCharges'].toString();
          }
          if (data['testingCharges'] != null) {
              _testingChargesController.text = data['testingCharges'].toString();
          }
          if (data['totalAmount'] != null) {
              _totalAmountController.text = data['totalAmount'].toString();
          }
          
          if (data['invoiceNo'] != null) {
              _invoiceNoController.text = data['invoiceNo'];
          }
          if (data['customerName'] != null && data['customerName'].toString().isNotEmpty) {
              _supplierController.text = data['customerName'];
          } else if (data['supplierName'] != null) {
              _supplierController.text = data['supplierName'];
          }
          
          _recalculate();
          
      }
    } catch (e, stack) {
      print("SCAN ERROR: $e");
      print(stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Scan failed: $e'),
            backgroundColor: error,
          ),
        );
      }
    }

    setState(() {
      _scanning = false;
      _invoiceUploaded = true;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;

    if (_addedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one item.'), backgroundColor: Colors.orange),
      );
      return;
    }

    final confirmSave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 480),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.help_outline_rounded, color: Color(0xFF059669), size: 24),
            SizedBox(width: 10),
            Text('Confirm Save', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Are you sure you want to add/save this purchase invoice & raw material data?',
          style: TextStyle(fontSize: 13, color: Color(0xFF374151)),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFD1D5DB)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF4B5563))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Confirm & Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmSave != true) return;

    setState(() => _submitting = true);

    try {
      final items = _addedItems.asMap().map((i, row) {
        final w = row.width.text.trim();
        final th = row.thickness.text.trim();
        final rad = row.radius.text.trim();
        final sz = row.size.text.trim();
        final computedSize = sz.isNotEmpty ? sz : (w.isNotEmpty && th.isNotEmpty ? '$w x $th' : (rad.isNotEmpty ? 'R$rad' : ''));

        return MapEntry(i, {
          'name': row.name.text.trim(),
          'hsn': row.hsn.text.trim(),
          'grade': _itemSelectedGrades.length > i ? (_itemSelectedGrades[i] ?? row.grade.text.trim()) : row.grade.text.trim(),
          'size': computedSize,
          'shape': row.shape.text.trim(),
          'radius': rad,
          'width': w,
          'thickness': th,
          'unit': _itemSelectedUnits.length > i ? (_itemSelectedUnits[i] ?? row.unit.text.trim()) : row.unit.text.trim(),
          'pieces': _cleanParseDouble(row.pieces.text).toInt(),
          'feet': _cleanParseDouble(row.feet.text),
          'meter': _cleanParseDouble(row.meter.text),
          'qty': row.parsedQty,
          'rate': _cleanParseDouble(row.rate.text),
          'amount': row.lineTotal,
        });
      }).values.toList();

      // Before sending PO, check for duplicate raw materials and optionally merge
      final mergeResult = await _checkDuplicateAndMerge(items);
      if (!mergeResult) {
        setState(() => _submitting = false);
        return;
      }

      await InventoryService.raisePurchaseOrder(
        supplier: _supplierController.text.trim(),
        invoiceNo: _invoiceNoController.text.trim(),
        invoiceDate: _invoiceDate,
        invoiceFile: _uploadedInvoiceFile,
        items: items,
        igstPercent: _cleanParseDouble(_igstPercentController.text),
        igstAmount: _cleanParseDouble(_igstAmountController.text),
        loadingCharges: _cleanParseDouble(_loadingChargesController.text),
        testingCharges: _cleanParseDouble(_testingChargesController.text),
        taxableAmount: _cleanParseDouble(_taxableAmountController.text),
        totalAmount: _cleanParseDouble(_totalAmountController.text),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_addedItems.length} item(s) saved to database successfully!'),
            backgroundColor: success,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() => _submitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: $e'),
            backgroundColor: error,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _scanAnimController.dispose();
    _supplierController.dispose();
    _invoiceNoController.dispose();
    _igstPercentController.dispose();
    _loadingChargesController.dispose();
    _testingChargesController.dispose();
    _taxableAmountController.dispose();
    _igstAmountController.dispose();
    _totalAmountController.dispose();
    _draftRow.dispose();
    for (final r in _addedItems) r.dispose();
    super.dispose();
  }

  // ─────────────────────────── BUILD ──────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: 'Add Inventory Purchase',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 4,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildUploadSection(),
              const SizedBox(height: 20),
              _buildInvoiceDetailsCard(),
              const SizedBox(height: 16),
              _buildMaterialDetailsCard(),
              const SizedBox(height: 16),
              _buildChargesCard(),
              const SizedBox(height: 24),
              _buildSubmitRow(),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────── UPLOAD SECTION ─────────────────────────────────
  Widget _buildUploadSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _invoiceUploaded ? success : borderColor,
          width: _invoiceUploaded ? 1.5 : 1,
        ),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.upload_file_rounded,
                  color: _invoiceUploaded ? success : pri, size: 22),
              const SizedBox(width: 8),
              TextWidget(
                text: 'Upload Invoice',
                fontsize: bodyLarge,
                fontWeight: semiBold,
                color: priText,
              ),
              if (_invoiceUploaded) ...[
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: success.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_rounded, color: success, size: 14),
                      const SizedBox(width: 4),
                      TextWidget(
                          text: 'Scanned',
                          fontsize: bodySmall,
                          fontWeight: semiBold,
                          color: success),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          TextWidget(
            text: 'Upload a photo or file of your purchase invoice to auto-fill all fields.',
            fontsize: bodySmall,
            fontWeight: normal,
            color: secText,
          ),
          const SizedBox(height: 10),
          // ─── AI Warning Banner (shown after scan) ──────────────────────
          if (_invoiceUploaded) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD54F), width: 1.2),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Color(0xFFF9A825), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Note: AI extracts data automatically from the uploaded document. '
                          'Please review all extracted information before saving, as OCR or AI may occasionally make mistakes.',
                      style: TextStyle(
                          fontSize: bodySmall,
                          color: const Color(0xFF795548),
                          fontWeight: normal),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_scanning)
            _buildScanningIndicator()
          else if (_invoiceUploaded)
            _buildUploadedState()
          else
            _buildUploadButton(),
        ],
      ),
    );
  }

  Widget _buildUploadButton() {
    return GestureDetector(
      onTap: _pickAndScan,
      child: Container(
        height: 80,
        width: double.infinity,
        decoration: BoxDecoration(
          color: lightBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.upload_file_rounded, color: pri, size: 30),
            const SizedBox(height: 6),
            TextWidget(
              text: 'Upload Invoice File',
              fontsize: bodySmall,
              fontWeight: semiBold,
              color: pri,
            ),
            TextWidget(
              text: 'PDF, JPG, PNG supported',
              fontsize: bodySmall,
              fontWeight: normal,
              color: secText,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScanningIndicator() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            AnimatedBuilder(
              animation: _scanAnimation,
              builder: (_, __) => Opacity(
                opacity: _scanAnimation.value,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.document_scanner_rounded, color: pri, size: 28),
                    const SizedBox(width: 10),
                    TextWidget(
                        text: 'Scanning Invoice...',
                        fontsize: bodyMedium,
                        fontWeight: semiBold,
                        color: pri),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              color: pri,
              backgroundColor: lightBg,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadedState() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: success.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.insert_drive_file_rounded, color: success, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextWidget(
              text: 'Invoice scanned — all fields auto-filled from document.',
              fontsize: bodySmall,
              fontWeight: semiBold,
              color: success,
            ),
          ),
          GestureDetector(
            onTap: () {
              for (var r in _addedItems) r.dispose();
              _addedItems.clear();
              _draftRow.name.clear();
              _draftRow.hsn.clear();
              _draftRow.grade.clear();
              _draftRow.size.clear();
              _draftRow.unit.clear();
              _draftRow.qty.clear();
              _draftRow.rate.clear();
              _supplierController.clear();
              _invoiceNoController.clear();
              _igstPercentController.clear();
              _loadingChargesController.clear();
              _testingChargesController.clear();
              setState(() {
                _invoiceDate = null;
                _invoiceUploaded = false;
              });
              _recalculate();
            },
            child: TextWidget(
                text: 'Clear',
                fontsize: bodySmall,
                fontWeight: semiBold,
                color: error),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────── INVOICE DETAILS CARD ───────────────────────────
  Widget _buildInvoiceDetailsCard() {
    return _sectionCard(
      icon: Icons.receipt_long_rounded,
      title: 'Invoice Details',
      child: Column(
        children: [
          _fieldRow(
            left: _buildField(
              label: 'Supplier / Vendor Name',
              required: true,
              child: InputTextField(
                controller: _supplierController,
                hintText: 'e.g. Super Metal Manufacturing Co.',
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
            ),
            right: _buildField(
              label: 'Invoice Number',
              required: true,
              child: InputTextField(
                controller: _invoiceNoController,
                hintText: 'e.g. INV-722850-2024',
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildField(
            label: 'Invoice Date',
            required: true,
            child: GestureDetector(
              onTap: _pickInvoiceDate,
              child: Container(
                width: double.infinity,
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: lightBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_rounded,
                        color: secText, size: 18),
                    const SizedBox(width: 10),
                    TextWidget(
                      text: _invoiceDate == null
                          ? 'Select date'
                          : '${_invoiceDate!.day.toString().padLeft(2, '0')}/${_invoiceDate!.month.toString().padLeft(2, '0')}/${_invoiceDate!.year}',
                      fontsize: bodyMedium,
                      fontWeight: normal,
                      color: _invoiceDate == null ? secText : priText,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────── MATERIAL DETAILS CARD ──────────────────────────
  Widget _buildMaterialDetailsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.inventory_2_rounded, color: pri, size: 20),
            const SizedBox(width: 8),
            TextWidget(text: 'Raw Material Items list', fontsize: bodyLarge, fontWeight: semiBold, color: priText),
          ]),
          const SizedBox(height: 16),



          // Added items list / empty state
          if (_addedItems.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: TextWidget(
                  text: 'No items added. Add items manually below or scan a document.',
                  fontsize: bodySmall, fontWeight: normal, color: secText,
                ),
              ),
            )
          else ...[
            Table(
              border: const TableBorder(
                horizontalInside: BorderSide(color: borderColor, width: 0.5),
                bottom: BorderSide(color: borderColor, width: 0.5),
              ),
              columnWidths: const {
                0: FlexColumnWidth(4.0), // Item Name
                1: FlexColumnWidth(1.5), // HSN
                2: FlexColumnWidth(2.0), // Grade
                3: FlexColumnWidth(2.0), // Shape
                4: FlexColumnWidth(3.0), // Specs
                5: FlexColumnWidth(1.2), // Nos
                6: FlexColumnWidth(1.4), // Qty
                7: FlexColumnWidth(1.6), // Unit
                8: FlexColumnWidth(1.6), // Rate
                9: FlexColumnWidth(1.8), // Amt
                10: FlexColumnWidth(1.0), // Action
              },
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: Colors.white),
                  children: [
                    _tableCell('Item Name', isHeader: true),
                    _tableCell('HSN', isHeader: true),
                    _tableCell('Grade', isHeader: true),
                    _tableCell('Shape', isHeader: true),
                    _tableCell('Specs', isHeader: true),
                    _tableCell('Nos', isHeader: true),
                    _tableCell('Qty', isHeader: true),
                    _tableCell('Unit', isHeader: true),
                    _tableCell('Rate', isHeader: true),
                    _tableCell('Amt', isHeader: true),
                    _tableCell('Action', isHeader: true),
                  ],
                ),
                ..._addedItems.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final item = entry.value;
                  return TableRow(
                    decoration: BoxDecoration(
                      color: idx % 2 == 1 ? lightBg.withOpacity(0.3) : Colors.white,
                    ),
                    children: [
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: _inlineField(controller: item.name, hint: 'Item', borderless: true),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: _inlineField(controller: item.hsn, hint: 'HSN', borderless: true),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: _inlineDropdown(
                            value: _itemSelectedGrades.length > idx ? _itemSelectedGrades[idx] : null,
                            items: _grades.map((g) => g.name).toList(),
                            hint: 'Grade',
                            borderless: true,
                            onChanged: (v) => setState(() {
                              if (_itemSelectedGrades.length > idx) _itemSelectedGrades[idx] = v;
                              item.grade.text = v ?? '';
                            }),
                          ),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: _inlineDropdown(
                            value: item.shape.text.isNotEmpty ? item.shape.text : null,
                            items: const ['Round', 'Flat'],
                            hint: 'Shape',
                            borderless: true,
                            onChanged: (v) => setState(() {
                              item.shape.text = v ?? '';
                            }),
                          ),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: item.shape.text.toLowerCase() == 'round'
                              ? _inlineField(controller: item.radius, hint: 'Radius', borderless: true)
                              : item.shape.text.toLowerCase() == 'flat'
                                  ? Row(
                                      children: [
                                        Expanded(
                                          child: _inlineField(controller: item.width, hint: 'Width', borderless: true),
                                        ),
                                        const Text('x', style: TextStyle(color: Colors.grey, fontSize: 10)),
                                        Expanded(
                                          child: _inlineField(controller: item.thickness, hint: 'Thick', borderless: true),
                                        ),
                                      ],
                                    )
                                  : _inlineField(controller: item.size, hint: 'Size', borderless: true),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: _inlineField(controller: item.pieces, hint: 'Nos', inputType: TextInputType.number, borderless: true),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: _inlineField(controller: item.qty, hint: 'Qty', inputType: TextInputType.number, borderless: true),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: _inlineDropdown(
                            value: _itemSelectedUnits.length > idx ? _itemSelectedUnits[idx] : 'Kgs',
                            items: _unitOptions,
                            hint: 'Unit',
                            borderless: true,
                            onChanged: (v) => setState(() {
                              final oldUnit = (_itemSelectedUnits.length > idx ? _itemSelectedUnits[idx] : null) ?? 'Kgs';
                              final newUnit = v ?? 'Kgs';
                              if (_itemSelectedUnits.length > idx) _itemSelectedUnits[idx] = newUnit;
                              item.unit.text = newUnit;

                              final currentQty = double.tryParse(item.qty.text) ?? 0.0;
                              if (currentQty > 0) {
                                final sizeVal = double.tryParse(item.size.text.replaceAll(RegExp(r'[^\d\.]'), ''));

                                _isCalculating = true; // Protect listener loop
                                try {
                                  final converted = _convertQty(
                                    currentQty,
                                    oldUnit,
                                    newUnit,
                                    shape: item.shape.text,
                                    radius: double.tryParse(item.radius.text),
                                    width: double.tryParse(item.width.text),
                                    thickness: double.tryParse(item.thickness.text),
                                    sizeVal: sizeVal,
                                  );
                                  item.qty.text = formatConvertedQty(converted, newUnit);
                                  item.updateCalculatedAmount();
                                } finally {
                                  _isCalculating = false;
                                }
                              }
                            }),
                          ),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: _inlineField(controller: item.rate, hint: 'Rate', inputType: TextInputType.number, borderless: true),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                          child: _inlineField(controller: item.amount, hint: 'Amt', inputType: TextInputType.number, borderless: true),
                        ),
                      ),
                      TableCell(
                        verticalAlignment: TableCellVerticalAlignment.middle,
                        child: Center(
                          child: IconButton(
                            icon: Icon(Icons.delete_outline, color: error, size: 18),
                            onPressed: () => _removeAddedItem(idx),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ],
          Divider(color: borderColor, height: 28),
          TextWidget(text: 'Add Item Manually', fontsize: bodyMedium, fontWeight: semiBold, color: priText),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: lightBg.withOpacity(0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor.withOpacity(0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: General Info
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Item Name', fontsize: 11, fontWeight: semiBold, color: secText),
                          const SizedBox(height: 6),
                          InputTextField(
                            controller: _draftRow.name,
                            hintText: 'e.g. Round Bar Mild Steel',
                            isValidatorEnable: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'HSN', fontsize: 11, fontWeight: semiBold, color: secText),
                          const SizedBox(height: 6),
                          InputTextField(
                            controller: _draftRow.hsn,
                            hintText: 'HSN Code',
                            isValidatorEnable: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Grade', fontsize: 11, fontWeight: semiBold, color: secText),
                          const SizedBox(height: 6),
                          _manualAddDropdown(
                            value: _draftSelectedGrade,
                            items: _grades.map((g) => g.name).toList(),
                            hint: 'Grade',
                            onChanged: (v) => setState(() {
                              _draftSelectedGrade = v;
                              _draftRow.grade.text = v ?? '';
                            }),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Shape', fontsize: 11, fontWeight: semiBold, color: secText),
                          const SizedBox(height: 6),
                          _manualAddDropdown(
                            value: _draftRow.shape.text.isNotEmpty ? _draftRow.shape.text : null,
                            items: const ['Round', 'Flat'],
                            hint: 'Shape',
                            onChanged: (v) => setState(() {
                              _draftRow.shape.text = v ?? '';
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Row 2: Specs, Qty, Price, Add Button
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          if (_draftRow.shape.text.toLowerCase() == 'round') ...[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: 'Radius (mm)', fontsize: 11, fontWeight: semiBold, color: secText),
                                  const SizedBox(height: 6),
                                  InputTextField(
                                    controller: _draftRow.radius,
                                    hintText: 'Radius',
                                    isValidatorEnable: true,
                                  ),
                                ],
                              ),
                            ),
                          ] else if (_draftRow.shape.text.toLowerCase() == 'flat') ...[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: 'Width (mm)', fontsize: 11, fontWeight: semiBold, color: secText),
                                  const SizedBox(height: 6),
                                  InputTextField(
                                    controller: _draftRow.width,
                                    hintText: 'Width',
                                    isValidatorEnable: true,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: 'Thickness (mm)', fontsize: 11, fontWeight: semiBold, color: secText),
                                  const SizedBox(height: 6),
                                  InputTextField(
                                    controller: _draftRow.thickness,
                                    hintText: 'Thick',
                                    isValidatorEnable: true,
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: 'Size (mm)', fontsize: 11, fontWeight: semiBold, color: secText),
                                  const SizedBox(height: 6),
                                  InputTextField(
                                    controller: _draftRow.size,
                                    hintText: 'Size',
                                    isValidatorEnable: true,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Nos', fontsize: 11, fontWeight: semiBold, color: secText),
                          const SizedBox(height: 6),
                          InputTextField(
                            controller: _draftRow.pieces,
                            hintText: 'Pieces',
                            keyboardType: TextInputType.number,
                            isValidatorEnable: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Qty', fontsize: 11, fontWeight: semiBold, color: secText),
                          const SizedBox(height: 6),
                          InputTextField(
                            controller: _draftRow.qty,
                            hintText: 'Qty',
                            keyboardType: TextInputType.number,
                            isValidatorEnable: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Unit', fontsize: 11, fontWeight: semiBold, color: secText),
                          const SizedBox(height: 6),
                          _manualAddDropdown(
                            value: _draftSelectedUnit,
                            items: _unitOptions,
                            hint: 'Unit',
                            onChanged: (v) => setState(() {
                              final oldUnit = _draftSelectedUnit ?? 'Kgs';
                              final newUnit = v ?? 'Kgs';
                              print("DRAFT UNIT CHANGED: old=$oldUnit, new=$newUnit");
                              _draftSelectedUnit = newUnit;
                              _draftRow.unit.text = newUnit;

                              final currentQty = double.tryParse(_draftRow.qty.text) ?? 0.0;
                              if (currentQty > 0) {
                                final sizeVal = double.tryParse(_draftRow.size.text.replaceAll(RegExp(r'[^\d\.]'), ''));
                                final converted = _convertQty(
                                  currentQty,
                                  oldUnit,
                                  newUnit,
                                  shape: _draftRow.shape.text,
                                  radius: double.tryParse(_draftRow.radius.text),
                                  width: double.tryParse(_draftRow.width.text),
                                  thickness: double.tryParse(_draftRow.thickness.text),
                                  sizeVal: sizeVal,
                                );
                                print("DRAFT CONVERTED QTY: $converted");
                                _draftRow.qty.text = converted.toStringAsFixed(converted % 1 == 0 ? 0 : 3);
                                _draftRow.updateCalculatedAmount();
                              }
                            }),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Rate', fontsize: 11, fontWeight: semiBold, color: secText),
                          const SizedBox(height: 6),
                          InputTextField(
                            controller: _draftRow.rate,
                            hintText: 'Rate',
                            keyboardType: TextInputType.number,
                            isValidatorEnable: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: 'Amt', fontsize: 11, fontWeight: semiBold, color: secText),
                          const SizedBox(height: 6),
                          InputTextField(
                            controller: _draftRow.amount,
                            hintText: 'Amt',
                            keyboardType: TextInputType.number,
                            isValidatorEnable: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: _confirmDraftItem,
                      child: Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(
                          color: pri, shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: pri.withOpacity(0.35), blurRadius: 8, offset: const Offset(0, 3))],
                        ),
                        child: const Icon(Icons.add, color: Colors.white, size: 22),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _inlineField({
    required TextEditingController controller,
    required String hint,
    TextInputType inputType = TextInputType.text,
    bool borderless = false,
  }) {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: controller,
        keyboardType: inputType,
        style: TextStyle(fontSize: bodySmall, color: priText, fontWeight: normal),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: bodySmall, color: hintColor, fontWeight: normal),
          contentPadding: EdgeInsets.symmetric(horizontal: borderless ? 4 : 12, vertical: 8),
          isDense: true,
          filled: !borderless,
          fillColor: borderless ? Colors.transparent : priBg,
          enabledBorder: borderless
              ? InputBorder.none
              : OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderColor),
                ),
          focusedBorder: borderless
              ? InputBorder.none
              : OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: pri, width: 1.5),
                ),
          border: borderless ? InputBorder.none : null,
        ),
      ),
    );
  }

  Widget _inlineDropdown({
    required String? value,
    required List<String> items,
    required String hint,
    required ValueChanged<String?> onChanged,
    bool borderless = false,
  }) {
    final safeValue = (value != null && items.contains(value)) ? value : null;
    return SizedBox(
      height: 40,
      child: DropdownButtonFormField<String>(
        value: safeValue,
        isExpanded: true,
        isDense: true,
        hint: Text(hint,
            style: TextStyle(
                fontSize: bodySmall, color: hintColor, fontWeight: normal)),
        style: TextStyle(
            fontSize: bodySmall, color: priText, fontWeight: normal),
        decoration: InputDecoration(
          contentPadding:
              EdgeInsets.symmetric(horizontal: borderless ? 4 : 10, vertical: 8),
          isDense: true,
          filled: !borderless,
          fillColor: borderless ? Colors.transparent : priBg,
          enabledBorder: borderless
              ? InputBorder.none
              : OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderColor),
                ),
          focusedBorder: borderless
              ? InputBorder.none
              : OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: pri, width: 1.5),
                ),
          border: borderless ? InputBorder.none : null,
        ),
        items: items
            .map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis)))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _manualAddDropdown({
    required String? value,
    required List<String> items,
    required String hint,
    required ValueChanged<String?> onChanged,
  }) {
    final safeValue = (value != null && items.contains(value)) ? value : null;
    return DropdownButtonFormField<String>(
      value: safeValue,
      isExpanded: true,
      hint: Text(hint,
          style: const TextStyle(
              fontSize: bodyMedium, fontWeight: normal)),
      style: TextStyle(
          fontSize: bodyMedium, color: priText, fontWeight: normal),
      decoration: const InputDecoration(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(12),
          ),
        ),
      ),
      items: items
          .map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis)))
          .toList(),
      onChanged: onChanged,
    );
  }

  // ─────────────────────────── CHARGES & TAX CARD ─────────────────────────────
  Widget _buildChargesCard() {
    return _sectionCard(
      icon: Icons.calculate_rounded,
      title: 'Charges & Tax',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildField(
                  label: 'Taxable Amount (₹)',
                  required: false,
                  child: InputTextField(
                    controller: _taxableAmountController,
                    hintText: 'e.g. 1000.00',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildField(
                  label: 'IGST Amount (₹)',
                  required: false,
                  child: InputTextField(
                    controller: _igstAmountController,
                    hintText: 'e.g. 180.00',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildField(
                  label: 'Loading / Packing Charges (₹)',
                  required: false,
                  child: InputTextField(
                    controller: _loadingChargesController,
                    hintText: 'e.g. 3304.00',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildField(
                  label: 'Testing / Other Charges (₹)',
                  required: false,
                  child: InputTextField(
                    controller: _testingChargesController,
                    hintText: 'e.g. 4368.00',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: pri.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: pri.withOpacity(0.15)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextWidget(
                  text: 'Total Amount',
                  fontsize: bodyLarge,
                  fontWeight: bold,
                  color: priText,
                ),
                SizedBox(
                  width: 140,
                  height: 44,
                  child: TextField(
                    controller: _totalAmountController,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: pri),
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      prefixText: '₹ ',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────── SUBMIT ROW ─────────────────────────────────────
  Widget _buildSubmitRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: TextWidget(
            text: 'Cancel',
            fontsize: bodyMedium,
            fontWeight: semiBold,
            color: secText,
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: _submitting
              ? null
              : () {
            // 1. Validate main form fields (Supplier, Invoice No, Date, etc.)
            if (!_formKey.currentState!.validate()) {
              return;
            }

            // 2. Validate line items presence
            if (_addedItems.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please add at least one line item.'),
                  backgroundColor: Colors.orange,
                ),
              );
              return;
            }

            // 3. Validate every added item field strictly
            for (int i = 0; i < _addedItems.length; i++) {
              final item = _addedItems[i];
              final nameVal = item.name.text.trim();
              final sizeVal = item.size.text.trim();
              final piecesVal = int.tryParse(item.pieces.text.trim()) ?? 0;
              final qtyVal = double.tryParse(item.qty.text.trim()) ?? 0.0;
              final rateVal = double.tryParse(item.rate.text.trim()) ?? 0.0;

              if (nameVal.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Item #${i + 1} is missing a name.'),
                    backgroundColor: Colors.orange,
                  ),
                );
                return;
              }

              if (sizeVal.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Item #${i + 1} ($nameVal) is missing a size.'),
                    backgroundColor: Colors.orange,
                  ),
                );
                return;
              }

              if (piecesVal <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Item #${i + 1} ($nameVal) must have a valid number of pieces (Nos > 0).'),
                    backgroundColor: Colors.orange,
                  ),
                );
                return;
              }

              if (qtyVal <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Item #${i + 1} ($nameVal) must have a quantity greater than 0.'),
                    backgroundColor: Colors.orange,
                  ),
                );
                return;
              }

              if (rateVal <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Item #${i + 1} ($nameVal) must have a valid rate.'),
                    backgroundColor: Colors.orange,
                  ),
                );
                return;
              }
            }

            // 4. Show confirmation dialog only if all validations pass
            showDialog(
              context: context,
              builder: (BuildContext context) {
                return Dialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 4,
                  backgroundColor: const Color(0xFFFFFDF5),
                  child: Container(
                    width: 440,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFDF5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFFE082), width: 1),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header Row
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3CD),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.warning_amber_rounded,
                                color: Color(0xFFD97706),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Review Extracted Data',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF78350F),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Message Text
                        const Text(
                          'AI extracts data automatically from the uploaded document. Please review all extracted information before saving, as OCR or AI may occasionally make mistakes.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: Color(0xFF92400E),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Action Buttons
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: () => Navigator.pop(context),
                              child: TextWidget(
                                text: 'Cancel',
                                fontsize: bodySmall,
                                fontWeight: semiBold,
                                color: secText,
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: pri,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: () {
                                Navigator.pop(context);
                                _submit();
                              },
                              child: const Text(
                                'Proceed & Save',
                                style: TextStyle(
                                  fontSize: 13,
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
                );
              },
            );
          },
          child: BttnIconWidget(
            height: 44,
            width: 130,
            containerColor: pri,
            text: _submitting ? 'Adding...' : 'Add',
            icon: Icons.add_rounded,
            txtColor: Colors.white,
            iconColor: Colors.white,
            fontSize: bodyMedium,
            iconSize: 18,
          ),
        ),
      ],
    );
  }
  // ─────────────────────────── HELPERS ────────────────────────────────────────
  Widget _sectionCard({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: pri, size: 20),
              const SizedBox(width: 8),
              TextWidget(
                  text: title,
                  fontsize: bodyLarge,
                  fontWeight: semiBold,
                  color: priText),
            ],
          ),
          const SizedBox(height: 4),
          Divider(color: borderColor, height: 20),
          child,
        ],
      ),
    );
  }

  Widget _fieldRow({required Widget left, required Widget right}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 16),
        Expanded(child: right),
      ],
    );
  }

  Widget _buildField({
    required String label,
    required bool required,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Headingtextwidget(text1: label, text3: required ? '*' : ''),
        const SizedBox(height: 8),
        child,
      ],
    );
  }

  Widget _buildReadonlyCalcField({
    required String label,
    required String value,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Headingtextwidget(text1: label, text3: ''),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: lightBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(
                  text: value,
                  fontsize: bodyMedium,
                  fontWeight: semiBold,
                  color: priText),
              TextWidget(
                  text: hint,
                  fontsize: bodySmall,
                  fontWeight: normal,
                  color: secText),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tableCell(String text, {bool isHeader = false}) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: TextWidget(
          text: text,
          fontsize: bodySmall,
          fontWeight: isHeader ? bold : normal,
          color: priText,
        ),
      ),
    );
  }
}
