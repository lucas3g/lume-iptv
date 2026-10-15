import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Entrada do cache com o momento em que foi salva.
class CacheEntry {
  const CacheEntry(this.savedAt, this.data);

  final DateTime savedAt;
  final Object? data;

  bool isFresh(Duration maxAge) => DateTime.now().difference(savedAt) < maxAge;
}

/// Cache persistente do catálogo (listas grandes → arquivos, não prefs).
abstract interface class CatalogLocalDataSource {
  Future<CacheEntry?> read(String accountId, String key);
  Future<void> write(String accountId, String key, Object data);
  Future<void> clear(String accountId);
}

Object? _decode(String s) => jsonDecode(s);
String _encode(Object o) => jsonEncode(o);

class CatalogLocalDataSourceImpl implements CatalogLocalDataSource {
  CatalogLocalDataSourceImpl(this._baseDir);

  /// Diretório base (ex.: Application Support). Injetado para testes.
  final Future<Directory> Function() _baseDir;

  Future<Directory> _accountDir(String accountId) async {
    final safe = accountId.replaceAll(RegExp(r'[^\w-]'), '_');
    return Directory('${(await _baseDir()).path}/catalog_cache/$safe');
  }

  Future<File> _file(String accountId, String key) async =>
      File('${(await _accountDir(accountId)).path}/${key.replaceAll(':', '_')}.json');

  @override
  Future<CacheEntry?> read(String accountId, String key) async {
    try {
      final file = await _file(accountId, key);
      if (!await file.exists()) return null;
      // JSON grande: decodifica fora da UI.
      final decoded = await compute(_decode, await file.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      return CacheEntry(
        DateTime.fromMillisecondsSinceEpoch(decoded['savedAt'] as int),
        decoded['data'],
      );
    } catch (_) {
      // Arquivo corrompido equivale a cache ausente.
      return null;
    }
  }

  @override
  Future<void> write(String accountId, String key, Object data) async {
    final file = await _file(accountId, key);
    await file.parent.create(recursive: true);
    final json = await compute(_encode, <String, Object>{
      'savedAt': DateTime.now().millisecondsSinceEpoch,
      'data': data,
    });
    // Escrita atômica: grava em temporário e renomeia.
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(json, flush: true);
    await tmp.rename(file.path);
  }

  @override
  Future<void> clear(String accountId) async {
    final dir = await _accountDir(accountId);
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
