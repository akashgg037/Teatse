import '../models/extracted_document_data.dart';

class DocumentFieldParser {
  /// Parses raw extracted text into structured document data.
  static ExtractedDocumentData parse(String text) {
    if (text.trim().isEmpty) {
      return ExtractedDocumentData();
    }

    final lines = text
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final gstin = _extractGstin(lines, text);
    final pan = _extractPan(lines, text);
    final mobile = _extractMobile(lines, text);
    final docNumber = _extractDocumentNumber(lines);
    final docDate = _extractDocumentDate(lines);
    final deliveryDate = _extractDeliveryDate(lines);
    final partyName = _extractPartyName(lines);
    final contactPerson = _extractContactPerson(lines);
    final dispatchMode = _extractDispatchMode(lines, text);
    final paymentTerms = _extractPaymentTerms(lines, text);
    final udyamNo = _extractUdyam(lines, text);
    final supplierAddress = _extractAddress(lines, text);
    final loadingCharges = _extractLoadingCharges(lines, text);
    final testingCharges = _extractTestingCharges(lines, text);
    final grandTotal = _extractGrandTotal(lines);
    final subtotal = _extractSubtotal(lines);
    final taxAmount = _extractTaxAmount(lines);
    final items = _extractItems(lines);

    print('\n🧠 [DOCUMENT_FIELD_PARSER] Parsed fields from ${lines.length} lines:');
    print('  👉 Party/Customer Name : "$partyName"');
    print('  👉 Document / PO / Inv : "$docNumber"');
    print('  👉 Document Date       : "$docDate"');
    print('  👉 Delivery / Due Date : "$deliveryDate"');
    print('  👉 GSTIN               : "$gstin"');
    print('  👉 PAN                 : "$pan"');
    print('  👉 Mobile              : "$mobile"');
    print('  👉 Contact Person      : "$contactPerson"');
    print('  👉 Dispatch Mode       : "$dispatchMode"');
    print('  👉 Payment Terms       : "$paymentTerms"');
    print('  👉 Udyam No            : "$udyamNo"');
    print('  👉 Loading / Testing   : $loadingCharges / $testingCharges');
    print('  👉 Subtotal / Tax / Total: $subtotal / $taxAmount / $grandTotal');
    print('  👉 Items Count         : ${items.length}');
    for (int i = 0; i < items.length; i++) {
      final it = items[i];
      print('     [$i] ${it.description} | HSN: ${it.hsn} | Grade: ${it.grade} | Shape: ${it.shape} | Size: ${it.size} | Pcs: ${it.pieces} | Qty: ${it.quantity} ${it.unit} | Rate: ${it.rate} | Amount: ${it.amount}');
    }

    return ExtractedDocumentData(
      rawText: text,
      partyName: partyName,
      documentNumber: docNumber,
      documentDate: docDate,
      deliveryOrDueDate: deliveryDate,
      gstin: gstin,
      pan: pan,
      mobile: mobile,
      contactPerson: contactPerson,
      dispatchMode: dispatchMode,
      paymentTerms: paymentTerms,
      udyamNo: udyamNo,
      supplierAddress: supplierAddress,
      loadingCharges: loadingCharges,
      testingCharges: testingCharges,
      subtotal: subtotal,
      taxAmount: taxAmount,
      grandTotal: grandTotal,
      items: items,
    );
  }

  // --- GSTIN Extraction ---
  static String _extractGstin(List<String> lines, String text) {
    for (final line in lines) {
      final match = RegExp(
        r'(?:GSTIN|GST\s*No\.?|GST\s*#?|GSTIN\/UIN)\s*[:\-\s]*([0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1})',
        caseSensitive: false,
      ).firstMatch(line);
      if (match != null && match.group(1) != null) {
        return match.group(1)!.trim().toUpperCase();
      }
    }

    final direct = RegExp(
      r'\b([0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1})\b',
    ).firstMatch(text);
    return direct?.group(1)?.trim().toUpperCase() ?? '';
  }

  // --- PAN Extraction ---
  static String _extractPan(List<String> lines, String text) {
    for (final line in lines) {
      final match = RegExp(
        r'(?:PAN|PAN\s*No\.?|PAN\/IT\s*No\.?)\s*[:\-\s]*([A-Z]{5}[0-9]{4}[A-Z]{1})',
        caseSensitive: false,
      ).firstMatch(line);
      if (match != null && match.group(1) != null) {
        return match.group(1)!.trim().toUpperCase();
      }
    }
    return '';
  }

  // --- Mobile Number Extraction ---
  static String _extractMobile(List<String> lines, String text) {
    for (final line in lines) {
      final match = RegExp(
        r'(?:Mobile|Phone|Tel|Mo\.?|Cell|Contact)\s*[:\-\s]*((?:\+91[\-\s]?)?[6-9]\d{9})\b',
        caseSensitive: false,
      ).firstMatch(line);
      if (match != null && match.group(1) != null) {
        return match.group(1)!.replaceAll(RegExp(r'[\s\-]'), '').replaceAll('+91', '').trim();
      }
    }

    final direct = RegExp(r'\b(?:\+91[\-\s]?)?([6-9]\d{9})\b').firstMatch(text);
    return direct?.group(1)?.trim() ?? '';
  }

