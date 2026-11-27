import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jlu_cloud/screens/campus_notices_screen.dart';
import 'package:jlu_cloud/services/campus_notice_service.dart';

class _Notices extends CampusNoticeService {
  final calls = <int>[];
  bool fail = false;
  final queries = <String>[];

  @override
  Future<CampusNoticePage> fetchPage(int page, {String query = ''}) async {
    calls.add(page);
    queries.add(query);
    if (fail) throw const FormatException('学校服务器暂时无法访问');
    return CampusNoticePage(
      [
        for (var i = 0; i < 30; i++)
          CampusNotice(
            title: '第$page页通知$i',
            url: Uri.parse(
              'https://oa.jlu.edu.cn/defaultroot/PortalInformation!getInformation.action?id=$i',
            ),
            date: '2026-10-06',
            department: '发布单位',
            pinned: i == 0,
          ),
      ],
      page,
      3,
    );
  }
}

void main() {
  final platforms = TargetPlatformVariant({TargetPlatform.linux});

  testWidgets(
    'search resets page, persists across paging and refresh, and clears',
    (tester) async {
      final service = _Notices();
      await tester.pumpWidget(
        MaterialApp(home: CampusNoticesScreen(service: service)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('下一页'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), ' 助学 ');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(service.calls.last, 1);
      expect(service.queries.last, '助学');
      await tester.tap(find.text('下一页'));
      await tester.pumpAndSettle();
      expect(service.calls.last, 2);
      expect(service.queries.last, '助学');
      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(service.calls.last, 2);
      expect(service.queries.last, '助学');
      await tester.tap(find.byTooltip('清空搜索'));
      await tester.pumpAndSettle();
      expect(service.calls.last, 1);
      expect(service.queries.last, '');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '',
      );
    },
    variant: platforms,
  );

  testWidgets(
    'defaults to native list, paginates, and retains data on failure',
    (tester) async {
      final service = _Notices();
      await tester.pumpWidget(
        MaterialApp(home: CampusNoticesScreen(service: service)),
      );
      await tester.pumpAndSettle();
      expect(find.text('第1页通知0'), findsOneWidget);
      expect(find.text('置顶'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '上一页'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('下一页'));
      await tester.pumpAndSettle();
      expect(service.calls, [1, 2]);
      expect(find.text('第2页通知0'), findsOneWidget);
      service.fail = true;
      await tester.tap(find.text('下一页'));
      await tester.pumpAndSettle();
      expect(find.text('学校服务器暂时无法访问'), findsOneWidget);
      expect(find.text('第2页通知0'), findsOneWidget);
      expect(find.text('第 2 / 3 页'), findsOneWidget);
    },
    variant: platforms,
  );

  testWidgets(
    'switching views and returning from detail preserve scroll position',
    (tester) async {
      final service = _Notices();
      await tester.pumpWidget(
        MaterialApp(home: CampusNoticesScreen(service: service)),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      final scroll = tester.widget<ListView>(find.byType(ListView)).controller!;
      final offset = scroll.offset;
      expect(offset, greaterThan(0));
      await tester.tap(find.text('原网页'));
      await tester.pumpAndSettle();
      expect(find.text('请在 Android 或 iOS 应用中查看原网页'), findsOneWidget);
      await tester.tap(find.text('本站'));
      await tester.pumpAndSettle();
      expect(scroll.offset, offset);
      await tester.tap(
        find
            .descendant(of: find.byType(Card), matching: find.byType(InkWell))
            .hitTestable()
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('通知正文'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(scroll.offset, offset);
      expect(service.calls, [1]);
    },
    variant: platforms,
  );

  testWidgets('pull to refresh requests the currently displayed page', (
    tester,
  ) async {
    final service = _Notices();
    await tester.pumpWidget(
      MaterialApp(home: CampusNoticesScreen(service: service)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('下一页'));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(service.calls, [1, 2, 2]);
  }, variant: platforms);
}
