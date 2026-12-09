import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:techno_cart/utils/print_util.dart';
import 'package:techno_cart/utils/share_util.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/delivery_challan_model.dart';
import 'package:techno_cart/models/item_master_model.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/services/delivery_challan_service.dart';
import 'package:techno_cart/services/item_master_service.dart';
import 'package:techno_cart/services/document_settings_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/document_letterhead_widget.dart';


String _fmtNumericDate(DateTime d) {
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

class CreateDeliveryChallanView extends StatefulWidget {
  final DeliveryChallanModel? existingChallan;
  final bool readOnlyPreview;

  const CreateDeliveryChallanView({
    super.key,
    this.existingChallan,
    this.readOnlyPreview = false,
  });

  @override
  State<CreateDeliveryChallanView> createState() => _CreateDeliveryChallanViewState();
}

class _CreateDeliveryChallanViewState extends State<CreateDeliveryChallanView> {
  final _formKey = GlobalKey<FormState>();

  bool _isPreviewMode = false;

  // Controllers — Document Details
  late TextEditingController _challanNoCtrl;
  late DateTime _challanDate;
  late TextEditingController _orderNoCtrl;
  DateTime? _orderDate;
  late TextEditingController _poNoCtrl;
  DateTime? _poDate;

  // Controllers — Party Details
  CustomerModel? _selectedCustomer;
  late TextEditingController _partyNameCtrl;
  late TextEditingController _partyGstCtrl;
  late TextEditingController _partyPanCtrl;
  late TextEditingController _partyAddressCtrl;
  late TextEditingController _shippingAddressCtrl;
  late TextEditingController _placeOfSupplyCtrl;
  late TextEditingController _partyMobileCtrl;
  late TextEditingController _partyEmailCtrl;

  // Items
  List<DeliveryChallanItem> _items = [];

  // Masters & Settings
  List<CustomerModel> _customers = [];
  List<ItemMasterModel> _masterItems = [];
  final DocumentSettingsService _docSettings = DocumentSettingsService();
  bool _loading = true;
  bool _saving = false;
  bool _isManuallyAddingParty = false;

  bool get _isPartyPopulated => _partyNameCtrl.text.trim().isNotEmpty || _isManuallyAddingParty;

  @override
  void initState() {
    super.initState();
    _isPreviewMode = widget.readOnlyPreview;

    final existing = widget.existingChallan;

    _challanNoCtrl = TextEditingController(text: existing?.challanNo ?? '');
    _challanDate = existing?.challanDate ?? DateTime.now();
    _orderNoCtrl = TextEditingController(text: existing?.orderNo ?? '');
    _orderDate = existing?.orderDate;
    _poNoCtrl = TextEditingController(text: existing?.poNo ?? '');
    _poDate = existing?.poDate;

    _partyNameCtrl = TextEditingController(text: existing?.partyName ?? '');
    _partyGstCtrl = TextEditingController(text: existing?.partyGst ?? '');
    _partyPanCtrl = TextEditingController(text: existing?.partyPan ?? '');
    _partyAddressCtrl = TextEditingController(text: existing?.partyAddress ?? '');
    _shippingAddressCtrl = TextEditingController(text: existing?.shippingAddress ?? '');
    _placeOfSupplyCtrl = TextEditingController(text: existing?.placeOfSupply ?? '');
    _partyMobileCtrl = TextEditingController(text: existing?.partyMobile ?? '');
    _partyEmailCtrl = TextEditingController(text: existing?.partyEmail ?? '');

    if (existing != null && existing.partyName.isNotEmpty) {
      _isManuallyAddingParty = true;
    }

    if (existing != null && existing.items.isNotEmpty) {
      _items = List.from(existing.items);
    } else {
      _items = [];
    }

    _loadInitialData();
  }

  @override
  void dispose() {
    _challanNoCtrl.dispose();
    _orderNoCtrl.dispose();
    _poNoCtrl.dispose();
    _partyNameCtrl.dispose();
    _partyGstCtrl.dispose();
    _partyPanCtrl.dispose();
    _partyAddressCtrl.dispose();
    _shippingAddressCtrl.dispose();
    _placeOfSupplyCtrl.dispose();
    _partyMobileCtrl.dispose();
    _partyEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        CustomerService.getCustomers(),
        ItemMasterService.getItems(),
      ]);
      final customers = results[0] as List<CustomerModel>;
      final masterItems = results[1] as List<ItemMasterModel>;
      await DocumentSettingsService.fetchSettings();

      if (widget.existingChallan == null) {
        final nextNo = await DeliveryChallanService.getNextChallanNumber();
        if (nextNo != null && nextNo.isNotEmpty) {
          _challanNoCtrl.text = nextNo;
        }
      }

      if (mounted) {
        setState(() {
          _customers = customers;
          _masterItems = masterItems;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _selectParty(CustomerModel customer) {
    setState(() {
      _selectedCustomer = customer;
      _isManuallyAddingParty = true;
      _partyNameCtrl.text = customer.name;
      _partyGstCtrl.text = customer.gstNumber ?? '';
      _partyPanCtrl.text = customer.panNumber ?? '';
      _partyAddressCtrl.text = customer.address ?? '';
      _shippingAddressCtrl.text = customer.address ?? '';
      _placeOfSupplyCtrl.text = '';
      _partyMobileCtrl.text = customer.mobile;
      _partyEmailCtrl.text = customer.email ?? '';
    });
  }

  void _clearParty() {
    setState(() {
      _selectedCustomer = null;
      _isManuallyAddingParty = false;
      _partyNameCtrl.clear();
      _partyGstCtrl.clear();
      _partyPanCtrl.clear();
      _partyAddressCtrl.clear();
      _shippingAddressCtrl.clear();
      _placeOfSupplyCtrl.clear();
      _partyMobileCtrl.clear();
      _partyEmailCtrl.clear();
    });
  }

  void _showPartySelectorDialog() {
    String filter = '';
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDState) {
            final filtered = _customers.where((c) {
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
                                  tileColor: isSelected ? pri.withOpacity(0.06) : null,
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
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final addressCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: priBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            width: 500,
            padding: const EdgeInsets.all(24),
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
                          Icon(Icons.person_add_rounded, color: pri, size: 22),
                          const SizedBox(width: 8),
                          TextWidget(text: 'Add New Party / Customer', fontsize: bodyLarge, fontWeight: bold, color: priText),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Party / Business Name *',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: gstCtrl,
                          decoration: InputDecoration(
                            labelText: 'GSTIN (Optional)',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: phoneCtrl,
                          decoration: InputDecoration(
                            labelText: 'Mobile Number *',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailCtrl,
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: addressCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Delivery / Shipping Address',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: pri,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          final newCust = CustomerModel(
                            customerId: '',
                            name: nameCtrl.text.trim(),
                            type: 'Customer',
                            mobile: phoneCtrl.text.trim(),
                            email: emailCtrl.text.trim().isNotEmpty ? emailCtrl.text.trim() : null,
                            gstNumber: gstCtrl.text.trim().isNotEmpty ? gstCtrl.text.trim() : null,
                            address: addressCtrl.text.trim().isNotEmpty ? addressCtrl.text.trim() : null,
                            createdAt: DateTime.now(),
                          );
                          try {
                            await CustomerService.addCustomer(newCust);
                            final updatedList = await CustomerService.getCustomers();
                            if (mounted) {
                              setState(() {
                                _customers = updatedList;
                                final found = updatedList.firstWhere(
                                  (c) => c.name.toLowerCase() == newCust.name.toLowerCase(),
                                  orElse: () => newCust,
                                );
                                _selectParty(found);
                              });
                            }
                          } catch (_) {
                            if (mounted) {
                              _selectParty(newCust);
                            }
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: const Text('Save & Select Party'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  double get _totalQuantity => _items.fold(0.0, (sum, i) => sum + i.qty);

  Future<void> _saveChallan({bool andPrint = false}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_partyNameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: const Text('Please enter or select Party Name'), backgroundColor: error),
      );
      return;
    }
    if (_items.isEmpty || _items.every((i) => i.description.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: const Text('Please add at least one item description'), backgroundColor: error),
      );
      return;
    }

    setState(() => _saving = true);

    final model = DeliveryChallanModel(
      id: widget.existingChallan?.id,
      challanNo: _challanNoCtrl.text.trim(),
      challanDate: _challanDate,
      orderNo: _orderNoCtrl.text.trim().isEmpty ? null : _orderNoCtrl.text.trim(),
      orderDate: _orderDate,
      poNo: _poNoCtrl.text.trim().isEmpty ? null : _poNoCtrl.text.trim(),
      poDate: _poDate,
      partyId: _selectedCustomer?.customerId ?? widget.existingChallan?.partyId,
      partyName: _partyNameCtrl.text.trim(),
      partyGst: _partyGstCtrl.text.trim().isEmpty ? null : _partyGstCtrl.text.trim(),
      partyPan: _partyPanCtrl.text.trim().isEmpty ? null : _partyPanCtrl.text.trim(),
      partyAddress: _partyAddressCtrl.text.trim().isEmpty ? null : _partyAddressCtrl.text.trim(),
      shippingAddress: _shippingAddressCtrl.text.trim().isEmpty ? null : _shippingAddressCtrl.text.trim(),
      placeOfSupply: _placeOfSupplyCtrl.text.trim().isEmpty ? null : _placeOfSupplyCtrl.text.trim(),
      partyMobile: _partyMobileCtrl.text.trim().isEmpty ? null : _partyMobileCtrl.text.trim(),
      partyEmail: _partyEmailCtrl.text.trim().isEmpty ? null : _partyEmailCtrl.text.trim(),
      items: _items.where((i) => i.description.trim().isNotEmpty).toList(),
      subTotal: 0,
      discountAmount: 0,
      taxAmount: 0,
      additionalCharges: 0,
      roundOff: 0,
      totalAmount: 0,
      status: 'Dispatched',
    );

    DeliveryChallanModel? result;
    if (widget.existingChallan != null && widget.existingChallan!.id != null) {
      result = await DeliveryChallanService.updateDeliveryChallan(widget.existingChallan!.id!, model.toJson());
    } else {
      result = await DeliveryChallanService.createDeliveryChallan(model);
    }

    if (!mounted) return;
    setState(() => _saving = false);

    if (result != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.existingChallan != null ? 'Delivery Challan updated successfully' : 'Delivery Challan created successfully'),
          backgroundColor: success,
        ),
      );

      if (andPrint) {
        _printChallan();
      }
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: const Text('Failed to save Delivery Challan. Please try again.'), backgroundColor: error),
      );
    }
  }

  String _getChallanTitle() {
    return 'Delivery Challan - ${_challanNoCtrl.text}';
  }

  String _getChallanHtml() {
    final companyName = _docSettings.companyName.isNotEmpty ? _docSettings.companyName : 'TECHNO HANDS';
    final challanNo = _challanNoCtrl.text.trim();
    final challanDateStr = _fmtNumericDate(_challanDate);
    final orderNoStr = _orderNoCtrl.text.trim();
    final poNoStr = _poNoCtrl.text.trim();
    final placeOfSupply = _placeOfSupplyCtrl.text.trim();

    final partyName = _partyNameCtrl.text.trim().isNotEmpty ? _partyNameCtrl.text.trim().toUpperCase() : '';
    final partyAddress = _partyAddressCtrl.text.trim();
    final shipAddress = _shippingAddressCtrl.text.trim();
    final partyGst = _partyGstCtrl.text.trim();
    final partyMobile = _partyMobileCtrl.text.trim();
    final totalQty = _totalQuantity;
    final totalQtyStr = totalQty == totalQty.roundToDouble() ? totalQty.toInt().toString() : totalQty.toString();

    final itemsHtml = _items.where((i) => i.description.trim().isNotEmpty).toList().asMap().entries.map((entry) {
      final idx = entry.key + 1;
      final it = entry.value;
      final qtyStr = it.qty == it.qty.roundToDouble() ? it.qty.toInt().toString() : it.qty.toString();

      return '''
        <tr>
          <td style="text-align: left; padding: 7px 6px 7px 10px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">$idx</td>
          <td style="padding: 7px 6px; border-bottom: 1px solid #F3EBDD; text-align: left;">
            <div style="font-weight: bold; font-size: 11px;">${it.description.toUpperCase()}</div>
            ${it.subDescription.isNotEmpty ? '<div style="font-size: 9.5px; color: #64748B; margin-top: 2px;">${it.subDescription}</div>' : ''}
          </td>
          <td style="text-align: center; padding: 7px 6px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">${it.hsn.isEmpty ? '-' : it.hsn}</td>
          <td style="text-align: center; padding: 7px 6px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">${it.material.isEmpty ? '-' : it.material}</td>
          <td style="text-align: center; padding: 7px 6px; border-bottom: 1px solid #F3EBDD; white-space: nowrap;">${it.drawingNo.isEmpty ? '-' : it.drawingNo}</td>
          <td style="text-align: right; padding: 7px 10px 7px 6px; border-bottom: 1px solid #F3EBDD; font-weight: bold; white-space: nowrap;">$qtyStr ${it.unit}</td>
        </tr>
      ''';
    }).join('');

    final hasParty = partyName.isNotEmpty || partyAddress.isNotEmpty || partyMobile.isNotEmpty || partyGst.isNotEmpty;

    final consigneeHtml = hasParty
        ? '''
          <div style="flex: 1;">
            <div class="bill-badge">CONSIGNEE (DELIVER TO)</div>
            ${partyName.isNotEmpty ? '<div class="party-name">$partyName</div>' : ''}
            <div class="party-info">
              <div>${shipAddress.isNotEmpty ? shipAddress : (partyAddress.isNotEmpty ? partyAddress : '-')}</div>
              ${partyGst.isNotEmpty ? '<div>GSTIN : $partyGst</div>' : ''}
              ${partyMobile.isNotEmpty ? '<div>Mobile : $partyMobile</div>' : ''}
            </div>
          </div>
        '''
        : '';

    final buyerHtml = (hasParty && shipAddress.isNotEmpty && shipAddress != partyAddress)
        ? '''
          <div style="flex: 1;">
            <div class="bill-badge">BUYER (BILL TO)</div>
            ${partyName.isNotEmpty ? '<div class="party-name">$partyName</div>' : ''}
            <div class="party-info">
              <div>${partyAddress.isNotEmpty ? partyAddress : '-'}</div>
              ${partyGst.isNotEmpty ? '<div>GSTIN : $partyGst</div>' : ''}
              ${partyMobile.isNotEmpty ? '<div>Mobile : $partyMobile</div>' : ''}
            </div>
          </div>
        '''
        : '';

    final partyRowHtml = hasParty
        ? '''
          <div style="display: flex; gap: 24px; margin-bottom: 16px;">
            $consigneeHtml
            $buyerHtml
          </div>
        '''
        : '';

    final sigHtml = generateDocumentSignatureHtml(
      _docSettings,
      signatureData: _docSettings.signatureData,
      signatoryName: _docSettings.signatoryName,
      signatoryTitle: _docSettings.signatoryTitle,
    );

    final orderRowHtml = orderNoStr.isNotEmpty
        ? '''
          <tr>
            <td class="lbl">Order Ref.</td>
            <td class="col">:</td>
            <td class="val">$orderNoStr</td>
          </tr>
        '''
        : '';

    final poRowHtml = poNoStr.isNotEmpty
        ? '''
          <tr>
            <td class="lbl">PO Reference</td>
            <td class="col">:</td>
            <td class="val">$poNoStr</td>
          </tr>
        '''
        : '';

    final posRowHtml = placeOfSupply.isNotEmpty
        ? '''
          <tr>
            <td class="lbl">Place of Supply</td>
            <td class="col">:</td>
            <td class="val">$placeOfSupply</td>
          </tr>
        '''
        : '';

    return '''
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="UTF-8">
        <title>Delivery Challan - $challanNo</title>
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
          .title { text-align: center; font-size: 16px; font-weight: 900; letter-spacing: 2px; margin-bottom: 18px; color: #000; }
          .top-row { display: flex; justify-content: flex-end; margin-bottom: 16px; }
          .meta-table { font-size: 11px; border-collapse: collapse; width: 320px; }
          .meta-table td { padding: 2px 4px; }
          .meta-table td.lbl { font-weight: bold; color: #222; width: 120px; }
          .meta-table td.col { font-weight: bold; text-align: center; width: 14px; color: #222; }
          .meta-table td.val { font-weight: bold; text-align: right; color: #000; }
          .bill-badge {
            display: inline-block;
            background-color: #F3EBDD !important;
            padding: 4px 10px;
            font-size: 11px;
            font-weight: bold;
            letter-spacing: 0.8px;
            margin-bottom: 8px;
            color: #111;
          }
          .party-name { font-size: 13px; font-weight: bold; margin-bottom: 4px; color: #000; }
          .party-info { font-size: 11px; line-height: 1.45; color: #222; }
          .party-info div { margin-bottom: 2px; }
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
            color: #000;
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
            color: #000;
            vertical-align: middle;
          }
          .bottom-wrap { display: flex; justify-content: space-between; align-items: flex-end; margin-top: 32px; gap: 40px; }
          .col-left { flex: 5; }
          .col-right { flex: 4; text-align: right; }
          .ack-box {
            background: #F8FAFC !important;
            border: 1px solid #E2E8F0;
            border-radius: 8px;
            padding: 12px;
            font-size: 10px;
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
          <div style="height: 10px;"></div>
          <div class="title">DELIVERY CHALLAN</div>
          
          <div class="top-row">
            <table class="meta-table">
              <tr>
                <td class="lbl">Challan No.</td>
                <td class="col">:</td>
                <td class="val">${challanNo.isNotEmpty ? challanNo : '-'}</td>
              </tr>
              <tr>
                <td class="lbl">Challan Date</td>
                <td class="col">:</td>
                <td class="val">$challanDateStr</td>
              </tr>
              $orderRowHtml
              $poRowHtml
              $posRowHtml
            </table>
          </div>

          $partyRowHtml

          <table class="items-table">
            <thead>
              <tr>
                <th style="width: 44px; text-align: left; padding: 8px 6px 8px 10px; white-space: nowrap;">S.NO.</th>
                <th style="text-align: left; padding: 8px 6px;">ITEMS &amp; DESCRIPTION</th>
                <th style="width: 80px; text-align: center; padding: 8px 6px; white-space: nowrap;">HSN</th>
                <th style="width: 75px; text-align: center; padding: 8px 6px; white-space: nowrap;">MATERIAL</th>
                <th style="width: 80px; text-align: center; padding: 8px 6px; white-space: nowrap;">DRG NO.</th>
                <th style="width: 105px; text-align: right; padding: 8px 10px 8px 6px; white-space: nowrap;">QTY &amp; UNIT</th>
              </tr>
            </thead>
            <tbody>
              $itemsHtml
              <tr class="subtotal-bar">
                <td style="padding: 7px 6px 7px 10px;"></td>
                <td style="font-weight: bold; text-align: left; padding: 7px 6px; white-space: nowrap;">TOTAL QUANTITY</td>
                <td colspan="3" style="padding: 7px 6px;"></td>
                <td style="text-align: right; font-weight: bold; padding: 7px 10px 7px 6px; white-space: nowrap;">$totalQtyStr Items</td>
              </tr>
            </tbody>
          </table>

          <div class="bottom-wrap">
            <div class="col-left">
              <div class="ack-box">
                <div style="font-weight: bold; font-size: 10px; color: #1e293b; margin-bottom: 6px;">RECEIVER'S ACKNOWLEDGMENT &amp; SIGNATURE</div>
                <div style="font-size: 9.5px; color: #64748B; line-height: 1.35; margin-bottom: 32px;">Received the above mentioned goods/materials in good order, condition and exact quantity as specified in this delivery challan.</div>
                <div style="font-weight: bold; font-size: 9.5px; color: #1e293b;">Receiver's Signature &amp; Date</div>
              </div>
            </div>

            <div class="col-right">
              $sigHtml
            </div>
          </div>
          ${generateDocumentFooterHtml(_docSettings)}
        </div>
      </body>
      </html>
    ''';
  }

  void _printChallan() {
    printHtmlDocument(_getChallanTitle(), _getChallanHtml());
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      pageTitle: widget.existingChallan != null ? 'Edit Delivery Challan' : 'Create Delivery Challan',
      userName: 'Admin',
      userRole: 'admin',
      selectedIndex: 2,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Action Bar with Edit / Preview Switcher & Actions
                    _buildTopActionBar(),
                    const SizedBox(height: 20),

                    if (_isPreviewMode)
                      _buildPreviewDocument()
                    else ...[
                      // Two Column Grid: Document & Party Details
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left: Party Details Card
                          Expanded(flex: 6, child: _buildPartyDetailsCard()),
                          const SizedBox(width: 20),
                          // Right: Challan & Order Info Card
                          Expanded(flex: 5, child: _buildDocumentDetailsCard()),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Consignment Items Card
                      _buildItemsTableCard(),
                      const SizedBox(height: 24),

                      // Two Separate Bottom Cards: Company Details & Signatory
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: _buildCompanyDetailsCard()),
                          const SizedBox(width: 20),
                          Expanded(flex: 5, child: _buildSignatoryCard()),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  // ── Top Action Bar ─────────────────────────────────────────────────────────
  Widget _buildTopActionBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                color: pri.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: pri.withOpacity(0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.visibility_outlined, size: 16, color: pri),
                  const SizedBox(width: 8),
                  TextWidget(
                    text: 'Delivery Challan Preview Mode',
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

          // Action Buttons on the Right
          Wrap(
            spacing: 10,
            children: [
              if (_isPreviewMode) ...[
                OutlinedButton.icon(
                  onPressed: _printChallan,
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
                  onPressed: () => shareDocumentPdf(context, _getChallanTitle(), _getChallanHtml(), 'download'),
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
                  onPressed: () => shareDocumentPdf(context, _getChallanTitle(), _getChallanHtml(), 'whatsapp'),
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
                  onPressed: () => shareDocumentPdf(context, _getChallanTitle(), _getChallanHtml(), 'email'),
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
                  onPressed: _saving ? null : () => _saveChallan(andPrint: false),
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
                    text: _saving ? 'Saving...' : 'Save Delivery Challan',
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
            const SizedBox(width: 8),
            TextWidget(
              text: label,
              fontsize: bodySmall,
              fontWeight: isSelected ? bold : medium,
              color: isSelected ? Colors.white : secText,
            ),
          ],
        ),
      ),
    );
  }

  // ── Live Document Preview Widget ───────────────────────────────────────────
  Widget _buildPreviewDocument() {
    final companyName = _docSettings.companyName.isNotEmpty ? _docSettings.companyName : 'TECHNO HANDS';
    final challanNoStr = _challanNoCtrl.text.trim();
    final challanDateStr = _fmtNumericDate(_challanDate);

    final partyName = _partyNameCtrl.text.trim().isNotEmpty ? _partyNameCtrl.text.trim().toUpperCase() : '';
    final partyAddr = _partyAddressCtrl.text.trim();
    final shipAddr = _shippingAddressCtrl.text.trim();
    final partyMobile = _partyMobileCtrl.text.trim();
    final partyGst = _partyGstCtrl.text.trim();
    final partyPan = _partyPanCtrl.text.trim();
    final placeOfSupply = _placeOfSupplyCtrl.text.trim();
    final poNumber = _poNoCtrl.text.trim();
    final orderNumber = _orderNoCtrl.text.trim();

    final totalQty = _totalQuantity;
    final totalQtyStr = totalQty == totalQty.roundToDouble() ? totalQty.toInt().toString() : totalQty.toString();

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
                'DELIVERY CHALLAN',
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
                      _buildMetaRow('Challan No.', challanNoStr.isNotEmpty ? challanNoStr : '-'),
                      _buildMetaRow('Challan Date', challanDateStr),
                      if (orderNumber.isNotEmpty) _buildMetaRow('Order Ref.', orderNumber),
                      if (poNumber.isNotEmpty) _buildMetaRow('PO Reference', poNumber),
                      if (placeOfSupply.isNotEmpty) _buildMetaRow('Place of Supply', placeOfSupply),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // CONSIGNEE & BUYER Badges
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Consignee (Deliver To)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF3EBDD),
                        ),
                        child: const Text(
                          'CONSIGNEE (DELIVER TO)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (partyName.isNotEmpty)
                        Text(partyName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black)),
                      Text(
                        shipAddr.isNotEmpty ? shipAddr : (partyAddr.isNotEmpty ? partyAddr : '-'),
                        style: const TextStyle(fontSize: 11, height: 1.4, color: Colors.black87),
                      ),
                      if (partyGst.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('GSTIN : $partyGst', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                        ),
                      if (partyMobile.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('Mobile : $partyMobile', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                        ),
                    ],
                  ),
                ),

                if (shipAddr.isNotEmpty && shipAddr != partyAddr) ...[
                  const SizedBox(width: 24),
                  // Buyer (Bill To)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF3EBDD),
                          ),
                          child: const Text(
                            'BUYER (BILL TO)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (partyName.isNotEmpty)
                          Text(partyName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black)),
                        Text(partyAddr.isNotEmpty ? partyAddr : '-', style: const TextStyle(fontSize: 11, height: 1.4, color: Colors.black87)),
                        if (partyGst.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text('GSTIN : $partyGst', style: const TextStyle(fontSize: 11, color: Colors.black87)),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 22),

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
                  SizedBox(width: 75, child: Text('DRG NO.', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                  SizedBox(width: 8),
                  SizedBox(width: 95, child: Text('QTY & UNIT', textAlign: TextAlign.right, maxLines: 1, softWrap: false, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black))),
                ],
              ),
            ),

            // Items List
            ..._items.where((i) => i.description.trim().isNotEmpty).toList().asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              final qtyFormatted = item.qty == item.qty.roundToDouble() ? item.qty.toInt().toString() : item.qty.toString();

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
                      width: 75,
                      child: Text(
                        item.drawingNo.isEmpty ? '-' : item.drawingNo,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 95,
                      child: Text(
                        '$qtyFormatted ${item.unit}',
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
                    child: Text('TOTAL QUANTITY', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black)),
                  ),
                  const SizedBox(width: 8),
                  const SizedBox(width: 75),
                  const SizedBox(width: 8),
                  const SizedBox(width: 70),
                  const SizedBox(width: 8),
                  const SizedBox(width: 75),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 95,
                    child: Text(
                      '$totalQtyStr Items',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Bottom Section: Terms & Receiver Acknowledgment (Left) & Authorized Signatory (Right)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Left: Receiver's Acknowledgment Box
                Expanded(
                  flex: 5,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          "RECEIVER'S ACKNOWLEDGMENT & SIGNATURE",
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Received the above mentioned goods/materials in good order, condition and exact quantity as specified in this delivery challan.',
                          style: TextStyle(fontSize: 9.5, color: Color(0xFF64748B), height: 1.3),
                        ),
                        SizedBox(height: 32),
                        Text(
                          "Receiver's Signature & Date",
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 40),

                // Right: Signatory
                Expanded(
                  flex: 4,
                  child: DocumentSignatureWidget(
                    docSettings: _docSettings,
                    signatureData: _docSettings.signatureData,
                    signatoryName: _docSettings.signatoryName,
                    signatoryTitle: _docSettings.signatoryTitle,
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

  Widget _buildCompanyDetailsCard() {
    final companyName = _docSettings.companyName.trim();
    final rawSignatory = _docSettings.signatoryName.trim();
    final propLabel = rawSignatory.isNotEmpty
        ? (rawSignatory.toLowerCase().startsWith('prop') ? rawSignatory : 'Proprietor: $rawSignatory')
        : '';
    final phone = _docSettings.companyPhone.trim();
    final address = _docSettings.companyAddress.trim();
    final email = _docSettings.companyEmail.trim();
    final website = _docSettings.companyWebsite.trim();
    final gst = _docSettings.companyGstin.trim();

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
          // Header Row: Store Icon, Company Name, Proprietor & GSTIN Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: pri.withOpacity(0.09),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.storefront_rounded, color: pri, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              TextWidget(
                                text: 'FROM : ',
                                fontsize: bodySmall,
                                fontWeight: bold,
                                color: secText,
                              ),
                              Flexible(
                                child: TextWidget(
                                  text: companyName.isNotEmpty ? companyName : 'Our Company',
                                  fontsize: titleSmall,
                                  fontWeight: bold,
                                  color: priText,
                                ),
                              ),
                            ],
                          ),
                          if (propLabel.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            TextWidget(text: propLabel, fontsize: bodySmall, color: secText),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (gst.isNotEmpty) ...[
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: pri.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: pri.withOpacity(0.25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextWidget(text: 'GSTIN: ', fontsize: 11, fontWeight: bold, color: secText),
                      TextWidget(text: gst, fontsize: 11, fontWeight: bold, color: pri),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: borderColor, height: 1),
          const SizedBox(height: 14),

          // Address Row with Location Icon
          if (address.isNotEmpty) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on_outlined, size: 16, color: pri),
                const SizedBox(width: 8),
                Expanded(
                  child: TextWidget(
                    text: address,
                    fontsize: bodySmall,
                    color: priText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          // Contacts Wrap: Phone, Email, Website
          Wrap(
            spacing: 20,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (phone.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.phone_outlined, size: 14, color: secText),
                    const SizedBox(width: 6),
                    TextWidget(
                      text: phone,
                      fontsize: bodySmall,
                      fontWeight: bold,
                      color: priText,
                    ),
                  ],
                ),
              if (email.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.email_outlined, size: 14, color: secText),
                    const SizedBox(width: 6),
                    TextWidget(
                      text: email,
                      fontsize: bodySmall,
                      color: secText,
                    ),
                  ],
                ),
              if (website.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.language_rounded, size: 14, color: secText),
                    const SizedBox(width: 6),
                    TextWidget(
                      text: website,
                      fontsize: bodySmall,
                      color: secText,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSignatoryCard() {
    final companyName = _docSettings.companyName.trim();
    final signatoryTitle = _docSettings.signatoryTitle.trim();
    final signatureData = _docSettings.signatureData;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(Icons.draw_rounded, color: pri, size: 20),
              const SizedBox(width: 8),
              TextWidget(text: 'Signature & Authorization', fontsize: titleSmall, fontWeight: bold, color: priText),
            ],
          ),
          const SizedBox(height: 24),
          TextWidget(
            text: 'For $companyName',
            fontsize: bodyMedium,
            fontWeight: bold,
            color: priText,
          ),
          const SizedBox(height: 16),
          if (signatureData.isNotEmpty) ...[
            _buildSignatureWidget(signatureData, height: 55),
            const SizedBox(height: 8),
          ] else ...[
            const SizedBox(height: 55),
          ],
          Container(
            width: 220,
            height: 1.2,
            color: borderColor,
          ),
          const SizedBox(height: 8),
          TextWidget(
            text: signatoryTitle,
            fontsize: bodySmall,
            fontWeight: bold,
            color: secText,
          ),
        ],
      ),
    );
  }

  Widget _tableCell(String text, {bool isHeader = false, TextAlign align = TextAlign.left, bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: isHeader ? 11 : 10.5,
          fontWeight: (isHeader || isBold) ? FontWeight.bold : FontWeight.normal,
          color: isHeader ? const Color(0xFF0F172A) : const Color(0xFF334155),
        ),
      ),
    );
  }

  // ── Form Cards ─────────────────────────────────────────────────────────────
  Widget _buildPartyDetailsCard() {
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
                  Icon(Icons.business_rounded, color: pri, size: 20),
                  const SizedBox(width: 8),
                  TextWidget(text: 'Bill To (Party Details)', fontsize: bodyMedium, fontWeight: bold, color: priText),
                ],
              ),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _isManuallyAddingParty = true);
                    },
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 14),
                    label: const Text('Add New Party', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 4),
                  TextButton.icon(
                    onPressed: _showPartySelectorDialog,
                    icon: const Icon(Icons.search_rounded, size: 14),
                    label: Text(_isPartyPopulated ? 'Change Party' : 'Select Existing Party', style: const TextStyle(fontSize: 12)),
                  ),
                  if (_isPartyPopulated) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16),
                      tooltip: 'Clear party',
                      onPressed: _clearParty,
                    ),
                  ],
                ],
              ),
            ],
          ),
          Divider(color: borderColor, height: 20),

          if (_isPartyPopulated) ...[
            // Party Name
            TextFormField(
              controller: _partyNameCtrl,
              decoration: InputDecoration(
                labelText: 'Party / Buyer Name *',
                prefixIcon: const Icon(Icons.business_rounded, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Party Name is required' : null,
            ),
            const SizedBox(height: 12),

            // GST & Mobile
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _partyGstCtrl,
                    decoration: InputDecoration(
                      labelText: 'Party GSTIN',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _partyMobileCtrl,
                    decoration: InputDecoration(
                      labelText: 'Mobile Number',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Shipping Address / Delivery Location
            TextFormField(
              controller: _shippingAddressCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Delivery / Shipping Address',
                prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.business_rounded, size: 40, color: hintColor.withOpacity(0.5)),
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
    );
  }

  Widget _buildDocumentDetailsCard() {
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
            children: [
              Icon(Icons.receipt_long_rounded, color: pri, size: 20),
              const SizedBox(width: 8),
              TextWidget(text: 'Challan Details & Reference', fontsize: titleSmall, fontWeight: bold, color: priText),
            ],
          ),
          const SizedBox(height: 16),

          // Challan No & Date
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _challanNoCtrl,
                  decoration: InputDecoration(
                    labelText: 'Challan No *',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Challan No required' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _challanDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (d != null) setState(() => _challanDate = d);
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Challan Date',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                    ),
                    child: Text(_fmtNumericDate(_challanDate)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Order Reference No & PO No
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _orderNoCtrl,
                  decoration: InputDecoration(
                    labelText: 'Order No / Ref',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _poNoCtrl,
                  decoration: InputDecoration(
                    labelText: 'Customer PO No',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Place of Supply
          TextFormField(
            controller: _placeOfSupplyCtrl,
            decoration: InputDecoration(
              labelText: 'Place of Supply / State',
              prefixIcon: const Icon(Icons.map_outlined, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsTableCard() {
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
                  Icon(Icons.inventory_2_rounded, color: pri, size: 20),
                  const SizedBox(width: 8),
                  TextWidget(text: 'Consignment Items', fontsize: titleSmall, fontWeight: bold, color: priText),
                ],
              ),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _showItemMasterSelectorDialog,
                    icon: Icon(Icons.inventory_2_outlined, size: 18, color: pri),
                    label: Text('Select from Master', style: TextStyle(color: pri, fontWeight: semiBold)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: pri),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _items.add(DeliveryChallanItem(
                          description: '',
                          subDescription: '',
                          hsn: '',
                          material: '',
                          drawingNo: '',
                          qty: 1,
                          unit: 'PCS',
                        ));
                      });
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Row'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: pri,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Items Table Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: lightBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: const Row(
              children: [
                SizedBox(width: 32, child: Text('NO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                SizedBox(width: 8),
                Expanded(child: Text('ITEM & SUB-DESCRIPTION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                SizedBox(width: 8),
                SizedBox(width: 100, child: Text('HSN CODE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                SizedBox(width: 8),
                SizedBox(width: 110, child: Text('MATERIAL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                SizedBox(width: 8),
                SizedBox(width: 120, child: Text('DRAWING NO.', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                SizedBox(width: 8),
                SizedBox(width: 110, child: Text('QTY & UNIT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)))),
                SizedBox(width: 8),
                SizedBox(width: 32),
              ],
            ),
          ),
          const SizedBox(height: 4),

          // Items List
          if (_items.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.inventory_2_outlined, size: 28, color: hintColor.withOpacity(0.6)),
                  const SizedBox(height: 8),
                  Text(
                    'No consignment items added yet. Click "+ Add Row" or "Select from Master" to add items.',
                    style: TextStyle(color: hintColor, fontSize: 12.5),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _items.length,
            separatorBuilder: (_, __) => const Divider(height: 1, thickness: 1, color: borderColor),
            itemBuilder: (context, idx) {
              final item = _items[idx];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // NO
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${idx + 1}',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: secText),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // ITEM & SUB-DESCRIPTION
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 32,
                            child: TextFormField(
                              initialValue: item.description,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: priText),
                              decoration: const InputDecoration(
                                hintText: 'Item Description *',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                              ),
                              onChanged: (v) => item.description = v,
                            ),
                          ),
                          const SizedBox(height: 2),
                          SizedBox(
                            height: 24,
                            child: TextFormField(
                              initialValue: item.subDescription,
                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                              decoration: const InputDecoration(
                                hintText: 'Sub-description / Remarks (optional)',
                                prefixIcon: Icon(Icons.subdirectory_arrow_right_rounded, size: 13, color: Color(0xFF64748B)),
                                prefixIconConstraints: BoxConstraints(minWidth: 16, minHeight: 16),
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                              ),
                              onChanged: (v) => item.subDescription = v,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // HSN CODE
                    SizedBox(
                      width: 100,
                      height: 32,
                      child: TextFormField(
                        initialValue: item.hsn,
                        style: TextStyle(fontSize: 12, color: priText),
                        decoration: const InputDecoration(
                          hintText: 'HSN Code',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                        onChanged: (v) => item.hsn = v,
                      ),
                    ),
                    const SizedBox(width: 8),

                    // MATERIAL
                    SizedBox(
                      width: 110,
                      height: 32,
                      child: TextFormField(
                        initialValue: item.material,
                        style: TextStyle(fontSize: 12, color: priText),
                        decoration: const InputDecoration(
                          hintText: 'Material / Grade',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                        onChanged: (v) => item.material = v,
                      ),
                    ),
                    const SizedBox(width: 8),

                    // DRAWING NO.
                    SizedBox(
                      width: 120,
                      height: 32,
                      child: TextFormField(
                        initialValue: item.drawingNo,
                        style: TextStyle(fontSize: 12, color: priText),
                        decoration: const InputDecoration(
                          hintText: 'Drawing No.',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                        onChanged: (v) => item.drawingNo = v,
                      ),
                    ),
                    const SizedBox(width: 8),

                    // QTY & UNIT
                    SizedBox(
                      width: 110,
                      height: 32,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: TextFormField(
                              initialValue: item.qty.toString(),
                              keyboardType: TextInputType.number,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: priText),
                              decoration: const InputDecoration(
                                hintText: 'Qty',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                              ),
                              onChanged: (v) {
                                setState(() {
                                  item.qty = double.tryParse(v) ?? 0.0;
                                  item.unit = 'PCS';
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'PCS',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: secText),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Delete Row Button
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: IconButton(
                        icon: Icon(Icons.delete_outline_rounded, color: error, size: 18),
                        tooltip: 'Delete item',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: _items.length > 1
                            ? () {
                                setState(() {
                                  _items.removeAt(idx);
                                });
                              }
                            : null,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showItemMasterSelectorDialog() {
    String search = '';
    final selected = <ItemMasterModel>{};

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDState) {
          final q = search.trim().toLowerCase();
          final filtered = _masterItems.where((i) {
            return q.isEmpty ||
                i.name.toLowerCase().contains(q) ||
                i.itemCode.toLowerCase().contains(q) ||
                i.drawingNo.toLowerCase().contains(q) ||
                i.grade.toLowerCase().contains(q) ||
                i.productName.toLowerCase().contains(q);
          }).toList();

          return Dialog(
            backgroundColor: priBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              width: 720,
              height: 580,
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.inventory_2_rounded, color: pri),
                          const SizedBox(width: 10),
                          TextWidget(text: 'Select Items from Inventory Items', fontsize: titleMedium, fontWeight: bold, color: priText),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Search by Item Name, Code, Grade, HSN...',
                      prefixIcon: Icon(Icons.search, color: pri),
                      filled: true,
                      fillColor: secBg,
                    ),
                    onChanged: (v) => setDState(() => search = v),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('No items match search criteria.'))
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, idx) {
                              final it = filtered[idx];
                              final isSel = selected.contains(it);
                              return CheckboxListTile(
                                value: isSel,
                                activeColor: pri,
                                title: Text(it.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                subtitle: Text(
                                  'Code: ${it.itemCode} • Grade: ${it.grade} • Rate: ₹${it.rate.toStringAsFixed(2)} • Stock: ${it.stockQty.toStringAsFixed(0)} ${it.unit}',
                                  style: TextStyle(fontSize: 12, color: secText),
                                ),
                                onChanged: (v) {
                                  setDState(() {
                                    if (v == true) {
                                      selected.add(it);
                                    } else {
                                      selected.remove(it);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: selected.isEmpty
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                setState(() {
                                  // remove single empty row if present
                                  if (_items.length == 1 && _items.first.description.trim().isEmpty) {
                                    _items.clear();
                                  }
                                  for (final it in selected) {
                                    final drawing = it.drawingNo.trim();
                                    final unitStr = it.unit.isNotEmpty ? it.unit : 'PCS';
                                    _items.add(DeliveryChallanItem(
                                      description: it.name,
                                      subDescription: it.productName,
                                      hsn: it.hsn,
                                      material: it.grade,
                                      drawingNo: drawing,
                                      qty: 1,
                                      unit: unitStr,
                                    ));
                                  }
                                });
                              },
                        style: ElevatedButton.styleFrom(backgroundColor: pri),
                        child: Text('Add ${selected.length} Item(s)', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
