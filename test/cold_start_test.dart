import 'dart:convert';

import 'package:flutter_application_1/services/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('GET переживает холодный старт Render', () async {
    var calls = 0;
    final client = ApiClient(
      client: MockClient((request) async {
        calls++;
        if (calls < 3) return http.Response('Bad Gateway', 502);
        return http.Response(jsonEncode({'ok': true}), 200);
      }),
    );

    expect(await client.getJson('/api/ping'), {'ok': true});
    expect(calls, 3);
  });

  test('GET не повторяется бесконечно', () async {
    var calls = 0;
    final client = ApiClient(
      client: MockClient((request) async {
        calls++;
        return http.Response('Bad Gateway', 502);
      }),
    );

    await expectLater(client.getJson('/api/ping'), throwsA(isA<ApiException>()));
    expect(calls, 3);
  });
}
