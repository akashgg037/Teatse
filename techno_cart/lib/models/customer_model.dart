class CustomerDocumentModel {
  final String name;
  final String url;

  const CustomerDocumentModel({required this.name, required this.url});

  factory CustomerDocumentModel.fromMap(Map<String, dynamic> m) => CustomerDocumentModel(
        name: m['name'] ?? '',
        url: m['url'] ?? '',
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'url': url,
      };
}

class CustomerComponentModel {
  final String name;
  final List<String> photos;
  final String photo;
  final List<CustomerDocumentModel> documents;

  const CustomerComponentModel({
    required this.name,
    this.photos = const [],
    this.photo = '',
    this.documents = const [],
  });

  factory CustomerComponentModel.fromMap(Map<String, dynamic> m) {
    final parsedPhotos = (m['photos'] as List? ?? []).map((p) => p.toString()).toList();
    final legacyPhoto = m['photo'] ?? '';
    return CustomerComponentModel(
      name: m['name'] ?? '',
      photos: parsedPhotos,
      photo: legacyPhoto.toString().isNotEmpty 
          ? legacyPhoto.toString() 
          : (parsedPhotos.isNotEmpty ? parsedPhotos.first : ''),
      documents: (m['documents'] as List? ?? [])
          .map((d) => CustomerDocumentModel.fromMap(Map<String, dynamic>.from(d)))
          .toList(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'photos': photos,
        'photo': photo.isNotEmpty ? photo : (photos.isNotEmpty ? photos.first : ''),
        'documents': documents.map((d) => d.toMap()).toList(),
      };
}

class CustomerProductModel {
  final String name;
  final List<CustomerComponentModel> components;

  const CustomerProductModel({
    required this.name,
    this.components = const [],
  });

  factory CustomerProductModel.fromMap(Map<String, dynamic> m) => CustomerProductModel(
        name: m['name'] ?? '',
        components: (m['components'] as List? ?? [])
            .map((c) => CustomerComponentModel.fromMap(Map<String, dynamic>.from(c)))
            .toList(),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'components': components.map((c) => c.toMap()).toList(),
      };
}

class CustomerModel {
  final String customerId;
  final String name;
  final String? contactPerson;
  final String mobile;
  final String? email;
  final String? address;
  final String? gstNumber;
  final String? panNumber;
  final String? bankName;
  final String? bankAccountNo;
  final String? bankIfsc;
  final String? bankBranch;
  final String? bankAccountType;
  final DateTime createdAt;
  final List<CustomerProductModel> products;
  final String type;

  const CustomerModel({
    required this.customerId,
    required this.name,
    this.contactPerson,
    required this.mobile,
    this.email,
    this.address,
    this.gstNumber,
    this.panNumber,
    this.bankName,
    this.bankAccountNo,
    this.bankIfsc,
    this.bankBranch,
    this.bankAccountType,
    required this.createdAt,
    this.products = const [],
    this.type = 'Customer',
  });

  factory CustomerModel.fromMap(Map<String, dynamic> m) => CustomerModel(
        customerId: (m['code'] != null && m['code'].toString().isNotEmpty)
            ? m['code'].toString()
            : (m['_id'] != null && m['_id'].toString().isNotEmpty ? m['_id'].toString() : m['customerId'] ?? ''),
        name: m['name'] ?? '',
        contactPerson: m['contactPerson'],
        mobile: m['phone'] ?? m['mobile'] ?? '',
        email: m['email'],
        address: m['address'],
        gstNumber: m['gstin'] ?? m['gstNumber'],
        panNumber: m['panNumber'],
        bankName: m['bankName'],
        bankAccountNo: m['bankAccountNo'],
        bankIfsc: m['bankIfsc'],
        bankBranch: m['bankBranch'],
        bankAccountType: m['bankAccountType'],
        createdAt: DateTime.tryParse(m['createdAt'] ?? '') ?? DateTime.now(),
        type: m['type']?.toString() ?? 'Customer',
        products: (m['products'] as List? ?? [])
            .map((p) => CustomerProductModel.fromMap(Map<String, dynamic>.from(p)))
            .toList(),
      );

  Map<String, dynamic> toMap() => {
        'customerId': customerId,
        'name': name,
        'contactPerson': contactPerson,
        'mobile': mobile,
        'email': email,
        'address': address,
        'gstNumber': gstNumber,
        'panNumber': panNumber,
        'bankName': bankName,
        'bankAccountNo': bankAccountNo,
        'bankIfsc': bankIfsc,
        'bankBranch': bankBranch,
        'bankAccountType': bankAccountType,
        'createdAt': createdAt.toIso8601String(),
        'type': type,
        'products': products.map((p) => p.toMap()).toList(),
      };

  CustomerModel copyWith({
    String? name,
    String? contactPerson,
    String? mobile,
    String? email,
    String? address,
    String? gstNumber,
    String? panNumber,
    String? bankName,
    String? bankAccountNo,
    String? bankIfsc,
    String? bankBranch,
    String? bankAccountType,
    List<CustomerProductModel>? products,
    String? type,
  }) =>
      CustomerModel(
        customerId: customerId,
        name: name ?? this.name,
        contactPerson: contactPerson ?? this.contactPerson,
        mobile: mobile ?? this.mobile,
        email: email ?? this.email,
        address: address ?? this.address,
        gstNumber: gstNumber ?? this.gstNumber,
        panNumber: panNumber ?? this.panNumber,
        bankName: bankName ?? this.bankName,
        bankAccountNo: bankAccountNo ?? this.bankAccountNo,
        bankIfsc: bankIfsc ?? this.bankIfsc,
        bankBranch: bankBranch ?? this.bankBranch,
        bankAccountType: bankAccountType ?? this.bankAccountType,
        createdAt: createdAt,
        products: products ?? this.products,
        type: type ?? this.type,
      );
}
