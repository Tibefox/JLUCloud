import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/grade_calculator.dart';
import '../services/session_store.dart';
import 'data_source.dart';

/// 全局数据控制器：负责从数据源加载数据，并暴露给各页面。
class AppController extends ChangeNotifier {
  AppController(this._source);

  JluDataSource _source;

  bool loading = true;
  String? error;
  bool syncing = false;
  bool _hasRealData = false;

  List<Semester> semesters = [];
  Semester? currentSemester;
  List<Grade> grades = [];
  String studentName = '';
  final Map<String, List<ScheduleItem>> _scheduleBySemester = {};
  final Map<String, List<Exam>> _examsBySemester = {};
  Map<int, String> sectionTimes = {}; // 第N节 -> "HH:mm-HH:mm"
  Map<String, CourseMemo> courseMemos = {};
  int _weekOverride = 1;
  DateTime? lastRefreshTime;

  // 每学期第一周的星期一（用户提供），用于计算当前周次
  static const Map<String, String> semesterStartDates = {
    '2024-2025-1': '2024-08-26',
    '2024-2025-2': '2025-02-24',
    '2025-2026-1': '2025-08-25',
    '2025-2026-2': '2026-03-09',
    '2026-2027-1': '2026-09-07',
    '2026-2027-2': '2027-03-01',
  };

  /// 当前周次：优先按学期开学日计算；未在表内则用 dqzc 的值。
  int get currentWeek {
    final sem = currentSemester;
    if (sem == null) return _weekOverride;
    final startStr = customStarts[sem.id] ?? semesterStartDates[sem.id];
    if (startStr == null) return _weekOverride;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime.parse(startStr);
    final startDate = DateTime(start.year, start.month, start.day);
    final diff = today.difference(startDate).inDays;
    final w = (diff / 7).floor() + 1;
    if (w < 1) return 0; // 开学前
    return w > 25 ? 25 : w;
  }

  /// 某节课是否在 [date] 当天实际上课（按本学期首日推算，精确到日）。
  bool occursOn(ScheduleItem it, DateTime date) {
    final sem = currentSemester;
    if (sem == null) return false;
    final startStr = customStarts[sem.id] ?? semesterStartDates[sem.id];
    if (startStr == null) return false;
    final d = DateTime(date.year, date.month, date.day);
    final start = DateTime.parse(startStr);
    final startDate = DateTime(start.year, start.month, start.day);
    if (it.weekday != d.weekday) return false;
    final diff = d.difference(startDate).inDays;
    final week = (diff / 7).floor() + 1;
    if (week < 1) return false;
    if (!inWeek(it, week)) return false;
    final occ = startDate.add(
      Duration(days: (week - 1) * 7 + (it.weekday - 1)),
    );
    return occ == d;
  }

  /// 判断某节课是否在某周内（周次字符串解析）。
  bool inWeek(ScheduleItem it, int week) {
    if (week < 1) return false;
    final s = it.weeks.trim();
    if (s.isEmpty) return true;
    for (final part in s.split(',')) {
      final m = RegExp(r'(\d+)-(\d+)').firstMatch(part);
      if (m != null) {
        if (week >= int.parse(m.group(1)!) && week <= int.parse(m.group(2)!)) {
          return true;
        }
      } else {
        final single = RegExp(r'(\d+)').firstMatch(part);
        if (single != null && int.parse(single.group(1)!) == week) return true;
      }
    }
    return false;
  }

  void setSectionTimes(Map<int, String> map) {
    sectionTimes = map;
    notifyListeners();
  }

  void setCurrentWeek(int week) {
    _weekOverride = week;
    notifyListeners();
  }

  void setSyncing(bool v) {
    syncing = v;
    notifyListeners();
  }

  /// 当前学期第一周星期一日期（可被用户自定义覆盖）。
  DateTime? firstWeekDate() {
    final sem = currentSemester;
    if (sem == null) return null;
    final str = customStarts[sem.id] ?? semesterStartDates[sem.id];
    return str == null ? null : DateTime.parse(str);
  }

