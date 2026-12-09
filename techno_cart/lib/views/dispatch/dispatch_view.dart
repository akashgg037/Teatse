import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/models/customer_model.dart' show CustomerModel;
import 'package:techno_cart/utils/print_util.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/services/document_settings_service.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/models/dispatch_model.dart';
import 'package:techno_cart/models/item_master_model.dart';
import 'package:techno_cart/models/item_requirement_model.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/services/dispatch_service.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/item_master_service.dart';
import 'package:techno_cart/services/item_requirement_service.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/views/sales/create_credit_note_view.dart';

String _numberToWords(double amount) {
  if (amount <= 0) return 'Zero Rupees Only';

  int whole = amount.floor();
  int paise = ((amount - whole) * 100).round();

  final ones = [
    '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine',
    'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen',
    'Seventeen', 'Eighteen', 'Nineteen'
  ];
  final tens = [
    '', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'
  ];

  String convertUnderThousand(int n) {
    if (n == 0) return '';
    if (n < 20) return ones[n];
    if (n < 100) return '${tens[n ~/ 10]}${n % 10 != 0 ? ' ${ones[n % 10]}' : ''}';
    return '${ones[n ~/ 100]} Hundred${n % 100 != 0 ? ' and ${convertUnderThousand(n % 100)}' : ''}';
  }

  String result = '';
  int crore = whole ~/ 10000000;
  whole %= 10000000;
  int lakh = whole ~/ 100000;
  whole %= 100000;
  int thousand = whole ~/ 1000;
  whole %= 1000;
  int remainder = whole;

  if (crore > 0) result += '${convertUnderThousand(crore)} Crore ';
  if (lakh > 0) result += '${convertUnderThousand(lakh)} Lakh ';
  if (thousand > 0) result += '${convertUnderThousand(thousand)} Thousand ';
  if (remainder > 0) result += '${convertUnderThousand(remainder)} ';

  result = result.trim();
  if (result.isNotEmpty) {
    result += ' Rupees';
  }

  if (paise > 0) {
    String paiseWords = convertUnderThousand(paise);
    if (result.isNotEmpty) {
      result += ' and $paiseWords Paise';
    } else {
      result = '$paiseWords Paise';
    }
  }

  return '$result Only';
}

class DispatchItemTarget {
  final OrderModel order;
  final OrderItemModel? item;

  DispatchItemTarget({required this.order, this.item});

  String get id => order.orderId;
  String get productName => item?.name ?? order.productName;
  int get quantity => item?.quantity ?? order.quantity;
  String get customerName => order.customerName;
}

class DispatchView extends StatefulWidget {
  final String? userRole;
  final String? userName;

  const DispatchView({super.key, this.userRole, this.userName});

  @override
  State<DispatchView> createState() => _DispatchViewState();
}

class _DispatchViewState extends State<DispatchView> {
  final _docSettings = DocumentSettingsService();
  int _currentSubTab = 0; // 0 = Pending Dispatch, 1 = Completed Dispatches

  List<DispatchItemTarget> _pendingItems = [];
  List<DispatchModel> _completedDispatches = [];
  bool _loading = true;
  bool _submitting = false;
  String _searchQuery = '';
  DispatchItemTarget? _selectedItem;
  DispatchModel? _selectedDispatch;
  final Set<String> _expandedOrders = {};
  Map<String, String> _orderProductNames = {};
  List<OrderModel> _allOrders = [];
  List<ItemMasterModel> _itemMasters = [];
  List<ItemRequirementModel> _itemRequirements = [];

  bool _challanGenerated = false;
  bool _logisticsSubmitted = false;
  bool _invoiceGenerated = false;

  final Set<String> _sessionGeneratedChallans = {};
  final Set<String> _sessionSubmittedLogistics = {};
  final Set<String> _sessionGeneratedInvoices = {};

  bool get _canAccessFullDispatch {
    final raw = ApiService.userRole ?? widget.userRole ?? 'admin';
    final role = raw.toLowerCase().trim();
    if (role == 'qc' || role == 'quality' || role == 'programmer' || role.contains('qc') || role.contains('programmer')) {
      return false;
    }
    return true;
  }

  final _transporterController = TextEditingController();
  final _vehicleController = TextEditingController();
  final _driverController = TextEditingController();
  final _contactController = TextEditingController();
  final _lrController = TextEditingController();
  final _destController = TextEditingController();
  final _expectedDateController = TextEditingController();
  final _modeController = TextEditingController();
  final _logisticsRemarksController = TextEditingController();

  // ── Invoice Settings (Editable) ────────────────────────────────────────────
  late final _invGstinController       = TextEditingController(text: _docSettings.companyGstin);
  late final _invAddressController     = TextEditingController(text: _docSettings.companyAddress);
  late final _invContactController     = TextEditingController(text: _docSettings.companyPhone);
  late final _invEmailController       = TextEditingController(text: _docSettings.companyEmail);
  late final _invWebsiteController     = TextEditingController(text: _docSettings.companyWebsite);
  late final _invStateController       = TextEditingController(text: _docSettings.companyState);
  final _invEwayController        = TextEditingController();
  final _invDispatchDocController = TextEditingController();
  final _invPlaceSupplyController = TextEditingController();
  final _invRevChargeController   = TextEditingController();
  late final _invBankNameController    = TextEditingController(text: _docSettings.bankName);
  late final _invBankAccController     = TextEditingController(text: _docSettings.bankAccountNo);
  late final _invBankBranchController  = TextEditingController(text: _docSettings.bankBranch);
  late final _invBankIfscController    = TextEditingController(text: _docSettings.bankIfsc);
  late final _invBankTypeController    = TextEditingController(text: _docSettings.bankAccountType);
  late final _invSignatoryController   = TextEditingController(text: _docSettings.signatoryName);
  late final _invJurisdictionController= TextEditingController();
  final _invCustGstinController   = TextEditingController();
  final _invCustStateController   = TextEditingController();
  final _invCustContactController = TextEditingController();
  final _invCustPinController     = TextEditingController();

