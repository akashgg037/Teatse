import 'package:techno_cart/services/api_service.dart';

class DocumentSettingsService {
  static final DocumentSettingsService _instance = DocumentSettingsService._internal();

  factory DocumentSettingsService() {
    return _instance;
  }

  DocumentSettingsService._internal();

  // Company Information
  String companyName = '';
  String companyAddress = '';
  String companyEmail = '';
  String companyWebsite = '';
  String companyPhone = '';

  // Logo Placeholder
  String logoText = '';
  String logoData = '';
  double logoSize = 95.0;

  // GST details
  String companyGstin = '';
  String companyPan = '';
  String companyDealsIn = 'Part Development & Job Work on CNC Turning Centre & Vertical Machining Centre';
  String companyState = '';

  // Letterhead Header & Footer
  String headerImageData = '';
  String footerImageData = '';
  String letterheadHeaderMode = 'template'; // 'template' or 'custom_image'
  String letterheadFooterMode = 'template'; // 'template' or 'custom_image'
  String letterheadColor = '#135D38'; // Brand Accent Color
  String letterheadStyle = 'classic'; // 'classic', 'modern_center', 'minimal_split'
  String headerFontFamily = 'Stencil Bold';
  double headerFontSize = 24.0;
  String footerFontFamily = 'serif';
  double footerFontSize = 11.0;
  String headerTitleColor = '#135D38';
  String headerSubtitleColor = '#7C2D12';
  String footerLineColor = '#135D38';
  String footerTextColor = '#7C2D12';

  // Visibility Toggles
  bool showLogo = true;
  bool showHeaderGstin = true;
  bool showHeaderPan = true;
  bool showHeaderDealsIn = true;
  bool showFooterAddress = true;
  bool showFooterPhone = true;
  bool showFooterEmail = true;
  bool showFooterWebsite = true;

  // Bank details
  String bankHolderName = '';
  String bankName = '';
  String bankAccountNo = '';
  String bankBranch = '';
  String bankIfsc = '';
  String bankAccountType = '';

  // Single Global Terms & Conditions
  String termsAndConditions = '';
  String quotationTerms = '';

  // Signatory & Signature
  String signatoryName = '';
  String signatoryTitle = '';
  String signatureData = '';
  String rawMaterialSignatoryName = '';
  String toolKitSignatoryName = '';
  bool useDocSettingsForRmApprover = false;
  bool useDocSettingsForToolApprover = false;

  String get effectiveSignatoryName {
    if (signatoryName.trim().isNotEmpty) {
      return signatoryName.trim();
    }
    if (ApiService.username != null && ApiService.username!.trim().isNotEmpty) {
      return ApiService.username!.trim();
    }
    return 'Authorized Signatory';
  }

  String get effectiveRawMaterialSignatoryName {
    if (!useDocSettingsForRmApprover && ApiService.username != null && ApiService.username!.trim().isNotEmpty) {
      return ApiService.username!.trim();
    }
    if (rawMaterialSignatoryName.trim().isNotEmpty) {
      return rawMaterialSignatoryName.trim();
    }
    return effectiveSignatoryName;
  }

  String get effectiveToolKitSignatoryName {
    if (!useDocSettingsForToolApprover && ApiService.username != null && ApiService.username!.trim().isNotEmpty) {
      return ApiService.username!.trim();
    }
    if (toolKitSignatoryName.trim().isNotEmpty) {
      return toolKitSignatoryName.trim();
    }
    return effectiveSignatoryName;
  }

  // Formats / Prefixes & Auto-Numbering
  String invoicePrefix = '';
  int invoiceNextNumber = 1;
  bool invoiceAutoNumbering = true;

  String proformaPrefix = 'PI-${DateTime.now().year}-';
  int proformaNextNumber = 1;

  String challanPrefix = '';
  int challanNextNumber = 1;
  bool challanAutoNumbering = true;

  String dispatchPrefix = 'DISP/';
  int dispatchNextNumber = 1;
  bool dispatchAutoNumbering = true;

  String quotationPrefix = '';
  int quotationNextNumber = 1;
  bool quotationAutoNumbering = true;

