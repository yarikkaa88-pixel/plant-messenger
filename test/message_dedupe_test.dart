import 'dart:convert';

import 'package:flutter_application_1/models/plant_message.dart';
import 'package:flutter_application_1/services/api_client.dart';
import 'package:flutter_application_1/services/plant_data_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _chatJson(List<Map<String, dynamic>> messages) => {
  'id': 'chat-1',
  'participantIds': ['me', 'other'],
  'ownerId': 'me',
  'avatarPath': null,
  'adminIds': <String>[],
  'messages': messages,
};

Map<String, dynamic> _message(String id, int minute) => {
  'id': id,
  'chatId': 'chat-1',
  'senderId': 'me',
  'type': 'text',
  'content': 'text $id',
  'fileName': null,
  'sentAt': DateTime.utc(2026, 1, 1, 12, minute).toIso8601String(),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, dynamic> payload;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    payload = _chatJson([]);
  });

  Future<PlantDataService> service() async {
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(
      client: MockClient((request) async {
        return http.Response(jsonEncode(payload), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );
    return PlantDataService(prefs, api);
  }

  test('loadChatMessages keeps a single copy of a repeated message', () async {
    payload = _chatJson([_message('a', 1), _message('b', 2), _message('b', 2)]);

    final data = await service();
    await data.loadChatMessages('chat-1');

    final messages = data.getChatById('chat-1')!.messages;
    expect(messages.map((m) => m.id), ['a', 'b']);
  });

  test('messages are ordered by time even if the server sends them shuffled', () async {
    payload = _chatJson([_message('b', 5), _message('a', 1)]);

    final data = await service();
    await data.loadChatMessages('chat-1');

    expect(data.getChatById('chat-1')!.messages.map((m) => m.id), ['a', 'b']);
  });

  test('sendMessage does not add a message the socket refresh already stored', () async {
    final prefs = await SharedPreferences.getInstance();
    var stored = [_message('a', 1)];
    final api = ApiClient(
      client: MockClient((request) async {
        final headers = {'content-type': 'application/json; charset=utf-8'};
        if (request.method == 'GET') {
          return http.Response(jsonEncode(_chatJson(stored)), 200, headers: headers);
        }
        final created = _message('b', 2);
        stored = [...stored, created];
        return http.Response(jsonEncode(created), 201, headers: headers);
      }),
    );

    final data = PlantDataService(prefs, api);
    await data.loadChatMessages('chat-1');

    // Сокет успевает перечитать чат и уже содержит новое сообщение, пока
    // ответ на POST ещё не пришёл.
    await data.loadChatMessages('chat-1');
    await data.sendMessage(chatId: 'chat-1', type: MessageType.text, content: 'text b');

    final messages = data.getChatById('chat-1')!.messages;
    expect(messages.where((m) => m.id == 'b').length, 1);
  });
}
