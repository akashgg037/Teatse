import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:techno_cart/utils/print_util.dart';
import 'package:techno_cart/utils/share_util.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/item_master_model.dart';
import 'package:techno_cart/models/debit_note_model.dart';
import 'package:techno_cart/models/quotation_model.dart';
import 'package:techno_cart/models/proforma_model.dart';
import 'package:techno_cart/models/sales_invoice_model.dart';
import 'package:techno_cart/models/purchase_invoice_model.dart';
import 'package:techno_cart/models/inventory_model.dart';
import 'package:techno_cart/services/inventory_service.dart';
import 'package:techno_cart/services/purchase_invoice_service.dart';
import 'package:techno_cart/services/sales_invoice_service.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/gst_service.dart';
import 'package:techno_cart/services/document_settings_service.dart';
import 'package:techno_cart/services/item_master_service.dart';
import 'package:techno_cart/services/debit_note_service.dart';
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

class CreateDebitNoteView extends StatefulWidget {
  final DebitNoteModel? existingInvoice;
  final ProformaModel? fromProforma;
  final QuotationModel? fromQuotation;
  final PurchaseInvoiceModel? fromPurchaseInvoice;
  final bool initialPreviewMode;
  final bool readOnlyPreview;

  const CreateDebitNoteView({
    super.key,
    this.existingInvoice,
    this.initialPreviewMode = false,
    this.readOnlyPreview = false,
    this.fromQuotation,
    this.fromProforma,
    this.fromPurchaseInvoice,
  });

  @override
  State<CreateDebitNoteView> createState() => _CreateDebitNoteViewState();
}

class _CreateDebitNoteViewState extends State<CreateDebitNoteView> {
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

  // DebitNote Details
  late final TextEditingController _prefixCtrl;
  late final TextEditingController _numberCtrl;
  DateTime _debitNoteDate = DateTime.now();
  DateTime? _dueDate;
  String _paymentTerms = '100% against Debit Note before dispatch.';
  final _poNoCtrl = TextEditingController();
  DateTime? _poDate;
  final _quoteNoCtrl = TextEditingController();
  List<QuotationModel> _allQuotations = [];
  List<ProformaModel> _allProformas = [];
  List<PurchaseInvoiceModel> _allPurchaseInvoices = [];
  String _reason = 'Underbilling';
  static const List<String> _debitNoteReasons = ['Underbilling', 'Additional Freight / Charges', 'Purchase Return', 'Interest / Late Fee', 'Other'];
  String? _originalInvoiceNo;

  // Line Items
  List<DebitNoteItem> _items = [];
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
    _prefixCtrl = TextEditingController(text: _docSettings.debitNotePrefix.isNotEmpty ? _docSettings.debitNotePrefix : '');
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
      final purchaseInvoices = await PurchaseInvoiceService.getPurchaseInvoices();

