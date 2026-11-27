import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'app_controller.dart';
import 'jlu_parser.dart';
import '../models/models.dart';
import '../services/session_store.dart';
import '../services/jlu_login_route.dart';

enum SyncResult { success, partial, sessionExpired, failed, timedOut }

class SyncSummary {
  const SyncSummary({
    required this.gradeCount,
    required this.courseCount,
    required this.examCount,
    this.failedCategories = const [],
  });

  final int gradeCount;
  final int courseCount;
  final int examCount;
  final List<String> failedCategories;
}

/// 常驻后台的同步引擎：拥有一个隐藏 WebView，用于“静默刷新真实数据”。
class SyncEngine {
  SyncEngine._();
  static final SyncEngine instance = SyncEngine._();

  late final WebViewController controller;
  AppController? app;

  bool _fetching = false;
  int _phase = 0;
  String _base = '';
  String _vpnSuffix = '?vpn-12-o2-iedu.jlu.edu.cn';
  String _semester = '';
  Semester? _cur;
  List<Semester> _sems = [];
  List<Grade> _grades = [];
  Completer<SyncResult>? _completer;
  Timer? _timeout;
  SyncSummary? lastSummary;
  bool _scheduleFailed = false;
  bool _examFailed = false;
  int _courseCount = 0;
  int _examCount = 0;

  bool get fetching => _fetching;

