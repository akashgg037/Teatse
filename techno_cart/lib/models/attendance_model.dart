class AttendanceModel {
  final String id;
  final String attendanceDate;
  final String attendanceDateRaw;
  final String department;
  final int? serialNo;
  final String excelEmployeeCode;
  final String excelEmployeeName;
  final String? userId;
  final String? resolvedEmployeeName;
  final String? resolvedRole;
  final String? resolvedEmployeeCode;
  final String linkStatus; // LINKED, UNRESOLVED, MANUALLY_MAPPED
  final String shift;
  final String scheduledInTime;
  final String scheduledOutTime;
  final String actualInTime;
  final String actualOutTime;
  final String workDuration;
  final String overtime;
  final String totalDuration;
  final String lateBy;
  final String earlyGoingBy;
  final int workDurationMinutes;
  final int overtimeMinutes;
  final int lateByMinutes;
  final String status;
  final String statusRaw;
  final String punchRecords;
  final bool isNewInsert;
  final bool isOverwritten;
  final int revision;

  const AttendanceModel({
    required this.id,
    required this.attendanceDate,
    required this.attendanceDateRaw,
    required this.department,
    this.serialNo,
    required this.excelEmployeeCode,
    required this.excelEmployeeName,
    this.userId,
    this.resolvedEmployeeName,
    this.resolvedRole,
    this.resolvedEmployeeCode,
    required this.linkStatus,
    required this.shift,
    required this.scheduledInTime,
    required this.scheduledOutTime,
    required this.actualInTime,
    required this.actualOutTime,
    required this.workDuration,
    required this.overtime,
    required this.totalDuration,
    required this.lateBy,
    required this.earlyGoingBy,
    required this.workDurationMinutes,
    required this.overtimeMinutes,
    required this.lateByMinutes,
    required this.status,
    this.statusRaw = '',
    required this.punchRecords,
    this.isNewInsert = true,
    this.isOverwritten = false,
    this.revision = 1,
  });

  bool get isPresent => status.toUpperCase() == 'P' || (actualInTime.isNotEmpty && actualInTime != '00:00');
  bool get isAbsent => status.toUpperCase() == 'A' && (actualInTime.isEmpty || actualInTime == '00:00');
  bool get isUnresolved => linkStatus == 'UNRESOLVED';

  String get displayCode {
    if (resolvedEmployeeCode != null && resolvedEmployeeCode!.trim().isNotEmpty) {
      return resolvedEmployeeCode!.trim();
    }
    if (excelEmployeeCode.startsWith('EMP')) {
      return excelEmployeeCode;
    }
    final numVal = int.tryParse(excelEmployeeCode);
    if (numVal != null) {
      return 'EMP${numVal.toString().padLeft(5, '0')}';
    }
    return excelEmployeeCode;
  }

  factory AttendanceModel.fromMap(Map<String, dynamic> map) {
    String? resName;
    String? resRole;
    String? resCode;
    if (map['userId'] is Map<String, dynamic>) {
      resName = map['userId']['username']?.toString();
      resRole = map['userId']['role']?.toString();
      resCode = map['userId']['employeeCode']?.toString();
    }

    return AttendanceModel(
      id: map['_id']?.toString() ?? map['id']?.toString() ?? '',
      attendanceDate: map['attendanceDate']?.toString() ?? '',
      attendanceDateRaw: map['attendanceDateRaw']?.toString() ?? '',
      department: map['department']?.toString() ?? 'DefaultDepartment',
      serialNo: map['serialNo'] is int ? map['serialNo'] : int.tryParse(map['serialNo']?.toString() ?? ''),
      excelEmployeeCode: map['employeeCode']?.toString() ?? map['excelEmployeeCode']?.toString() ?? '',
      excelEmployeeName: map['employeeName']?.toString() ?? map['excelEmployeeName']?.toString() ?? '',
      userId: map['userId'] is Map ? map['userId']['_id']?.toString() : map['userId']?.toString(),
      resolvedEmployeeName: resName,
      resolvedRole: resRole,
      resolvedEmployeeCode: resCode,
      linkStatus: map['linkStatus']?.toString() ?? 'UNRESOLVED',
      shift: map['shift']?.toString() ?? 'GS',
      scheduledInTime: map['scheduledInTime']?.toString() ?? '00:00',
      scheduledOutTime: map['scheduledOutTime']?.toString() ?? '00:00',
      actualInTime: map['actualInTime']?.toString() ?? '00:00',
      actualOutTime: map['actualOutTime']?.toString() ?? '00:00',
      workDuration: map['workDuration']?.toString() ?? '00:00',
      overtime: map['overtime']?.toString() ?? '00:00',
      totalDuration: map['totalDuration']?.toString() ?? '00:00',
      lateBy: map['lateBy']?.toString() ?? '00:00',
      earlyGoingBy: map['earlyGoingBy']?.toString() ?? '00:00',
      workDurationMinutes: int.tryParse(map['workDurationMinutes']?.toString() ?? '0') ?? 0,
      overtimeMinutes: int.tryParse(map['overtimeMinutes']?.toString() ?? '0') ?? 0,
      lateByMinutes: int.tryParse(map['lateByMinutes']?.toString() ?? '0') ?? 0,
      status: map['status']?.toString() ?? 'OTHER',
      statusRaw: map['statusRaw']?.toString() ?? '',
      punchRecords: map['punchRecords']?.toString() ?? '',
      isNewInsert: map['isNewInsert'] ?? true,
      isOverwritten: map['isOverwritten'] ?? false,
      revision: int.tryParse(map['revision']?.toString() ?? '1') ?? 1,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'attendanceDate': attendanceDate,
    'attendanceDateRaw': attendanceDateRaw,
    'department': department,
    'serialNo': serialNo,
    'excelEmployeeCode': excelEmployeeCode,
    'excelEmployeeName': excelEmployeeName,
    'userId': userId,
    'linkStatus': linkStatus,
    'shift': shift,
    'scheduledInTime': scheduledInTime,
    'scheduledOutTime': scheduledOutTime,
    'actualInTime': actualInTime,
    'actualOutTime': actualOutTime,
    'workDuration': workDuration,
    'overtime': overtime,
    'totalDuration': totalDuration,
    'lateBy': lateBy,
    'earlyGoingBy': earlyGoingBy,
    'workDurationMinutes': workDurationMinutes,
    'overtimeMinutes': overtimeMinutes,
    'lateByMinutes': lateByMinutes,
    'status': status,
    'statusRaw': statusRaw,
    'punchRecords': punchRecords,
    'isNewInsert': isNewInsert,
    'isOverwritten': isOverwritten,
    'revision': revision,
  };
}

class AttendanceKpiModel {
  final int distinctEmployees;
  final int totalRecords;
  final int presentCount;
  final int absentCount;
  final int otherCount;
  final int totalOvertimeMinutes;
  final String formattedOvertime;
  final int lateArrivalCount;
  final int unlinkedCount;

  const AttendanceKpiModel({
    required this.distinctEmployees,
    required this.totalRecords,
    required this.presentCount,
    required this.absentCount,
    required this.otherCount,
    required this.totalOvertimeMinutes,
    required this.formattedOvertime,
    required this.lateArrivalCount,
    required this.unlinkedCount,
  });

  factory AttendanceKpiModel.empty() => const AttendanceKpiModel(
    distinctEmployees: 0,
    totalRecords: 0,
    presentCount: 0,
    absentCount: 0,
    otherCount: 0,
    totalOvertimeMinutes: 0,
    formattedOvertime: '0 hrs 0 mins',
    lateArrivalCount: 0,
    unlinkedCount: 0,
  );

  factory AttendanceKpiModel.fromMap(Map<String, dynamic> map) {
    return AttendanceKpiModel(
      distinctEmployees: int.tryParse(map['distinctEmployees']?.toString() ?? '0') ?? 0,
      totalRecords: int.tryParse(map['totalRecords']?.toString() ?? '0') ?? 0,
      presentCount: int.tryParse(map['presentCount']?.toString() ?? '0') ?? 0,
      absentCount: int.tryParse(map['absentCount']?.toString() ?? '0') ?? 0,
      otherCount: int.tryParse(map['otherCount']?.toString() ?? '0') ?? 0,
      totalOvertimeMinutes: int.tryParse(map['totalOvertimeMinutes']?.toString() ?? '0') ?? 0,
      formattedOvertime: map['formattedOvertime']?.toString() ?? '0 hrs 0 mins',
      lateArrivalCount: int.tryParse(map['lateArrivalCount']?.toString() ?? '0') ?? 0,
      unlinkedCount: int.tryParse(map['unlinkedCount']?.toString() ?? '0') ?? 0,
    );
  }
}

class EmployeePayrollModel {
  final String id;
  final String month;
  final String employeeCode;
  final String employeeName;
  final String excelEmployeeCode;
  final String excelEmployeeName;
  final String? userId;
  final double basicSalary;
  final double salaryPerDay;
  final double salaryPerHour;
  final int presentDays;
  final int absentDays;
  final double earnedSalary;
  final double totalOtHours;
  final double otSalary;
  final double debit;
  final double advance;
  final double monthAdjustment;
  final double netTotalSalary;

  const EmployeePayrollModel({
    required this.id,
    required this.month,
    required this.employeeCode,
    required this.employeeName,
    this.excelEmployeeCode = '',
    this.excelEmployeeName = '',
    this.userId,
    required this.basicSalary,
    required this.salaryPerDay,
    required this.salaryPerHour,
    required this.presentDays,
    required this.absentDays,
    required this.earnedSalary,
    required this.totalOtHours,
    required this.otSalary,
    required this.debit,
    required this.advance,
    required this.monthAdjustment,
    required this.netTotalSalary,
  });

  factory EmployeePayrollModel.fromMap(Map<String, dynamic> map) {
    return EmployeePayrollModel(
      id: map['_id']?.toString() ?? map['id']?.toString() ?? '',
      month: map['month']?.toString() ?? '',
      employeeCode: map['employeeCode']?.toString() ?? '',
      employeeName: map['employeeName']?.toString() ?? '',
      excelEmployeeCode: map['excelEmployeeCode']?.toString() ?? '',
      excelEmployeeName: map['excelEmployeeName']?.toString() ?? '',
      userId: map['userId'] is Map ? map['userId']['_id']?.toString() : map['userId']?.toString(),
      basicSalary: double.tryParse(map['basicSalary']?.toString() ?? '0') ?? 0.0,
      salaryPerDay: double.tryParse(map['salaryPerDay']?.toString() ?? '0') ?? 0.0,
      salaryPerHour: double.tryParse(map['salaryPerHour']?.toString() ?? '0') ?? 0.0,
      presentDays: int.tryParse(map['presentDays']?.toString() ?? '0') ?? 0,
      absentDays: int.tryParse(map['absentDays']?.toString() ?? '0') ?? 0,
      earnedSalary: double.tryParse(map['earnedSalary']?.toString() ?? '0') ?? 0.0,
      totalOtHours: double.tryParse(map['totalOtHours']?.toString() ?? '0') ?? 0.0,
      otSalary: double.tryParse(map['otSalary']?.toString() ?? '0') ?? 0.0,
      debit: double.tryParse(map['debit']?.toString() ?? '0') ?? 0.0,
      advance: double.tryParse(map['advance']?.toString() ?? '0') ?? 0.0,
      monthAdjustment: double.tryParse(map['monthAdjustment']?.toString() ?? '0') ?? 0.0,
      netTotalSalary: double.tryParse(map['netTotalSalary']?.toString() ?? '0') ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'month': month,
    'employeeCode': employeeCode,
    'employeeName': employeeName,
    'excelEmployeeCode': excelEmployeeCode,
    'excelEmployeeName': excelEmployeeName,
    'userId': userId,
    'basicSalary': basicSalary,
    'salaryPerDay': salaryPerDay,
    'salaryPerHour': salaryPerHour,
    'presentDays': presentDays,
    'absentDays': absentDays,
    'earnedSalary': earnedSalary,
    'totalOtHours': totalOtHours,
    'otSalary': otSalary,
    'debit': debit,
    'advance': advance,
    'monthAdjustment': monthAdjustment,
    'netTotalSalary': netTotalSalary,
  };

  EmployeePayrollModel copyWith({
    String? id,
    String? month,
    String? employeeCode,
    String? employeeName,
    String? excelEmployeeCode,
    String? excelEmployeeName,
    String? userId,
    double? basicSalary,
    double? salaryPerDay,
    double? salaryPerHour,
    int? presentDays,
    int? absentDays,
    double? earnedSalary,
    double? totalOtHours,
    double? otSalary,
    double? debit,
    double? advance,
    double? monthAdjustment,
    double? netTotalSalary,
  }) {
    return EmployeePayrollModel(
      id: id ?? this.id,
      month: month ?? this.month,
      employeeCode: employeeCode ?? this.employeeCode,
      employeeName: employeeName ?? this.employeeName,
      excelEmployeeCode: excelEmployeeCode ?? this.excelEmployeeCode,
      excelEmployeeName: excelEmployeeName ?? this.excelEmployeeName,
      userId: userId ?? this.userId,
      basicSalary: basicSalary ?? this.basicSalary,
      salaryPerDay: salaryPerDay ?? this.salaryPerDay,
      salaryPerHour: salaryPerHour ?? this.salaryPerHour,
      presentDays: presentDays ?? this.presentDays,
      absentDays: absentDays ?? this.absentDays,
      earnedSalary: earnedSalary ?? this.earnedSalary,
      totalOtHours: totalOtHours ?? this.totalOtHours,
      otSalary: otSalary ?? this.otSalary,
      debit: debit ?? this.debit,
      advance: advance ?? this.advance,
      monthAdjustment: monthAdjustment ?? this.monthAdjustment,
      netTotalSalary: netTotalSalary ?? this.netTotalSalary,
    );
  }
}

