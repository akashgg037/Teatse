import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:techno_cart/services/document_settings_service.dart';

const Map<String, Color> _namedLetterheadColors = {
  'blue': Color(0xFF1E40AF),
  'royalblue': Color(0xFF2563EB),
  'navy': Color(0xFF0A2F59),
  'darkblue': Color(0xFF1E3A8A),
  'green': Color(0xFF15803D),
  'forestgreen': Color(0xFF135D38),
  'darkgreen': Color(0xFF14532D),
  'red': Color(0xFFDC2626),
  'darkred': Color(0xFF991B1B),
  'maroon': Color(0xFF7C2D12),
  'crimson': Color(0xFFB91C1C),
  'teal': Color(0xFF0F766E),
  'cyan': Color(0xFF0891B2),
  'indigo': Color(0xFF312E81),
  'purple': Color(0xFF7E22CE),
  'orange': Color(0xFFEA580C),
  'amber': Color(0xFFD97706),
  'yellow': Color(0xFFCA8A04),
  'brown': Color(0xFF78350F),
  'black': Color(0xFF000000),
  'slate': Color(0xFF1E293B),
  'grey': Color(0xFF4B5563),
  'gray': Color(0xFF4B5563),
  'darkgrey': Color(0xFF374151),
  'darkgray': Color(0xFF374151),
  'white': Color(0xFFFFFFFF),
};

Color parseLetterheadColor(String? input, {Color fallback = const Color(0xFF135D38)}) {
  if (input == null || input.trim().isEmpty) return fallback;
  final clean = input.trim().toLowerCase();
  if (_namedLetterheadColors.containsKey(clean)) {
    return _namedLetterheadColors[clean]!;
  }
  try {
    String hex = clean.replaceAll('#', '').trim();
    if (hex.length == 3) {
      hex = '${hex[0]}${hex[0]}${hex[1]}${hex[1]}${hex[2]}${hex[2]}';
    }
    if (hex.length == 6) hex = 'FF$hex';
    return Color(int.parse(hex, radix: 16));
  } catch (_) {
    return fallback;
  }
}

String colorNameToHex(String? val, {String fallback = '#135D38'}) {
  if (val == null || val.trim().isEmpty) return fallback;
  final clean = val.trim().toLowerCase();
  const nameToHex = {
    'blue': '#1E40AF',
    'navy': '#0A2F59',
    'royalblue': '#2563EB',
    'darkblue': '#1E3A8A',
    'green': '#15803D',
    'forestgreen': '#135D38',
    'darkgreen': '#14532D',
    'red': '#DC2626',
    'darkred': '#991B1B',
    'maroon': '#7C2D12',
    'crimson': '#B91C1C',
    'teal': '#0F766E',
    'cyan': '#0891B2',
    'indigo': '#312E81',
    'purple': '#7E22CE',
    'orange': '#EA580C',
    'amber': '#D97706',
    'yellow': '#CA8A04',
    'brown': '#78350F',
    'black': '#000000',
    'slate': '#1E293B',
    'grey': '#4B5563',
    'gray': '#4B5563',
    'darkgrey': '#374151',
    'darkgray': '#374151',
    'white': '#FFFFFF',
  };
  if (nameToHex.containsKey(clean)) return nameToHex[clean]!;
  if (clean.startsWith('#')) return clean;
  if (clean.length == 6 && RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(clean)) return '#$clean';
  return fallback;
}

/// Universal Letterhead Header & Footer Component matching Techno Hands standard
class DocumentHeaderWidget extends StatelessWidget {
  final DocumentSettingsService? docSettings;

