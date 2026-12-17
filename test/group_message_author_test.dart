import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/models/plant_message.dart';
import 'package:flutter_application_1/services/api_client.dart';
import 'package:flutter_application_1/services/plant_data_service.dart';
import 'package:flutter_application_1/widgets/message_bubble.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _author = MessageAuthor(id: 'other', nickname: 'Лена', tag: 'lena');

PlantMessage _message({String id = 'm1', bool mine = false, MessageAuthor? sender}) => PlantMessage(
  id: id,
  chatId: 'c1',
  senderId: mine ? 'me' : 'other',
  type: MessageType.text,
  content: 'привет',
  sentAt: DateTime(2026, 1, 1, 12),
  sender: sender,
);

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

Map<String, dynamic> _messageJson(String id, int minute) => {
  'id': id,
  'chatId': 'chat-1',
  'senderId': 'other',
  'type': 'text',
  'content': 'text $id',
  'sentAt': DateTime.utc(2026, 1, 1, 12, minute).toIso8601String(),
  'sender': {'id': 'other', 'nickname': 'Лена', 'tag': 'lena', 'avatarPath': null},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('автор сообщения', () {
    test('приходит в JSON сообщения', () {
      final message = PlantMessage.fromJson(_messageJson('m1', 10));
      expect(message.sender?.nickname, 'Лена');
      expect(message.sender?.id, 'other');
    });

    test('старое сообщение без автора не ломает разбор', () {
      final json = _messageJson('m1', 10)..remove('sender');
      expect(PlantMessage.fromJson(json).sender, isNull);
    });

    testWidgets('в группе чужое сообщение подписано автором', (tester) async {
      await tester.pumpWidget(
        _wrap(MessageBubble(message: _message(sender: _author), isMine: false, showAuthor: true)),
      );
      expect(find.text('Лена'), findsOneWidget);
    });

    testWidgets('своё сообщение не подписывается даже в группе', (tester) async {
      await tester.pumpWidget(
        _wrap(MessageBubble(message: _message(mine: true, sender: _author), isMine: true, showAuthor: true)),
      );
      expect(find.text('Лена'), findsNothing);
    });

    testWidgets('в личной переписке подписи нет', (tester) async {
      await tester.pumpWidget(_wrap(MessageBubble(message: _message(sender: _author), isMine: false)));
      expect(find.text('Лена'), findsNothing);
    });

    testWidgets('старое сообщение без автора рисуется без подписи', (tester) async {
      await tester.pumpWidget(_wrap(MessageBubble(message: _message(), isMine: false, showAuthor: true)));
      expect(find.text('привет'), findsOneWidget);
    });
  });

  test('поиск личного чата не теряет загруженную историю', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient(
      client: MockClient((request) async {
        const headers = {'content-type': 'application/json; charset=utf-8'};
        if (request.url.path == '/api/chats' && request.method == 'GET') {
          return http.Response(
            jsonEncode([
              {
                'id': 'chat-1',
                'participantIds': ['me', 'other'],
                'messages': [_messageJson('a', 10), _messageJson('b', 20)],
                'hasMoreMessages': true,
              },
            ]),
            200,
            headers: headers,
          );
        }
        // Существующий чат сервер отдаёт короткой карточкой без сообщений.
        return http.Response(
          jsonEncode({'id': 'chat-1', 'participantIds': ['me', 'other'], 'ownerId': 'me', 'adminIds': <String>[]}),
          200,
          headers: headers,
        );
      }),
    );
    final data = PlantDataService(prefs, api);

    await data.refreshChats();
    final chat = await data.getOrCreateChat('other');

    expect(chat.id, 'chat-1');
    expect(chat.messages.map((m) => m.id), ['a', 'b']);
    expect(chat.hasMoreMessages, isTrue);
    expect(data.getChatById('chat-1')!.messages.length, 2);
  });
}
