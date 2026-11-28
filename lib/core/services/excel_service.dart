import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:uuid/uuid.dart';
import '../models/gymflow_models.dart';
import '../utils/billing_cycle_helper.dart';

class ExcelImportPreview {
  final List<GymMember> validMembers;
  final List<String> warnings;

  const ExcelImportPreview({
    required this.validMembers,
    required this.warnings,
  });
}

class ExcelMemberService {
  static final _uuid = Uuid();

  /// Parses .xlsx or .csv bytes into validated GymMember previews.
  static ExcelImportPreview parseBytes({
    required Uint8List bytes,
    required String fileName,
    required String gymId,
    GymPlan? defaultPlan,
  }) {
    final fallback = defaultPlan ?? GymPlan.standardDefaultFor(gymId);
    if (fileName.toLowerCase().endsWith('.csv')) {
      return _parseCsv(utf8.decode(bytes, allowMalformed: true), gymId, fallback);
    }
    return _parseXlsx(bytes, gymId, fallback);
  }

  static ExcelImportPreview _parseCsv(String csvContent, String gymId, GymPlan fallback) {
    final lines = const LineSplitter().convert(csvContent).where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) {
      return const ExcelImportPreview(validMembers: [], warnings: ['CSV file is empty.']);
    }
    final rows = lines.map((l) => l.split(',').map((c) => c.trim()).toList()).toList();
    return _rowsToMembers(rows, gymId, fallback);
  }

  static ExcelImportPreview _parseXlsx(Uint8List bytes, String gymId, GymPlan fallback) {
    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) {
      return const ExcelImportPreview(validMembers: [], warnings: ['Workbook has no sheets.']);
    }
    final firstSheet = excel.tables.values.first;
    final rows = firstSheet.rows
        .map((r) => r.map((cell) => cell?.value?.toString().trim() ?? '').toList())
        .where((r) => r.any((v) => v.isNotEmpty))
        .toList();
    return _rowsToMembers(rows, gymId, fallback);
  }

  static ExcelImportPreview _rowsToMembers(List<List<String>> rows, String gymId, GymPlan fallback) {
    if (rows.length < 2) {
      return const ExcelImportPreview(
        validMembers: [],
        warnings: ['Need a header row and at least 1 member row (Name, Phone, Plan, Fee, Joined YYYY-MM-DD).'],
      );
    }

    final valid = <GymMember>[];
    final warnings = <String>[];
    final now = DateTime.now();

    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      final name = r.isNotEmpty ? r[0] : '';
      final phone = r.length > 1 ? r[1] : '';
      final plan = r.length > 2 && r[2].isNotEmpty ? r[2] : fallback.name;
      final fee = r.length > 3 ? (double.tryParse(r[3]) ?? fallback.monthlyFee) : fallback.monthlyFee;
      final joined = r.length > 4 ? (DateTime.tryParse(r[4]) ?? now) : now;
      final statusRaw = r.length > 5 ? r[5].trim().toLowerCase() : '';
      final isDueRow = statusRaw == 'due' || statusRaw == 'pending' || statusRaw == 'unpaid';
      final monthsAgo = r.length > 6 ? (int.tryParse(r[6]) ?? 1).clamp(1, 36) : 1;

      if (name.isEmpty || phone.isEmpty) {
        warnings.add('Row ${i + 1}: Missing Name or Phone — skipped.');
        continue;
      }

      final cycle = BillingCycleHelper.resolveInitialCycle(
        joinedAt: joined,
        today: now,
        assumePaidUpToDate: !isDueRow,
        lastPaidMonthsAgo: monthsAgo,
      );

      valid.add(GymMember(
        id: 'imp-${_uuid.v4().substring(0, 8)}',
        gymId: gymId,
        memberCode: 'GF-${2000 + i}',
        fullName: name,
        phone: phone,
        whatsappOptIn: true,
        planName: plan,
        monthlyFee: fee,
        latePenalty: 0.0,
        joinedAt: joined,
        lastPaidAt: cycle.lastPaidAt,
        subscriptionEndAt: cycle.subscriptionEndAt,
        status: cycle.status,
      ));
    }

    return ExcelImportPreview(validMembers: valid, warnings: warnings);
  }

  /// Generates a ready-to-fill .xlsx template demonstrating the expected column order.
  static List<int>? buildImportTemplateXlsx({GymPlan? defaultPlan}) {
    final plan = defaultPlan ?? GymPlan.standardDefaultFor('template');
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    final sheet = excel['Members Template'];
    if (defaultSheet != null && defaultSheet != 'Members Template') {
      excel.delete(defaultSheet);
    }

    sheet.appendRow([
      TextCellValue('Name'),
      TextCellValue('Phone'),
      TextCellValue('Plan'),
      TextCellValue('Monthly Fee'),
      TextCellValue('Joined (YYYY-MM-DD)'),
      TextCellValue('Status (Paid/Due)'),
      TextCellValue('Last Paid Months Ago'),
    ]);
    sheet.appendRow([
      TextCellValue('Rahul Sharma'),
      TextCellValue('9876543210'),
      TextCellValue(plan.name),
      DoubleCellValue(plan.monthlyFee),
      TextCellValue('2025-10-15'),
      TextCellValue('Paid'),
      IntCellValue(0),
    ]);
    sheet.appendRow([
      TextCellValue('Priya Nair'),
      TextCellValue('9123456789'),
      TextCellValue(plan.name),
      DoubleCellValue(plan.monthlyFee),
      TextCellValue('2025-08-10'),
      TextCellValue('Due'),
      IntCellValue(2),
    ]);
    return excel.encode();
  }

  static List<int>? exportMembersXlsx(List<GymMember> members) {
    final excel = Excel.createExcel();
    final sheet = excel['Members'];
    sheet.appendRow([
      TextCellValue('Code'),
      TextCellValue('Full Name'),
      TextCellValue('Phone'),
      TextCellValue('Plan'),
      TextCellValue('Monthly Fee'),
      TextCellValue('Status'),
      TextCellValue('Subscription End'),
    ]);
    for (final m in members) {
      sheet.appendRow([
        TextCellValue(m.memberCode),
        TextCellValue(m.fullName),
        TextCellValue(m.phone),
        TextCellValue(m.planName),
        DoubleCellValue(m.monthlyFee),
        TextCellValue(m.status.name.toUpperCase()),
        TextCellValue(m.subscriptionEndAt.toIso8601String().split('T').first),
      ]);
    }
    return excel.encode();
  }
}