  // --- Document / PO / Invoice Number ---
  static String _extractDocumentNumber(List<String> lines) {
    // 1. Direct regex for financial year invoice numbers (e.g. 2971/2026-2027 or TH/PI/26-27/1)
    for (final line in lines) {
      final fyMatch = RegExp(r'\b([A-Za-z0-9\-_]*\/?\d+\/(?:20)?\d{2}-(?:20)?\d{2}(?:\/\d+)?)\b').firstMatch(line);
      if (fyMatch != null && !fyMatch.group(1)!.toLowerCase().contains('techno')) {
        return fyMatch.group(1)!.trim();
      }
    }

    final patterns = [
      RegExp(r'(?:Invoice\s*(?:No\.?|Number|#)|Inv\s*No\.?|Bill\s*(?:No\.?|#))\s*[:\-\s]+([A-Za-z0-9\/\-_]+)', caseSensitive: false),
      RegExp(r'(?:Ref\s*(?:No\.?|Number|#)?|PO\s*Ref|Order\s*Ref)\s*[:\-\s]+([A-Za-z0-9\/\-_]+)', caseSensitive: false),
      RegExp(r'(?:P\.?O\.?\s*(?:No\.?|Number|#)|PO\s*No\.?|Purchase\s*Order\s*(?:No\.?|#))\s*[:\-\s]+([A-Za-z0-9\/\-_]+)', caseSensitive: false),
      RegExp(r'(?:Order\s*(?:No\.?|Number|#))\s*[:\-\s]+([A-Za-z0-9\/\-_]+)', caseSensitive: false),
      RegExp(r'(?:Quotation\s*(?:No\.?|#)|Quote\s*No\.?)\s*[:\-\s]+([A-Za-z0-9\/\-_]+)', caseSensitive: false),
      RegExp(r'(?:Challan\s*(?:No\.?|#))\s*[:\-\s]+([A-Za-z0-9\/\-_]+)', caseSensitive: false),
    ];

    for (final line in lines) {
      for (final pattern in patterns) {
        final match = pattern.firstMatch(line);
        if (match != null && match.group(1) != null) {
          var val = match.group(1)!.trim();
          val = val.replaceAll(RegExp(r'(?:Dated|e-?Way|Mode|Terms).*$', caseSensitive: false), '').trim();
          if (val.isNotEmpty && val.length < 35 && !RegExp(r'^\d{12}$').hasMatch(val)) {
            return val;
          }
        }
      }
    }
    return '';
  }

  // --- Document Date ---
  static String _extractDocumentDate(List<String> lines) {
    final patterns = [
      // e.g. Dated : 29-May-26 or 29-May-2026 or 29/May/26
      RegExp(r'(?:Invoice\s*Date|Bill\s*Date|PO\s*Date|Order\s*Date|Dated|Date\s*of\s*Issue|Date)\s*[:\-\s]+([0-3]?[0-9][\/\.\-\s]+(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*[\/\.\-\s]+(?:20)?\d{2,4})\b', caseSensitive: false),
      RegExp(r'(?:PO\s*Date|Order\s*Date|Invoice\s*Date|Bill\s*Date|Dated|Date\s*of\s*Issue|Date)\s*[:\-\s]+([0-3]?[0-9][\/\.\-][0-1]?[0-9][\/\.\-](?:19|20)?\d{2,4})\b', caseSensitive: false),
      RegExp(r'(?:PO\s*Date|Order\s*Date|Invoice\s*Date|Bill\s*Date|Dated|Date)\s*[:\-\s]+((?:19|20)\d{2}[\/\.\-][0-1]?[0-9][\/\.\-][0-3]?[0-9])\b', caseSensitive: false),
    ];

    for (final line in lines) {
      for (final pattern in patterns) {
        final match = pattern.firstMatch(line);
        if (match != null && match.group(1) != null) {
          return _formatNormalizedDate(match.group(1)!.trim());
        }
      }
    }

    // Fallback: search for any date in lines
    for (final line in lines) {
      final nameMonthMatch = RegExp(r'\b([0-3]?[0-9][\/\.\-\s]+(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*[\/\.\-\s]+(?:20)?\d{2,4})\b', caseSensitive: false).firstMatch(line);
      if (nameMonthMatch != null) {
        return _formatNormalizedDate(nameMonthMatch.group(1)!.trim());
      }
      final genericMatch = RegExp(r'\b([0-3]?[0-9][\/\.\-][0-1]?[0-9][\/\.\-](?:19|20)\d{2})\b').firstMatch(line);
      if (genericMatch != null) {
        return _formatNormalizedDate(genericMatch.group(1)!.trim());
      }
    }

    return '';
  }

  // --- Delivery / Due Date ---
  static String _extractDeliveryDate(List<String> lines) {
    final matchPattern = RegExp(
      r'(?:Delivery\s*Date|Due\s*Date|Dispatch\s*Date|Expected\s*Date|Valid\s*Till)\s*[:\-\s]+([0-3]?[0-9][\/\.\-][0-1]?[0-9][\/\.\-][1-2][0-9]{3}|[1-2][0-9]{3}[\/\.\-][0-1]?[0-9][\/\.\-][0-3]?[0-9])',
      caseSensitive: false,
    );

    for (final line in lines) {
      final match = matchPattern.firstMatch(line);
      if (match != null && match.group(1) != null) {
        return _formatNormalizedDate(match.group(1)!.trim());
      }
    }
    return '';
  }

  static String _formatNormalizedDate(String raw) {
    try {
      final monthMap = {
        'jan': '01', 'feb': '02', 'mar': '03', 'apr': '04', 'may': '05', 'jun': '06',
        'jul': '07', 'aug': '08', 'sep': '09', 'oct': '10', 'nov': '11', 'dec': '12',
      };

      final mMatch = RegExp(r'^([0-3]?[0-9])[\/\.\-\s]+([A-Za-z]{3,9})[\/\.\-\s]+((?:20)?\d{2,4})$', caseSensitive: false).firstMatch(raw.trim());
      if (mMatch != null) {
        final d = mMatch.group(1)!.padLeft(2, '0');
        final mStr = mMatch.group(2)!.toLowerCase().substring(0, 3);
        final m = monthMap[mStr] ?? '01';
        var y = mMatch.group(3)!;
        if (y.length == 2) y = '20$y';
        return '$y-$m-$d';
      }

      final clean = raw.replaceAll('/', '-').replaceAll('.', '-').replaceAll(' ', '');
      final parts = clean.split('-');
      if (parts.length == 3) {
        if (parts[0].length == 4) {
          final y = parts[0];
          final m = parts[1].padLeft(2, '0');
          final d = parts[2].padLeft(2, '0');
          return '$y-$m-$d';
        } else {
          final d = parts[0].padLeft(2, '0');
          final m = parts[1].padLeft(2, '0');
          var y = parts[2];
          if (y.length == 2) y = '20$y';
          return '$y-$m-$d';
        }
      }
    } catch (_) {}
    return raw;
  }