  String creditNotePrefix = 'CN-';
  int creditNoteNextNumber = 1;
  String debitNotePrefix = 'DN-';
  int debitNoteNextNumber = 1;
  String purchaseInvoicePrefix = 'PINV-${DateTime.now().year}-';
  int purchaseInvoiceNextNumber = 1;

  // API Methods
  static Future<void> fetchSettings() async {
    try {
      final response = await ApiService.get('/settings');
      if (response != null && response is Map<String, dynamic>) {
        final instance = DocumentSettingsService();
        instance.companyName = response['companyName'] ?? instance.companyName;
        instance.companyAddress = response['companyAddress'] ?? instance.companyAddress;
        instance.companyEmail = response['companyEmail'] ?? instance.companyEmail;
        instance.companyWebsite = response['companyWebsite'] ?? instance.companyWebsite;
        instance.companyPhone = response['companyPhone'] ?? instance.companyPhone;
        instance.logoText = response['logoText'] ?? instance.logoText;
        instance.logoData = response['logoData'] ?? instance.logoData;
        instance.logoSize = (response['logoSize'] != null) ? (response['logoSize'] as num).toDouble() : instance.logoSize;
        instance.companyGstin = response['companyGstin'] ?? instance.companyGstin;
        instance.companyPan = response['companyPan'] ?? instance.companyPan;
        instance.companyDealsIn = (response['companyDealsIn'] != null && response['companyDealsIn'].toString().isNotEmpty)
            ? response['companyDealsIn']
            : 'Part Development & Job Work on CNC Turning Centre & Vertical Machining Centre';
        instance.companyState = response['companyState'] ?? instance.companyState;
        instance.headerImageData = response['headerImageData'] ?? instance.headerImageData;
        instance.footerImageData = response['footerImageData'] ?? instance.footerImageData;
        instance.letterheadHeaderMode = response['letterheadHeaderMode'] ?? instance.letterheadHeaderMode;
        instance.letterheadFooterMode = response['letterheadFooterMode'] ?? instance.letterheadFooterMode;
        instance.letterheadColor = response['letterheadColor'] ?? instance.letterheadColor;
        instance.letterheadStyle = response['letterheadStyle'] ?? instance.letterheadStyle;
        instance.headerFontFamily = response['headerFontFamily'] ?? instance.headerFontFamily;
        instance.headerFontSize = (response['headerFontSize'] != null) ? (response['headerFontSize'] as num).toDouble() : instance.headerFontSize;
        instance.footerFontFamily = response['footerFontFamily'] ?? instance.footerFontFamily;
        instance.footerFontSize = (response['footerFontSize'] != null) ? (response['footerFontSize'] as num).toDouble() : instance.footerFontSize;
        instance.headerTitleColor = response['headerTitleColor'] ?? instance.headerTitleColor;
        instance.headerSubtitleColor = response['headerSubtitleColor'] ?? instance.headerSubtitleColor;
        instance.footerLineColor = response['footerLineColor'] ?? instance.footerLineColor;
        instance.footerTextColor = response['footerTextColor'] ?? instance.footerTextColor;

        instance.showLogo = response['showLogo'] != null ? (response['showLogo'] as bool) : instance.showLogo;
        instance.showHeaderGstin = response['showHeaderGstin'] != null ? (response['showHeaderGstin'] as bool) : instance.showHeaderGstin;
        instance.showHeaderPan = response['showHeaderPan'] != null ? (response['showHeaderPan'] as bool) : instance.showHeaderPan;
        instance.showHeaderDealsIn = response['showHeaderDealsIn'] != null ? (response['showHeaderDealsIn'] as bool) : instance.showHeaderDealsIn;
        instance.showFooterAddress = response['showFooterAddress'] != null ? (response['showFooterAddress'] as bool) : instance.showFooterAddress;
        instance.showFooterPhone = response['showFooterPhone'] != null ? (response['showFooterPhone'] as bool) : instance.showFooterPhone;
        instance.showFooterEmail = response['showFooterEmail'] != null ? (response['showFooterEmail'] as bool) : instance.showFooterEmail;
        instance.showFooterWebsite = response['showFooterWebsite'] != null ? (response['showFooterWebsite'] as bool) : instance.showFooterWebsite;

        instance.bankHolderName = response['bankHolderName'] ?? instance.bankHolderName;
        instance.bankName = response['bankName'] ?? instance.bankName;
        instance.bankAccountNo = response['bankAccountNo'] ?? instance.bankAccountNo;
        instance.bankBranch = response['bankBranch'] ?? instance.bankBranch;
        instance.bankIfsc = response['bankIfsc'] ?? instance.bankIfsc;
        instance.bankAccountType = response['bankAccountType'] ?? instance.bankAccountType;
        instance.termsAndConditions = response['termsAndConditions'] ?? instance.termsAndConditions;
        instance.quotationTerms = response['quotationTerms'] ?? response['termsAndConditions'] ?? instance.quotationTerms;
        instance.signatoryName = response['signatoryName'] ?? instance.signatoryName;
        instance.signatoryTitle = response['signatoryTitle'] ?? instance.signatoryTitle;
        instance.signatureData = response['signatureData'] ?? instance.signatureData;
        instance.rawMaterialSignatoryName = response['rawMaterialSignatoryName'] ?? instance.rawMaterialSignatoryName;
        instance.toolKitSignatoryName = response['toolKitSignatoryName'] ?? instance.toolKitSignatoryName;
        instance.useDocSettingsForRmApprover = response['useDocSettingsForRmApprover'] != null
            ? (response['useDocSettingsForRmApprover'] as bool)
            : instance.useDocSettingsForRmApprover;
        instance.useDocSettingsForToolApprover = response['useDocSettingsForToolApprover'] != null
            ? (response['useDocSettingsForToolApprover'] as bool)
            : instance.useDocSettingsForToolApprover;

        instance.invoicePrefix = response['invoicePrefix'] ?? instance.invoicePrefix;
        instance.invoiceNextNumber = response['invoiceNextNumber'] ?? instance.invoiceNextNumber;
        instance.invoiceAutoNumbering = response['invoiceAutoNumbering'] ?? instance.invoiceAutoNumbering;

        instance.proformaPrefix = (response['proformaPrefix'] != null && response['proformaPrefix'].toString().isNotEmpty)
            ? response['proformaPrefix']
            : 'PI-${DateTime.now().year}-';
        instance.proformaNextNumber = response['proformaNextNumber'] ?? instance.proformaNextNumber;

        instance.challanPrefix = response['challanPrefix'] ?? instance.challanPrefix;
        instance.challanNextNumber = response['challanNextNumber'] ?? instance.challanNextNumber;
        instance.challanAutoNumbering = response['challanAutoNumbering'] ?? instance.challanAutoNumbering;

        instance.dispatchPrefix = (response['dispatchPrefix'] != null && response['dispatchPrefix'].toString().isNotEmpty)
            ? response['dispatchPrefix']
            : 'DISP/';
        instance.dispatchNextNumber = response['dispatchNextNumber'] ?? instance.dispatchNextNumber;
        instance.dispatchAutoNumbering = response['dispatchAutoNumbering'] ?? instance.dispatchAutoNumbering;

        instance.quotationPrefix = response['quotationPrefix'] ?? instance.quotationPrefix;
        instance.quotationNextNumber = response['quotationNextNumber'] ?? instance.quotationNextNumber;
        instance.quotationAutoNumbering = response['quotationAutoNumbering'] ?? instance.quotationAutoNumbering;

        instance.creditNotePrefix = (response['creditNotePrefix'] != null && response['creditNotePrefix'].toString().isNotEmpty)
            ? response['creditNotePrefix']
            : 'CN-';
        instance.creditNoteNextNumber = response['creditNoteNextNumber'] ?? instance.creditNoteNextNumber;

        instance.debitNotePrefix = (response['debitNotePrefix'] != null && response['debitNotePrefix'].toString().isNotEmpty)
            ? response['debitNotePrefix']
            : 'DN-';
        instance.debitNoteNextNumber = response['debitNoteNextNumber'] ?? instance.debitNoteNextNumber;

        instance.purchaseInvoicePrefix = (response['purchaseInvoicePrefix'] != null && response['purchaseInvoicePrefix'].toString().isNotEmpty)
            ? response['purchaseInvoicePrefix']
            : 'PINV-${DateTime.now().year}-';
        instance.purchaseInvoiceNextNumber = response['purchaseInvoiceNextNumber'] ?? instance.purchaseInvoiceNextNumber;
      }
    } catch (e) {
      print('Failed to fetch document settings: $e');
    }
  }

