import 'dart:convert';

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

  Future<Map<String, dynamic>> deleteJson(String path) => _sendJson('DELETE', path);

  Future<Map<String, dynamic>> _sendJson(String method, String path, [Map<String, dynamic>? body]) async {
    final text = await _send(method, path, body);
    return text.trim().isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>;
  }

  Future<String> _send(String method, String path, [Map<String, dynamic>? body]) async {
    var response = await _request(method, path, await accessToken(), body);
    if (response.statusCode == 401) {
      final fresh = await accessToken(refresh: true);
      if (fresh != null) response = await _request(method, path, fresh, body);
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return utf8.decode(response.bodyBytes);
    throw ApiException(response.statusCode, message: _messageOf(response));
  }

  Future<http.Response> _request(String method, String path, String? token, [Map<String, dynamic>? body]) {
    final request = http.Request(method, baseUrl.resolve(path));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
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