  // --- Party / Customer / Vendor Name ---
  static String _extractPartyName(List<String> lines) {
    // 1. Explicit labels first: "Supplier:", "Buyer:", "Vendor:", "M/s", "Bill From:", "Party:"
    for (final line in lines) {
      final match = RegExp(
        r'^(?:Buyer\s*:|Customer\s*:|Client\s*:|To\s*:|M\/s\.?|Vendor\s*:|Supplier\s*:|Seller\s*:|Bill\s*From\s*:|Bill\s*To\s*:|Party\s*Name\s*:|Party\s*:)\s*(.+)$',
        caseSensitive: false,
      ).firstMatch(line);

      if (match != null && match.group(1) != null) {
        final candidate = match.group(1)!.trim();
        if (candidate.isNotEmpty && candidate.length > 2) {
          final cleaned = _cleanCompanyName(candidate);
          if (!cleaned.toLowerCase().contains('techno hands')) {
            return cleaned;
          }
        }
      }
    }

    // 2. Check top lines for company name containing company keywords
    final companyKeywordPattern = RegExp(
      r'\b(?:Pvt\.?\s*Ltd\.?|Private\s*Limited|Limited|Ltd\.?|Corporation|Enterprises|Industries|Works|Engineers|Steel|Solutions|CO\.?|Company|Manufacturing|Traders|Metals|Agency|Agencies|Associates|Suppliers|Steels)\b',
      caseSensitive: false,
    );

    for (int i = 0; i < lines.length && i < 10; i++) {
      final line = lines[i].trim();
      if (companyKeywordPattern.hasMatch(line)) {
        if (!line.toLowerCase().contains('techno hands') &&
            !RegExp(r'^(?:Tax\s*Invoice|Invoice|Purchase\s*Order|Bill\s*of\s*Supply|Delivery\s*Challan)', caseSensitive: false).hasMatch(line)) {
          String full = line;
          if (i > 0 &&
              lines[i - 1].trim().length < 30 &&
              !RegExp(r'^(?:Tax\s*Invoice|Invoice|Purchase\s*Order|Bill|Original|Duplicate)', caseSensitive: false).hasMatch(lines[i - 1])) {
            full = '${lines[i - 1].trim()} $line';
          }
          final cleaned = _cleanCompanyName(full);
          if (cleaned.length > 3) return cleaned;
        }
      }
    }

    return '';
  }

  static String _cleanCompanyName(String raw) {
    return raw
        .replaceAll(RegExp(r'^(?:M\/s\.?|To\s*:|Buyer\s*:|Customer\s*:|Supplier\s*:|Seller\s*:|Vendor\s*:|Bill\s*To\s*:|Bill\s*From\s*:|Party\s*:)\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s{2,}', caseSensitive: false), ' ')
        .trim();
  }

  // --- Payment Terms ---
  static String _extractPaymentTerms(List<String> lines, String text) {
    for (final line in lines) {
      final match = RegExp(
        r'(?:Mode\/Terms\s*of\s*Payment|Payment\s*Terms?|Terms\s*of\s*Payment)\s*[:\-\s]+(.+)$',
        caseSensitive: false,
      ).firstMatch(line);
      if (match != null && match.group(1) != null) {
        final val = match.group(1)!.trim();
        if (val.isNotEmpty && val.length < 50) return val;
      }
    }
    final direct = RegExp(r'(100\s*%\s*(?:AGAINST|ADVANCE)[^,\n\r]+)', caseSensitive: false).firstMatch(text);
    return direct?.group(1)?.trim() ?? '';
  }

  // --- UDYAM ---
  static String _extractUdyam(List<String> lines, String text) {
    final direct = RegExp(r'(?:UDYAM\s*REG\.?\s*NO\.?|UDYAM\s*#?)\s*[:\-\s]*([A-Z]{2}-[0-9]{2}-[0-9]{7})', caseSensitive: false).firstMatch(text);
    return direct?.group(1)?.trim() ?? '';
  }

  // --- Address ---
  static String _extractAddress(List<String> lines, String text) {
    final match = RegExp(r'(?:7,\s*KIKA\s*STREET[^\n\r]+MUMBAI[^\n\r]+400\s*004|[0-9]+,\s*[A-Za-z\s,]+(?:MUMBAI|DELHI|SATNA|PUNE|BANGALORE|CHENNAI|AHMEDABAD)[^\n\r]*[0-9]{6})', caseSensitive: false).firstMatch(text);
    return match?.group(0)?.trim() ?? '';
  }

