import 'package:flutter_test/flutter_test.dart';
import 'package:jlu_cloud/services/jlu_login_route.dart';
import 'package:jlu_cloud/services/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('VPN navigation and CAS service links are not education locations', () {
    for (final url in [
      'https://vpn.jlu.edu.cn/',
      'https://vpn.jlu.edu.cn/user/info',
      'https://vpn.jlu.edu.cn/https/casproxy/login?service=https://iedu.jlu.edu.cn/jwapp/',
      'https://cas.jlu.edu.cn/login?service=https://iedu.jlu.edu.cn/',
      'https://nic.jlu.edu.cn/',
      'https://iedu.jlu.edu.cn/login',
      'https://iedu.jlu.edu.cn.evil.example/jwapp/',
      'http://iedu.jlu.edu.cn/',
      'https://iedu.jlu.edu.cn:1234/',
    ]) {
      expect(JluLoginRoute.fromUrl(url), isNull, reason: url);
    }
  });

  test('education routes preserve direct access or the actual VPN prefix', () {
    final direct = JluLoginRoute.fromUrl(
      'https://iedu.jlu.edu.cn/jwapp/sys/cjcx/',
    );
    expect(direct!.base, 'https://iedu.jlu.edu.cn');
    expect(direct.suffix, isEmpty);
    final vpn = JluLoginRoute.fromUrl(
      'https://vpn.jlu.edu.cn/https/actualProxy/jwapp/sys/cjcx/',
    );
    expect(vpn!.base, 'https://vpn.jlu.edu.cn/https/actualProxy');
    expect(vpn.viaVpn, isTrue);
    expect(
      JluLoginRoute.fromUrl(
        'https://vpn.jlu.edu.cn/https/${JluLoginRoute.educationProxyId}/',
      )!.viaVpn,
      isTrue,
    );
  });

  test('the confirmed route survives restart for background refresh', () async {
    SharedPreferences.setMockInitialValues({});
    for (final url in [
      'https://iedu.jlu.edu.cn/',
      'https://vpn.jlu.edu.cn/https/actualProxy/jwapp/',
    ]) {
      final route = JluLoginRoute.fromUrl(url)!;
      await SessionStore.writeLoginRoute(route);
      final restored = await SessionStore.readLoginRoute();
      expect(restored!.base, route.base);
      expect(restored.suffix, route.suffix);
    }
  });
}
