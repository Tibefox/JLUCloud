import 'package:flutter/foundation.dart';

import 'app_update_service.dart';

enum UpdateState { idle, checking, latest, available, failed }

class UpdateStatus extends ChangeNotifier {
  UpdateStatus({Future<AppRelease> Function()? checker})
    : _checker = checker ?? AppUpdateService.check;
  static final instance = UpdateStatus();
  final Future<AppRelease> Function() _checker;
  UpdateState state = UpdateState.idle;
  AppRelease? release;
  DateTime? lastCheck;
  Future<void>? _pending;

  Future<void> check({bool force = false}) {
    if (_pending != null) return _pending!;
    if (!force &&
        lastCheck != null &&
        DateTime.now().difference(lastCheck!) < const Duration(minutes: 10)) {
      return Future.value();
    }
    final task = _check();
    _pending = task;
    return task.whenComplete(() => _pending = null);
  }

  Future<void> _check() async {
    state = UpdateState.checking;
    notifyListeners();
    try {
      release = await _checker();
      state = release!.versionCode > AppUpdateService.currentVersionCode
          ? UpdateState.available
          : UpdateState.latest;
    } catch (_) {
      release = null;
      state = UpdateState.failed;
    }
    lastCheck = DateTime.now();
    notifyListeners();
  }
}
