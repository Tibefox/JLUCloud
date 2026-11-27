import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jlu_cloud/data/app_controller.dart';
import 'package:jlu_cloud/data/data_source.dart';
import 'package:jlu_cloud/models/models.dart';
import 'package:jlu_cloud/screens/schedule_screen.dart';

void main() {
  testWidgets(
    'today without classes is located; another week stays at its start',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final c = AppController(DemoDataSource());
      const semester = Semester('test-semester', '测试学期');
      c.currentSemester = semester;
      c.semesters = [semester];
      final now = DateTime.now();
      final monday = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: now.weekday - 1));
      c.customStarts[semester.id] = monday.toIso8601String().split('T').first;
      c.setSemesterSchedule(semester.id, [
        for (var day = 1; day < now.weekday; day++)
          for (var lesson = 0; lesson < 5; lesson++)
            ScheduleItem(
              courseName: '测试课程$day-$lesson',
              teacher: '',
              location: '',
              weekday: day,
              startSection: 1,
              endSection: 2,
              weeks: '1-2',
            ),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ScheduleScreen(controller: c)),
        ),
      );
      await tester.pumpAndSettle();
      final today = find.text('今天');
      expect(today, findsOneWidget);
      expect(tester.getTopLeft(today).dy, lessThan(300));
      expect(find.text('今天没有课程安排'), findsOneWidget);
      await tester.tap(find.byTooltip('下一周'));
      await tester.pumpAndSettle();
      expect(find.text('今天'), findsNothing);
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).last,
      );
      expect(scroll.position.pixels, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );
}
