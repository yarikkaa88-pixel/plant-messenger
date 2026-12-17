import 'dart:convert';

import 'package:flutter_application_1/services/api_client.dart';
import 'package:flutter_application_1/services/plant_data_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _message(String id, int minute) => {
  'id': id,
  'chatId': 'chat-1',
  'senderId': 'other',
  'type': 'text',
  'content': 'text $id',
  'sentAt': DateTime.utc(2026, 1, 1, 12, minute).toIso8601String(),
};

Map<String, dynamic> _chatJson(List<Map<String, dynamic>> messages, {required bool hasMore}) => {
  'id': 'chat-1',
  'participantIds': ['me', 'other'],
  'ownerId': 'me',
  'adminIds': <String>[],
  'messages': messages,
  'hasMoreMessages': hasMore,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Map<String, dynamic>> latest;
  late List<Map<String, dynamic>> older;
  var olderRequests = 0;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    latest = [_message('c', 30), _message('d', 40)];
    older = [_message('a', 10), _message('b', 20)];
    olderRequests = 0;
  });

  Future<PlantDataService> service() async {
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(
      client: MockClient((request) async {
        final headers = {'content-type': 'application/json; charset=utf-8'};
        final path = request.url.path;
        if (path == '/api/chats') {
          return http.Response(jsonEncode([_chatJson(latest, hasMore: older.isNotEmpty)]), 200, headers: headers);
        }
        if (path == '/api/chats/chat-1/messages') {
          olderRequests += 1;
          final page = older;
          older = [];
          return http.Response(jsonEncode({'messages': page, 'hasMore': false}), 200, headers: headers);
        }
        return http.Response('{}', 404, headers: headers);
      }),
    );
    return PlantDataService(prefs, api);
  }

  test('старые сообщения догружаются страницей', () async {
    final data = await service();
    await data.refreshChats();
    expect(data.getChatById('chat-1')!.messages.map((m) => m.id), ['c', 'd']);
    expect(data.getChatById('chat-1')!.hasMoreMessages, isTrue);

    await data.loadOlderMessages('chat-1');

    final chat = data.getChatById('chat-1')!;
    expect(chat.messages.map((m) => m.id), ['a', 'b', 'c', 'd']);
    expect(chat.hasMoreMessages, isFalse);
  });

  test('обновление списка не выбрасывает уже загруженную историю', () async {
    final data = await service();
    await data.refreshChats();
    await data.loadOlderMessages('chat-1');

    await data.refreshChats();

    expect(data.getChatById('chat-1')!.messages.map((m) => m.id), ['a', 'b', 'c', 'd']);
    expect(olderRequests, 1);
  });

  test('без остатка истории повторно не запрашиваем', () async {
    final data = await service();
    await data.refreshChats();
    await data.loadOlderMessages('chat-1');
    await data.loadOlderMessages('chat-1');

    expect(olderRequests, 1);
  });
}
