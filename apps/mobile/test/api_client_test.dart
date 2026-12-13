import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:escola_musica/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final base = Uri.parse('https://api.example');

  ApiClient clientWith(MockClient mock, {AccessToken? token, Duration timeout = const Duration(seconds: 15)}) =>
      ApiClient(
        baseUrl: base,
        accessToken: token ?? ({bool refresh = false}) async => 'token-1',
        client: mock,
        timeout: timeout,
      );

  test('sends the session token and reads the JSON answer', () async {
    late http.Request sent;
    final api = clientWith(MockClient((request) async {
      sent = request;
      return http.Response(jsonEncode({'name': 'Gildo', 'role': 'owner'}), 200,
          headers: {'content-type': 'application/json'});
    }));

    final me = await api.getJson('/profile');

    expect(sent.url, Uri.parse('https://api.example/profile'));
    expect(sent.headers['Authorization'], 'Bearer token-1');
    expect(me, {'name': 'Gildo', 'role': 'owner'});
  });

  test('sends the active role when there is one', () async {
    final headers = <String?>[];
    final api = clientWith(MockClient((request) async {
      headers.add(request.headers['X-Role']);
      return http.Response('{}', 200);
    }));

    await api.getJson('/profile');
    api.role = 'teacher';
    await api.getJson('/profile');

    expect(headers, [null, 'teacher']);
  });

  test('reads accents in the answer as UTF-8', () async {
    final api = clientWith(MockClient((_) async => http.Response.bytes(utf8.encode('{"name":"João"}'), 200)));
    expect(await api.getJson('/profile'), {'name': 'João'});
  });

  test('on 401 renews the token once and tries again', () async {
    final tokens = <String?>[];
    var refreshed = false;
    final api = clientWith(
      MockClient((request) async {
        tokens.add(request.headers['Authorization']);
        return request.headers['Authorization'] == 'Bearer fresh'
            ? http.Response('{"name":"Gildo"}', 200)
            : http.Response('', 401);
      }),
      token: ({bool refresh = false}) async {
        if (refresh) refreshed = true;
        return refresh ? 'fresh' : 'old';
      },
    );

    expect(await api.getJson('/profile'), {'name': 'Gildo'});
    expect(refreshed, isTrue);
    expect(tokens, ['Bearer old', 'Bearer fresh']);
  });

  test('a second 401 becomes an ApiException', () async {
    var calls = 0;
    final api = clientWith(MockClient((_) async {
      calls++;
      return http.Response('', 401);
    }));

    await expectLater(api.getJson('/profile'), throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)));
    expect(calls, 2);
  });

  test('without a session no token is sent', () async {
    late http.Request sent;
    final api = clientWith(
      MockClient((request) async {
        sent = request;
        return http.Response('', 401);
      }),
      token: ({bool refresh = false}) async => null,
    );

    await expectLater(api.getJson('/profile'), throwsA(isA<ApiException>()));
    expect(sent.headers.containsKey('Authorization'), isFalse);
  });

  test('keeps the message the API sends with an error', () async {
    final api = clientWith(MockClient((_) async =>
        http.Response.bytes(utf8.encode('{"message":"Essa matrícula já foi encerrada."}'), 409)));

    await expectLater(
      api.getJson('/enrollments/1'),
      throwsA(isA<ApiException>()
          .having((e) => e.statusCode, 'status', 409)
          .having((e) => e.message, 'message', 'Essa matrícula já foi encerrada.')),
    );
  });

  test('an error without a JSON body has no message', () async {
    final api = clientWith(MockClient((_) async => http.Response('Internal Server Error', 500)));

    await expectLater(
      api.getJson('/profile'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500).having((e) => e.message, 'message', isNull)),
    );
  });

  test('a slow answer times out', () async {
    final api = clientWith(
      MockClient((_) => Completer<http.Response>().future),
      timeout: const Duration(milliseconds: 10),
    );

    await expectLater(api.getJson('/profile'), throwsA(isA<TimeoutException>()));
  });

  test('posts a JSON body and reads an empty answer as an empty map', () async {
    late http.Request sent;
    final api = clientWith(MockClient((request) async {
      sent = request;
      return http.Response('', 204);
    }));

    final answer = await api.postJson('/invoices/1/payment', {'method': 'pix'});

    expect(sent.method, 'POST');
    expect(sent.headers['Content-Type'], contains('application/json'));
    expect(jsonDecode(sent.body), {'method': 'pix'});
    expect(answer, isEmpty);
  });

  test('deletes and reads the JSON answer', () async {
    late http.Request sent;
    final api = clientWith(MockClient((request) async {
      sent = request;
      return http.Response(jsonEncode({'payoutKept': true}), 200);
    }));

    final answer = await api.deleteJson('/invoices/1/payment');

    expect(sent.method, 'DELETE');
    expect(answer['payoutKept'], true);
  });

  test('reads bytes, and no content as null', () async {
    final api = clientWith(MockClient((request) async =>
        request.url.path == '/empty' ? http.Response('', 204) : http.Response.bytes([1, 2, 3], 200)));

    expect(await api.getBytes('/logo'), [1, 2, 3]);
    expect(await api.getBytes('/empty'), isNull);
  });

  test('sends bytes with their content type', () async {
    late http.Request sent;
    final api = clientWith(MockClient((request) async {
      sent = request;
      return http.Response('', 204);
    }));

    await api.putBytes('/school/logo', Uint8List.fromList([9, 8]), 'image/png');

    expect(sent.method, 'PUT');
    expect(sent.headers['Content-Type'], 'image/png');
    expect(sent.bodyBytes, [9, 8]);
    expect(sent.headers['Authorization'], 'Bearer token-1');
  });
}
