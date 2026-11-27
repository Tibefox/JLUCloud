import '../models/models.dart';

/// 数据源抽象接口。所有界面只依赖这个接口，不关心数据来自 demo 还是学校服务器。
/// 接入“吉大真实接口”时，实现一个 [JluRemoteDataSource] 替换 [DemoDataSource] 即可。
abstract class JluDataSource {
  Future<List<Semester>> loadSemesters();

  /// 当前默认学期（用于课表 / 考试）。
  Future<Semester> loadCurrentSemester();

  Future<List<ScheduleItem>> loadSchedule(String semesterId);

  Future<List<Grade>> loadGrades();

  Future<List<Exam>> loadExams(String semesterId);
}

/// =========================== Demo 数据源 ===========================
/// 内置示例数据，让 App 无需登录即可运行、预览 UI。数值为虚构。
class DemoDataSource implements JluDataSource {
  static final List<Semester> _semesters = [
    const Semester('2024-2025-1', '2024-2025 第1学期'),
    const Semester('2024-2025-2', '2024-2025 第2学期'),
    const Semester('2025-2026-1', '2025-2026 第1学期'),
    const Semester('2025-2026-2', '2025-2026 第2学期'),
  ];

  @override
  Future<List<Semester>> loadSemesters() async => _semesters;

  @override
  Future<Semester> loadCurrentSemester() async => _semesters.last;

  @override
  Future<List<Grade>> loadGrades() async => _grades;

  @override
  Future<List<ScheduleItem>> loadSchedule(String semesterId) async =>
      _schedule;

  @override
  Future<List<Exam>> loadExams(String semesterId) async => _exams;
}

// ---------------------------------------------------------------------------
// Demo 数据
// ---------------------------------------------------------------------------

