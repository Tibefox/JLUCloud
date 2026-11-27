import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jlu_cloud/services/notice_attachment_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(NoticeAttachmentService.channel, (
          call,
        ) async {
          calls.add(call);
          return switch (call.method) {
            'download' => {'id': 12, 'name': '通知(1).pdf'},
            'status' => {'state': 'complete', 'received': 100, 'total': 100},
            _ => null,
          };
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(NoticeAttachmentService.channel, null),
  );

  test('accepts school attachments and rejects foreign or script URLs', () {
    for (final url in [
      'https://oa.jlu.edu.cn/defaultroot/rd/download/attachdownload.jsp?res=encoded',
      'https://oa.jlu.edu.cn/attachment.PDF',
    ]) {
      expect(NoticeAttachmentService.isSchoolDownload(Uri.parse(url)), isTrue);
    }
    for (final url in [
      'https://example.com/attachment.pdf',
      'http://oa.jlu.edu.cn/attachment.pdf',
      'javascript:alert(1)',
      'https://oa.jlu.edu.cn/login.jsp',
    ]) {
      expect(NoticeAttachmentService.isSchoolDownload(Uri.parse(url)), isFalse);
    }
  });

  test(
    'download preserves name and browser headers and returns actual saved name',
    () async {
      final url = Uri.parse(
        'https://oa.jlu.edu.cn/defaultroot/rd/download/attachdownload.jsp?res=encoded',
      );
      final result = await NoticeAttachmentService.download(
        url,
        '通知.pdf',
        userAgent: 'WebView',
        referer: 'https://oa.jlu.edu.cn/defaultroot/PortalInformation!getInformation.action?id=1',
      );
      expect(result['name'], '通知(1).pdf');
      expect(calls.single.method, 'download');
      expect(calls.single.arguments['url'], url.toString());
      expect(calls.single.arguments['name'], '通知.pdf');
      expect(calls.single.arguments['userAgent'], 'WebView');
      expect((await NoticeAttachmentService.status(12))['state'], 'complete');
      await NoticeAttachmentService.open(12, '通知(1).pdf');
      await NoticeAttachmentService.share(12, '通知(1).pdf');
      expect(calls.map((call) => call.method), [
        'download',
        'status',
        'open',
        'share',
      ]);
      expect(calls.last.arguments['id'], 12);
    },
  );

  test('rejects invalid download URL before contacting Android', () async {
    await expectLater(
      NoticeAttachmentService.download(
        Uri.parse('https://example.com/file.pdf'),
        '通知.pdf',
      ),
      throwsFormatException,
    );
    expect(calls, isEmpty);
  });
}
