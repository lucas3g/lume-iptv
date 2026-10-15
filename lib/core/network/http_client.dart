import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../error/exceptions.dart';

/// Abstração mínima de HTTP (DIP): datasources dependem desta interface.
abstract interface class HttpClient {
  Future<dynamic> getJson(Uri uri);
  Future<String> getText(Uri uri);

  /// JSON com método explícito. GET não envia corpo.
  Future<dynamic> sendJson(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  });
}

class HttpClientImpl implements HttpClient {
  HttpClientImpl(this._client, {this.timeout = const Duration(seconds: 30)});

  final http.Client _client;
  final Duration timeout;

  static const _headers = {'User-Agent': 'IPTVPlayer/1.0 (Flutter Desktop)'};

  @override
  Future<dynamic> getJson(Uri uri) async {
    final body = await getText(uri);
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException {
      throw const ParseException('JSON inválido');
    }
  }

  @override
  Future<dynamic> sendJson(
    String method,
    Uri uri, {
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    final upper = method.toUpperCase();
    final request = http.Request(upper, uri);
    request.headers.addAll({
      ..._headers,
      if (upper != 'GET') 'Content-Type': 'application/json',
      ...?headers,
    });
    if (upper != 'GET') request.body = jsonEncode(body ?? const {});
    try {
      final sent = await _client.send(request).timeout(timeout);
      final res = await http.Response.fromStream(sent);
      if (res.statusCode == 401 || res.statusCode == 403)
        throw const AuthException();
      final text = utf8.decode(res.bodyBytes, allowMalformed: true);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ServerException(
          _errorMessage(text) ?? 'HTTP ${res.statusCode}',
          statusCode: res.statusCode,
        );
      }
      if (text.trim().isEmpty) return null;
      try {
        return jsonDecode(text);
      } on FormatException {
        throw const ParseException('JSON inválido');
      }
    } on SocketException catch (e) {
      throw NetworkException(e.message);
    } on TimeoutException {
      throw const NetworkException('Tempo esgotado');
    } on http.ClientException catch (e) {
      throw NetworkException(e.message);
    }
  }

  String? _errorMessage(String text) {
    try {
      final json = jsonDecode(text);
      if (json is Map && json['message'] is String)
        return json['message'] as String;
    } catch (_) {}
    return null;
  }

  @override
  Future<String> getText(Uri uri) async {
    try {
      final res = await _client.get(uri, headers: _headers).timeout(timeout);
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw const AuthException();
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ServerException(
          'HTTP ${res.statusCode}',
          statusCode: res.statusCode,
        );
      }
      return utf8.decode(res.bodyBytes, allowMalformed: true);
    } on SocketException catch (e) {
      throw NetworkException(e.message);
    } on TimeoutException {
      throw const NetworkException('Tempo esgotado');
    } on http.ClientException catch (e) {
      throw NetworkException(e.message);
    }
  }
}
