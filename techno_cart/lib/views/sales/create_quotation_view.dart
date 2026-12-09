import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:techno_cart/utils/print_util.dart';
import 'package:techno_cart/utils/share_util.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/item_master_model.dart';
import 'package:techno_cart/models/quotation_model.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/document_settings_service.dart';
import 'package:techno_cart/services/gst_service.dart';
import 'package:techno_cart/services/item_master_service.dart';
import 'package:techno_cart/services/quotation_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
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

class CreateQuotationView extends StatefulWidget {
  final QuotationModel? existingQuotation;
  final bool initialPreviewMode;
  final bool readOnlyPreview;

  const CreateQuotationView({
    super.key,
    this.existingQuotation,
    this.initialPreviewMode = false,
    this.readOnlyPreview = false,
  });

  @override
  State<CreateQuotationView> createState() => _CreateQuotationViewState();
}

class _CreateQuotationViewState extends State<CreateQuotationView> {
  final _formKey = GlobalKey<FormState>();
  final DocumentSettingsService _docSettings = DocumentSettingsService();

  // View mode
  bool _isPreviewMode = false;
  bool _loading = false;
  bool _saving = false;

  // Party Selection & Details
  CustomerModel? _selectedCustomer;
  bool _isPartyPopulated = false;
  List<CustomerModel> _customers = [];
  final _partyNameCtrl = TextEditingController();
  final _partyGstCtrl = TextEditingController();
  final _partyPanCtrl = TextEditingController();
  final _partyAddressCtrl = TextEditingController();
  final _partyMobileCtrl = TextEditingController();
  final _partyEmailCtrl = TextEditingController();

  // Invoice / Logistics Details
  late final TextEditingController _prefixCtrl;
  late final TextEditingController _numberCtrl;
  DateTime _quoteDate = DateTime.now();
  DateTime? _dueDate;
  final _poNoCtrl = TextEditingController();
  final _ewayBillCtrl = TextEditingController();
  final _challanNoCtrl = TextEditingController();
  final _challanDateCtrl = TextEditingController();
  final _paymentTermsCtrl = TextEditingController(text: '100% Advance before dispatch');

  // Line Items
  List<QuotationItem> _items = [];
  final List<String> _availableUnits = ['PCS', 'NOS',];
  List<ItemMasterModel> _masterItems = [];

  // Bottom Configuration
  final _termsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _additionalChargesCtrl = TextEditingController(text: '0');
  final _discountCtrl = TextEditingController(text: '0');
  bool _autoRoundOff = false;
  double _roundOffAdjustment = 0.0;

  bool _hasBankDetails = true;
  String _bankName = '';
  String _bankBranch = '';
  String _bankAccountNo = '';
  String _bankIfsc = '';
  String _bankHolderName = '';
  final _bankHolderCtrl = TextEditingController();
  final _bankNameCtrl = TextEditingController();
  final _bankAccCtrl = TextEditingController();
  final _bankIfscCtrl = TextEditingController();
  final _bankBranchCtrl = TextEditingController();

  bool _hasSignature = true;
  String _signatoryName = '';
  String _signatoryTitle = '';
  String _signatureData = '';

