/// Credenciais Xtream extraídas de uma URL M3U conhecida.
class XtreamCredentials {
  const XtreamCredentials(this.host, this.username, this.password);

  final String host;
  final String username;
  final String password;
}

/// Reconhece URLs M3U que na verdade são de servidores Xtream Codes
/// (mesmos padrões do app original): get.php?username=&password=,
/// /playlist/U/P/... (XUI) e /m3u-ts/U/P.
abstract final class XtreamUrlDetector {
  static XtreamCredentials? detect(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    final host =
        '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';

    final user = uri.queryParameters['username'];
    final pass = uri.queryParameters['password'];
    if (uri.path.endsWith('get.php') && user != null && pass != null) {
      return XtreamCredentials(host, user, pass);
    }

    final seg = uri.pathSegments;
    for (final marker in const ['playlist', 'm3u-ts']) {
      final i = seg.indexOf(marker);
      if (i >= 0 && seg.length > i + 2) {
        return XtreamCredentials(host, seg[i + 1], seg[i + 2]);
      }
    }
    return null;
  }
}
