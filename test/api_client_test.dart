import 'dart:convert';

import 'package:expensetracker/core/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const base = 'https://gw.test';
const networkMsg = "Can't reach server. Check your connection and try again.";

ApiClient clientWith(MockClientHandler handler, {String? token, Duration? timeout}) =>
    ApiClient(baseUrl: base, client: MockClient(handler), timeout: timeout ?? const Duration(seconds: 60))
      ..token = token;

Future<ApiException> thrown(Future<Object?> f) async {
  try {
    await f;
  } on ApiException catch (e) {
    return e;
  }
  fail('expected ApiException');
}

void main() {
  test('GET builds url, sends Bearer, decodes body', () async {
    late http.Request seen;
    final c = clientWith((r) async {
      seen = r;
      return http.Response('{"success":true,"data":[]}', 200);
    }, token: 't');
    final res = await c.get('/v1/api/expenses', query: {'page': '2'});
    expect(seen.url, Uri.parse('https://gw.test/v1/api/expenses?page=2'));
    expect(seen.headers['Authorization'], 'Bearer t');
    expect(res, {'success': true, 'data': []});
  });

  test('no token → no Authorization header', () async {
    late http.Request seen;
    final c = clientWith((r) async {
      seen = r;
      return http.Response('{}', 200);
    });
    await c.get('/x');
    expect(seen.headers.containsKey('Authorization'), isFalse);
  });

  test('POST sends JSON body with content-type', () async {
    late http.Request seen;
    final c = clientWith((r) async {
      seen = r;
      return http.Response('{"success":true}', 201);
    });
    await c.post('/x', {'a': 1});
    expect(seen.method, 'POST');
    expect(seen.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(seen.body), {'a': 1});
  });

  test('400 → ApiException with API error', () async {
    final c = clientWith((_) async => http.Response('{"success":false,"error":"Amount must be positive"}', 400));
    final e = await thrown(c.post('/x', {}));
    expect(e.status, 400);
    expect(e.message, 'Amount must be positive');
  });

  test('401 with token → onUnauthorized once, throws 401', () async {
    var calls = 0;
    final c = clientWith((_) async => http.Response('{"success":false,"error":"Invalid token"}', 401), token: 't')
      ..onUnauthorized = () => calls++;
    final e = await thrown(c.get('/x'));
    expect(e.status, 401);
    expect(calls, 1);
  });

  test('401 without token → onUnauthorized NOT called', () async {
    var calls = 0;
    final c = clientWith((_) async => http.Response('{"success":false,"error":"Invalid email or password"}', 401))
      ..onUnauthorized = () => calls++;
    final e = await thrown(c.post('/v1/api/auth/login', {}));
    expect(e.message, 'Invalid email or password');
    expect(calls, 0);
  });

  test('auth service errors use "message" instead of "error"', () async {
    final bad = clientWith((_) async => http.Response('{"success":false,"message":"Invalid credentials"}', 401));
    expect((await thrown(bad.post('/v1/api/auth/login', {}))).message, 'Invalid credentials');
    final missing = clientWith((_) async => http.Response('{"success":false,"message":"Email and password are required"}', 400));
    expect((await thrown(missing.post('/v1/api/auth/login', {}))).message, 'Email and password are required');
  });

  test('403 → gateway message', () async {
    final c = clientWith((_) async => http.Response('{"success":false,"error":"Forbidden"}', 403));
    final e = await thrown(c.get('/x'));
    expect(e.message, 'Server configuration error (must go through gateway)');
  });

  test('502 HTML body → Request failed (502)', () async {
    final c = clientWith((_) async => http.Response('<html>Bad Gateway</html>', 502));
    final e = await thrown(c.get('/x'));
    expect(e.status, 502);
    expect(e.message, 'Request failed (502)');
  });

  test('ClientException → network message, status null', () async {
    final c = clientWith((_) async => throw http.ClientException('boom'));
    final e = await thrown(c.get('/x'));
    expect(e.status, isNull);
    expect(e.message, networkMsg);
  });

  test('timeout → network message', () async {
    final c = clientWith((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return http.Response('{}', 200);
    }, timeout: const Duration(milliseconds: 10));
    final e = await thrown(c.get('/x'));
    expect(e.message, networkMsg);
  });
}
