class EmployeeModel {
  final String employeeId;
  final String employeeCode;
  final String name;
  final String mobile;
  final String? email;
  final String role;       // admin | manager | operator | other
  final DateTime joiningDate;
  final bool isActive;
  final String? pin;

  const EmployeeModel({
    required this.employeeId,
    this.employeeCode = '',
    required this.name,
    required this.mobile,
    this.email,
    required this.role,
    required this.joiningDate,
    this.isActive = true,
    this.pin,
  });

  static const List<String> roles = [
    'admin',
    'manager',
    'programmer',
    'quality',
    'operator',
  ];

  String get roleLabel {
    switch (role.toLowerCase()) {
      case 'admin':
        return 'Admin';
      case 'manager':
        return 'Manager';
      case 'programmer':
      case 'programer':
        return 'Programmer';
      case 'quality':
        return 'Quality';
      case 'operator':
        return 'Operator';
      default:
        return 'Operator';
    }
  }

  /// Clean Employee ID for display (never exposes raw 24-character MongoDB ObjectIDs)
  String get displayCode {
    if (employeeCode.isNotEmpty && !RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(employeeCode)) {
      return employeeCode;
    }
    if (employeeId.isNotEmpty && !RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(employeeId)) {
      return employeeId;
    }
    final suffix = employeeId.length >= 5 ? employeeId.substring(employeeId.length - 5).toUpperCase() : '00001';
    return 'EMP$suffix';
  }

  factory EmployeeModel.fromMap(Map<String, dynamic> m) {
    final idStr = m['employeeId']?.toString() ?? m['_id']?.toString() ?? '';
    String codeStr = m['employeeCode']?.toString() ?? '';

    if (codeStr.isEmpty || RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(codeStr)) {
      if (idStr.isNotEmpty && !RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(idStr)) {
        codeStr = idStr;
      } else {
        final suffix = idStr.length >= 5 ? idStr.substring(idStr.length - 5).toUpperCase() : '00001';
        codeStr = 'EMP$suffix';
      }
    }

    return EmployeeModel(
      employeeId: idStr,
      employeeCode: codeStr,
      name: m['name'] ?? '',
      mobile: m['mobile'] ?? '',
      email: m['email'],
      role: m['role'] ?? 'operator',
      joiningDate: DateTime.tryParse(m['joiningDate'] ?? '') ?? DateTime.now(),
      isActive: m['isActive'] ?? true,
      pin: m['pin'],
    );
  }

  Map<String, dynamic> toMap() => {
        'employeeId': employeeId,
        'employeeCode': employeeCode,
        'name': name,
        'mobile': mobile,
        'email': email,
        'role': role,
        'joiningDate': joiningDate.toIso8601String(),
        'isActive': isActive,
        'pin': pin,
      };

  EmployeeModel copyWith({
    String? employeeCode,
    String? name,
    String? mobile,
    String? email,
    String? role,
    DateTime? joiningDate,
    bool? isActive,
    String? pin,
  }) =>
      EmployeeModel(
        employeeId: employeeId,
        employeeCode: employeeCode ?? this.employeeCode,
        name: name ?? this.name,
        mobile: mobile ?? this.mobile,
        email: email ?? this.email,
        role: role ?? this.role,
        joiningDate: joiningDate ?? this.joiningDate,
        isActive: isActive ?? this.isActive,
        pin: pin ?? this.pin,
      );
}