      if (mounted) {
        setState(() {
          _customers = custs;
          _masterItems = items;
          _allQuotations = quotes;
          _allProformas = proformas.where((p) => p.status == 'Issued').toList();
          _allPurchaseInvoices = purchaseInvoices;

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
          } else if (widget.fromPurchaseInvoice != null) {
            _importPurchaseInvoiceItems(widget.fromPurchaseInvoice!);
          }
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _populateExisting(DebitNoteModel pi) {
    final fullNo = pi.debitNoteNo;
    if (fullNo.contains('/')) {
      final lastSlash = fullNo.lastIndexOf('/');
      _prefixCtrl.text = fullNo.substring(0, lastSlash + 1);
      _numberCtrl.text = fullNo.substring(lastSlash + 1);
    } else if (fullNo.contains('-')) {
      final lastDash = fullNo.lastIndexOf('-');
      _prefixCtrl.text = fullNo.substring(0, lastDash + 1);
      _numberCtrl.text = fullNo.substring(lastDash + 1);
    } else {
      _prefixCtrl.text = '';
      _numberCtrl.text = fullNo;
    }

    _debitNoteDate = pi.debitNoteDate;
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
    _paymentTerms = pi.paymentTerms?.replaceAll('Debit Note', 'Debit Note') ?? '100% against Debit Note before dispatch.';
    _advanceAmountCtrl.text = pi.advanceAmount.toStringAsFixed(2);
    _discountCtrl.text = pi.discountAmount.toStringAsFixed(2);
    _additionalChargesCtrl.text = pi.additionalCharges.toStringAsFixed(2);
    _notesCtrl.text = pi.notes ?? '';

    if (pi.termsAndConditions != null && pi.termsAndConditions!.isNotEmpty) {
      _termsCtrl.text = pi.termsAndConditions!;
    }
    if (pi.bankName != null && pi.bankName!.isNotEmpty) _bankNameCtrl.text = pi.bankName!;
    if (pi.bankAccountNo != null && pi.bankAccountNo!.isNotEmpty) _bankAccCtrl.text = pi.bankAccountNo!;
    if (pi.bankIfsc != null && pi.bankIfsc!.isNotEmpty) _bankIfscCtrl.text = pi.bankIfsc!;
    if (pi.bankBranch != null && pi.bankBranch!.isNotEmpty) _bankBranchCtrl.text = pi.bankBranch!;
    if (pi.signatureData != null && pi.signatureData!.isNotEmpty) _signatureData = pi.signatureData!;
    if (pi.signatoryName != null && pi.signatoryName!.isNotEmpty) _signatoryName = pi.signatoryName!;
    if (pi.signatoryTitle != null && pi.signatoryTitle!.isNotEmpty) _signatoryTitle = pi.signatoryTitle!;

    _items = pi.items.map((i) => DebitNoteItem(
      description: i.description,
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
      final nextInfo = await DebitNoteService.getNextDebitNoteNumber();
      if (nextInfo != null && mounted) {
        setState(() {
          if (nextInfo['prefix'] != null && nextInfo['prefix'].toString().isNotEmpty) {
            _prefixCtrl.text = nextInfo['prefix'].toString();
          }
          if (nextInfo['number'] != null) {
            _numberCtrl.text = (nextInfo['number'] as num).toInt().toString().padLeft(4, '0');
          }
        });
        return;
      }
    } catch (_) {}

    try {
      final existing = await DebitNoteService.getDebitNotes();
      if (existing.isNotEmpty && mounted) {
        int maxNum = 0;
        for (final item in existing) {
          final no = item.debitNoteNo;
          final match = RegExp(r'(\d+)$').firstMatch(no);
          if (match != null) {
            final parsed = int.tryParse(match.group(1)!) ?? 0;
            if (parsed > maxNum) maxNum = parsed;
          }
        }
        setState(() {
          _numberCtrl.text = (maxNum + 1).toString().padLeft(4, '0');
        });
      } else if (mounted) {
        setState(() {
          _prefixCtrl.text = _docSettings.debitNotePrefix;
          _numberCtrl.text = _docSettings.debitNoteNextNumber.toString().padLeft(4, '0');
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


  void _importPurchaseInvoiceItems(PurchaseInvoiceModel inv) {
    setState(() {
      _quoteNoCtrl.text = inv.invoiceNo;
      _partyNameCtrl.text = inv.partyName;
      _partyGstCtrl.text = inv.partyGst ?? '';
      _partyAddressCtrl.text = inv.partyAddress ?? '';
      _shippingAddressCtrl.text = inv.partyAddress ?? '';
      if (inv.poNo != null && inv.poNo!.isNotEmpty) {
        _poNoCtrl.text = inv.poNo!;
      }
      _isPartyPopulated = true;
      try {
        _selectedCustomer = _customers.firstWhere(
          (c) => c.name.trim().toLowerCase() == inv.partyName.trim().toLowerCase(),
        );
      } catch (_) {}
      if (inv.partyGst != null && inv.partyGst!.length >= 2) {
        final code = inv.partyGst!.substring(0, 2);
        if (_gstStateCodes.containsKey(code)) {
          _placeOfSupplyCtrl.text = '$code - ${_gstStateCodes[code]}';
        }
      }
      _originalInvoiceNo = inv.id;

      _items = inv.items.map((i) {
        return DebitNoteItem(
          description: i.description,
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
      SnackBar(content: Text('Imported ${inv.items.length} item(s) from Purchase Invoice ${inv.invoiceNo}'), backgroundColor: success),
    );
  }

  void _importSalesInvoiceItems(SalesInvoiceModel inv) {
    setState(() {
      _quoteNoCtrl.text = inv.invoiceNo;
      _partyNameCtrl.text = inv.partyName;
      _partyGstCtrl.text = inv.partyGst ?? '';
      _partyPanCtrl.text = inv.partyPan ?? '';
      _partyAddressCtrl.text = inv.partyAddress ?? '';
      _shippingAddressCtrl.text = inv.shippingAddress ?? inv.partyAddress ?? '';
      _partyMobileCtrl.text = inv.partyMobile ?? '';
      _partyEmailCtrl.text = inv.partyEmail ?? '';
      if (inv.poNo != null && inv.poNo!.isNotEmpty) {
        _poNoCtrl.text = inv.poNo!;
      }
      _isPartyPopulated = true;
      try {
        _selectedCustomer = _customers.firstWhere(
          (c) => c.name.trim().toLowerCase() == inv.partyName.trim().toLowerCase(),
        );
      } catch (_) {}
      if (inv.partyGst != null && inv.partyGst!.length >= 2) {
        final code = inv.partyGst!.substring(0, 2);
        if (_gstStateCodes.containsKey(code)) {
          _placeOfSupplyCtrl.text = '$code - ${_gstStateCodes[code]}';
        }
      }
      _originalInvoiceNo = inv.id;

      _items = inv.items.map((i) {
        return DebitNoteItem(
          description: i.description,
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
      SnackBar(content: Text('Imported ${inv.items.length} item(s) from Sales Invoice ${inv.invoiceNo}'), backgroundColor: success),
    );
  }

  void _importQuotationItems(QuotationModel quote) {
    setState(() {
      _quoteNoCtrl.text = quote.quoteNo;
      _partyNameCtrl.text = quote.partyName;
      _partyGstCtrl.text = quote.partyGst ?? '';
      _partyAddressCtrl.text = quote.partyAddress ?? '';
      _shippingAddressCtrl.text = quote.partyAddress ?? '';
      _isPartyPopulated = true;
      try {
        _selectedCustomer = _customers.firstWhere(
          (c) => c.name.trim().toLowerCase() == quote.partyName.trim().toLowerCase(),
        );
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
        return DebitNoteItem(
          description: i.description,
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
      _originalInvoiceNo = pi.id;

      _items = pi.items.map((i) {
        return DebitNoteItem(
          description: i.description,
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
        return Image.memory(
          bytes,
          height: height,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => TextWidget(text: sigData, fontsize: 12, fontWeight: bold),
        );
      } catch (_) {}
    }

    return TextWidget(
      text: sigData,
      fontsize: 16,
      fontWeight: bold,
      color: pri,
    );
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
      final debitNoteNo = '${_prefixCtrl.text.trim()}${_numberCtrl.text.trim()}';
      final model = DebitNoteModel(
        id: widget.existingInvoice?.id,
        debitNoteNo: debitNoteNo,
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
        originalInvoiceNo: _originalInvoiceNo,
        debitNoteDate: _debitNoteDate,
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

      DebitNoteModel? saved;
      if (widget.existingInvoice != null && widget.existingInvoice!.id != null) {
        saved = await DebitNoteService.updateDebitNote(widget.existingInvoice!.id!, model.toJson());
      } else {
        saved = await DebitNoteService.createDebitNote(model);
      }

      if (mounted) {
        if (saved != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Debit Note $debitNoteNo saved successfully!'),
              backgroundColor: success,
            ),
          );
          if (andNew) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const CreateDebitNoteView()),
            );
          } else {
            Navigator.pop(context, true);
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to save Debit Note. Please check backend connection.'), backgroundColor: Colors.red),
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

  // ── Print DebitNote Functionality ───────────────────────────────────────────
  String _getDebitNoteTitle() {
    final fullPiNo = '${_prefixCtrl.text}${_numberCtrl.text}';
    return 'Debit Note - $fullPiNo';
  }

  String _getDebitNoteHtml() {
    final companyName = _docSettings.companyName.isNotEmpty ? _docSettings.companyName : 'TECHNO HANDS';
    final companyGst = _docSettings.companyGstin.isNotEmpty ? _docSettings.companyGstin : '23AAACT1234A1Z5';
    final companyAddress = _docSettings.companyAddress.isNotEmpty ? _docSettings.companyAddress : 'Plot No. W-123, Bhosari MIDC, Pune - 411026';
    final companyPhone = _docSettings.companyPhone.isNotEmpty ? _docSettings.companyPhone : '+91 98765 43210';
    final companyEmail = _docSettings.companyEmail.isNotEmpty ? _docSettings.companyEmail : 'billing@technohands.com';

    final fullPiNo = '${_prefixCtrl.text}${_numberCtrl.text}';
    final debitNoteDateStr = _fmtNumericDate(_debitNoteDate);
    final origInvNoStr = _originalInvoiceNo ?? '';
    final reasonStr = _reason;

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

    final termsLines = _termsCtrl.text.trim().isNotEmpty
        ? _termsCtrl.text.trim().split('\n').map((l) => '<div style="margin-bottom: 3px;">$l</div>').join('')
        : '';


    final hasParty = partyName.isNotEmpty || partyAddress.isNotEmpty || partyMobile.isNotEmpty || partyGst.isNotEmpty || partyPan.isNotEmpty || placeOfSupply.isNotEmpty;
    final hasBank = _bankAccCtrl.text.trim().isNotEmpty || _bankIfscCtrl.text.trim().isNotEmpty || _bankNameCtrl.text.trim().isNotEmpty;

    final origInvHtml = origInvNoStr.isNotEmpty
        ? '''
          <tr>
            <td class="lbl">Original Inv Ref</td>
            <td class="col">:</td>
            <td class="val">$origInvNoStr</td>
          </tr>
        '''
        : '';

    final reasonHtml = reasonStr.isNotEmpty
        ? '''
          <tr>
            <td class="lbl">Reason</td>
            <td class="col">:</td>
            <td class="val">$reasonStr</td>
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

    final termsHtml = termsLines.isNotEmpty
        ? '''
          <div class="sec-title">TERMS AND CONDITIONS</div>
          <div style="font-size: 10.5px; line-height: 1.55; color: #222;">
            $termsLines
          </div>
        '''
        : '';

    final bankHtml = hasBank
        ? '''
          <div style="margin-top: 24px;">
            <div class="sec-title">BANK DETAILS</div>
            <table style="font-size: 10.5px; line-height: 1.55; color: #222;">
              ${_bankNameCtrl.text.isNotEmpty ? '<tr><td style="width: 80px; font-weight: 500;">Bank:</td><td>${_bankNameCtrl.text}${_bankBranchCtrl.text.isNotEmpty ? ", " + _bankBranchCtrl.text : ""}</td></tr>' : ''}
              ${_bankIfscCtrl.text.isNotEmpty ? '<tr><td style="font-weight: 500;">IFSC Code:</td><td>${_bankIfscCtrl.text}</td></tr>' : ''}
              ${_bankAccCtrl.text.isNotEmpty ? '<tr><td style="font-weight: 500;">Account No:</td><td>${_bankAccCtrl.text}</td></tr>' : ''}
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
        <title>Debit Note - $fullPiNo</title>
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
          <div class="title">DEBIT NOTE</div>
          
          <div class="top-row">
            <table class="meta-table">
              <tr>
                <td class="lbl">Debit Note No.</td>
                <td class="col">:</td>
                <td class="val">$fullPiNo</td>
              </tr>
              <tr>
                <td class="lbl">Debit Note Date</td>
                <td class="col">:</td>
                <td class="val">$debitNoteDateStr</td>
              </tr>
              $origInvHtml
              $reasonHtml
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
              $termsHtml
              $bankHtml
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

  void _printDebitNote() {
    printHtmlDocument(_getDebitNoteTitle(), _getDebitNoteHtml());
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
        ? 'Debit Note Preview (${widget.existingInvoice?.debitNoteNo ?? ''})'
        : (widget.existingInvoice != null
            ? 'Edit Debit Note (${widget.existingInvoice!.debitNoteNo})'
            : 'Create Debit Note');

    return AppShell(
      pageTitle: title,
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 2,
      onBack: () {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacementNamed(context, '/sales/debitNote-invoices');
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
                          // 1. Two-Box Header: Bill To & DebitNote Details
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
                                text: 'Saving Debit Note...',
                                fontsize: bodyMedium,
                                fontWeight: bold,
                                color: priText,
                              ),
                              const SizedBox(height: 6),
                              TextWidget(
                                text: 'Please wait while debit note details are saved.',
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
                    text: 'Debit Note Preview Mode',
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
                  onPressed: _printDebitNote,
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
                  onPressed: () => shareDocumentPdf(context, _getDebitNoteTitle(), _getDebitNoteHtml(), 'download'),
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
                  onPressed: () => shareDocumentPdf(context, _getDebitNoteTitle(), _getDebitNoteHtml(), 'whatsapp'),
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
                  onPressed: () => shareDocumentPdf(context, _getDebitNoteTitle(), _getDebitNoteHtml(), 'email'),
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
                    text: _saving ? 'Saving...' : 'Save Debit Note',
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

  // ── Header Two Cards (Bill To & DebitNote Details) ──────────────────────────
  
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
              final isSupplier = c.type.isEmpty || c.type.toLowerCase() == 'supplier' || c.type.toLowerCase() == 'both';
              if (!isSupplier) return false;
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

            // Right: Debit Note Details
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
                        TextWidget(text: 'Debit Note Details', fontsize: bodyMedium, fontWeight: bold, color: priText),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // DebitNote No. Field
                    Row(
                      children: [
                        const Headingtextwidget(text1: 'Debit Note No.'),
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
                                    initialDate: _debitNoteDate,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (picked != null) setState(() => _debitNoteDate = picked);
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
                                      Text(_fmtDate(_debitNoteDate), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
                                    initialDate: _dueDate ?? _debitNoteDate.add(const Duration(days: 15)),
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

                    // Reason for Debit Note Text Field
                    const Headingtextwidget(text1: 'Reason for Debit Note'),
                    const SizedBox(height: 6),
                    TextFormField(
                      initialValue: _reason,
                      style: TextStyle(fontSize: 13, color: priText),
                      decoration: InputDecoration(
                        hintText: 'Enter Reason for Debit Note',
                        filled: true,
                        fillColor: lightBg,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderColor)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      onChanged: (v) => _reason = v,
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
                                    const Headingtextwidget(text1: 'Original Purchase Invoice Ref'),
                                    if (_quoteNoCtrl.text.isNotEmpty)
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        icon: const Icon(Icons.close_rounded, size: 16, color: Colors.red),
                                        tooltip: 'Clear Reference',
                                        onPressed: () {
                                          setState(() {
                                            _quoteNoCtrl.clear();
                                            _originalInvoiceNo = null;
                                          });
                                        },
                                      )
                                    else Row(
                                      children: [
                                        PopupMenuButton<dynamic>(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          icon: Icon(Icons.file_download_outlined, size: 18, color: pri),
                                          tooltip: 'Import Reference Items',
                                          itemBuilder: (_) {
                                            if (_allPurchaseInvoices.isNotEmpty) {
                                              return _allPurchaseInvoices.map((inv) => PopupMenuItem<PurchaseInvoiceModel>(
                                                value: inv,
                                                child: Text('${inv.invoiceNo} - ${inv.partyName}', style: const TextStyle(fontSize: 12)),
                                              )).toList();
                                            } else {
                                              return [
                                                const PopupMenuItem<PurchaseInvoiceModel>(
                                                  enabled: false,
                                                  child: Text('No Purchase Invoices Found', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                                                ),
                                              ];
                                            }
                                          },
                                          onSelected: (inv) {
                                            if (inv is PurchaseInvoiceModel) {
                                              _importPurchaseInvoiceItems(inv);
                                            }
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              _buildField(
                                controller: _quoteNoCtrl,
                                hintText: 'e.g. PINV-26-27/0001',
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
                  TextWidget(text: 'Debit Note Line Items', fontsize: bodyMedium, fontWeight: bold, color: priText),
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
              final double tableWidth = constraints.maxWidth < 1100 ? 1100.0 : constraints.maxWidth;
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
                            SizedBox(width: 32, child: Text('NO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            Expanded(child: Text('ITEM & DESCRIPTION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 70, child: Text('HSN', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 80, child: Text('GRADE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 70, child: Text('SHAPE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 90, child: Text('SPECS (mm)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 50, child: Text('NOS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 110, child: Text('QTY & UNIT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 80, child: Text('RATE (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 70, child: Text('DISC (%)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 70, child: Text('GST (%)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
                            SizedBox(width: 6),
                            SizedBox(width: 90, child: Text('TOTAL (₹)', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B)))),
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
                                  TextWidget(text: 'No items in Debit Note', fontsize: bodyMedium, fontWeight: bold, color: priText),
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
                                return _DebitNoteLineItemRow(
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
      builder: (_) => _DebitNoteItemMasterSelectorDialog(
        onItemsSelected: (selectedItems) {
          setState(() {
            for (final rm in selectedItems) {
              final rate = rm.rate;
              final qty = rm.availableQty > 0 ? rm.availableQty : 1.0;
              final base = qty * rate;
              final tax = (base * 18.0) / 100;
              _items.add(DebitNoteItem(
                description: rm.name,
                hsn: rm.hsn ?? '',
                material: rm.grade ?? '',
                shape: rm.shape ?? '',
                radius: rm.radius ?? '',
                width: rm.width ?? '',
                thickness: rm.thickness ?? '',
                size: rm.size.isNotEmpty ? rm.size : (rm.dimension ?? ''),
                drawingNo: rm.size.isNotEmpty ? rm.size : (rm.dimension ?? ''),
                pieces: rm.pieces,
                feet: rm.feet,
                meter: rm.meter,
                qty: qty,
                unit: rm.unit.isNotEmpty ? rm.unit : 'Kgs',
                rate: rate,
                discPercent: 0.0,
                gstPercent: 18.0,
                taxAmount: tax,
                amount: base + tax,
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
                                  const Headingtextwidget(text1: 'Bank Name'),
                                  const SizedBox(height: 4),
                                  _buildField(controller: _bankNameCtrl, hintText: 'e.g. HDFC Bank'),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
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
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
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
                            const SizedBox(width: 10),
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
                                    '• 100% advance payment against Debit Note before material dispatch.',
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
  // ── Live Printable Document Preview ────────────────────────────────────────
  Widget _buildPreviewDocument() {
    final companyName = _docSettings.companyName.isNotEmpty ? _docSettings.companyName : 'TECHNO HANDS';
    final fullPiNo = '${_prefixCtrl.text}${_numberCtrl.text}';
    final debitNoteDateStr = _fmtNumericDate(_debitNoteDate);
    final dueDateStr = _dueDate != null ? _fmtNumericDate(_dueDate!) : debitNoteDateStr;
    final origInv = (_originalInvoiceNo != null && _originalInvoiceNo!.isNotEmpty)
        ? _originalInvoiceNo!
        : _quoteNoCtrl.text.trim();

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
              width: 120,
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
                'DEBIT NOTE',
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
                  width: 320,
                  child: Column(
                    children: [
                      _buildMetaRow('Debit Note No.', fullPiNo),
                      _buildMetaRow('Date', debitNoteDateStr),
                      _buildMetaRow('Due Date', dueDateStr),
                      if (origInv.isNotEmpty) _buildMetaRow('Original Inv No.', origInv),
                      if (poNumber.isNotEmpty) _buildMetaRow('PO Reference', poNumber),
                      if (placeOfSupply.isNotEmpty) _buildMetaRow('Place of Supply', placeOfSupply),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // DEBIT TO Badge & Details
            if (partyName.isNotEmpty || partyAddr.isNotEmpty || partyMobile.isNotEmpty || partyGst.isNotEmpty || partyPan.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: const BoxDecoration(
                  color: Color(0xFFF3EBDD),
                ),
                child: const Text(
                  'DEBIT TO (PARTY / VENDOR)',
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
                  Expanded(flex: 3, child: Text('ITEMS & DESCRIPTION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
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

            // Bottom Section: Terms, Reason & Bank Details (Left) & Tax Breakdown (Right)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left: Reason, Terms, Bank Details & Amount In Words
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Amount in words
                      if (amountWords.isNotEmpty) ...[
                        Text(
                          'Amount in Words: INR $amountWords Only',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, fontStyle: FontStyle.italic, color: Colors.black87),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Reason for Debit Note
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'REASON FOR DEBIT NOTE',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black87),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _reason,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black),
                            ),
                          ],
                        ),
                      ),

                      // Bank Details for Remittance
                      if (_bankNameCtrl.text.isNotEmpty || _docSettings.bankName.isNotEmpty) ...[
                        const Text(
                          "COMPANY'S BANK DETAILS",
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black),
                        ),
                        const SizedBox(height: 4),
                        Text('Bank Name: ${_bankNameCtrl.text.isNotEmpty ? _bankNameCtrl.text : _docSettings.bankName}', style: const TextStyle(fontSize: 10.5, color: Colors.black87)),
                        Text('A/C No: ${_bankAccCtrl.text.isNotEmpty ? _bankAccCtrl.text : _docSettings.bankAccountNo}', style: const TextStyle(fontSize: 10.5, color: Colors.black87)),
                        Text('IFSC Code: ${_bankIfscCtrl.text.isNotEmpty ? _bankIfscCtrl.text : _docSettings.bankIfsc}', style: const TextStyle(fontSize: 10.5, color: Colors.black87)),
                        if (_bankBranchCtrl.text.isNotEmpty || _docSettings.bankBranch.isNotEmpty)
                          Text('Branch: ${_bankBranchCtrl.text.isNotEmpty ? _bankBranchCtrl.text : _docSettings.bankBranch}', style: const TextStyle(fontSize: 10.5, color: Colors.black87)),
                        const SizedBox(height: 12),
                      ],

                      // Terms & Conditions
                      if (_termsCtrl.text.trim().isNotEmpty) ...[
                        const Text(
                          'Terms & Conditions:',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black),
                        ),
                        const SizedBox(height: 6),
                        ..._termsCtrl.text.split('\n').where((l) => l.trim().isNotEmpty).map((line) {
                          var cleanLine = line.trim();
                          if (cleanLine.startsWith('*') || cleanLine.startsWith('-')) {
                            cleanLine = cleanLine.substring(1).trim();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('• ', style: TextStyle(fontSize: 10, color: Colors.black87, fontWeight: FontWeight.bold)),
                                Expanded(
                                  child: Text(
                                    cleanLine,
                                    style: const TextStyle(fontSize: 10.5, color: Colors.black87, height: 1.3),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 32),

                // Right: Tax Breakdown, Grand Total & Signatory
                Expanded(
                  flex: 4,
                  child: Column(
                    children: [
                      // Subtotal
                      _buildSummaryPreviewRow('Taxable Subtotal', '₹ $taxableStr'),

                      // Extra Discount
                      if (_extraDiscount > 0)
                        _buildSummaryPreviewRow('Cash Discount', '- ₹ ${_fmt(_extraDiscount).replaceAll('₹', '').trim()}'),

                      // Line Discount
                      if (_totalDiscount > 0)
                        _buildSummaryPreviewRow('Line Discount', '- ₹ ${_fmt(_totalDiscount).replaceAll('₹', '').trim()}'),

                      // Additional / Freight Charges
                      if (_additionalCharges > 0)
                        _buildSummaryPreviewRow('Freight / Other', '₹ ${_fmt(_additionalCharges).replaceAll('₹', '').trim()}'),

                      // Taxes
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
                            igstLabel = 'IGST ($pStr%)';
                            cgstLabel = 'CGST ($halfStr%)';
                            sgstLabel = 'SGST ($halfStr%)';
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
                            igstLabel = 'IGST ($pStr%)';
                            cgstLabel = 'CGST ($halfStr%)';
                            sgstLabel = 'SGST ($halfStr%)';
                          }
                          if (isInterState) {
                            return _buildSummaryPreviewRow(igstLabel, '₹ $totalTaxStr');
                          } else {
                            return Column(
                              children: [
                                _buildSummaryPreviewRow(cgstLabel, '₹ ${_fmt(totalTax / 2).replaceAll('₹', '').trim()}'),
                                _buildSummaryPreviewRow(sgstLabel, '₹ ${_fmt(totalTax / 2).replaceAll('₹', '').trim()}'),
                              ],
                            );
                          }
                        },
                      ),

                      const SizedBox(height: 6),

                      // Grand Total
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF3EBDD),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'TOTAL AMOUNT',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.black),
                            ),
                            Text(
                              '₹ $totalAmountStr',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.black),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Signatory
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

            const SizedBox(height: 10),
            // Universal Letterhead Footer
            DocumentFooterWidget(docSettings: _docSettings),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryPreviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.black87)),
          Text(value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black)),
        ],
      ),
    );
  }
}

// ── Line Item Row Widget ───────────────────────────────────────────────────────
class _DebitNoteLineItemRow extends StatefulWidget {
  final int index;
  final DebitNoteItem item;
  final List<String> availableUnits;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  const _DebitNoteLineItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.availableUnits,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  State<_DebitNoteLineItemRow> createState() => _DebitNoteLineItemRowState();
}

class _DebitNoteLineItemRowState extends State<_DebitNoteLineItemRow> {
  late final TextEditingController _descCtrl;
  late final TextEditingController _hsnCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _feetCtrl;
  late final TextEditingController _meterCtrl;
  late final TextEditingController _piecesCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _discCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _radiusCtrl;
  late final TextEditingController _widthCtrl;
  late final TextEditingController _thicknessCtrl;
  late final TextEditingController _sizeCtrl;

  bool _isCalculating = false;
  String? _selectedUnit;
  String? _selectedGrade;
  String? _selectedShape;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.item.description);
    _hsnCtrl = TextEditingController(text: widget.item.hsn);
    _qtyCtrl = TextEditingController(text: widget.item.qty == 0 ? '' : widget.item.qty.toString());
    _feetCtrl = TextEditingController(text: widget.item.feet == 0 ? '' : widget.item.feet.toString());
    _meterCtrl = TextEditingController(text: widget.item.meter == 0 ? '' : widget.item.meter.toString());
    _piecesCtrl = TextEditingController(text: widget.item.pieces == 0 ? '' : widget.item.pieces.toString());
    _rateCtrl = TextEditingController(text: widget.item.rate == 0 ? '' : widget.item.rate.toString());
    _discCtrl = TextEditingController(text: widget.item.discPercent.toString());
    _gstCtrl = TextEditingController(text: widget.item.gstPercent.toString());
    _radiusCtrl = TextEditingController(text: widget.item.radius);
    _widthCtrl = TextEditingController(text: widget.item.width);
    _thicknessCtrl = TextEditingController(text: widget.item.thickness);
    _sizeCtrl = TextEditingController(text: widget.item.size.isNotEmpty ? widget.item.size : widget.item.drawingNo);
    _selectedUnit = widget.item.unit.isNotEmpty ? widget.item.unit : 'Kgs';
    _selectedGrade = widget.item.material.isNotEmpty ? widget.item.material : null;
    _selectedShape = widget.item.shape.isNotEmpty ? widget.item.shape : null;
    _setupAutoConversion();
  }

  double _getWeightPerMeter() {
    final shape = (_selectedShape ?? '').toLowerCase();
    if (shape == 'round') {
      final radius = double.tryParse(_radiusCtrl.text) ?? 0.0;
      final dia = radius > 0 ? radius * 2 : (double.tryParse(_sizeCtrl.text) ?? 0.0);
      if (dia > 0) return (dia * dia) / 162.0;
    } else if (shape == 'flat') {
      final w = double.tryParse(_widthCtrl.text) ?? 0.0;
      final t = double.tryParse(_thicknessCtrl.text) ?? 0.0;
      if (w > 0 && t > 0) return w * t * 0.00785;
    } else {
      final sz = double.tryParse(_sizeCtrl.text) ?? 0.0;
      if (sz > 0) return (sz * sz) / 162.0;
    }
    return 0.0;
  }

  void _setupAutoConversion() {
    _meterCtrl.addListener(() {
      if (_isCalculating) return;
      _isCalculating = true;
      try {
        final m = double.tryParse(_meterCtrl.text) ?? 0.0;
        if (m > 0) {
          final ft = m * 3.28084;
          if (_feetCtrl.text.trim().isEmpty) _feetCtrl.text = ft.toStringAsFixed(2);
          final wpm = _getWeightPerMeter();
          if (wpm > 0 && _qtyCtrl.text.trim().isEmpty) {
            _qtyCtrl.text = (wpm * m).toStringAsFixed(3);
          }
        }
      } finally { _isCalculating = false; }
      _sync();
    });
    _feetCtrl.addListener(() {
      if (_isCalculating) return;
      _isCalculating = true;
      try {
        final ft = double.tryParse(_feetCtrl.text) ?? 0.0;
        if (ft > 0) {
          final m = ft / 3.28084;
          if (_meterCtrl.text.trim().isEmpty) _meterCtrl.text = m.toStringAsFixed(2);
          final wpm = _getWeightPerMeter();
          if (wpm > 0 && _qtyCtrl.text.trim().isEmpty) {
            _qtyCtrl.text = (wpm * m).toStringAsFixed(3);
          }
        }
      } finally { _isCalculating = false; }
      _sync();
    });
    _qtyCtrl.addListener(() {
      if (_isCalculating) return;
      _isCalculating = true;
      try {
        final qty = double.tryParse(_qtyCtrl.text) ?? 0.0;
        if (qty > 0) {
          final wpm = _getWeightPerMeter();
          if (wpm > 0 && (_meterCtrl.text.trim().isEmpty || _meterCtrl.text == '0' || _meterCtrl.text == '0.00')) {
            final m = qty / wpm;
            _meterCtrl.text = m.toStringAsFixed(2);
            _feetCtrl.text = (m * 3.28084).toStringAsFixed(2);
          }
        }
      } finally { _isCalculating = false; }
      _sync();
    });
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _hsnCtrl.dispose();
    _qtyCtrl.dispose();
    _feetCtrl.dispose();
    _meterCtrl.dispose();
    _piecesCtrl.dispose();
    _rateCtrl.dispose();
    _discCtrl.dispose();
    _gstCtrl.dispose();
    _radiusCtrl.dispose();
    _widthCtrl.dispose();
    _thicknessCtrl.dispose();
    _sizeCtrl.dispose();
    super.dispose();
  }

  void _sync() {
    widget.item.description = _descCtrl.text;
    widget.item.hsn = _hsnCtrl.text;
    widget.item.material = _selectedGrade ?? '';
    widget.item.shape = _selectedShape ?? '';
    widget.item.radius = _radiusCtrl.text;
    widget.item.width = _widthCtrl.text;
    widget.item.thickness = _thicknessCtrl.text;
    widget.item.size = _sizeCtrl.text;
    widget.item.drawingNo = _sizeCtrl.text;
    widget.item.pieces = int.tryParse(_piecesCtrl.text) ?? 0;
    widget.item.feet = double.tryParse(_feetCtrl.text) ?? 0;
    widget.item.meter = double.tryParse(_meterCtrl.text) ?? 0;
    widget.item.qty = double.tryParse(_qtyCtrl.text) ?? 0;
    widget.item.unit = _selectedUnit ?? 'Kgs';
    widget.item.rate = double.tryParse(_rateCtrl.text) ?? 0;
    widget.item.discPercent = double.tryParse(_discCtrl.text) ?? 0;
    widget.item.gstPercent = double.tryParse(_gstCtrl.text) ?? 18;
    final netRate = widget.item.rate * (1 - widget.item.discPercent / 100);
    final base = widget.item.qty * netRate;
    widget.item.taxAmount = base * widget.item.gstPercent / 100;
    widget.item.amount = base + widget.item.taxAmount;
    widget.onChanged();
  }

  Widget _inlineField(TextEditingController ctrl, String hint, {TextInputType type = TextInputType.text}) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      style: TextStyle(fontSize: 11, color: priText),
      decoration: InputDecoration(
        hintText: hint,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      ),
      onChanged: (_) => setState(() => _sync()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final netRate = widget.item.rate * (1 - widget.item.discPercent / 100);
    final base = widget.item.qty * netRate;
    final total = base + (base * widget.item.gstPercent / 100);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(color: priBg, border: Border(bottom: BorderSide(color: borderColor))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Index
          SizedBox(width: 32, child: Text('${widget.index + 1}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: secText))),
          const SizedBox(width: 6),

          // Description
          Expanded(
            child: _inlineField(_descCtrl, 'Item Name / Description'),
          ),
          const SizedBox(width: 6),

          // HSN
          SizedBox(width: 70, child: _inlineField(_hsnCtrl, 'HSN')),
          const SizedBox(width: 6),

          // Grade (material)
          SizedBox(
            width: 80,
            child: _inlineField(TextEditingController(text: _selectedGrade ?? widget.item.material), 'Grade'),
          ),
          const SizedBox(width: 6),

          // Shape dropdown
          SizedBox(
            width: 70,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedShape,
                isExpanded: true,
                hint: Text('Shape', style: TextStyle(fontSize: 10, color: hintColor)),
                items: const [
                  DropdownMenuItem(value: 'Round', child: Text('Round', style: TextStyle(fontSize: 10))),
                  DropdownMenuItem(value: 'Flat', child: Text('Flat', style: TextStyle(fontSize: 10))),
                ],
                onChanged: (v) => setState(() { _selectedShape = v; widget.item.shape = v ?? ''; _sync(); }),
                style: TextStyle(fontSize: 10, color: priText),
              ),
            ),
          ),
          const SizedBox(width: 6),

          // Specs: radius / width×thickness / size
          SizedBox(
            width: 90,
            child: _selectedShape == 'Round'
                ? _inlineField(_radiusCtrl, 'Radius(mm)', type: TextInputType.number)
                : _selectedShape == 'Flat'
                    ? Row(children: [
                        Expanded(child: _inlineField(_widthCtrl, 'W', type: TextInputType.number)),
                        const Text('×', style: TextStyle(fontSize: 10, color: Colors.grey)),
                        Expanded(child: _inlineField(_thicknessCtrl, 'T', type: TextInputType.number)),
                      ])
                    : _inlineField(_sizeCtrl, 'Size(mm)', type: TextInputType.number),
          ),
          const SizedBox(width: 6),

          // Nos (pieces)
          SizedBox(width: 50, child: _inlineField(_piecesCtrl, 'Nos', type: TextInputType.number)),
          const SizedBox(width: 6),

          // Qty & Unit
          SizedBox(
            width: 110,
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                    onChanged: (_) => setState(() => _sync()),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: 5,
                  child: widget.availableUnits.isEmpty
                      ? Text(_selectedUnit ?? 'Kgs', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: priText))
                      : DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: (widget.availableUnits.contains(_selectedUnit)) ? _selectedUnit : widget.availableUnits.first,
                            isExpanded: true,
                            items: widget.availableUnits.map((u) => DropdownMenuItem(value: u, child: Text(u, style: const TextStyle(fontSize: 10)))).toList(),
                            onChanged: (v) => setState(() { _selectedUnit = v; widget.item.unit = v ?? 'Kgs'; _sync(); }),
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: priText),
                          ),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // Rate (₹)
          SizedBox(
            width: 80,
            child: TextField(
              controller: _rateCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
              onChanged: (_) => setState(() => _sync()),
            ),
          ),
          const SizedBox(width: 6),

          // Disc %
          SizedBox(
            width: 80,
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

// ── DebitNote Item Master Multi-Selector Dialog ───────────────────────────────
class _DebitNoteItemMasterSelectorDialog extends StatefulWidget {
  final Function(List<RawMaterialModel>) onItemsSelected;

  const _DebitNoteItemMasterSelectorDialog({
    required this.onItemsSelected,
  });

  @override
  State<_DebitNoteItemMasterSelectorDialog> createState() => _DebitNoteItemMasterSelectorDialogState();
}

class _DebitNoteItemMasterSelectorDialogState extends State<_DebitNoteItemMasterSelectorDialog> {
  final _searchCtrl = TextEditingController();
  final Set<RawMaterialModel> _selected = {};
  List<RawMaterialModel> _itemsList = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _fetchItems();
  }

  Future<void> _fetchItems() async {
    setState(() => _loading = true);
    try {
      final raws = await InventoryService.getRawMaterials();
      if (mounted) {
        setState(() {
          _itemsList = raws;
        });
      }
    } catch (e) {
      print('Error loading raw materials in DebitNote selector: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _itemsList.where((i) {
      return q.isEmpty ||
          i.name.toLowerCase().contains(q) ||
          (i.grade != null && i.grade!.toLowerCase().contains(q)) ||
          (i.supplier != null && i.supplier!.toLowerCase().contains(q)) ||
          i.size.toLowerCase().contains(q) ||
          (i.invoiceNo != null && i.invoiceNo!.toLowerCase().contains(q));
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
                    TextWidget(text: 'Select Items from Purchase Inventory', fontsize: titleMedium, fontWeight: bold, color: priText),
                    const SizedBox(height: 2),
                    TextWidget(text: 'Search and multi-select raw materials to add directly to Debit Note', fontsize: bodySmall, color: secText),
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
                hintText: 'Search by Material Name, Grade, Supplier, Size...',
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
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.inventory_2_outlined, size: 40, color: hintColor),
                              const SizedBox(height: 8),
                              TextWidget(text: 'No raw material items match your search', fontsize: bodyMedium, color: secText),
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
                                              if (item.grade != null && item.grade!.isNotEmpty)
                                                Text('Grade: ${item.grade}', style: TextStyle(fontSize: 11, color: hintColor)),
                                              if (item.supplier != null && item.supplier!.isNotEmpty)
                                                Text('Supplier: ${item.supplier}', style: TextStyle(fontSize: 11, color: hintColor)),
                                              if (item.size.isNotEmpty)
                                                Text('Size: ${item.size}', style: TextStyle(fontSize: 11, color: hintColor)),
                                              if (item.rate > 0)
                                                Text('Rate: ₹${item.rate}', style: TextStyle(fontSize: 11, color: hintColor)),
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
                      child: Text('Add ${_selected.length} Items to DebitNote'),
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