  /// 设置某学期第一周日期并持久化。
  Future<void> setFirstWeekDate(String semesterId, DateTime date) async {
    customStarts[semesterId] =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('jlu_first_weeks', jsonEncode(customStarts));
    } catch (_) {}
    notifyListeners();
  }

  Map<String, String> customStarts = {};

  Future<void> _loadCustomStarts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('jlu_first_weeks');
      if (raw != null) {
        customStarts = (jsonDecode(raw) as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, v as String),
        );
      }
    } catch (_) {}
  }

  Future<void> _loadThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('jlu_theme_mode');
      themeMode = switch (raw) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode = m;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = switch (m) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };
      await prefs.setString('jlu_theme_mode', name);
    } catch (_) {}
  }

  Future<void> _loadShowStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      showStats = prefs.getBool('jlu_show_stats') ?? false;
    } catch (_) {}
  }

  Future<void> setShowStats(bool v) async {
    showStats = v;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('jlu_show_stats', v);
    } catch (_) {}
  }

  int _weekCount(String weeks) {
    int c = 0;
    for (final part in weeks.split(',')) {
      final m = RegExp(r'(\d+)-(\d+)').firstMatch(part);
      if (m != null) {
        c += int.parse(m.group(2)!) - int.parse(m.group(1)!) + 1;
      } else {
        final s = RegExp(r'(\d+)').firstMatch(part);
        if (s != null) c += 1;
      }
    }
    return c;
  }

  List<int> _parsedWeeks(String weeks) {
    final out = <int>[];
    for (final part in weeks.split(',')) {
      final m = RegExp(r'(\d+)-(\d+)').firstMatch(part);
      if (m != null) {
        for (var w = int.parse(m.group(1)!); w <= int.parse(m.group(2)!); w++) {
          out.add(w);
        }
      } else {
        final s = RegExp(r'(\d+)').firstMatch(part);
        if (s != null) out.add(int.parse(s.group(1)!));
      }
    }
    return out;
  }

  /// 本学期总大节数：一次连续课程记为一节课。
  int get totalSemesterClasses {
    var total = 0;
    for (final it in schedule) {
      total += _weekCount(it.weeks);
    }
    return total;
  }

  /// 本学期已上完的节数（按第一周一日期推算，开学前=0）。
  int get completedSemesterClasses {
    final start = firstWeekDate();
    if (start == null) return 0;
    final today = DateTime.now();
    var done = 0;
    for (final it in schedule) {
      for (final w in _parsedWeeks(it.weeks)) {
        final occ = start.add(Duration(days: (w - 1) * 7 + (it.weekday - 1)));
        if (!occ.isAfter(today)) done++;
      }
    }
    return done;
  }

  /// 本学期总小节数，用于计算进度百分比。
  int get totalSemesterSections =>
      schedule.fold(0, (total, it) => total + _weekCount(it.weeks) * it.span);

  /// 本学期已完成小节数，用于计算进度百分比。
  int get completedSemesterSections {
    final start = firstWeekDate();
    if (start == null) return 0;
    final today = DateTime.now();
    var done = 0;
    for (final it in schedule) {
      for (final w in _parsedWeeks(it.weeks)) {
        final occ = start.add(Duration(days: (w - 1) * 7 + (it.weekday - 1)));
        if (!occ.isAfter(today)) done += it.span;
      }
    }
    return done;
  }

  List<ScheduleItem> get schedule =>
      _scheduleBySemester[currentSemester?.id] ?? [];
  List<Exam> get exams => _examsBySemester[currentSemester?.id] ?? [];
  Map<String, List<ScheduleItem>> get savedSchedules =>
      Map.unmodifiable(_scheduleBySemester);
  Map<String, List<Exam>> get savedExams => Map.unmodifiable(_examsBySemester);
  Map<String, List<ScheduleItem>> get scheduleBySemester => _scheduleBySemester;
  Map<String, List<Exam>> get examsBySemester => _examsBySemester;

  int tabIndex = 0;
  ThemeMode themeMode = ThemeMode.system;
  bool showStats = false;

  Future<void> init() async {
    await _loadCustomStarts();
    await _loadThemeMode();
    await _loadShowStats();
    loading = true;
    error = null;
    notifyListeners();
    try {
      if (await _loadPersisted()) {
        loading = false;
        notifyListeners();
        return;
      }
      // 无持久化真实数据时保持空，不加载示例数据（避免未登录显示假数）。
    } catch (e) {
      error = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  /// 切换到新的数据源（如真实远程数据源）并重新加载。
  void setDataSource(JluDataSource source) {
    _source = source;
    init();
  }

  /// 一次性写入全部真实数据（成绩 + 所有学期 + 各学期课表/考试）。
  void applyAllRealData({
    required List<Grade> grades,
    required List<Semester> allSemesters,
    required Semester current,
    Map<String, List<ScheduleItem>>? scheduleBySemester,
    Map<String, List<Exam>>? examsBySemester,
  }) {
    _hasRealData = true;
    this.grades = grades;
    semesters = allSemesters;
    currentSemester = current;
    if (scheduleBySemester != null) {
      final copy = <String, List<ScheduleItem>>{};
      scheduleBySemester.forEach((k, v) => copy[k] = List.of(v));
      _scheduleBySemester
        ..clear()
        ..addAll(copy);
    }
    if (examsBySemester != null) {
      final copy = <String, List<Exam>>{};
      examsBySemester.forEach((k, v) => copy[k] = List.of(v));
      _examsBySemester
        ..clear()
        ..addAll(copy);
    }
    loading = false;
    error = null;
    lastRefreshTime = DateTime.now();
    notifyListeners();
    _persistData();
  }

  /// 记录某个学期的真实课表（可能是取数时逐个学期的结果）。
  void setSemesterSchedule(String semesterId, List<ScheduleItem> list) {
    _scheduleBySemester[semesterId] = list;
    notifyListeners();
  }

  String _noteKey(String courseName) =>
      '$studentName|${currentSemester?.id ?? ''}|$courseName';

  CourseMemo memoFor(String courseName) =>
      courseMemos[_noteKey(courseName)] ?? const CourseMemo();

  String noteFor(String courseName) => memoFor(courseName).text;

  Future<void> setCourseMemo(String courseName, CourseMemo memo) async {
    final key = _noteKey(courseName);
    if (memo.isEmpty) {
      courseMemos.remove(key);
    } else {
      courseMemos[key] = memo;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'jlu_course_memos',
      jsonEncode(courseMemos.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }

  void setSemesterExams(String semesterId, List<Exam> list) {
    _examsBySemester[semesterId] = list;
    notifyListeners();
  }

  void setStudentName(String name) {
    studentName = name;
    notifyListeners();
  }

  /// 把已取到的真实数据存到本地，下次打开直接显示。
  Future<void> _persistData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'jlu_data',
        jsonEncode({
          'g': grades.map((g) => g.toJson()).toList(),
          'sem': semesters.map((s) => s.toJson()).toList(),
          'cur': currentSemester?.id ?? '',
          'name': studentName,
          'ref': lastRefreshTime?.millisecondsSinceEpoch,
          'schMap': {
            for (final e in _scheduleBySemester.entries)
              e.key: e.value.map((s) => s.toJson()).toList(),
          },
          'exMap': {
            for (final e in _examsBySemester.entries)
              e.key: e.value.map((s) => s.toJson()).toList(),
          },
        }),
      );
    } catch (_) {}
  }

  Future<bool> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('jlu_data');
      final memos = prefs.getString('jlu_course_memos');
      if (memos != null) {
        courseMemos = (jsonDecode(memos) as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, CourseMemo.fromJson(v as Map<String, dynamic>)),
        );
      } else {
        final legacy = prefs.getString('jlu_course_notes');
        if (legacy != null) {
          courseMemos = (jsonDecode(legacy) as Map<String, dynamic>).map(
            (k, v) => MapEntry(k, CourseMemo(text: v.toString())),
          );
          await prefs.remove('jlu_course_notes');
          await prefs.setString(
            'jlu_course_memos',
            jsonEncode(courseMemos.map((k, v) => MapEntry(k, v.toJson()))),
          );
        }
      }
      if (raw == null) return false;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      grades = [
        for (final x in (j['g'] as List? ?? []))
          Grade.fromJson(x as Map<String, dynamic>),
      ];
      studentName = (j['name'] as String?) ?? '';
      final refreshMillis = (j['ref'] as num?)?.toInt();
      lastRefreshTime = refreshMillis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(refreshMillis);
      semesters = [
        for (final x in (j['sem'] as List? ?? []))
          Semester.fromJson(x as Map<String, dynamic>),
      ];
      final schMap = (j['schMap'] as Map<String, dynamic>?) ?? {};
      schMap.forEach((key, value) {
        _scheduleBySemester[key] = [
          for (final x in (value as List))
            ScheduleItem.fromJson(x as Map<String, dynamic>),
        ];
      });
      final exMap = (j['exMap'] as Map<String, dynamic>?) ?? {};
      exMap.forEach((key, value) {
        _examsBySemester[key] = [
          for (final x in (value as List))
            Exam.fromJson(x as Map<String, dynamic>),
        ];
      });
      final curId = j['cur'] as String? ?? '';
      Semester? cur;
      for (final s in semesters) {
        if (s.id == curId) {
          cur = s;
          break;
        }
      }
      currentSemester = cur;
      currentSemester ??= semesters.isEmpty ? null : semesters.first;
      return true;
    } catch (_) {
      return false;
    }
  }

  void selectTab(int i) {
    if (tabIndex == i) return;
    tabIndex = i;
    notifyListeners();
  }

  Future<void> selectSemester(Semester s) async {
    if (currentSemester?.id == s.id) return;
    currentSemester = s;
    notifyListeners();
    if (_hasRealData) {
      // 真实模式：没缓存的学期课表/考试就置空，避免回退到示例数据。
      _scheduleBySemester.putIfAbsent(s.id, () => []);
      _examsBySemester.putIfAbsent(s.id, () => []);
      notifyListeners();
      return;
    }
    // 若该学期课表/考试还没缓存，则尝试从数据源取（demo 或远程）。
    if (!_scheduleBySemester.containsKey(s.id) ||
        !_examsBySemester.containsKey(s.id)) {
      try {
        final sch = await _source.loadSchedule(s.id);
        _scheduleBySemester[s.id] = sch;
        _examsBySemester[s.id] = await _source.loadExams(s.id);
        notifyListeners();
      } catch (_) {}
    }
  }

  // --------------- 计算层面 ---------------
  /// 计算用成绩：同科目若有重修，取最高一次。
  List<Grade> get effectiveGrades => GradeCalculator.effective(grades);

  AverageResult get overall => GradeCalculator.summarize(effectiveGrades);

  double get earnedCredits => GradeCalculator.earnedCredits(effectiveGrades);

  int get failedCount => GradeCalculator.failedCount(effectiveGrades);

  List<Exam> get upcomingExams =>
      exams.where((e) => !e.finished).toList()
        ..sort((a, b) => a.date.compareTo(b.date));

  List<Grade> get gradesBySemester {
    final map = <String, List<Grade>>{};
    for (final g in effectiveGrades) {
      map.putIfAbsent(g.semesterId, () => []).add(g);
    }
    // 按学期 id 排序（id 形如 2024-2025-1）
    final keys = map.keys.toList()..sort();
    return [for (final k in keys) ...map[k]!];
  }

  List<Grade> gradesForSemester(String semesterId) =>
      grades.where((g) => g.semesterId == semesterId).toList();

  /// 退出登录：清空所有真实数据，回到未登录状态。
  void clearRealData() {
    _hasRealData = false;
    grades = [];
    semesters = [];
    currentSemester = null;
    studentName = '';
    lastRefreshTime = null;
    _scheduleBySemester.clear();
    _examsBySemester.clear();
    sectionTimes = {};
    loading = false;
    error = null;
    notifyListeners();
  }

  /// 直接退出登录：清除本地会话与数据（不依赖 WebView）。
  Future<void> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('jlu_data');
      await SessionStore.clearCookies();
    } catch (_) {}
    clearRealData();
  }
}
