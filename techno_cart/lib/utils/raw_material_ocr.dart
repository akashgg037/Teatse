class RawMaterialOcrResult {
  final String materialName;
  final String materialGrade;
  final String shape;
  final String diameter;
  final int pieces;
  final String weight;
  final String unit;
  final String hsnCode;
  final double rate;
  final String? supplierName;
  final String? invoiceNo;
  final DateTime? invoiceDate;
  final String? category;
  final String? length;
  final String? width;
  final String? thickness;
  final String? batchNumber;
  final String? heatNumber;
  final String? mtcNumber;

  const RawMaterialOcrResult({
    required this.materialName,
    required this.materialGrade,
    required this.shape,
    required this.diameter,
    required this.pieces,
    required this.weight,
    required this.unit,
    required this.hsnCode,
    required this.rate,
    this.supplierName,
    this.invoiceNo,
    this.invoiceDate,
    this.category,
    this.length,
    this.width,
    this.thickness,
    this.batchNumber,
    this.heatNumber,
    this.mtcNumber,
  });

  Map<String, dynamic> toMap() => {
        'materialName': materialName,
        'materialGrade': materialGrade,
        'shape': shape,
        'diameter': diameter,
        'pieces': pieces,
        'weight': weight,
        'unit': unit,
        'hsnCode': hsnCode,
        'rate': rate,
        'supplierName': supplierName,
        'invoiceNo': invoiceNo,
        'invoiceDate': invoiceDate?.toIso8601String(),
        'category': category,
        'length': length,
        'width': width,
        'thickness': thickness,
        'batchNumber': batchNumber,
        'heatNumber': heatNumber,
        'mtcNumber': mtcNumber,
      };
}

class RawMaterialOcrParser {
  static List<RawMaterialOcrResult> parseInvoiceText(String text) {
    final normalized = text.replaceAll('\r', '\n');
    final supplierName = _extractSupplierName(normalized);
    final invoiceNo = _extractInvoiceNo(normalized);
    final invoiceDate = _extractInvoiceDate(normalized);

    final itemBlocks = _extractItemBlocks(normalized);
    if (itemBlocks.isEmpty) {
      return [_parseItemBlock(normalized, supplierName, invoiceNo, invoiceDate)];
    }

    return itemBlocks
        .map((block) => _parseItemBlock(block, supplierName, invoiceNo, invoiceDate))
        .toList();
  }

  static List<String> _extractItemBlocks(String text) {
    final cleaned = text.replaceAll('\r', '\n');
    final headerPattern = RegExp(r'([A-Za-z][A-Za-z\s&\-\./]*?)\s*\(\s*\d{3,}\s*\)', caseSensitive: false);
    final matches = headerPattern.allMatches(cleaned).toList();

    if (matches.length < 2) {
      final lines = cleaned.split('\n').map((line) => line.trim()).where((line) => line.isNotEmpty).toList();
      return lines.where((line) => headerPattern.hasMatch(line)).toList();
    }

    final blocks = <String>[];
    for (var i = 0; i < matches.length; i++) {
      final start = matches[i].start;
      final end = i + 1 < matches.length ? matches[i + 1].start : cleaned.length;
      final block = cleaned.substring(start, end).trim();
      if (block.isNotEmpty) {
        blocks.add(block.replaceAll('\n', ' ').trim());
      }
    }
    return blocks;
  }

  static RawMaterialOcrResult _parseItemBlock(String itemText, String? supplierName, String? invoiceNo, DateTime? invoiceDate) {
    return RawMaterialOcrResult(
      materialName: _extractMaterialName(itemText),
      materialGrade: _extractMaterialGrade(itemText),
      shape: _extractShape(itemText),
      diameter: _extractDiameter(itemText),
      pieces: _extractPieces(itemText),
      weight: _extractWeight(itemText),
      unit: _extractUnit(itemText),
      hsnCode: _extractHsn(itemText),
      rate: _extractRate(itemText),
      supplierName: supplierName,
      invoiceNo: invoiceNo,
      invoiceDate: invoiceDate,
      category: _extractCategory(itemText),
      length: _extractLength(itemText),
      width: _extractWidth(itemText),
      thickness: _extractThickness(itemText),
      batchNumber: _extractLabel(itemText, 'Batch'),
      heatNumber: _extractLabel(itemText, 'Heat'),
      mtcNumber: _extractLabel(itemText, 'MTC'),
    );
  }

  static String _extractSupplierName(String text) {
    final match = RegExp(r'Supplier\s*[:\-]\s*(.+?)(?:\n|Invoice|Date|HSN|Batch|Heat|MTC|$)', caseSensitive: false).firstMatch(text.replaceAll(RegExp(r'\r'), '\n'));
    if (match != null) {
      return match.group(1)!.trim();
    }
    return 'Unknown Supplier';
  }

  static String _extractMaterialName(String text) {
    final match = RegExp(r'([A-Za-z][A-Za-z\s]+?)\s*\((\d{4,})\)').firstMatch(text);
    if (match != null) {
      final raw = match.group(1)!.trim();
      return raw.replaceAll(RegExp(r'\bBRIGHT\b', caseSensitive: false), 'Bright').trim();
    }
    if (text.toLowerCase().contains('bright bar')) return 'Bright Bar';
    if (text.toLowerCase().contains('alloy steel')) return 'Alloy Steel Bar';
    return 'Raw Material';
  }