  static Future<void> saveSettings() async {
    final instance = DocumentSettingsService();
    final data = {
      'companyName': instance.companyName,
      'companyAddress': instance.companyAddress,
      'companyEmail': instance.companyEmail,
      'companyWebsite': instance.companyWebsite,
      'companyPhone': instance.companyPhone,
      'logoText': instance.logoText,
      'logoData': instance.logoData,
      'logoSize': instance.logoSize,
      'companyGstin': instance.companyGstin,
      'companyPan': instance.companyPan,
      'companyDealsIn': instance.companyDealsIn,
      'companyState': instance.companyState,
      'headerImageData': instance.headerImageData,
      'footerImageData': instance.footerImageData,
      'letterheadHeaderMode': instance.letterheadHeaderMode,
      'letterheadFooterMode': instance.letterheadFooterMode,
      'letterheadColor': instance.letterheadColor,
      'letterheadStyle': instance.letterheadStyle,
      'headerFontFamily': instance.headerFontFamily,
      'headerFontSize': instance.headerFontSize,
      'footerFontFamily': instance.footerFontFamily,
      'footerFontSize': instance.footerFontSize,
      'headerTitleColor': instance.headerTitleColor,
      'headerSubtitleColor': instance.headerSubtitleColor,
      'footerLineColor': instance.footerLineColor,
      'footerTextColor': instance.footerTextColor,
      'showLogo': instance.showLogo,
      'showHeaderGstin': instance.showHeaderGstin,
      'showHeaderPan': instance.showHeaderPan,
      'showHeaderDealsIn': instance.showHeaderDealsIn,
      'showFooterAddress': instance.showFooterAddress,
      'showFooterPhone': instance.showFooterPhone,
      'showFooterEmail': instance.showFooterEmail,
      'showFooterWebsite': instance.showFooterWebsite,
      'bankHolderName': instance.bankHolderName,
      'bankName': instance.bankName,
      'bankAccountNo': instance.bankAccountNo,
      'bankBranch': instance.bankBranch,
      'bankIfsc': instance.bankIfsc,
      'bankAccountType': instance.bankAccountType,
      'termsAndConditions': instance.termsAndConditions,
      'quotationTerms': instance.termsAndConditions,
      'signatoryName': instance.signatoryName,
      'signatoryTitle': instance.signatoryTitle,
      'signatureData': instance.signatureData,
      'rawMaterialSignatoryName': instance.rawMaterialSignatoryName,
      'toolKitSignatoryName': instance.toolKitSignatoryName,
      'useDocSettingsForRmApprover': instance.useDocSettingsForRmApprover,
      'useDocSettingsForToolApprover': instance.useDocSettingsForToolApprover,
      'invoicePrefix': instance.invoicePrefix,
      'invoiceNextNumber': instance.invoiceNextNumber,
      'invoiceAutoNumbering': instance.invoiceAutoNumbering,
      'proformaPrefix': instance.proformaPrefix,
      'proformaNextNumber': instance.proformaNextNumber,
      'challanPrefix': instance.challanPrefix,
      'challanNextNumber': instance.challanNextNumber,
      'challanAutoNumbering': instance.challanAutoNumbering,
      'dispatchPrefix': instance.dispatchPrefix,
      'dispatchNextNumber': instance.dispatchNextNumber,
      'dispatchAutoNumbering': instance.dispatchAutoNumbering,
      'quotationPrefix': instance.quotationPrefix,
      'quotationNextNumber': instance.quotationNextNumber,
      'quotationAutoNumbering': instance.quotationAutoNumbering,
      'creditNotePrefix': instance.creditNotePrefix,
      'creditNoteNextNumber': instance.creditNoteNextNumber,
      'debitNotePrefix': instance.debitNotePrefix,
      'debitNoteNextNumber': instance.debitNoteNextNumber,
      'purchaseInvoicePrefix': instance.purchaseInvoicePrefix,
      'purchaseInvoiceNextNumber': instance.purchaseInvoiceNextNumber,
    };
    try {
      await ApiService.put('/settings', data);
    } catch (e) {
      print('Failed to save document settings: $e');
      rethrow;
    }
  }
}