  // Calculations & GST State Detection
  double _taxableAmount = 0.0;
  double _cgstAmount = 0.0;
  double _sgstAmount = 0.0;
  double _igstAmount = 0.0;
  double _totalTax = 0.0;
  double _totalDiscountAmount = 0.0;
  double _grandTotal = 0.0;
  bool _isInterstate = false;
  String _detectedStateName = 'Madhya Pradesh';
  String _detectedStateCode = '23';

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
    '26': 'Dadra & Nagar Haveli and Daman & Diu',
    '27': 'Maharashtra',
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
    _prefixCtrl = TextEditingController(text: widget.existingQuotation?.prefix ?? (_docSettings.quotationPrefix.isNotEmpty ? _docSettings.quotationPrefix : ''));
    _numberCtrl = TextEditingController(text: widget.existingQuotation?.number?.toString() ?? '1');
    _partyNameCtrl.addListener(_onPartyChanged);
    _partyGstCtrl.addListener(_onPartyChanged);
    _partyAddressCtrl.addListener(_onPartyChanged);
    _initData();
  }

  void _onPartyChanged() {
    _recalculate();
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
    _partyMobileCtrl.dispose();
    _partyEmailCtrl.dispose();

    _prefixCtrl.dispose();
    _numberCtrl.dispose();
    _poNoCtrl.dispose();
    _ewayBillCtrl.dispose();
    _challanNoCtrl.dispose();
    _challanDateCtrl.dispose();
    _paymentTermsCtrl.dispose();

    _termsCtrl.dispose();
    _notesCtrl.dispose();
    _additionalChargesCtrl.dispose();
    _discountCtrl.dispose();
    _bankHolderCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankAccCtrl.dispose();
    _bankIfscCtrl.dispose();
    _bankBranchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    setState(() => _loading = true);
    await DocumentSettingsService.fetchSettings();
    final results = await Future.wait([
      CustomerService.getCustomers(),
      ItemMasterService.getItems(),
    ]);
    _customers = results[0] as List<CustomerModel>;
    _masterItems = results[1] as List<ItemMasterModel>;

    if (widget.existingQuotation != null) {
      final q = widget.existingQuotation!;
      _prefixCtrl.text = q.prefix;
      _numberCtrl.text = q.number?.toString() ?? '';
      _quoteDate = q.quoteDate;
      _dueDate = q.dueDate;
      _poNoCtrl.text = q.poNo ?? '';
      _ewayBillCtrl.text = q.ewayBillNo ?? '';
      _challanNoCtrl.text = q.challanNo ?? '';
      _challanDateCtrl.text = q.challanDate ?? '';
      _paymentTermsCtrl.text = q.paymentTerms ?? '100% Advance before dispatch';

      _partyNameCtrl.text = q.partyName;
      _partyGstCtrl.text = q.partyGst ?? '';
      _partyPanCtrl.text = q.partyPan ?? '';
      _partyAddressCtrl.text = q.partyAddress ?? '';
      _partyMobileCtrl.text = q.partyMobile ?? '';
      _partyEmailCtrl.text = q.partyEmail ?? '';
      _isPartyPopulated = q.partyName.isNotEmpty;

      _items = q.items.isNotEmpty
          ? q.items.map((i) => QuotationItem(
              description: i.description,
              subDescription: i.subDescription,
              hsn: i.hsn,
              material: i.material,
              drawingNo: i.drawingNo,
              qty: i.qty,
              unit: i.unit,
              rate: i.rate,
              discount: i.discount,
              discountType: i.discountType,
              gstPercent: i.gstPercent,
              taxAmount: i.taxAmount,
              amount: i.amount,
            )).toList()
          : [];

      _termsCtrl.text = q.termsAndConditions ?? _docSettings.quotationTerms;
      _notesCtrl.text = q.notes ?? '';
      _additionalChargesCtrl.text = q.additionalCharges.toString();
      _discountCtrl.text = q.discountAmount.toString();
      _autoRoundOff = q.roundOff != 0;

      _bankName = q.bankName ?? _docSettings.bankName;
      _bankBranch = q.bankBranch ?? _docSettings.bankBranch;
      _bankAccountNo = q.bankAccountNo ?? _docSettings.bankAccountNo;
      _bankIfsc = q.bankIfsc ?? _docSettings.bankIfsc;
      _bankHolderName = q.bankHolderName ?? _docSettings.bankHolderName;
      _signatoryName = q.signatoryName ?? _docSettings.signatoryName;
      _signatoryTitle = _docSettings.signatoryTitle;
      _signatureData = q.signatureData ?? _docSettings.signatureData;

      _bankHolderCtrl.text = _bankHolderName;
      _bankNameCtrl.text = _bankName;
      _bankBranchCtrl.text = _bankBranch;
      _bankAccCtrl.text = _bankAccountNo;
      _bankIfscCtrl.text = _bankIfsc;

      _selectedCustomer = _customers.cast<CustomerModel?>().firstWhere(
            (c) => (q.partyId != null && q.partyId!.isNotEmpty && c?.customerId == q.partyId) ||
                (c != null && c.name.trim().toLowerCase() == q.partyName.trim().toLowerCase()),
            orElse: () => null,
          );
    } else {
      final nextInfo = await QuotationService.getNextQuoteNumber();
      _prefixCtrl.text = nextInfo['prefix'] ?? _docSettings.quotationPrefix;
      _numberCtrl.text = nextInfo['number']?.toString() ?? '1';
      _challanNoCtrl.text = _docSettings.challanPrefix;
      _termsCtrl.text = _docSettings.quotationTerms;

      _bankName = _docSettings.bankName;
      _bankBranch = _docSettings.bankBranch;
      _bankAccountNo = _docSettings.bankAccountNo;
      _bankIfsc = _docSettings.bankIfsc;
      _bankHolderName = _docSettings.bankHolderName;
      _signatoryName = _docSettings.signatoryName;
      _signatoryTitle = _docSettings.signatoryTitle;
      _signatureData = _docSettings.signatureData;

      _bankHolderCtrl.text = _bankHolderName;
      _bankNameCtrl.text = _bankName;
      _bankBranchCtrl.text = _bankBranch;
      _bankAccCtrl.text = _bankAccountNo;
      _bankIfscCtrl.text = _bankIfsc;

      _items = [];
    }

    _recalculate();
    if (mounted) setState(() => _loading = false);
  }

  void _detectState() {
    final rawGst = _partyGstCtrl.text.trim().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
    if (rawGst.length >= 2) {
      final code = rawGst.substring(0, 2);
      if (int.tryParse(code) != null) {
        _detectedStateCode = code;
        _detectedStateName = _gstStateCodes[code] ?? 'State ($code)';
        _isInterstate = code != '23';
        return;
      }
    }

    final partyAddress = _partyAddressCtrl.text.toLowerCase();
    if (partyAddress.isNotEmpty && !partyAddress.contains('madhya') && !partyAddress.contains('mp') && !partyAddress.contains('satna')) {
      for (final entry in _gstStateCodes.entries) {
        if (entry.key != '23' && partyAddress.contains(entry.value.toLowerCase())) {
          _detectedStateName = entry.value;
          _detectedStateCode = entry.key;
          _isInterstate = true;
          return;
        }
      }
    }

    _detectedStateName = 'Madhya Pradesh';
    _detectedStateCode = '23';
    _isInterstate = false;
  }

  void _selectParty(CustomerModel customer) {
    setState(() {
      _selectedCustomer = customer;
      _partyNameCtrl.text = customer.name;
      _partyGstCtrl.text = customer.gstNumber ?? '';
      _partyPanCtrl.text = customer.panNumber ?? '';
      _partyAddressCtrl.text = customer.address ?? '';
      _partyMobileCtrl.text = customer.mobile;
      _partyEmailCtrl.text = customer.email ?? '';
      _isPartyPopulated = true;
      _recalculate();
    });
  }

  void _recalculate() {
    _detectState();

    double rawTaxable = 0.0;
    double calcCgst = 0.0;
    double calcSgst = 0.0;
    double calcIgst = 0.0;
    double calcTotalDiscount = 0.0;

    for (var item in _items) {
      double linePrice = item.qty * item.rate;
      double lineDisc = 0.0;
      if (item.discountType == '%') {
        lineDisc = (linePrice * item.discount) / 100.0;
      } else {
        lineDisc = item.discount;
      }
      calcTotalDiscount += lineDisc;
      double lineTaxable = (linePrice - lineDisc).clamp(0.0, double.infinity);
      rawTaxable += lineTaxable;

      double lineTax = (lineTaxable * item.gstPercent) / 100.0;
      item.taxAmount = lineTax;
      item.amount = lineTaxable + lineTax;

      if (_isInterstate) {
        calcIgst += lineTax;
      } else {
        calcCgst += lineTax / 2.0;
        calcSgst += lineTax / 2.0;
      }
    }

    _totalDiscountAmount = calcTotalDiscount;
    _taxableAmount = rawTaxable;
    _cgstAmount = calcCgst;
    _sgstAmount = calcSgst;
    _igstAmount = calcIgst;
    _totalTax = _cgstAmount + _sgstAmount + _igstAmount;

    double addCharges = double.tryParse(_additionalChargesCtrl.text.trim()) ?? 0.0;

    double sub = _taxableAmount + _totalTax + addCharges;

    if (_autoRoundOff) {
      double rounded = sub.roundToDouble();
      _roundOffAdjustment = rounded - sub;
      _grandTotal = rounded;
    } else {
      _roundOffAdjustment = 0.0;
      _grandTotal = sub;
    }

    if (mounted) setState(() {});
  }

  void _showItemMasterSelectorDialog({int? replaceIndex}) {
    String filter = '';
    bool isFetching = _masterItems.isEmpty;
    final selectedIds = <String>{};

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDState) {
            // Load if empty
            if (isFetching) {
              ItemMasterService.getItems().then((list) {
                if (mounted) {
                  setState(() => _masterItems = list);
                  setDState(() => isFetching = false);
                }
              });
            }

            final filtered = _masterItems.where((it) {
              final q = filter.toLowerCase();
              return it.name.toLowerCase().contains(q) ||
                  it.itemCode.toLowerCase().contains(q) ||
                  it.grade.toLowerCase().contains(q) ||
                  it.productName.toLowerCase().contains(q) ||
                  it.customerName.toLowerCase().contains(q);
            }).toList();

            final allFilteredSelected = filtered.isNotEmpty && filtered.every((it) {
              final key = it.id.isNotEmpty ? it.id : '${it.name}_${it.itemCode}';
              return selectedIds.contains(key);
            });

            return Dialog(
              backgroundColor: priBg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Container(
                width: 720,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: pri.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.inventory_2_rounded, color: pri, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    TextWidget(text: 'Select Items from Inventory Items', fontsize: titleSmall, fontWeight: bold, color: priText),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: const Color(0xFFBFDBFE)),
                                      ),
                                      child: Text(
                                        '${_masterItems.length} Total',
                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                TextWidget(
                                  text: replaceIndex != null
                                      ? 'Select an item to replace the current row'
                                      : 'Select multiple items using checkboxes to add to quotation',
                                  fontsize: bodySmall,
                                  color: secText,
                                ),
                              ],
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          splashRadius: 20,
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Search Bar
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'Search inventory items by name, code, material grade...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        filled: true,
                        fillColor: lightBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: pri, width: 1.5),
                        ),
                      ),
                      onChanged: (v) => setDState(() => filter = v),
                    ),
                    const SizedBox(height: 12),

                    // Selection Control Bar
                    if (filtered.isNotEmpty && replaceIndex == null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: lightBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  height: 24,
                                  width: 24,
                                  child: Checkbox(
                                    value: allFilteredSelected,
                                    activeColor: pri,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    onChanged: (v) {
                                      setDState(() {
                                        if (v == true) {
                                          for (final it in filtered) {
                                            final key = it.id.isNotEmpty ? it.id : '${it.name}_${it.itemCode}';
                                            selectedIds.add(key);
                                          }
                                        } else {
                                          for (final it in filtered) {
                                            final key = it.id.isNotEmpty ? it.id : '${it.name}_${it.itemCode}';
                                            selectedIds.remove(key);
                                          }
                                        }
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextWidget(
                                  text: allFilteredSelected ? 'Deselect All' : 'Select All (${filtered.length})',
                                  fontsize: bodySmall,
                                  fontWeight: bold,
                                  color: priText,
                                ),
                              ],
                            ),
                            TextWidget(
                              text: '${selectedIds.length} of ${filtered.length} selected',
                              fontsize: bodySmall,
                              fontWeight: medium,
                              color: selectedIds.isNotEmpty ? pri : secText,
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),

                    // Items List
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 340),
                      child: isFetching
                          ? const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()))
                          : filtered.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(32),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.search_off_rounded, size: 44, color: hintColor),
                                        const SizedBox(height: 10),
                                        TextWidget(text: 'No matching items found in Inventory Items', fontsize: bodyMedium, fontWeight: bold, color: priText),
                                        const SizedBox(height: 4),
                                        TextWidget(text: 'Try searching with a different keyword', fontsize: bodySmall, color: secText),
                                      ],
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  shrinkWrap: true,
                                  itemCount: filtered.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                                  itemBuilder: (context, idx) {
                                    final item = filtered[idx];
                                    final key = item.id.isNotEmpty ? item.id : '${item.name}_${item.itemCode}';
                                    final isSelected = selectedIds.contains(key);

                                    return InkWell(
                                      onTap: () {
                                        if (replaceIndex != null) {
                                          Navigator.pop(ctx);
                                          _selectItemMaster(item, replaceIndex: replaceIndex);
                                        } else {
                                          setDState(() {
                                            if (isSelected) {
                                              selectedIds.remove(key);
                                            } else {
                                              selectedIds.add(key);
                                            }
                                          });
                                        }
                                      },
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: isSelected ? pri.withValues(alpha: 0.05) : priBg,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(
                                            color: isSelected ? pri : borderColor,
                                            width: isSelected ? 1.5 : 1.0,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            if (replaceIndex == null) ...[
                                              SizedBox(
                                                height: 22,
                                                width: 22,
                                                child: Checkbox(
                                                  value: isSelected,
                                                  activeColor: pri,
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                                  onChanged: (v) {
                                                    setDState(() {
                                                      if (v == true) {
                                                        selectedIds.add(key);
                                                      } else {
                                                        selectedIds.remove(key);
                                                      }
                                                    });
                                                  },
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                            ],
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  // Title & Badges
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          item.name,
                                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                        ),
                                                      ),
                                                      if (item.grade.isNotEmpty) ...[
                                                        const SizedBox(width: 6),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: const Color(0xFFF1F5F9),
                                                            borderRadius: BorderRadius.circular(6),
                                                            border: Border.all(color: const Color(0xFFCBD5E1)),
                                                          ),
                                                          child: Text(
                                                            'Mat: ${item.grade}',
                                                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                                                          ),
                                                        ),
                                                      ],
                                                      if (item.itemCode.isNotEmpty) ...[
                                                        const SizedBox(width: 6),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: const Color(0xFFEFF6FF),
                                                            borderRadius: BorderRadius.circular(6),
                                                            border: Border.all(color: const Color(0xFFBFDBFE)),
                                                          ),
                                                          child: Text(
                                                            'Code: ${item.itemCode}',
                                                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF)),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),

                                                  // Metadata Chips
                                                  Wrap(
                                                    spacing: 12,
                                                    runSpacing: 4,
                                                    children: [
                                                      if (item.rate > 0)
                                                        Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(Icons.currency_rupee_rounded, size: 12, color: pri),
                                                            const SizedBox(width: 2),
                                                            Text('Rate: ₹${item.rate.toStringAsFixed(2)} / ${item.unit}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: pri)),
                                                          ],
                                                        ),
                                                      if (item.hsn.isNotEmpty)
                                                        Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(Icons.tag_rounded, size: 12, color: secText),
                                                            const SizedBox(width: 2),
                                                            Text('HSN: ${item.hsn}', style: TextStyle(fontSize: 11, color: secText)),
                                                          ],
                                                        ),
                                                      if (item.documents.isNotEmpty)
                                                        Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(Icons.description_outlined, size: 12, color: secText),
                                                            const SizedBox(width: 4),
                                                            Text(item.documents.first.name, style: TextStyle(fontSize: 11, color: secText)),
                                                          ],
                                                        ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (replaceIndex != null)
                                              const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                    ),
                    const SizedBox(height: 16),

                    // Sticky Bottom Footer Action
                    if (replaceIndex == null) ...[
                      Divider(color: borderColor, height: 1),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: selectedIds.isNotEmpty ? pri.withValues(alpha: 0.08) : lightBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: TextWidget(
                              text: '${selectedIds.length} item(s) selected',
                              fontsize: bodySmall,
                              fontWeight: bold,
                              color: selectedIds.isNotEmpty ? pri : secText,
                            ),
                          ),
                          Row(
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
                              const SizedBox(width: 10),
                              ElevatedButton.icon(
                                onPressed: selectedIds.isEmpty
                                    ? null
                                    : () {
                                        final selectedList = _masterItems.where((it) {
                                          final key = it.id.isNotEmpty ? it.id : '${it.name}_${it.itemCode}';
                                          return selectedIds.contains(key);
                                        }).toList();
                                        Navigator.pop(ctx);
                                        _addMultipleMasterItems(selectedList);
                                      },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: pri,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: Colors.grey.shade300,
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  elevation: selectedIds.isEmpty ? 0 : 2,
                                ),
                                icon: const Icon(Icons.add_task_rounded, size: 16),
                                label: Text(
                                  selectedIds.isEmpty
                                      ? 'Select Items'
                                      : 'Add (${selectedIds.length}) Items to Quotation',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _addMultipleMasterItems(List<ItemMasterModel> masterItems) {
    if (masterItems.isEmpty) return;

    final newItems = masterItems.map((masterItem) {
      final drawing = masterItem.drawingNo.trim();
      final subDesc = masterItem.productName.isNotEmpty
          ? masterItem.productName
          : masterItem.notes;
      final price = masterItem.sellingPrice > 0 ? masterItem.sellingPrice : masterItem.rate;
      final unitStr = masterItem.unit.isNotEmpty ? masterItem.unit : 'PCS';

      return QuotationItem(
        description: masterItem.name,
        subDescription: subDesc,
        hsn: masterItem.hsn,
        material: masterItem.grade,
        drawingNo: drawing,
        qty: 1,
        unit: unitStr,
        rate: price,
        discount: masterItem.discount,
        discountType: masterItem.discountType.isNotEmpty ? masterItem.discountType : '%',
        gstPercent: 18,
        taxAmount: 0,
        amount: price,
      );
    }).toList();

    setState(() {
      _items.addAll(newItems);
      _recalculate();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Text('Added ${masterItems.length} item(s) to quotation!'),
          ],
        ),
        backgroundColor: success,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _selectItemMaster(ItemMasterModel masterItem, {int? replaceIndex}) {
    final drawing = masterItem.drawingNo.trim();
    final subDesc = masterItem.productName.isNotEmpty
        ? masterItem.productName
        : masterItem.notes;
    final price = masterItem.sellingPrice > 0 ? masterItem.sellingPrice : masterItem.rate;
    final unitStr = masterItem.unit.isNotEmpty ? masterItem.unit : 'PCS';

    final newItem = QuotationItem(
      description: masterItem.name,
      subDescription: subDesc,
      hsn: masterItem.hsn,
      material: masterItem.grade,
      drawingNo: drawing,
      qty: 1,
      unit: unitStr,
      rate: price,
      discount: masterItem.discount,
      discountType: masterItem.discountType.isNotEmpty ? masterItem.discountType : '%',
      gstPercent: 18,
      taxAmount: 0,
      amount: price,
    );

    setState(() {
      if (replaceIndex != null && replaceIndex >= 0 && replaceIndex < _items.length) {
        _items[replaceIndex] = newItem;
      } else {
        _items.add(newItem);
      }
      _recalculate();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added "${masterItem.name}" to quotation!'),
        backgroundColor: success,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _removeLineItem(int idx) {
    if (idx < 0 || idx >= _items.length) return;
    setState(() {
      _items.removeAt(idx);
      _recalculate();
    });
  }

  Future<void> _saveQuotation({bool andNew = false}) async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please fill all required fields correctly.'),
          backgroundColor: error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    if (_partyNameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select or enter a party name.'),
          backgroundColor: error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please add at least one item to the quotation.'),
          backgroundColor: error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    _bankHolderName = _bankHolderCtrl.text.trim();
    _bankName = _bankNameCtrl.text.trim();
    _bankAccountNo = _bankAccCtrl.text.trim();
    _bankIfsc = _bankIfscCtrl.text.trim();
    _bankBranch = _bankBranchCtrl.text.trim();

    final quoteModel = QuotationModel(
      id: widget.existingQuotation?.id,
      prefix: _prefixCtrl.text.trim(),
      number: int.tryParse(_numberCtrl.text.trim()) ?? 1,
      quoteNo: '${_prefixCtrl.text.trim()}${_numberCtrl.text.trim()}',
      quoteDate: _quoteDate,
      validUntil: _dueDate ?? _quoteDate.add(const Duration(days: 30)),
      dueDate: _dueDate,
      poNo: _poNoCtrl.text.trim(),
      ewayBillNo: _ewayBillCtrl.text.trim(),
      challanNo: _challanNoCtrl.text.trim(),
      challanDate: _challanDateCtrl.text.trim(),
      paymentTerms: _paymentTermsCtrl.text.trim(),
      partyId: _selectedCustomer?.customerId,
      partyName: _partyNameCtrl.text.trim(),
      partyGst: _partyGstCtrl.text.trim(),
      partyPan: _partyPanCtrl.text.trim(),
      partyAddress: _partyAddressCtrl.text.trim(),
      partyMobile: _partyMobileCtrl.text.trim(),
      partyEmail: _partyEmailCtrl.text.trim(),
      items: _items,
      taxableAmount: _taxableAmount,
      subTotal: _taxableAmount,
      cgstAmount: _cgstAmount,
      sgstAmount: _sgstAmount,
      igstAmount: _igstAmount,
      taxAmount: _totalTax,
      isInterstate: _isInterstate,
      additionalCharges: double.tryParse(_additionalChargesCtrl.text.trim()) ?? 0,
      discountAmount: _totalDiscountAmount,
      roundOff: _roundOffAdjustment,
      totalAmount: _grandTotal,
      balanceAmount: _grandTotal,
      status: widget.existingQuotation?.status ?? 'Draft',
      bankName: _hasBankDetails ? _bankName : null,
      bankAccountNo: _hasBankDetails ? _bankAccountNo : null,
      bankIfsc: _hasBankDetails ? _bankIfsc : null,
      bankBranch: _hasBankDetails ? _bankBranch : null,
      bankHolderName: _hasBankDetails ? _bankHolderName : null,
      signatureData: _hasSignature ? _signatureData : null,
      signatoryName: _signatoryName,
      termsAndConditions: _termsCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
    );

    try {
      if (widget.existingQuotation == null) {
        await QuotationService.createQuotation(quoteModel);
      } else {
        await QuotationService.updateQuotation(widget.existingQuotation!.id!, quoteModel.toJson());
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Text('Quotation ${quoteModel.quoteNo} saved successfully!'),
              ],
            ),
            backgroundColor: success,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );

        if (andNew) {
          _partyNameCtrl.clear();
          _partyGstCtrl.clear();
          _partyPanCtrl.clear();
          _partyAddressCtrl.clear();
          _partyMobileCtrl.clear();
          _partyEmailCtrl.clear();
          _selectedCustomer = null;
          _initData();
        } else {
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving quotation: $e'),
            backgroundColor: error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildSignatureWidget(String? sigData, {double height = 55}) {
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
      color: const Color(0xFF1E3A8A),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.readOnlyPreview
        ? 'Quotation Preview (${widget.existingQuotation?.quoteNo ?? ''})'
        : (widget.existingQuotation != null
            ? 'Edit Quotation (${widget.existingQuotation!.quoteNo})'
            : 'Create Quotation / Estimate');

    return AppShell(
      pageTitle: title,
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 9,
      onBack: () {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacementNamed(context, '/sales/quotations');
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
                          // 1. Two-Box Header: Bill To & Quotation Details
                          _buildHeaderTwoCards(),
                          const SizedBox(height: 24),

                          // 2. Line Items Table Card
                          _buildLineItemsCard(),
                          const SizedBox(height: 24),

                          // 3. Bottom Row: Left (Terms, Bank, Notes) & Right (Totals, GST, Signature)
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
                                text: 'Saving Quotation...',
                                fontsize: bodyMedium,
                                fontWeight: bold,
                                color: priText,
                              ),
                              const SizedBox(height: 6),
                              TextWidget(
                                text: 'Please wait while quotation details are saved.',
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
                    text: 'Quotation Preview Mode',
                    fontsize: 12,
                    fontWeight: bold,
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
                  onPressed: _printQuotation,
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
                  onPressed: () {
                    final quoteNumber = '${_prefixCtrl.text}${_numberCtrl.text}';
                    shareDocumentPdf(context, 'Quotation - $quoteNumber', _buildQuotationHtml(), 'download');
                  },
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
                  onPressed: () {
                    final quoteNumber = '${_prefixCtrl.text}${_numberCtrl.text}';
                    shareDocumentPdf(context, 'Quotation - $quoteNumber', _buildQuotationHtml(), 'whatsapp');
                  },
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
                  onPressed: () {
                    final quoteNumber = '${_prefixCtrl.text}${_numberCtrl.text}';
                    shareDocumentPdf(context, 'Quotation - $quoteNumber', _buildQuotationHtml(), 'email');
                  },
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
                  onPressed: _saving ? null : () => _saveQuotation(andNew: false),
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
                    text: _saving ? 'Saving...' : 'Save Quotation',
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

  Widget _buildModeBtn({required String label, required IconData icon, required bool isSelected, required VoidCallback onTap}) {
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
            TextWidget(
              text: label,
              fontsize: bodySmall,
              fontWeight: isSelected ? bold : normal,
              color: isSelected ? Colors.white : secText,
            ),
          ],
        ),
      ),
    );
  }

  // ── 1. Two-Box Header: Bill To & Quotation Details ─────────────────────────
  Widget _buildHeaderTwoCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 900;
        final cardWidth = isMobile ? constraints.maxWidth : (constraints.maxWidth - 20) / 2;

        return Wrap(
          spacing: 20,
          runSpacing: 20,
          children: [
            // Bill To Card
            SizedBox(
              width: cardWidth,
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
                            TextWidget(text: 'Bill To (Party Details)', fontsize: bodyMedium, fontWeight: bold, color: priText),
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
                      Headingtextwidget(text1: 'Party / Company Name', text3: '*'),
                      const SizedBox(height: 6),
                      InputTextField(
                        controller: _partyNameCtrl,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'Enter or select party name',
                        validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        onChanged: (_) => _recalculate(),
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Headingtextwidget(text1: 'Party GSTIN'),
                                const SizedBox(height: 6),
                                InputTextField(
                                  controller: _partyGstCtrl,
                                  enabled: true,
                                  hintText: 'e.g. 23AAHCD7730N1ZE',
                                  onChanged: (_) => _recalculate(),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Headingtextwidget(text1: 'PAN Number'),
                                const SizedBox(height: 6),
                                InputTextField(
                                  controller: _partyPanCtrl,
                                  enabled: true,
                                  hintText: 'e.g. AAHCD7730N',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      Headingtextwidget(text1: 'Billing Address'),
                      const SizedBox(height: 6),
                      InputTextField(
                        controller: _partyAddressCtrl,
                        enabled: true,
                        hintText: 'Plot / Street, City, State, Pincode',
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Headingtextwidget(text1: 'Contact Mobile'),
                                const SizedBox(height: 6),
                                InputTextField(
                                  controller: _partyMobileCtrl,
                                  enabled: true,
                                  hintText: '10-digit mobile number',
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
                                InputTextField(
                                  controller: _partyEmailCtrl,
                                  enabled: true,
                                  hintText: 'client@company.com',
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
                              text: 'No party details added yet',
                              fontsize: bodyMedium,
                              fontWeight: bold,
                              color: priText,
                            ),
                            const SizedBox(height: 6),
                            TextWidget(
                              text: 'Please select an existing party or add a new one to populate billing information.',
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

            // Quotation & Logistics Details Card
            SizedBox(
              width: cardWidth,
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
                        TextWidget(text: 'Quotation & Logistics Details', fontsize: bodyMedium, fontWeight: bold, color: priText),
                      ],
                    ),
                    Divider(color: borderColor, height: 20),

                    Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Headingtextwidget(text1: 'Quotation No.'),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: const Color(0xFFBFDBFE)),
                                    ),
                                    child: const Text(
                                      'AUTO',
                                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF1E40AF)),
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
                                      text: widget.existingQuotation != null
                                          ? (widget.existingQuotation!.quoteNo.isNotEmpty
                                              ? widget.existingQuotation!.quoteNo
                                              : '${_prefixCtrl.text}${_numberCtrl.text}')
                                          : '${_prefixCtrl.text}${_numberCtrl.text}',
                                      fontsize: bodySmall,
                                      fontWeight: bold,
                                      color: priText,
                                    ),
                                    const Icon(Icons.lock_outline_rounded, size: 14, color: Color(0xFF64748B)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Headingtextwidget(text1: 'Quotation Date'),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () async {
                                  final d = await showDatePicker(
                                    context: context,
                                    initialDate: _quoteDate,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (d != null) setState(() => _quoteDate = d);
                                },
                                borderRadius: BorderRadius.circular(8),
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
                                      TextWidget(text: _fmtDate(_quoteDate), fontsize: bodySmall, color: priText),
                                      Icon(Icons.calendar_today_outlined, size: 14, color: secText),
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

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Headingtextwidget(text1: 'PO No. / Ref'),
                              const SizedBox(height: 6),
                              InputTextField(controller: _poNoCtrl, enabled: true, hintText: 'e.g. PO-8874'),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Headingtextwidget(text1: 'Valid Until / Due Date'),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () async {
                                  final d = await showDatePicker(
                                    context: context,
                                    initialDate: _dueDate ?? _quoteDate.add(const Duration(days: 30)),
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (d != null) setState(() => _dueDate = d);
                                },
                                borderRadius: BorderRadius.circular(8),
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
                                      TextWidget(
                                        text: _dueDate != null ? _fmtDate(_dueDate!) : 'Not set (30 days default)',
                                        fontsize: bodySmall,
                                        color: _dueDate != null ? priText : hintColor,
                                      ),
                                      Icon(Icons.event_available_rounded, size: 14, color: secText),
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

                    // Payment Terms Input Field
                    Headingtextwidget(text1: 'Payment Terms'),
                    const SizedBox(height: 6),
                    InputTextField(
                      controller: _paymentTermsCtrl,
                      enabled: true,
                      hintText: 'Enter Payment Terms (e.g. 100% Advance before dispatch)',
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Headingtextwidget(text1: 'Challan No.'),
                              const SizedBox(height: 6),
                              InputTextField(controller: _challanNoCtrl, enabled: true, hintText: '01/TH/26-27'),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Headingtextwidget(text1: 'Challan Date'),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () async {
                                  final d = await showDatePicker(
                                    context: context,
                                    initialDate: DateTime.now(),
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (d != null) {
                                    setState(() {
                                      _challanDateCtrl.text = _fmtDate(d);
                                    });
                                  }
                                },
                                borderRadius: BorderRadius.circular(8),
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
                                      TextWidget(
                                        text: _challanDateCtrl.text.isNotEmpty ? _challanDateCtrl.text : 'DD/MM/YYYY',
                                        fontsize: bodySmall,
                                        color: _challanDateCtrl.text.isNotEmpty ? priText : hintColor,
                                      ),
                                      Icon(Icons.calendar_today_outlined, size: 14, color: secText),
                                    ],
                                  ),
                                ),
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

  // ── 2. Line Items Table Card (Horizontal Scrollable) ───────────────────────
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
                  TextWidget(text: 'Quotation Line Items', fontsize: bodyMedium, fontWeight: bold, color: priText),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => _showItemMasterSelectorDialog(),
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

          // Scrollable Table Container
          // Responsive Table Container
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
                        child: Row(
                          children: const [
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
                                  TextWidget(text: 'No items in quotation', fontsize: bodyMedium, fontWeight: bold, color: priText),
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
                          return _LineItemRow(
                            key: ObjectKey(item),
                            index: idx,
                            item: item,
                            availableUnits: _availableUnits,
                            borderColor: borderColor,
                            priBg: priBg,
                            lightBg: lightBg,
                            priText: priText,
                            secText: secText,
                            pri: pri,
                            onChanged: _recalculate,
                            onDelete: () => _removeLineItem(idx),
                            formatCurrency: _fmt,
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

  // ── 3. Bottom Row: Left (Terms, Bank, Notes) & Right (Totals & Signature) ──
  Widget _buildBottomRow() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 900;
        final colWidth = isMobile ? constraints.maxWidth : (constraints.maxWidth - 20) / 2;

        return Wrap(
          spacing: 20,
          runSpacing: 20,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            // Left Column (Terms, Bank, Notes)
            SizedBox(
              width: colWidth,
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
                                  TextFormField(
                                    controller: _bankHolderCtrl,
                                    style: TextStyle(fontSize: 13, color: priText, fontWeight: FontWeight.w500),
                                    decoration: InputDecoration(
                                      hintText: 'e.g. Techno Hands',
                                      hintStyle: TextStyle(fontSize: 13, color: hintColor),
                                      filled: true,
                                      fillColor: lightBg,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
                                    ),
                                  ),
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
                                  TextFormField(
                                    controller: _bankNameCtrl,
                                    style: TextStyle(fontSize: 13, color: priText, fontWeight: FontWeight.w500),
                                    decoration: InputDecoration(
                                      hintText: 'e.g. HDFC Bank',
                                      hintStyle: TextStyle(fontSize: 13, color: hintColor),
                                      filled: true,
                                      fillColor: lightBg,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
                                    ),
                                  ),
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
                                  TextFormField(
                                    controller: _bankAccCtrl,
                                    style: TextStyle(fontSize: 13, color: priText, fontWeight: FontWeight.w500),
                                    decoration: InputDecoration(
                                      hintText: 'Account Number',
                                      hintStyle: TextStyle(fontSize: 13, color: hintColor),
                                      filled: true,
                                      fillColor: lightBg,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
                                    ),
                                  ),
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
                                  TextFormField(
                                    controller: _bankIfscCtrl,
                                    style: TextStyle(fontSize: 13, color: priText, fontWeight: FontWeight.w500),
                                    decoration: InputDecoration(
                                      hintText: 'IFSC Code',
                                      hintStyle: TextStyle(fontSize: 13, color: hintColor),
                                      filled: true,
                                      fillColor: lightBg,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
                                    ),
                                  ),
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
                                  TextFormField(
                                    controller: _bankBranchCtrl,
                                    style: TextStyle(fontSize: 13, color: priText, fontWeight: FontWeight.w500),
                                    decoration: InputDecoration(
                                      hintText: 'Branch Name / City',
                                      hintStyle: TextStyle(fontSize: 13, color: hintColor),
                                      filled: true,
                                      fillColor: lightBg,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
                                    ),
                                  ),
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
                                const PopupMenuItem(value: 'advance', child: Text('100% Advance Terms', style: TextStyle(fontSize: 12))),
                              ],
                              onSelected: (v) {
                                if (v == 'advance') {
                                  _termsCtrl.text = [
                                    '• 100% advance payment against Quotation / Proforma Invoice before material dispatch.',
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
                        TextFormField(
                          controller: _termsCtrl,
                          maxLines: 5,
                          style: TextStyle(fontSize: 13, color: priText, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            hintText: 'Enter line-by-line terms & conditions...',
                            hintStyle: TextStyle(fontSize: 13, color: hintColor),
                            filled: true,
                            fillColor: lightBg,
                            contentPadding: const EdgeInsets.all(12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Headingtextwidget(text1: 'Public Notes / Instructions'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _notesCtrl,
                          maxLines: 2,
                          style: TextStyle(fontSize: 13, color: priText, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            hintText: 'Enter notes visible to client on the invoice...',
                            hintStyle: TextStyle(fontSize: 13, color: hintColor),
                            filled: true,
                            fillColor: lightBg,
                            contentPadding: const EdgeInsets.all(12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Right Column (Totals, Dynamic GST, Signature)
            SizedBox(
              width: colWidth,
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
                    Builder(
                      builder: (context) {
                        final hasParty = _partyNameCtrl.text.trim().isNotEmpty ||
                            _partyGstCtrl.text.trim().isNotEmpty ||
                            _selectedCustomer != null;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.calculate_rounded, size: 18, color: pri),
                                    const SizedBox(width: 8),
                                    TextWidget(text: 'Calculation & Tax Breakdown', fontsize: bodyMedium, fontWeight: bold, color: priText),
                                  ],
                                ),
                                if (hasParty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: _isInterstate ? const Color(0xFFEFF6FF) : const Color(0xFFF0FDF4),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: _isInterstate ? const Color(0xFFBFDBFE) : const Color(0xFFBBF7D0),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _isInterstate ? Icons.public_rounded : Icons.location_on_rounded,
                                          size: 12,
                                          color: _isInterstate ? const Color(0xFF1D4ED8) : const Color(0xFF15803D),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _isInterstate
                                              ? 'Inter-State (IGST) • $_detectedStateName${_detectedStateCode.isNotEmpty ? " ($_detectedStateCode)" : ""}'
                                              : 'Intra-State (CGST+SGST) • MP (23)',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: _isInterstate ? const Color(0xFF1D4ED8) : const Color(0xFF15803D),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            Divider(color: borderColor, height: 20),

                            // Taxable Amount
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                TextWidget(text: 'Taxable Amount:', fontsize: bodySmall, color: secText),
                                TextWidget(text: _fmt(_taxableAmount), fontsize: bodySmall, fontWeight: bold, color: priText),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // Dynamic GST Split: Only shown when a party is selected / entered
                            if (hasParty) ...[
                              if (!_isInterstate) ...[
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        TextWidget(text: 'SGST (Intra-State MP):', fontsize: bodySmall, color: secText),
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: lightBg,
                                            borderRadius: BorderRadius.circular(3),
                                          ),
                                          child: Text(
                                            _taxableAmount > 0 ? '${((_sgstAmount / _taxableAmount) * 100).toStringAsFixed(1)}%' : '9%',
                                            style: TextStyle(fontSize: 10, color: secText, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                    TextWidget(text: _fmt(_sgstAmount), fontsize: bodySmall, color: priText),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        TextWidget(text: 'CGST (Intra-State MP):', fontsize: bodySmall, color: secText),
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: lightBg,
                                            borderRadius: BorderRadius.circular(3),
                                          ),
                                          child: Text(
                                            _taxableAmount > 0 ? '${((_cgstAmount / _taxableAmount) * 100).toStringAsFixed(1)}%' : '9%',
                                            style: TextStyle(fontSize: 10, color: secText, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                    TextWidget(text: _fmt(_cgstAmount), fontsize: bodySmall, color: priText),
                                  ],
                                ),
                              ] else ...[
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        TextWidget(text: 'IGST (Inter-State):', fontsize: bodySmall, color: secText),
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEFF6FF),
                                            borderRadius: BorderRadius.circular(3),
                                          ),
                                          child: Text(
                                            _taxableAmount > 0 ? '${((_igstAmount / _taxableAmount) * 100).toStringAsFixed(1)}%' : '18%',
                                            style: const TextStyle(fontSize: 10, color: Color(0xFF1E40AF), fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                    TextWidget(text: _fmt(_igstAmount), fontsize: bodySmall, color: priText),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 8),
                            ],
                          ],
                        );
                      },
                    ),

                    // Additional Charges
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextWidget(text: 'Additional Charges (₹):', fontsize: bodySmall, color: secText),
                        SizedBox(
                          width: 100,
                          height: 32,
                          child: TextFormField(
                            controller: _additionalChargesCtrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                            ),
                            onChanged: (_) => _recalculate(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Total Discount (live calculated from line items)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextWidget(text: 'Total Discount (₹):', fontsize: bodySmall, color: secText),
                        TextWidget(
                          text: _totalDiscountAmount > 0
                              ? '- ${_fmt(_totalDiscountAmount)}'
                              : _fmt(0),
                          fontsize: bodySmall,
                          fontWeight: FontWeight.w600,
                          color: _totalDiscountAmount > 0 ? const Color(0xFFDC2626) : priText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Round off
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Checkbox(
                              value: _autoRoundOff,
                              activeColor: pri,
                              onChanged: (v) {
                                setState(() => _autoRoundOff = v ?? false);
                                _recalculate();
                              },
                            ),
                            TextWidget(text: 'Auto Round Off', fontsize: bodySmall, color: priText),
                          ],
                        ),
                        TextWidget(text: _fmt(_roundOffAdjustment), fontsize: bodySmall, color: secText),
                      ],
                    ),
                    Divider(color: borderColor, height: 20),

                    // Total Amount
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextWidget(text: 'Total Amount:', fontsize: bodyMedium, fontWeight: bold, color: priText),
                            TextWidget(text: _fmt(_grandTotal), fontsize: headlineSmall, fontWeight: bold, color: pri),
                          ],
                        ),
                        const SizedBox(height: 4),
                        TextWidget(
                          text: _numberToWords(_grandTotal),
                          fontsize: 10.5,
                          fontStyle: FontStyle.italic,
                          color: secText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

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

  // ── Preview Mode Document View ─────────────────────────────────────────────
  Widget _buildPreviewDocument() {
    final quoteNumber = '${_prefixCtrl.text}${_numberCtrl.text}';
    final quoteDateStr = _fmtNumericDate(_quoteDate);
    final expiryDateStr = _dueDate != null
        ? _fmtNumericDate(_dueDate!)
        : _fmtNumericDate(_quoteDate.add(const Duration(days: 30)));
    final partyName = _partyNameCtrl.text.trim().isNotEmpty
        ? _partyNameCtrl.text.trim().toUpperCase()
        : '';
    final partyAddr = _partyAddressCtrl.text.trim();
    final partyMobile = _partyMobileCtrl.text.trim();
    final partyGst = _partyGstCtrl.text.trim();
    final partyPan = _partyPanCtrl.text.trim();
    final placeOfSupply = _detectedStateName;

    final totalQty = _items.fold<double>(0, (s, i) => s + i.qty);
    final totalTaxStr = _fmt(_totalTax).replaceAll('₹', '').trim();
    final totalAmountStr = _fmt(_taxableAmount + _totalTax).replaceAll('₹', '').trim();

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
                'QUOTATION',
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
                  width: 280,
                  child: Column(
                    children: [
                      _buildMetaRow('Quotation No.', quoteNumber),
                      _buildMetaRow('Quotation Date', quoteDateStr),
                      _buildMetaRow('Expiry Date', expiryDateStr),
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
              final rateStr = _fmt(item.rate).replaceAll('₹', '').trim();
              final taxStr = _fmt(item.taxAmount).replaceAll('₹', '').trim();
              final amtStr = _fmt(item.amount).replaceAll('₹', '').trim();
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
                          if (item.subDescription.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                item.subDescription,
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
                      '${totalQty == totalQty.roundToDouble() ? totalQty.toInt() : totalQty}',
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

            // Bottom Two Column Section
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left Column: Terms & Conditions + Bank Details
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Bank Details Card
                      if (_hasBankDetails && (_bankAccountNo.isNotEmpty || _bankIfsc.isNotEmpty || _bankName.isNotEmpty)) ...[
                        Container(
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
                                  0: FixedColumnWidth(100),
                                  1: FixedColumnWidth(12),
                                  2: FlexColumnWidth(),
                                },
                                children: [
                                  if (_bankHolderName.isNotEmpty || _bankName.isNotEmpty)
                                    TableRow(
                                      children: [
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text('A/C Holder Name', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w500))),
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text(':', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.bold))),
                                        Padding(padding: const EdgeInsets.only(bottom: 3.5), child: Text(_bankHolderName.isNotEmpty ? _bankHolderName : _bankName, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)))),
                                      ],
                                    ),
                                  if (_bankName.isNotEmpty)
                                    TableRow(
                                      children: [
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text('Bank Name', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w500))),
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text(':', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.bold))),
                                        Padding(padding: const EdgeInsets.only(bottom: 3.5), child: Text(_bankName, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)))),
                                      ],
                                    ),
                                  if (_bankAccountNo.isNotEmpty)
                                    TableRow(
                                      children: [
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text('A/C No.', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w500))),
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text(':', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.bold))),
                                        Padding(padding: const EdgeInsets.only(bottom: 3.5), child: Text(_bankAccountNo, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)))),
                                      ],
                                    ),
                                  if (_bankIfsc.isNotEmpty)
                                    TableRow(
                                      children: [
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text('IFSC Code', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w500))),
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text(':', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.bold))),
                                        Padding(padding: const EdgeInsets.only(bottom: 3.5), child: Text(_bankIfsc, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)))),
                                      ],
                                    ),
                                  if (_bankBranch.isNotEmpty)
                                    TableRow(
                                      children: [
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text('Branch', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w500))),
                                        const Padding(padding: EdgeInsets.only(bottom: 3.5), child: Text(':', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.bold))),
                                        Padding(padding: const EdgeInsets.only(bottom: 3.5), child: Text(_bankBranch, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)))),
                                      ],
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Payment Terms
                      if (_paymentTermsCtrl.text.trim().isNotEmpty) ...[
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
                                child: Text(_paymentTermsCtrl.text.trim(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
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

                      if (_termsCtrl.text.trim().isNotEmpty) ...[
                        const Text('TERMS AND CONDITIONS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10.5, letterSpacing: 0.5, color: Color(0xFF0F172A))),
                        const SizedBox(height: 6),
                        ..._termsCtrl.text.trim().split('\n').where((t) => t.trim().isNotEmpty).map((line) {
                          final trimmed = line.trim();
                          final hasPrefix = RegExp(r'^(\d+[\.\)]|•|-|\*)\s*').hasMatch(trimmed);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 3.5),
                            child: Text(hasPrefix ? trimmed : '• $trimmed', style: const TextStyle(fontSize: 9.5, height: 1.35, color: Color(0xFF334155))),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 24),

                // Right Column: Summary Table + In Words + Signature
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Calculation Table
                      SizedBox(
                        width: 280,
                        child: Column(
                          children: [
                            _buildSummaryLine('Taxable Amount', '₹ ${_fmt(_taxableAmount).replaceAll('₹', '').trim()}'),
                            const SizedBox(height: 3),
                            if (!_isInterstate) ...[
                              _buildSummaryLine('CGST @${(_items.isNotEmpty ? _items.first.gstPercent / 2 : 9).toStringAsFixed(0)}%', '₹ ${_fmt(_cgstAmount).replaceAll('₹', '').trim()}'),
                              const SizedBox(height: 3),
                              _buildSummaryLine('SGST @${(_items.isNotEmpty ? _items.first.gstPercent / 2 : 9).toStringAsFixed(0)}%', '₹ ${_fmt(_sgstAmount).replaceAll('₹', '').trim()}'),
                            ] else ...[
                              _buildSummaryLine('IGST @${(_items.isNotEmpty ? _items.first.gstPercent : 18).toStringAsFixed(0)}%', '₹ ${_fmt(_igstAmount).replaceAll('₹', '').trim()}'),
                            ],
                            const Divider(color: Colors.black54, height: 14),
                            _buildSummaryLine('Total Amount', '₹ ${_fmt(_grandTotal).replaceAll('₹', '').trim()}', isBold: true),
                            const Divider(color: Colors.black87, height: 6, thickness: 1.2),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // In Words
                      const Text('Total Amount (in words)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10.5, color: Colors.black)),
                      const SizedBox(height: 4),
                      Text(
                        _numberToWords(_grandTotal),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 10.5, height: 1.35, color: Colors.black87),
                      ),
                      const SizedBox(height: 28),

                      // Signature
                      if (_hasSignature)
                        DocumentSignatureWidget(
                          docSettings: _docSettings,
                          signatureData: _signatureData,
                          signatoryName: _signatoryName,
                          signatoryTitle: _signatoryTitle,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            // Universal Letterhead Footer
            DocumentFooterWidget(docSettings: _docSettings),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.black87)),
          ),
          const SizedBox(width: 6, child: Text(':', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.black87))),
          const SizedBox(width: 10),
          SizedBox(
            width: 115,
            child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.black)),
          ),
        ],
      ),
    );
  }

  Widget _buildBankRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: Colors.black87)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 10.5, color: Colors.black)),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryLine(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: isBold ? 12 : 11, fontWeight: isBold ? FontWeight.bold : FontWeight.w500, color: isBold ? Colors.black : const Color(0xFF374151))),
          Text(value, style: TextStyle(fontSize: isBold ? 12 : 11, fontWeight: isBold ? FontWeight.bold : FontWeight.w600, color: Colors.black)),
        ],
      ),
    );
  }

  void _printQuotation() {
    final quoteNumber = '${_prefixCtrl.text}${_numberCtrl.text}';
    final html = _buildQuotationHtml();
    _printHtml('Quotation - $quoteNumber', html);
  }

  void _printHtml(String title, String htmlContent) {
    printHtmlDocument(title, htmlContent);
  }

  String _buildQuotationHtml() {
    final quoteNumber = '${_prefixCtrl.text}${_numberCtrl.text}';
    final quoteDateStr = _fmtNumericDate(_quoteDate);
    final expiryDateStr = _dueDate != null
        ? _fmtNumericDate(_dueDate!)
        : _fmtNumericDate(_quoteDate.add(const Duration(days: 30)));
    final partyName = _partyNameCtrl.text.trim().isNotEmpty
        ? _partyNameCtrl.text.trim().toUpperCase()
        : '';
    final partyAddr = _partyAddressCtrl.text.trim();
    final partyMobile = _partyMobileCtrl.text.trim();
    final partyGst = _partyGstCtrl.text.trim();
    final partyPan = _partyPanCtrl.text.trim();
    final placeOfSupply = _detectedStateName;

    final totalQty = _items.fold<double>(0, (s, i) => s + i.qty);
    final totalTaxStr = _fmt(_totalTax).replaceAll('₹', '').trim();
    final totalAmountStr = _fmt(_taxableAmount + _totalTax).replaceAll('₹', '').trim();
    final taxableStr = _fmt(_taxableAmount).replaceAll('₹', '').trim();
    final grandTotalStr = _fmt(_grandTotal).replaceAll('₹', '').trim();
    final words = _numberToWords(_grandTotal);

    final itemRowsHtml = _items.asMap().entries.map((entry) {
      final idx = entry.key;
      final item = entry.value;
      final rateStr = _fmt(item.rate).replaceAll('₹', '').trim();
      final taxStr = _fmt(item.taxAmount).replaceAll('₹', '').trim();
      final amtStr = _fmt(item.amount).replaceAll('₹', '').trim();
      final qtyStr = item.qty == item.qty.roundToDouble() ? item.qty.toInt().toString() : item.qty.toString();
      final gstPct = item.gstPercent == item.gstPercent.roundToDouble() ? item.gstPercent.toInt().toString() : item.gstPercent.toString();

      return '''
        <tr>
          <td style="text-align: left; padding: 7px 6px 7px 10px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">${idx + 1}</td>
          <td style="padding: 7px 6px; border-bottom: 1px solid #F3EBDD; text-align: left;">
            <div style="font-weight: bold; font-size: 11px;">${item.description.toUpperCase()}</div>
            ${item.subDescription.isNotEmpty ? '<div style="font-size: 9.5px; color: #64748B; margin-top: 2px;">${item.subDescription}</div>' : ''}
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

    final taxBreakdownHtml = !_isInterstate
        ? '''
          <tr>
            <td style="padding: 3px 0; color: #333;">CGST @${(_items.isNotEmpty ? _items.first.gstPercent / 2 : 9).toStringAsFixed(0)}%</td>
            <td style="padding: 3px 0; text-align: right; font-weight: 500;">₹ ${_fmt(_cgstAmount).replaceAll('₹', '').trim()}</td>
          </tr>
          <tr>
            <td style="padding: 3px 0; color: #333;">SGST @${(_items.isNotEmpty ? _items.first.gstPercent / 2 : 9).toStringAsFixed(0)}%</td>
            <td style="padding: 3px 0; text-align: right; font-weight: 500;">₹ ${_fmt(_sgstAmount).replaceAll('₹', '').trim()}</td>
          </tr>
        '''
        : '''
          <tr>
            <td style="padding: 3px 0; color: #333;">IGST @${(_items.isNotEmpty ? _items.first.gstPercent : 18).toStringAsFixed(0)}%</td>
            <td style="padding: 3px 0; text-align: right; font-weight: 500;">₹ ${_fmt(_igstAmount).replaceAll('₹', '').trim()}</td>
          </tr>
        ''';

    final termsLines = _termsCtrl.text.trim().isNotEmpty
        ? _termsCtrl.text.trim().split('\n').map((l) => '<div style="margin-bottom: 3px;">$l</div>').join('')
        : '';


    final hasParty = partyName.isNotEmpty || partyAddr.isNotEmpty || partyMobile.isNotEmpty || partyGst.isNotEmpty || partyPan.isNotEmpty || placeOfSupply.isNotEmpty;
    final hasBank = _hasBankDetails && (_bankAccountNo.isNotEmpty || _bankIfsc.isNotEmpty || _bankName.isNotEmpty);

    final billToHtml = hasParty
        ? '''
          <div class="bill-badge">BILL TO</div>
          ${partyName.isNotEmpty ? '<div class="party-name">$partyName</div>' : ''}
          <div class="party-info">
            ${partyAddr.isNotEmpty ? '<div>$partyAddr</div>' : ''}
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

    final payTerms = _paymentTermsCtrl.text.trim();
    final payTermsHtml = payTerms.isNotEmpty
        ? '<div style="margin-bottom: 12px; padding: 6px 10px; background: #F1F5F9; border-radius: 5px; font-size: 10px; border: 1px solid #E2E8F0;"><span style="color: #475569; font-weight: bold;">Payment Terms: </span><span style="color: #0F172A; font-weight: 600;">$payTerms</span></div>'
        : '';

    final termsLinesFormatted = (_termsCtrl.text.isNotEmpty ? _termsCtrl.text : _docSettings.quotationTerms)
        .split('\n')
        .where((t) => t.trim().isNotEmpty)
        .map((t) {
          final trimmed = t.trim();
          final hasPrefix = RegExp(r'^(\d+[\.\)]|•|-|\*)\s*').hasMatch(trimmed);
          final text = hasPrefix ? trimmed : '• $trimmed';
          return '<div style="margin-bottom: 3.5px;">$text</div>';
        })
        .join('');

    final termsHtml = termsLinesFormatted.isNotEmpty
        ? '''
          <div style="margin-top: 12px;">
            <div class="sec-title" style="margin-bottom: 5px;">TERMS AND CONDITIONS</div>
            <div style="font-size: 9.5px; line-height: 1.5; color: #334155;">
              $termsLinesFormatted
            </div>
          </div>
        '''
        : '';

    final bankHolder = _bankHolderName.isNotEmpty ? _bankHolderName : _bankName;
    final bankHtml = hasBank
        ? '''
          <div style="margin-bottom: 12px; padding: 10px 12px; background: #F8FAFC; border: 1px solid #E2E8F0; border-radius: 6px;">
            <div style="font-weight: bold; font-size: 10px; color: #0F172A; letter-spacing: 0.5px; margin-bottom: 6px;">COMPANY'S BANK DETAILS</div>
            <table style="font-size: 10px; line-height: 1.6; color: #0F172A; border-collapse: collapse; width: 100%;">
              ${bankHolder.isNotEmpty ? '<tr><td style="width: 110px; color: #64748B; font-weight: 500;">A/C Holder Name</td><td style="width: 12px; font-weight: bold; color: #64748B;">:</td><td><b>$bankHolder</b></td></tr>' : ''}
              ${_bankName.isNotEmpty ? '<tr><td style="color: #64748B; font-weight: 500;">Bank Name</td><td style="font-weight: bold; color: #64748B;">:</td><td>$_bankName</td></tr>' : ''}
              ${_bankAccountNo.isNotEmpty ? '<tr><td style="color: #64748B; font-weight: 500;">A/C No.</td><td style="font-weight: bold; color: #64748B;">:</td><td><b>$_bankAccountNo</b></td></tr>' : ''}
              ${_bankIfsc.isNotEmpty ? '<tr><td style="color: #64748B; font-weight: 500;">IFSC Code</td><td style="font-weight: bold; color: #64748B;">:</td><td>$_bankIfsc</td></tr>' : ''}
              ${_bankBranch.isNotEmpty ? '<tr><td style="color: #64748B; font-weight: 500;">Branch</td><td style="font-weight: bold; color: #64748B;">:</td><td>$_bankBranch</td></tr>' : ''}
            </table>
          </div>
        '''
        : '';

    final sigHtml = _hasSignature
        ? generateDocumentSignatureHtml(
            _docSettings,
            signatureData: _signatureData,
            signatoryName: _signatoryName,
            signatoryTitle: _signatoryTitle,
          )
        : '';

    return '''
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="UTF-8">
        <title>Quotation - $quoteNumber</title>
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
          .meta-table { font-size: 11px; border-collapse: collapse; width: 250px; }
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
          <div class="title">QUOTATION</div>
          
          <div class="top-row">
            <table class="meta-table">
              <tr>
                <td class="lbl">Quotation No.</td>
                <td class="col">:</td>
                <td class="val">$quoteNumber</td>
              </tr>
              <tr>
                <td class="lbl">Quotation Date</td>
                <td class="col">:</td>
                <td class="val">$quoteDateStr</td>
              </tr>
              <tr>
                <td class="lbl">Expiry Date</td>
                <td class="col">:</td>
                <td class="val">$expiryDateStr</td>
              </tr>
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
                <td style="text-align: right; font-weight: bold; padding: 7px 10px 7px 6px; white-space: nowrap;">₹ $totalAmountStr</td>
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
                $taxBreakdownHtml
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
                  SnackBar(content: const Text('Please enter a 15-character GSTIN'), backgroundColor: error),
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
                    SnackBar(content: Text('GST lookup failed: $e'), backgroundColor: error),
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
                createdAt: DateTime.now(),
              );

              try {
                await CustomerService.addCustomer(newCust);
                final updatedList = await CustomerService.getCustomers();
                if (mounted) {
                  setState(() {
                    _customers = updatedList;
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
                          Text('${newCust.name} added & selected for quotation!'),
                        ],
                      ),
                      backgroundColor: success,
                    ),
                  );
                }
              } catch (e) {
                setDState(() => savingParty = false);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to add party: $e'), backgroundColor: error),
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
                                TextWidget(text: 'Add New Party / Customer', fontsize: bodyLarge, fontWeight: bold, color: priText),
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
                                  backgroundColor: pri.withValues(alpha: 0.1),
                                  foregroundColor: pri,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: fetchingGst
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.download_rounded, size: 16),
                                label: const Text('Get GST Detail', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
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
}

class _LineItemRow extends StatefulWidget {
  final int index;
  final QuotationItem item;
  final List<String> availableUnits;
  final Color borderColor;
  final Color priBg;
  final Color lightBg;
  final Color priText;
  final Color secText;
  final Color pri;
  final VoidCallback onChanged;
  final VoidCallback onDelete;
  final String Function(double) formatCurrency;
  const _LineItemRow({
    Key? key,
    required this.index,
    required this.item,
    required this.availableUnits,
    required this.borderColor,
    required this.priBg,
    required this.lightBg,
    required this.priText,
    required this.secText,
    required this.pri,
    required this.onChanged,
    required this.onDelete,
    required this.formatCurrency,
  }) : super(key: key);

  @override
  State<_LineItemRow> createState() => _LineItemRowState();
}

class _LineItemRowState extends State<_LineItemRow> {
  late TextEditingController _descCtrl;
  late TextEditingController _subDescCtrl;
  late TextEditingController _hsnCtrl;
  late TextEditingController _materialCtrl;
  late TextEditingController _drawingCtrl;
  late TextEditingController _qtyCtrl;
  late TextEditingController _rateCtrl;
  late TextEditingController _discountCtrl;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.item.description);
    _subDescCtrl = TextEditingController(text: widget.item.subDescription);
    _hsnCtrl = TextEditingController(text: widget.item.hsn);
    _materialCtrl = TextEditingController(text: widget.item.material);
    _drawingCtrl = TextEditingController(text: widget.item.drawingNo);
    _qtyCtrl = TextEditingController(
      text: widget.item.qty == widget.item.qty.roundToDouble()
          ? widget.item.qty.toInt().toString()
          : widget.item.qty.toString(),
    );
    _rateCtrl = TextEditingController(
      text: widget.item.rate == 0
          ? ''
          : (widget.item.rate == widget.item.rate.roundToDouble()
              ? widget.item.rate.toInt().toString()
              : widget.item.rate.toString()),
    );
    _discountCtrl = TextEditingController(
      text: widget.item.discount == 0
          ? ''
          : (widget.item.discount == widget.item.discount.roundToDouble()
              ? widget.item.discount.toInt().toString()
              : widget.item.discount.toString()),
    );
  }

  @override
  void didUpdateWidget(covariant _LineItemRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item != widget.item) {
      _descCtrl.text = widget.item.description;
      _subDescCtrl.text = widget.item.subDescription;
      _hsnCtrl.text = widget.item.hsn;
      _materialCtrl.text = widget.item.material;
      _drawingCtrl.text = widget.item.drawingNo;
      _qtyCtrl.text = widget.item.qty == widget.item.qty.roundToDouble()
          ? widget.item.qty.toInt().toString()
          : widget.item.qty.toString();
      _rateCtrl.text = widget.item.rate == 0
          ? ''
          : (widget.item.rate == widget.item.rate.roundToDouble()
              ? widget.item.rate.toInt().toString()
              : widget.item.rate.toString());
      _discountCtrl.text = widget.item.discount == 0
          ? ''
          : (widget.item.discount == widget.item.discount.roundToDouble()
              ? widget.item.discount.toInt().toString()
              : widget.item.discount.toString());
    }
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _subDescCtrl.dispose();
    _hsnCtrl.dispose();
    _materialCtrl.dispose();
    _drawingCtrl.dispose();
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: widget.priBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: widget.borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // NO
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              '${widget.index + 1}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: widget.priText),
            ),
          ),
          const SizedBox(width: 6),

          // Items (Description + Sub-description) - Borderless
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 32,
                  child: TextFormField(
                    controller: _descCtrl,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: widget.priText),
                    decoration: const InputDecoration(
                      hintText: 'Item Name *',
                      contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                    ),
                    onChanged: (v) {
                      widget.item.description = v;
                      widget.onChanged();
                    },
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 24,
                  child: TextFormField(
                    controller: _subDescCtrl,
                    style: TextStyle(fontSize: 11.5, color: widget.secText),
                    decoration: InputDecoration(
                      hintText: 'Sub-desc / Project',
                      prefixIcon: Icon(Icons.subdirectory_arrow_right_rounded, size: 13, color: widget.secText),
                      prefixIconConstraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                    ),
                    onChanged: (v) {
                      widget.item.subDescription = v;
                      widget.onChanged();
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // HSN
          SizedBox(
            width: 80,
            height: 32,
            child: TextFormField(
              controller: _hsnCtrl,
              style: TextStyle(fontSize: 12.5, color: widget.priText),
              decoration: const InputDecoration(
                hintText: 'HSN',
                contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
              ),
              onChanged: (v) {
                widget.item.hsn = v;
                widget.onChanged();
              },
            ),
          ),
          const SizedBox(width: 6),

          // Material
          SizedBox(
            width: 80,
            height: 32,
            child: TextFormField(
              controller: _materialCtrl,
              style: TextStyle(fontSize: 12.5, color: widget.priText),
              decoration: const InputDecoration(
                hintText: 'Material',
                contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
              ),
              onChanged: (v) {
                widget.item.material = v;
                widget.onChanged();
              },
            ),
          ),
          const SizedBox(width: 6),

          // Drawing No
          SizedBox(
            width: 100,
            height: 32,
            child: TextFormField(
              controller: _drawingCtrl,
              style: TextStyle(fontSize: 12.5, color: widget.priText),
              decoration: const InputDecoration(
                hintText: 'Drawing No.',
                contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
              ),
              onChanged: (v) {
                widget.item.drawingNo = v;
                widget.onChanged();
              },
            ),
          ),
          const SizedBox(width: 6),

          // Qty & Unit
          SizedBox(
            width: 100,
            height: 32,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: widget.priText),
                    decoration: const InputDecoration(
                      hintText: '1',
                      contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                    ),
                    onChanged: (v) {
                      widget.item.qty = double.tryParse(v) ?? 1;
                      widget.onChanged();
                    },
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.only(right: 6),
                  alignment: Alignment.center,
                  child: Text(
                    widget.item.unit.isNotEmpty ? widget.item.unit : 'PCS',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: widget.priText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // Rate
          SizedBox(
            width: 85,
            height: 32,
            child: TextFormField(
              controller: _rateCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: widget.priText),
              decoration: const InputDecoration(
                hintText: '0',
                contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
              ),
              onChanged: (v) {
                widget.item.rate = double.tryParse(v) ?? 0;
                widget.onChanged();
              },
            ),
          ),
          const SizedBox(width: 6),

          // Discount (% Input + (₹ Calculated Value Below))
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
                          controller: _discountCtrl,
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
                            widget.item.discount = double.tryParse(v) ?? 0;
                            widget.item.discountType = '%';
                            widget.onChanged();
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
                      final lineDisc = widget.item.discountType == '%'
                          ? (linePrice * widget.item.discount) / 100.0
                          : widget.item.discount;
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

          // GST Percent Dropdown + (₹ Tax Amount)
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
                          setState(() => widget.item.gstPercent = v);
                          widget.onChanged();
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Center(
                  child: Text(
                    '(₹ ${_fmt(widget.item.taxAmount).replaceAll('₹', '').trim()})',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          // Total Amount
          SizedBox(
            width: 90,
            child: Container(
              height: 32,
              alignment: Alignment.centerRight,
              child: Text(
                widget.formatCurrency(widget.item.amount),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: widget.priText,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),

          // Delete Action
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            child: IconButton(
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red),
              tooltip: 'Delete Row',
              padding: EdgeInsets.zero,
              onPressed: widget.onDelete,
            ),
          ),
        ],
      ),
    );
  }
}