  static String _extractMaterialGrade(String text) {
    final patterns = [
      RegExp(r'\b(SAE\s*\d{3,4})\b', caseSensitive: false),
      RegExp(r'\b(EN\s*\d{1,2})\b', caseSensitive: false),
      RegExp(r'\b(SS\s*\d{3,4})\b', caseSensitive: false),
      RegExp(r'\b(Aluminium\s*\d{4})\b', caseSensitive: false),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        return match.group(1)!.replaceAll(RegExp(r'\s+'), ' ').trim();
      }
    }
    return 'N/A';
  }

  static String? _extractInvoiceNo(String text) {
    final match = RegExp(r'Invoice\s*No\s*[:\-]?\s*([A-Za-z0-9\-/]+)', caseSensitive: false).firstMatch(text);
    return match?.group(1)?.trim();
  }

  static DateTime? _extractInvoiceDate(String text) {
    final match = RegExp(r'Date\s*[:\-]?\s*(\d{1,2}/\d{1,2}/\d{2,4})', caseSensitive: false).firstMatch(text);
    if (match != null) {
      final parts = match.group(1)!.split('/');
      if (parts.length == 3) {
        final day = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        var year = int.tryParse(parts[2]);
        if (day != null && month != null && year != null) {
          if (year < 100) year += 2000;
          return DateTime(year, month, day);
        }
      }
    }
    return null;
  }

  static String _extractCategory(String text) {
    if (text.toLowerCase().contains('bright bar')) return 'Bright Bar';
    if (text.toLowerCase().contains('alloy steel')) return 'Alloy Steel';
    if (text.toLowerCase().contains('stainless steel') || text.toLowerCase().contains('ss')) return 'Stainless Steel';
    if (text.toLowerCase().contains('aluminium')) return 'Aluminium';
    return 'Raw Material';
  }

  static String _extractLength(String text) {
    final match = RegExp(r'(\d+(?:\.\d+)?)\s*(?:feet|ft|mm|cm|in|inch)\b', caseSensitive: false).firstMatch(text);
    if (match != null) return '${match.group(1)} ${_extractUnitSuffix(match.group(0)!)}';
    return '';
  }

  static String _extractWidth(String text) {
    final match = RegExp(r'width\s*[:\-]?\s*(\d+(?:\.\d+)?)(?:\s*(mm|cm|in|inch|feet|ft))?', caseSensitive: false).firstMatch(text);
    if (match != null) return '${match.group(1)} ${match.group(2) ?? 'mm'}';
    return '';
  }

  static String _extractThickness(String text) {
    final match = RegExp(r'thickness\s*[:\-]?\s*(\d+(?:\.\d+)?)(?:\s*(mm|cm|in|inch|feet|ft))?', caseSensitive: false).firstMatch(text);
    if (match != null) return '${match.group(1)} ${match.group(2) ?? 'mm'}';
    return '';
  }

  static String _extractUnitSuffix(String text) {
    final match = RegExp(r'(mm|cm|in|inch|feet|ft)\b', caseSensitive: false).firstMatch(text);
    return match?.group(1)?.toLowerCase() ?? 'mm';
  }

  static String _extractShape(String text) {
    if (text.toLowerCase().contains('round') || text.contains('Ø')) return 'Round';
    if (text.toLowerCase().contains('square')) return 'Square';
    if (text.toLowerCase().contains('flat')) return 'Flat';
    if (text.toLowerCase().contains('hex')) return 'Hex';
    if (text.toLowerCase().contains('pipe')) return 'Pipe';
    return 'Round';
  }

  static String _extractDiameter(String text) {
    final match = RegExp(r'(\d+(?:\.\d+)?)\s*(?:Ø|ø|mm)\b', caseSensitive: false).firstMatch(text);
    if (match != null) return '${match.group(1)} mm';
    final fallback = RegExp(r'(\d+(?:\.\d+)?)\s*Ø', caseSensitive: false).firstMatch(text);
    if (fallback != null) return '${fallback.group(1)} mm';
    return 'N/A';
  }

  static int _extractPieces(String text) {
    final match = RegExp(r'(\d+)\s*Nos', caseSensitive: false).firstMatch(text);
    if (match != null) return int.parse(match.group(1)!);
    return 0;
  }

  static String _extractWeight(String text) {
    final match = RegExp(r'(\d+(?:\.\d+)?)\s*(?:KGS|KG|Kg|kg)', caseSensitive: false).firstMatch(text);
    if (match != null) return '${match.group(1)} Kg';
    return '0 Kg';
  }

  static String _extractUnit(String text) {
    if (text.toLowerCase().contains('kgs') || text.toLowerCase().contains('kg')) return 'Kg';
    if (text.toLowerCase().contains('nos')) return 'Nos';
    if (text.toLowerCase().contains('meter')) return 'Meter';
    if (text.toLowerCase().contains('feet')) return 'Feet';
    return 'Kg';
  }

  static String _extractHsn(String text) {
    final labeled = RegExp(r'HSN\s*[:\-]?\s*(\d{4,8})', caseSensitive: false).firstMatch(text);
    if (labeled != null) return labeled.group(1)!;
    final match = RegExp(r'\b(\d{4,8})\b').firstMatch(text);
    if (match != null) return match.group(1)!;
    return '';
  }

  static double _extractRate(String text) {
    final match = RegExp(r'Rate\s*[:=]?\s*(\d+(?:\.\d+)?)', caseSensitive: false).firstMatch(text);
    if (match != null) return double.parse(match.group(1)!);

    final numbers = RegExp(r'(\d+(?:\.\d+)?)').allMatches(text).map((m) => m.group(1)!).toList();
    if (numbers.isEmpty) return 0;
    if (numbers.length >= 2) {
      return double.tryParse(numbers[numbers.length - 2]) ?? double.parse(numbers.last);
    }
    return double.parse(numbers.last);
  }

  static String? _extractLabel(String text, String label) {
    final match = RegExp('${RegExp.escape(label)}\\s*[:=]\\s*([^\\s]+)', caseSensitive: false).firstMatch(text);
    if (match != null) return match.group(1)?.trim();
    return null;
  }
}
