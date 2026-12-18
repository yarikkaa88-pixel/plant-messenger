import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/models/plant_call.dart';

void main() {
  test('длительность показывается как на часах', () {
    expect(formatCallDuration(0), '0:00');
    expect(formatCallDuration(7), '0:07');
    expect(formatCallDuration(127), '2:07');
    expect(formatCallDuration(3600), '1:00:00');
    expect(formatCallDuration(3725), '1:02:05');
  });

  test('запись истории разбирается из ответа сервера', () {
    final call = PlantCall.fromJson({
      'id': 'c1',
      'chatId': 'chat-1',
      'kind': 'video',
      'status': 'ended',
      'outgoing': true,
      'startedAt': '2026-12-18T09:00:00.000Z',
      'durationSec': 42,
      'peer': {
        'id': 'u2',
        'nickname': 'Боря',
        'tag': 'borya',
        'avatarColor': 2976562,
        'avatarPath': null,
      },
    });

    expect(call.peer.nickname, 'Боря');
    expect(call.video, isTrue);
    expect(call.outgoing, isTrue);
    expect(call.durationSec, 42);
    expect(call.chatId, 'chat-1');
    expect(call.missed, isFalse);
    expect(call.startedAt.isUtc, isFalse);
  });

  test('пропущенный входящий отличается от принятого', () {
    PlantCall parse(String status, bool outgoing) => PlantCall.fromJson({
      'id': 'c',
      'kind': 'audio',
      'status': status,
      'outgoing': outgoing,
      'startedAt': '2026-12-18T09:00:00.000Z',
      'durationSec': 0,
      'peer': {'id': 'u', 'nickname': 'N', 'tag': 'n'},
    });

    expect(parse('missed', false).missed, isTrue);
    expect(parse('declined', false).missed, isTrue);
    expect(parse('ended', false).missed, isFalse);
    expect(parse('canceled', true).missed, isFalse);
  });

  test('неизвестный формат не роняет список', () {
    final call = PlantCall.fromJson({
      'id': 'c9',
      'peer': {'id': 'u3', 'nickname': 'Кто-то'},
      'startedAt': 'не дата',
    });

    expect(call.status, 'ended');
    expect(call.outgoing, isTrue);
    expect(call.durationSec, 0);
    expect(call.peer.tag, '');
  });
}
