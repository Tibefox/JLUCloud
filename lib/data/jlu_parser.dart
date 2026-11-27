import 'dart:convert';

import '../models/models.dart';
import '../services/gpa.dart';

/// 把教务接口返回的 JSON 文本解析为模型。
class JluParser {
  const JluParser._();

  static List<Map<String, dynamic>> _rows(String text, String key) {
    final json = jsonDecode(text) as Map<String, dynamic>;
    final datas = json['datas'];
    if (datas is! Map<String, dynamic>) return [];
    final node = datas[key];
    if (node is! Map<String, dynamic>) return [];
    final rows = node['rows'];
    if (rows is! List) return [];
    return rows.whereType<Map<String, dynamic>>().toList();
  }

  static List<Grade> grades(String text) {
    return _rows(text, 'xscjcx').map(_toGrade).whereType<Grade>().toList();
  }

  static List<ScheduleItem> schedule(String text) {
    return _rows(
      text,
      'cxxszhxqkb',
    ).map(_toSchedule).whereType<ScheduleItem>().toList();
  }

  static List<Exam> exams(String text) {
    return _rows(text, 'cxxsksap').map(_toExam).whereType<Exam>().toList();
  }

  static List<Semester> semesters(String text) {
    final out = <Semester>[];
    for (final r in _rows(text, 'dqxnxq')) {
      final dm = (r['DM'] as String?) ?? (r['XNXQDM'] as String?);
      final mc = (r['MC'] as String?) ?? (r['XNXQDM_DISPLAY'] as String?);
      if (dm != null) out.add(Semester(dm, mc ?? dm));
    }
    return out;
  }

  /// 节次 -> 时刻，来自 jc.do。
  static Map<int, String> sectionTimes(String text) {
    final out = <int, String>{};
    for (final r in _rows(text, 'jc')) {
      final dm = _num(r['DM'])?.toInt();
      final ks = r['KSSJ'] as String?;
      final js = r['JSSJ'] as String?;
      if (dm != null && ks != null && js != null) {
        out[dm] = '$ks-$js';
      }
    }
    return out;
  }

  static int currentWeek(String text) {
    final rows = _rows(text, 'dqzc');
    if (rows.isEmpty) return 1;
    return _num(rows.first['ZC'])?.toInt() ?? 1;
  }

  static String studentName(String text) {
    final rows = _rows(text, 'cxxsjbxx');
    if (rows.isEmpty) return '';
    return (rows.first['XM'] as String?) ?? '';
  }

  static Grade? _toGrade(Map<String, dynamic> r) {
    final name = (r['KCM'] as String?) ?? (r['XSKCM'] as String?);
    final credit = _num(r['XF']);
    if (name == null || credit == null || credit <= 0) return null;
    final score = _num(r['ZCJ']) ?? _convertedScore(r['XSZCJMC']);
    final gpa = _num(r['XFJD']) ?? (score == null ? null : gradePoint(score));
    final semesterId = (r['XNXQDM'] as String?) ?? '';
    return Grade(
      courseName: name,
      score: score ?? 0,
      credit: credit,
      kind: _kind(r['KCXZDM_DISPLAY']),
      nature: _nature(r['CXCKDM_DISPLAY']),
      semesterId: semesterId,
      semesterLabel: (r['XNXQDM_DISPLAY'] as String?) ?? semesterId,
      gpaOverride: gpa,
    );
  }

  static ScheduleItem? _toSchedule(Map<String, dynamic> r) {
    final name = (r['KCM'] as String?) ?? (r['XSKCM'] as String?);
    final weekday = _num(r['SKXQ'])?.toInt();
    final start = _num(r['KSJC'])?.toInt();
    final end = _num(r['JSJC'])?.toInt();
    if (name == null ||
        weekday == null ||
        start == null ||
        end == null ||
        weekday < 1 ||
        weekday > 7) {
      return null;
    }
    final loc = [
      r['JXLDM_DISPLAY'],
      r['JASMC'],
    ].where((x) => x != null && x.toString().isNotEmpty).join(' ');
    return ScheduleItem(
      courseName: name,
      teacher: (r['SKJS'] as String?) ?? '',
      location: loc,
      weekday: weekday,
      startSection: start,
      endSection: end,
      weeks: (r['ZCMC'] as String?) ?? '',
      kind: _scheduleKind(r['KCXZDM_DISPLAY'] ?? r['KCXZ_DISPLAY']),
    );
  }

  static Exam? _toExam(Map<String, dynamic> r) {
    final name = (r['KCM'] as String?) ?? (r['KSM'] as String?);
    if (name == null) return null;
    final dateStr = (r['KSRQ'] as String?) ?? (r['KSSJ'] as String?);
    final date = DateTime.tryParse('$dateStr'.replaceFirst(' ', 'T'));
    return Exam(
      courseName: name,
      date: date ?? DateTime.now(),
      time: (r['KSSJMS'] as String?) ?? (r['KSAP'] as String?) ?? '',
      location: _firstText(r, const [
        'KSDD_DISPLAY',
        'KSDD',
        'KSCMC_DISPLAY',
        'KSCMC',
        'KCMC_DISPLAY',
        'KCDMC',
        'JASMC',
      ]),
      seat: (r['ZWH_DISPLAY'] as String?) ?? (r['ZWH'] as String?) ?? '',
    );
  }

  static CourseKind _kind(String? d) {
    if (d == null) return CourseKind.compulsory;
    if (d.contains('限选')) return CourseKind.limitedElective;
    if (d.contains('选修')) return CourseKind.elective;
    return CourseKind.compulsory;
  }

  static String _firstText(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static CourseKind? _scheduleKind(Object? value) {
    final d = value?.toString();
    if (d == null || d.trim().isEmpty) return null;
    return _kind(d);
  }

  static CourseNature _nature(String? d) => (d != null && d.contains('重修'))
      ? CourseNature.retake
      : CourseNature.first;

  static double? _num(Object? v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    return double.tryParse(s);
  }

  static double? _convertedScore(Object? d) {
    const map = <String, double>{
      '优秀': 95,
      '良好': 85,
      '中等': 75,
      '及格': 65,
      '不及格': 55,
    };
    return map[d.toString().trim()];
  }
}
