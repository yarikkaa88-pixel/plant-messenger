import 'dart:convert';

import 'package:flutter_application_1/services/api_client.dart';
import 'package:flutter_application_1/services/plant_data_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('чат без профиля собеседника остаётся в списке', () async {
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(
      client: MockClient((request) async {
        final headers = {'content-type': 'application/json; charset=utf-8'};
        if (request.url.path == '/api/chats') {
          return http.Response(
            jsonEncode([
              {
                'id': 'chat-1',
                'participantIds': ['me', 'other'],
                'ownerId': 'me',
                'avatarPath': null,
                'adminIds': <String>[],
                'otherUser': null,
                'messages': <Map<String, dynamic>>[],
              },
            ]),
            200,
            headers: headers,
          );
        }
        return http.Response('{}', 404, headers: headers);
      }),
    );

    final data = PlantDataService(prefs, api);
    await data.refreshChats();

    expect(data.myChats.map((chat) => chat.id), ['chat-1']);
  });
}