  void setup() {
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFFFFFFF))
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 12; Pixel 5) AppleWebKit/537.36 Chrome/120.0.0.0 Mobile Safari/537.36',
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (_) {},
          onPageStarted: (url) {
            if (_fetching && _isLoginUrl(url)) {
              _finish(SyncResult.sessionExpired);
            }
          },
          onPageFinished: (url) {
            if (!_fetching) return;
            if (_isLoginUrl(url)) {
              _finish(SyncResult.sessionExpired);
              return;
            }
            _injectFetch();
          },
          onWebResourceError: (error) {
            if (_fetching && error.isForMainFrame == true) {
              _finish(SyncResult.failed);
            }
          },
          onNavigationRequest: (request) {
            final url = request.url.toLowerCase();
            if (_fetching && _isLoginUrl(url)) {
              _finish(SyncResult.sessionExpired);
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..addJavaScriptChannel('JluBridge', onMessageReceived: _handleBridge);
  }

  Future<SyncResult> refresh(AppController appController) async {
    app = appController;
    if (_fetching) return _completer?.future ?? SyncResult.failed;
    _completer = Completer<SyncResult>();
    final result = _completer!.future;
    appController.setSyncing(true);
    _fetching = true;
    _phase = 0;
    lastSummary = null;
    _scheduleFailed = false;
    _examFailed = false;
    _courseCount = 0;
    _examCount = 0;
    _timeout = Timer(const Duration(seconds: 45), () {
      if (_fetching) _finish(SyncResult.timedOut);
    });
    try {
      final route = await SessionStore.readLoginRoute().timeout(
        const Duration(seconds: 10),
      );
      if (!_fetching) return await result;
      _base =
          route?.base ??
          'https://vpn.jlu.edu.cn/https/${JluLoginRoute.educationProxyId}';
      _vpnSuffix = route?.suffix ?? '?vpn-12-o2-iedu.jlu.edu.cn';
      await _restoreSession().timeout(const Duration(seconds: 10));
      if (!_fetching) return await result;
      await controller.loadRequest(
        Uri.parse(
          '$_base/jwapp/sys/cjcx/*default/index.do?THEME=purple&EMAP_LANG=zh#/cjcx',
        ),
      );
    } catch (_) {
      _finish(SyncResult.failed);
    }
    return result;
  }

  void _finish(SyncResult result) {
    _timeout?.cancel();
    _timeout = null;
    _fetching = false;
    app?.setSyncing(false);
    final completer = _completer;
    _completer = null;
    if (completer != null && !completer.isCompleted) completer.complete(result);
  }

  void _go(String module, String route) {
    controller.loadRequest(
      Uri.parse(
        '$_base/jwapp/sys/$module/*default/index.do?THEME=purple&EMAP_LANG=zh#/$route',
      ),
    );
  }

  void _injectFetch() {
    String js;
    if (_phase == 0) {
      js =
          '''
      (async function(){
        var BASE='$_base';
        function post(p){ try{ window.JluBridge.postMessage(JSON.stringify(p)); }catch(e){} }
        try {
          var r = await fetch(BASE + '/jwapp/sys/cjcx/modules/cjcx/xscjcx.do' + '$_vpnSuffix', {method:'POST', credentials:'include', headers:{'Content-Type':'application/x-www-form-urlencoded;charset=UTF-8','X-Requested-With':'XMLHttpRequest'}, body:''});
          post({t:'sync', phase:0, txt:await r.text(), status:r.status, url:r.url});
        } catch(e){ post({t:'sync', phase:0, err:String(e)}); }
      })();
      ''';
    } else if (_phase == 1) {
      final ids = _sems.map((s) => '"${s.id}"').join(',');
      js =
          '''
      (async function(){
        var BASE='$_base';
        var SEMS=[$ids];
        function post(p){ try{ window.JluBridge.postMessage(JSON.stringify(p)); }catch(e){} }
        async function fs(path, body){
          var r = await fetch(BASE + path + '$_vpnSuffix', {method:'POST', credentials:'include', headers:{'Content-Type':'application/x-www-form-urlencoded;charset=UTF-8','X-Requested-With':'XMLHttpRequest'}, body:(body||'')});
          return {s:r.status, t:await r.text()};
        }
        try {
          var [sem, jc, zc, st] = await Promise.all([
            fs('/jwapp/sys/wdkb/modules/jshkcb/dqxnxq.do', ''),
            fs('/jwapp/sys/wdkb/modules/jshkcb/jc.do', ''),
            fs('/jwapp/sys/wdkb/modules/jshkcb/dqzc.do', ''),
            fs('/jwapp/sys/wdkb/modules/xskcb/cxxsjbxx.do', '')
          ]);
          var dm=''; try{ var j=JSON.parse(sem.t); dm=(j.datas.dqxnxq.rows[0]&&j.datas.dqxnxq.rows[0].DM)||''; }catch(e){}
          if (SEMS.indexOf(dm)<0) SEMS.unshift(dm);
          var pairs = await Promise.all(SEMS.map(function(sid){ return fs('/jwapp/sys/wdkb/modules/xskcb/cxxszhxqkb.do','XNXQDM='+sid).then(function(r){ return [sid,r]; }); }));
          var out={}; pairs.forEach(function(p){ out[p[0]]=p[1]; });
          post({t:'sync', phase:1, semTxt:sem.t, schMap:out, jcTxt:jc.t, zcTxt:zc.t, stTxt:st.t});
        } catch(e){ post({t:'sync', phase:1, err:String(e)}); }
      })();
      ''';
    } else {
      final ids = _sems.map((s) => '"${s.id}"').join(',');
      js =
          '''
      (async function(){
        var BASE='$_base';
        var SEMS=[$ids];
        function post(p){ try{ window.JluBridge.postMessage(JSON.stringify(p)); }catch(e){} }
        async function fs(path, body){
          var r = await fetch(BASE + path + '$_vpnSuffix', {method:'POST', credentials:'include', headers:{'Content-Type':'application/x-www-form-urlencoded;charset=UTF-8','X-Requested-With':'XMLHttpRequest'}, body:(body||'')});
          return {s:r.status, t:await r.text()};
        }
        try {
          var pairs = await Promise.all(SEMS.map(function(sid){
            var body='requestParamStr='+encodeURIComponent(JSON.stringify({XNXQDM:sid,'*order':'-KSRQ,-KSSJMS'}));
            return fs('/jwapp/sys/studentWdksapApp/WdksapController/cxxsksap.do', body).then(function(r){ return [sid,r]; });
          }));
          var out={}; pairs.forEach(function(p){ out[p[0]]=p[1]; });
          post({t:'sync', phase:2, exMap:out});
        } catch(e){ post({t:'sync', phase:2, err:String(e)}); }
      })();
      ''';
    }
    const sessionGuard = r'''
      function sessionExpired(response, body) {
        var url=(response.url||'').toLowerCase();
        var page=(body||'').toLowerCase();
        var login=response.status===401 || response.status===403 ||
          /cas\.jlu\.edu\.cn|\/(login|signin)([/?#]|$)/.test(url) ||
          (/type\s*=\s*["']password["']/.test(page) && /<form|登录|登陆/.test(page)) ||
          /统一身份认证|密码登录|登录已过期|登陆过期|请重新登录|请重新登陆/.test(page);
        if(login) { post({t:'expired'}); throw new Error('SESSION_EXPIRED'); }
      }
      if(document.querySelector('input[type="password"]')) {
        post({t:'expired'}); return;
      }
    ''';
    js = js.replaceAll(
      "function post(p){ try{ window.JluBridge.postMessage(JSON.stringify(p)); }catch(e){} }",
      "function post(p){ try{ window.JluBridge.postMessage(JSON.stringify(p)); }catch(e){} }$sessionGuard",
    );
    js = js.replaceAll(
      "post({t:'sync', phase:0, txt:await r.text(), status:r.status, url:r.url});",
      "var body=await r.text(); sessionExpired(r,body); post({t:'sync', phase:0, txt:body, status:r.status, url:r.url});",
    );
    js = js.replaceAll(
      "return {s:r.status, t:await r.text()};",
      "var body=await r.text(); sessionExpired(r,body); return {s:r.status, t:body, u:r.url};",
    );
    controller.runJavaScript(js).catchError((Object error) {
      if (_fetching) _finish(SyncResult.failed);
    });
  }

  void _handleBridge(JavaScriptMessage msg) {
    try {
      final data = jsonDecode(msg.message) as Map<String, dynamic>;
      if (!_fetching) return;
      if (data['t'] == 'expired') {
        _finish(SyncResult.sessionExpired);
        return;
      }
      if (data['t'] != 'sync') return;
      final phase = (data['phase'] as num?)?.toInt() ?? -1;
      if (phase != _phase) return;
      if (data['err'] != null) {
        _finish(SyncResult.failed);
        return;
      }
      if (phase == 0) {
        if ((data['status'] as num?)?.toInt() != 200) {
          _finish(
            (data['status'] as num?)?.toInt() == 401 ||
                    (data['status'] as num?)?.toInt() == 403
                ? SyncResult.sessionExpired
                : SyncResult.failed,
          );
          return;
        }
        final text = (data['txt'] as String?) ?? '';
        if (_isLoginResponse(text, data['url'] as String?)) {
          _finish(SyncResult.sessionExpired);
          return;
        }
        _grades = JluParser.grades(text);
        final map = <String, Semester>{};
        for (final g in _grades) {
          if (g.semesterId.isNotEmpty) {
            map[g.semesterId] = Semester(g.semesterId, g.semesterLabel);
          }
        }
        _sems = map.values.toList()..sort((a, b) => b.id.compareTo(a.id));
        _phase = 1;
        _go('wdkb', 'xskcb');
      } else if (phase == 1) {
        final cur = JluParser.semesters((data['semTxt'] as String?) ?? '');
        if (cur.isNotEmpty) _cur = cur.first;
        _semester = _cur?.id ?? (_sems.isNotEmpty ? _sems.first.id : '');
        if (_cur != null && !_sems.any((s) => s.id == _cur!.id)) {
          _sems.insert(0, _cur!);
        }
        final schMap = (data['schMap'] as Map<String, dynamic>?) ?? {};
        schMap.forEach((k, v) {
          final m = v as Map<String, dynamic>;
          if ((m['s'] as num?)?.toInt() == 200) {
            final parsed = JluParser.schedule((m['t'] as String?) ?? '');
            app?.setSemesterSchedule(k, parsed);
            if (k == _semester) {
              _courseCount = parsed.map((e) => e.courseName).toSet().length;
            }
          } else {
            _scheduleFailed = true;
          }
        });
        app?.setSectionTimes(
          JluParser.sectionTimes((data['jcTxt'] as String?) ?? ''),
        );
        app?.setCurrentWeek(
          JluParser.currentWeek((data['zcTxt'] as String?) ?? ''),
        );
        app?.setStudentName(
          JluParser.studentName((data['stTxt'] as String?) ?? ''),
        );
        _phase = 2;
        _go('studentWdksapApp', 'wdksap');
      } else if (phase == 2) {
        final exMap = (data['exMap'] as Map<String, dynamic>?) ?? {};
        exMap.forEach((k, v) {
          final m = v as Map<String, dynamic>;
          if ((m['s'] as num?)?.toInt() == 200) {
            final parsed = JluParser.exams((m['t'] as String?) ?? '');
            app?.setSemesterExams(k, parsed);
            if (k == _semester) _examCount = parsed.length;
          } else {
            _examFailed = true;
          }
        });
        final current = _sems.firstWhere(
          (s) => s.id == _semester,
          orElse: () => _sems.first,
        );
        app?.applyAllRealData(
          grades: _grades,
          allSemesters: _sems,
          current: current,
        );
        _persistSession();
        final failed = <String>[
          if (_scheduleFailed) '课表',
          if (_examFailed) '考试',
        ];
        lastSummary = SyncSummary(
          gradeCount: _grades.length,
          courseCount: _courseCount,
          examCount: _examCount,
          failedCategories: failed,
        );
        _finish(failed.isEmpty ? SyncResult.success : SyncResult.partial);
      }
    } catch (_) {
      _finish(SyncResult.failed);
    }
  }

  bool _isLoginUrl(String url) {
    final uri = Uri.tryParse(url.toLowerCase());
    if (uri == null) return false;
    return uri.host == 'cas.jlu.edu.cn' ||
        (uri.host == 'vpn.jlu.edu.cn' &&
            (uri.path.isEmpty || uri.path == '/')) ||
        RegExp(r'/(login|signin)(?:[/?#]|$)').hasMatch(uri.path) ||
        uri.path.contains('cas.jlu.edu.cn');
  }

  bool _isLoginResponse(String text, String? url) {
    final lowerUrl = (url ?? '').toLowerCase();
    final lower = text.toLowerCase();
    return lowerUrl.contains('cas.jlu.edu.cn') ||
        lowerUrl.contains('/login') ||
        (lower.contains('<html') && lower.contains('password')) ||
        lower.contains('密码登录') ||
        lower.contains('统一身份认证');
  }

  Future<void> _restoreSession() async {
    try {
      final raw = await SessionStore.readCookies();
      if (raw == null) return;
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      final cm = WebViewCookieManager();
      for (final c in list) {
        final name = (c['name'] as String?) ?? '';
        final value = (c['value'] as String?) ?? '';
        if (name.isEmpty || value.isEmpty) continue;
        await cm.setCookie(
          WebViewCookie(
            name: name,
            value: value,
            domain: (c['domain'] as String?) ?? 'vpn.jlu.edu.cn',
            path: (c['path'] as String?) ?? '/',
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _persistSession() async {
    try {
      final cm = WebViewCookieManager();
      final cookies = <WebViewCookie>[];
      for (final host in [
        'vpn.jlu.edu.cn',
        'iedu.jlu.edu.cn',
        'cas.jlu.edu.cn',
      ]) {
        cookies.addAll(await cm.getCookies(domain: Uri.https(host)));
      }
      if (cookies.isEmpty) return;
      final list = cookies
          .map(
            (c) => {
              'name': c.name,
              'value': c.value,
              'domain': c.domain,
              'path': c.path,
            },
          )
          .toList();
      await SessionStore.writeCookies(jsonEncode(list));
    } catch (_) {}
  }
}
