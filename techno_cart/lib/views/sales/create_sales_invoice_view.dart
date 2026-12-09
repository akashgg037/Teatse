import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:techno_cart/utils/print_util.dart';
import 'package:techno_cart/utils/share_util.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/item_master_model.dart';
import 'package:techno_cart/models/sales_invoice_model.dart';
import 'package:techno_cart/models/quotation_model.dart';
import 'package:techno_cart/models/proforma_model.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/gst_service.dart';
import 'package:techno_cart/services/document_settings_service.dart';
import 'package:techno_cart/services/item_master_service.dart';
import 'package:techno_cart/services/sales_invoice_service.dart';
import 'package:techno_cart/services/quotation_service.dart';
import 'package:techno_cart/services/proforma_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/document_letterhead_widget.dart';

String _fmt(double amount) {
  final parts = amount.toStringAsFixed(2).split('.');
  final whole = parts[0];
  final dec = parts[1];
  if (whole.length <= 3) return '₹ $whole.$dec';
  final lastThree = whole.substring(whole.length - 3);
  final other = whole.substring(0, whole.length - 3);
  final formattedOther = other.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{2})+(?!\d))'),
    (match) => '${match[1]},',
  );
  return '₹ $formattedOther,$lastThree.$dec';
}

String _fmtDate(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
}

String _fmtNumericDate(DateTime d) {
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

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

  return result.isNotEmpty ? result : 'Zero Rupees';
}

class CreateSalesInvoiceView extends StatefulWidget {
  final SalesInvoiceModel? existingInvoice;
  final ProformaModel? fromProforma;
  final QuotationModel? fromQuotation;
  final bool initialPreviewMode;
  final bool readOnlyPreview;

  const CreateSalesInvoiceView({
    super.key,
    this.existingInvoice,
    this.initialPreviewMode = false,
    this.readOnlyPreview = false,
    this.fromQuotation,
    this.fromProforma,
  });

  @override
  State<CreateSalesInvoiceView> createState() => _CreateSalesInvoiceViewState();
}

class _CreateSalesInvoiceViewState extends State<CreateSalesInvoiceView> {
  final _formKey = GlobalKey<FormState>();
  final DocumentSettingsService _docSettings = DocumentSettingsService();

  // View mode
  bool _isPreviewMode = false;
  bool _loading = false;
  bool _saving = false;

  // Party Selection & Details
  CustomerModel? _selectedCustomer;
  List<CustomerModel> _customers = [];
  final _partyNameCtrl = TextEditingController();
  bool _isPartyPopulated = false;

  final _partyGstCtrl = TextEditingController();
  final _partyPanCtrl = TextEditingController();
  final _partyAddressCtrl = TextEditingController();
  final _shippingAddressCtrl = TextEditingController();
  final _placeOfSupplyCtrl = TextEditingController(text: '27 - Maharashtra');
  final _partyMobileCtrl = TextEditingController();
  final _partyEmailCtrl = TextEditingController();

  // SalesInvoice Details
  late final TextEditingController _prefixCtrl;
  late final TextEditingController _numberCtrl;
  DateTime _invoiceDate = DateTime.now();
  DateTime? _dueDate;
  String _paymentTerms = '100% against Sales Invoice before dispatch.';
  final _poNoCtrl = TextEditingController();
  DateTime? _poDate;
  final _quoteNoCtrl = TextEditingController();
  List<QuotationModel> _allQuotations = [];
  List<ProformaModel> _allProformas = [];
  String? _proformaId;

  // Line Items
  List<SalesItem> _items = [];
  final List<String> _availableUnits = ['PCS', 'NOS', 'SET', 'KG', 'MTR'];
  List<ItemMasterModel> _masterItems = [];

  // Financial & Bottom Configuration
  final _termsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _additionalChargesCtrl = TextEditingController(text: '0');
  final _discountCtrl = TextEditingController(text: '0');
  final _advanceAmountCtrl = TextEditingController(text: '0');
  bool _autoRoundOff = false;

  // Bank details
  final _bankHolderCtrl = TextEditingController();
  final _bankNameCtrl = TextEditingController();
  final _bankAccCtrl = TextEditingController();
  final _bankIfscCtrl = TextEditingController();
  final _bankBranchCtrl = TextEditingController();

  // Signature
  String _signatureData = '';
  String _signatoryName = '';
  String _signatoryTitle = '';

  // State Code map
  static const Map<String, String> _gstStateCodes = {
    '01': 'Jammu & Kashmir',
    '02': 'Himachal Pradesh',
    '03': 'Punjab',
    '04': 'Chandigarh',
    '05': 'Uttarakhand',
    '06': 'Haryana',
    '07': 'Delhi',
    '08': 'Rajasthan',
    '09': 'Uttar Pradesh',
    '10': 'Bihar',
    '11': 'Sikkim',
    '12': 'Arunachal Pradesh',
    '13': 'Nagaland',
    '14': 'Manipur',
    '15': 'Mizoram',
    '16': 'Tripura',
    '17': 'Meghalaya',
    '18': 'Assam',
    '19': 'West Bengal',
    '20': 'Jharkhand',
    '21': 'Odisha',
    '22': 'Chhattisgarh',
    '23': 'Madhya Pradesh',
    '24': 'Gujarat',
    '25': 'Daman & Diu',
    '26': 'Dadra & Nagar Haveli',
    '27': 'Maharashtra',
    '28': 'Andhra Pradesh (Old)',
    '29': 'Karnataka',
    '30': 'Goa',
    '31': 'Lakshadweep',
    '32': 'Kerala',
    '33': 'Tamil Nadu',
    '34': 'Puducherry',
    '35': 'Andaman & Nicobar Islands',
    '36': 'Telangana',
    '37': 'Andhra Pradesh',
    '38': 'Ladakh',
  };

  @override
  void initState() {
    super.initState();
    _isPreviewMode = widget.readOnlyPreview || widget.initialPreviewMode;
    _prefixCtrl = TextEditingController(text: _docSettings.invoicePrefix.isNotEmpty ? _docSettings.invoicePrefix : '');
    _numberCtrl = TextEditingController(text: '1');
    _partyNameCtrl.addListener(_onPartyChanged);
    _partyGstCtrl.addListener(_onPartyChanged);
    _partyAddressCtrl.addListener(_onPartyChanged);
    _advanceAmountCtrl.addListener(() => setState(() {}));
    _quoteNoCtrl.addListener(() => setState(() {}));
    _initData();
  }

