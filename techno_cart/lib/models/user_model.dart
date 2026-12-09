class UserModel {
  final String id;
  final String name;
  final String email;
  final String employeeId;
  final String role;
  final String? employeeCode;
  final String? pin;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.employeeId,
    required this.role,
    this.employeeCode,
    this.pin,
  });

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map["id"] ?? "",
      name: map["name"] ?? "",
      email: map["email"] ?? "",
      employeeId: map["employeeId"] ?? map["employeeCode"] ?? "",
      role: map["role"] ?? "",
      employeeCode: map["employeeCode"],
      pin: map["pin"],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      "id": id,
      "name": name,
      "email": email,
      "employeeId": employeeId,
      "role": role,
      "employeeCode": employeeCode,
      "pin": pin,
    };
  }
}