  const DocumentHeaderWidget({Key? key, this.docSettings}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final s = docSettings ?? DocumentSettingsService();
    final companyName = s.companyName.isNotEmpty ? s.companyName : '';
    final gstin = s.companyGstin;
    final pan = s.companyPan;
    final dealsIn = s.companyDealsIn.isNotEmpty
        ? s.companyDealsIn
        : 'Part Development & Job Work on CNC Turning Centre & Vertical Machining Centre';
    final titleColor = parseLetterheadColor(s.headerTitleColor.isNotEmpty ? s.headerTitleColor : s.letterheadColor);
    final subtitleColor = parseLetterheadColor(s.headerSubtitleColor, fallback: const Color(0xFF7C2D12));
    final dividerColor = parseLetterheadColor(s.letterheadColor);
    final style = s.letterheadStyle;

    final showLogo = s.showLogo;
    final showGstin = s.showHeaderGstin;
    final showPan = s.showHeaderPan;
    final showDealsIn = s.showHeaderDealsIn;

    if (style == 'modern_center') {
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Column(
          children: [
            if (showLogo) ...[
              _buildLogoWidget(s, titleColor),
              const SizedBox(height: 8),
            ],
            Text(
              companyName.toUpperCase(),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: s.headerFontFamily.isNotEmpty ? s.headerFontFamily : 'serif',
                fontSize: s.headerFontSize > 0 ? s.headerFontSize : 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: titleColor,
                shadows: [
                  Shadow(offset: Offset(1.5, 1.5), blurRadius: 2.0, color: Colors.black.withOpacity(0.4)),
                ],
              ),
            ),
            if (showDealsIn) ...[
              const SizedBox(height: 3),
              Text(
                dealsIn,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: subtitleColor,
                ),
              ),
            ],
            if (showGstin || showPan) ...[
              const SizedBox(height: 6),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  if (showGstin)
                    Text('GSTIN: $gstin', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: subtitleColor)),
                  if (showGstin && showPan)
                    Text('●', style: TextStyle(fontSize: 7, color: titleColor)),
                  if (showPan)
                    Text('PAN: $pan', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: subtitleColor)),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Container(width: double.infinity, height: 2, color: dividerColor),
          ],
        ),
      );
    }

    if (style == 'minimal_split') {
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showLogo) ...[
                  _buildLogoWidget(s, titleColor),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        companyName.toUpperCase(),
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontFamily: s.headerFontFamily.isNotEmpty ? s.headerFontFamily : 'serif',
                          fontSize: s.headerFontSize > 0 ? s.headerFontSize : 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          color: titleColor,
                          shadows: [
                            Shadow(offset: Offset(1.5, 1.5), blurRadius: 2.0, color: Colors.black.withOpacity(0.4)),
                          ],
                        ),
                      ),
                      if (showDealsIn) ...[
                        const SizedBox(height: 2),
                        Text(
                          dealsIn,
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: subtitleColor),
                        ),
                      ],
                    ],
                  ),
                ),
                if (showGstin || showPan)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (showGstin)
                        Text('GSTIN: $gstin', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: subtitleColor)),
                      if (showPan) ...[
                        const SizedBox(height: 2),
                        Text('PAN: $pan', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: subtitleColor)),
                      ],
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(width: double.infinity, height: 2, color: dividerColor),
          ],
        ),
      );
    }

    // Default: Classic Stylized Letterhead (matching user's reference)
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Logo on Left
              if (showLogo) ...[
                _buildLogoWidget(s, titleColor),
                const SizedBox(width: 14),
              ],

              // 2. Middle & Right: GSTIN / PAN / Company Name / Deals in
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Row: GSTIN, PAN & Big Company Name
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        // GSTIN & PAN
                        if (showGstin || showPan)
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              if (showGstin)
                                Text(
                                  'GSTIN - $gstin',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: subtitleColor,
                                  ),
                                ),
                              if (showGstin && showPan)
                                Text('●', style: TextStyle(fontSize: 8, color: dividerColor)),
                              if (showPan)
                                Text(
                                  'PAN - $pan',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: subtitleColor,
                                  ),
                                ),
                            ],
                          )
                        else
                          const SizedBox(),

                        // Big Stylized Company Name
                        Text(
                          companyName.toUpperCase(),
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontFamily: s.headerFontFamily.isNotEmpty ? s.headerFontFamily : 'serif',
                            fontSize: s.headerFontSize > 0 ? s.headerFontSize : 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            color: titleColor,
                            shadows: [
                              Shadow(offset: Offset(1.5, 1.5), blurRadius: 2.0, color: Colors.black.withOpacity(0.4)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (showDealsIn) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Deals in - $dealsIn',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Theme Color Bottom Divider Line
          Container(
            width: double.infinity,
            height: 2,
            color: dividerColor,
          ),
        ],
      ),
    );
  }

  Widget _buildLogoWidget(DocumentSettingsService s, Color themeColor) {
    final double size = s.logoSize > 0 ? s.logoSize : 95.0;
    if (s.logoData.isNotEmpty) {
      return _buildImageFromBase64(s.logoData, width: size, height: size);
    }
    final initial = s.companyName.trim().isNotEmpty
        ? (s.companyName.trim().length > 1
            ? s.companyName.trim().substring(0, 2).toUpperCase()
            : s.companyName.trim().toUpperCase())
        : 'TH';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: themeColor.withOpacity(0.08),
        border: Border.all(color: themeColor, width: 2),
      ),
      alignment: Alignment.center,
      child: Text(
        s.logoText.isNotEmpty ? s.logoText : initial,
        style: TextStyle(
          fontSize: (size * 0.26).clamp(10, 48),
          fontWeight: FontWeight.w900,
          color: themeColor,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _buildImageFromBase64(String base64Str, {double? width, double? height}) {
    try {
      String clean = base64Str;
      if (base64Str.contains(',')) clean = base64Str.split(',').last;
      return Image.memory(
        base64Decode(clean),
        width: width,
        height: height,
        fit: BoxFit.contain,
      );
    } catch (_) {
      return const SizedBox();
    }
  }
}

/// Universal Letterhead Footer Component matching Techno Hands standard
class DocumentFooterWidget extends StatelessWidget {
  final DocumentSettingsService? docSettings;

  const DocumentFooterWidget({Key? key, this.docSettings}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final s = docSettings ?? DocumentSettingsService();
    final address = s.companyAddress;
    final phone = s.companyPhone;
    final email = s.companyEmail;
    final website = s.companyWebsite;
    final lineColor = parseLetterheadColor(s.footerLineColor.isNotEmpty ? s.footerLineColor : s.letterheadColor);
    final textColor = parseLetterheadColor(s.footerTextColor, fallback: const Color(0xFF7C2D12));

    final showAddress = s.showFooterAddress;
    final showPhone = s.showFooterPhone && phone.isNotEmpty;
    final showEmail = s.showFooterEmail && email.isNotEmpty;
    final showWebsite = s.showFooterWebsite && website.isNotEmpty;

    final contactItems = <String>[];
    if (showPhone) contactItems.add('Mob. : $phone');
    if (showEmail) contactItems.add('E-mail : $email');
    if (showWebsite) contactItems.add('Website: $website');

    // If all footer options are hidden, return empty
    if (!showAddress && contactItems.isEmpty) {
      return const SizedBox(height: 10);
    }

    return Container(
      margin: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          // Theme Top Divider Line
          Container(
            width: double.infinity,
            height: 1.8,
            color: lineColor,
          ),
          if (showAddress) ...[
            const SizedBox(height: 8),
            Text(
              address,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: s.footerFontFamily.isNotEmpty ? s.footerFontFamily : 'sans-serif',
                fontSize: s.footerFontSize > 0 ? s.footerFontSize : 11,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
          ],
          if (contactItems.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              contactItems.join(' ,  '),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: s.footerFontFamily.isNotEmpty ? s.footerFontFamily : 'sans-serif',
                fontSize: s.footerFontSize > 0 ? (s.footerFontSize - 1) : 10,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Generates Universal HTML Header for Print & PDF
String generateDocumentHeaderHtml(DocumentSettingsService s) {
  final companyName = s.companyName;
  final gstin = s.companyGstin;
  final pan = s.companyPan;
  final dealsIn = s.companyDealsIn.isNotEmpty
      ? s.companyDealsIn
      : 'Part Development & Job Work on CNC Turning Centre & Vertical Machining Centre';
  final titleHex = colorNameToHex(s.headerTitleColor.isNotEmpty ? s.headerTitleColor : (s.letterheadColor.isNotEmpty ? s.letterheadColor : '#135D38'), fallback: '#135D38');
  final subtitleHex = colorNameToHex(s.headerSubtitleColor, fallback: '#7C2D12');
  final dividerHex = colorNameToHex(s.letterheadColor, fallback: '#135D38');
  final style = s.letterheadStyle;

  final showLogo = s.showLogo;
  final showGstin = s.showHeaderGstin;
  final showPan = s.showHeaderPan;
  final showDealsIn = s.showHeaderDealsIn;

  final initial = companyName.trim().isNotEmpty
      ? (companyName.trim().length > 1
          ? companyName.trim().substring(0, 2).toUpperCase()
          : companyName.trim().toUpperCase())
      : 'TH';

  final logoHtml = showLogo
      ? (s.logoData.isNotEmpty
          ? "<img src='${s.logoData}' style='max-height: 65px; max-width: 65px; object-fit: contain;' />"
          : "<div style='width:56px;height:56px;border:2px solid $titleHex;border-radius:50%;background-color:rgba(19,93,56,0.08);display:flex;align-items:center;justify-content:center;font-weight:900;color:$titleHex;font-size:18px;'>$initial</div>")
      : "";

  final gstinPanParts = <String>[];
  if (showGstin) gstinPanParts.add("GSTIN - $gstin");
  if (showPan) gstinPanParts.add("PAN - $pan");
  final gstinPanHtml = gstinPanParts.join(" &nbsp;&bull;&nbsp; ");

  if (style == 'modern_center') {
    return """
    <div style='margin-bottom: 14px; text-align: center;'>
      ${showLogo ? "<div style='display:inline-block; margin-bottom: 6px;'>$logoHtml</div>" : ""}
      <div style='font-family: Georgia, serif; font-size: 22px; font-weight: bold; color: $titleHex; letter-spacing: 2px;'>${companyName.toUpperCase()}</div>
      ${showDealsIn ? "<div style='font-size: 10.5px; font-weight: bold; color: $subtitleHex; margin-top: 3px;'>Deals in - $dealsIn</div>" : ""}
      ${gstinPanParts.isNotEmpty ? "<div style='font-size: 10px; font-weight: 600; color: $subtitleHex; margin-top: 4px;'>$gstinPanHtml</div>" : ""}
      <div style='border-bottom: 2px solid $dividerHex; margin-top: 8px; width: 100%;'></div>
    </div>
    """;
  }

  if (style == 'minimal_split') {
    return """
    <div style='margin-bottom: 14px;'>
      <table style='width: 100%; border-collapse: collapse;'>
        <tr>
          ${showLogo ? "<td style='width: 70px; vertical-align: middle;'>$logoHtml</td>" : ""}
          <td style='vertical-align: middle; padding-left: ${showLogo ? "10px" : "0px"};'>
            <div style='font-family: Georgia, serif; font-size: 20px; font-weight: bold; color: $titleHex;'>${companyName.toUpperCase()}</div>
            ${showDealsIn ? "<div style='font-size: 9.5px; color: $subtitleHex; margin-top: 2px;'>$dealsIn</div>" : ""}
          </td>
          ${gstinPanParts.isNotEmpty ? """
          <td style='vertical-align: middle; text-align: right; font-size: 10.5px; font-weight: bold; color: $subtitleHex;'>
            ${showGstin ? "<div>GSTIN: $gstin</div>" : ""}
            ${showPan ? "<div style='margin-top: 2px;'>PAN: $pan</div>" : ""}
          </td>
          """ : ""}
        </tr>
      </table>
      <div style='border-bottom: 2px solid $dividerHex; margin-top: 8px; width: 100%;'></div>
    </div>
    """;
  }

  // Default: Classic
  return """
  <div style='margin-bottom: 14px;'>
    <table style='width: 100%; border-collapse: collapse;'>
      <tr>
        ${showLogo ? """
        <td style='width: 75px; vertical-align: middle;'>
          $logoHtml
        </td>
        """ : ""}
        <td style='vertical-align: middle; padding-left: ${showLogo ? "10px" : "0px"};'>
          <table style='width: 100%;'>
            <tr>
              <td style='font-size: 11px; font-weight: bold; color: $subtitleHex;'>
                $gstinPanHtml
              </td>
              <td style='text-align: right; font-family: Georgia, serif; font-size: 22px; font-weight: bold; color: $titleHex; letter-spacing: 1px;'>
                ${companyName.toUpperCase()}
              </td>
            </tr>
            ${showDealsIn ? """
            <tr>
              <td colspan='2' style='font-size: 10px; font-weight: bold; color: $subtitleHex; padding-top: 3px;'>
                Deals in - $dealsIn
              </td>
            </tr>
            """ : ""}
          </table>
        </td>
      </tr>
    </table>
    <div style='border-bottom: 2px solid $dividerHex; margin-top: 6px; width: 100%;'></div>
  </div>
  """;
}

/// Generates Universal HTML Footer for Print & PDF
String generateDocumentFooterHtml(DocumentSettingsService s) {
  final address = s.companyAddress;
  final phone = s.companyPhone;
  final email = s.companyEmail;
  final website = s.companyWebsite;
  final lineHex = colorNameToHex(s.footerLineColor.isNotEmpty ? s.footerLineColor : (s.letterheadColor.isNotEmpty ? s.letterheadColor : '#135D38'), fallback: '#135D38');
  final textHex = colorNameToHex(s.footerTextColor, fallback: '#7C2D12');

  final showAddress = s.showFooterAddress;
  final showPhone = s.showFooterPhone && phone.isNotEmpty;
  final showEmail = s.showFooterEmail && email.isNotEmpty;
  final showWebsite = s.showFooterWebsite && website.isNotEmpty;

  final contactItems = <String>[];
  if (showPhone) contactItems.add("Mob. : $phone");
  if (showEmail) contactItems.add("E-mail : $email");
  if (showWebsite) contactItems.add("Website: $website");

  if (!showAddress && contactItems.isEmpty) {
    return "";
  }

  return """
  <div style='margin-top: 24px;'>
    <div style='border-top: 1.8px solid $lineHex; width: 100%; margin-bottom: 8px;'></div>
    ${showAddress ? "<div style='text-align: center; font-size: 11px; font-weight: bold; color: $textHex;'>$address</div>" : ""}
    ${contactItems.isNotEmpty ? "<div style='text-align: center; font-size: 10px; font-weight: 600; color: $textHex; margin-top: 2px;'>${contactItems.join(" &nbsp;&bull;&nbsp; ")}</div>" : ""}
  </div>
  """;
}

/// Generates Universal HTML Signature block for Print & PDF matching Document Settings strictly without hardcoded fallbacks
String generateDocumentSignatureHtml(
  DocumentSettingsService s, {
  String? signatureData,
  String? signatoryName,
  String? signatoryTitle,
}) {
  final company = s.companyName.trim();
  final sig = (signatureData != null && signatureData.isNotEmpty)
      ? signatureData
      : s.signatureData;
  final sigImgHtml = sig.isNotEmpty
      ? (sig.startsWith('data:image') || sig.length > 100
          ? '<img src="$sig" style="max-height: 48px; max-width: 140px; display: block; margin-left: auto; margin-right: 0; margin-top: 4px; margin-bottom: 4px; object-fit: contain;" />'
          : '<div style="font-size: 20px; font-family: cursive; font-weight: bold; color: #0E4D34; margin: 4px 0;">$sig</div>')
      : '';
  final sigContentHtml = sigImgHtml.isNotEmpty
      ? sigImgHtml
      : '<div style="height: 45px;"></div>';

  final name = (signatoryName != null && signatoryName.trim().isNotEmpty)
      ? signatoryName.trim()
      : s.signatoryName.trim();
  final title = (signatoryTitle != null && signatoryTitle.trim().isNotEmpty)
      ? signatoryTitle.trim()
      : s.signatoryTitle.trim();

  return '''
    <div style="display: inline-block; text-align: right;">
      ${company.isNotEmpty ? '<div style="font-weight: bold; font-size: 11px; margin-bottom: 8px; color: #000;">For $company</div>' : ''}
      $sigContentHtml
      ${name.isNotEmpty ? '<div style="font-weight: bold; font-size: 10.5px; margin-top: 4px; color: #000;">$name</div>' : ''}
      ${title.isNotEmpty ? '<div style="font-size: 10px; color: #64748B;">$title</div>' : ''}
    </div>
  ''';
}

/// Universal Flutter Widget for Document Signature in UI Previews
class DocumentSignatureWidget extends StatelessWidget {
  final DocumentSettingsService? docSettings;
  final String? signatureData;
  final String? signatoryName;
  final String? signatoryTitle;

  const DocumentSignatureWidget({
    Key? key,
    this.docSettings,
    this.signatureData,
    this.signatoryName,
    this.signatoryTitle,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final s = docSettings ?? DocumentSettingsService();
    final company = s.companyName.trim();
    final sig = (signatureData != null && signatureData!.isNotEmpty)
        ? signatureData!
        : s.signatureData;
    final name = (signatoryName != null && signatoryName!.trim().isNotEmpty)
        ? signatoryName!.trim()
        : s.signatoryName.trim();
    final title = (signatoryTitle != null && signatoryTitle!.trim().isNotEmpty)
        ? signatoryTitle!.trim()
        : s.signatoryTitle.trim();

    Widget sigDisplay;
    if (sig.isNotEmpty) {
      if (sig.startsWith('data:image')) {
        try {
          final b64 = sig.split(',').last;
          sigDisplay = Image.memory(
            base64Decode(b64),
            height: 45,
            fit: BoxFit.contain,
          );
        } catch (_) {
          sigDisplay = const SizedBox(height: 45);
        }
      } else {
        sigDisplay = Text(
          sig,
          style: const TextStyle(
            fontFamily: 'cursive',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0E4D34),
          ),
        );
      }
    } else {
      sigDisplay = const SizedBox(height: 45);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (company.isNotEmpty)
          Text(
            'For $company',
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
        const SizedBox(height: 4),
        sigDisplay,
        if (name.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            name,
            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
        ],
        if (title.isNotEmpty)
          Text(
            title,
            style: const TextStyle(fontSize: 8.5, color: Colors.black54),
          ),
      ],
    );
  }
}

