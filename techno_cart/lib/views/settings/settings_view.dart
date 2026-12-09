import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/utils/file_picker_helper.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/widget/document_letterhead_widget.dart';
import 'package:techno_cart/services/document_settings_service.dart';
import 'package:techno_cart/services/quotation_service.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/auth_service.dart';


class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  int _activeTab = 0; // 0 = Profile, 1 = Password, 2 = Document & Billing Settings

  // Profile Form fields
  final _nameController = TextEditingController(text: 'Admin User');
  final _emailController = TextEditingController(text: 'admin@technohand.com');
  final _phoneController = TextEditingController(text: '+91 98765 43210');
  final _roleController = TextEditingController(text: 'Administrator');
  final _empIdController = TextEditingController(text: 'EMP-001');

  // Change Password Form fields
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;


  // Document Config fields (Common)
  final _docSettings = DocumentSettingsService();
  late final _companyNameController = TextEditingController(text: _docSettings.companyName);
  late final _companyAddressController = TextEditingController(text: _docSettings.companyAddress);
  late final _companyEmailController = TextEditingController(text: _docSettings.companyEmail);
  late final _companyWebsiteController = TextEditingController(text: _docSettings.companyWebsite);
  late final _companyPhoneController = TextEditingController(text: _docSettings.companyPhone);
  late final _companyGstinController = TextEditingController(text: _docSettings.companyGstin);
  late final _companyPanController = TextEditingController(text: _docSettings.companyPan);
  late final _companyDealsInController = TextEditingController(text: _docSettings.companyDealsIn);
  late final _companyStateController = TextEditingController(text: _docSettings.companyState);

  // Letterhead Style & Colors
  String _letterheadStyle = 'classic';
  String _letterheadColor = '#135D38';
  String _headerFontFamily = 'Stencil Bold';
  double _headerFontSize = 24.0;
  double _logoSize = 95.0;
  String _footerFontFamily = 'serif';
  double _footerFontSize = 11.0;
  String _headerTitleColor = '#135D38';
  String _headerSubtitleColor = '#7C2D12';
  String _footerLineColor = '#135D38';
  String _footerTextColor = '#7C2D12';

  late final _headerTitleColorController = TextEditingController(text: _docSettings.headerTitleColor.isNotEmpty ? _docSettings.headerTitleColor : '#135D38');
  late final _headerSubtitleColorController = TextEditingController(text: _docSettings.headerSubtitleColor.isNotEmpty ? _docSettings.headerSubtitleColor : '#7C2D12');
  late final _footerLineColorController = TextEditingController(text: _docSettings.footerLineColor.isNotEmpty ? _docSettings.footerLineColor : '#135D38');
  late final _footerTextColorController = TextEditingController(text: _docSettings.footerTextColor.isNotEmpty ? _docSettings.footerTextColor : '#7C2D12');

  // Visibility Toggles
  bool _showLogo = true;
  bool _showHeaderGstin = true;
  bool _showHeaderPan = true;
  bool _showHeaderDealsIn = true;
  bool _showFooterAddress = true;
  bool _showFooterPhone = true;
  bool _showFooterEmail = true;
  bool _showFooterWebsite = true;

  String? _headerImageData;
  String? _footerImageData;
  String _letterheadHeaderMode = 'template';
  String _letterheadFooterMode = 'template';

  // Bank fields
  late final _bankHolderNameController = TextEditingController(text: _docSettings.bankHolderName);
  late final _bankNameController = TextEditingController(text: _docSettings.bankName);
  late final _bankAccountNoController = TextEditingController(text: _docSettings.bankAccountNo);
  late final _bankBranchController = TextEditingController(text: _docSettings.bankBranch);
  late final _bankIfscController = TextEditingController(text: _docSettings.bankIfsc);
  late final _bankAccountTypeController = TextEditingController(text: _docSettings.bankAccountType);

  // Signatory & Images
  late final _signatoryNameController = TextEditingController(text: _docSettings.signatoryName);
  late final _signatoryTitleController = TextEditingController(text: _docSettings.signatoryTitle);
  late final _rawMaterialSignatoryController = TextEditingController(text: _docSettings.rawMaterialSignatoryName);
  late final _toolKitSignatoryController = TextEditingController(text: _docSettings.toolKitSignatoryName);
  bool _useDocSettingsForRmApprover = false;
  bool _useDocSettingsForToolApprover = false;
  String? _signatureData;
  String? _companyLogoData;

  static String _getCurrentFy() {
    final d = DateTime.now();
    final year = d.year;
    final month = d.month;
    final startYr = month >= 4 ? year : year - 1;
    final endYr = startYr + 1;
    return '${startYr.toString().substring(2)}-${endYr.toString().substring(2)}';
  }

  // Single Global Company Terms & Conditions
  late final _termsController = TextEditingController(text: _docSettings.termsAndConditions);

  // Sales & Dispatch Prefixes & Numbers
  late final _invoicePrefixController = TextEditingController(text: _docSettings.invoicePrefix.isNotEmpty ? _docSettings.invoicePrefix : 'TH/${_getCurrentFy()}/');
  late final _invoiceNextNumberController = TextEditingController(text: _docSettings.invoiceNextNumber.toString());

  late final _proformaPrefixController = TextEditingController(text: _docSettings.proformaPrefix.isNotEmpty ? _docSettings.proformaPrefix : 'PI-${DateTime.now().year}-');
  late final _proformaNextNumberController = TextEditingController(text: _docSettings.proformaNextNumber.toString());

  late final _quotationPrefixController = TextEditingController(text: _docSettings.quotationPrefix.isNotEmpty ? _docSettings.quotationPrefix : 'TH/Q/${_getCurrentFy()}/');
  late final _quotationNextNumberController = TextEditingController(text: _docSettings.quotationNextNumber.toString());

  late final _challanPrefixController = TextEditingController(text: _docSettings.challanPrefix.isNotEmpty ? _docSettings.challanPrefix : 'TH/DC/${_getCurrentFy()}/');
  late final _challanNextNumberController = TextEditingController(text: _docSettings.challanNextNumber.toString());

  late final _dispatchPrefixController = TextEditingController(text: _docSettings.dispatchPrefix.isNotEmpty ? _docSettings.dispatchPrefix : 'DISP/');
  late final _dispatchNextNumberController = TextEditingController(text: _docSettings.dispatchNextNumber.toString());

  // Purchases & Notes Prefixes & Numbers
  late final _purchaseInvoicePrefixController = TextEditingController(text: _docSettings.purchaseInvoicePrefix.isNotEmpty ? _docSettings.purchaseInvoicePrefix : 'PINV-${DateTime.now().year}-');
  late final _purchaseInvoiceNextNumberController = TextEditingController(text: _docSettings.purchaseInvoiceNextNumber.toString());

  late final _creditNotePrefixController = TextEditingController(text: _docSettings.creditNotePrefix.isNotEmpty ? _docSettings.creditNotePrefix : 'CN-');
  late final _creditNoteNextNumberController = TextEditingController(text: _docSettings.creditNoteNextNumber.toString());

  late final _debitNotePrefixController = TextEditingController(text: _docSettings.debitNotePrefix.isNotEmpty ? _docSettings.debitNotePrefix : 'DN-');
  late final _debitNoteNextNumberController = TextEditingController(text: _docSettings.debitNoteNextNumber.toString());

  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();
  final _docBillingFormKey = GlobalKey<FormState>();

  bool _savingProfile = false;
  bool _updatingPassword = false;
  bool _savingDocSettings = false;
  bool _isLoadingSettings = true;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    _loadDocumentSettings();
  }

  Future<void> _loadUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final localUsername = prefs.getString('username') ?? ApiService.username ?? '';
    final localEmail = prefs.getString('email') ?? '';
    final localRole = prefs.getString('role') ?? ApiService.userRole ?? '';

    if (mounted) {
      setState(() {
        if (localUsername.isNotEmpty) _nameController.text = localUsername;
        if (localEmail.isNotEmpty) _emailController.text = localEmail;
        if (localRole.isNotEmpty) _roleController.text = localRole;
      });
    }

    final user = await AuthService.getCurrentUser();
    if (user != null && mounted) {
      setState(() {
        if (user['username'] != null && user['username'].toString().isNotEmpty) {
          _nameController.text = user['username'].toString();
        }
        if (user['email'] != null && user['email'].toString().isNotEmpty) {
          _emailController.text = user['email'].toString();
        }
        if (user['phone'] != null && user['phone'].toString().isNotEmpty) {
          _phoneController.text = user['phone'].toString();
        }
        if (user['role'] != null && user['role'].toString().isNotEmpty) {
          _roleController.text = user['role'].toString();
        }
        if (user['_id'] != null) {
          _empIdController.text = user['_id'].toString().length >= 8 
              ? user['_id'].toString().substring(0, 8).toUpperCase() 
              : user['_id'].toString();
        }
      });
    }
  }

  Future<void> _loadDocumentSettings() async {
    await DocumentSettingsService.fetchSettings();
    if (mounted) {
      setState(() {
        _isLoadingSettings = false;
        _companyNameController.text = _docSettings.companyName;
        _companyAddressController.text = _docSettings.companyAddress;
        _companyEmailController.text = _docSettings.companyEmail;
        _companyWebsiteController.text = _docSettings.companyWebsite;
        _companyPhoneController.text = _docSettings.companyPhone;
        _companyLogoData = _docSettings.logoData;
        _companyGstinController.text = _docSettings.companyGstin;
        _companyPanController.text = _docSettings.companyPan;
        _companyDealsInController.text = _docSettings.companyDealsIn;
        _companyStateController.text = _docSettings.companyState;
        _headerImageData = _docSettings.headerImageData;
        _footerImageData = _docSettings.footerImageData;
        _letterheadHeaderMode = _docSettings.letterheadHeaderMode;
        _letterheadFooterMode = _docSettings.letterheadFooterMode;
        _letterheadStyle = _docSettings.letterheadStyle.isNotEmpty ? _docSettings.letterheadStyle : 'classic';
        _headerFontFamily = _docSettings.headerFontFamily.isNotEmpty ? _docSettings.headerFontFamily : 'Stencil Bold';
        _headerFontSize = _docSettings.headerFontSize > 0 ? _docSettings.headerFontSize : 24.0;
        _logoSize = _docSettings.logoSize > 0 ? _docSettings.logoSize : 95.0;
        _footerFontFamily = _docSettings.footerFontFamily.isNotEmpty ? _docSettings.footerFontFamily : 'serif';
        _footerFontSize = _docSettings.footerFontSize > 0 ? _docSettings.footerFontSize : 11.0;
        _letterheadColor = _docSettings.letterheadColor.isNotEmpty ? _docSettings.letterheadColor : '#135D38';
        _headerTitleColor = _docSettings.headerTitleColor.isNotEmpty ? _docSettings.headerTitleColor : _docSettings.letterheadColor;
        _headerSubtitleColor = _docSettings.headerSubtitleColor.isNotEmpty ? _docSettings.headerSubtitleColor : '#7C2D12';
        _footerLineColor = _docSettings.footerLineColor.isNotEmpty ? _docSettings.footerLineColor : _docSettings.letterheadColor;
        _footerTextColor = _docSettings.footerTextColor.isNotEmpty ? _docSettings.footerTextColor : '#7C2D12';

        _headerTitleColorController.text = _headerTitleColor;
        _headerSubtitleColorController.text = _headerSubtitleColor;
        _footerLineColorController.text = _footerLineColor;
        _footerTextColorController.text = _footerTextColor;

        _showLogo = _docSettings.showLogo;
        _showHeaderGstin = _docSettings.showHeaderGstin;
        _showHeaderPan = _docSettings.showHeaderPan;
        _showHeaderDealsIn = _docSettings.showHeaderDealsIn;
        _showFooterAddress = _docSettings.showFooterAddress;
        _showFooterPhone = _docSettings.showFooterPhone;
        _showFooterEmail = _docSettings.showFooterEmail;
        _showFooterWebsite = _docSettings.showFooterWebsite;

        _bankHolderNameController.text = _docSettings.bankHolderName.isNotEmpty ? _docSettings.bankHolderName : _docSettings.companyName;
        _bankNameController.text = _docSettings.bankName;
        _bankAccountNoController.text = _docSettings.bankAccountNo;
        _bankBranchController.text = _docSettings.bankBranch;
        _bankIfscController.text = _docSettings.bankIfsc;
        _bankAccountTypeController.text = _docSettings.bankAccountType.isNotEmpty ? _docSettings.bankAccountType : 'Current Account';

        _signatoryNameController.text = _docSettings.signatoryName;
        _signatoryTitleController.text = _docSettings.signatoryTitle.isNotEmpty ? _docSettings.signatoryTitle : 'Authorized Signatory';
        _rawMaterialSignatoryController.text = _docSettings.rawMaterialSignatoryName;
        _toolKitSignatoryController.text = _docSettings.toolKitSignatoryName;
        _useDocSettingsForRmApprover = _docSettings.useDocSettingsForRmApprover;
        _useDocSettingsForToolApprover = _docSettings.useDocSettingsForToolApprover;
        _signatureData = _docSettings.signatureData;

        _termsController.text = _docSettings.termsAndConditions;

        _invoicePrefixController.text = _cleanPrefixDisplay(_docSettings.invoicePrefix, fallback: 'TH/${_getCurrentFy()}/');
        _invoiceNextNumberController.text = _docSettings.invoiceNextNumber.toString();

        _proformaPrefixController.text = _cleanPrefixDisplay(_docSettings.proformaPrefix, fallback: 'PI-${DateTime.now().year}-');
        _proformaNextNumberController.text = _docSettings.proformaNextNumber.toString();

        _quotationPrefixController.text = _cleanPrefixDisplay(_docSettings.quotationPrefix, fallback: 'TH/Q/${_getCurrentFy()}/');
        _quotationNextNumberController.text = _docSettings.quotationNextNumber.toString();

        _challanPrefixController.text = _cleanPrefixDisplay(_docSettings.challanPrefix, fallback: 'TH/DC/${_getCurrentFy()}/');
        final extractedChallanNum = _extractedTrailingNumber(_docSettings.challanPrefix);
        _challanNextNumberController.text = (_docSettings.challanNextNumber > 1 || extractedChallanNum == null)
            ? _docSettings.challanNextNumber.toString()
            : extractedChallanNum.toString();

        _dispatchPrefixController.text = _cleanPrefixDisplay(_docSettings.dispatchPrefix, fallback: 'DISP/');
        _dispatchNextNumberController.text = _docSettings.dispatchNextNumber.toString();

        _purchaseInvoicePrefixController.text = _cleanPrefixDisplay(_docSettings.purchaseInvoicePrefix, fallback: 'PINV-${DateTime.now().year}-');
        _purchaseInvoiceNextNumberController.text = _docSettings.purchaseInvoiceNextNumber.toString();

        _creditNotePrefixController.text = _cleanPrefixDisplay(_docSettings.creditNotePrefix, fallback: 'CN-');
        _creditNoteNextNumberController.text = _docSettings.creditNoteNextNumber.toString();

        _debitNotePrefixController.text = _cleanPrefixDisplay(_docSettings.debitNotePrefix, fallback: 'DN-');
        _debitNoteNextNumberController.text = _docSettings.debitNoteNextNumber.toString();
      });
    }
  }

  Future<void> _pickHeaderBannerImage() async {
    try {
      final fileData = await pickImageFileData();
      if (fileData != null && fileData['base64'] != null) {
        final base64Str = fileData['base64']!;
        setState(() {
          _headerImageData = base64Str;
          _letterheadHeaderMode = 'custom_image';
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload header banner: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _pickFooterBannerImage() async {
    try {
      final fileData = await pickImageFileData();
      if (fileData != null && fileData['base64'] != null) {
        final base64Str = fileData['base64']!;
        setState(() {
          _footerImageData = base64Str;
          _letterheadFooterMode = 'custom_image';
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload footer banner: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _pickCompanyLogoImage() async {
    try {
      final fileData = await pickImageFileData();
      if (fileData != null && fileData['base64'] != null) {
        final base64Str = fileData['base64']!;
        setState(() {
          _companyLogoData = base64Str;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload logo image: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildLogoDisplay(String? logoData, {String defaultInitial = 'T', double size = 44}) {
    if (logoData != null && logoData.isNotEmpty) {
      if (logoData.startsWith('data:image') || logoData.startsWith('http') || logoData.length > 100) {
        try {
          String cleanBase64 = logoData;
          if (logoData.contains(',')) {
            cleanBase64 = logoData.split(',').last;
          }
          final bytes = base64Decode(cleanBase64);
          return ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.memory(
              bytes,
              width: size,
              height: size,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _buildFallbackInitial(defaultInitial, size),
            ),
          );
        } catch (_) {}
      }
    }
    return _buildFallbackInitial(defaultInitial, size);
  }

  Widget _buildFallbackInitial(String text, double size) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: pri.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: pri.withOpacity(0.3)),
      ),
      child: TextWidget(
        text: text.isNotEmpty ? text : 'T',
        fontsize: 18,
        fontWeight: bold,
        color: pri,
      ),
    );
  }

  Widget _buildSimpleColorInputField({
    required String label,
    required TextEditingController controller,
    required String currentColor,
    required ValueChanged<String> onChanged,
    String hint = 'e.g. blue, green, maroon, navy, #135D38',
  }) {
    final activeColor = parseLetterheadColor(controller.text.trim().isNotEmpty ? controller.text.trim() : currentColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: activeColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black26),
              ),
            ),
            const SizedBox(width: 6),
            TextWidget(text: label, fontsize: 11, fontWeight: bold, color: priText),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            hintText: hint,
            hintStyle: TextStyle(fontSize: 11, color: hintColor),
            suffixIcon: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: activeColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black38, width: 1.5),
                  boxShadow: [
                    BoxShadow(color: activeColor.withOpacity(0.35), blurRadius: 4, spreadRadius: 1),
                  ],
                ),
              ),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: pri, width: 1.5)),
          ),
          onChanged: (val) {
            final trimmed = val.trim();
            setState(() {
              onChanged(trimmed);
            });
          },
        ),
      ],
    );
  }

  Widget _buildToggleChip(String label, bool value, ValueChanged<bool> onChanged, IconData icon) {
    return FilterChip(
      avatar: Icon(icon, size: 14, color: value ? pri : hintColor),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: value ? FontWeight.bold : FontWeight.normal,
          color: value ? pri : priText,
        ),
      ),
      selected: value,
      onSelected: (val) => setState(() => onChanged(val)),
      selectedColor: pri.withOpacity(0.12),
      checkmarkColor: pri,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: value ? pri : borderColor,
          width: value ? 1.3 : 1,
        ),
      ),
    );
  }

  Future<void> _pickSignatureImage() async {
    try {
      final fileData = await pickImageFileData();
      if (fileData != null && fileData['base64'] != null) {
        final base64Str = fileData['base64']!;
        setState(() {
          _signatureData = base64Str;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload signature image: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildSignatureDisplay(String? sigData) {
    if (sigData == null || sigData.isEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.draw_rounded, size: 22, color: hintColor),
          const SizedBox(height: 4),
          TextWidget(text: 'No signature uploaded', fontsize: 10, color: hintColor),
        ],
      );
    }

    if (sigData.startsWith('data:image') || sigData.startsWith('http') || sigData.length > 100) {
      try {
        String cleanBase64 = sigData;
        if (sigData.contains(',')) {
          cleanBase64 = sigData.split(',').last;
        }
        final bytes = base64Decode(cleanBase64);
        return ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.memory(
            bytes,
            height: 70,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => TextWidget(text: 'Invalid image format', fontsize: 11, color: Colors.red),
          ),
        );
      } catch (_) {}
    }

    return TextWidget(
      text: sigData,
      fontsize: 18,
      fontWeight: bold,
      color: const Color(0xFF1E3A8A),
    );
  }

  Widget _buildSlipApproverCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isFixedMode,
    required ValueChanged<bool> onModeChanged,
    required TextEditingController controller,
    required String hintText,
  }) {
    final currentLoginUser = (ApiService.username != null && ApiService.username!.trim().isNotEmpty)
        ? ApiService.username!.trim()
        : 'Logged-in User';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isFixedMode ? pri.withOpacity(0.5) : borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Icon & Active Mode Status Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: pri.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, size: 20, color: pri),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextWidget(text: title, fontsize: 13, fontWeight: bold, color: priText),
                          const SizedBox(height: 2),
                          TextWidget(text: subtitle, fontsize: 10, color: secText, oflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: !isFixedMode ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: !isFixedMode ? pri.withOpacity(0.3) : Colors.orange.shade300),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(!isFixedMode ? Icons.check_circle_rounded : Icons.lock_rounded,
                        size: 13, color: !isFixedMode ? pri : Colors.orange.shade800),
                    const SizedBox(width: 5),
                    TextWidget(
                      text: !isFixedMode ? 'Active: $currentLoginUser' : 'Active: Fixed Mode',
                      fontsize: 10.5,
                      fontWeight: bold,
                      color: !isFixedMode ? pri : Colors.orange.shade800,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, thickness: 1),
          const SizedBox(height: 14),

          TextWidget(text: 'Select Signatory Source:', fontsize: 11, fontWeight: bold, color: priText),
          const SizedBox(height: 8),

          // Option 1: Dynamic Logged-in User Tile
          InkWell(
            onTap: () => onModeChanged(false),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: !isFixedMode ? pri.withOpacity(0.06) : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: !isFixedMode ? pri : borderColor, width: !isFixedMode ? 1.5 : 1),
              ),
              child: Row(
                children: [
                  Icon(
                    !isFixedMode ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: !isFixedMode ? pri : hintColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            TextWidget(
                              text: 'Use Logged-in User Account',
                              fontsize: 12,
                              fontWeight: bold,
                              color: !isFixedMode ? pri : priText,
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: pri.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: TextWidget(text: 'Recommended', fontsize: 9, fontWeight: bold, color: pri),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        TextWidget(
                          text: 'Slip will automatically print with whoever is logged in (currently: "$currentLoginUser")',
                          fontsize: 10.5,
                          color: secText,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Option 2: Fixed Signatory Name Tile
          InkWell(
            onTap: () => onModeChanged(true),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isFixedMode ? pri.withOpacity(0.06) : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: isFixedMode ? pri : borderColor, width: isFixedMode ? 1.5 : 1),
              ),
              child: Row(
                children: [
                  Icon(
                    isFixedMode ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: isFixedMode ? pri : hintColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          text: 'Use Fixed Custom Name',
                          fontsize: 12,
                          fontWeight: bold,
                          color: isFixedMode ? pri : priText,
                        ),
                        const SizedBox(height: 3),
                        TextWidget(
                          text: 'Always prints the custom name entered below on all slips, ignoring who is logged in',
                          fontsize: 10.5,
                          color: secText,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Custom / Fallback Input Field
          Row(
            children: [
              Icon(isFixedMode ? Icons.edit_note_rounded : Icons.info_outline_rounded, size: 14, color: isFixedMode ? pri : hintColor),
              const SizedBox(width: 6),
              TextWidget(
                text: isFixedMode ? 'Fixed Signatory Name to Print on Slips' : 'Fallback Name (used only if user is logged out)',
                fontsize: 11,
                fontWeight: bold,
                color: isFixedMode ? priText : secText,
              ),
              if (isFixedMode) ...[
                const SizedBox(width: 4),
                TextWidget(text: '*', fontsize: 11, fontWeight: bold, color: Colors.red),
              ],
            ],
          ),
          const SizedBox(height: 8),
          InputTextField(
            controller: controller,
            enabled: true,
            isValidatorEnable: false,
            hintText: hintText,
          ),
        ],
      ),
    );
  }

  String _cleanPrefixDisplay(String prefix, {String fallback = ''}) {
    final trimmed = prefix.trim();
    if (trimmed.isEmpty) return fallback;
    final cleaned = trimmed.replaceFirst(RegExp(r'/+\d+$'), '/');
    return cleaned;
  }

  int? _extractedTrailingNumber(String prefix) {
    final match = RegExp(r'/+(\d+)$').firstMatch(prefix.trim());
    if (match != null) {
      return int.tryParse(match.group(1)!);
    }
    return null;
  }

  Widget _buildDocPrefixRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required TextEditingController prefixCtrl,
    required TextEditingController numberCtrl,
    required int padLength,
    bool isEven = false,
    bool isLast = false,
  }) {
    final prefix = prefixCtrl.text.trim();
    final numVal = int.tryParse(numberCtrl.text.trim()) ?? 1;
    final cleanPrefix = prefix.isEmpty
        ? ''
        : ((prefix.endsWith('/') || prefix.endsWith('-')) ? prefix : '$prefix/');
    final previewStr = cleanPrefix.isEmpty
        ? '-'
        : '$cleanPrefix${numVal.toString().padLeft(padLength, '0')}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8.5),
      decoration: BoxDecoration(
        color: isEven ? Colors.white : const Color(0xFFFBFBFD),
        border: isLast ? null : Border(bottom: BorderSide(color: borderColor.withValues(alpha: 0.5))),
      ),
      child: Row(
        children: [
          // 1. Document Type & Subtitle (flex: 7)
          Expanded(
            flex: 7,
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: pri.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 17, color: pri),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextWidget(
                        text: title,
                        fontsize: 13,
                        fontWeight: semiBold,
                        color: priText,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: secText.withValues(alpha: 0.85),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),

          // 2. Prefix Code (flex: 6)
          Expanded(
            flex: 6,
            child: TextFormField(
              controller: prefixCtrl,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, fontFamily: 'monospace'),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9.5),
                hintText: 'e.g. TH/DC/${_getCurrentFy()}/',
                hintStyle: TextStyle(fontSize: 11, color: hintColor),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
              ),
            ),
          ),
          const SizedBox(width: 14),

          // 3. Next Number (flex: 3)
          Expanded(
            flex: 3,
            child: TextFormField(
              controller: numberCtrl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9.5),
                hintText: '1',
                hintStyle: TextStyle(fontSize: 11, color: hintColor),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: borderColor)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: pri, width: 1.5)),
              ),
            ),
          ),
          const SizedBox(width: 14),

          // 4. Live Sample Preview Badge (flex: 6)
          Expanded(
            flex: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8.5),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: const BoxDecoration(
                      color: Color(0xFF16A34A),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check, size: 9, color: Colors.white),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      previewStr,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        color: Color(0xFF15803D),
                        letterSpacing: 0.3,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _roleController.dispose();
    _empIdController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();

    _companyNameController.dispose();
    _companyAddressController.dispose();
    _companyEmailController.dispose();
    _companyWebsiteController.dispose();
    _companyPhoneController.dispose();
    _companyGstinController.dispose();
    _companyStateController.dispose();

    _bankHolderNameController.dispose();
    _bankNameController.dispose();
    _bankAccountNoController.dispose();
    _bankBranchController.dispose();
    _bankIfscController.dispose();
    _bankAccountTypeController.dispose();

    _signatoryNameController.dispose();
    _signatoryTitleController.dispose();
    _rawMaterialSignatoryController.dispose();
    _toolKitSignatoryController.dispose();
    _termsController.dispose();

    _invoicePrefixController.dispose();
    _invoiceNextNumberController.dispose();
    _proformaPrefixController.dispose();
    _proformaNextNumberController.dispose();
    _quotationPrefixController.dispose();
    _quotationNextNumberController.dispose();
    _challanPrefixController.dispose();
    _challanNextNumberController.dispose();
    _dispatchPrefixController.dispose();
    _dispatchNextNumberController.dispose();

    _purchaseInvoicePrefixController.dispose();
    _purchaseInvoiceNextNumberController.dispose();
    _creditNotePrefixController.dispose();
    _creditNoteNextNumberController.dispose();
    _debitNotePrefixController.dispose();
    _debitNoteNextNumberController.dispose();

    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_profileFormKey.currentState!.validate()) return;
    setState(() => _savingProfile = true);

    final res = await AuthService.updateProfile(
      username: _nameController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _savingProfile = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: res['message'] ?? 'Profile updated successfully!',
            fontsize: bodySmall,
            fontWeight: semiBold,
            color: Colors.white,
          ),
          backgroundColor: success,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: res['message'] ?? 'Failed to update profile',
            fontsize: bodySmall,
            fontWeight: semiBold,
            color: Colors.white,
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _updatePassword() async {
    if (!_passwordFormKey.currentState!.validate()) return;
    setState(() => _updatingPassword = true);

    final res = await AuthService.changePassword(
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
    );

    if (!mounted) return;
    setState(() => _updatingPassword = false);

    if (res['success'] == true) {
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: 'Password updated successfully! Redirecting to login...',
            fontsize: bodySmall,
            fontWeight: semiBold,
            color: Colors.white,
          ),
          backgroundColor: success,
          duration: const Duration(milliseconds: 1500),
        ),
      );

      await Future.delayed(const Duration(milliseconds: 1000));
      await AuthService.logout();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextWidget(
            text: res['message'] ?? 'Failed to update password',
            fontsize: bodySmall,
            fontWeight: semiBold,
            color: Colors.white,
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }


  Future<void> _saveAllDocumentSettings() async {
    if (!_docBillingFormKey.currentState!.validate()) return;
    setState(() => _savingDocSettings = true);

    _docSettings.companyName = _companyNameController.text.trim();
    _docSettings.companyAddress = _companyAddressController.text.trim();
    _docSettings.companyEmail = _companyEmailController.text.trim();
    _docSettings.companyWebsite = _companyWebsiteController.text.trim();
    _docSettings.companyPhone = _companyPhoneController.text.trim();
    _docSettings.logoText = _companyNameController.text.trim().isNotEmpty ? _companyNameController.text.trim()[0].toUpperCase() : '';
    _docSettings.logoData = _companyLogoData ?? '';
    _docSettings.companyGstin = _companyGstinController.text.trim();
    _docSettings.companyPan = _companyPanController.text.trim();
    _docSettings.companyDealsIn = _companyDealsInController.text.trim();
    _docSettings.companyState = _companyStateController.text.trim();
    _docSettings.headerImageData = _headerImageData ?? '';
    _docSettings.footerImageData = _footerImageData ?? '';
    _docSettings.letterheadHeaderMode = _letterheadHeaderMode;
    _docSettings.letterheadFooterMode = _letterheadFooterMode;
    _docSettings.letterheadStyle = _letterheadStyle;
    _docSettings.headerFontFamily = _headerFontFamily;
    _docSettings.headerFontSize = _headerFontSize;
    _docSettings.logoSize = _logoSize;
    _docSettings.footerFontFamily = _footerFontFamily;
    _docSettings.footerFontSize = _footerFontSize;
    _docSettings.letterheadColor = _letterheadColor;
    _docSettings.headerTitleColor = _headerTitleColor;
    _docSettings.headerSubtitleColor = _headerSubtitleColor;
    _docSettings.footerLineColor = _footerLineColor;
    _docSettings.footerTextColor = _footerTextColor;

    _docSettings.showLogo = _showLogo;
    _docSettings.showHeaderGstin = _showHeaderGstin;
    _docSettings.showHeaderPan = _showHeaderPan;
    _docSettings.showHeaderDealsIn = _showHeaderDealsIn;
    _docSettings.showFooterAddress = _showFooterAddress;
    _docSettings.showFooterPhone = _showFooterPhone;
    _docSettings.showFooterEmail = _showFooterEmail;
    _docSettings.showFooterWebsite = _showFooterWebsite;

    _docSettings.bankHolderName = _bankHolderNameController.text.trim();
    _docSettings.bankName = _bankNameController.text.trim();
    _docSettings.bankAccountNo = _bankAccountNoController.text.trim();
    _docSettings.bankBranch = _bankBranchController.text.trim();
    _docSettings.bankIfsc = _bankIfscController.text.trim();
    _docSettings.bankAccountType = _bankAccountTypeController.text.trim();

    _docSettings.signatoryName = _signatoryNameController.text.trim();
    _docSettings.signatoryTitle = _signatoryTitleController.text.trim();
    _docSettings.rawMaterialSignatoryName = _rawMaterialSignatoryController.text.trim();
    _docSettings.toolKitSignatoryName = _toolKitSignatoryController.text.trim();
    _docSettings.useDocSettingsForRmApprover = _useDocSettingsForRmApprover;
    _docSettings.useDocSettingsForToolApprover = _useDocSettingsForToolApprover;
    _docSettings.signatureData = _signatureData ?? '';

    _docSettings.termsAndConditions = _termsController.text.trim();
    _docSettings.quotationTerms = _termsController.text.trim();

    _docSettings.invoicePrefix = _cleanPrefixDisplay(_invoicePrefixController.text.trim(), fallback: 'TH/${_getCurrentFy()}/');
    _docSettings.invoiceNextNumber = int.tryParse(_invoiceNextNumberController.text.trim()) ?? 1;

    _docSettings.proformaPrefix = _cleanPrefixDisplay(_proformaPrefixController.text.trim(), fallback: 'PI-${DateTime.now().year}-');
    _docSettings.proformaNextNumber = int.tryParse(_proformaNextNumberController.text.trim()) ?? 1;

    _docSettings.quotationPrefix = _cleanPrefixDisplay(_quotationPrefixController.text.trim(), fallback: 'TH/Q/${_getCurrentFy()}/');
    _docSettings.quotationNextNumber = int.tryParse(_quotationNextNumberController.text.trim()) ?? 1;

    _docSettings.challanPrefix = _cleanPrefixDisplay(_challanPrefixController.text.trim(), fallback: 'TH/DC/${_getCurrentFy()}/');
    _docSettings.challanNextNumber = int.tryParse(_challanNextNumberController.text.trim()) ?? 1;

    _docSettings.dispatchPrefix = _cleanPrefixDisplay(_dispatchPrefixController.text.trim(), fallback: 'DISP/');
    _docSettings.dispatchNextNumber = int.tryParse(_dispatchNextNumberController.text.trim()) ?? 1;

    _docSettings.purchaseInvoicePrefix = _cleanPrefixDisplay(_purchaseInvoicePrefixController.text.trim(), fallback: 'PINV-${DateTime.now().year}-');
    _docSettings.purchaseInvoiceNextNumber = int.tryParse(_purchaseInvoiceNextNumberController.text.trim()) ?? 1;

    _docSettings.creditNotePrefix = _cleanPrefixDisplay(_creditNotePrefixController.text.trim(), fallback: 'CN-');
    _docSettings.creditNoteNextNumber = int.tryParse(_creditNoteNextNumberController.text.trim()) ?? 1;

    _docSettings.debitNotePrefix = _cleanPrefixDisplay(_debitNotePrefixController.text.trim(), fallback: 'DN-');
    _docSettings.debitNoteNextNumber = int.tryParse(_debitNoteNextNumberController.text.trim()) ?? 1;

    try {
      await DocumentSettingsService.saveSettings();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(
              text: 'Document & Billing Settings saved successfully!',
              fontsize: bodySmall,
              fontWeight: semiBold,
              color: Colors.white,
            ),
            backgroundColor: success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextWidget(text: 'Failed to save settings: $e', fontsize: bodySmall, color: Colors.white),
            backgroundColor: accentRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingDocSettings = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is int && args >= 0 && args <= 2) {
      _activeTab = args;
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is int && args >= 0 && args <= 2 && _activeTab != args) {
      _activeTab = args;
    }

    String pageTitle = 'Profile Settings';
    if (_activeTab == 1) {
      pageTitle = 'Change Password';
    } else if (_activeTab == 2) {
      pageTitle = 'Document & Billing Settings';
    }

    return AppShell(
      pageTitle: pageTitle,
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 9,
      hideBackButton: true,
      child: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_activeTab == 0) _buildProfileTab(),
                if (_activeTab == 1) _buildPasswordTab(),
                if (_activeTab == 2) _buildDocumentAndBillingTab(),
              ],
            ),
          ),
          if (_savingDocSettings || _savingProfile || _updatingPassword)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.45),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 48,
                          height: 48,
                          child: CircularProgressIndicator(
                            strokeWidth: 3.5,
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0F9D58)),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          _savingDocSettings ? 'Saving Settings...' : 'Updating...',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF111827),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _savingDocSettings
                              ? 'Please wait while your document & billing preferences are saved'
                              : 'Please wait...',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6B7280),
                          ),
                          textAlign: TextAlign.center,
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

  Widget _buildProfileTab() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
        border: Border.all(color: borderColor),
      ),
      child: Form(
        key: _profileFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextWidget(text: 'Profile Information', fontsize: titleMedium, fontWeight: bold, color: priText),
            const SizedBox(height: 6),
            TextWidget(text: 'Update your personnel profile information below.', fontsize: bodySmall, color: secText),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Full Name', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _nameController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'Enter Full Name',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Email Address', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _emailController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. user@technohand.com',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Phone Number', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _phoneController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: '+91 XXXXX XXXXX',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Role / Designation'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _roleController,
                        enabled: false,
                        isValidatorEnable: false,
                        hintText: 'Administrator',
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),

            SizedBox(
              width: 160,
              height: 44,
              child: ElevatedButton(
                onPressed: _savingProfile ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: pri,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: _savingProfile
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : TextWidget(text: 'Save Changes', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPasswordTab() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
        border: Border.all(color: borderColor),
      ),
      child: Form(
        key: _passwordFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextWidget(text: 'Change Password', fontsize: titleMedium, fontWeight: bold, color: priText),
            const SizedBox(height: 6),
            TextWidget(text: 'Ensure your account stays secure with a strong password.', fontsize: bodySmall, color: secText),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),

            Headingtextwidget(text1: 'Current Password', text3: '*'),
            const SizedBox(height: 8),
            InputTextField(
              controller: _currentPasswordController,
              enabled: true,
              isValidatorEnable: true,
              obscureText: _obscureCurrentPassword,
              hintText: 'Enter current password',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureCurrentPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 20,
                  color: secText,
                ),
                onPressed: () {
                  setState(() => _obscureCurrentPassword = !_obscureCurrentPassword);
                },
              ),
              validator: (v) => v == null || v.isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'New Password', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _newPasswordController,
                        enabled: true,
                        isValidatorEnable: true,
                        obscureText: _obscureNewPassword,
                        hintText: 'At least 8 characters',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureNewPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 20,
                            color: secText,
                          ),
                          onPressed: () {
                            setState(() => _obscureNewPassword = !_obscureNewPassword);
                          },
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Required';
                          if (v.length < 6) return 'Minimum 6 characters';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Confirm New Password', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _confirmPasswordController,
                        enabled: true,
                        isValidatorEnable: true,
                        obscureText: _obscureConfirmPassword,
                        hintText: 'Re-enter new password',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 20,
                            color: secText,
                          ),
                          onPressed: () {
                            setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                          },
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Required';
                          if (v != _newPasswordController.text) return 'Passwords do not match';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),

            SizedBox(
              width: 170,
              height: 44,
              child: ElevatedButton(
                onPressed: _updatingPassword ? null : _updatePassword,
                style: ElevatedButton.styleFrom(
                  backgroundColor: pri,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: _updatingPassword
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : TextWidget(text: 'Update Password', fontsize: bodyMedium, fontWeight: bold, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── UNIFIED: Document & Billing Settings Tab ──────────────────────────────
  Widget _buildDocumentAndBillingTab() {
    if (_isLoadingSettings) {
      return Container(
        height: 400,
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            TextWidget(text: 'Loading Document Settings...', fontsize: 14, color: hintColor),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 10)],
        border: Border.all(color: borderColor),
      ),
      child: Form(
        key: _docBillingFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(text: 'Document & Billing Settings', fontsize: titleMedium, fontWeight: bold, color: priText),
                    const SizedBox(height: 4),
                    TextWidget(text: 'Configure company information, GST, bank accounts, signatory, unified terms & conditions, and all document prefixes.', fontsize: bodySmall, color: secText),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 20),

            // ══════════════════════════════════════════════════════════════════
            // ROW 1: COMPANY & TAX DETAILS (COMMON)
            // ══════════════════════════════════════════════════════════════════
            Row(
              children: [
                Icon(Icons.business_rounded, color: pri, size: 18),
                const SizedBox(width: 8),
                TextWidget(text: '1. Company & Tax Details', fontsize: bodyMedium, fontWeight: bold, color: pri),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Company Name', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _companyNameController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. Techno Hands',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Company Logo Photo'),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _buildLogoDisplay(
                                  _companyLogoData,
                                  defaultInitial: _companyNameController.text.isNotEmpty ? _companyNameController.text[0].toUpperCase() : 'T',
                                  size: 40,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          ElevatedButton.icon(
                                            onPressed: _pickCompanyLogoImage,
                                            icon: const Icon(Icons.add_photo_alternate_outlined, size: 14, color: Colors.white),
                                            label: Text(
                                              _companyLogoData != null && _companyLogoData!.isNotEmpty ? 'Change' : 'Upload',
                                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: pri,
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                              minimumSize: const Size(0, 30),
                                            ),
                                          ),
                                          if (_companyLogoData != null && _companyLogoData!.isNotEmpty) ...[
                                            const SizedBox(width: 6),
                                            IconButton(
                                              onPressed: () => setState(() => _companyLogoData = ''),
                                              icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                                              tooltip: 'Remove Photo',
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      TextWidget(
                                        text: 'PNG, JPG or WEBP',
                                        fontsize: 9.5,
                                        color: hintColor,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                TextWidget(text: 'Logo Size / Height:', fontsize: 10, fontWeight: bold, color: priText),
                                TextWidget(text: '${_logoSize.toInt()} px', fontsize: 10, fontWeight: bold, color: pri),
                              ],
                            ),
                            Slider(
                              value: _logoSize,
                              min: 40.0,
                              max: 180.0,
                              divisions: 28,
                              activeColor: pri,
                              inactiveColor: borderColor,
                              onChanged: (val) => setState(() => _logoSize = val),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Headingtextwidget(text1: 'Company Address', text3: '*'),
            const SizedBox(height: 8),
            InputTextField(
              controller: _companyAddressController,
              enabled: true,
              isValidatorEnable: true,
              hintText: 'Enter full company address',
              validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Email Address', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _companyEmailController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'info@company.com',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Phone / Contact Numbers', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _companyPhoneController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. +91 99000 00000',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Website', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _companyWebsiteController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'www.company.com',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'GSTIN Number', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _companyGstinController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'Enter GSTIN',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'State & State Code', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _companyStateController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. Madhya Pradesh Code : 23',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // ══════════════════════════════════════════════════════════════════
            // ROW 2: LETTERHEAD HEADER & FOOTER CONFIGURATION
            // ══════════════════════════════════════════════════════════════════
            Row(
              children: [
                Icon(Icons.view_headline_rounded, color: pri, size: 18),
                const SizedBox(width: 8),
                TextWidget(text: '2. Letterhead Header & Footer Configuration (Applied to all Documents & Prints)', fontsize: bodyMedium, fontWeight: bold, color: pri),
              ],
            ),
            const SizedBox(height: 6),
            TextWidget(
              text: 'Configure your company letterhead header details (PAN & Deals in Tagline) and footer details below. Changes are reflected live in all document views and printouts.',
              fontsize: bodySmall,
              color: secText,
            ),
            const SizedBox(height: 16),
            // PAN Number and Deals in Row
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Company PAN Number', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _companyPanController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. ABCDE1234F',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Business Deals In / Tagline (Header Subtitle)', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _companyDealsInController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. Part Development & Job Work on CNC Turning Centre & Vertical Machining Centre',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ══════════════════════════════════════════════════════════════════
            // SEPARATE ROW A: HEADER CONFIGURATION
            // ══════════════════════════════════════════════════════════════════
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: lightBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.vertical_align_top_rounded, color: pri, size: 18),
                      const SizedBox(width: 8),
                      TextWidget(text: 'Header Configuration (Layout Style, Details Visibility & Colors)', fontsize: bodySmall, fontWeight: bold, color: pri),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 1. Header Layout Style
                  TextWidget(text: 'Header Layout Style', fontsize: 11, fontWeight: bold, color: priText),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(
                          'Classic Banner',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _letterheadStyle == 'classic' ? pri : priText,
                          ),
                        ),
                        selected: _letterheadStyle == 'classic',
                        onSelected: (_) => setState(() => _letterheadStyle = 'classic'),
                        selectedColor: pri.withOpacity(0.12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: _letterheadStyle == 'classic' ? pri : borderColor),
                        ),
                      ),
                      ChoiceChip(
                        label: Text(
                          'Centered Modern',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _letterheadStyle == 'modern_center' ? pri : priText,
                          ),
                        ),
                        selected: _letterheadStyle == 'modern_center',
                        onSelected: (_) => setState(() => _letterheadStyle = 'modern_center'),
                        selectedColor: pri.withOpacity(0.12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: _letterheadStyle == 'modern_center' ? pri : borderColor),
                        ),
                      ),
                      ChoiceChip(
                        label: Text(
                          'Corporate Minimal',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _letterheadStyle == 'minimal_split' ? pri : priText,
                          ),
                        ),
                        selected: _letterheadStyle == 'minimal_split',
                        onSelected: (_) => setState(() => _letterheadStyle = 'minimal_split'),
                        selectedColor: pri.withOpacity(0.12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: _letterheadStyle == 'minimal_split' ? pri : borderColor),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),

                  // 2. Header Content Visibility
                  TextWidget(text: 'Header Details Visibility (Kon-Kon si Header Details Show Karni Hai)', fontsize: 11, fontWeight: bold, color: priText),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildToggleChip('Header Logo', _showLogo, (v) => _showLogo = v, Icons.image_outlined),
                      _buildToggleChip('Header GSTIN', _showHeaderGstin, (v) => _showHeaderGstin = v, Icons.receipt_long_outlined),
                      _buildToggleChip('Header PAN', _showHeaderPan, (v) => _showHeaderPan = v, Icons.badge_outlined),
                      _buildToggleChip('Header Tagline (Deals in)', _showHeaderDealsIn, (v) => _showHeaderDealsIn = v, Icons.text_snippet_outlined),
                    ],
                  ),
                  const Divider(height: 20),

                  // Header Font Style
                  TextWidget(text: 'Header Font Style', fontsize: 11, fontWeight: bold, color: priText),
                  const SizedBox(height: 8),
                  Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: borderColor),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _headerFontFamily,
                        isExpanded: true,
                        icon: Icon(Icons.arrow_drop_down, color: priText),
                        items: ['serif', 'sans-serif', 'monospace', 'cursive', 'fantasy', 'Roboto', 'Open Sans', 'Lato', 'Poppins', 'Inter', 'Montserrat', 'Oswald', 'Stencil', 'Stencil Bold']
                            .map((f) => DropdownMenuItem(value: f, child: Text(f, style: TextStyle(fontFamily: f, fontSize: 13, color: priText, fontWeight: f.contains('Bold') ? FontWeight.bold : FontWeight.normal))))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _headerFontFamily = val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header Font Size & Logo Size Sliders
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(text: 'Header Title Font Size: ${_headerFontSize.toInt()}', fontsize: 11, fontWeight: bold, color: priText),
                            Slider(
                              value: _headerFontSize,
                              min: 14.0,
                              max: 48.0,
                              divisions: 34,
                              activeColor: pri,
                              inactiveColor: borderColor,
                              onChanged: (val) => setState(() => _headerFontSize = val),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextWidget(text: 'Company Logo Size: ${_logoSize.toInt()} px', fontsize: 11, fontWeight: bold, color: priText),
                            Slider(
                              value: _logoSize,
                              min: 40.0,
                              max: 180.0,
                              divisions: 28,
                              activeColor: pri,
                              inactiveColor: borderColor,
                              onChanged: (val) => setState(() => _logoSize = val),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),

                  // 3. Header Colors (Simple Text Fields)
                  TextWidget(text: 'Header Text & Brand Colors (Type e.g. forestgreen, blue, maroon, #135D38)', fontsize: 11, fontWeight: bold, color: priText),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSimpleColorInputField(
                          label: 'Header Title & Brand Color',
                          controller: _headerTitleColorController,
                          currentColor: _headerTitleColor,
                          hint: 'e.g. forestgreen, blue, #135D38',
                          onChanged: (val) {
                            _headerTitleColor = val;
                            _letterheadColor = val;
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildSimpleColorInputField(
                          label: 'Header Subtitles / Info Color (GSTIN, PAN, Tagline)',
                          controller: _headerSubtitleColorController,
                          currentColor: _headerSubtitleColor,
                          hint: 'e.g. maroon, navy, #7C2D12',
                          onChanged: (val) => _headerSubtitleColor = val,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ══════════════════════════════════════════════════════════════════
            // SEPARATE ROW B: FOOTER CONFIGURATION
            // ══════════════════════════════════════════════════════════════════
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: lightBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.vertical_align_bottom_rounded, color: pri, size: 18),
                      const SizedBox(width: 8),
                      TextWidget(text: 'Footer Configuration (Details Visibility & Colors)', fontsize: bodySmall, fontWeight: bold, color: pri),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 1. Footer Content Visibility
                  TextWidget(text: 'Footer Details Visibility (Kon-Kon si Footer Details Show Karni Hai)', fontsize: 11, fontWeight: bold, color: priText),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildToggleChip('Footer Address', _showFooterAddress, (v) => _showFooterAddress = v, Icons.location_on_outlined),
                      _buildToggleChip('Footer Phone / Mobile', _showFooterPhone, (v) => _showFooterPhone = v, Icons.phone_outlined),
                      _buildToggleChip('Footer Email', _showFooterEmail, (v) => _showFooterEmail = v, Icons.email_outlined),
                      _buildToggleChip('Footer Website', _showFooterWebsite, (v) => _showFooterWebsite = v, Icons.language_outlined),
                    ],
                  ),
                  const Divider(height: 20),

                  // Footer Font Style
                  TextWidget(text: 'Footer Font Style', fontsize: 11, fontWeight: bold, color: priText),
                  const SizedBox(height: 8),
                  Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: borderColor),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _footerFontFamily,
                        isExpanded: true,
                        icon: Icon(Icons.arrow_drop_down, color: priText),
                        items: ['serif', 'sans-serif', 'monospace', 'cursive', 'fantasy', 'Roboto', 'Open Sans', 'Lato', 'Poppins', 'Inter', 'Montserrat', 'Oswald', 'Stencil', 'Stencil Bold']
                            .map((f) => DropdownMenuItem(value: f, child: Text(f, style: TextStyle(fontFamily: f, fontSize: 13, color: priText, fontWeight: f.contains('Bold') ? FontWeight.bold : FontWeight.normal))))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _footerFontFamily = val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Footer Font Size Slider
                  TextWidget(text: 'Footer Text Font Size: ${_footerFontSize.toInt()}', fontsize: 11, fontWeight: bold, color: priText),
                  Slider(
                    value: _footerFontSize,
                    min: 8.0,
                    max: 24.0,
                    divisions: 16,
                    activeColor: pri,
                    inactiveColor: borderColor,
                    onChanged: (val) => setState(() => _footerFontSize = val),
                  ),
                  const Divider(height: 20),

                  // 2. Footer Colors (Simple Text Fields)
                  TextWidget(text: 'Footer Text & Divider Colors (Type e.g. forestgreen, maroon, slate, #135D38)', fontsize: 11, fontWeight: bold, color: priText),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSimpleColorInputField(
                          label: 'Footer Divider Line Color',
                          controller: _footerLineColorController,
                          currentColor: _footerLineColor,
                          hint: 'e.g. forestgreen, blue, #135D38',
                          onChanged: (val) => _footerLineColor = val,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildSimpleColorInputField(
                          label: 'Footer Text Color (Address, Phone, Email, Website)',
                          controller: _footerTextColorController,
                          currentColor: _footerTextColor,
                          hint: 'e.g. maroon, slate, black, #7C2D12',
                          onChanged: (val) => _footerTextColor = val,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Live Letterhead Visual Preview Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: pri.withOpacity(0.4), width: 1.5),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.remove_red_eye_rounded, size: 16, color: pri),
                          const SizedBox(width: 6),
                          TextWidget(text: 'LIVE LETTERHEAD PREVIEW', fontsize: 11, fontWeight: bold, color: pri),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: pri.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Style: ${_letterheadStyle.toUpperCase().replaceAll('_', ' ')}  •  Applied across all Quotes, Invoices, Challans & Prints',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: pri),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Header Component Preview
                  DocumentHeaderWidget(
                    docSettings: DocumentSettingsService()
                      ..companyName = _companyNameController.text.trim()
                      ..companyGstin = _companyGstinController.text.trim()
                      ..companyPan = _companyPanController.text.trim()
                      ..companyDealsIn = _companyDealsInController.text.trim()
                      ..logoData = _companyLogoData ?? ''
                      ..logoSize = _logoSize
                      ..letterheadStyle = _letterheadStyle
                      ..letterheadColor = _letterheadColor
                      ..headerTitleColor = _headerTitleColor
                      ..headerSubtitleColor = _headerSubtitleColor
                      ..showLogo = _showLogo
                      ..showHeaderGstin = _showHeaderGstin
                      ..showHeaderPan = _showHeaderPan
                      ..showHeaderDealsIn = _showHeaderDealsIn
                      ..headerFontFamily = _headerFontFamily
                      ..headerFontSize = _headerFontSize,
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: lightBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: borderColor.withOpacity(0.5)),
                    ),
                    child: TextWidget(text: '[ Document Content Body: Items Table, Billing Details & Amounts ]', fontsize: 11, color: hintColor),
                  ),
                  // Footer Component Preview
                  DocumentFooterWidget(
                    docSettings: DocumentSettingsService()
                      ..companyAddress = _companyAddressController.text.trim()
                      ..companyPhone = _companyPhoneController.text.trim()
                      ..companyEmail = _companyEmailController.text.trim()
                      ..companyWebsite = _companyWebsiteController.text.trim()
                      ..letterheadStyle = _letterheadStyle
                      ..letterheadColor = _letterheadColor
                      ..footerLineColor = _footerLineColor
                      ..footerTextColor = _footerTextColor
                      ..showFooterAddress = _showFooterAddress
                      ..showFooterPhone = _showFooterPhone
                      ..showFooterEmail = _showFooterEmail
                      ..showFooterWebsite = _showFooterWebsite
                      ..footerFontFamily = _footerFontFamily
                      ..footerFontSize = _footerFontSize,
                  ),
                  const SizedBox(height: 16),
                  // Quick Save Settings Button
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      onPressed: _savingDocSettings ? null : _saveAllDocumentSettings,
                      icon: _savingDocSettings
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save_rounded, size: 16, color: Colors.white),
                      label: Text(
                        _savingDocSettings ? 'Saving Settings...' : 'Save Document & Letterhead Settings',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pri,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // ══════════════════════════════════════════════════════════════════
            // ROW 3: BANK DETAILS
            // ══════════════════════════════════════════════════════════════════
            Row(
              children: [
                Icon(Icons.account_balance_rounded, color: pri, size: 18),
                const SizedBox(width: 8),
                TextWidget(text: '3. Bank Details', fontsize: bodyMedium, fontWeight: bold, color: pri),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: "Account Holder's Name", text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _bankHolderNameController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. Techno Hands',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Bank Name', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _bankNameController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. Bank of Baroda',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Account Type', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _bankAccountTypeController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'Current Account',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Account Number', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _bankAccountNoController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. 24820200004561',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'IFSC Code', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _bankIfscController,
                        enabled: true,
                        isValidatorEnable: true,
                        hintText: 'e.g. BARB0SATNAX',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Branch Name', text3: ''),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _bankBranchController,
                        enabled: true,
                        isValidatorEnable: false,
                        hintText: 'e.g. SATNA BRANCH',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // ══════════════════════════════════════════════════════════════════
            // ROW 4: AUTHORIZED SIGNATORY & SIGNATURE
            // ══════════════════════════════════════════════════════════════════
            Row(
              children: [
                Icon(Icons.draw_rounded, color: pri, size: 18),
                const SizedBox(width: 8),
                TextWidget(text: '4. Authorized Signatory & Signature', fontsize: bodyMedium, fontWeight: bold, color: pri),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Headingtextwidget(text1: 'Signatory Name', text3: '*'),
                                const SizedBox(height: 8),
                                InputTextField(
                                  controller: _signatoryNameController,
                                  enabled: true,
                                  isValidatorEnable: true,
                                  hintText: 'e.g. Authorized Person',
                                  validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Headingtextwidget(text1: 'Designation / Title', text3: '*'),
                                const SizedBox(height: 8),
                                InputTextField(
                                  controller: _signatoryTitleController,
                                  enabled: true,
                                  isValidatorEnable: true,
                                  hintText: 'e.g. Authorized Signatory',
                                  validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: _pickSignatureImage,
                            icon: const Icon(Icons.cloud_upload_outlined, size: 16, color: Colors.white),
                            label: const Text('Upload Signature Photo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: pri,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          if (_signatureData != null && _signatureData!.isNotEmpty) ...[
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: () => setState(() => _signatureData = ''),
                              icon: Icon(Icons.delete_outline_rounded, size: 16, color: error),
                              label: Text('Remove Signature', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: error)),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: error.withOpacity(0.5)),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextWidget(
                        text: 'PNG, JPG, or WEBP (Transparent PNG recommended for documents)',
                        fontsize: 10,
                        color: hintColor,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: lightBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextWidget(text: 'Signature Preview', fontsize: 11, fontWeight: bold, color: secText),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          height: 70,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor.withOpacity(0.5)),
                          ),
                          alignment: Alignment.center,
                          child: _buildSignatureDisplay(_signatureData),
                        ),
                        const SizedBox(height: 6),
                        TextWidget(
                          text: _signatoryNameController.text.isNotEmpty
                              ? '${_signatoryNameController.text} (${_signatoryTitleController.text})'
                              : 'Authorized Signatory',
                          fontsize: 10.5,
                          fontWeight: semiBold,
                          color: priText,
                          oflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // ══════════════════════════════════════════════════════════════════
            // ROW 5: PRODUCTION SLIP APPROVERS (RAW MATERIAL & TOOL KIT)
            // ══════════════════════════════════════════════════════════════════
            Row(
              children: [
                Icon(Icons.assignment_turned_in_rounded, color: pri, size: 18),
                const SizedBox(width: 8),
                TextWidget(text: '5. Production Slip Approvers (Raw Material & Tool Kit)', fontsize: bodyMedium, fontWeight: bold, color: pri),
              ],
            ),
            const SizedBox(height: 6),
            TextWidget(
              text: 'Configure how the "Approved By" signatory signature is determined when generating Production Issue Slips and Tool Kit Slips.',
              fontsize: bodySmall,
              color: secText,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildSlipApproverCard(
                    title: 'Raw Material Issue Slip',
                    subtitle: 'Material requisition & inventory deduction slip',
                    icon: Icons.inventory_2_outlined,
                    isFixedMode: _useDocSettingsForRmApprover,
                    onModeChanged: (val) => setState(() => _useDocSettingsForRmApprover = val),
                    controller: _rawMaterialSignatoryController,
                    hintText: 'e.g. Store Manager (Default: Signatory Name)',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildSlipApproverCard(
                    title: 'Tool Kit Issue Slip',
                    subtitle: 'Tool crib allocation & specification slip',
                    icon: Icons.build_circle_outlined,
                    isFixedMode: _useDocSettingsForToolApprover,
                    onModeChanged: (val) => setState(() => _useDocSettingsForToolApprover = val),
                    controller: _toolKitSignatoryController,
                    hintText: 'e.g. Tool Room Incharge (Default: Signatory Name)',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // ══════════════════════════════════════════════════════════════════
            // ROW 6: DOCUMENT PREFIXES & AUTO-NUMBERING
            // ══════════════════════════════════════════════════════════════════
            Row(
              children: [
                Icon(Icons.numbers_rounded, color: pri, size: 18),
                const SizedBox(width: 8),
                TextWidget(text: '6. Document Prefixes & Sequential Auto-Numbering', fontsize: bodyMedium, fontWeight: bold, color: pri),
              ],
            ),
            const SizedBox(height: 6),
            TextWidget(
              text: 'Configure the prefix code and starting / next sequential number for each document. The live sample preview shows the exact generated number.',
              fontsize: 11.5,
              color: secText,
            ),
            const SizedBox(height: 14),

            // Full-Width Responsive Table Layout
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final tableWidth = constraints.maxWidth < 780 ? 780.0 : constraints.maxWidth;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: tableWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Table Header
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                border: Border(bottom: BorderSide(color: borderColor, width: 1.2)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 7,
                                    child: Row(
                                      children: [
                                        Icon(Icons.description_outlined, size: 14, color: secText),
                                        const SizedBox(width: 6),
                                        TextWidget(text: 'DOCUMENT TYPE & USAGE', fontsize: 10.5, fontWeight: bold, color: secText),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 6,
                                    child: Row(
                                      children: [
                                        Icon(Icons.tag_rounded, size: 14, color: secText),
                                        const SizedBox(width: 6),
                                        TextWidget(text: 'PREFIX CODE FORMAT', fontsize: 10.5, fontWeight: bold, color: secText),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 3,
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.format_list_numbered_rounded, size: 14, color: secText),
                                          const SizedBox(width: 6),
                                          TextWidget(text: 'NEXT NUMBER', fontsize: 10.5, fontWeight: bold, color: secText),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 6,
                                    child: Row(
                                      children: [
                                        Icon(Icons.remove_red_eye_outlined, size: 14, color: secText),
                                        const SizedBox(width: 6),
                                        TextWidget(text: 'LIVE SAMPLE PREVIEW', fontsize: 10.5, fontWeight: bold, color: secText),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _buildDocPrefixRow(
                              icon: Icons.receipt_long_rounded,
                              title: 'Tax Invoice',
                              subtitle: 'Sales tax invoice (GST compliant)',
                              prefixCtrl: _invoicePrefixController,
                              numberCtrl: _invoiceNextNumberController,
                              padLength: 3,
                              isEven: true,
                            ),
                            _buildDocPrefixRow(
                              icon: Icons.local_shipping_rounded,
                              title: 'Delivery Challan',
                              subtitle: 'Goods consignment & outward delivery',
                              prefixCtrl: _challanPrefixController,
                              numberCtrl: _challanNextNumberController,
                              padLength: 3,
                              isEven: false,
                            ),
                            _buildDocPrefixRow(
                              icon: Icons.request_quote_rounded,
                              title: 'Quotation',
                              subtitle: 'Sales quotation & cost estimate for clients',
                              prefixCtrl: _quotationPrefixController,
                              numberCtrl: _quotationNextNumberController,
                              padLength: 3,
                              isEven: true,
                            ),
                            _buildDocPrefixRow(
                              icon: Icons.description_rounded,
                              title: 'Proforma Invoice',
                              subtitle: 'Advance billing / preliminary invoice',
                              prefixCtrl: _proformaPrefixController,
                              numberCtrl: _proformaNextNumberController,
                              padLength: 4,
                              isEven: false,
                            ),
                            _buildDocPrefixRow(
                              icon: Icons.inventory_2_rounded,
                              title: 'Operations Dispatch',
                              subtitle: 'Internal shop floor dispatch & packing slip',
                              prefixCtrl: _dispatchPrefixController,
                              numberCtrl: _dispatchNextNumberController,
                              padLength: 3,
                              isEven: true,
                            ),
                            _buildDocPrefixRow(
                              icon: Icons.shopping_bag_rounded,
                              title: 'Purchase Invoice',
                              subtitle: 'Supplier inward invoice & vendor billing',
                              prefixCtrl: _purchaseInvoicePrefixController,
                              numberCtrl: _purchaseInvoiceNextNumberController,
                              padLength: 4,
                              isEven: false,
                            ),
                            _buildDocPrefixRow(
                              icon: Icons.credit_card_rounded,
                              title: 'Credit Note',
                              subtitle: 'Sales return / customer credit adjustment',
                              prefixCtrl: _creditNotePrefixController,
                              numberCtrl: _creditNoteNextNumberController,
                              padLength: 4,
                              isEven: true,
                            ),
                            _buildDocPrefixRow(
                              icon: Icons.credit_card_off_rounded,
                              title: 'Debit Note',
                              subtitle: 'Purchase return / vendor debit adjustment',
                              prefixCtrl: _debitNotePrefixController,
                              numberCtrl: _debitNoteNextNumberController,
                              padLength: 4,
                              isEven: false,
                              isLast: true,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 28),

            // ══════════════════════════════════════════════════════════════════
            // ROW 7: COMPANY TERMS & CONDITIONS (UNIFIED FOR ALL DOCUMENTS)
            // ══════════════════════════════════════════════════════════════════
            Row(
              children: [
                Icon(Icons.gavel_rounded, color: pri, size: 18),
                const SizedBox(width: 8),
                TextWidget(text: '7. Company Terms & Conditions (Applies to all documents)', fontsize: bodyMedium, fontWeight: bold, color: pri),
              ],
            ),
            const SizedBox(height: 16),
            Headingtextwidget(text1: 'Standard Terms & Conditions Template', text3: '*'),
            const SizedBox(height: 8),
            InputTextField(
              controller: _termsController,
              enabled: true,
              isValidatorEnable: true,
              hintText: '1. Goods once sold will not be taken back.\n2. Interest @ 18% p.a. will be charged on overdue payments.\n3. All disputes are subject to local jurisdiction only.',
              maxLines: 5,
              validator: (v) => v == null || v.isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 32),

            // ══════════════════════════════════════════════════════════════════
            // UNIFIED SAVE BUTTON
            // ══════════════════════════════════════════════════════════════════
            SizedBox(
              width: 260,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: _savingDocSettings ? null : _saveAllDocumentSettings,
                icon: _savingDocSettings
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                label: TextWidget(
                  text: _savingDocSettings ? 'Saving Settings...' : 'Save All Document Settings',
                  fontsize: bodyMedium,
                  fontWeight: bold,
                  color: Colors.white,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: pri,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
