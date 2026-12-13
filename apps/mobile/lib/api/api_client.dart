import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

typedef AccessToken = Future<String?> Function({bool refresh});

class ApiException implements Exception {
  const ApiException(this.statusCode, {this.message});

  final int statusCode;
  final String? message;

  @override
  String toString() => 'ApiException($statusCode${message == null ? '' : ': $message'})';
}

class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.accessToken,
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final Uri baseUrl;
  final AccessToken accessToken;
  final Duration timeout;
  final http.Client _client;
  String? role;

  Future<Map<String, dynamic>> getJson(String path) async {
    final body = await _send('GET', path);
    return jsonDecode(body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> postJson(String path, [Map<String, dynamic>? body]) => _sendJson('POST', path, body);

  Future<Map<String, dynamic>> putJson(String path, Map<String, dynamic> body) => _sendJson('PUT', path, body);

  Future<Uint8List?> getBytes(String path) async {
    final response = await _sendRaw('GET', path);
    return response.statusCode == 204 ? null : response.bodyBytes;
  }

  Future<void> putBytes(String path, Uint8List bytes, String contentType) =>
      _sendRaw('PUT', path, bytes: bytes, contentType: contentType);

  Future<Map<String, dynamic>> deleteJson(String path) => _sendJson('DELETE', path);

  Future<Map<String, dynamic>> _sendJson(String method, String path, [Map<String, dynamic>? body]) async {
    final text = await _send(method, path, body);
    return text.trim().isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>;
  }

  Future<String> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final response = await _sendRaw(method, path, json: body);
    return utf8.decode(response.bodyBytes);
  }

  Future<http.Response> _sendRaw(
    String method,
    String path, {
    Map<String, dynamic>? json,
    Uint8List? bytes,
    String? contentType,
  }) async {
    var response = await _request(method, path, await accessToken(), json, bytes, contentType);
    if (response.statusCode == 401) {
      final fresh = await accessToken(refresh: true);
      if (fresh != null) response = await _request(method, path, fresh, json, bytes, contentType);
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return response;
    throw ApiException(response.statusCode, message: _messageOf(response));
  }

  Future<http.Response> _request(
    String method,
    String path,
    String? token,
    Map<String, dynamic>? json,
    Uint8List? bytes,
    String? contentType,
  ) {
    final request = http.Request(method, baseUrl.resolve(path));
    if (json != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(json);
    }
    if (bytes != null) {
      request.headers['Content-Type'] = contentType ?? 'application/octet-stream';
      request.bodyBytes = bytes;
    }
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (role != null) request.headers['X-Role'] = role!;
    return _client.send(request).then(http.Response.fromStream).timeout(timeout);
  }

  String? _messageOf(http.Response response) {
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      final message = body is Map ? body['message'] : null;
      return message is String && message.trim().isNotEmpty ? message : null;
    } on FormatException {
      return null;
    }
  }
}