  final _logisticsFormKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _transporterController.dispose();
    _vehicleController.dispose();
    _driverController.dispose();
    _contactController.dispose();
    _lrController.dispose();
    _destController.dispose();
    _expectedDateController.dispose();
    _modeController.dispose();
    _logisticsRemarksController.dispose();
    _invGstinController.dispose();
    _invAddressController.dispose();
    _invContactController.dispose();
    _invEmailController.dispose();
    _invWebsiteController.dispose();
    _invStateController.dispose();
    _invEwayController.dispose();
    _invDispatchDocController.dispose();
    _invPlaceSupplyController.dispose();
    _invRevChargeController.dispose();
    _invBankNameController.dispose();
    _invBankAccController.dispose();
    _invBankBranchController.dispose();
    _invBankIfscController.dispose();
    _invBankTypeController.dispose();
    _invSignatoryController.dispose();
    _invJurisdictionController.dispose();
    _invCustGstinController.dispose();
    _invCustStateController.dispose();
    _invCustContactController.dispose();
    _invCustPinController.dispose();
    super.dispose();
  }

  void _printHtml(String title, String htmlContent) {
    printHtmlDocument(title, htmlContent);
  }

  Future<void> _loadData() async {
    try {
      final orders = await OrderService.getOrders();
      final dispatches = await DispatchService.getDispatches();

      final Set<String> handedOverOrderIds = {};
      final Set<String> closedOrderIds = {};
      for (var d in dispatches) {
        if (d.status == 'challan_generated') {
          handedOverOrderIds.add(d.orderId);
        } else if (d.status == 'dispatched' || d.status == 'delivered' || d.status == 'Shipped' || d.status == 'Delivered') {
          closedOrderIds.add(d.orderId);
        }
      }

      final List<DispatchItemTarget> pending = [];
      for (var o in orders) {
        if (closedOrderIds.contains(o.orderId) || o.status == 'dispatched' || o.status == 'delivered') {
          continue;
        }

        // For QC / Programmer: once handed over to Admin/Manager, move it out of QC's pending list
        if (!_canAccessFullDispatch && (handedOverOrderIds.contains(o.orderId) || o.challanGenerated == true)) {
          continue;
        }

        if (o.items.isNotEmpty) {
          for (var item in o.items) {
            if (item.productionStatus == 'qc_passed') {
              pending.add(DispatchItemTarget(order: o, item: item));
            }
          }
        } else {
          if (o.currentStep == 20 || o.status == 'packing') {
            pending.add(DispatchItemTarget(order: o));
          }
        }
      }

      final Map<String, String> orderProductNames = {};
      for (var o in orders) {
        orderProductNames[o.orderId] = o.productName;
      }

      List<ItemMasterModel> masterList = [];
      List<ItemRequirementModel> reqList = [];
      try {
        masterList = await ItemMasterService.getItems();
      } catch (_) {}
      try {
        reqList = await ItemRequirementService.getItemRequirements();
      } catch (_) {}

      setState(() {
        _allOrders = orders;
        _pendingItems = pending;
        _completedDispatches = dispatches;
        _orderProductNames = orderProductNames;
        _itemMasters = masterList;
        _itemRequirements = reqList;
        _loading = false;
      });

      // Print debug logs to Chrome console
      print('=== Dispatch Pending Data Loaded ===');
      print('Total orders: ${orders.length}');
      for (var o in orders) {
        print('Order: ${o.orderId}, currentStep: ${o.currentStep}, status: ${o.status}');
        for (var item in o.items) {
          print('  - Item: ${item.name}, productionStatus: ${item.productionStatus}');
        }
      }
      print('Pending Dispatch count: ${pending.length}');

      if (pending.isNotEmpty &&
          (_selectedItem == null || !pending.any((t) => t.productName == _selectedItem!.productName && t.id == _selectedItem!.id))) {
        _selectItem(pending.first);
      } else if (pending.isEmpty) {
        setState(() => _selectedItem = null);
      }
    } catch (e) {
      print('Error loading dispatch data: $e');
      setState(() => _loading = false);
    }
  }

  String _getProductPhoto(String productName) {
    final cleanName = productName.replaceAll(RegExp(r'\s+Lot#\d+', caseSensitive: false), '').trim().toLowerCase();
    final req = _itemRequirements.firstWhere(
      (r) => r.itemName.trim().toLowerCase() == productName.trim().toLowerCase() ||
             r.itemName.trim().toLowerCase() == cleanName ||
             r.itemCode.trim().toLowerCase() == cleanName,
      orElse: () => const ItemRequirementModel(itemName: ''),
    );
    if (req.photo.isNotEmpty) return req.photo;
    if (req.photos.isNotEmpty) return req.photos.first;
    return '';
  }

  Widget _buildLogoWidget(String logoData, {double size = 110}) {
    try {
      String cleanBase64 = logoData;
      if (logoData.contains(',')) {
        cleanBase64 = logoData.split(',').last;
      }
      final bytes = base64Decode(cleanBase64);
      return Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => TextWidget(text: _docSettings.logoText, fontsize: 22, fontWeight: FontWeight.bold, color: pri),
      );
    } catch (_) {
      return TextWidget(text: _docSettings.logoText, fontsize: 22, fontWeight: FontWeight.bold, color: pri);
    }
  }

  Widget _buildSignatureWidget(String? sigData, {double height = 45}) {
    final fallbackSig = _docSettings.effectiveSignatoryName;

    if (sigData == null || sigData.isEmpty) {
      return TextWidget(
        text: fallbackSig,
        fontsize: 22,
        fontWeight: FontWeight.bold,
        fontStyle: FontStyle.italic,
        color: Colors.black87,
        textAlign: TextAlign.right,
      );
    }

    if (sigData.startsWith('data:image') || sigData.startsWith('http') || sigData.length > 100) {
      try {
        String cleanBase64 = sigData;
        if (sigData.contains(',')) {
          cleanBase64 = sigData.split(',').last;
        }
        final bytes = base64Decode(cleanBase64);
        return Container(
          alignment: Alignment.centerRight,
          child: Image.memory(
            bytes,
            height: height,
            alignment: Alignment.centerRight,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Align(
              alignment: Alignment.centerRight,
              child: TextWidget(
                text: fallbackSig,
                fontsize: 22,
                fontWeight: FontWeight.bold,
                fontStyle: FontStyle.italic,
                color: Colors.black87,
                textAlign: TextAlign.right,
              ),
            ),
          ),
        );
      } catch (_) {}
    }

    return Align(
      alignment: Alignment.centerRight,
      child: TextWidget(
        text: sigData,
        fontsize: 22,
        fontWeight: FontWeight.bold,
        fontStyle: FontStyle.italic,
        color: Colors.black87,
        textAlign: TextAlign.right,
      ),
    );
  }

  String _cleanItemName(String raw) {
    return raw.replaceAll(RegExp(r'\s*Lot\s*#?\s*\d+', caseSensitive: false), '').trim();
  }

  String _getMaterialForTarget(DispatchItemTarget target) {
    final item = target.item;
    final order = target.order;
    String mat = (item?.issuedMaterialName ?? order.issuedMaterialName ?? '').trim();
    String grade = (item?.materialRequired ?? '').trim();

    if (mat.isEmpty && grade.isEmpty) {
      final baseName = _cleanItemName(target.productName).toLowerCase();
      final masterMatch = _itemMasters.firstWhere(
        (m) => m.name.toLowerCase() == baseName || m.productName.toLowerCase() == baseName,
        orElse: () => const ItemMasterModel(name: ''),
      );
      if (masterMatch.name.isNotEmpty && masterMatch.grade.isNotEmpty) {
        grade = masterMatch.grade;
      }
      if (grade.isEmpty) {
        final reqMatch = _itemRequirements.firstWhere(
          (r) => r.itemName.toLowerCase() == baseName,
          orElse: () => const ItemRequirementModel(itemName: ''),
        );
        if (reqMatch.rawMaterials.isNotEmpty) {
          final rm = reqMatch.rawMaterials.first;
          mat = rm.materialName;
          if (rm.grade.isNotEmpty) grade = rm.grade;
        }
      }
    }

    if (mat.isNotEmpty && grade.isNotEmpty) {
      if (mat.toLowerCase().contains(grade.toLowerCase())) return mat;
      return '$mat ($grade)';
    }
    if (grade.isNotEmpty) return grade;
    if (mat.isNotEmpty) return mat;
    return '-';
  }

  String _getDrawingNoForTarget(DispatchItemTarget target) {
    final item = target.item;
    final baseName = _cleanItemName(target.productName).toLowerCase();
    final masterMatch = _itemMasters.firstWhere(
      (m) => m.name.toLowerCase() == baseName || m.productName.toLowerCase() == baseName,
      orElse: () => const ItemMasterModel(name: ''),
    );
    if (masterMatch.name.isNotEmpty && masterMatch.drawingNo.isNotEmpty) {
      return masterMatch.drawingNo;
    }
    if (item != null && (item.componentDocuments?.isNotEmpty == true)) {
      for (var doc in item.componentDocuments!) {
        final name = doc['name'] ?? '';
        if (name.isNotEmpty) {
          return name.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');
        }
      }
    }
    if (masterMatch.name.isNotEmpty && masterMatch.itemCode.isNotEmpty) {
      return masterMatch.itemCode;
    }
    if (item?.componentId?.isNotEmpty == true && item!.componentId != '—') {
      return item.componentId!;
    }
    final reqMatch = _itemRequirements.firstWhere(
      (r) => r.itemName.toLowerCase() == baseName,
      orElse: () => const ItemRequirementModel(itemName: ''),
    );
    if (reqMatch.itemCode.isNotEmpty) {
      return reqMatch.itemCode;
    }
    if (reqMatch.documents.isNotEmpty && reqMatch.documents.first.name.isNotEmpty) {
      return reqMatch.documents.first.name.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');
    }
    if (item?.programFileName?.isNotEmpty == true) {
      return item!.programFileName!.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');
    }
    return '-';
  }

  String _getRemarkForTarget(DispatchItemTarget target) {
    final mainProduct = target.order.productName.trim().isNotEmpty
        ? target.order.productName.trim()
        : (target.item?.productName?.trim() ?? '');

    if (mainProduct.isNotEmpty) {
      return mainProduct;
    }
    final compName = target.productName.trim();
    if (compName.isNotEmpty) return compName;
    return target.order.remarks?.trim().isNotEmpty == true ? target.order.remarks! : '-';
  }

  String _getMaterialForOrder(OrderModel? order, String productName) {
    if (order == null) return '-';
    final item = order.items.isNotEmpty
        ? order.items.firstWhere(
            (i) => i.name == productName,
            orElse: () => order.items.first,
          )
        : null;
    String mat = (item?.issuedMaterialName ?? order.issuedMaterialName ?? '').trim();
    String grade = (item?.materialRequired ?? '').trim();

    if (mat.isEmpty && grade.isEmpty) {
      final baseName = _cleanItemName(productName).toLowerCase();
      final masterMatch = _itemMasters.firstWhere(
        (m) => m.name.toLowerCase() == baseName || m.productName.toLowerCase() == baseName,
        orElse: () => const ItemMasterModel(name: ''),
      );
      if (masterMatch.name.isNotEmpty && masterMatch.grade.isNotEmpty) {
        grade = masterMatch.grade;
      }
    }

    if (mat.isNotEmpty && grade.isNotEmpty) {
      if (mat.toLowerCase().contains(grade.toLowerCase())) return mat;
      return '$mat ($grade)';
    }
    if (grade.isNotEmpty) return grade;
    if (mat.isNotEmpty) return mat;
    return '-';
  }

  String _getDrawingNoForOrder(OrderModel? order, String productName) {
    if (order == null) return '-';
    final item = order.items.isNotEmpty
        ? order.items.firstWhere(
            (i) => i.name == productName,
            orElse: () => order.items.first,
          )
        : null;
    if (item != null && (item.componentDocuments?.isNotEmpty == true)) {
      return item.componentDocuments!.first['name']?.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '') ?? '-';
    }
    if (item?.componentId?.isNotEmpty == true && item!.componentId != '—') {
      return item.componentId!;
    }
    final baseName = _cleanItemName(productName).toLowerCase();
    final masterMatch = _itemMasters.firstWhere(
      (m) => m.name.toLowerCase() == baseName || m.productName.toLowerCase() == baseName,
      orElse: () => const ItemMasterModel(name: ''),
    );
    if (masterMatch.name.isNotEmpty && masterMatch.drawingNo.isNotEmpty) {
      return masterMatch.drawingNo;
    }
    if (masterMatch.name.isNotEmpty && masterMatch.itemCode.isNotEmpty) {
      return masterMatch.itemCode;
    }
    return '-';
  }

  String _getRemarkForOrder(OrderModel? order, String productName) {
    if (order == null) return '-';
    final mainProduct = order.productName.trim();

    if (mainProduct.isNotEmpty) {
      return mainProduct;
    }
    return order.remarks?.trim().isNotEmpty == true ? order.remarks! : '-';
  }

  void _selectItem(DispatchItemTarget target) {
    setState(() {
      _selectedItem = target;
      _expandedOrders.add(target.order.orderId);
      
      final itemId = target.item != null ? '${target.order.orderId}_${target.item!.name}' : null;
      
      final hasExistingChallan = target.order.challanGenerated == true ||
          _completedDispatches.any((d) => d.orderId == target.order.orderId && d.challanNo.isNotEmpty && d.challanNo != '—');

      _challanGenerated = hasExistingChallan || (itemId != null ? _sessionGeneratedChallans.contains(itemId) : false);
      _logisticsSubmitted = itemId != null ? _sessionSubmittedLogistics.contains(itemId) : target.order.logisticsSubmitted;
      _invoiceGenerated = itemId != null ? _sessionGeneratedInvoices.contains(itemId) : false;

      _lrController.text = target.order.lrNumber ?? '';
      _modeController.text = target.order.transportMode ?? '';
      _expectedDateController.text = target.order.expectedDeliveryDate ?? '';
      _logisticsRemarksController.text = target.order.logisticsRemarks ?? '';
      
      _destController.text = target.order.customerAddress ?? '';
    });
  }  Future<void> _handoverChallanToAdmin() async {
    if (_selectedItem == null) return;
    setState(() => _submitting = true);

    final target = _selectedItem!;
    final order = target.order;
    final orderId = order.orderId;

    _sessionGeneratedChallans.add(target.id);
    if (target.item != null) {
      _sessionGeneratedChallans.add('${target.order.orderId}_${target.item!.name}');
    }
    _challanGenerated = true;

    await OrderService.updateDispatchProgress(orderId: orderId, challanGenerated: true);

    final existingDispatch = _completedDispatches.where((d) => d.orderId == orderId).firstOrNull;
    if (existingDispatch == null) {
      final dispatch = DispatchModel(
        dispatchId: '',
        orderId: orderId,
        vehicleNo: 'Pending Admin/Manager Logistics',
        driverName: 'Pending Admin/Manager Logistics',
        driverContact: 'Pending',
        dispatchDate: DateTime.now(),
        destination: order.customerName,
        challanNo: DispatchService.generateChallanNumberForOrder(orderId),
        invoiceNo: 'Pending Invoice',
        status: 'challan_generated',
      );
      await DispatchService.createDispatch(dispatch);
    }

    await _loadData();

    setState(() => _submitting = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✓ Delivery Challan generated & handed over to Admin/Manager for final dispatch!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _closeOrder() async {
    if (_selectedItem == null) return;
    setState(() => _submitting = true);

    final target = _selectedItem!;
    final order = target.order;
    final orderId = order.orderId;
    final challan = _lrController.text.trim();
    final vehicle = _vehicleController.text.trim();
    final driver = _driverController.text.trim();
    final contact = _contactController.text.trim();
    final dest = _destController.text.trim();
    final invoice = '${_docSettings.invoicePrefix}${DateTime.now().millisecondsSinceEpoch.toString().substring(10)}';

    // Provide defaults for empty fields since forms are optional now
    final finalChallan = challan.isEmpty ? 'N/A' : challan;
    final finalVehicle = vehicle.isEmpty ? 'N/A' : vehicle;
    final finalDriver = driver.isEmpty ? 'N/A' : driver;
    final finalContact = contact.isEmpty ? 'N/A' : contact;
    final finalDest = dest.isEmpty ? 'N/A' : dest;

    final autoDispatchId = DispatchService.generateDispatchId(orderId);
    final autoChallan = DispatchService.generateChallanNumberForOrder(orderId);

    final dispatch = DispatchModel(
      dispatchId: '', // Let backend auto-generate to avoid duplicates
      orderId: orderId,
      vehicleNo: finalVehicle,
      driverName: finalDriver,
      driverContact: finalContact,
      dispatchDate: DateTime.now(),
      destination: finalDest,
      challanNo: challan.isEmpty || challan == 'N/A' ? '' : challan, // Let backend auto-generate
      invoiceNo: invoice,
      status: 'dispatched',
    );

    await DispatchService.createDispatch(dispatch);

    if (target.item != null) {
      final mutableItems = List<OrderItemModel>.from(order.items);
      final itemIndex = mutableItems.indexWhere((i) => i.name == target.item!.name);
      if (itemIndex != -1) {
        final updatedItem = target.item!.copyWith(
          productionStatus: 'dispatched',
        );
        mutableItems[itemIndex] = updatedItem;
        final updatedOrder = order.copyWith(items: mutableItems);
        await OrderService.updateOrder(updatedOrder);
      }

      final allDispatched = mutableItems.every((i) => i.productionStatus == 'dispatched');

      await OrderService.updateOrderPlanningDetails(
        orderId: orderId,
        step: allDispatched ? 24 : 20,
        status: allDispatched ? 'closed' : 'packing',
        machine: order.assignedMachine ?? '',
        operator: order.assignedOperator ?? '',
        startDate: order.targetStartDate ?? '',
        endDate: order.targetEndDate ?? '',
      );
    } else {
      await OrderService.updateOrderStep(orderId, 24, 'closed');
    }

    setState(() => _submitting = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: 'Order $orderId completed and closed successfully!',
            fontsize: bodySmall,
            fontWeight: semiBold,
            color: Colors.white,
          ),
          backgroundColor: success,
        ),
      );
      _loadData();
      setState(() => _currentSubTab = 1);
    }
  }

  void _showChallanPreview() {
    if (_selectedItem == null) return;
    final target = _selectedItem!;

    final baseChallan = _docSettings.challanPrefix;
    if (_lrController.text.isEmpty ||
        _lrController.text == 'LR-120/TH/26-27' ||
        _lrController.text.contains('056') ||
        _lrController.text.contains('ORDER-') ||
        _lrController.text.contains('Lot')) {
      _lrController.text = baseChallan;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: priBg,
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextWidget(text: 'Delivery Challan Preview', fontsize: titleMedium, fontWeight: bold, color: priText),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        content: SizedBox(
          width: 780,
          child: SingleChildScrollView(
            child: Column(
              children: [
                _buildPrintableChallan(target),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _challanGenerated = true;
                if (target.item != null) _sessionGeneratedChallans.add('${target.order.orderId}_${target.item!.name}');
              });
              OrderService.updateDispatchProgress(orderId: target.id, challanGenerated: true);

              // GENERATE HTML AND PRINT
              final now = DateTime.now();
              final h = now.hour;
              final ampm = h >= 12 ? 'PM' : 'AM';
              final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
              final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${h12.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} $ampm';
              final material = _getMaterialForTarget(target);
              final drawingNo = _getDrawingNoForTarget(target);
              final remark = _getRemarkForTarget(target);
              final challanHtml = """
                <div style="border: 2px solid #000; padding: 30px; max-width: 700px; margin: 0 auto; background: #fff; box-sizing: border-box;">
                  <div style="text-align: center; margin-bottom: 25px;">
                    <span style="border: 2px solid #000; padding: 8px 24px; font-weight: bold; font-size: 18px; letter-spacing: 1px;">DELIVERY CHALLAN</span>
                  </div>
                  <table style="width: 100%; border-collapse: collapse; margin-bottom: 15px; font-size: 13px;">
                    <tr>
                      <td style="font-weight: bold;">Challan No: ${_lrController.text}</td>
                      <td style="text-align: right; font-weight: bold;">Challan Date: $dateStr</td>
                    </tr>
                  </table>
                  <hr style="border: 1px solid #000; margin-bottom: 15px;" />
                  <div style="font-weight: bold; margin-bottom: 5px; font-size: 13px;">To,</div>
                  <div style="font-weight: bold; font-size: 14px; margin-bottom: 3px;">${target.customerName.toUpperCase()}</div>
                  <div style="margin-bottom: 5px; font-size: 12px; line-height: 1.4;">${_destController.text}</div>
                  <div style="margin-bottom: 25px; font-size: 12px; font-weight: bold;">GSTIN: ${target.order.customerGSTIN?.isNotEmpty == true ? target.order.customerGSTIN! : 'N/A'}</div>
                  
                  <table style="width: 100%; border-collapse: collapse; border: 1px solid #000; font-size: 11px;" border="1">
                    <thead>
                      <tr style="background: #e5e7eb;">
                        <th colspan="6" style="padding: 6px; text-align: center; font-size: 11px; font-weight: bold; letter-spacing: 0.5px;">Details</th>
                      </tr>
                      <tr style="font-weight: bold; background: #f9f9f9;">
                        <th style="padding: 6px; text-align: center; width: 35px;">S No.</th>
                        <th style="padding: 6px; text-align: left;">Item Name</th>
                        <th style="padding: 6px; text-align: left;">Material</th>
                        <th style="padding: 6px; text-align: center;">Drawing No.</th>
                        <th style="padding: 6px; text-align: center; width: 45px;">Quantity</th>
                        <th style="padding: 6px; text-align: left;">Remark</th>
                      </tr>
                    </thead>
                    <tbody>
                      <tr>
                        <td style="padding: 6px; text-align: center;">1</td>
                        <td style="padding: 6px; font-weight: bold;">${target.productName}</td>
                        <td style="padding: 6px;">$material</td>
                        <td style="padding: 6px; text-align: center;">$drawingNo</td>
                        <td style="padding: 6px; text-align: center; font-weight: bold;">${target.quantity}</td>
                        <td style="padding: 6px;">$remark</td>
                      </tr>
                    </tbody>
                  </table>
                  
                  <p style="text-align: center; font-weight: bold; margin-top: 25px; font-size: 13px; letter-spacing: 0.5px;">Thank You For Your Business!</p>
                  
                  <table style="width: 100%; margin-top: 50px; font-size: 12px; line-height: 1.5;">
                    <tr>
                      <td style="vertical-align: bottom;">
                        <div style="font-weight: bold; font-size: 13px;">FROM : ${_docSettings.companyName}</div>
                        <div style="font-weight: bold;">${_docSettings.companyPhone}</div>
                        <div style="font-weight: bold; margin-top: 12px;">Our Company Address:</div>
                        <div style="font-size: 11px;">${_docSettings.companyAddress}</div>
                        <div style="font-size: 11px; font-weight: bold;">GST: ${_docSettings.companyGstin}</div>
                      </td>
                      <td style="text-align: right; vertical-align: bottom; width: 220px;">
                        <div style="margin-bottom: 25px;">For ${_docSettings.companyName}</div>
                        <div style="font-weight: bold; font-family: 'Courier New', Courier, monospace; font-size: 22px; color: #5c3e35; letter-spacing: 1px;">${_docSettings.signatoryName}</div>
                        <div style="border-top: 1px dashed #000; width: 150px; display: inline-block; margin-top: 5px;"></div>
                        <div style="font-weight: bold; font-size: 11px; margin-top: 5px;">${_docSettings.signatoryTitle}</div>
                      </td>
                    </tr>
                  </table>
                </div>
              """;
              _printHtml('Delivery Challan', challanHtml);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: pri,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.print_rounded, color: Colors.white, size: 16),
            label: TextWidget(text: 'Approve & Print Challan', fontsize: bodySmall, fontWeight: bold, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Future<void> _showLogisticsForm() async {
    if (_selectedItem == null) return;

    final customers = await CustomerService.getCustomers();
    CustomerModel? customer;
    try {
      customer = customers.firstWhere((c) => c.name == _selectedItem!.order.customerName);
    } catch (_) {}

    if (customer != null && customer.address?.isNotEmpty == true) {
      _destController.text = customer.address!;
    } else {
      _destController.text = _selectedItem!.order.customerAddress ?? '';
    }

    final baseChallan = _docSettings.challanPrefix;
    if (_lrController.text.isEmpty ||
        _lrController.text == 'LR-120/TH/26-27' ||
        _lrController.text.contains('056') ||
        _lrController.text.contains('ORDER-') ||
        _lrController.text.contains('Lot')) {
      _lrController.text = baseChallan;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: priBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: TextWidget(text: 'Logistics Setup Form', fontsize: titleMedium, fontWeight: bold, color: priText),
        content: SizedBox(
          width: 550,
          child: Form(
            key: _logisticsFormKey,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildField(
                          label: 'Transporter Name',
                          child: InputTextField(
                            controller: _transporterController,
                            enabled: true,
                            hintText: 'e.g. Techno Transport',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildField(
                          label: 'Vehicle Number',
                          child: InputTextField(
                            controller: _vehicleController,
                            enabled: true,
                            hintText: 'e.g. MH-12-AB-1234',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildField(
                          label: 'Driver Name',
                          child: InputTextField(
                            controller: _driverController,
                            enabled: true,
                            hintText: 'e.g. Suresh Kumar',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildField(
                          label: 'Driver Contact',
                          child: InputTextField(
                            controller: _contactController,
                            enabled: true,
                            hintText: 'e.g. +91 9876543210',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildField(
                          label: 'LR / AWB Number',
                          child: InputTextField(
                            controller: _lrController,
                            enabled: true,
                            hintText: 'e.g. LR-120/TH/26-27',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildField(
                          label: 'Transport Mode',
                          child: InputTextField(
                            controller: _modeController,
                            enabled: true,
                            hintText: 'e.g. Road Transport',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildField(
                          label: 'Expected Delivery Date',
                          child: InputTextField(
                            controller: _expectedDateController,
                            enabled: true,
                            readOnly: true,
                            isOnTapEnable: true,
                            hintText: 'DD/MM/YYYY',
                            onTap: () async {
                              final date = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                _expectedDateController.text = "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildField(
                          label: 'Remarks',
                          child: InputTextField(
                            controller: _logisticsRemarksController,
                            enabled: true,
                            hintText: 'e.g. Urgent Delivery',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildField(
                    label: 'Delivery Address',
                    child: InputTextField(
                      controller: _destController,
                      enabled: true,
                      maxLines: 3,
                      hintText: 'Enter Delivery Destination Address',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: TextWidget(text: 'Cancel', fontsize: bodySmall, fontWeight: bold, color: secText),
          ),
          ElevatedButton(
            onPressed: () {
              // Validation removed
              Navigator.pop(context);
              
              OrderService.updateDispatchProgress(
                orderId: _selectedItem!.id,
                logisticsSubmitted: true,
                lrNumber: _lrController.text,
                transportMode: _modeController.text,
                expectedDeliveryDate: _expectedDateController.text,
                logisticsRemarks: _logisticsRemarksController.text,
              );
              
              _showLogisticsSlip().then((_) {
                _transporterController.clear();
                _vehicleController.clear();
                _driverController.clear();
                _contactController.clear();
                _lrController.clear();
                _modeController.clear();
                _expectedDateController.clear();
                _logisticsRemarksController.clear();
                _destController.clear();
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: success,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: TextWidget(text: 'Save & View Slip', fontsize: bodySmall, fontWeight: bold, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Future<void> _showLogisticsSlip() async {
    if (_selectedItem == null) return;
    final target = _selectedItem!;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: priBg,
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextWidget(text: 'Logistics Handover Document', fontsize: titleMedium, fontWeight: bold, color: priText),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
            ),
          ],
        ),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: _buildPrintableLogisticsSlip(target),
          ),
        ),
        actions: [
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _logisticsSubmitted = true;
                if (target.item != null) _sessionSubmittedLogistics.add('${target.order.orderId}_${target.item!.name}');
              });

              // GENERATE LOGISTICS HTML AND PRINT
              final logisticsHtml = """
                <div style="border: 2px solid #000; padding: 25px; max-width: 600px; margin: 0 auto; background: #fff; box-sizing: border-box; font-size: 13px; line-height: 1.6;">
                  <center>
                    <div style="border: 2px solid #000; display: inline-block; padding: 8px 16px; font-weight: bold; margin-bottom: 25px; font-size: 15px; background: #f2f2f2;">
                      LOGISTICS GATE PASS & LR COPY
                    </div>
                  </center>
                  <table style="width: 100%; border-collapse: collapse; margin-bottom: 20px;">
                    <tr><td style="font-weight: bold; width: 180px;">Transporter:</td><td>${_transporterController.text}</td></tr>
                    <tr><td style="font-weight: bold;">Vehicle Number:</td><td>${_vehicleController.text}</td></tr>
                    <tr><td style="font-weight: bold;">Driver Name (Contact):</td><td>${_driverController.text} (${_contactController.text})</td></tr>
                    <tr><td style="font-weight: bold;">LR / AWB Number:</td><td>${_lrController.text}</td></tr>
                    <tr><td style="font-weight: bold;">Dispatch Mode:</td><td>${_modeController.text}</td></tr>
                    <tr><td style="font-weight: bold;">Delivery Address:</td><td>${_destController.text}</td></tr>
                    <tr><td style="font-weight: bold;">Expected Date:</td><td>${_expectedDateController.text}</td></tr>
                    <tr><td style="font-weight: bold;">Remarks:</td><td>${_logisticsRemarksController.text}</td></tr>
                  </table>
                  <hr style="border: 1px dashed #000; margin: 25px 0;" />
                  <table style="width: 100%; margin-top: 40px; font-weight: bold;">
                    <tr>
                      <td>Security Checkoff Sign</td>
                      <td style="text-align: right;">Driver Sign / Thumb</td>
                    </tr>
                  </table>
                </div>
              """;
              _printHtml('Logistics Handover Document', logisticsHtml);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: pri,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.print_rounded, color: Colors.white, size: 16),
            label: TextWidget(text: 'Print Logistics Slip', fontsize: bodySmall, fontWeight: bold, color: Colors.white),
          ),
        ],
      ),
    );
  }

  void _showInvoicePreview() {
    if (_selectedItem == null) return;
    final target = _selectedItem!;

    // Load latest global configurations from settings service
    _invGstinController.text = _docSettings.companyGstin;
    _invAddressController.text = _docSettings.companyAddress;
    _invContactController.text = _docSettings.companyPhone;
    _invEmailController.text = _docSettings.companyEmail;
    _invWebsiteController.text = _docSettings.companyWebsite;
    _invStateController.text = _docSettings.companyState;
    _invBankNameController.text = _docSettings.bankName;
    _invBankAccController.text = _docSettings.bankAccountNo;
    _invBankBranchController.text = _docSettings.bankBranch;
    _invBankIfscController.text = _docSettings.bankIfsc;
    _invBankTypeController.text = _docSettings.bankAccountType;
    _invSignatoryController.text = _docSettings.signatoryName;

    // Load customer billing info
    _invCustGstinController.text = target.order.customerGSTIN ?? '';
    _invCustContactController.text = target.order.customerMobile ?? '';
    // Basic state extraction from address or leave blank for user to edit
    final address = target.order.customerAddress ?? '';
    _invCustStateController.text = address.contains('(M.P.)') || address.toLowerCase().contains('madhya pradesh') ? 'Madhya Pradesh' : '';
    // Basic PIN code extraction
    final pinMatch = RegExp(r'\b\d{6}\b').firstMatch(address);
    _invCustPinController.text = pinMatch != null ? pinMatch.group(0)! : '';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Container(
          width: 950,
          decoration: BoxDecoration(
            color: priBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Dark brand green title bar ───────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: pri,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const TextWidget(
                      text: 'Tax Invoice Preview',
                      fontsize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // ── Scrollable invoice content ────────────────────────────
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: _buildPrintableInvoice(target),
                ),
              ),

              // ── Action buttons ────────────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: priBg,
                  border: Border(top: BorderSide(color: Colors.grey.shade200)),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Cancel
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.grey.shade400),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      child: TextWidget(text: 'Cancel', fontsize: bodySmall, fontWeight: bold, color: secText),
                    ),

                    Row(
                      children: [
                        // Download PDF (opens print window)
                        OutlinedButton.icon(
                          onPressed: () {
                            final qty = target.quantity;
                            final rate = target.item?.rate ?? 300.0;
                            final amt = qty * rate;
                            final gst = amt * 0.18;
                            final total = amt + gst;
                            final invoiceNo = '${_docSettings.invoicePrefix}${target.id}';
                            final now = DateTime.now();
                            final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
                            final customerName = target.customerName.toUpperCase();
                            final destination = _destController.text;
                            final productName = target.productName;
                            final rateStr = rate.toStringAsFixed(2);
                            final amtStr = amt.toStringAsFixed(2);
                            final gstStr = gst.toStringAsFixed(2);
                            final totalStr = total.toStringAsFixed(2);
                            final amountInWords = _numberToWords(total);
                            final prodPhoto = _getProductPhoto(productName);
                            final invoiceHtml = _buildInvoiceHtml(invoiceNo: invoiceNo, dateStr: dateStr, customerName: customerName, destination: destination, productName: productName, qty: qty, rateStr: rateStr, amtStr: amtStr, gstStr: gstStr, totalStr: totalStr, amountInWords: amountInWords, productPhoto: prodPhoto);
                            _printHtml('Tax Invoice', invoiceHtml);
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: pri),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          ),
                          icon: Icon(Icons.download_rounded, color: pri, size: 16),
                          label: TextWidget(text: 'Download PDF', fontsize: bodySmall, fontWeight: bold, color: pri),
                        ),
                        const SizedBox(width: 12),
                        // Approve & Print Invoice
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            setState(() {
                              _invoiceGenerated = true;
                              if (target.item != null) _sessionGeneratedInvoices.add('${target.order.orderId}_${target.item!.name}');
                            });
                            final qty = target.quantity;
                            final rate = target.item?.rate ?? 300.0;
                            final amt = qty * rate;
                            final gst = amt * 0.18;
                            final total = amt + gst;
                            final invoiceNo = '${_docSettings.invoicePrefix}${target.id}';
                            final now = DateTime.now();
                            final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
                            final customerName = target.customerName.toUpperCase();
                            final destination = _destController.text;
                            final productName = target.productName;
                            final rateStr = rate.toStringAsFixed(2);
                            final amtStr = amt.toStringAsFixed(2);
                            final gstStr = gst.toStringAsFixed(2);
                            final totalStr = total.toStringAsFixed(2);
                            final amountInWords = _numberToWords(total);
                            final prodPhoto = _getProductPhoto(productName);
                            final invoiceHtml = _buildInvoiceHtml(invoiceNo: invoiceNo, dateStr: dateStr, customerName: customerName, destination: destination, productName: productName, qty: qty, rateStr: rateStr, amtStr: amtStr, gstStr: gstStr, totalStr: totalStr, amountInWords: amountInWords, productPhoto: prodPhoto);
                            _printHtml('Tax Invoice', invoiceHtml);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: pri,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          ),
                          icon: const Icon(Icons.print_rounded, color: Colors.white, size: 16),
                          label: TextWidget(text: 'Approve & Print Invoice', fontsize: bodySmall, fontWeight: bold, color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  String _buildInvoiceHtml({
    required String invoiceNo,
    required String dateStr,
    required String customerName,
    required String destination,
    required String productName,
    required int qty,
    required String rateStr,
    required String amtStr,
    required String gstStr,
    required String totalStr,
    required String amountInWords,
    String? productPhoto,
    String? custGstin,
    String? custState,
    String? custContact,
    String? custPin,
    String? inTransporter,
    String? inVehicleNo,
    String? inLrNo,
    String? inDispatchDoc,
    String? inEwayBill,
    String? inPlaceSupply,
    String? inRevCharge,
  }) {
    final orderNo        = invoiceNo.replaceFirst(_docSettings.invoicePrefix, 'ORD-2026-');
    final taxableValue   = amtStr;
    // ── editable settings from controllers ────────────────────────────────
    final gstin          = _invGstinController.text;
    final address        = _invAddressController.text;
    final phone          = _invContactController.text;
    final email          = _invEmailController.text;
    final website        = _invWebsiteController.text;
    final state          = _invStateController.text;
    String _val(String? v) => v == null || v.trim().isEmpty ? '-' : v.trim();

    final eWayBill       = _val(inEwayBill ?? _invEwayController.text);
    final dispatchDoc    = _val(inDispatchDoc ?? _invDispatchDocController.text);
    final placeSupply    = _val(inPlaceSupply ?? _invPlaceSupplyController.text);
    final revCharge      = _val(inRevCharge ?? _invRevChargeController.text);
    final bankName       = _invBankNameController.text;
    final bankAcc        = _invBankAccController.text;
    final bankBranch     = _invBankBranchController.text;
    final bankIfsc       = _invBankIfscController.text;
    final bankType       = _invBankTypeController.text;
    final signatory      = _invSignatoryController.text;
    final jurisdiction   = _invJurisdictionController.text;
    final termsHtml      = _docSettings.termsAndConditions
        .split('\n')
        .map((t) => '        &#8226; ${t.replaceFirst(RegExp(r"^[•\-\*]\s*"), "")}<br>')
        .join('\n');
    final finalCustGstin      = _val(custGstin ?? _invCustGstinController.text);
    final finalCustState      = _val(custState ?? _invCustStateController.text);
    final finalCustContact    = _val(custContact ?? _invCustContactController.text);
    final finalCustPin        = _val(custPin ?? _invCustPinController.text);
    final transporter    = _val(inTransporter ?? _transporterController.text);
    final vehicleNo      = _val(inVehicleNo ?? _vehicleController.text);
    final lrNo           = _val(inLrNo ?? _lrController.text);

    final sigHtml = _docSettings.signatureData.isNotEmpty
        ? '<img src="${_docSettings.signatureData}" style="max-height: 48px; max-width: 140px; display: block; margin-left: auto; margin-right: 0; margin-top: 6px; margin-bottom: 6px; object-fit: contain;" />'
        : "<div style='font-size:24px; font-weight:bold; font-style:italic; font-family: Georgia, serif; margin:14px 0 4px; text-align:right;'>$signatory</div>";

    final prodImgHtml = productPhoto != null && productPhoto.isNotEmpty
        ? "<div style='margin-left:10px;'><img src='$productPhoto' style='max-height: 48px; max-width: 48px; border-radius: 4px; object-fit: cover; border: 1px solid #ddd;' /></div>"
        : "";

    return """
<!DOCTYPE html><html><head><meta charset='UTF-8'>
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { font-family: Arial, sans-serif; font-size: 11px; color: #111; background: #fff; }
  .outer { border: 2px solid #000; max-width: 800px; margin: 20px auto; }
  .hdr { display: flex; align-items: center; justify-content: space-between; padding: 12px 16px; border-bottom: 1px solid #000; }
  .logo-wrap { display: flex; align-items: center; gap: 10px; }
  .logo-circle { width: 52px; height: 52px; border: 3px solid #0E4D34; border-radius: 50%; display: flex; align-items: center; justify-content: center; font-size: 26px; font-weight: bold; color: #0E4D34; flex-shrink: 0; }
  .co-name { font-size: 20px; font-weight: bold; color: #0E4D34; letter-spacing: 0.5px; }
  .co-sub { font-size: 9px; color: #555; margin-top: 2px; }
  .title { font-size: 22px; font-weight: bold; color: #111; text-align: center; flex: 1; }
  .inv-meta { font-size: 10px; line-height: 1.7; }
  .inv-meta td:first-child { font-weight: bold; padding-right: 6px; white-space: nowrap; }
  .two-col { display: flex; border-bottom: 1px solid #000; }
  .two-col > div { flex: 1; padding: 10px 14px; }
  .two-col > div:first-child { border-right: 1px solid #000; }
  .sec-label { background: #F4EBDE; color: #111; font-weight: bold; font-size: 10px; padding: 4px 8px; margin: -10px -14px 8px -14px; }
  .cust-name { font-size: 13px; font-weight: bold; margin: 4px 0; }
  .info-row { font-size: 10px; line-height: 1.7; }
  .info-row td:first-child { font-weight: bold; min-width: 65px; }
  table.items { width: 100%; border-collapse: collapse; font-size: 10px; }
  table.items th { background: #F4EBDE; color: #111; padding: 7px 8px; font-weight: bold; border: 1px solid #111; }
  table.items td { padding: 7px 8px; border: 1px solid #ccc; vertical-align: top; }
  table.items tr:nth-child(even) td { background: #F7FBF9; }
  .summary-row td { border: 1px solid #ccc; padding: 5px 8px; font-size: 10px; }
  .grand-total { background: #F4EBDE !important; color: #111; font-weight: bold; font-size: 12px; }
  .footer-strip { background: #F4EBDE; color: #111; text-align: center; padding: 5px; font-size: 10px; font-weight: bold; border-top: 1px solid #000; }
  .computer-note { text-align: center; font-size: 9px; color: #555; padding: 4px; border-top: 1px solid #eee; }
</style></head><body>
<div class='outer'>

  <!-- Header -->
  <div class='hdr'>
    <div class='logo-wrap'>
      ${_docSettings.logoData.isNotEmpty ? "<img src='${_docSettings.logoData}' style='max-height: 48px; max-width: 60px; object-fit: contain; margin-right: 8px;' />" : "<div class='logo-circle'>${_docSettings.logoText}</div>"}
      <div>
        <div class='co-name'>${_docSettings.companyName.toUpperCase()}</div>
        <div class='co-sub'>Precision | Performance | Perfection</div>
      </div>
    </div>
    <div class='title'>TAX INVOICE</div>
    <table class='inv-meta'>
      <tr><td>Invoice No. :</td><td>$invoiceNo</td></tr>
      <tr><td>Invoice Date :</td><td>$dateStr</td></tr>
      <tr><td>Order No. :</td><td>$orderNo</td></tr>
    </table>
  </div>

  <!-- Bill To | Supplier -->
  <div class='two-col'>
    <div>
      <div class='sec-label'>BILL TO</div>
      <div class='cust-name'>$customerName</div>
      <div style='font-size:10px; line-height:1.6;'>$destination - $finalCustPin, India</div>
      <table class='info-row' style='margin-top:6px;'>
        <tr><td>GSTIN</td><td>: $finalCustGstin</td></tr>
        <tr><td>State</td><td>: $finalCustState</td></tr>
        <tr><td>Contact</td><td>: $finalCustContact</td></tr>
      </table>
    </div>
    <div>
      <div class='sec-label'>SUPPLIER (FROM)</div>
      <div class='cust-name'>Techno Hands</div>
      <div style='font-size:10px; line-height:1.6;'>$address</div>
      <table class='info-row' style='margin-top:6px;'>
        <tr><td>GSTIN</td><td>: $gstin</td></tr>
        <tr><td>State</td><td>: $state</td></tr>
        <tr><td>Contact</td><td>: $phone</td></tr>
        <tr><td>Email</td><td>: $email</td></tr>
        <tr><td>Website</td><td>: $website</td></tr>
      </table>
    </div>
  </div>

  <!-- Ship To | Invoice Details -->
  <div class='two-col' style='border-bottom: 1px solid #000;'>
    <div>
      <div class='sec-label'>SHIP TO</div>
      <div class='cust-name'>$customerName</div>
      <div style='font-size:10px; line-height:1.6;'>$destination - $finalCustPin, India</div>
      <table class='info-row' style='margin-top:6px;'>
        <tr><td>GSTIN</td><td>: $finalCustGstin</td></tr>
        <tr><td>State</td><td>: $finalCustState</td></tr>
        <tr><td>Contact</td><td>: $finalCustContact</td></tr>
      </table>
    </div>
    <div>
      <div class='sec-label'>INVOICE DETAILS</div>
      <table class='info-row' style='margin-top:6px;'>
        <tr><td>Dispatch Doc No.</td><td>: $dispatchDoc</td></tr>
        <tr><td>Dispatch Date</td><td>: $dateStr</td></tr>
        <tr><td>Transporter</td><td>: $transporter</td></tr>
        <tr><td>Vehicle No.</td><td>: $vehicleNo</td></tr>
        <tr><td>LR No. / AWB No.</td><td>: $lrNo</td></tr>
        <tr><td>E-Way Bill No.</td><td>: $eWayBill</td></tr>
        <tr><td>Place of Supply</td><td>: $placeSupply</td></tr>
        <tr><td>Reverse Charge</td><td>: $revCharge</td></tr>
      </table>
    </div>
  </div>

  <!-- Items Table -->
  <table class='items'>
    <thead>
      <tr>
        <th style='width:32px;'>S. No.</th>
        <th style='text-align:left;'>Description of Goods</th>
        <th style='width:80px;'>HSN / SAC</th>
        <th style='width:90px;'>Qty</th>
        <th style='width:90px;'>Rate (INR)</th>
        <th style='width:100px;'>Amount (INR)</th>
      </tr>
    </thead>
    <tbody>
      <tr>
        <td style='text-align:center;'>1</td>
        <td><strong>$productName</strong></td>
        <td style='text-align:center;'>73079190</td>
        <td style='text-align:center;'>$qty PCS</td>
        <td style='text-align:right;'>&#8377;$rateStr</td>
        <td style='text-align:right;'><strong>&#8377;$amtStr</strong></td>
      </tr>
      <tr><td colspan='5' style='text-align:right; border-top: 1px solid #ccc; font-weight:bold;'>Output IGST @ 18%</td><td style='text-align:right;'>&#8377;$gstStr</td></tr>
      <tr><td colspan='5' style='text-align:right; font-weight:bold; background:#F7FBF9;'>Total</td><td style='text-align:right; font-weight:bold;'>&#8377;$totalStr</td></tr>
    </tbody>
  </table>

  <!-- Amount in Words + Tax Summary -->
  <div style='display:flex; border-top:1px solid #000; border-bottom:1px solid #000;'>
    <div style='flex:1.2; padding:12px 14px; border-right:1px solid #ccc;'>
      <div style='font-size:10px; font-weight:bold; margin-bottom:4px;'>Amount in words</div>
      <div style='font-size:11px; font-style:italic;'>INR $amountInWords</div>
    </div>
    <div style='flex:1; padding:0;'>
      <table style='width:100%; border-collapse:collapse; font-size:10px;'>
        <tr><td style='padding:6px 10px; border-bottom:1px solid #eee;'>Taxable Value</td><td style='padding:6px 10px; text-align:right; border-bottom:1px solid #eee; font-weight:bold;'>&#8377;$taxableValue</td></tr>
        <tr><td style='padding:6px 10px; border-bottom:1px solid #eee;'>IGST @ 18%</td><td style='padding:6px 10px; text-align:right; border-bottom:1px solid #eee; font-weight:bold;'>&#8377;$gstStr</td></tr>
        <tr><td style='padding:6px 10px; border-bottom:1px solid #eee;'>Total IGST Amount</td><td style='padding:6px 10px; text-align:right; border-bottom:1px solid #eee; font-weight:bold;'>&#8377;$gstStr</td></tr>
        <tr class='grand-total'><td style='padding:8px 10px;'>Grand Total</td><td style='padding:8px 10px; text-align:right; font-size:13px;'>&#8377;$totalStr</td></tr>
      </table>
    </div>
  </div>

  <!-- Footer -->
  <div style='display:flex; padding:12px 14px; gap:20px; border-bottom:1px solid #000;'>
    <div style='flex:1;'>
      <div style='font-weight:bold; font-size:10px; margin-bottom:6px;'>TERMS &amp; CONDITIONS</div>
      <div style='font-size:9px; line-height:1.7; color:#333;'>
$termsHtml
      </div>
    </div>
    <div style='flex:1; display:flex; justify-content:space-between; align-items:flex-start;'>
      <div>
        <div style='font-weight:bold; font-size:10px; margin-bottom:6px;'>COMPANY'S BANK DETAILS</div>
        <table style='font-size:9px; line-height:1.7;'>
          <tr><td style='min-width:70px;'>Bank Name</td><td>: $bankName</td></tr>
          <tr><td>A/C No.</td><td>: $bankAcc</td></tr>
          <tr><td>Branch</td><td>: $bankBranch</td></tr>
          <tr><td>IFSC Code</td><td>: $bankIfsc</td></tr>
          <tr><td>Type of A/C</td><td>: $bankType</td></tr>
        </table>
      </div>
      $prodImgHtml
    </div>
    <div style='flex:1; text-align:right; display:flex; flex-direction:column; align-items:flex-end; justify-content:space-between;'>
      <div style='font-weight:bold; font-size:10px; margin-bottom:8px; text-align:right; width:100%;'>For Techno Hands</div>
      <div style='width:100%; display:flex; justify-content:flex-end;'>$sigHtml</div>
      <div style='text-align:right; width:100%;'>
        <div style='border-top:1px solid #000; width:160px; margin-left:auto; margin-top:4px;'></div>
        <div style='font-size:9px; color:#555; margin-top:4px; text-align:right;'>Authorized Signatory</div>
      </div>
    </div>
  </div>

  <div class='footer-strip'>$jurisdiction</div>
  <div class='computer-note'>This is a Computer Generated Invoice</div>
</div>
</body></html>
    """;
  }


  Widget _buildPrintableChallan(DispatchItemTarget target) {
    final now = DateTime.now();
    final h = now.hour;
    final ampm = h >= 12 ? 'PM' : 'AM';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${h12.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} $ampm';
    final qty = target.quantity;
    final material = _getMaterialForTarget(target);
    final drawingNo = _getDrawingNoForTarget(target);
    final remark = _getRemarkForTarget(target);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8F5),
        border: Border.all(color: Colors.brown.withOpacity(0.4), width: 1.5),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(2, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black87, width: 1.5),
              ),
              child: const TextWidget(text: 'DELIVERY CHALLAN', fontsize: 14, fontWeight: bold, color: Colors.black87),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(text: 'Challan No: ${_lrController.text}', fontsize: 11, fontWeight: bold, color: Colors.black87),
              TextWidget(text: 'Challan Date: $dateStr', fontsize: 11, fontWeight: bold, color: Colors.black87),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.black54),
          const SizedBox(height: 12),
          const TextWidget(text: 'To,', fontsize: 11, fontWeight: bold, color: Colors.black87),
          const SizedBox(height: 4),
          TextWidget(text: target.customerName.toUpperCase(), fontsize: 12, fontWeight: bold, color: Colors.black87),
          TextWidget(text: _destController.text, fontsize: 10, color: Colors.black87),
          TextWidget(text: 'GSTIN: ${target.order.customerGSTIN?.isNotEmpty == true ? target.order.customerGSTIN! : 'N/A'}', fontsize: 10, color: Colors.black87),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: const BoxDecoration(
              color: Color(0xFFE5E7EB),
              border: Border(
                top: BorderSide(color: Colors.black87),
                left: BorderSide(color: Colors.black87),
                right: BorderSide(color: Colors.black87),
              ),
            ),
            child: const Center(
              child: TextWidget(text: 'Details', fontsize: 10, fontWeight: bold, color: Colors.black87),
            ),
          ),
          Table(
            border: TableBorder.all(color: Colors.black87),
            columnWidths: const {
              0: FlexColumnWidth(0.8), // S No.
              1: FlexColumnWidth(2.8), // Item Name
              2: FlexColumnWidth(2.2), // Material
              3: FlexColumnWidth(1.8), // Drawing No.
              4: FlexColumnWidth(1.2), // Quantity
              5: FlexColumnWidth(2.8), // Remark
            },
            children: [
              const TableRow(
                decoration: BoxDecoration(color: Color(0xFFF2F2F2)),
                children: [
                  Padding(padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: Center(child: TextWidget(text: 'S No.', fontsize: 9, fontWeight: bold, color: Colors.black87))),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6), child: TextWidget(text: 'Item Name', fontsize: 9, fontWeight: bold, color: Colors.black87)),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6), child: TextWidget(text: 'Material', fontsize: 9, fontWeight: bold, color: Colors.black87)),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: Center(child: TextWidget(text: 'Drawing No.', fontsize: 9, fontWeight: bold, color: Colors.black87))),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: Center(child: TextWidget(text: 'Quantity', fontsize: 9, fontWeight: bold, color: Colors.black87))),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6), child: TextWidget(text: 'Remark', fontsize: 9, fontWeight: bold, color: Colors.black87)),
                ],
              ),
              TableRow(
                children: [
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: Center(child: TextWidget(text: '1', fontsize: 9, color: Colors.black87))),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6), child: TextWidget(text: target.productName, fontsize: 9, fontWeight: bold, color: Colors.black87)),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6), child: TextWidget(text: material, fontsize: 9, color: Colors.black87)),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: Center(child: TextWidget(text: drawingNo, fontsize: 9, color: Colors.black87))),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: Center(child: TextWidget(text: '$qty', fontsize: 9, fontWeight: bold, color: Colors.black87))),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6), child: TextWidget(text: remark, fontsize: 9, color: Colors.black87)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Center(child: TextWidget(text: 'Thank You For Your Business!', fontsize: 10, fontWeight: bold, color: Colors.black87)),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(text: 'FROM : ${_docSettings.companyName.toUpperCase()}', fontsize: 10, fontWeight: bold, color: Colors.black87),
                  TextWidget(text: 'Phone: ${_docSettings.companyPhone}', fontsize: 9, color: Colors.black87),
                  const SizedBox(height: 12),
                  const TextWidget(text: 'Our Company Address:', fontsize: 9, fontWeight: bold, color: Colors.black87),
                  TextWidget(text: _docSettings.companyAddress, fontsize: 8, color: Colors.black87),
                  TextWidget(text: 'GST: ${_docSettings.companyGstin}', fontsize: 8, color: Colors.black87),
                ],
              ),
              Column(
                children: [
                  TextWidget(text: 'For ${_docSettings.companyName}', fontsize: 9, color: Colors.black87),
                  const SizedBox(height: 12),
                  TextWidget(text: _docSettings.signatoryName, fontsize: 14, fontWeight: bold, color: Colors.brown.shade800),
                  const SizedBox(height: 4),
                  TextWidget(text: _docSettings.signatoryTitle, fontsize: 9, fontWeight: bold, color: Colors.black54),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPrintableLogisticsSlip(DispatchItemTarget target) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8F5),
        border: Border.all(color: Colors.brown.withOpacity(0.4), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(border: Border.all(color: Colors.black87)),
              child: const TextWidget(text: 'LOGISTICS GATE PASS & LR COPY', fontsize: 12, fontWeight: bold),
            ),
          ),
          const SizedBox(height: 20),
          _buildDocRow('Transporter:', _transporterController.text),
          _buildDocRow('Vehicle Number:', _vehicleController.text),
          _buildDocRow('Driver Name (Contact):', '${_driverController.text} (${_contactController.text})'),
          _buildDocRow('LR / AWB Number:', _lrController.text),
          _buildDocRow('Dispatch Mode:', _modeController.text),
          _buildDocRow('Delivery Address:', _destController.text),
          _buildDocRow('Expected Date:', _expectedDateController.text),
          _buildDocRow('Remarks:', _logisticsRemarksController.text),
          const SizedBox(height: 24),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(text: 'Security Signoff', fontsize: 10, fontWeight: bold),
              TextWidget(text: 'Driver Signature', fontsize: 10, fontWeight: bold),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showInvoiceSettingsDialog(BuildContext ctx) async {
    final blueColor = pri;

    Widget _field(String label, TextEditingController ctrl, {int maxLines = 1}) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: pri)),
          const SizedBox(height: 4),
          TextField(
            controller: ctrl,
            maxLines: maxLines,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: Colors.grey.shade300)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: blueColor, width: 1.5)),
              filled: true,
              fillColor: Colors.white,
            ),
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );

    await showDialog(
      context: ctx,
      builder: (context) => StatefulBuilder(
        builder: (context, setSt) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 30),
          child: Container(
            width: 720,
            constraints: const BoxConstraints(maxHeight: 680),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                // Title bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  decoration: BoxDecoration(
                    color: blueColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.edit_note_rounded, color: Colors.white, size: 20),
                          SizedBox(width: 8),
                          Text('Edit Invoice Details', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(context)),
                    ],
                  ),
                ),
                // Scrollable content: 3 sections
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Column 1: Company Info
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(color: blueColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                                child: Text('🏢  Company Info', style: TextStyle(fontWeight: FontWeight.bold, color: blueColor, fontSize: 12)),
                              ),
                              _field('Company GSTIN', _invGstinController),
                              _field('Company Address', _invAddressController, maxLines: 2),
                              _field('Contact / Phone', _invContactController),
                              _field('Email', _invEmailController),
                              _field('Website', _invWebsiteController),
                              _field('State (Code)', _invStateController),
                              _field('Authorized Signatory', _invSignatoryController),
                              _field('Jurisdiction Strip Text', _invJurisdictionController),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Column 2: Customer & Invoice Details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(color: blueColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                                child: Text('📄  Customer & Invoice', style: TextStyle(fontWeight: FontWeight.bold, color: blueColor, fontSize: 12)),
                              ),
                              _field('Customer GSTIN', _invCustGstinController),
                              _field('Customer State (Code)', _invCustStateController),
                              _field('Customer Contact', _invCustContactController),
                              _field('Customer PIN Code', _invCustPinController),
                              _field('Dispatch Doc No.', _invDispatchDocController),
                              _field('E-Way Bill No.', _invEwayController),
                              _field('Place of Supply', _invPlaceSupplyController),
                              _field('Reverse Charge', _invRevChargeController),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Column 3: Bank Details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(color: blueColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                                child: Text('🏦  Bank Details', style: TextStyle(fontWeight: FontWeight.bold, color: blueColor, fontSize: 12)),
                              ),
                              _field('Bank Name', _invBankNameController),
                              _field('Account Number', _invBankAccController),
                              _field('Branch', _invBankBranchController),
                              _field('IFSC Code', _invBankIfscController),
                              _field('Account Type', _invBankTypeController),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Footer buttons
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Colors.grey.shade200)),
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Changes apply immediately to the invoice preview.', style: TextStyle(fontSize: 10, color: Colors.black54)),
                      ElevatedButton.icon(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: blueColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        ),
                        icon: const Icon(Icons.check_rounded, color: Colors.white, size: 16),
                        label: const Text('Apply Changes', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Notify outer state to rebuild with new values
    setState(() {});
  }

  Widget _buildPrintableInvoice(DispatchItemTarget target) {
    final qty = target.quantity;
    final rate = target.item?.rate ?? 300.0;
    final amt = qty * rate;
    final gst = amt * 0.18;
    final total = amt + gst;
    final now = DateTime.now();
    final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final blueColor = pri;
    final invoiceNo = '${_docSettings.invoicePrefix}${target.id}';
    final orderNo = 'ORD-2026-${target.id}';
    final amountInWords = _numberToWords(total);

    // ── editable invoice settings ──────────────────────────────────────────
    final invGstin      = _invGstinController.text;
    final invAddress    = _invAddressController.text;
    final invPhone      = _invContactController.text;
    final invEmail      = _invEmailController.text;
    final invWebsite    = _invWebsiteController.text;
    final invState      = _invStateController.text;
    final invEway       = _invEwayController.text;
    final invDispDoc    = _invDispatchDocController.text;
    final invPlaceSup   = _invPlaceSupplyController.text;
    final invRevCharge  = _invRevChargeController.text;
    final invBankName   = _invBankNameController.text;
    final invBankAcc    = _invBankAccController.text;
    final invBankBranch = _invBankBranchController.text;
    final invBankIfsc   = _invBankIfscController.text;
    final invBankType   = _invBankTypeController.text;
    final invSignatory  = _invSignatoryController.text;
    final custGstin     = _invCustGstinController.text;
    final custState     = _invCustStateController.text;
    final custContact   = _invCustContactController.text;
    final custPin       = _invCustPinController.text;

    String _val(String? v) => v == null || v.trim().isEmpty ? '-' : v.trim();

    Widget _cell(String text, {bool bold = false, TextAlign align = TextAlign.left, Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: TextWidget(text: text, fontsize: 8.5, fontWeight: bold ? FontWeight.bold : FontWeight.normal, textAlign: align, color: color ?? Colors.black87),
    );

    Widget _infoRow(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 90, child: TextWidget(text: label, fontsize: 8.5, fontWeight: FontWeight.bold, color: Colors.black87)),
          TextWidget(text: ': ', fontsize: 8.5, color: Colors.black54),
          TextWidget(text: value, fontsize: 8.5, color: Colors.black87),
        ],
      ),
    );

    Widget _sectionHeader(String title) => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      color: const Color(0xFFF4EBDE),
      child: TextWidget(text: title, fontsize: 9, fontWeight: FontWeight.bold, color: Colors.black87),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.black87, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header ───────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.black87))),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 50, height: 50,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: blueColor, width: 2)),
                  alignment: Alignment.center,
                  child: _docSettings.logoData.isNotEmpty
                      ? ClipOval(child: _buildLogoWidget(_docSettings.logoData, size: 80))
                      : TextWidget(text: _docSettings.logoText, fontsize: 26, fontWeight: FontWeight.bold, color: blueColor),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(text: _docSettings.companyName.toUpperCase(), fontsize: 18, fontWeight: FontWeight.bold, color: blueColor),
                    const TextWidget(text: 'Precision | Performance | Perfection', fontsize: 8, color: Colors.black54),
                  ],
                ),
                const Spacer(),
                const TextWidget(text: 'TAX INVOICE', fontsize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRow('Invoice No.', invoiceNo),
                    _infoRow('Invoice Date', dateStr),
                    _infoRow('Order No.', orderNo),
                  ],
                ),
              ],
            ),
          ),

          // ── Bill To | Supplier ────────────────────────────────────
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionHeader('BILL TO'),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(text: target.customerName.toUpperCase(), fontsize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
                            const SizedBox(height: 3),
                            TextWidget(text: '${_destController.text} - $custPin, India', fontsize: 8.5, color: Colors.black87),
                            const SizedBox(height: 6),
                            _infoRow('GSTIN', _val(custGstin)),
                            _infoRow('State', _val(custState)),
                            _infoRow('Contact', _val(custContact)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, color: Colors.black87),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionHeader('SUPPLIER (FROM)'),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const TextWidget(text: 'Techno Hands', fontsize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
                            const SizedBox(height: 3),
                            TextWidget(text: invAddress, fontsize: 8.5, color: Colors.black87),
                            const SizedBox(height: 6),
                            _infoRow('GSTIN', invGstin),
                            _infoRow('State', invState),
                            _infoRow('Contact', invPhone),
                            _infoRow('Email', invEmail),
                            _infoRow('Website', invWebsite),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: Colors.black87),

          // ── Ship To | Invoice Details ─────────────────────────────────────
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionHeader('SHIP TO'),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(text: target.customerName.toUpperCase(), fontsize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
                            const SizedBox(height: 3),
                            TextWidget(text: '${_destController.text} - $custPin, India', fontsize: 8.5, color: Colors.black87),
                            const SizedBox(height: 6),
                            _infoRow('GSTIN', _val(custGstin)),
                            _infoRow('State', _val(custState)),
                            _infoRow('Contact', _val(custContact)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, color: Colors.black87),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionHeader('INVOICE DETAILS'),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _infoRow('Dispatch Doc No.', _val(invDispDoc)),
                            _infoRow('Dispatch Date', dateStr),
                            _infoRow('Transporter', _val(_transporterController.text)),
                            _infoRow('Vehicle No.', _val(_vehicleController.text)),
                            _infoRow('LR No. / AWB No.', _val(_lrController.text)),
                            _infoRow('E-Way Bill No.', _val(invEway)),
                            _infoRow('Place of Supply', _val(invPlaceSup)),
                            _infoRow('Reverse Charge', _val(invRevCharge)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: Colors.black87),

          // ── Items Table ───────────────────────────────────────────────────
          Table(
            border: TableBorder.all(color: Colors.black54, width: 0.5),
            columnWidths: const {
              0: FixedColumnWidth(32),
              1: FlexColumnWidth(3),
              2: FixedColumnWidth(70),
              3: FixedColumnWidth(80),
              4: FixedColumnWidth(80),
              5: FixedColumnWidth(90),
            },
            children: [
              // Header
              TableRow(
                decoration: const BoxDecoration(color: Color(0xFFF4EBDE)),
                children: [
                  _cell('#', bold: true, align: TextAlign.center, color: Colors.black),
                  _cell('Description of Goods', bold: true, color: Colors.black),
                  _cell('HSN / SAC', bold: true, align: TextAlign.center, color: Colors.black),
                  _cell('Qty', bold: true, align: TextAlign.center, color: Colors.black),
                  _cell('Rate (INR)', bold: true, align: TextAlign.right, color: Colors.black),
                  _cell('Amount (INR)', bold: true, align: TextAlign.right, color: Colors.black),
                ],
              ),
              // Item Row
              TableRow(
                children: [
                  _cell('1', align: TextAlign.center),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(text: target.productName, fontsize: 8.5, fontWeight: FontWeight.bold, color: Colors.black87),
                      ],
                    ),
                  ),
                  _cell('73079190', align: TextAlign.center),
                  _cell('$qty PCS', align: TextAlign.center),
                  _cell('₹${rate.toStringAsFixed(2)}', align: TextAlign.right),
                  _cell('₹${amt.toStringAsFixed(2)}', bold: true, align: TextAlign.right),
                ],
              ),
              // IGST row
              TableRow(
                decoration: const BoxDecoration(color: Color(0xFFF5F5F5)),
                children: [
                  _cell(''),
                  _cell(''),
                  _cell(''),
                  _cell(''),
                  _cell('Output IGST @ 18%', bold: true, align: TextAlign.right),
                  _cell('₹${gst.toStringAsFixed(2)}', align: TextAlign.right),
                ],
              ),
              // Total row
              TableRow(
                decoration: const BoxDecoration(color: Color(0xFFEEEEEE)),
                children: [
                  _cell(''),
                  _cell(''),
                  _cell(''),
                  _cell(''),
                  _cell('Total', bold: true, align: TextAlign.right),
                  _cell('₹${total.toStringAsFixed(2)}', bold: true, align: TextAlign.right),
                ],
              ),
            ],
          ),

          // ── Amount in Words + Tax Summary ─────────────────────────────────
          Container(
            decoration: const BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: Colors.black87))),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 5,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TextWidget(text: 'Amount in words', fontsize: 9, fontWeight: FontWeight.bold, color: Colors.black87),
                          const SizedBox(height: 4),
                          TextWidget(text: 'INR $amountInWords', fontsize: 10, fontStyle: FontStyle.italic, color: Colors.black87),
                        ],
                      ),
                    ),
                  ),
                  Container(width: 1, color: Colors.black54),
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: [
                        _buildSummaryRow('Taxable Value', '₹${amt.toStringAsFixed(2)}'),
                        _buildSummaryRow('IGST @ 18%', '₹${gst.toStringAsFixed(2)}'),
                        _buildSummaryRow('Total IGST Amount', '₹${gst.toStringAsFixed(2)}'),
                        _buildSummaryRow('Grand Total', '₹${total.toStringAsFixed(2)}', isGrand: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Footer: T&C | Bank | Signatory ───────────────────────────────
          Container(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.black87))),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TextWidget(text: 'TERMS & CONDITIONS', fontsize: 8.5, fontWeight: FontWeight.bold, color: Colors.black87),
                          const SizedBox(height: 6),
                          ..._docSettings.termsAndConditions.split('\n').map((term) => Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: TextWidget(text: term, fontsize: 7.5, color: Colors.black87),
                          )),
                        ],
                      ),
                    ),
                  ),
                  Container(width: 1, color: Colors.grey.shade300),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const TextWidget(text: "COMPANY'S BANK DETAILS", fontsize: 8.5, fontWeight: FontWeight.bold, color: Colors.black87),
                                const SizedBox(height: 6),
                                TextWidget(text: 'Bank Name  : $invBankName', fontsize: 7.5, color: Colors.black87),
                                TextWidget(text: 'A/C No.       : $invBankAcc', fontsize: 7.5, color: Colors.black87),
                                TextWidget(text: 'Branch        : $invBankBranch', fontsize: 7.5, color: Colors.black87),
                                TextWidget(text: 'IFSC Code  : $invBankIfsc', fontsize: 7.5, color: Colors.black87),
                                TextWidget(text: 'Type of A/C : $invBankType', fontsize: 7.5, color: Colors.black87),
                              ],
                            ),
                          ),
                          if (_getProductPhoto(target.productName).isNotEmpty)
                            Container(
                              width: 44,
                              height: 44,
                              margin: const EdgeInsets.only(left: 6),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: Image.network(
                                  _getProductPhoto(target.productName),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Container(width: 1, color: Colors.grey.shade300),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextWidget(text: 'For ${_docSettings.companyName}', fontsize: 9, fontWeight: FontWeight.bold, color: Colors.black87),
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: _docSettings.signatureData.isNotEmpty
                                  ? _buildSignatureWidget(_docSettings.signatureData, height: 45)
                                  : TextWidget(
                                      text: invSignatory,
                                      fontsize: 22,
                                      fontWeight: FontWeight.bold,
                                      fontStyle: FontStyle.italic,
                                      color: Colors.black87,
                                    ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Container(width: 140, height: 1, color: Colors.black87),
                                  const SizedBox(height: 3),
                                  TextWidget(text: _docSettings.signatoryTitle, fontsize: 8, color: Colors.black54),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Bottom Strip ──────────────────────────────────────────────────
          Container(
            color: const Color(0xFFF4EBDE),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Center(
              child: TextWidget(text: _invJurisdictionController.text, fontsize: 9, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
          ),
          Container(
            color: Colors.grey.shade50,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: const Center(
              child: TextWidget(text: 'This is a Computer Generated Invoice', fontsize: 8, color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isGrand = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isGrand ? const Color(0xFFF4EBDE) : Colors.transparent,
        border: Border(
          bottom: isGrand ? BorderSide.none : const BorderSide(color: Color(0xFFEEEEEE)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextWidget(
            text: label,
            fontsize: 9,
            fontWeight: isGrand ? FontWeight.bold : FontWeight.normal,
            color: isGrand ? Colors.black : Colors.black54,
          ),
          TextWidget(
            text: value,
            fontsize: 9,
            fontWeight: FontWeight.bold,
            color: isGrand ? Colors.black : Colors.black87,
          ),
        ],
      ),
    );
  }

  Widget _buildDocRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 150, child: TextWidget(text: label, fontsize: 10, fontWeight: bold, color: Colors.black87)),
          Expanded(child: TextWidget(text: value, fontsize: 10, color: Colors.black87)),
        ],
      ),
    );
  }

  Widget _buildField({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(text: label, fontsize: 11, fontWeight: bold, color: secText),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);
    return Stack(
      children: [
        AppShell(
          pageTitle: 'Dispatch Logistics',
          userName: ApiService.username ?? widget.userName ?? '',
          userRole: ApiService.userRole ?? widget.userRole ?? '',
          selectedIndex: 8,
          hideBackButton: true,
          child: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 12 : 20,
                isMobile ? 12 : 20,
                isMobile ? 12 : 20,
                isMobile ? 60 : 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isMobile) ...[
                    Container(
                      decoration: BoxDecoration(
                        color: borderColor.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(4),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildSubTabButton(
                              label: 'Pending Dispatch',
                              count: _pendingItems.length,
                              isActive: _currentSubTab == 0,
                              onTap: () => setState(() => _currentSubTab = 0),
                              badgeColor: error,
                            ),
                            const SizedBox(width: 8),
                            _buildSubTabButton(
                              label: 'Completed Dispatches',
                              count: _completedDispatches.length,
                              isActive: _currentSubTab == 1,
                              onTap: () => setState(() => _currentSubTab = 1),
                              badgeColor: success,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  InputTextField(
                    hintText: 'Search by Order ID, Customer, or Product...',
                    prefixIcon: Icons.search,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val.toLowerCase();
                      });
                    },
                  ),
                  const SizedBox(height: 24),
                  if (isMobile)
                    _buildCompletedTab()
                  else ...[
                    if (_currentSubTab == 0) _buildPendingTab(),
                    if (_currentSubTab == 1) _buildCompletedTab(),
                  ],
                ],
              ),
            ),
        ),
        if (_submitting)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.55),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 20, offset: Offset(0, 6)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 44,
                        height: 44,
                        child: CircularProgressIndicator(strokeWidth: 3.5),
                      ),
                      const SizedBox(height: 20),
                      TextWidget(
                        text: 'Processing Dispatch...',
                        fontsize: bodyMedium,
                        fontWeight: bold,
                        color: priText,
                      ),
                      const SizedBox(height: 6),
                      TextWidget(
                        text: 'Please wait while documents and records are being processed.',
                        fontsize: bodySmall,
                        color: secText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSubTabButton({
    required String label,
    required int count,
    required bool isActive,
    required VoidCallback onTap,
    required Color badgeColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? priBg : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isActive ? const [BoxShadow(color: shadowColor, blurRadius: 4)] : [],
        ),
        child: Row(
          children: [
            TextWidget(
              text: label,
              fontsize: bodySmall,
              fontWeight: bold,
              color: isActive ? pri : secText,
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextWidget(text: '$count', fontsize: 10, fontWeight: bold, color: badgeColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingTab() {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    final leftWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(text: 'Ready for Dispatch', fontsize: titleMedium, fontWeight: bold, color: priText),
        const SizedBox(height: 4),
        if (isMobile)
          TextWidget(text: 'Tap an order to open Dispatch Cockpit.', fontsize: bodySmall, color: secText),
        const SizedBox(height: 16),
        if (_pendingItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            width: double.infinity,
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.local_shipping_rounded, size: 40, color: success.withOpacity(0.4)),
                  const SizedBox(height: 12),
                  TextWidget(text: 'All orders dispatched!', fontsize: bodyMedium, fontWeight: semiBold, color: secText),
                  const SizedBox(height: 4),
                  TextWidget(text: 'Check "Completed Dispatches" for history.', fontsize: bodySmall, color: secText),
                ],
              ),
            ),
          )
        else (() {
          final filteredPending = _searchQuery.isEmpty 
            ? _pendingItems 
            : _pendingItems.where((item) => 
                item.id.toLowerCase().contains(_searchQuery) ||
                item.customerName.toLowerCase().contains(_searchQuery) ||
                item.productName.toLowerCase().contains(_searchQuery) ||
                item.order.productName.toLowerCase().contains(_searchQuery)
              ).toList();

          if (filteredPending.isEmpty) {
            return Container(
              padding: const EdgeInsets.all(32),
              width: double.infinity,
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Center(
                child: TextWidget(
                  text: _searchQuery.isNotEmpty ? 'No pending dispatches match your search.' : 'All orders dispatched!',
                  fontsize: bodyMedium, 
                  fontWeight: semiBold, 
                  color: secText
                ),
              ),
            );
          }

          // Group filteredPending by orderId
          final Map<String, List<DispatchItemTarget>> groupedPending = {};
          for (var item in filteredPending) {
            groupedPending.putIfAbsent(item.id, () => []).add(item);
          }
          final List<String> pendingOrderIds = groupedPending.keys.toList();

          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: pendingOrderIds.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, idx) {
              final orderId = pendingOrderIds[idx];
              final targets = groupedPending[orderId]!;
              final firstTarget = targets.first;
              final isExpanded = _expandedOrders.contains(orderId);

              return Container(
                decoration: BoxDecoration(
                  color: priBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    // Accordion Header Card
                    InkWell(
                      onTap: () {
                        setState(() {
                          if (isExpanded) {
                            _expandedOrders.remove(orderId);
                          } else {
                            _expandedOrders.add(orderId);
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextWidget(text: '$orderId - ${firstTarget.order.productName}', fontsize: bodyMedium, fontWeight: bold, color: pri),
                                  const SizedBox(height: 4),
                                  TextWidget(text: firstTarget.customerName, fontsize: bodySmall, color: secText, maxline: 1, oflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: success.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: TextWidget(text: '${targets.length} Items Ready', fontsize: 9, fontWeight: bold, color: success),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                  color: secText,
                                  size: 20,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    // Accordion Body (Sub-list of products)
                    if (isExpanded) ...[
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: targets.length,
                        itemBuilder: (context, itemIdx) {
                          final target = targets[itemIdx];
                          final isSelected = _selectedItem?.id == target.id && _selectedItem?.productName == target.productName;

                          return InkWell(
                            onTap: () {
                              if (isMobile) {
                                _showPendingDispatchDialog(target);
                              } else {
                                _selectItem(target);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              decoration: BoxDecoration(
                                color: isSelected ? pri.withOpacity(0.08) : Colors.transparent,
                                border: Border(
                                  left: BorderSide(
                                    color: isSelected ? pri : Colors.transparent,
                                    width: 3.5,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: TextWidget(
                                      text: target.productName,
                                      fontsize: bodySmall,
                                      fontWeight: isSelected ? bold : medium,
                                      color: isSelected ? priText : secText,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      TextWidget(
                                        text: '${target.quantity} units',
                                        fontsize: bodySmall,
                                        fontWeight: semiBold,
                                        color: isSelected ? priText : secText,
                                      ),
                                      if (isMobile) ...[
                                        const SizedBox(width: 8),
                                        Icon(Icons.chevron_right_rounded, color: pri, size: 18),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              );
            },
          );
        })(),
      ],
    );

    final rightWidget = _selectedItem == null
        ? Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: TextWidget(text: 'Select an order to enter dispatch logistics.', fontsize: bodyMedium, color: secText),
            ),
          )
        : Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextWidget(text: 'Dispatch: ${_selectedItem!.id} - ${_selectedItem!.order.productName}', fontsize: titleMedium, fontWeight: bold, color: priText),
                const SizedBox(height: 4),
                TextWidget(
                  text: '${_selectedItem!.productName}  •  ${_selectedItem!.customerName}  •  ${_selectedItem!.quantity} units',
                  fontsize: bodySmall,
                  color: secText,
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 20),
                _buildCockpitStepCard(
                  stepNo: 'Step 1',
                  title: 'Generate Delivery Challan',
                  description: 'Generates official delivery slips matching Techno Hands templates for customer delivery signature.',
                  statusText: _challanGenerated ? '✓ Challan Generated' : 'Pending Generation',
                  isSuccess: _challanGenerated,
                  isActive: true,
                  buttonLabel: 'Generate & Preview Challan',
                  onTap: _showChallanPreview,
                ),
                if (!_canAccessFullDispatch && _challanGenerated) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: (!_submitting) ? _handoverChallanToAdmin : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: success,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                      label: TextWidget(
                        text: 'HANDOVER TO ADMIN / MANAGER FOR DISPATCH',
                        fontsize: bodyMedium,
                        fontWeight: bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
                if (_canAccessFullDispatch) ...[
                  const SizedBox(height: 16),
                  _buildCockpitStepCard(
                    stepNo: 'Step 2',
                    title: 'Enter Logistics Details',
                    description: 'Input vehicle numbers, drivers, LR consignment codes, transporter signatures, and delivery addresses.',
                    statusText: _logisticsSubmitted ? '✓ Logistics Saved' : 'Pending Input',
                    isSuccess: _logisticsSubmitted,
                    isActive: true,
                    buttonLabel: 'Enter Logistics Details',
                    onTap: _showLogisticsForm,
                  ),
                  const SizedBox(height: 16),
                  _buildCockpitStepCard(
                    stepNo: 'Step 3',
                    title: 'Generate Tax Invoice',
                    description: 'Generate commercial bill of materials including GST tax breakdowns and billing particulars.',
                    statusText: _invoiceGenerated ? '✓ Invoice Generated' : 'Pending Generation',
                    isSuccess: _invoiceGenerated,
                    isActive: true, // Always active since the flow is optional
                    buttonLabel: 'Generate Tax Invoice',
                    onTap: _showInvoicePreview,
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: (!_submitting) ? _closeOrder : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: success,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 20),
                      label: TextWidget(
                        text: 'CLOSE & FINALIZE DISPATCH',
                        fontsize: bodyMedium,
                        fontWeight: bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );

    if (isMobile) {
      return leftWidget;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: leftWidget),
        const SizedBox(width: 24),
        Expanded(flex: 3, child: rightWidget),
      ],
    );
  }

  void _showPendingDispatchDialog(DispatchItemTarget target) {
    _selectItem(target);
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return Dialog(
              backgroundColor: priBg,
              insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600, maxHeight: 720),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top header bar with close icon
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                      decoration: BoxDecoration(
                        color: pri.withOpacity(0.06),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                        border: Border(bottom: BorderSide(color: borderColor)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.local_shipping_rounded, color: pri, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextWidget(
                              text: 'Dispatch Cockpit',
                              fontsize: bodyMedium,
                              fontWeight: bold,
                              color: priText,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            color: secText,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                    // Scrollable Cockpit body
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(
                              text: '${target.id} - ${target.order.productName}',
                              fontsize: titleMedium,
                              fontWeight: bold,
                              color: priText,
                            ),
                            const SizedBox(height: 4),
                            TextWidget(
                              text: '${target.productName}  •  ${target.customerName}  •  ${target.quantity} units',
                              fontsize: bodySmall,
                              color: secText,
                            ),
                            const SizedBox(height: 16),
                            const Divider(),
                            const SizedBox(height: 16),
                            _buildCockpitStepCard(
                              stepNo: 'Step 1',
                              title: 'Generate Delivery Challan',
                              description: 'Generates official delivery slips matching Techno Hands templates.',
                              statusText: _challanGenerated ? '✓ Challan Generated' : 'Pending Generation',
                              isSuccess: _challanGenerated,
                              isActive: true,
                              buttonLabel: 'Generate & Preview Challan',
                              onTap: () {
                                _showChallanPreview();
                                setDialogState(() {});
                              },
                            ),
                            if (!_canAccessFullDispatch && _challanGenerated) ...[
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton.icon(
                                  onPressed: (!_submitting) ? () async {
                                    Navigator.pop(ctx);
                                    await _handoverChallanToAdmin();
                                  } : null,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: success,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                                  label: TextWidget(
                                    text: 'HANDOVER TO ADMIN / MANAGER FOR DISPATCH',
                                    fontsize: bodyMedium,
                                    fontWeight: bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                            if (_canAccessFullDispatch) ...[
                              const SizedBox(height: 14),
                              _buildCockpitStepCard(
                                stepNo: 'Step 2',
                                title: 'Enter Logistics Details',
                                description: 'Input vehicle numbers, drivers, LR consignment codes, and delivery addresses.',
                                statusText: _logisticsSubmitted ? '✓ Logistics Saved' : 'Pending Input',
                                isSuccess: _logisticsSubmitted,
                                isActive: true,
                                buttonLabel: 'Enter Logistics Details',
                                onTap: () {
                                  _showLogisticsForm();
                                  setDialogState(() {});
                                },
                              ),
                              const SizedBox(height: 14),
                              _buildCockpitStepCard(
                                stepNo: 'Step 3',
                                title: 'Generate Tax Invoice',
                                description: 'Generate commercial bill of materials including GST tax breakdowns.',
                                statusText: _invoiceGenerated ? '✓ Invoice Generated' : 'Pending Generation',
                                isSuccess: _invoiceGenerated,
                                isActive: true,
                                buttonLabel: 'Generate Tax Invoice',
                                onTap: () {
                                  _showInvoicePreview();
                                  setDialogState(() {});
                                },
                              ),
                              const SizedBox(height: 20),
                              const Divider(),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton.icon(
                                  onPressed: (!_submitting) ? () async {
                                    Navigator.pop(ctx);
                                    await _closeOrder();
                                  } : null,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: success,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 20),
                                  label: TextWidget(
                                    text: 'CLOSE & FINALIZE DISPATCH',
                                    fontsize: bodyMedium,
                                    fontWeight: bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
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

  Widget _buildCockpitStepCard({
    required String stepNo,
    required String title,
    required String description,
    required String statusText,
    required bool isSuccess,
    required bool isActive,
    required String buttonLabel,
    required VoidCallback onTap,
  }) {
    final cardColor = isActive ? priBg : Colors.grey.shade50;
    final textColor = isActive ? priText : hintColor;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isActive ? (isSuccess ? success : pri.withOpacity(0.3)) : borderColor.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(text: '$stepNo: $title', fontsize: bodySmall, fontWeight: bold, color: textColor),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isSuccess ? success.withOpacity(0.12) : (isActive ? pri.withOpacity(0.08) : Colors.grey.shade200),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: TextWidget(
                  text: statusText,
                  fontsize: 9,
                  fontWeight: bold,
                  color: isSuccess ? success : (isActive ? pri : hintColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextWidget(text: description, fontsize: 10, color: secText),
          const SizedBox(height: 12),
          SizedBox(
            height: 32,
            child: ElevatedButton(
              onPressed: isActive ? onTap : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: isSuccess ? success : pri,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: TextWidget(text: buttonLabel, fontsize: 10, fontWeight: bold, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletedTab() {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    final leftWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextWidget(text: 'Dispatch Records', fontsize: titleMedium, fontWeight: bold, color: priText),
        const SizedBox(height: 4),
        TextWidget(text: 'Click a record to view full dispatch details.', fontsize: bodySmall, color: secText),
        const SizedBox(height: 16),
        if (_completedDispatches.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            width: double.infinity,
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: TextWidget(text: 'No completed dispatches yet.', fontsize: bodyMedium, color: secText),
            ),
          )
        else (() {
          final filteredCompleted = _searchQuery.isEmpty 
            ? _completedDispatches 
            : _completedDispatches.where((d) {
                final order = _allOrders.where((o) => o.orderId == d.orderId).firstOrNull;
                final productName = _orderProductNames[d.orderId] ?? '';
                return d.dispatchId.toLowerCase().contains(_searchQuery) ||
                       d.orderId.toLowerCase().contains(_searchQuery) ||
                       d.challanNo.toLowerCase().contains(_searchQuery) ||
                       d.invoiceNo.toLowerCase().contains(_searchQuery) ||
                       (order?.customerName.toLowerCase().contains(_searchQuery) ?? false) ||
                       productName.toLowerCase().contains(_searchQuery);
              }).toList();

          if (filteredCompleted.isEmpty) {
            return Container(
              padding: const EdgeInsets.all(32),
              width: double.infinity,
              decoration: BoxDecoration(
                color: priBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Center(
                child: TextWidget(
                  text: _searchQuery.isNotEmpty ? 'No completed dispatches match your search.' : 'No completed dispatches yet.',
                  fontsize: bodyMedium,
                  color: secText,
                ),
              ),
            );
          }

          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filteredCompleted.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final d = filteredCompleted[idx];
              final isSel = _selectedDispatch?.dispatchId == d.dispatchId;
              final date = d.dispatchDate;
              return InkWell(
                onTap: () {
                  if (isMobile) {
                    _showDispatchDetailsDialog(d);
                  } else {
                    setState(() => _selectedDispatch = d);
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSel ? success.withOpacity(0.06) : priBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSel ? success : borderColor,
                      width: isSel ? 1.8 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: success.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.local_shipping_rounded, color: success, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: TextWidget(
                                    text: d.dispatchId,
                                    fontsize: bodySmall,
                                    fontWeight: bold,
                                    color: pri,
                                    oflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: success.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: TextWidget(text: 'Dispatched', fontsize: 9, fontWeight: bold, color: success),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            TextWidget(
                              text: 'Order: ${d.orderId} - ${_orderProductNames[d.orderId] ?? ""}  •  Vehicle: ${d.vehicleNo}',
                              fontsize: 10,
                              color: secText,
                              maxline: 1,
                              oflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: 'Party: ${_allOrders.where((o) => o.orderId == d.orderId).firstOrNull?.customerName ?? "-"}',
                              fontsize: 10,
                              color: priText,
                              fontWeight: bold,
                              maxline: 1,
                              oflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            TextWidget(
                              text: '${date.day}/${date.month}/${date.year}  •  Driver: ${d.driverName}',
                              fontsize: 9,
                              color: secText,
                              maxline: 1,
                              oflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: secText, size: 20),
                    ],
                  ),
                ),
              );
            },
          );
        })(),
      ],
    );

    final rightWidget = _selectedDispatch == null
        ? Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: priBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: TextWidget(text: 'Select a dispatch record to view details.', fontsize: bodyMedium, color: secText),
            ),
          )
        : _buildDispatchDetailCard(_selectedDispatch!);

    if (isMobile) {
      return leftWidget;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: leftWidget),
        const SizedBox(width: 24),
        Expanded(flex: 3, child: rightWidget),
      ],
    );
  }

  void _showDispatchDetailsDialog(DispatchModel d) {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: priBg,
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600, maxHeight: 720),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top header bar with close icon
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                  decoration: BoxDecoration(
                    color: pri.withOpacity(0.06),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                    border: Border(bottom: BorderSide(color: borderColor)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.local_shipping_rounded, color: success, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextWidget(
                          text: 'Dispatch Record Details',
                          fontsize: bodyMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        color: secText,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                // Scrollable details body
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: _buildDispatchDetailCard(d, isMobile: true),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDispatchDetailCard(DispatchModel selectedDispatch, {bool isMobile = false}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: success.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.local_shipping_rounded, color: success, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(text: selectedDispatch.dispatchId, fontsize: titleMedium, fontWeight: bold, color: priText),
                    TextWidget(text: 'Party: ${_allOrders.where((o) => o.orderId == selectedDispatch.orderId).firstOrNull?.customerName ?? "-"}', fontsize: bodySmall, color: priText, fontWeight: bold, maxline: 1, oflow: TextOverflow.ellipsis),
                    TextWidget(text: 'Order: ${selectedDispatch.orderId} - ${_orderProductNames[selectedDispatch.orderId] ?? ""}  •  Date: ${selectedDispatch.dispatchDate.day}/${selectedDispatch.dispatchDate.month}/${selectedDispatch.dispatchDate.year}', fontsize: 10, color: secText, maxline: 2, oflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          TextWidget(text: 'Document Numbers', fontsize: bodyMedium, fontWeight: bold, color: priText),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildDocCard(
                  title: 'Delivery Challan',
                  number: selectedDispatch.challanNo,
                  icon: Icons.assignment_rounded,
                  color: pri,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDocCard(
                  title: 'Invoice Number',
                  number: selectedDispatch.invoiceNo,
                  icon: Icons.receipt_long_rounded,
                  color: success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          TextWidget(text: 'Logistics Details', fontsize: bodyMedium, fontWeight: bold, color: priText),
          const SizedBox(height: 12),
          _buildDetailRow('Vehicle No.', selectedDispatch.vehicleNo),
          _buildDetailRow('Driver Name', selectedDispatch.driverName),
          _buildDetailRow('Driver Contact', selectedDispatch.driverContact),
          _buildDetailRow('Destination', selectedDispatch.destination),
          _buildDetailRow('Dispatch Date', '${selectedDispatch.dispatchDate.day}/${selectedDispatch.dispatchDate.month}/${selectedDispatch.dispatchDate.year}'),
          const SizedBox(height: 24),
          // ── Reprint Documents ───────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(text: 'Reprint Documents', fontsize: bodySmall, fontWeight: bold, color: priText),
              ElevatedButton.icon(
                onPressed: () => _reprintAll(selectedDispatch),
                style: ElevatedButton.styleFrom(
                  backgroundColor: pri,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                icon: const Icon(Icons.print_rounded, color: Colors.white, size: 14),
                label: TextWidget(text: 'Print All', fontsize: 10, fontWeight: bold, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildReprintButton(
                  label: 'Delivery Challan',
                  icon: Icons.assignment_outlined,
                  onTap: () => _reprintChallan(selectedDispatch),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildReprintButton(
                  label: 'Tax Invoice',
                  icon: Icons.receipt_long_outlined,
                  onTap: () => _reprintInvoice(selectedDispatch),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildReprintButton(
                  label: 'Logistics Doc',
                  icon: Icons.local_shipping_outlined,
                  onTap: () => _reprintLogistics(selectedDispatch),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: success.withOpacity(0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: success.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.verified_rounded, color: success, size: 18),
                const SizedBox(width: 8),
                TextWidget(text: 'Order Fully Closed & Dispatched', fontsize: bodySmall, fontWeight: bold, color: success),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReprintButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: pri.withOpacity(0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: pri.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: pri, size: 14),
            const SizedBox(width: 6),
            Flexible(
              child: TextWidget(
                text: label,
                fontsize: 9,
                fontWeight: bold,
                color: pri,
                maxline: 1,
                oflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reprintChallan(DispatchModel d) async {
    final order = await OrderService.getOrderById(d.orderId);
    final customerName = order?.customerName.toUpperCase() ?? d.orderId;
    final productName = order != null ? (order.items.isNotEmpty ? order.items.first.name : order.productName) : 'As per Order ${d.orderId}';
    final qty = order != null ? (order.items.isNotEmpty ? order.items.first.quantity : order.quantity) : 0;

    final dt = d.dispatchDate.toLocal();
    final h = dt.hour;
    final ampm = h >= 12 ? 'PM' : 'AM';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    final dateStr = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${h12.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
    final material = _getMaterialForOrder(order, productName);
    final drawingNo = _getDrawingNoForOrder(order, productName);
    final remark = _getRemarkForOrder(order, productName);
    final challanHtml = """
      <div style="border: 2px solid #000; padding: 30px; max-width: 700px; margin: 0 auto; background: #fff; box-sizing: border-box;">
        <div style="text-align: center; margin-bottom: 25px;">
          <span style="border: 2px solid #000; padding: 8px 24px; font-weight: bold; font-size: 18px; letter-spacing: 1px;">DELIVERY CHALLAN</span>
        </div>
        <table style="width: 100%; border-collapse: collapse; margin-bottom: 15px; font-size: 13px;">
          <tr>
            <td style="font-weight: bold;">Challan No: ${d.challanNo}</td>
            <td style="text-align: right; font-weight: bold;">Date: $dateStr</td>
          </tr>
        </table>
        <hr style="border: 1px solid #000; margin-bottom: 15px;" />
        <div style="font-weight: bold; margin-bottom: 5px; font-size: 13px;">To,</div>
        <div style="font-weight: bold; font-size: 14px; margin-bottom: 15px;">$customerName</div>
        <div style="font-size: 13px; margin-bottom: 20px;">${d.destination}</div>
        <div style="margin-bottom: 25px; font-size: 12px; font-weight: bold;">GSTIN: ${order?.customerGSTIN?.isNotEmpty == true ? order!.customerGSTIN! : 'N/A'}</div>
        <table style="width: 100%; border-collapse: collapse; border: 1px solid #000; font-size: 11px;" border="1">
          <thead>
            <tr style="background: #e5e7eb;">
              <th colspan="6" style="padding: 6px; text-align: center; font-size: 11px; font-weight: bold; letter-spacing: 0.5px;">Details</th>
            </tr>
            <tr style="font-weight: bold; background: #f9f9f9;">
              <th style="padding: 6px; text-align: center; width: 35px;">S No.</th>
              <th style="padding: 6px; text-align: left;">Item Name</th>
              <th style="padding: 6px; text-align: left;">Material</th>
              <th style="padding: 6px; text-align: center;">Drawing No.</th>
              <th style="padding: 6px; text-align: center; width: 45px;">Qty</th>
              <th style="padding: 6px; text-align: left;">Remark</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <td style="padding: 6px; text-align: center;">1</td>
              <td style="padding: 6px; font-weight: bold;">$productName</td>
              <td style="padding: 6px;">$material</td>
              <td style="padding: 6px; text-align: center;">$drawingNo</td>
              <td style="padding: 6px; text-align: center; font-weight: bold;">$qty</td>
              <td style="padding: 6px;">$remark</td>
            </tr>
          </tbody>
        </table>
        <br><br>
        <table style="width: 100%; border-collapse: collapse; margin-bottom: 20px; font-size: 12px;">
          <tr><td style="font-weight: bold; padding: 6px 0;">Vehicle No:</td><td>${d.vehicleNo}</td></tr>
          <tr><td style="font-weight: bold; padding: 6px 0;">Driver:</td><td>${d.driverName}</td></tr>
          <tr><td style="font-weight: bold; padding: 6px 0;">LR No:</td><td>${d.lrNumber ?? '-'}</td></tr>
        </table>
        <div style="margin-top: 40px; display: flex; justify-content: space-between; font-size: 12px;">
          <div>Receiver's Signature: ______________</div>
          <div>For ${_docSettings.companyName}</div>
        </div>
      </div>
    """;
    _printHtml('Delivery Challan', challanHtml);
  }

  Future<void> _reprintInvoice(DispatchModel d) async {
    final order = await OrderService.getOrderById(d.orderId);
    final customerName = order?.customerName.toUpperCase() ?? d.orderId;
    final productName = order != null ? (order.items.isNotEmpty ? order.items.first.name : order.productName) : 'As per Order ${d.orderId}';
    final qty = order != null ? (order.items.isNotEmpty ? order.items.first.quantity : order.quantity) : 0;
    final rate = order != null ? (order.items.isNotEmpty ? (order.items.first.rate ?? 300.0) : 300.0) : 0.0;
    final amt = qty * rate;
    final gst = amt * 0.18;
    final total = amt + gst;

    final dt = d.dispatchDate.toLocal();
    final h = dt.hour;
    final ampm = h >= 12 ? 'PM' : 'AM';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    final dateStr = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${h12.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
    final html = _buildInvoiceHtml(
      invoiceNo: d.invoiceNo,
      dateStr: dateStr,
      customerName: customerName,
      destination: d.destination,
      productName: productName,
      qty: qty,
      rateStr: rate > 0 ? rate.toStringAsFixed(2) : '-',
      amtStr: amt > 0 ? amt.toStringAsFixed(2) : '-',
      gstStr: gst > 0 ? gst.toStringAsFixed(2) : '-',
      totalStr: total > 0 ? total.toStringAsFixed(2) : '-',
      amountInWords: total > 0 ? _numberToWords(total) : '-',
      productPhoto: _getProductPhoto(productName),
      custGstin: order?.customerGSTIN ?? '',
      custContact: order?.customerMobile ?? '',
      custState: '', // Default or extract from address if needed
      inTransporter: order?.modeOfDispatch ?? '-',
      inVehicleNo: d.vehicleNo,
      inLrNo: d.lrNumber ?? '-',
      inDispatchDoc: d.challanNo,
      inEwayBill: '-',
      inPlaceSupply: '-',
      inRevCharge: '-',
    );
    _printHtml('Tax Invoice', html);
  }

  Future<void> _reprintLogistics(DispatchModel d) async {
    final dt = d.dispatchDate.toLocal();
    final h = dt.hour;
    final ampm = h >= 12 ? 'PM' : 'AM';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    final dateStr = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${h12.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
    final logisticsHtml = """
      <div style="border: 2px solid #0E4D34; padding: 30px; max-width: 700px; margin: 0 auto; background: #fff; box-sizing: border-box; font-family: sans-serif;">
        <div style="text-align: center; margin-bottom: 20px;">
          <div style="font-size: 20px; font-weight: bold; color: #0E4D34; letter-spacing: 1px;">LOGISTICS HANDOVER DOCUMENT</div>
          <div style="font-size: 11px; color: #555; margin-top: 4px;">${_docSettings.companyName}</div>
        </div>
        <hr style="border: 1px solid #0E4D34; margin-bottom: 20px;" />
        <table style="width: 100%; border-collapse: collapse; font-size: 12px; margin-bottom: 20px;">
          <tr><td style="font-weight: bold; padding: 6px;">Dispatch ID:</td><td>${d.dispatchId}</td><td style="font-weight: bold;">Order ID:</td><td>${d.orderId}</td></tr>
          <tr><td style="font-weight: bold; padding: 6px;">Challan No:</td><td>${d.challanNo}</td><td style="font-weight: bold;">Invoice No:</td><td>${d.invoiceNo}</td></tr>
          <tr><td style="font-weight: bold; padding: 6px;">Dispatch Date:</td><td>$dateStr</td><td style="font-weight: bold;">LR No:</td><td>${d.lrNumber ?? '-'}</td></tr>
        </table>
        <hr style="border: 0.5px solid #ccc; margin-bottom: 20px;" />
        <table style="width: 100%; border-collapse: collapse; font-size: 12px; margin-bottom: 20px;">
          <tr><td style="font-weight: bold; padding: 6px;">Vehicle No:</td><td>${d.vehicleNo}</td></tr>
          <tr><td style="font-weight: bold; padding: 6px;">Driver Name:</td><td>${d.driverName}</td></tr>
          <tr><td style="font-weight: bold; padding: 6px;">Driver Contact:</td><td>${d.driverContact}</td></tr>
          <tr><td style="font-weight: bold; padding: 6px;">Destination:</td><td>${d.destination}</td></tr>
          <tr><td style="font-weight: bold; padding: 6px;">Tracking ID:</td><td>${d.trackingId ?? '-'}</td></tr>
        </table>
        <div style="margin-top: 40px; display: flex; justify-content: space-between; font-size: 12px;">
          <div>Handover By: ______________</div>
          <div>Received By: ______________</div>
          <div>For ${_docSettings.companyName}</div>
        </div>
      </div>
    """;
    _printHtml('Logistics Handover Document', logisticsHtml);
  }

  void _reprintAll(DispatchModel d) async {
    await _reprintChallan(d);
    await Future.delayed(const Duration(milliseconds: 600));
    await _reprintInvoice(d);
    await Future.delayed(const Duration(milliseconds: 600));
    await _reprintLogistics(d);
  }

  Widget _buildDocCard({
    required String title,
    required String number,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              TextWidget(text: title, fontsize: 9, color: secText),
            ],
          ),
          const SizedBox(height: 4),
          TextWidget(text: number, fontsize: bodySmall, fontWeight: bold, color: color),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextWidget(text: label, fontsize: bodySmall, color: secText),
          TextWidget(text: value.isNotEmpty ? value : 'N/A', fontsize: bodySmall, fontWeight: semiBold, color: priText),
        ],
      ),
    );
  }
}