  void _onPartyChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _initData() async {
    setState(() => _loading = true);
    try {
      final custs = await CustomerService.getCustomers();
      final items = await ItemMasterService.getItems();
      await DocumentSettingsService.fetchSettings();
      final quotes = await QuotationService.getQuotations();
      final proformas = await ProformaService.getProformaInvoices();

      if (mounted) {
        setState(() {
          _customers = custs;
          _masterItems = items;
          _allQuotations = quotes;
          _allProformas = proformas.where((p) => p.status == 'Issued').toList();

          _bankHolderCtrl.text = _docSettings.bankHolderName.isNotEmpty ? _docSettings.bankHolderName : _docSettings.companyName;
          _bankNameCtrl.text = _docSettings.bankName;
          _bankAccCtrl.text = _docSettings.bankAccountNo;
          _bankIfscCtrl.text = _docSettings.bankIfsc;
          _bankBranchCtrl.text = _docSettings.bankBranch;

          _signatureData = _docSettings.signatureData;
          _signatoryName = _docSettings.signatoryName;
          _signatoryTitle = _docSettings.signatoryTitle;

          if (_docSettings.termsAndConditions.isNotEmpty) {
            _termsCtrl.text = _docSettings.termsAndConditions;
          } else {
            _termsCtrl.text = [
              '• Goods once sold will not be taken back.',
              '• Interest @ 18% p.a. will be charged on overdue payments.',
              '• Subject to Satna (M.P.) jurisdiction only.',
              '• Payment within due date otherwise 24% p.a. will be charged.',
              '• E. & O. E.',
            ].join('\n');
          }

          _notesCtrl.text = 'Thank you for your business! Please remit payment to our bank account mentioned above.';
        });

        if (widget.existingInvoice != null) {
          _populateExisting(widget.existingInvoice!);
        } else {
          _loadNextNumber();
          if (widget.fromProforma != null) {
            _importProformaItems(widget.fromProforma!);
          } else if (widget.fromQuotation != null) {
            _importQuotationItems(widget.fromQuotation!);
          }
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _populateExisting(SalesInvoiceModel pi) {
    final fullNo = pi.invoiceNo;
    if (fullNo.contains('/')) {
      final lastSlash = fullNo.lastIndexOf('/');
      _prefixCtrl.text = fullNo.substring(0, lastSlash + 1);
      _numberCtrl.text = fullNo.substring(lastSlash + 1);
    } else {
      _prefixCtrl.text = '';
      _numberCtrl.text = fullNo;
    }

    _invoiceDate = pi.invoiceDate;
    _dueDate = pi.dueDate;
    _partyNameCtrl.text = pi.partyName;
    _partyGstCtrl.text = pi.partyGst ?? '';
    _partyPanCtrl.text = pi.partyPan ?? '';
    _partyAddressCtrl.text = pi.partyAddress ?? '';
    _shippingAddressCtrl.text = pi.shippingAddress ?? pi.partyAddress ?? '';
    _placeOfSupplyCtrl.text = pi.placeOfSupply ?? '27 - Maharashtra';
    _partyMobileCtrl.text = pi.partyMobile ?? '';
    _partyEmailCtrl.text = pi.partyEmail ?? '';
    _isPartyPopulated = pi.partyName.trim().isNotEmpty;
    _poNoCtrl.text = pi.poNo ?? '';
    _poDate = pi.poDate;
    _quoteNoCtrl.text = pi.quoteNo ?? '';
    _paymentTerms = pi.paymentTerms?.replaceAll('Sales Invoice', 'Sales Invoice') ?? '100% against Sales Invoice before dispatch.';
    _advanceAmountCtrl.text = pi.advanceAmount.toStringAsFixed(2);
    _discountCtrl.text = pi.discountAmount.toStringAsFixed(2);
    _additionalChargesCtrl.text = pi.additionalCharges.toStringAsFixed(2);
    _notesCtrl.text = pi.notes ?? '';

    if (pi.termsAndConditions != null && pi.termsAndConditions!.isNotEmpty) {
      _termsCtrl.text = pi.termsAndConditions!;
    }
    if (pi.bankHolderName != null && pi.bankHolderName!.isNotEmpty) _bankHolderCtrl.text = pi.bankHolderName!;
    if (pi.bankName != null && pi.bankName!.isNotEmpty) _bankNameCtrl.text = pi.bankName!;
    if (pi.bankAccountNo != null && pi.bankAccountNo!.isNotEmpty) _bankAccCtrl.text = pi.bankAccountNo!;
    if (pi.bankIfsc != null && pi.bankIfsc!.isNotEmpty) _bankIfscCtrl.text = pi.bankIfsc!;
    if (pi.bankBranch != null && pi.bankBranch!.isNotEmpty) _bankBranchCtrl.text = pi.bankBranch!;
    if (pi.signatureData != null && pi.signatureData!.isNotEmpty) _signatureData = pi.signatureData!;
    if (pi.signatoryName != null && pi.signatoryName!.isNotEmpty) _signatoryName = pi.signatoryName!;
    if (pi.signatoryTitle != null && pi.signatoryTitle!.isNotEmpty) _signatoryTitle = pi.signatoryTitle!;

    _items = pi.items.map((i) => SalesItem(
      description: i.description,
      subDescription: i.subDescription,
      hsn: i.hsn,
      material: i.material,
      drawingNo: i.drawingNo,
      qty: i.qty,
      unit: i.unit,
      rate: i.rate,
      discPercent: i.discPercent,
      gstPercent: i.gstPercent,
      taxAmount: i.taxAmount,
      amount: i.amount,
    )).toList();

    try {
      _selectedCustomer = _customers.firstWhere((c) => c.name.toLowerCase() == pi.partyName.toLowerCase());
    } catch (_) {}
  }

  Future<void> _loadNextNumber() async {
    try {
      final info = await SalesInvoiceService.getNextInvoiceNumber();
      if (info != null && mounted) {
        setState(() {
          if (info['prefix'] != null && info['prefix'].toString().isNotEmpty) {
            _prefixCtrl.text = info['prefix'].toString();
          }
          if (info['number'] != null) {
            _numberCtrl.text = (info['number'] as num).toInt().toString().padLeft(3, '0');
          }
        });
        return;
      }
    } catch (_) {}

    try {
      final existing = await SalesInvoiceService.getSalesInvoices();
      if (existing.isNotEmpty && mounted) {
        int maxNum = 0;
        for (final item in existing) {
          final no = item.invoiceNo;
          final match = RegExp(r'(\d+)$').firstMatch(no);
          if (match != null) {
            final parsed = int.tryParse(match.group(1)!) ?? 0;
            if (parsed > maxNum) maxNum = parsed;
          }
        }
        setState(() {
          _numberCtrl.text = (maxNum + 1).toString().padLeft(3, '0');
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _partyNameCtrl.removeListener(_onPartyChanged);
    _partyGstCtrl.removeListener(_onPartyChanged);
    _partyAddressCtrl.removeListener(_onPartyChanged);
    _partyNameCtrl.dispose();
    _partyGstCtrl.dispose();
    _partyPanCtrl.dispose();
    _partyAddressCtrl.dispose();
    _shippingAddressCtrl.dispose();
    _placeOfSupplyCtrl.dispose();
    _partyMobileCtrl.dispose();
    _partyEmailCtrl.dispose();
    _prefixCtrl.dispose();
    _numberCtrl.dispose();
    _poNoCtrl.dispose();
    _quoteNoCtrl.dispose();
    _termsCtrl.dispose();
    _notesCtrl.dispose();
    _additionalChargesCtrl.dispose();
    _discountCtrl.dispose();
    _advanceAmountCtrl.dispose();
    _bankHolderCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankAccCtrl.dispose();
    _bankIfscCtrl.dispose();
    _bankBranchCtrl.dispose();
    super.dispose();
  }

  // ── Calculations ──────────────────────────────────────────────────────────
  double get _rawTaxableAmount => _items.fold(0.0, (sum, i) => sum + (i.qty * i.rate * (1 - i.discPercent / 100)));
  double get _totalDiscount => _items.fold(0.0, (sum, i) => sum + (i.qty * i.rate * (i.discPercent / 100)));
  double get _extraDiscount => double.tryParse(_discountCtrl.text.trim()) ?? 0;
  double get _taxableAmount => (_rawTaxableAmount - _extraDiscount).clamp(0, double.infinity);
  double get _totalTax => _items.fold(0.0, (sum, i) => sum + i.taxAmount);
  double get _additionalCharges => double.tryParse(_additionalChargesCtrl.text.trim()) ?? 0;
  double get _advanceAmount => double.tryParse(_advanceAmountCtrl.text.trim()) ?? 0;

  double get _calculatedGrandTotal {
    double sub = _taxableAmount + _totalTax + _additionalCharges;
    if (_autoRoundOff) {
      return sub.roundToDouble();
    }
    return sub;
  }

  double get _roundOffDiff {
    double sub = _taxableAmount + _totalTax + _additionalCharges;
    return _calculatedGrandTotal - sub;
  }

  double get _balanceDue => (_calculatedGrandTotal - _advanceAmount).clamp(0, double.infinity);

  bool get _isInterState {
    final companyGst = _docSettings.companyGstin.isNotEmpty ? _docSettings.companyGstin : '23AAACT1234A1Z5';
    final companyStateCode = companyGst.length >= 2 ? companyGst.substring(0, 2) : '23';
    final custGst = _partyGstCtrl.text.trim();
    if (custGst.length >= 2) {
      final custStateCode = custGst.substring(0, 2);
      return custStateCode != companyStateCode;
    }
    final pos = _placeOfSupplyCtrl.text.trim();
    if (pos.length >= 2) {
      return pos.substring(0, 2) != companyStateCode;
    }
    return false;
  }

  void _selectParty(CustomerModel? customer) {
    setState(() {
      _isPartyPopulated = customer != null;
      _isPartyPopulated = customer != null;
      _selectedCustomer = customer;
      if (customer != null) {
        _partyNameCtrl.text = customer.name;
        _partyGstCtrl.text = customer.gstNumber ?? '';
        _partyPanCtrl.text = customer.panNumber ?? '';
        _partyAddressCtrl.text = customer.address ?? '';
        _shippingAddressCtrl.text = customer.address ?? '';
        _partyMobileCtrl.text = customer.mobile;
        _partyEmailCtrl.text = customer.email ?? '';

        final gst = customer.gstNumber ?? '';
        if (gst.length >= 2) {
          final code = gst.substring(0, 2);
          if (_gstStateCodes.containsKey(code)) {
            _placeOfSupplyCtrl.text = '$code - ${_gstStateCodes[code]}';
          }
        }
      }
    });
    _recalculateItems();
  }

  void _importQuotationItems(QuotationModel quote) {
    setState(() {
      _quoteNoCtrl.text = quote.quoteNo;
      _partyNameCtrl.text = quote.partyName;
      _partyGstCtrl.text = quote.partyGst ?? '';
      _partyPanCtrl.text = quote.partyPan ?? '';
      _partyAddressCtrl.text = quote.partyAddress ?? '';
      _shippingAddressCtrl.text = quote.partyAddress ?? '';
      _partyMobileCtrl.text = quote.partyMobile ?? '';
      _partyEmailCtrl.text = quote.partyEmail ?? '';
      if (quote.paymentTerms != null && quote.paymentTerms!.isNotEmpty) {
        _paymentTerms = quote.paymentTerms!;
      }
      _isPartyPopulated = true;
      try {
        _selectedCustomer = _customers.firstWhere(
          (c) => c.name.trim().toLowerCase() == quote.partyName.trim().toLowerCase(),
        );
        if (_selectedCustomer != null) {
          if (_partyMobileCtrl.text.isEmpty) _partyMobileCtrl.text = _selectedCustomer!.mobile;
          if (_partyEmailCtrl.text.isEmpty) _partyEmailCtrl.text = _selectedCustomer!.email ?? '';
          if (_partyPanCtrl.text.isEmpty) _partyPanCtrl.text = _selectedCustomer!.panNumber ?? '';
          if (_partyAddressCtrl.text.isEmpty) _partyAddressCtrl.text = _selectedCustomer!.address ?? '';
          if (_shippingAddressCtrl.text.isEmpty) _shippingAddressCtrl.text = _selectedCustomer!.address ?? '';
        }
      } catch (_) {}
      if (quote.partyGst != null && quote.partyGst!.length >= 2) {
        final code = quote.partyGst!.substring(0, 2);
        if (_gstStateCodes.containsKey(code)) {
          _placeOfSupplyCtrl.text = '$code - ${_gstStateCodes[code]}';
        }
      }

      _items = quote.items.map((i) {
        final discPct = i.discountType == '%' ? i.discount : 0.0;
        final netRate = i.rate * (1 - discPct / 100);
        final base = i.qty * netRate;
        final tax = (base * i.gstPercent) / 100;
        return SalesItem(
          description: i.description,
          subDescription: i.subDescription,
          hsn: i.hsn,
          material: i.material,
          drawingNo: i.drawingNo,
          qty: i.qty,
          unit: i.unit,
          rate: i.rate,
          discPercent: discPct,
          gstPercent: i.gstPercent,
          taxAmount: tax,
          amount: base + tax,
        );
      }).toList();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Imported ${quote.items.length} item(s) from Quotation ${quote.quoteNo}'), backgroundColor: success),
    );
  }

  void _importProformaItems(ProformaModel pi) {
    setState(() {
      _quoteNoCtrl.text = pi.piNo;
      _partyNameCtrl.text = pi.partyName;
      _partyGstCtrl.text = pi.partyGst ?? '';
      _partyPanCtrl.text = pi.partyPan ?? '';
      _partyAddressCtrl.text = pi.partyAddress ?? '';
      _shippingAddressCtrl.text = pi.shippingAddress ?? pi.partyAddress ?? '';
      _partyMobileCtrl.text = pi.partyMobile ?? '';
      _partyEmailCtrl.text = pi.partyEmail ?? '';
      if (pi.poNo != null && pi.poNo!.isNotEmpty) {
        _poNoCtrl.text = pi.poNo!;
      }
      _isPartyPopulated = true;
      try {
        _selectedCustomer = _customers.firstWhere(
          (c) => c.name.trim().toLowerCase() == pi.partyName.trim().toLowerCase(),
        );
      } catch (_) {}
      if (pi.partyGst != null && pi.partyGst!.length >= 2) {
        final code = pi.partyGst!.substring(0, 2);
        if (_gstStateCodes.containsKey(code)) {
          _placeOfSupplyCtrl.text = '$code - ${_gstStateCodes[code]}';
        }
      }
      _proformaId = pi.id;

      _items = pi.items.map((i) {
        return SalesItem(
          description: i.description,
          subDescription: i.subDescription,
          hsn: i.hsn,
          material: i.material,
          drawingNo: i.drawingNo,
          qty: i.qty,
          unit: i.unit,
          rate: i.rate,
          discPercent: i.discPercent,
          gstPercent: i.gstPercent,
          taxAmount: i.taxAmount,
          amount: i.amount,
        );
      }).toList();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Imported ${pi.items.length} item(s) from Proforma Invoice ${pi.piNo}'), backgroundColor: success),
    );
  }



  void _recalculateItems() {
    setState(() {
      for (final item in _items) {
        final netRate = item.rate * (1 - item.discPercent / 100);
        final base = item.qty * netRate;
        item.taxAmount = (base * item.gstPercent) / 100;
        item.amount = base + item.taxAmount;
      }
    });
  }

  Widget _buildSignatureWidget(String? sigData, {double height = 50}) {
    if (sigData == null || sigData.isEmpty) {
      return SizedBox(height: height);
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
              child: TextWidget(text: sigData, fontsize: 12, fontWeight: bold),
            ),
          ),
        );
      } catch (_) {}
    }

    return Align(
      alignment: Alignment.centerRight,
      child: TextWidget(
        text: sigData,
        fontsize: 16,
        fontWeight: bold,
        color: pri,
      ),
    );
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
        errorBuilder: (_, __, ___) => TextWidget(
          text: _docSettings.logoText.isNotEmpty ? _docSettings.logoText : 'T',
          fontsize: 22,
          fontWeight: FontWeight.bold,
          color: pri,
        ),
      );
    } catch (_) {
      return TextWidget(
        text: _docSettings.logoText.isNotEmpty ? _docSettings.logoText : 'T',
        fontsize: 22,
        fontWeight: FontWeight.bold,
        color: pri,
      );
    }
  }

  // ── Save Functionality ─────────────────────────────────────────────────────
  Future<void> _saveInvoice({bool andNew = false}) async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please correct the errors in the form before saving.'), backgroundColor: Colors.red),
      );
      return;
    }

    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one line item.'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final invoiceNo = '${_prefixCtrl.text.trim()}${_numberCtrl.text.trim()}';
      final model = SalesInvoiceModel(
        id: widget.existingInvoice?.id,
        invoiceNo: invoiceNo,
        partyId: _selectedCustomer?.customerId,
        partyName: _partyNameCtrl.text.trim(),
        partyGst: _partyGstCtrl.text.trim().isNotEmpty ? _partyGstCtrl.text.trim() : null,
        partyPan: _partyPanCtrl.text.trim().isNotEmpty ? _partyPanCtrl.text.trim() : null,
        partyAddress: _partyAddressCtrl.text.trim().isNotEmpty ? _partyAddressCtrl.text.trim() : null,
        shippingAddress: _shippingAddressCtrl.text.trim().isNotEmpty ? _shippingAddressCtrl.text.trim() : null,
        placeOfSupply: _placeOfSupplyCtrl.text.trim().isNotEmpty ? _placeOfSupplyCtrl.text.trim() : null,
        partyMobile: _partyMobileCtrl.text.trim().isNotEmpty ? _partyMobileCtrl.text.trim() : null,
        partyEmail: _partyEmailCtrl.text.trim().isNotEmpty ? _partyEmailCtrl.text.trim() : null,
        poNo: _poNoCtrl.text.trim().isNotEmpty ? _poNoCtrl.text.trim() : null,
        poDate: _poDate,
        quoteNo: _quoteNoCtrl.text.trim().isNotEmpty ? _quoteNoCtrl.text.trim() : null,
        proformaId: _proformaId,
        invoiceDate: _invoiceDate,
        dueDate: _dueDate,
        items: _items,
        subTotal: _taxableAmount,
        discountAmount: _totalDiscount + _extraDiscount,
        taxAmount: _totalTax,
        additionalCharges: _additionalCharges,
        roundOff: _roundOffDiff,
        totalAmount: _calculatedGrandTotal,
        advanceAmount: _advanceAmount,
        balanceDue: _balanceDue,
        status: widget.existingInvoice?.status ?? 'Draft',
        bankHolderName: _bankHolderCtrl.text.trim(),
        bankName: _bankNameCtrl.text.trim(),
        bankAccountNo: _bankAccCtrl.text.trim(),
        bankIfsc: _bankIfscCtrl.text.trim(),
        bankBranch: _bankBranchCtrl.text.trim(),
        paymentTerms: _paymentTerms,
        termsAndConditions: _termsCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        signatureData: _signatureData,
        signatoryName: _signatoryName,
        signatoryTitle: _signatoryTitle,
      );

      SalesInvoiceModel? saved;
      if (widget.existingInvoice != null && widget.existingInvoice!.id != null) {
        saved = await SalesInvoiceService.updateSalesInvoice(widget.existingInvoice!.id!, model.toJson());
      } else {
        saved = await SalesInvoiceService.createSalesInvoice(model);
      }

      if (mounted) {
        if (saved != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Sales Invoice $invoiceNo saved successfully!'),
              backgroundColor: success,
            ),
          );
          if (andNew) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const CreateSalesInvoiceView()),
            );
          } else {
            Navigator.pop(context, true);
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to save Sales Invoice. Please check backend connection.'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ── Print SalesInvoice Functionality ───────────────────────────────────────────
  String _getSalesInvoiceTitle() {
    final fullPiNo = '${_prefixCtrl.text}${_numberCtrl.text}';
    return 'Tax Invoice - $fullPiNo';
  }

  String _getSalesInvoiceHtml() {
    final fullPiNo = '${_prefixCtrl.text}${_numberCtrl.text}';
    final invoiceDateStr = _fmtNumericDate(_invoiceDate);
    final dueDateStr = _dueDate != null ? _fmtNumericDate(_dueDate!) : '';
    final poNoStr = _poNoCtrl.text.trim();
    final poDateStr = _poDate != null ? _fmtNumericDate(_poDate!) : '';
    final quoteNoStr = _quoteNoCtrl.text.trim();

    final partyName = _partyNameCtrl.text.trim().isNotEmpty ? _partyNameCtrl.text.trim().toUpperCase() : '';
    final partyAddress = _partyAddressCtrl.text.trim();
    final partyGst = _partyGstCtrl.text.trim();
    final partyPan = _partyPanCtrl.text.trim();
    final partyMobile = _partyMobileCtrl.text.trim();
    final placeOfSupply = _placeOfSupplyCtrl.text.trim();

    final isInterState = _isInterState;
    final totalQty = _items.fold<double>(0, (s, i) => s + i.qty);
    final taxableStr = _fmt(_taxableAmount).replaceAll('₹', '').trim();
    final totalTaxStr = _fmt(_totalTax).replaceAll('₹', '').trim();
    final grandTotalStr = _fmt(_calculatedGrandTotal).replaceAll('₹', '').trim();
    final words = _numberToWords(_calculatedGrandTotal);

    final itemRowsHtml = _items.asMap().entries.map((entry) {
      final idx = entry.key;
      final item = entry.value;
      final netRate = item.rate * (1 - item.discPercent / 100);
      final base = item.qty * netRate;
      final tax = (base * item.gstPercent) / 100;
      final total = base + tax;
      final rateStr = _fmt(item.rate).replaceAll('₹', '').trim();
      final taxStr = _fmt(tax).replaceAll('₹', '').trim();
      final amtStr = _fmt(total).replaceAll('₹', '').trim();
      final qtyStr = item.qty == item.qty.roundToDouble() ? item.qty.toInt().toString() : item.qty.toString();
      final gstPct = item.gstPercent == item.gstPercent.roundToDouble() ? item.gstPercent.toInt().toString() : item.gstPercent.toString();

      return '''
        <tr>
          <td style="text-align: left; padding: 7px 6px 7px 10px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">${idx + 1}</td>
          <td style="padding: 7px 6px; border-bottom: 1px solid #F3EBDD; text-align: left;">
            <div style="font-weight: bold; font-size: 11px;">${item.description.toUpperCase()}</div>
            ${item.material.isNotEmpty ? '<div style="font-size: 9.5px; color: #64748B; margin-top: 2px;">Mat: ${item.material}</div>' : ''}
            ${item.drawingNo.isNotEmpty ? '<div style="font-size: 9.5px; color: #64748B; margin-top: 2px;">Drg: ${item.drawingNo}</div>' : ''}
          </td>
          <td style="text-align: center; padding: 7px 6px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">${item.hsn.isEmpty ? '-' : item.hsn}</td>
          <td style="text-align: center; padding: 7px 6px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">${item.material.isEmpty ? '-' : item.material}</td>
          <td style="text-align: center; padding: 7px 6px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">$qtyStr ${item.unit}</td>
          <td style="text-align: right; padding: 7px 6px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">$rateStr</td>
          <td style="text-align: right; padding: 7px 6px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">
            <div>$taxStr</div>
            <div style="font-size: 9px; color: #64748B;">($gstPct%)</div>
          </td>
          <td style="text-align: right; padding: 7px 10px 7px 6px; border-bottom: 1px solid #F3EBDD; font-weight: bold; white-space: nowrap;">$amtStr</td>
        </tr>
      ''';
    }).join('');

    final taxBreakdownHtml = !isInterState
        ? '''
          <tr>
            <td style="padding: 3px 0; color: #333;">CGST @${(_items.isNotEmpty ? _items.first.gstPercent / 2 : 9).toStringAsFixed(0)}%</td>
            <td style="padding: 3px 0; text-align: right; font-weight: 500;">₹ ${_fmt(_totalTax / 2).replaceAll('₹', '').trim()}</td>
          </tr>
          <tr>
            <td style="padding: 3px 0; color: #333;">SGST @${(_items.isNotEmpty ? _items.first.gstPercent / 2 : 9).toStringAsFixed(0)}%</td>
            <td style="padding: 3px 0; text-align: right; font-weight: 500;">₹ ${_fmt(_totalTax / 2).replaceAll('₹', '').trim()}</td>
          </tr>
        '''
        : '''
          <tr>
            <td style="padding: 3px 0; color: #333;">IGST @${(_items.isNotEmpty ? _items.first.gstPercent : 18).toStringAsFixed(0)}%</td>
            <td style="padding: 3px 0; text-align: right; font-weight: 500;">₹ ${_fmt(_totalTax).replaceAll('₹', '').trim()}</td>
          </tr>
        ''';

    final termsLines = (_termsCtrl.text.isNotEmpty ? _termsCtrl.text : _docSettings.termsAndConditions)
        .split('\n')
        .where((t) => t.trim().isNotEmpty)
        .map((t) {
          final trimmed = t.trim();
          final hasPrefix = RegExp(r'^(\d+[\.\)]|•|-|\*)\s*').hasMatch(trimmed);
          final text = hasPrefix ? trimmed : '• $trimmed';
          return '<div style="margin-bottom: 3.5px;">$text</div>';
        })
        .join('');

    final hasParty = partyName.isNotEmpty || partyAddress.isNotEmpty || partyMobile.isNotEmpty || partyGst.isNotEmpty || partyPan.isNotEmpty || placeOfSupply.isNotEmpty;
    final bHolder = _bankHolderCtrl.text.isNotEmpty ? _bankHolderCtrl.text : _docSettings.bankHolderName;
    final bName = _bankNameCtrl.text.isNotEmpty ? _bankNameCtrl.text : _docSettings.bankName;
    final bAcc = _bankAccCtrl.text.isNotEmpty ? _bankAccCtrl.text : _docSettings.bankAccountNo;
    final bIfsc = _bankIfscCtrl.text.isNotEmpty ? _bankIfscCtrl.text : _docSettings.bankIfsc;
    final bBranch = _bankBranchCtrl.text.isNotEmpty ? _bankBranchCtrl.text : _docSettings.bankBranch;
    final hasBank = bName.isNotEmpty || bAcc.isNotEmpty || bIfsc.isNotEmpty;

    final dueDateHtml = dueDateStr.isNotEmpty
        ? '''
          <tr>
            <td class="lbl">Due Date</td>
            <td class="col">:</td>
            <td class="val">$dueDateStr</td>
          </tr>
        '''
        : '';

    final poHtml = poNoStr.isNotEmpty
        ? '''
          <tr>
            <td class="lbl">PO No.</td>
            <td class="col">:</td>
            <td class="val">$poNoStr ${poDateStr.isNotEmpty ? "($poDateStr)" : ""}</td>
          </tr>
        '''
        : '';

    final quoteHtml = quoteNoStr.isNotEmpty
        ? '''
          <tr>
            <td class="lbl">Quotation Ref</td>
            <td class="col">:</td>
            <td class="val">$quoteNoStr</td>
          </tr>
        '''
        : '';

    final extraDiscountHtml = _extraDiscount > 0
        ? '''
          <tr>
            <td style="text-align: left; color: #dc2626;">Extra Discount</td>
            <td style="text-align: right; color: #dc2626; font-weight: 500;">- ₹ ${_fmt(_extraDiscount).replaceAll('₹', '').trim()}</td>
          </tr>
        '''
        : '';

    final additionalChargesHtml = _additionalCharges > 0
        ? '''
          <tr>
            <td style="text-align: left; color: #333;">Additional Charges</td>
            <td style="text-align: right; font-weight: 500;">₹ ${_fmt(_additionalCharges).replaceAll('₹', '').trim()}</td>
          </tr>
        '''
        : '';

    final billToHtml = hasParty
        ? '''
          <div class="bill-badge">PARTY DETAILS</div>
          ${partyName.isNotEmpty ? '<div class="party-name">$partyName</div>' : ''}
          <div class="party-info">
            ${partyAddress.isNotEmpty ? '<div>$partyAddress</div>' : ''}
            ${partyMobile.isNotEmpty ? '<div>Mobile : $partyMobile</div>' : ''}
            ${partyGst.isNotEmpty ? '<div>GSTIN : $partyGst</div>' : ''}
            ${partyPan.isNotEmpty ? '<div>PAN Number : $partyPan</div>' : ''}
            ${placeOfSupply.isNotEmpty ? '<div>Place of Supply : $placeOfSupply</div>' : ''}
          </div>
        '''
        : '';

    final notesText = _notesCtrl.text.trim();
    final notesHtml = notesText.isNotEmpty
        ? '''
          <div style="margin-bottom: 12px; padding: 9px 12px; background: #FEFCE8; border: 1px solid #FEF08A; border-radius: 6px;">
            <div style="font-weight: bold; font-size: 10px; color: #854D0E; letter-spacing: 0.5px; margin-bottom: 4px;">NOTES / INSTRUCTIONS</div>
            <div style="font-size: 10px; line-height: 1.4; color: #713F12; white-space: pre-wrap;">
              $notesText
            </div>
          </div>
        '''
        : '';

    final payTermsHtml = _paymentTerms.isNotEmpty
        ? '<div style="margin-bottom: 12px; padding: 6px 10px; background: #F1F5F9; border-radius: 5px; font-size: 10px; border: 1px solid #E2E8F0;"><span style="color: #475569; font-weight: bold;">Payment Terms: </span><span style="color: #0F172A; font-weight: 600;">$_paymentTerms</span></div>'
        : '';

    final termsHtml = termsLines.isNotEmpty
        ? '''
          <div style="margin-top: 12px;">
            <div class="sec-title" style="margin-bottom: 5px;">TERMS AND CONDITIONS</div>
            <div style="font-size: 9.5px; line-height: 1.5; color: #334155;">
              $termsLines
            </div>
          </div>
        '''
        : '';

    final bankHtml = hasBank
        ? '''
          <div style="margin-bottom: 12px; padding: 10px 12px; background: #F8FAFC; border: 1px solid #E2E8F0; border-radius: 6px;">
            <div style="font-weight: bold; font-size: 10px; color: #0F172A; letter-spacing: 0.5px; margin-bottom: 6px;">COMPANY'S BANK DETAILS</div>
            <table style="font-size: 10px; line-height: 1.6; color: #0F172A; border-collapse: collapse; width: 100%;">
              ${bHolder.isNotEmpty ? '<tr><td style="width: 110px; color: #64748B; font-weight: 500;">A/C Holder Name</td><td style="width: 12px; font-weight: bold; color: #64748B;">:</td><td><b>$bHolder</b></td></tr>' : ''}
              ${bName.isNotEmpty ? '<tr><td style="color: #64748B; font-weight: 500;">Bank Name</td><td style="font-weight: bold; color: #64748B;">:</td><td>$bName</td></tr>' : ''}
              ${bAcc.isNotEmpty ? '<tr><td style="color: #64748B; font-weight: 500;">A/C No.</td><td style="font-weight: bold; color: #64748B;">:</td><td><b>$bAcc</b></td></tr>' : ''}
              ${bIfsc.isNotEmpty ? '<tr><td style="color: #64748B; font-weight: 500;">IFSC Code</td><td style="font-weight: bold; color: #64748B;">:</td><td>$bIfsc</td></tr>' : ''}
              ${bBranch.isNotEmpty ? '<tr><td style="color: #64748B; font-weight: 500;">Branch</td><td style="font-weight: bold; color: #64748B;">:</td><td>$bBranch</td></tr>' : ''}
            </table>
          </div>
        '''
        : '';

    final sigHtml = generateDocumentSignatureHtml(
      _docSettings,
      signatureData: _signatureData,
      signatoryName: _signatoryName,
      signatoryTitle: _signatoryTitle,
    );

    return '''
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="UTF-8">
        <title>Tax Invoice - $fullPiNo</title>
        <style>
          * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
            -webkit-print-color-adjust: exact !important;
            print-color-adjust: exact !important;
            color-adjust: exact !important;
          }
          body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
            font-size: 11px;
            color: #111;
            background: #fff;
            padding: 36px 40px;
          }
          .container { max-width: 860px; margin: 0 auto; }
          .title { text-align: center; font-size: 16px; font-weight: 800; letter-spacing: 2px; margin-bottom: 18px; }
          .top-row { display: flex; justify-content: flex-end; margin-bottom: 16px; }
          .meta-table { font-size: 11px; border-collapse: collapse; width: 280px; }
          .meta-table td { padding: 3px 4px; }
          .meta-table td.lbl { font-weight: bold; }
          .meta-table td.col { font-weight: bold; text-align: center; width: 12px; }
          .meta-table td.val { font-weight: bold; text-align: right; }
          .bill-badge {
            display: inline-block;
            background-color: #F3EBDD !important;
            padding: 3px 8px;
            font-size: 10px;
            font-weight: bold;
            letter-spacing: 0.8px;
            margin-bottom: 8px;
          }
          .party-name { font-size: 13px; font-weight: bold; margin-bottom: 4px; }
          .party-info { font-size: 11px; line-height: 1.45; color: #222; }
          table.items-table {
            width: 100%;
            border-collapse: collapse;
            margin-top: 22px;
            font-size: 11px;
            table-layout: fixed;
          }
          table.items-table th {
            background-color: #F3EBDD !important;
            padding: 8px 6px;
            font-weight: bold;
            font-size: 11px;
            letter-spacing: 0.5px;
            border: none;
            vertical-align: middle;
          }
          table.items-table td {
            vertical-align: top;
          }
          table.items-table .subtotal-bar td {
            background-color: #F3EBDD !important;
            font-weight: bold;
            padding: 7px 6px;
            border: none;
            vertical-align: middle;
          }
          .bottom-wrap { display: flex; justify-content: space-between; margin-top: 24px; gap: 30px; }
          .col-left { flex: 1.1; }
          .col-right { flex: 0.9; text-align: right; }
          .sec-title { font-weight: bold; font-size: 11px; margin-bottom: 6px; text-transform: uppercase; }
          .calc-table { width: 100%; border-collapse: collapse; font-size: 11px; margin-bottom: 12px; }
          .calc-table td { padding: 3px 0; }
          .calc-table .total-row td {
            font-weight: bold;
            font-size: 12px;
            border-top: 1px solid #222;
            border-bottom: 1px solid #222;
            padding: 5px 0;
          }
          @media print {
            body { padding: 0; }
            @page { margin: 12mm; size: auto; }
          }
        </style>
      </head>
      <body>
        <div class="container">
          ${generateDocumentHeaderHtml(_docSettings)}
          <div class="title">TAX INVOICE</div>
          
          <div class="top-row">
            <table class="meta-table">
              <tr>
                <td class="lbl">Invoice No.</td>
                <td class="col">:</td>
                <td class="val">$fullPiNo</td>
              </tr>
              <tr>
                <td class="lbl">Invoice Date</td>
                <td class="col">:</td>
                <td class="val">$invoiceDateStr</td>
              </tr>
              $dueDateHtml
              $poHtml
              $quoteHtml
            </table>
          </div>

          $billToHtml

          <table class="items-table">
            <thead>
              <tr>
                <th style="width: 44px; text-align: left; padding: 8px 6px 8px 10px; white-space: nowrap;">S.NO.</th>
                <th style="text-align: left; padding: 8px 6px;">ITEMS</th>
                <th style="width: 80px; text-align: center; padding: 8px 6px; white-space: nowrap;">HSN</th>
                <th style="width: 75px; text-align: center; padding: 8px 6px; white-space: nowrap;">MATERIAL</th>
                <th style="width: 65px; text-align: center; padding: 8px 6px; white-space: nowrap;">QTY.</th>
                <th style="width: 75px; text-align: right; padding: 8px 6px; white-space: nowrap;">RATE</th>
                <th style="width: 75px; text-align: right; padding: 8px 6px; white-space: nowrap;">TAX</th>
                <th style="width: 90px; text-align: right; padding: 8px 10px 8px 6px; white-space: nowrap;">AMOUNT</th>
              </tr>
            </thead>
            <tbody>
              $itemRowsHtml
              <tr class="subtotal-bar">
                <td style="padding: 7px 6px 7px 10px;"></td>
                <td style="font-weight: bold; text-align: left; padding: 7px 6px; white-space: nowrap;">SUBTOTAL</td>
                <td colspan="2" style="padding: 7px 6px;"></td>
                <td style="text-align: center; font-weight: bold; padding: 7px 6px; white-space: nowrap;">${totalQty == totalQty.roundToDouble() ? totalQty.toInt() : totalQty}</td>
                <td style="padding: 7px 6px;"></td>
                <td style="text-align: right; font-weight: bold; padding: 7px 6px; white-space: nowrap;">₹ $totalTaxStr</td>
                <td style="text-align: right; font-weight: bold; padding: 7px 10px 7px 6px; white-space: nowrap;">₹ $grandTotalStr</td>
              </tr>
            </tbody>
          </table>

          <div class="bottom-wrap">
            <div class="col-left">
              $bankHtml
              $payTermsHtml
              $notesHtml
              $termsHtml
            </div>

            <div class="col-right">
              <table class="calc-table">
                <tr>
                  <td style="text-align: left; color: #333;">Taxable Amount</td>
                  <td style="text-align: right; font-weight: 500;">₹ $taxableStr</td>
                </tr>
                $extraDiscountHtml
                $taxBreakdownHtml
                $additionalChargesHtml
                <tr class="total-row">
                  <td style="text-align: left;">Total Amount</td>
                  <td style="text-align: right;">₹ $grandTotalStr</td>
                </tr>
              </table>

              <div style="font-weight: bold; font-size: 10.5px; margin-bottom: 3px;">Total Amount (in words)</div>
              <div style="font-size: 10.5px; line-height: 1.35; color: #333; margin-bottom: 22px;">$words</div>

              $sigHtml
            </div>
          </div>
          ${generateDocumentFooterHtml(_docSettings)}
        </div>
      </body>
      </html>
    ''';
  }

  void _printSalesInvoice() {
    printHtmlDocument(_getSalesInvoiceTitle(), _getSalesInvoiceHtml());
  }

  // Helper form field builder
  Widget _buildField({
    required TextEditingController controller,
    String? hintText,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      onChanged: onChanged,
      style: TextStyle(fontSize: 13, color: priText, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(fontSize: 13, color: hintColor),
        filled: true,
        fillColor: lightBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
        suffixIcon: suffixIcon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.readOnlyPreview
        ? 'Sales Invoice Preview (${widget.existingInvoice?.invoiceNo ?? ''})'
        : (widget.existingInvoice != null
            ? 'Edit Sales Invoice (${widget.existingInvoice!.invoiceNo})'
            : 'Create Sales Invoice');

    return AppShell(
      pageTitle: title,
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 2,
      onBack: () {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacementNamed(context, '/sales/salesInvoice-invoices');
        }
      },
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Action Bar
                        _buildTopActionBar(),
                        const SizedBox(height: 20),

                        if (_isPreviewMode)
                          _buildPreviewDocument()
                        else ...[
                          // 1. Two-Box Header: Bill To & SalesInvoice Details
                          _buildHeaderTwoCards(),
                          const SizedBox(height: 24),

                          // 2. Line Items Table Card
                          _buildLineItemsCard(),
                          const SizedBox(height: 24),

                          // 3. Bottom Row: Left (Terms, Bank, Notes) & Right (Totals, Advance, Signature)
                          _buildBottomRow(),
                        ],
                      ],
                    ),
                  ),
                ),
                if (_saving)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withOpacity(0.55),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 28),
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
                              const SizedBox(height: 18),
                              TextWidget(
                                text: 'Saving Sales Invoice...',
                                fontsize: bodyMedium,
                                fontWeight: bold,
                                color: priText,
                              ),
                              const SizedBox(height: 6),
                              TextWidget(
                                text: 'Please wait while sales invoice details are saved.',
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
            ),
    );
  }

  // ── Top Action Bar ─────────────────────────────────────────────────────────
  Widget _buildTopActionBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Mode Toggle or Preview Label
          if (widget.readOnlyPreview)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: pri.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: pri.withValues(alpha: 0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.visibility_outlined, size: 16, color: pri),
                  const SizedBox(width: 8),
                  TextWidget(
                    text: 'Sales Invoice Preview Mode',
                    fontsize: 12,
                    fontWeight: FontWeight.bold,
                    color: pri,
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: lightBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  _buildModeBtn(label: 'Edit Mode', icon: Icons.edit_note_rounded, isSelected: !_isPreviewMode, onTap: () => setState(() => _isPreviewMode = false)),
                  _buildModeBtn(label: 'Preview Mode', icon: Icons.visibility_outlined, isSelected: _isPreviewMode, onTap: () => setState(() => _isPreviewMode = true)),
                ],
              ),
            ),

          // Actions
          Wrap(
            spacing: 10,
            children: [
              if (_isPreviewMode) ...[
                OutlinedButton.icon(
                  onPressed: _printSalesInvoice,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: pri,
                    side: BorderSide(color: pri),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.print_rounded, size: 16),
                  label: const Text('Print', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                ElevatedButton.icon(
                  onPressed: () => shareDocumentPdf(context, _getSalesInvoiceTitle(), _getSalesInvoiceHtml(), 'download'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pri,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('Download PDF', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                OutlinedButton.icon(
                  onPressed: () => shareDocumentPdf(context, _getSalesInvoiceTitle(), _getSalesInvoiceHtml(), 'whatsapp'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF25D366),
                    side: const BorderSide(color: Color(0xFF25D366)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.chat_rounded, size: 16),
                  label: const Text('WhatsApp', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                OutlinedButton.icon(
                  onPressed: () => shareDocumentPdf(context, _getSalesInvoiceTitle(), _getSalesInvoiceHtml(), 'email'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF3498DB),
                    side: const BorderSide(color: Color(0xFF3498DB)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.email_rounded, size: 16),
                  label: const Text('Email', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ] else ...[
                ElevatedButton.icon(
                  onPressed: _saving ? null : () => _saveInvoice(andNew: false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pri,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 2,
                  ),
                  icon: _saving
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.save_rounded, size: 16),
                  label: TextWidget(
                    text: _saving ? 'Saving...' : 'Save Sales Invoice',
                    fontsize: bodySmall,
                    fontWeight: bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModeBtn({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? pri : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: isSelected ? Colors.white : secText),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.white : priText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header Two Cards (Bill To & SalesInvoice Details) ──────────────────────────
  
  void _showQuickAddPartyDialog({String initialName = ''}) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: initialName);
    final gstCtrl = TextEditingController();
    final panCtrl = TextEditingController();
    final contactPersonCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final addressCtrl = TextEditingController();

    bool fetchingGst = false;
    bool savingParty = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDState) {
            Future<void> fetchGst() async {
              final raw = gstCtrl.text.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
              if (raw.length < 15) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: const Text('Please enter a 15-character GSTIN'), backgroundColor: Colors.red),
                );
                return;
              }
              setDState(() => fetchingGst = true);
              try {
                final details = await GstService.fetchGstDetails(raw);
                setDState(() {
                  gstCtrl.text = details.gstin;
                  if (details.companyName.isNotEmpty) nameCtrl.text = details.companyName;
                  if (details.panNumber.isNotEmpty) panCtrl.text = details.panNumber;
                  if (details.address != null && details.address!.isNotEmpty) addressCtrl.text = details.address!;
                  fetchingGst = false;
                });
              } catch (e) {
                setDState(() => fetchingGst = false);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('GST lookup failed: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            }

            Future<void> saveParty() async {
              if (!formKey.currentState!.validate()) return;
              setDState(() => savingParty = true);

              final newCust = CustomerModel(
                customerId: 'CUST-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
                name: nameCtrl.text.trim(),
                contactPerson: contactPersonCtrl.text.trim().isNotEmpty ? contactPersonCtrl.text.trim() : null,
                mobile: phoneCtrl.text.trim(),
                email: emailCtrl.text.trim().isNotEmpty ? emailCtrl.text.trim() : null,
                address: addressCtrl.text.trim().isNotEmpty ? addressCtrl.text.trim() : null,
                gstNumber: gstCtrl.text.trim().isNotEmpty ? gstCtrl.text.trim() : null,
                panNumber: panCtrl.text.trim().isNotEmpty ? panCtrl.text.trim() : null,
                type: 'Customer',
                createdAt: DateTime.now(),
              );

              try {
                await CustomerService.addCustomer(newCust);
                final updatedList = await CustomerService.getCustomers();
                if (mounted) {
                  setState(() {
                    _customers = updatedList.where((c) => c.type == 'Customer').toList();
                    _selectParty(newCust);
                  });
                }
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(Icons.check_circle, color: Colors.white, size: 16),
                          const SizedBox(width: 8),
                          Text('${newCust.name} added & selected!'),
                        ],
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                setDState(() => savingParty = false);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to add party: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            }

            return Dialog(
              backgroundColor: priBg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 600,
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.person_add_alt_1_rounded, color: pri, size: 20),
                                const SizedBox(width: 8),
                                TextWidget(text: 'Add New Party / Customer', fontsize: 16, fontWeight: FontWeight.bold, color: priText),
                              ],
                            ),
                            IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
                          ],
                        ),
                        Divider(color: borderColor, height: 20),

                        // GST Auto Fetch Row
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Headingtextwidget(text1: 'GSTIN (Optional Auto-Fill)'),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: gstCtrl,
                                    textCapitalization: TextCapitalization.characters,
                                    decoration: InputDecoration(
                                      hintText: '15-digit GSTIN',
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                onPressed: fetchingGst ? null : fetchGst,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: pri,
                                  foregroundColor: Colors.white,
                                  elevation: 1,
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: fetchingGst
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Icon(Icons.verified_outlined, size: 16),
                                label: const Text('Verify GST', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Company Name
                        Headingtextwidget(text1: 'Party / Company Name', text3: '*'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            hintText: 'Enter company or customer name',
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Company name is required' : null,
                        ),
                        const SizedBox(height: 12),

                        // PAN & Contact Person
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Headingtextwidget(text1: 'PAN Number'),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: panCtrl,
                                    textCapitalization: TextCapitalization.characters,
                                    decoration: InputDecoration(
                                      hintText: 'e.g. AAHCD7730N',
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Headingtextwidget(text1: 'Contact Person'),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: contactPersonCtrl,
                                    decoration: InputDecoration(
                                      hintText: 'Contact person name',
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Mobile & Email
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Headingtextwidget(text1: 'Mobile Number', text3: '*'),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: phoneCtrl,
                                    keyboardType: TextInputType.phone,
                                    decoration: InputDecoration(
                                      hintText: '10-digit mobile',
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    validator: (v) => v == null || v.trim().isEmpty ? 'Mobile number is required' : null,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Headingtextwidget(text1: 'Email Address'),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: InputDecoration(
                                      hintText: 'client@company.com',
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Address
                        Headingtextwidget(text1: 'Billing Address'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: addressCtrl,
                          maxLines: 2,
                          decoration: InputDecoration(
                            hintText: 'Full address (Street, City, State, Pincode)',
                            contentPadding: const EdgeInsets.all(10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Actions
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton(
                              onPressed: () => Navigator.pop(ctx),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: borderColor),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: const Text('Cancel'),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton.icon(
                              onPressed: savingParty ? null : saveParty,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: pri,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: savingParty
                                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : const Icon(Icons.check_rounded, size: 16),
                              label: Text(savingParty ? 'Saving...' : 'Save & Select Party', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showPartySelectorDialog() {
    String filter = '';
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDState) {
            final filtered = _customers.where((c) {
              final isCustomer = c.type.isEmpty || c.type.toLowerCase() == 'customer' || c.type.toLowerCase() == 'both';
              if (!isCustomer) return false;
              final q = filter.toLowerCase();
              return c.name.toLowerCase().contains(q) ||
                  (c.gstNumber ?? '').toLowerCase().contains(q) ||
                  c.mobile.toLowerCase().contains(q) ||
                  (c.address ?? '').toLowerCase().contains(q);
            }).toList();

            return Dialog(
              backgroundColor: priBg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 550,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.business_rounded, color: pri, size: 20),
                            const SizedBox(width: 8),
                            TextWidget(text: 'Select Registered Party', fontsize: bodyLarge, fontWeight: bold, color: priText),
                          ],
                        ),
                        Row(
                          children: [
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _showQuickAddPartyDialog();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: pri,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.add_rounded, size: 16),
                              label: const Text('Add New Party', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 8),
                            IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'Search by party name, GSTIN, mobile...',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onChanged: (v) => setDState(() => filter = v),
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 340),
                      child: filtered.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.person_search_rounded, size: 42, color: hintColor),
                                    const SizedBox(height: 8),
                                    TextWidget(text: 'No matching party found', fontsize: bodyMedium, color: secText),
                                    const SizedBox(height: 12),
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        _showQuickAddPartyDialog(initialName: filter);
                                      },
                                      icon: const Icon(Icons.add, size: 16),
                                      label: Text('Add "$filter" as New Party'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: pri,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                              itemBuilder: (context, idx) {
                                final cust = filtered[idx];
                                final isSelected = _selectedCustomer?.customerId == cust.customerId;
                                return ListTile(
                                  tileColor: isSelected ? pri.withValues(alpha: 0.06) : null,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(cust.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      ),
                                      if (cust.gstNumber != null && cust.gstNumber!.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEFF6FF),
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: const Color(0xFFBFDBFE)),
                                          ),
                                          child: Text('GST: ${cust.gstNumber}', style: const TextStyle(fontSize: 10, color: Color(0xFF1E40AF), fontWeight: FontWeight.bold)),
                                        ),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Row(
                                      children: [
                                        Icon(Icons.phone_outlined, size: 12, color: secText),
                                        const SizedBox(width: 4),
                                        Text(cust.mobile.isNotEmpty ? cust.mobile : 'No Mobile', style: TextStyle(fontSize: 11, color: secText)),
                                        if (cust.address != null && cust.address!.isNotEmpty) ...[
                                          const SizedBox(width: 12),
                                          Icon(Icons.location_on_outlined, size: 12, color: secText),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              cust.address!,
                                              style: TextStyle(fontSize: 11, color: secText),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Colors.grey),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _selectParty(cust);
                                  },
                                );
                              },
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


Widget _buildHeaderTwoCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 800;
        return Flex(
          direction: isMobile ? Axis.vertical : Axis.horizontal,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: Bill To Customer
            Expanded(
              flex: isMobile ? 0 : 5,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: priBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.business_rounded, size: 18, color: pri),
                            const SizedBox(width: 8),
                            TextWidget(text: 'Bill To (Customer Details)', fontsize: bodyMedium, fontWeight: bold, color: priText),
                          ],
                        ),
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: _showQuickAddPartyDialog,
                              icon: const Icon(Icons.person_add_alt_1_rounded, size: 14),
                              label: const Text('Add New Party', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 4),
                            TextButton.icon(
                              onPressed: _showPartySelectorDialog,
                              icon: const Icon(Icons.search_rounded, size: 14),
                              label: Text(_selectedCustomer == null ? 'Select Existing Party' : 'Change Party', style: const TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Divider(color: borderColor, height: 20),

                    if (_isPartyPopulated) ...[
                      const Headingtextwidget(text1: 'Customer Name', text3: '*'),
                      const SizedBox(height: 6),
                      InputTextField(
                        controller: _partyNameCtrl,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'Enter or select customer name',
                        validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Headingtextwidget(text1: 'Customer GSTIN'),
                                const SizedBox(height: 6),
                                InputTextField(
                                  controller: _partyGstCtrl,
                                  enabled: true,
                                  hintText: 'e.g. 27AAAAA0000A1Z5',
                                  onChanged: (_) => setState(() {}),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Headingtextwidget(text1: 'PAN No.'),
                                const SizedBox(height: 6),
                                InputTextField(
                                  controller: _partyPanCtrl,
                                  enabled: true,
                                  hintText: 'e.g. AAAAA0000A',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      const Headingtextwidget(text1: 'Billing Address'),
                      const SizedBox(height: 6),
                      InputTextField(
                        controller: _partyAddressCtrl,
                        enabled: true,
                        hintText: 'Full office/factory address with Pincode...',
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Headingtextwidget(text1: 'Place of Supply (State)'),
                                const SizedBox(height: 6),
                                InputTextField(
                                  controller: _placeOfSupplyCtrl,
                                  enabled: true,
                                  hintText: 'e.g. 27 - Maharashtra',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Headingtextwidget(text1: 'Phone / Mobile'),
                                const SizedBox(height: 6),
                                InputTextField(
                                  controller: _partyMobileCtrl,
                                  enabled: true,
                                  hintText: 'e.g. +91 9876543210',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.business_rounded, size: 40, color: hintColor.withValues(alpha: 0.5)),
                            const SizedBox(height: 12),
                            TextWidget(
                              text: 'No customer details added yet',
                              fontsize: bodyMedium,
                              fontWeight: bold,
                              color: priText,
                            ),
                            const SizedBox(height: 6),
                            TextWidget(
                              text: 'Please select an existing customer or add a new one to populate billing information.',
                              fontsize: bodySmall,
                              color: secText,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            if (!isMobile) const SizedBox(width: 24),
            if (isMobile) const SizedBox(height: 20),

            // Right: SalesInvoice Invoice Details
            Expanded(
              flex: isMobile ? 0 : 5,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: priBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.receipt_long_rounded, size: 18, color: pri),
                        const SizedBox(width: 8),
                        TextWidget(text: 'Sales Invoice Details', fontsize: bodyMedium, fontWeight: bold, color: priText),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // SalesInvoice No. Field
                    Row(
                      children: [
                        const Headingtextwidget(text1: 'Sales Invoice No.'),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: pri.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: pri.withValues(alpha: 0.2)),
                          ),
                          child: Text(
                            'AUTO',
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: pri),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: borderColor),
                        borderRadius: BorderRadius.circular(8),
                        color: lightBg,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextWidget(
                            text: '${_prefixCtrl.text}${_numberCtrl.text}',
                            fontsize: bodyMedium,
                            fontWeight: bold,
                            color: priText,
                          ),
                          Icon(Icons.lock_outline_rounded, size: 16, color: hintColor),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Invoice Date & Due Date Row
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Headingtextwidget(text1: 'Invoice Date', text3: '*'),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _invoiceDate,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (picked != null) setState(() => _invoiceDate = picked);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: borderColor),
                                    borderRadius: BorderRadius.circular(8),
                                    color: lightBg,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(_fmtDate(_invoiceDate), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                      Icon(Icons.calendar_today_rounded, size: 16, color: hintColor),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Headingtextwidget(text1: 'Due / Dispatch Date'),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _dueDate ?? _invoiceDate.add(const Duration(days: 15)),
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (picked != null) setState(() => _dueDate = picked);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: borderColor),
                                    borderRadius: BorderRadius.circular(8),
                                    color: lightBg,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        _dueDate != null ? _fmtDate(_dueDate!) : 'Select Date',
                                        style: TextStyle(fontSize: 13, fontWeight: _dueDate != null ? FontWeight.w600 : FontWeight.normal, color: _dueDate != null ? priText : hintColor),
                                      ),
                                      Icon(Icons.calendar_today_rounded, size: 16, color: hintColor),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Payment Terms Dropdown
                    const Headingtextwidget(text1: 'Payment Terms'),
                    const SizedBox(height: 6),
                    TextFormField(
                      initialValue: _paymentTerms,
                      decoration: InputDecoration(
                        hintText: 'Enter Payment Terms (e.g. 100% Advance before dispatch)',
                        filled: true,
                        fillColor: lightBg,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      onChanged: (v) => _paymentTerms = v,
                    ),
                    const SizedBox(height: 12),

                    // PO No. & Quotation Import Row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(
                                height: 24,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Headingtextwidget(text1: 'Customer PO / Ref No.'),
                                ),
                              ),
                              const SizedBox(height: 6),
                              _buildField(
                                controller: _poNoCtrl,
                                hintText: 'e.g. PO-2026-9812',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 24,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Headingtextwidget(text1: 'Quotation / Proforma Ref'),
                                    if (_quoteNoCtrl.text.isNotEmpty)
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        icon: const Icon(Icons.close_rounded, size: 16, color: Colors.red),
                                        tooltip: 'Clear Reference',
                                        onPressed: () {
                                          setState(() {
                                            _quoteNoCtrl.clear();
                                            _proformaId = null;
                                          });
                                        },
                                      )
                                    else Row(
                                      children: [
                                        if (_allQuotations.isNotEmpty)
                                          PopupMenuButton<QuotationModel>(
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            icon: Icon(Icons.request_quote_outlined, size: 16, color: pri),
                                            tooltip: 'Import Items from Quotation',
                                            itemBuilder: (_) => _allQuotations.map((q) => PopupMenuItem(
                                              value: q,
                                              child: Text('${q.quoteNo} - ${q.partyName}', style: const TextStyle(fontSize: 12)),
                                            )).toList(),
                                            onSelected: _importQuotationItems,
                                          ),
                                        const SizedBox(width: 8),
                                        if (_allProformas.isNotEmpty)
                                          PopupMenuButton<ProformaModel>(
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            icon: Icon(Icons.receipt_long_outlined, size: 16, color: pri),
                                            tooltip: 'Import Items from Proforma Invoice',
                                            itemBuilder: (_) => _allProformas.map((p) => PopupMenuItem(
                                              value: p,
                                              child: Text('${p.piNo} - ${p.partyName}', style: const TextStyle(fontSize: 12)),
                                            )).toList(),
                                            onSelected: _importProformaItems,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              _buildField(
                                controller: _quoteNoCtrl,
                                hintText: 'e.g. TH/Q/26-27/1 or PI-2026-0001',
                                onChanged: (_) => setState(() {}),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ── Line Items Card ────────────────────────────────────────────────────────
  Widget _buildLineItemsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.format_list_bulleted_rounded, size: 18, color: pri),
                  const SizedBox(width: 8),
                  TextWidget(text: 'SalesInvoice Line Items', fontsize: bodyMedium, fontWeight: bold, color: priText),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _showItemMasterSelectorDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: pri,
                  foregroundColor: Colors.white,
                  elevation: 1,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add Item', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Responsive Table
          LayoutBuilder(
            builder: (context, constraints) {
              final double tableWidth = constraints.maxWidth < 1040 ? 1040.0 : constraints.maxWidth;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableWidth,
                  child: Column(
                    children: [
                      // Table Header
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: lightBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: borderColor),
                        ),
                        child: const Row(
                          children: [
                            SizedBox(width: 32, child: Text('NO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            Expanded(child: Text('ITEM & SUB-DESCRIPTION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 80, child: Text('HSN CODE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 80, child: Text('MATERIAL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 100, child: Text('DRAWING NO.', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 100, child: Text('QTY & UNIT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 85, child: Text('RATE (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 85, child: Text('DISC (%)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 85, child: Text('GST (%)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 90, child: Text('TOTAL (₹)', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 32),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Table Rows
                      _items.isEmpty
                          ? Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 36),
                              decoration: BoxDecoration(
                                color: priBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.inventory_2_outlined, size: 36, color: hintColor),
                                  const SizedBox(height: 8),
                                  TextWidget(text: 'No items in sales Invoice', fontsize: bodyMedium, fontWeight: bold, color: priText),
                                  const SizedBox(height: 4),
                                  TextWidget(text: 'Click "Add Item" above to select from Items Master', fontsize: bodySmall, color: secText),
                                ],
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _items.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (context, idx) {
                                final item = _items[idx];
                                return _SalesInvoiceLineItemRow(
                                  key: ObjectKey(item),
                                  index: idx,
                                  item: item,
                                  availableUnits: _availableUnits,
                                  onChanged: () => setState(() => _recalculateItems()),
                                  onDelete: () => setState(() => _items.removeAt(idx)),
                                );
                              },
                            ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ── Item Master Selector Dialog ────────────────────────────────────────────
  void _showItemMasterSelectorDialog() {
    showDialog(
      context: context,
      builder: (_) => _SalesItemMasterSelectorDialog(
        masterItems: _masterItems,
        onItemsSelected: (selectedItems) {
          setState(() {
            for (final master in selectedItems) {
              final drawing = master.drawingNo.trim();
              final price = master.sellingPrice > 0 ? master.sellingPrice : master.rate;
              final unitStr = master.unit.isNotEmpty ? master.unit : 'PCS';
              _items.add(SalesItem(
                description: master.name,
                hsn: master.hsn,
                material: master.grade,
                drawingNo: drawing,
                qty: 1,
                unit: unitStr,
                rate: price,
                discPercent: master.discount,
                gstPercent: 18.0,
                taxAmount: 0.0,
                amount: price,
              ));
            }
          });
        },
      ),
    );
  }

  // ── Bottom Row (Terms, Bank, Totals & Signature) ───────────────────────────
  Widget _buildBottomRow() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 800;
        return Flex(
          direction: isMobile ? Axis.vertical : Axis.horizontal,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: Terms, Bank Details & Notes
            Expanded(
              flex: isMobile ? 0 : 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Bank Details Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.account_balance_rounded, size: 16, color: pri),
                            const SizedBox(width: 8),
                            TextWidget(text: 'Bank Details for Advance Payment', fontsize: bodyMedium, fontWeight: bold, color: priText),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Headingtextwidget(text1: 'Account Holder Name'),
                                  const SizedBox(height: 4),
                                  _buildField(controller: _bankHolderCtrl, hintText: 'e.g. Techno Hands'),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Headingtextwidget(text1: 'Bank Name'),
                                  const SizedBox(height: 4),
                                  _buildField(controller: _bankNameCtrl, hintText: 'e.g. HDFC Bank'),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Headingtextwidget(text1: 'Account No.'),
                                  const SizedBox(height: 4),
                                  _buildField(controller: _bankAccCtrl, hintText: 'Account Number'),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Headingtextwidget(text1: 'IFSC Code'),
                                  const SizedBox(height: 4),
                                  _buildField(controller: _bankIfscCtrl, hintText: 'IFSC Code'),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Headingtextwidget(text1: 'Branch Name'),
                                  const SizedBox(height: 4),
                                  _buildField(controller: _bankBranchCtrl, hintText: 'Branch Name / City'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Terms & Conditions Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: priBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.gavel_rounded, size: 16, color: pri),
                                const SizedBox(width: 8),
                                TextWidget(text: 'Terms & Conditions', fontsize: bodyMedium, fontWeight: bold, color: priText),
                              ],
                            ),
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_horiz_rounded, size: 18),
                              itemBuilder: (_) => [
                                const PopupMenuItem(value: 'standard', child: Text('Reset to Standard Terms', style: TextStyle(fontSize: 12))),
                                const PopupMenuItem(value: '100_adv', child: Text('100% Advance Terms', style: TextStyle(fontSize: 12))),
                              ],
                              onSelected: (v) {
                                if (v == '100_adv') {
                                  _termsCtrl.text = [
                                    '• 100% advance payment against Sales Invoice before material dispatch.',
                                    '• Production/Dispatch will be scheduled upon receipt of advance credit in bank.',
                                    '• Goods once sold will not be accepted back or exchanged under any circumstances.',
                                    '• Subject to Satna (M.P.) jurisdiction only.',
                                  ].join('\n');
                                } else if (v == 'standard') {
                                  _termsCtrl.text = _docSettings.termsAndConditions.isNotEmpty
                                      ? _docSettings.termsAndConditions
                                      : _docSettings.quotationTerms;
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildField(
                          controller: _termsCtrl,
                          hintText: 'Enter line-by-line terms & conditions...',
                          maxLines: 5,
                        ),
                        const SizedBox(height: 12),
                        const Headingtextwidget(text1: 'Public Notes / Instructions'),
                        const SizedBox(height: 6),
                        _buildField(
                          controller: _notesCtrl,
                          hintText: 'Enter notes visible to client on the invoice...',
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (!isMobile) const SizedBox(width: 24),
            if (isMobile) const SizedBox(height: 20),

            // Right: Financial Summary, Totals & Authorized Signature
            Expanded(
              flex: isMobile ? 0 : 4,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: priBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.calculate_rounded, size: 18, color: pri),
                        const SizedBox(width: 8),
                        TextWidget(text: 'Financial Summary', fontsize: bodyMedium, fontWeight: bold, color: priText),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Subtotal
                    _summaryRow(title: 'Taxable Subtotal', value: _fmt(_taxableAmount)),
                    if (_totalDiscount > 0)
                      _summaryRow(title: 'Total Line Discount', value: '- ${_fmt(_totalDiscount)}', isNegative: true),

                    // Extra Discount
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Extra Cash Discount (₹)', style: TextStyle(fontSize: 12, color: secText)),
                          SizedBox(
                            width: 90,
                            height: 32,
                            child: TextField(
                              controller: _discountCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              decoration: InputDecoration(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Divider(height: 16),

                    // Taxes
                    Builder(
                      builder: (context) {
                        final gstPercentages = _items.map((i) => i.gstPercent).where((p) => p > 0).toSet().toList();
                        String igstLabel = 'Integrated GST (IGST)';
                        String cgstLabel = 'Central GST (CGST)';
                        String sgstLabel = 'State GST (SGST)';
                        if (gstPercentages.length == 1) {
                          final p = gstPercentages.first;
                          final pStr = p == p.roundToDouble() ? p.toInt().toString() : p.toString();
                          final half = p / 2;
                          final halfStr = half == half.roundToDouble() ? half.toInt().toString() : half.toString();
                          igstLabel = 'Integrated GST (IGST @ $pStr%)';
                          cgstLabel = 'Central GST (CGST @ $halfStr%)';
                          sgstLabel = 'State GST (SGST @ $halfStr%)';
                        } else if (gstPercentages.length > 1) {
                          final rates = gstPercentages.map((p) => p == p.roundToDouble() ? '${p.toInt()}%' : '$p%').join(', ');
                          final halfRates = gstPercentages.map((p) {
                            final half = p / 2;
                            return half == half.roundToDouble() ? '${half.toInt()}%' : '$half%';
                          }).join(', ');
                          igstLabel = 'Integrated GST (IGST @ $rates)';
                          cgstLabel = 'Central GST (CGST @ $halfRates)';
                          sgstLabel = 'State GST (SGST @ $halfRates)';
                        } else if (_taxableAmount > 0 && _totalTax > 0) {
                          final effP = (_totalTax / _taxableAmount) * 100;
                          final pStr = effP == effP.roundToDouble() ? effP.toInt().toString() : effP.toStringAsFixed(1);
                          final half = effP / 2;
                          final halfStr = half == half.roundToDouble() ? half.toInt().toString() : half.toStringAsFixed(1);
                          igstLabel = 'Integrated GST (IGST @ $pStr%)';
                          cgstLabel = 'Central GST (CGST @ $halfStr%)';
                          sgstLabel = 'State GST (SGST @ $halfStr%)';
                        }
                        if (_isInterState) {
                          return _summaryRow(title: igstLabel, value: _fmt(_totalTax));
                        } else {
                          return Column(
                            children: [
                              _summaryRow(title: cgstLabel, value: _fmt(_totalTax / 2)),
                              _summaryRow(title: sgstLabel, value: _fmt(_totalTax / 2)),
                            ],
                          );
                        }
                      },
                    ),

                    // Additional Charges
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Freight / Packing (₹)', style: TextStyle(fontSize: 12, color: secText)),
                          SizedBox(
                            width: 90,
                            height: 32,
                            child: TextField(
                              controller: _additionalChargesCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              decoration: InputDecoration(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: borderColor)),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Auto Round Off Checkbox
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Auto Round Off', style: TextStyle(fontSize: 12, color: secText)),
                        Checkbox(
                          value: _autoRoundOff,
                          activeColor: pri,
                          onChanged: (v) => setState(() => _autoRoundOff = v ?? false),
                        ),
                      ],
                    ),

                    const Divider(height: 20),

                    // Grand Total
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: pri.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: pri.withValues(alpha: 0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Grand Total', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: pri)),
                              Text(_fmt(_calculatedGrandTotal), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: pri)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _numberToWords(_calculatedGrandTotal),
                            style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: secText),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Authorized Signature Card
                    TextWidget(text: 'Authorized Signature', fontsize: bodySmall, fontWeight: bold, color: secText),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: lightBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSignatureWidget(_signatureData, height: 50),
                          const SizedBox(height: 6),
                          TextWidget(
                            text: '$_signatoryName${_signatoryTitle.isNotEmpty ? " ($_signatoryTitle)" : ""}',
                            fontsize: 11,
                            fontWeight: semiBold,
                            color: priText,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _summaryRow({required String title, required String value, bool isNegative = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: TextStyle(fontSize: 12, color: secText)),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isNegative ? Colors.red : priText,
            ),
          ),
        ],
      ),
    );
  }

  // ── Live Printable Document Preview ────────────────────────────────────────
  Widget _buildPreviewDocument() {
    final fullPiNo = '${_prefixCtrl.text}${_numberCtrl.text}';
    final invoiceDateStr = _fmtNumericDate(_invoiceDate);
    final dueDateStr = _dueDate != null ? _fmtNumericDate(_dueDate!) : invoiceDateStr;

    final partyName = _partyNameCtrl.text.trim().isNotEmpty ? _partyNameCtrl.text.trim().toUpperCase() : '';
    final partyAddr = _partyAddressCtrl.text.trim();
    final partyMobile = _partyMobileCtrl.text.trim();
    final partyGst = _partyGstCtrl.text.trim();
    final partyPan = _partyPanCtrl.text.trim();
    final placeOfSupply = _placeOfSupplyCtrl.text.trim();
    final poNumber = _poNoCtrl.text.trim();

    final isInterState = _isInterState;
    final taxable = _taxableAmount;
    final totalTax = _totalTax;
    final grandTotal = _calculatedGrandTotal;
    final amountWords = _numberToWords(grandTotal);

    final totalQty = _items.fold<double>(0, (s, i) => s + i.qty);
    final taxableStr = _fmt(taxable).replaceAll('₹', '').trim();
    final totalTaxStr = _fmt(totalTax).replaceAll('₹', '').trim();
    final totalAmountStr = _fmt(grandTotal).replaceAll('₹', '').trim();

    Widget _buildMetaRow(String label, String value) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            SizedBox(
              width: 110,
              child: Text(
                label,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
            ),
            const Text(':', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black87)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black),
              ),
            ),
          ],
        ),
      );
    }

    return Center(
      child: Container(
        width: 860,
        margin: const EdgeInsets.symmetric(vertical: 20),
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 36),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 20, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Universal Letterhead Header
            DocumentHeaderWidget(docSettings: _docSettings),
            const SizedBox(height: 10),

            // Centered Title
            const Center(
              child: Text(
                'TAX INVOICE',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.0,
                  color: Colors.black,
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Top Metadata Table (Right Aligned)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(), // Spacer
                SizedBox(
                  width: 300,
                  child: Column(
                    children: [
                      _buildMetaRow('Invoice No.', fullPiNo),
                      _buildMetaRow('Invoice Date', invoiceDateStr),
                      _buildMetaRow('Due Date', dueDateStr),
                      if (poNumber.isNotEmpty) _buildMetaRow('PO Reference', poNumber),
                      if (placeOfSupply.isNotEmpty) _buildMetaRow('Place of Supply', placeOfSupply),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // BILL TO Badge & Details
            if (partyName.isNotEmpty || partyAddr.isNotEmpty || partyMobile.isNotEmpty || partyGst.isNotEmpty || partyPan.isNotEmpty || placeOfSupply.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: const BoxDecoration(
                  color: Color(0xFFF3EBDD),
                ),
                child: const Text(
                  'BILL TO',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: Colors.black87,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Party Details
              if (partyName.isNotEmpty)
                Text(
                  partyName,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black),
                ),
              if (partyAddr.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3, bottom: 2),
                  child: Text(partyAddr, style: const TextStyle(fontSize: 11, height: 1.4, color: Colors.black87)),
                ),
              if (partyMobile.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('Mobile : $partyMobile', style: const TextStyle(fontSize: 11, height: 1.4, color: Colors.black87)),
                ),
              if (partyGst.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('GSTIN : $partyGst', style: const TextStyle(fontSize: 11, height: 1.4, color: Colors.black87)),
                ),
              if (partyPan.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('PAN Number : $partyPan', style: const TextStyle(fontSize: 11, height: 1.4, color: Colors.black87)),
                ),
              if (placeOfSupply.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('Place of Supply : $placeOfSupply', style: const TextStyle(fontSize: 11, height: 1.4, color: Colors.black87)),
                ),
              const SizedBox(height: 22),
            ],

            // Items Table Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: const BoxDecoration(
                color: Color(0xFFF3EBDD),
              ),
              child: Row(
                children: const [
                  SizedBox(width: 36, child: Text('S.NO.', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                  SizedBox(width: 8),
                  Expanded(flex: 3, child: Text('ITEMS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                  SizedBox(width: 8),
                  SizedBox(width: 75, child: Text('HSN', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                  SizedBox(width: 8),
                  SizedBox(width: 70, child: Text('MATERIAL', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                  SizedBox(width: 8),
                  SizedBox(width: 60, child: Text('QTY.', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                  SizedBox(width: 8),
                  SizedBox(width: 70, child: Text('RATE', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                  SizedBox(width: 8),
                  SizedBox(width: 75, child: Text('TAX', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                  SizedBox(width: 8),
                  SizedBox(width: 85, child: Text('AMOUNT', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                ],
              ),
            ),

            // Items List
            ..._items.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              final netRate = item.rate * (1 - item.discPercent / 100);
              final base = item.qty * netRate;
              final tax = base * (item.gstPercent / 100);
              final total = base + tax;

              final rateStr = _fmt(item.rate).replaceAll('₹', '').trim();
              final taxStr = _fmt(tax).replaceAll('₹', '').trim();
              final amtStr = _fmt(total).replaceAll('₹', '').trim();
              final qtyStr = item.qty == item.qty.roundToDouble() ? item.qty.toInt().toString() : item.qty.toString();
              final gstPct = item.gstPercent == item.gstPercent.roundToDouble() ? item.gstPercent.toInt().toString() : item.gstPercent.toString();

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFF3EBDD), width: 1)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 36,
                      child: Text(
                        '${idx + 1}',
                        style: const TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.description.toUpperCase(),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black),
                          ),
                          if (item.material.isNotEmpty || item.drawingNo.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                [if (item.material.isNotEmpty) 'Material: ${item.material}', if (item.drawingNo.isNotEmpty) 'Drg: ${item.drawingNo}'].join(' | '),
                                style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 75,
                      child: Text(
                        item.hsn.isEmpty ? '-' : item.hsn,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 70,
                      child: Text(
                        item.material.isEmpty ? '-' : item.material,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 60,
                      child: Text(
                        '$qtyStr ${item.unit}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 70,
                      child: Text(
                        rateStr,
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 75,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(taxStr, style: const TextStyle(fontSize: 11, color: Colors.black87)),
                          Text('($gstPct%)', style: const TextStyle(fontSize: 9, color: Color(0xFF64748B))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 85,
                      child: Text(
                        amtStr,
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black),
                      ),
                    ),
                  ],
                ),
              );
            }),

            // Subtotal Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: const BoxDecoration(
                color: Color(0xFFF3EBDD),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 36),
                  const SizedBox(width: 8),
                  const Expanded(
                    flex: 3,
                    child: Text('SUBTOTAL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black)),
                  ),
                  const SizedBox(width: 8),
                  const SizedBox(width: 75),
                  const SizedBox(width: 8),
                  const SizedBox(width: 70),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 60,
                    child: Text(
                      totalQty == totalQty.roundToDouble() ? totalQty.toInt().toString() : totalQty.toString(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const SizedBox(width: 70),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 75,
                    child: Text(
                      '₹ $totalTaxStr',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 85,
                    child: Text(
                      '₹ $totalAmountStr',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Bottom Section: Terms & Conditions (Left) & Tax Breakdown (Right)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left: Terms, Bank Details & Amount In Words
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Amount in words
                      if (amountWords.isNotEmpty) ...[
                        Text(
                          'Amount in Words: INR ${amountWords.endsWith('Only') ? amountWords : '$amountWords Only'}',
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, fontStyle: FontStyle.italic, color: Color(0xFF0F172A)),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Bank Details Card
                      Builder(
                        builder: (context) {
                          final bHolder = _bankHolderCtrl.text.isNotEmpty ? _bankHolderCtrl.text : _docSettings.bankHolderName;
                          final bName = _bankNameCtrl.text.isNotEmpty ? _bankNameCtrl.text : _docSettings.bankName;
                          final bAcc = _bankAccCtrl.text.isNotEmpty ? _bankAccCtrl.text : _docSettings.bankAccountNo;
                          final bIfsc = _bankIfscCtrl.text.isNotEmpty ? _bankIfscCtrl.text : _docSettings.bankIfsc;
                          final bBranch = _bankBranchCtrl.text.isNotEmpty ? _bankBranchCtrl.text : _docSettings.bankBranch;
                          final hasBank = bName.isNotEmpty || bAcc.isNotEmpty || bIfsc.isNotEmpty;

                          if (!hasBank) return const SizedBox.shrink();

                          TableRow bankRow(String label, String val, {bool isBold = false}) {
                            return TableRow(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3.5),
                                  child: Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                                ),
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 3.5),
                                  child: Text(':', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.bold)),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3.5),
                                  child: Text(val, style: TextStyle(fontSize: 10, fontWeight: isBold ? FontWeight.bold : FontWeight.w600, color: const Color(0xFF0F172A))),
                                ),
                              ],
                            );
                          }

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: const [
                                    Icon(Icons.account_balance_rounded, size: 13, color: Color(0xFF0F172A)),
                                    SizedBox(width: 6),
                                    Text(
                                      "COMPANY'S BANK DETAILS",
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.6, color: Color(0xFF0F172A)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Table(
                                  columnWidths: const {
                                    0: FixedColumnWidth(110),
                                    1: FixedColumnWidth(12),
                                    2: FlexColumnWidth(),
                                  },
                                  children: [
                                    if (bHolder.isNotEmpty) bankRow('A/C Holder Name', bHolder, isBold: true),
                                    if (bName.isNotEmpty) bankRow('Bank Name', bName),
                                    if (bAcc.isNotEmpty) bankRow('A/C No.', bAcc, isBold: true),
                                    if (bIfsc.isNotEmpty) bankRow('IFSC Code', bIfsc),
                                    if (bBranch.isNotEmpty) bankRow('Branch', bBranch),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      // Payment Terms
                      if (_paymentTerms.isNotEmpty) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Text('Payment Terms: ', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                              Expanded(
                                child: Text(_paymentTerms, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Notes / Instructions Card
                      if (_notesCtrl.text.trim().isNotEmpty) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEFCE8),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFEF08A)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: const [
                                  Icon(Icons.notes_rounded, size: 13, color: Color(0xFF854D0E)),
                                  SizedBox(width: 6),
                                  Text(
                                    'NOTES / INSTRUCTIONS',
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5, color: Color(0xFF854D0E)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _notesCtrl.text.trim(),
                                style: const TextStyle(fontSize: 10, height: 1.4, color: Color(0xFF713F12)),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const Text(
                        'TERMS AND CONDITIONS',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, letterSpacing: 0.5, color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 6),
                      ...(_termsCtrl.text.isNotEmpty ? _termsCtrl.text : _docSettings.termsAndConditions)
                          .split('\n')
                          .where((t) => t.trim().isNotEmpty)
                          .map((term) {
                            final trimmed = term.trim();
                            final hasPrefix = RegExp(r'^(\d+[\.\)]|•|-|\*)\s*').hasMatch(trimmed);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 3.5),
                              child: Text(
                                hasPrefix ? trimmed : '• $trimmed',
                                style: const TextStyle(fontSize: 9.5, height: 1.35, color: Color(0xFF334155)),
                              ),
                            );
                          }),
                    ],
                  ),
                ),
                const SizedBox(width: 32),

                // Right: Tax Breakdown & Total
                Expanded(
                  flex: 4,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Taxable Amount', style: TextStyle(fontSize: 11, color: Color(0xFF475569))),
                            Text('₹ $taxableStr', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black)),
                          ],
                        ),
                      ),
                      Builder(
                        builder: (context) {
                          final gstPercentages = _items.map((i) => i.gstPercent).where((p) => p > 0).toSet().toList();
                          String igstLabel = 'IGST';
                          String cgstLabel = 'CGST';
                          String sgstLabel = 'SGST';
                          if (gstPercentages.length == 1) {
                            final p = gstPercentages.first;
                            final pStr = p == p.roundToDouble() ? p.toInt().toString() : p.toString();
                            final half = p / 2;
                            final halfStr = half == half.roundToDouble() ? half.toInt().toString() : half.toString();
                            igstLabel = 'IGST @ $pStr%';
                            cgstLabel = 'CGST @ $halfStr%';
                            sgstLabel = 'SGST @ $halfStr%';
                          } else if (gstPercentages.length > 1) {
                            final rates = gstPercentages.map((p) => p == p.roundToDouble() ? '${p.toInt()}%' : '$p%').join(', ');
                            final halfRates = gstPercentages.map((p) {
                              final half = p / 2;
                              return half == half.roundToDouble() ? '${half.toInt()}%' : '$half%';
                            }).join(', ');
                            igstLabel = 'IGST ($rates)';
                            cgstLabel = 'CGST ($halfRates)';
                            sgstLabel = 'SGST ($halfRates)';
                          } else if (taxable > 0 && totalTax > 0) {
                            final effP = (totalTax / taxable) * 100;
                            final pStr = effP == effP.roundToDouble() ? effP.toInt().toString() : effP.toStringAsFixed(1);
                            final half = effP / 2;
                            final halfStr = half == half.roundToDouble() ? half.toInt().toString() : half.toStringAsFixed(1);
                            igstLabel = 'IGST @ $pStr%';
                            cgstLabel = 'CGST @ $halfStr%';
                            sgstLabel = 'SGST @ $halfStr%';
                          }
                          if (isInterState) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(igstLabel, style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
                                  Text('₹ $totalTaxStr', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black)),
                                ],
                              ),
                            );
                          } else {
                            return Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(cgstLabel, style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
                                      Text('₹ ${_fmt(totalTax / 2).replaceAll('₹', '').trim()}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black)),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(sgstLabel, style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
                                      Text('₹ ${_fmt(totalTax / 2).replaceAll('₹', '').trim()}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black)),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }
                        },
                      ),
                      const Divider(color: Color(0xFFE2E8F0), height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total Amount',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.black),
                            ),
                            Text(
                              '₹ $totalAmountStr',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.black),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Signature
                        Align(
                          alignment: Alignment.centerRight,
                          child: DocumentSignatureWidget(
                            docSettings: _docSettings,
                            signatureData: _signatureData,
                            signatoryName: _signatoryName,
                            signatoryTitle: _signatoryTitle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 20),

            // Universal Letterhead Footer
            DocumentFooterWidget(docSettings: _docSettings),
          ],
        ),
      ),
    );
  }
}

// ── Line Item Row Widget ───────────────────────────────────────────────────────
class _SalesInvoiceLineItemRow extends StatefulWidget {
  final int index;
  final SalesItem item;
  final List<String> availableUnits;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  const _SalesInvoiceLineItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.availableUnits,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  State<_SalesInvoiceLineItemRow> createState() => _SalesInvoiceLineItemRowState();
}

class _SalesInvoiceLineItemRowState extends State<_SalesInvoiceLineItemRow> {
  late final TextEditingController _descCtrl;
  late final TextEditingController _hsnCtrl;
  late final TextEditingController _matCtrl;
  late final TextEditingController _drgCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _discCtrl;
  late final TextEditingController _gstCtrl;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.item.description);
    _hsnCtrl = TextEditingController(text: widget.item.hsn);
    _matCtrl = TextEditingController(text: widget.item.material);
    _drgCtrl = TextEditingController(text: widget.item.drawingNo);
    _qtyCtrl = TextEditingController(text: widget.item.qty.toString());
    _rateCtrl = TextEditingController(text: widget.item.rate.toString());
    _discCtrl = TextEditingController(text: widget.item.discPercent.toString());
    _gstCtrl = TextEditingController(text: widget.item.gstPercent.toString());
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _hsnCtrl.dispose();
    _matCtrl.dispose();
    _drgCtrl.dispose();
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _discCtrl.dispose();
    _gstCtrl.dispose();
    super.dispose();
  }

  void _sync() {
    widget.item.description = _descCtrl.text;
    widget.item.hsn = _hsnCtrl.text;
    widget.item.material = _matCtrl.text;
    widget.item.drawingNo = _drgCtrl.text;
    widget.item.qty = double.tryParse(_qtyCtrl.text) ?? 1;
    widget.item.unit = 'PCS';
    widget.item.rate = double.tryParse(_rateCtrl.text) ?? 0;
    widget.item.discPercent = double.tryParse(_discCtrl.text) ?? 0;
    widget.item.gstPercent = double.tryParse(_gstCtrl.text) ?? 18;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final netRate = widget.item.rate * (1 - widget.item.discPercent / 100);
    final base = widget.item.qty * netRate;
    final total = base + (base * widget.item.gstPercent / 100);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Index
          SizedBox(
            width: 32,
            child: Text('${widget.index + 1}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: secText)),
          ),
          const SizedBox(width: 6),

          // Description & Sub-notes
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _descCtrl,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: priText),
                  decoration: const InputDecoration(
                    hintText: 'Item Name / Description',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                  onChanged: (_) => _sync(),
                ),
                if (widget.item.subDescription.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 4),
                    child: Text(
                      '↳ ${widget.item.subDescription}',
                      style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // HSN
          SizedBox(
            width: 80,
            child: TextField(
              controller: _hsnCtrl,
              style: TextStyle(fontSize: 11, color: priText),
              decoration: const InputDecoration(
                hintText: 'HSN',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: (_) => _sync(),
            ),
          ),
          const SizedBox(width: 6),

          // Material
          SizedBox(
            width: 80,
            child: TextField(
              controller: _matCtrl,
              style: TextStyle(fontSize: 11, color: priText),
              decoration: const InputDecoration(
                hintText: 'Material',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: (_) => _sync(),
            ),
          ),
          const SizedBox(width: 6),

          // Drawing No.
          SizedBox(
            width: 100,
            child: TextField(
              controller: _drgCtrl,
              style: TextStyle(fontSize: 11, color: priText),
              decoration: const InputDecoration(
                hintText: 'Drawing No.',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: (_) => _sync(),
            ),
          ),
          const SizedBox(width: 6),

          // Qty & Unit
          SizedBox(
            width: 100,
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: priText),
                    decoration: const InputDecoration(
                      hintText: 'Qty',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    onChanged: (_) => _sync(),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: 5,
                  child: Container(
                    alignment: Alignment.center,
                    child: TextWidget(
                      text: 'PCS',
                      fontsize: 11,
                      fontWeight: bold,
                      color: priText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // Rate (₹)
          SizedBox(
            width: 85,
            child: TextField(
              controller: _rateCtrl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: priText),
              decoration: const InputDecoration(
                hintText: 'Rate',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: (_) => _sync(),
            ),
          ),
          const SizedBox(width: 6),

          // Disc %
          SizedBox(
            width: 85,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _discCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                          decoration: const InputDecoration(
                            hintText: '0',
                            contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                          ),
                          onChanged: (v) {
                            widget.item.discPercent = double.tryParse(v) ?? 0;
                            _sync();
                          },
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: const Text('%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Center(
                  child: Builder(
                    builder: (context) {
                      final linePrice = widget.item.qty * widget.item.rate;
                      final lineDisc = (linePrice * widget.item.discPercent) / 100.0;
                      return Text(
                        '(₹ ${_fmt(lineDisc).replaceAll('₹', '').trim()})',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // GST %
          SizedBox(
            width: 85,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<double>(
                      value: widget.item.gstPercent,
                      isDense: true,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Color(0xFF64748B)),
                      items: const [
                        DropdownMenuItem(value: 0.0, child: Text('0%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)))),
                        DropdownMenuItem(value: 5.0, child: Text('5%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)))),
                        DropdownMenuItem(value: 12.0, child: Text('12%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)))),
                        DropdownMenuItem(value: 18.0, child: Text('18%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)))),
                        DropdownMenuItem(value: 28.0, child: Text('28%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)))),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          _gstCtrl.text = v.toString();
                          setState(() => widget.item.gstPercent = v);
                          _sync();
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Center(
                  child: Builder(
                    builder: (context) {
                      final linePrice = widget.item.qty * widget.item.rate;
                      final lineDisc = (linePrice * widget.item.discPercent) / 100.0;
                      final taxable = linePrice - lineDisc;
                      final taxAmt = (taxable * widget.item.gstPercent) / 100.0;
                      return Text(
                        '(₹ ${_fmt(taxAmt).replaceAll('₹', '').trim()})',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // Total
          SizedBox(
            width: 90,
            child: Text(
              _fmt(total),
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: priText),
            ),
          ),
          const SizedBox(width: 6),

          // Delete
          SizedBox(
            width: 32,
            child: IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 18),
              onPressed: widget.onDelete,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ),
        ],
      ),
    );
  }
}

// ── SalesInvoice Item Master Multi-Selector Dialog ───────────────────────────────
class _SalesItemMasterSelectorDialog extends StatefulWidget {
  final List<ItemMasterModel> masterItems;
  final Function(List<ItemMasterModel>) onItemsSelected;

  const _SalesItemMasterSelectorDialog({
    required this.masterItems,
    required this.onItemsSelected,
  });

  @override
  State<_SalesItemMasterSelectorDialog> createState() => _SalesItemMasterSelectorDialogState();
}

class _SalesItemMasterSelectorDialogState extends State<_SalesItemMasterSelectorDialog> {
  final _searchCtrl = TextEditingController();
  final Set<ItemMasterModel> _selected = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = widget.masterItems.where((i) {
      return q.isEmpty ||
          i.name.toLowerCase().contains(q) ||
          i.itemCode.toLowerCase().contains(q) ||
          i.grade.toLowerCase().contains(q) ||
          i.customerName.toLowerCase().contains(q) ||
          i.productName.toLowerCase().contains(q);
    }).toList();

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 750,
        height: 600,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(text: 'Select Items from Inventory Items', fontsize: titleMedium, fontWeight: bold, color: priText),
                    const SizedBox(height: 2),
                    TextWidget(text: 'Search and multi-select items to add directly to sales Invoice', fontsize: bodySmall, color: secText),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Search Bar
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by Part Name, Item Code, Grade, HSN...',
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                filled: true,
                fillColor: lightBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),

            // Items List
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.inventory_2_outlined, size: 40, color: hintColor),
                          const SizedBox(height: 8),
                          TextWidget(text: 'No inventory items match your search', fontsize: bodyMedium, color: secText),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        final isSel = _selected.contains(item);

                        return InkWell(
                          onTap: () {
                            setState(() {
                              if (isSel) {
                                _selected.remove(item);
                              } else {
                                _selected.add(item);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: isSel,
                                  activeColor: pri,
                                  onChanged: (v) {
                                    setState(() {
                                      if (v == true) {
                                        _selected.add(item);
                                      } else {
                                        _selected.remove(item);
                                      }
                                    });
                                  },
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TextWidget(text: item.name, fontsize: bodyMedium, fontWeight: bold, color: priText),
                                      const SizedBox(height: 2),
                                      Wrap(
                                        spacing: 12,
                                        children: [
                                          if (item.itemCode.isNotEmpty)
                                            Text('Code: ${item.itemCode}', style: TextStyle(fontSize: 11, color: hintColor)),
                                          if (item.grade.isNotEmpty)
                                            Text('Grade: ${item.grade}', style: TextStyle(fontSize: 11, color: hintColor)),
                                          if (item.rate > 0)
                                            Text('Rate: ₹${item.rate.toStringAsFixed(2)} / ${item.unit}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: pri)),
                                          if (item.hsn.isNotEmpty)
                                            Text('HSN: ${item.hsn}', style: TextStyle(fontSize: 11, color: hintColor)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(Icons.add_circle_outline_rounded, color: pri, size: 20),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 16),

            // Dialog Footer
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextWidget(
                  text: '${_selected.length} item(s) selected',
                  fontsize: bodySmall,
                  fontWeight: bold,
                  color: pri,
                ),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _selected.isEmpty
                          ? null
                          : () {
                              widget.onItemsSelected(_selected.toList());
                              Navigator.pop(context);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text('Add ${_selected.length} Items to SalesInvoice'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
