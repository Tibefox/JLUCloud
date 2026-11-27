import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jlu_cloud/services/campus_notice_service.dart';

void main() {
  test('parses a real OA second page and excludes unrelated footer links', () {
    // Captured from the public OA list on 2026-10-06; not a live-network test.
    final source = File('test/fixtures/oa_notices_page2.html')
        .readAsStringSync();
    final page = CampusNoticeService.parsePage(source);
    expect(page.page, 2);
    expect(page.totalPages, greaterThan(2));
    expect(page.notices, hasLength(30));
    expect(page.notices.first.title, isNotEmpty);
    expect(page.notices.first.department, isNotEmpty);
    expect(page.notices.first.date, matches(r'^\d{4}-\d{2}-\d{2}$'));
    expect(page.notices.first.url.host, 'oa.jlu.edu.cn');
    expect(page.notices.first.url.queryParameters['channelId'], '179577');
  });

  test(
    'decodes nested title text and entities without losing pinned status',
    () {
      final page = CampusNoticeService.parsePage('''
      <div id="itemContainer"><div class="li rel">
      <a class="font14" href="PortalInformation!getInformation.action?id=123&amp;channelId=179577"><font>[置顶]</font> A &amp; B 通知</a>
      <a class="column">发布单位</a><span class="time">2026-10-06</span>
      </div></div><table class="pagebar"><tr><td>第&nbsp;<font>1</font>/3&nbsp;页</td></tr></table>
    ''');
      expect(page.notices.single.title, 'A & B 通知');
      expect(page.notices.single.pinned, isTrue);
      expect(page.notices.single.url.queryParameters['id'], '123');
    },
  );

  test('rejects login responses and unrecognized link formats', () {
    expect(
      () => CampusNoticeService.parsePage('<html>请登录</html>'),
      throwsFormatException,
    );
    expect(
      () => CampusNoticeService.parsePage('''
      <div id="itemContainer"><div class="li"><a class="font14" href="https://example.com/notice">通知</a></div></div>
      <table class="pagebar"><tr><td>第 1/2 页</td></tr></table>
    '''),
      throwsFormatException,
    );
  });

  test('page URLs preserve the agreed channel', () {
    final url = CampusNoticeService.pageUrl(2);
    expect(url.queryParameters, {'channelId': '179577', 'startPage': '2'});
  });

  test('title search covers all dates and persists across pagination', () {
    for (final page in [1, 2]) {
      final url = CampusNoticeService.pageUrl(page, query: ' 助学 & 通知 ');
      expect(url.queryParameters['searchnr'], '助学 & 通知');
      expect(url.queryParameters['searchlx'], '0');
      expect(url.queryParameters['searchDate'], '');
      expect(url.queryParameters['startPage'], '$page');
    }
    expect(
      CampusNoticeService.pageUrl(
        1,
        query: '  ',
      ).queryParameters.containsKey('searchnr'),
      isFalse,
    );
  });

  test('OA empty search page has no pagebar and is a valid empty result', () {
    final page = CampusNoticeService.parsePage('''
      <div class="sub_ul"><div id="itemContainer"></div><div class="pages"></div></div>
    ''');
    expect(page.notices, isEmpty);
    expect(page.page, 1);
    expect(page.totalPages, 1);
  });
}
