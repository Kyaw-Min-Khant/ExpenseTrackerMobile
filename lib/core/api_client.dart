// http wrapper: base URL, Bearer token, timeout, error mapping.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  const ApiException(this.status, this.message);
  final int? status;
  final String message;

  @override
  String toString() => message;
}

/// User-facing text for any error a call can throw.
String errorText(Object e) =>
    e is ApiException ? e.message : 'Something went wrong. Try again.';

const _networkMessage =
    "Can't reach server. Check your connection and try again.";

class ApiClient {
  ApiClient({
    required this.baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final Duration timeout;
  final http.Client _client;
  String? token;

  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);
  Future<Map<String, dynamic>> post(String path, [Object? body]) =>
      _send('POST', path, body: body);
  Future<Map<String, dynamic>> put(String path, [Object? body]) =>
      _send('PUT', path, body: body);
  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final req = http.Request(
      method,
      Uri.parse('$baseUrl$path').replace(queryParameters: query),
    )..headers['Content-Type'] = 'application/json';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) req.body = jsonEncode(body);

    final http.Response res;
    try {
      res = await (() async => http.Response.fromStream(
        await _client.send(req),
      ))().timeout(timeout);
    } on TimeoutException {
      throw const ApiException(null, _networkMessage);
    } on http.ClientException {
      throw const ApiException(null, _networkMessage);
    } on IOException {
      throw const ApiException(null, _networkMessage);
    }

    Map<String, dynamic>? json;
    try {
      json = res.body.isEmpty
          ? {}
          : jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}

    final status = res.statusCode;
    if (status >= 200 && status < 300 && json != null) return json;
    if (status == 401 && token != null) onUnauthorized?.call();

    // Expense service errors use "error"; the auth service uses "message".
    final apiError = [
      json?['error'],
      json?['message'],
    ].whereType<String>().firstOrNull;
    throw ApiException(status, switch (status) {
      403 => 'Server configuration error (must go through gateway)',
      401 => apiError ?? 'Session expired',
      _ => apiError ?? 'Request failed ($status)',
    });
  }
}
