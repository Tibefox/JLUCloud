import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jlu_cloud/services/app_update_service.dart';
import 'package:jlu_cloud/services/update_status.dart';

AppRelease release(int code) => AppRelease(
  versionName: 'test',
  versionCode: code,
  apkUrl: 'https://example.com/app.apk',
  sha256: '0' * 64,
  notes: '',
  size: 0,
);

void main() {
  test('available release, resume throttle and explicit retry', () async {
    var calls = 0;
    final status = UpdateStatus(
      checker: () async {
        calls++;
        return release(AppUpdateService.currentVersionCode + 1);
      },
    );
    await status.check();
    expect(status.state, UpdateState.available);
    await status.check();
    expect(calls, 1);
    status.lastCheck = DateTime.now().subtract(const Duration(minutes: 11));
    await status.check();
    expect(calls, 2);
    await status.check(force: true);
    expect(calls, 3);
    status.dispose();
  });
  test('failure never claims latest; successful retry recovers', () async {
    var fails = true;
    final status = UpdateStatus(
      checker: () async {
        if (fails) throw Exception('offline');
        return release(AppUpdateService.currentVersionCode);
      },
    );
    await status.check();
    expect(status.state, UpdateState.failed);
    expect(status.release, isNull);
    fails = false;
    await status.check(force: true);
    expect(status.state, UpdateState.latest);
    status.dispose();
  });
  test('simultaneous checks share the request', () async {
    var calls = 0;
    final gate = Completer<AppRelease>();
    final status = UpdateStatus(
      checker: () {
        calls++;
        return gate.future;
      },
    );
    final first = status.check();
    final second = status.check(force: true);
    expect(status.state, UpdateState.checking);
    expect(calls, 1);
    gate.complete(release(AppUpdateService.currentVersionCode));
    await Future.wait([first, second]);
    expect(status.state, UpdateState.latest);
    status.dispose();
  });
}
