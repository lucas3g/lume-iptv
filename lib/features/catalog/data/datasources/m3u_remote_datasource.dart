import 'package:flutter/foundation.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/http_client.dart';
import 'm3u_parser.dart';

abstract interface class M3uRemoteDataSource {
  Future<M3uCatalog> load(String url);
}

class M3uRemoteDataSourceImpl implements M3uRemoteDataSource {
  M3uRemoteDataSourceImpl(this._http);

  final HttpClient _http;

  @override
  Future<M3uCatalog> load(String url) async {
    final content = await _downloadWithSchemeFallback(url);
    if (!content.trimLeft().startsWith('#EXTM3U') && !content.contains('#EXTINF')) {
      throw const ParseException('O arquivo não é uma lista M3U');
    }
    return compute(parseM3u, content);
  }

  /// Como no app original: se falhar, tenta trocando http ↔ https.
  Future<String> _downloadWithSchemeFallback(String url) async {
    try {
      return await _http.getText(Uri.parse(url));
    } on NetworkException {
      final alt = url.startsWith('https://')
          ? url.replaceFirst('https://', 'http://')
          : url.replaceFirst('http://', 'https://');
      if (alt == url) rethrow;
      return _http.getText(Uri.parse(alt));
    }
  }
}