final List<Grade> _grades = [
  // 2024-2025 第1学期
  const Grade(courseName: '高等数学A(上)', score: 88, credit: 5.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-1', semesterLabel: '2024-2025 第1学期'),
  const Grade(courseName: '大学英语(一)', score: 85, credit: 3.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-1', semesterLabel: '2024-2025 第1学期'),
  const Grade(courseName: '思想道德与法治', score: 90, credit: 2.5, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-1', semesterLabel: '2024-2025 第1学期'),
  const Grade(courseName: '军事理论', score: 86, credit: 2.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-1', semesterLabel: '2024-2025 第1学期'),
  const Grade(courseName: '体育(一)', score: 92, credit: 1.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-1', semesterLabel: '2024-2025 第1学期'),
  const Grade(courseName: 'C程序设计', score: 78, credit: 3.5, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-1', semesterLabel: '2024-2025 第1学期'),
  const Grade(courseName: '线性代数', score: 72, credit: 3.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-1', semesterLabel: '2024-2025 第1学期'),

  // 2024-2025 第2学期
  const Grade(courseName: '高等数学A(下)', score: 76, credit: 5.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-2', semesterLabel: '2024-2025 第2学期'),
  const Grade(courseName: '大学英语(二)', score: 80, credit: 3.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-2', semesterLabel: '2024-2025 第2学期'),
  const Grade(courseName: '大学物理B(上)', score: 71, credit: 4.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-2', semesterLabel: '2024-2025 第2学期'),
  const Grade(courseName: '中国近现代史纲要', score: 88, credit: 2.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-2', semesterLabel: '2024-2025 第2学期'),
  const Grade(courseName: '体育(二)', score: 90, credit: 1.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-2', semesterLabel: '2024-2025 第2学期'),
  const Grade(courseName: '大学化学', score: 65, credit: 2.5, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2024-2025-2', semesterLabel: '2024-2025 第2学期'),

  // 2025-2026 第1学期
  const Grade(courseName: '概率论与数理统计', score: 82, credit: 3.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-1', semesterLabel: '2025-2026 第1学期'),
  const Grade(courseName: '数据结构', score: 74, credit: 4.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-1', semesterLabel: '2025-2026 第1学期'),
  const Grade(courseName: '数字逻辑', score: 69, credit: 3.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-1', semesterLabel: '2025-2026 第1学期'),
  const Grade(courseName: '大学英语(三)', score: 83, credit: 2.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-1', semesterLabel: '2025-2026 第1学期'),
  const Grade(courseName: '马克思主义基本原理', score: 84, credit: 2.5, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-1', semesterLabel: '2025-2026 第1学期'),
  const Grade(courseName: '体育(三)', score: 91, credit: 1.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-1', semesterLabel: '2025-2026 第1学期'),
  const Grade(courseName: '离散数学', score: 58, credit: 3.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-1', semesterLabel: '2025-2026 第1学期'),

  // 2025-2026 第2学期（当前）
  const Grade(courseName: '操作系统', score: 79, credit: 4.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-2', semesterLabel: '2025-2026 第2学期'),
  const Grade(courseName: '数据库原理', score: 85, credit: 3.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-2', semesterLabel: '2025-2026 第2学期'),
  const Grade(courseName: '计算机组成原理', score: 70, credit: 4.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-2', semesterLabel: '2025-2026 第2学期'),
  const Grade(courseName: '体育(四)', score: 93, credit: 1.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-2', semesterLabel: '2025-2026 第2学期'),
  const Grade(courseName: '毛泽东思想和中国特色社会主义理论体系概论', score: 81, credit: 2.5, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-2', semesterLabel: '2025-2026 第2学期'),
  const Grade(courseName: '计算机网络', score: 76, credit: 3.0, kind: CourseKind.compulsory, nature: CourseNature.first, semesterId: '2025-2026-2', semesterLabel: '2025-2026 第2学期'),
  const Grade(courseName: '面向对象程序设计', score: 88, credit: 3.5, kind: CourseKind.limitedElective, nature: CourseNature.first, semesterId: '2025-2026-2', semesterLabel: '2025-2026 第2学期'),
  // 重修示例：离散数学 挂了之后重修
  const Grade(courseName: '离散数学', score: 66, credit: 3.0, kind: CourseKind.compulsory, nature: CourseNature.retake, semesterId: '2025-2026-2', semesterLabel: '2025-2026 第2学期'),
];

final List<ScheduleItem> _schedule = [
  const ScheduleItem(courseName: '操作系统', teacher: '张老师', location: '教一 101', weekday: 1, startSection: 1, endSection: 2, weeks: '1-16周'),
  const ScheduleItem(courseName: '计算机网络', teacher: '李老师', location: '教二 202', weekday: 1, startSection: 3, endSection: 4, weeks: '1-16周'),
  const ScheduleItem(courseName: '计算机组成原理', teacher: '王老师', location: '教一 205', weekday: 2, startSection: 1, endSection: 2, weeks: '1-16周'),
  const ScheduleItem(courseName: '数据库原理', teacher: '陈老师', location: '图教楼 301', weekday: 3, startSection: 3, endSection: 4, weeks: '1-16周'),
  const ScheduleItem(courseName: '面向对象程序设计', teacher: '刘老师', location: '实验楼 303', weekday: 3, startSection: 7, endSection: 8, weeks: '1-16周'),
  const ScheduleItem(courseName: '操作系统', teacher: '张老师', location: '教一 101', weekday: 4, startSection: 5, endSection: 6, weeks: '1-16周', adjusted: true),
  const ScheduleItem(courseName: '毛泽东思想和中国特色社会主义理论体系概论', teacher: '赵老师', location: '教一 201', weekday: 5, startSection: 1, endSection: 2, weeks: '1-16周'),
  // 冲突示例：同一时间另有计算机网络
  const ScheduleItem(courseName: '计算机网络', teacher: '李老师', location: '教二 202', weekday: 5, startSection: 1, endSection: 2, weeks: '1-16周', conflict: true),
  const ScheduleItem(courseName: '体育(四)', teacher: '周老师', location: '田径场', weekday: 6, startSection: 3, endSection: 4, weeks: '1-16周'),
];

final List<Exam> _exams = [
  Exam(courseName: '毛泽东思想和中国特色社会主义理论体系概论', date: DateTime(2026, 8, 29, 14, 0), time: '14:00-16:00', location: '教一 201', seat: 'A012'),
  Exam(courseName: '操作系统', date: DateTime(2026, 9, 5, 8, 30), time: '08:30-10:30', location: '教一 101', seat: 'A023'),
  Exam(courseName: '数据库原理', date: DateTime(2026, 9, 8, 14, 0), time: '14:00-16:00', location: '图教楼 301', seat: 'B007'),
  Exam(courseName: '计算机网络', date: DateTime(2026, 9, 10, 9, 0), time: '09:00-11:00', location: '教二 202', seat: 'C118'),
  Exam(courseName: '计算机组成原理', date: DateTime(2026, 9, 12, 14, 0), time: '14:00-16:00', location: '教一 205', seat: 'D045'),
];