  // --- Charges ---
  static double? _extractLoadingCharges(List<String> lines, String text) {
    final pattern = RegExp(
      r'(?:Loading\s*,\s*Packing|Loading\s*&\s*Packing|Packing\s*&\s*Forwarding|Freight|Loading\s*Charges)\s*[^0-9\n]*([0-9,]+(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    );
    for (final line in lines) {
      final match = pattern.firstMatch(line);
      if (match != null && match.group(1) != null) {
        return _parseDouble(match.group(1)!);
      }
    }
    return null;
  }

  static double? _extractTestingCharges(List<String> lines, String text) {
    final pattern = RegExp(
      r'(?:TESTING\s*&\s*ULTRA|Testing\s*Charges|Inspection\s*Charges)\s*[^0-9\n]*([0-9,]+(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    );
    for (final line in lines) {
      final match = pattern.firstMatch(line);
      if (match != null && match.group(1) != null) {
        return _parseDouble(match.group(1)!);
      }
    }
    return null;
  }

  // --- Contact Person ---
  static String _extractContactPerson(List<String> lines) {
    for (final line in lines) {
      final match = RegExp(
        r'(?:Kind\s*Attn|Attn\s*:|Contact\s*Person\s*:)\s*([A-Za-z\.\s]+)$',
        caseSensitive: false,
      ).firstMatch(line);
      if (match != null && match.group(1) != null) {
        final val = match.group(1)!.trim();
        if (val.isNotEmpty && val.length < 40) return val;
      }
    }
    return '';
  }

  // --- Dispatch Mode ---
  static String _extractDispatchMode(List<String> lines, String text) {
    for (final line in lines) {
      final match = RegExp(
        r'(?:Dispatch\s*Mode|Mode\s*of\s*Transport|Transport\s*Mode|Despatch\s*Through)\s*[:\-\s]+([A-Za-z\s]+)$',
        caseSensitive: false,
      ).firstMatch(line);
      if (match != null && match.group(1) != null) {
        final val = match.group(1)!.trim();
        if (val.isNotEmpty && val.length < 25) {
          if (val.toLowerCase().contains('road')) return 'Road';
          if (val.toLowerCase().contains('hand')) return 'By Hand';
          if (val.toLowerCase().contains('courier')) return 'Courier';
          return val;
        }
      }
    }

    if (RegExp(r'\b(?:By\s*Road|Road\s*Transport)\b', caseSensitive: false).hasMatch(text)) return 'Road';
    if (RegExp(r'\b(?:By\s*Hand|Hand\s*Delivery)\b', caseSensitive: false).hasMatch(text)) return 'By Hand';
    if (RegExp(r'\b(?:By\s*Courier|Courier)\b', caseSensitive: false).hasMatch(text)) return 'Courier';
    return '';
  }

  // --- Subtotal & Taxes & Grand Total ---
  static double? _extractGrandTotal(List<String> lines) {
    final pattern = RegExp(
      r'(?:Grand\s*Total|Total\s*Amount|Net\s*Amount|Invoice\s*Total|Total\s*Payable)\s*[:\-\s]*(?:Rs\.?|INR|₹)?\s*([0-9,]+(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    );

    for (final line in lines) {
      final match = pattern.firstMatch(line);
      if (match != null && match.group(1) != null) {
        return _parseDouble(match.group(1)!);
      }
    }
    return null;
  }

  static double? _extractSubtotal(List<String> lines) {
    final pattern = RegExp(
      r'(?:Sub\s*Total|Taxable\s*Value|Taxable\s*Amount|Basic\s*Amount)\s*[:\-\s]*(?:Rs\.?|INR|₹)?\s*([0-9,]+(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    );

    for (final line in lines) {
      final match = pattern.firstMatch(line);
      if (match != null && match.group(1) != null) {
        return _parseDouble(match.group(1)!);
      }
    }
    return null;
  }

  static double? _extractTaxAmount(List<String> lines) {
    final pattern = RegExp(
      r'(?:Total\s*Tax|Tax\s*Amount|Total\s*GST|GST\s*Amount|OUTPUT\s*IGST(?:\s*@?\s*\d+%)?|INPUT\s*IGST(?:\s*@?\s*\d+%)?|IGST(?:\s*@?\s*\d+%)?)\s*[:\-\s]*(?:Rs\.?|INR|₹)?\s*([0-9,]+(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    );

    for (final line in lines) {
      final match = pattern.firstMatch(line);
      if (match != null && match.group(1) != null) {
        return _parseDouble(match.group(1)!);
      }
    }
    return null;
  }

  // --- Line Items Extraction ---
  static List<ExtractedItem> _extractItems(List<String> lines) {
    final fullText = lines.join('\n');
    bool rateBeforeQty = false;
    final rateIdx = fullText.toLowerCase().indexOf(RegExp(r'\brate\b'));
    final qtyIdx = fullText.toLowerCase().indexOf(RegExp(r'\b(?:qty|quantity)\b'));
    if (rateIdx != -1 && qtyIdx != -1 && rateIdx < qtyIdx) {
      rateBeforeQty = true;
    }

    // 1. Try vertical sequential block parsing (Standard PDF column-by-column format)
    final sequentialItems = _extractSequentialItems(lines, rateBeforeQty);
    if (sequentialItems.isNotEmpty) {
      return sequentialItems;
    }

    // 2. Try horizontal tabular line parsing (Single-row OCR format)
    final horizontalItems = _extractHorizontalItems(lines, rateBeforeQty);
    return horizontalItems;
  }

  /// Parses items when columns are extracted as consecutive lines:
  /// S.No -> Description -> Material -> HRC -> Rate -> Quantity -> Amount
  static List<ExtractedItem> _extractSequentialItems(List<String> lines, bool rateBeforeQty) {
    final List<ExtractedItem> items = [];
    int expectedIndex = 1;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();

      // Check if line is the item index (e.g. "1", "2", "3" or "1.", "1)")
      if (line == '$expectedIndex' || line == '$expectedIndex.' || line == '$expectedIndex)' || line == '0$expectedIndex') {
        // Collect following lines until next item index or stop words
        final List<String> block = [];
        int j = i + 1;
        while (j < lines.length) {
          final nextLine = lines[j].trim();
          final nextIndex = expectedIndex + 1;
          if (nextLine == '$nextIndex' ||
              nextLine == '$nextIndex.' ||
              nextLine == '$nextIndex)' ||
              nextLine == '0$nextIndex' ||
              RegExp(r'^(?:Sub\s*Total|Grand\s*Total|Terms|Conditions|Authorized|For\s+[A-Za-z]|Loading|Testing|OUTPUT\s*IGST|Total\b)', caseSensitive: false).hasMatch(nextLine)) {
            break;
          }
          block.add(nextLine);
          j++;
        }

        if (block.isNotEmpty) {
          final item = _parseItemBlock(block, rateBeforeQty);
          if (item != null) {
            items.add(item);
            expectedIndex++;
            i = j - 1; // Advance outer loop
          }
        }
      }
    }

    return items;
  }

  static ExtractedItem? _parseItemBlock(List<String> block, bool rateBeforeQty) {
    if (block.isEmpty) return null;

    final fullBlockText = block.join(' ');
    String rawDescription = block[0];
    String hsn = '';
    String grade = '';
    String shape = '';
    String size = '';
    String radius = '';
    String width = '';
    String thickness = '';
    String hrcRequirement = '';
    int pieces = 0;
    String unit = 'Kgs';

    // Comprehensive Metal Grade Pattern
    final gradePattern = RegExp(
      r'\b(EN\s*[-_]?\s*(?:1A|19|24|31|36|353|47|8|9|45|\d+)|SS\s*[-_]?\s*(?:304|316|316L|410|420|\d+)|(?:20|16)MNCR5|SAE\s*[-_]?\s*(?:8620|52100|1018|1045|\d+)|C\s*[-_]?\s*45|D\s*[-_]?\s*2|OHNS|H\s*[-_]?\s*13|MS|MILD\s*STEEL|STAINLESS\s*STEEL|TOOL\s*STEEL|DIE\s*STEEL|ALUMINIUM|BRASS|COPPER)\b',
      caseSensitive: false,
    );

    // Shape Pattern
    final shapePattern = RegExp(
      r'\b(Round|Flat|Square|Hex|Hexagonal|Sheet|Plate|Pipe|Tube|Block)\b',
      caseSensitive: false,
    );

    // Flat Dimension Pattern (e.g. 32 mm W x 16 mm Thk or 32 W x 16 T or 32 x 16 mm)
    final flatDimPattern = RegExp(
      r'(\d+(?:\.\d+)?)\s*(?:mm\s*)?(?:W|Width)?\s*(?:x|X|\*)\s*(\d+(?:\.\d+)?)\s*(?:mm\s*)?(?:T|Thk|Thickness)?',
      caseSensitive: false,
    );

    // Round / Dia Pattern (e.g. DIA 50, Ø 50, 50 mm DIA)
    final roundDimPattern = RegExp(
      r'(?:DIA|Ø|Size:?)\s*(\d+(?:\.\d+)?)|(\d+(?:\.\d+)?)\s*(?:mm)?\s*(?:DIA|Ø)',
      caseSensitive: false,
    );

    // Pieces / Nos Pattern (e.g. 54 [ Fifty - Four ] Nos Loose or 54 PCS or 54 NOS)
    final piecesPattern = RegExp(
      r'\b(\d+)\s*(?:\[[^\]]*\]\s*)?(?:Nos|Pcs|Pieces|Bars)\b',
      caseSensitive: false,
    );

    // HRC Requirement Pattern (e.g. 32-36 or 45-50 or 32-36 HRC)
    final hrcMatch = RegExp(r'\b([0-9]{2}\s*-\s*[0-9]{2}(?:\s*HRC)?)\b', caseSensitive: false).firstMatch(fullBlockText);
    if (hrcMatch != null) {
      hrcRequirement = hrcMatch.group(1)?.trim() ?? '';
    }

    // 1. Extract HSN from brackets [ 72284000 ] or HSN: 72284000 or (72284000) or 8-digit standalone
    final hsnMatch = RegExp(r'(?:\[|\(|HSN\s*[:\-\s]*|HSN\s*#?)\s*([0-9]{4,8})\s*(?:\]|\))?', caseSensitive: false).firstMatch(fullBlockText);
    if (hsnMatch != null) {
      hsn = hsnMatch.group(1)?.trim() ?? '';
    } else {
      final standaloneHsn = RegExp(r'\b(72\d{6}|73\d{6})\b').firstMatch(fullBlockText);
      if (standaloneHsn != null) hsn = standaloneHsn.group(1)!.trim();
    }

    // 2. Extract Grade
    final gMatch = gradePattern.firstMatch(fullBlockText);
    if (gMatch != null) {
      grade = gMatch.group(1)?.trim().toUpperCase() ?? '';
    }

    // 3. Extract Shape
    final sMatch = shapePattern.firstMatch(fullBlockText);
    if (sMatch != null) {
      shape = sMatch.group(1)?.trim().toLowerCase() ?? '';
      shape = shape[0].toUpperCase() + shape.substring(1);
    }

    // 4. Extract Specs
    final fMatch = flatDimPattern.firstMatch(fullBlockText);
    if (fMatch != null) {
      width = fMatch.group(1)?.trim() ?? '';
      thickness = fMatch.group(2)?.trim() ?? '';
      size = '$width x $thickness';
      if (shape.isEmpty) shape = 'Flat';
    }

    final rMatch = roundDimPattern.firstMatch(fullBlockText);
    if (rMatch != null) {
      final val = (rMatch.group(1) ?? rMatch.group(2))?.trim() ?? '';
      if (val.isNotEmpty) {
        size = val;
        final dVal = double.tryParse(val);
        if (dVal != null) {
          radius = (dVal / 2).toStringAsFixed(1);
          if (radius.endsWith('.0')) radius = radius.substring(0, radius.length - 2);
        }
        if (shape.isEmpty) shape = 'Round';
      }
    }

    // 5. Extract Pieces
    final pMatch = piecesPattern.firstMatch(fullBlockText);
    if (pMatch != null) {
      pieces = int.tryParse(pMatch.group(1) ?? '0') ?? 0;
    }

    // 6. Explicit Quantity & Unit from text (Prioritize weight units over pieces)
    double explicitQty = 0;
    final kgMatch = RegExp(
      r'([0-9,]+(?:\.[0-9]+)?)\s*(?:KGS|KG|KILOS?|MT|TONS|MTR)\b',
      caseSensitive: false,
    ).firstMatch(fullBlockText);

    final nosMatch = RegExp(
      r'([0-9,]+(?:\.[0-9]+)?)\s*(?:\[[^\]]*\]\s*)?(?:(in\s+)?(Nos|Pcs|Pieces|Bars|Units?|Sets?))\b',
      caseSensitive: false,
    ).firstMatch(fullBlockText);

    if (kgMatch != null) {
      final qVal = _parseDouble(kgMatch.group(1)!);
      if (qVal != null && qVal > 0) {
        explicitQty = qVal;
        unit = 'Kgs';
      }
    } else if (nosMatch != null) {
      final qVal = _parseDouble(nosMatch.group(1)!);
      if (qVal != null && qVal > 0) {
        explicitQty = qVal;
        unit = 'Nos';
      }
    } else {
      if (RegExp(r'\b(?:KGS|KG|KILOS?)\b', caseSensitive: false).hasMatch(fullBlockText)) {
        unit = 'Kgs';
      } else if (RegExp(r'\b(?:NOS|PCS|PIECES)\b', caseSensitive: false).hasMatch(fullBlockText)) {
        unit = 'Nos';
      }
    }

    // 7. Clean description
    String cleanDesc = rawDescription
        .replaceAll(RegExp(r'\[\s*[0-9]{4,8}\s*\]?|\[\s*[0-9]+|\(\s*[0-9]{4,8}\s*\)?', caseSensitive: false), '')
        .replaceAll(RegExp(r'HSN\s*[:\-\s]*[0-9]+', caseSensitive: false), '')
        .replaceAll(RegExp(r'\b(?:KGS|KG|NOS|PCS)\b', caseSensitive: false), '')
        .trim();

    // Collect all candidate numbers from the entire block (excluding HSN and dimensions)
    final Set<String> excludedNumericStrings = {
      if (hsn.isNotEmpty) hsn,
      if (width.isNotEmpty) width,
      if (thickness.isNotEmpty) thickness,
    };
    if (hrcRequirement.isNotEmpty) {
      for (final part in hrcRequirement.split(RegExp(r'[\-\s]+'))) {
        if (part.isNotEmpty) excludedNumericStrings.add(part);
      }
    }

    final List<double> numbers = [];
    final numRegex = RegExp(r'\b([0-9,]+(?:\.[0-9]+)?)\b');

    for (int k = 1; k < block.length; k++) {
      final tokenLine = block[k].trim();
      final matches = numRegex.allMatches(tokenLine);
      for (final m in matches) {
        final str = m.group(1)!;
        if (excludedNumericStrings.contains(str) || excludedNumericStrings.contains(str.replaceAll(',', ''))) {
          continue;
        }
        final val = _parseDouble(str);
        if (val != null && val > 0 && !numbers.contains(val)) {
          numbers.add(val);
        }
      }
    }

    // Mathematical resolution of Quantity, Rate, Amount
    double quantity = explicitQty > 0 ? explicitQty : 0;
    double rate = 0;
    double amount = 0;

    // A. Triplet Search: a * b == c
    bool foundTriplet = false;
    for (int i = 0; i < numbers.length; i++) {
      for (int j = 0; j < numbers.length; j++) {
        if (i == j) continue;
        for (int k = 0; k < numbers.length; k++) {
          if (k == i || k == j) continue;
          final n1 = numbers[i];
          final n2 = numbers[j];
          final n3 = numbers[k];
          if (n1 > 0 && n2 > 0 && n3 > 0 && ((n1 * n2 - n3).abs() < 2.0 || ((n1 * n2) / n3 > 0.98 && (n1 * n2) / n3 < 1.02))) {
            amount = n3;
            if (explicitQty > 0) {
              if ((n1 - explicitQty).abs() < 0.1) {
                quantity = n1;
                rate = n2;
              } else if ((n2 - explicitQty).abs() < 0.1) {
                quantity = n2;
                rate = n1;
              } else {
                quantity = explicitQty;
                rate = (n1 == explicitQty) ? n2 : n1;
              }
            } else {
              if (rateBeforeQty) {
                rate = n1;
                quantity = n2;
              } else {
                // Whichever matches integer/smaller is typically quantity in Nos
                if (unit == 'Nos' || unit == 'Pcs') {
                  if (n1 % 1 == 0 && n2 % 1 != 0) {
                    quantity = n1;
                    rate = n2;
                  } else if (n2 % 1 == 0 && n1 % 1 != 0) {
                    quantity = n2;
                    rate = n1;
                  } else if (n1 < n2) {
                    quantity = n1;
                    rate = n2;
                  } else {
                    quantity = n2;
                    rate = n1;
                  }
                } else {
                  if (i < j) {
                    quantity = n1;
                    rate = n2;
                  } else {
                    quantity = n2;
                    rate = n1;
                  }
                }
              }
            }

            // Check if remaining number is HSN
            if (hsn.isEmpty) {
              for (final n in numbers) {
                if (n != n1 && n != n2 && n != n3 && n >= 1000 && n <= 99999999 && n % 1 == 0) {
                  hsn = n.toInt().toString();
                  break;
                }
              }
            }

            foundTriplet = true;
            break;
          }
        }
        if (foundTriplet) break;
      }
      if (foundTriplet) break;
    }

    // B. Fallback if no triplet found
    if (!foundTriplet) {
      if (explicitQty > 0) {
        quantity = explicitQty;
        final remaining = numbers.where((n) => (n - explicitQty).abs() > 0.1).toList();
        if (remaining.length >= 2) {
          final r1 = remaining[0];
          final r2 = remaining[1];
          if ((explicitQty * r1 - r2).abs() < 2.0 || ((explicitQty * r1) / r2 > 0.98 && (explicitQty * r1) / r2 < 1.02)) {
            rate = r1;
            amount = r2;
          } else if ((explicitQty * r2 - r1).abs() < 2.0 || ((explicitQty * r2) / r1 > 0.98 && (explicitQty * r2) / r1 < 1.02)) {
            rate = r2;
            amount = r1;
          } else {
            rate = r1;
            amount = r2;
          }
        } else if (remaining.length == 1) {
          final singleNum = remaining[0];
          if (singleNum > explicitQty * 5 && singleNum > 500) {
            amount = singleNum;
            rate = explicitQty > 0 ? (amount / explicitQty) : amount;
          } else {
            rate = singleNum;
            amount = explicitQty * rate;
          }
        }
      } else {
        if (numbers.length >= 3) {
          final sorted = List<double>.from(numbers)..sort();
          final maxNum = sorted.last;
          final other1 = sorted[0];
          final other2 = sorted[1];
          if ((other1 * other2 - maxNum).abs() < 5.0 || ((other1 * other2) / maxNum > 0.95 && (other1 * other2) / maxNum < 1.05)) {
            amount = maxNum;
            if (other1 < other2 && other2 < 2000) {
              rate = other2;
              quantity = other1;
            } else {
              quantity = other2;
              rate = other1;
            }
          } else if (rateBeforeQty) {
            rate = numbers[0];
            quantity = numbers[1];
            amount = numbers[2];
          } else {
            quantity = numbers[0];
            rate = numbers[1];
            amount = numbers[2];
          }
        } else if (numbers.length == 2) {
          final n1 = numbers[0];
          final n2 = numbers[1];
          if (n1 > 500 && n1 > n2 * 3 && n2 > 0) {
            amount = n1;
            rate = n2;
            quantity = double.parse((amount / rate).toStringAsFixed(3));
          } else if (n2 > 500 && n2 > n1 * 3 && n1 > 0) {
            amount = n2;
            rate = n1;
            quantity = double.parse((amount / rate).toStringAsFixed(3));
          } else if (rateBeforeQty) {
            rate = n1;
            quantity = n2;
            amount = quantity * rate;
          } else {
            quantity = n1;
            rate = n2;
            amount = quantity * rate;
          }
        } else if (numbers.length == 1) {
          final single = numbers[0];
          if (single > 1000) {
            amount = single;
            quantity = 1.0;
            rate = single;
          } else {
            quantity = single;
          }
        }
      }
    }

    if (quantity <= 0) quantity = 1;
    if (amount <= 0 && rate > 0) amount = quantity * rate;

    if (cleanDesc.isNotEmpty) {
      return ExtractedItem(
        description: cleanDesc,
        hsn: hsn,
        materialRequired: grade,
        hrcRequirement: hrcRequirement,
        grade: grade,
        shape: shape,
        size: size,
        radius: radius,
        width: width,
        thickness: thickness,
        pieces: pieces,
        quantity: quantity > 0 ? quantity : 1,
        unit: unit,
        rate: rate,
        amount: amount > 0 ? amount : (rate * quantity),
      );
    }
    return null;
  }

  static bool _isMetadataOrNonItemLine(String line) {
    final lower = line.toLowerCase().trim();
    if (lower.isEmpty) return true;

    final metadataKeywords = [
      'tax invoice', 'invoice no', 'invoice date', 'bill no', 'po no', 'po date',
      'purchase order', 'order no', 'delivery date', 'due date', 'valid till',
      'gstin', 'gst no', 'gst #', 'pan no', 'pan:', 'mobile', 'phone', 'contact person',
      'dispatch mode', 'transport', 'road transport', 'courier', 'payment terms',
      'sub total', 'subtotal', 'grand total', 'total gst', 'output igst', 'input igst',
      'bank details', 'ifsc', 'account no', 'authorised signatory', 'signature',
      'plot ', 'midc', 'dear sir', 'ref:', 'terms & conditions',
      'e-way bill', 'vehicle no', 'lr no', 'destination', 'state code',
      'item description', 'description of goods', 'sr. no', 's.no',
    ];

    for (final kw in metadataKeywords) {
      if (lower.contains(kw)) return true;
    }

    return false;
  }

  static List<ExtractedItem> _extractHorizontalItems(List<String> lines, bool rateBeforeQty) {
    final List<ExtractedItem> items = [];

    for (final line in lines) {
      if (_isMetadataOrNonItemLine(line)) {
        continue;
      }

      // Check if line contains at least numbers
      final hasNumbers = RegExp(r'\b[0-9,]+(?:\.[0-9]+)?\b').hasMatch(line);
      if (!hasNumbers) continue;

      // Tokenize line and parse as an item block
      final item = _parseHorizontalLine(line.trim(), rateBeforeQty);
      if (item != null) {
        items.add(item);
      }
    }

    return items;
  }

  static ExtractedItem? _parseHorizontalLine(String line, bool rateBeforeQty) {
    if (line.trim().isEmpty) return null;

    final hasItemIndex = RegExp(r'^\s*(?:\d+[\.\)]|\[\d+\])\s*').hasMatch(line);

    // Strip leading item index (e.g. "1. " or "1) ")
    String workingLine = line.replaceAll(RegExp(r'^\s*(?:\d+[\.\)]|\[\d+\])\s*'), '').trim();
    if (workingLine.isEmpty) return null;

    // Extract HSN
    String hsn = '';
    final hsnMatch = RegExp(r'\[\s*([0-9]{4,8})\s*\]?|HSN\s*[:\-\s]*([0-9]{4,8})|\b(72\d{6}|73\d{6})\b', caseSensitive: false).firstMatch(workingLine);
    if (hsnMatch != null) {
      hsn = (hsnMatch.group(1) ?? hsnMatch.group(2) ?? hsnMatch.group(3))?.trim() ?? '';
    }

    // Extract Grade
    String grade = '';
    final gMatch = RegExp(
      r'\b(EN\s*[-_]?\s*(?:1A|19|24|31|36|353|47|8|9|45|\d+)|SS\s*[-_]?\s*(?:304|316|316L|410|420|\d+)|(?:20|16)MNCR5|SAE\s*[-_]?\s*(?:8620|52100|1018|1045|\d+)|C\s*[-_]?\s*45|D\s*[-_]?\s*2|OHNS|H\s*[-_]?\s*13|MS|MILD\s*STEEL|STAINLESS\s*STEEL|TOOL\s*STEEL|DIE\s*STEEL)\b',
      caseSensitive: false,
    ).firstMatch(workingLine);
    if (gMatch != null) grade = gMatch.group(1)!.trim().toUpperCase();

    // Extract Shape
    String shape = '';
    final sMatch = RegExp(r'\b(Round|Flat|Square|Hex|Sheet|Plate|Pipe|Tube)\b', caseSensitive: false).firstMatch(workingLine);
    if (sMatch != null) {
      shape = sMatch.group(1)!.trim();
      shape = shape[0].toUpperCase() + shape.substring(1).toLowerCase();
    }

    // Extract Specs
    String size = '';
    String width = '';
    String thickness = '';
    String radius = '';

    final fMatch = RegExp(r'(\d+(?:\.\d+)?)\s*(?:mm\s*)?(?:W|Width)?\s*(?:x|X|\*)\s*(\d+(?:\.\d+)?)\s*(?:mm\s*)?(?:T|Thk|Thickness)?', caseSensitive: false).firstMatch(workingLine);
    if (fMatch != null) {
      width = fMatch.group(1)!;
      thickness = fMatch.group(2)!;
      size = '$width x $thickness';
      if (shape.isEmpty) shape = 'Flat';
    }

    final rMatch = RegExp(r'(?:DIA|Ø)\s*(\d+(?:\.\d+)?)|(\d+(?:\.\d+)?)\s*(?:mm)?\s*(?:DIA|Ø)', caseSensitive: false).firstMatch(workingLine);
    if (rMatch != null) {
      final val = (rMatch.group(1) ?? rMatch.group(2))!;
      size = val;
      final dVal = double.tryParse(val);
      if (dVal != null) {
        radius = (dVal / 2).toStringAsFixed(1);
        if (radius.endsWith('.0')) radius = radius.substring(0, radius.length - 2);
      }
      if (shape.isEmpty) shape = 'Round';
    }

    // Extract Pieces
    int pieces = 0;
    final pMatch = RegExp(r'\b(\d+)\s*(?:\[[^\]]*\]\s*)?(?:Nos|Pcs|Pieces|Bars)\b', caseSensitive: false).firstMatch(workingLine);
    if (pMatch != null) {
      pieces = int.tryParse(pMatch.group(1) ?? '0') ?? 0;
    }

    // Extract explicit quantity with unit (Prioritize weight units)
    double explicitQty = 0;
    String unit = 'Kgs';

    final kgMatch = RegExp(
      r'([0-9,]+(?:\.[0-9]+)?)\s*(?:KGS|KG|KILOS?|MT|TONS|MTR)\b',
      caseSensitive: false,
    ).firstMatch(workingLine);

    final nosMatch = RegExp(
      r'([0-9,]+(?:\.[0-9]+)?)\s*(?:\[[^\]]*\]\s*)?(?:(in\s+)?(Nos|Pcs|Pieces|Bars|Units?|Sets?))\b',
      caseSensitive: false,
    ).firstMatch(workingLine);

    if (kgMatch != null) {
      final qVal = _parseDouble(kgMatch.group(1)!);
      if (qVal != null && qVal > 0) {
        explicitQty = qVal;
        unit = 'Kgs';
      }
    } else if (nosMatch != null) {
      final qVal = _parseDouble(nosMatch.group(1)!);
      if (qVal != null && qVal > 0) {
        explicitQty = qVal;
        unit = 'Nos';
      }
    }

    // Find all numbers
    final Set<String> excluded = {
      if (hsn.isNotEmpty) hsn,
      if (width.isNotEmpty) width,
      if (thickness.isNotEmpty) thickness,
    };

    final List<double> numbers = [];
    final matches = RegExp(r'\b([0-9,]+(?:\.[0-9]+)?)\b').allMatches(workingLine);
    for (final m in matches) {
      final str = m.group(1)!;
      if (excluded.contains(str) || excluded.contains(str.replaceAll(',', ''))) continue;
      final val = _parseDouble(str);
      if (val != null && val > 0 && !numbers.contains(val)) {
        numbers.add(val);
      }
    }

    // Mathematical triplet resolution
    double quantity = explicitQty > 0 ? explicitQty : 0;
    double rate = 0;
    double amount = 0;

    bool foundTriplet = false;
    for (int i = 0; i < numbers.length; i++) {
      for (int j = 0; j < numbers.length; j++) {
        if (i == j) continue;
        for (int k = 0; k < numbers.length; k++) {
          if (k == i || k == j) continue;
          final n1 = numbers[i];
          final n2 = numbers[j];
          final n3 = numbers[k];
          if (n1 > 0 && n2 > 0 && n3 > 0 && ((n1 * n2 - n3).abs() < 2.0 || ((n1 * n2) / n3 > 0.98 && (n1 * n2) / n3 < 1.02))) {
            amount = n3;
            if (explicitQty > 0) {
              if ((n1 - explicitQty).abs() < 0.1) {
                quantity = n1;
                rate = n2;
              } else if ((n2 - explicitQty).abs() < 0.1) {
                quantity = n2;
                rate = n1;
              } else {
                quantity = explicitQty;
                rate = (n1 == explicitQty) ? n2 : n1;
              }
            } else {
              if (rateBeforeQty) {
                rate = n1;
                quantity = n2;
              } else {
                // Whichever matches integer/smaller is typically quantity in Nos
                if (unit == 'Nos' || unit == 'Pcs') {
                  if (n1 % 1 == 0 && n2 % 1 != 0) {
                    quantity = n1;
                    rate = n2;
                  } else if (n2 % 1 == 0 && n1 % 1 != 0) {
                    quantity = n2;
                    rate = n1;
                  } else if (n1 < n2) {
                    quantity = n1;
                    rate = n2;
                  } else {
                    quantity = n2;
                    rate = n1;
                  }
                } else {
                  if (i < j) {
                    quantity = n1;
                    rate = n2;
                  } else {
                    quantity = n2;
                    rate = n1;
                  }
                }
              }
            }

            // Check if remaining number is HSN
            if (hsn.isEmpty) {
              for (final n in numbers) {
                if (n != n1 && n != n2 && n != n3 && n >= 1000 && n <= 99999999 && n % 1 == 0) {
                  hsn = n.toInt().toString();
                  break;
                }
              }
            }

            foundTriplet = true;
            break;
          }
        }
        if (foundTriplet) break;
      }
      if (foundTriplet) break;
    }

    if (!foundTriplet) {
      if (explicitQty > 0) {
        quantity = explicitQty;
        final remaining = numbers.where((n) => (n - explicitQty).abs() > 0.1).toList();
        if (remaining.isNotEmpty) {
          rate = remaining[0];
          amount = remaining.length > 1 ? remaining[1] : (quantity * rate);
        }
      } else if (numbers.length >= 3) {
        final sorted = List<double>.from(numbers)..sort();
        final maxNum = sorted.last;
        final other1 = sorted[0];
        final other2 = sorted[1];
        if ((other1 * other2 - maxNum).abs() < 5.0 || ((other1 * other2) / maxNum > 0.95 && (other1 * other2) / maxNum < 1.05)) {
          amount = maxNum;
          if (other1 < other2 && other2 < 2000) {
            rate = other2;
            quantity = other1;
          } else {
            quantity = other2;
            rate = other1;
          }
        } else if (rateBeforeQty) {
          rate = numbers[0];
          quantity = numbers[1];
          amount = numbers[2];
        } else {
          quantity = numbers[0];
          rate = numbers[1];
          amount = numbers[2];
        }
      } else if (numbers.length == 2) {
        final n1 = numbers[0];
        final n2 = numbers[1];
        if (n1 > 500 && n1 > n2 * 3 && n2 > 0) {
          amount = n1;
          rate = n2;
          quantity = double.parse((amount / rate).toStringAsFixed(3));
        } else if (n2 > 500 && n2 > n1 * 3 && n1 > 0) {
          amount = n2;
          rate = n1;
          quantity = double.parse((amount / rate).toStringAsFixed(3));
        } else if (rateBeforeQty) {
          rate = n1;
          quantity = n2;
          amount = quantity * rate;
        } else {
          quantity = n1;
          rate = n2;
          amount = quantity * rate;
        }
      }
    }

    // If it is neither an indexed item line, nor has a triplet, nor has explicit unit with multiple numbers, discard
    if (!hasItemIndex && !foundTriplet && !(explicitQty > 0 && numbers.length >= 2)) {
      return null;
    }

    if (quantity <= 0) quantity = 1;
    if (amount <= 0 && rate > 0) amount = quantity * rate;

    // Extract clean description from front part of line
    String desc = workingLine
        .replaceAll(RegExp(r'\[\s*[0-9]{4,8}\s*\]?|\[\s*[0-9]+|\(\s*[0-9]{4,8}\s*\)?', caseSensitive: false), '')
        .replaceAll(RegExp(r'HSN\s*[:\-\s]*[0-9]+', caseSensitive: false), '')
        .replaceAll(RegExp(r'\b(?:KGS|KG|NOS|PCS)\b', caseSensitive: false), '');

    if (hsn.isNotEmpty) {
      desc = desc.replaceAll(hsn, '');
    }

    // Trim trailing numbers from description (e.g. rate/qty/amount numbers)
    desc = desc.replaceAll(RegExp(r'(?:\s+[0-9,]+(?:\.[0-9]+)?)+\s*$'), '').trim();

    if (desc.isNotEmpty && desc.length > 2) {
      return ExtractedItem(
        description: desc,
        hsn: hsn,
        materialRequired: grade,
        hrcRequirement: '',
        grade: grade,
        shape: shape,
        size: size,
        radius: radius,
        width: width,
        thickness: thickness,
        pieces: pieces,
        quantity: quantity,
        unit: unit,
        rate: rate,
        amount: amount > 0 ? amount : (quantity * rate),
      );
    }
    return null;
  }

  static double? _parseDouble(String raw) {
    try {
      final clean = raw.replaceAll(',', '').replaceAll(' ', '').trim();
      return double.tryParse(clean);
    } catch (_) {
      return null;
    }
  }
}
