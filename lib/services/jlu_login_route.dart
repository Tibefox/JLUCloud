/// A confirmed education-system location, distinct from VPN/CAS login pages.
class JluLoginRoute {
  const JluLoginRoute._(this.base, this.suffix);

  static const educationProxyId =
      '48714f71342f7a336d582f7e2857373756c9770f46c0c2b0ff87560d5a42f1';
  final String base;
  final String suffix;

  bool get viaVpn => suffix.isNotEmpty;

  static JluLoginRoute? fromUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443)) {
      return null;
    }
    if (RegExp(
      r'/(login|signin|authserver)(/|$)',
      caseSensitive: false,
    ).hasMatch(uri.path)) {
      return null;
    }
    if (uri.host == 'iedu.jlu.edu.cn') {
      return const JluLoginRoute._('https://iedu.jlu.edu.cn', '');
    }
    if (uri.host != 'vpn.jlu.edu.cn') return null;
    final segments = uri.pathSegments;
    if (segments.length < 2 || segments[0] != 'https') return null;
    final id = segments[1];
    if (!RegExp(r'^[a-zA-Z0-9]+$').hasMatch(id)) return null;
    // A CAS service query alone is not proof of reaching education pages.
    if (id != educationProxyId && !segments.skip(2).contains('jwapp')) {
      return null;
    }
    return JluLoginRoute._(
      'https://vpn.jlu.edu.cn/https/$id',
      '?vpn-12-o2-iedu.jlu.edu.cn',
    );
  }
}
