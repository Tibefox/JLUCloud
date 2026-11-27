import '../services/gpa.dart';

/// 成绩/计算的课程筛选模式（下拉）。
enum GradeFilter {
  all('全部', null, false),
  compulsoryNoPe('必修（不含军事/体育）', {CourseKind.compulsory}, true),
  compulsoryLimitedNoPe('必修+限选（不含军事/体育）', {
    CourseKind.compulsory,
    CourseKind.limitedElective,
  }, true);

  const GradeFilter(this.label, this.kinds, this.excludePe);

  final String label;
  final Set<CourseKind>? kinds;
  final bool excludePe;

  bool test(Grade g) {
    if (kinds != null && !kinds!.contains(g.kind)) return false;
    if (excludePe &&
        (g.courseName.contains('军事') || g.courseName.contains('体育'))) {
      return false;
    }
    return true;
  }
}

/// 课程性质：必修 / 限选 / 选修
enum CourseKind {
  compulsory('必修'),
  limitedElective('限选'),
  elective('选修');

  const CourseKind(this.label);
  final String label;
}

/// 修读方式：初修 / 重修
enum CourseNature {
  first('初修'),
  retake('重修');

  const CourseNature(this.label);
  final String label;
}

class CourseMemo {
  final String text;
  final List<String> imagePaths;

  const CourseMemo({this.text = '', this.imagePaths = const []});

  bool get isEmpty => text.trim().isEmpty && imagePaths.isEmpty;

  Map<String, dynamic> toJson() => {'text': text, 'images': imagePaths};

  static CourseMemo fromJson(Map<String, dynamic> json) => CourseMemo(
    text: json['text'] as String? ?? '',
    imagePaths: [
      for (final path in json['images'] as List? ?? const []) path.toString(),
    ],
  );
}

/// 单个学期。
class Semester {
  final String id;
  final String label;
  const Semester(this.id, this.label);

  Map<String, dynamic> toJson() => {'id': id, 'label': label};

  static Semester fromJson(Map<String, dynamic> j) =>
      Semester(j['id'] as String? ?? '', j['label'] as String? ?? '');
}

/// 一门课的一条成绩记录。
class Grade {
  final String courseName;
  final double score;
  final double credit;
  final CourseKind kind;
  final CourseNature nature;
  final String semesterId;
  final String semesterLabel;
  final double? gpaOverride;

  const Grade({
    required this.courseName,
    required this.score,
    required this.credit,
    required this.kind,
    required this.nature,
    required this.semesterId,
    required this.semesterLabel,
    this.gpaOverride,
  });

  bool get pass => score >= 60;
  double get gpa => gpaOverride ?? gradePoint(score);

  Map<String, dynamic> toJson() => {
    'n': courseName,
    's': score,
    'c': credit,
    'k': kind.index,
    't': nature.index,
    'sid': semesterId,
    'sl': semesterLabel,
    'go': gpaOverride,
  };

  static Grade fromJson(Map<String, dynamic> j) => Grade(
    courseName: j['n'] as String? ?? '',
    score: (j['s'] as num?)?.toDouble() ?? 0,
    credit: (j['c'] as num?)?.toDouble() ?? 0,
    kind: CourseKind.values[(j['k'] as num?)?.toInt() ?? 0],
    nature: CourseNature.values[(j['t'] as num?)?.toInt() ?? 0],
    semesterId: j['sid'] as String? ?? '',
    semesterLabel: j['sl'] as String? ?? '',
    gpaOverride: (j['go'] as num?)?.toDouble(),
  );
}

/// 课表中的一节课（一周内某个时间段）。
class ScheduleItem {
  final String courseName;
  final String teacher;
  final String location;
  final int weekday; // 1..7（周一..周日）
  final int startSection; // 第几节开始（1 起）
  final int endSection; // 第几节结束
  final String weeks; // 例如 "1-16周"
  final CourseKind? kind; // 课表接口未提供时为空
  final bool adjusted; // 是否调课
  final bool conflict; // 是否时间冲突

  const ScheduleItem({
    required this.courseName,
    required this.teacher,
    required this.location,
    required this.weekday,
    required this.startSection,
    required this.endSection,
    required this.weeks,
    this.kind,
    this.adjusted = false,
    this.conflict = false,
  });

  int get span => endSection - startSection + 1;

  Map<String, dynamic> toJson() => {
    'n': courseName,
    't': teacher,
    'l': location,
    'w': weekday,
    'st': startSection,
    'e': endSection,
    'wk': weeks,
    'k': kind?.index,
    'a': adjusted,
    'cf': conflict,
  };

  static ScheduleItem fromJson(Map<String, dynamic> j) => ScheduleItem(
    courseName: j['n'] as String? ?? '',
    teacher: j['t'] as String? ?? '',
    location: j['l'] as String? ?? '',
    weekday: (j['w'] as num?)?.toInt() ?? 1,
    startSection: (j['st'] as num?)?.toInt() ?? 1,
    endSection: (j['e'] as num?)?.toInt() ?? 1,
    weeks: j['wk'] as String? ?? '',
    kind: j['k'] == null ? null : CourseKind.values[(j['k'] as num).toInt()],
    adjusted: j['a'] as bool? ?? false,
    conflict: j['cf'] as bool? ?? false,
  );
}

/// 一场考试安排。
class Exam {
  final String courseName;
  final DateTime date;
  final String time; // 例如 "08:00-10:00"
  final String location;
  final String seat;

  const Exam({
    required this.courseName,
    required this.date,
    required this.time,
    required this.location,
    required this.seat,
  });

  bool get finished => date.isBefore(DateTime.now());

  Map<String, dynamic> toJson() => {
    'n': courseName,
    'd': date.millisecondsSinceEpoch,
    't': time,
    'l': location,
    's': seat,
  };

  static Exam fromJson(Map<String, dynamic> j) => Exam(
    courseName: j['n'] as String? ?? '',
    date: DateTime.fromMillisecondsSinceEpoch((j['d'] as num?)?.toInt() ?? 0),
    time: j['t'] as String? ?? '',
    location: j['l'] as String? ?? '',
    seat: j['s'] as String? ?? '',
  );
}
