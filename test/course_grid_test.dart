import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jlu_cloud/data/app_controller.dart';
import 'package:jlu_cloud/data/data_source.dart';
import 'package:jlu_cloud/models/models.dart';
import 'package:jlu_cloud/services/course_appearance.dart';
import 'package:jlu_cloud/widgets/week_schedule_grid.dart';
import 'package:jlu_cloud/widgets/course_details_sheet.dart';

ScheduleItem course(String name, int day, int start, int end) => ScheduleItem(
  courseName: name,
  teacher: '测试教师',
  location: '这是一个很长的教学楼名称和完整教室地址',
  weekday: day,
  startSection: start,
  endSection: end,
  weeks: '1-16周',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'duplicate building prefix is removed while distinct rooms stay intact',
    () {
      expect(
        compactCourseLocation('前卫-敬信教学楼 前卫-敬信教学楼-F区第四阶梯'),
        '前卫-敬信教学楼-F区第四阶梯',
      );
      expect(
        compactCourseLocation('前卫-王湘浩楼 软件综合实验室1A108'),
        '前卫-王湘浩楼 软件综合实验室1A108',
      );
      expect(compactCourseLocation('教学楼A 教学楼AB'), '教学楼A 教学楼AB');
    },
  );
  testWidgets('a tall course uses free space for its complete classroom', (
    tester,
  ) async {
    const room = '前卫-王湘浩楼 软件综合实验室1A108';
    const item = ScheduleItem(
      courseName: '数据库系统应用程序开发',
      teacher: '测试',
      location: room,
      weekday: 1,
      startSection: 5,
      endSection: 8,
      weeks: '1-16周',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeekScheduleGrid(
              items: const [item],
              times: const {},
              colors: const {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final text = tester.widget<Text>(find.text('@$room'));
    expect(text.maxLines!, greaterThan(3));
    final render = tester.renderObject<RenderParagraph>(find.text('@$room'));
    final painter = TextPainter(
      text: render.text,
      textDirection: TextDirection.ltr,
      maxLines: text.maxLines,
      ellipsis: '…',
    )..layout(maxWidth: render.size.width);
    expect(painter.didExceedMaxLines, isFalse);
    painter.dispose();
    expect(tester.takeException(), isNull);
  });
  test('course color survives reload and is scoped to the semester', () async {
    final first = CourseAppearance();
    final original = first.color('B', '长课程');
    await first.setColor('A', '长课程', Colors.red);
    final restored = CourseAppearance();
    await restored.load();
    expect(restored.color('A', '长课程').toARGB32(), Colors.red.toARGB32());
    expect(restored.color('B', '长课程'), original);
    expect(restored.color('A', '另一门课'), isNot(Colors.red));
    first.dispose();
    restored.dispose();
  });
  testWidgets(
    'small fixed grid handles long names and overlap groups without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final items = [
        course('很长很长的课程名称与工具A', 1, 1, 2),
        course('第二门长课程名称', 1, 2, 3),
        course('第三门长课程名称', 1, 3, 4),
        course('单节课程名称', 2, 5, 5),
      ];
      ScheduleItem? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeekScheduleGrid(
                items: items,
                times: const {1: '07:30-08:15'},
                colors: {for (final x in items) x.courseName: Colors.blue},
                onCourseTap: (item) => selected = item,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('07:30'), findsOneWidget);
      final first = find.byKey(ValueKey('grid-${items[0].courseName}-1-1'));
      final second = find.byKey(ValueKey('grid-${items[1].courseName}-1-2'));
      expect(tester.getSize(first).height, tester.getSize(second).height);
      await tester.tap(first);
      expect(selected, same(items[0]));
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'course details show every semester occurrence and untruncated location',
    (tester) async {
      final c = AppController(DemoDataSource());
      const semester = Semester('test', '测试学期');
      c.currentSemester = semester;
      c.semesters = [semester];
      final first = course('测试课程', 1, 1, 2);
      c.setSemesterSchedule(semester.id, [first, course('测试课程', 3, 5, 6)]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CourseDetailsSheet(controller: c, item: first),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('教师  测试教师'), findsNWidgets(2));
      expect(find.text('周一 · 第1–2节'), findsOneWidget);
      expect(find.text('周三 · 第5–6节'), findsOneWidget);
      expect(find.text('教室  ${first.location}'), findsNWidgets(2));
      expect(find.text('周次  1-16周'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
}
