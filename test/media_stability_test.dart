import 'package:flutter/material.dart';
import 'package:flutter_application_1/models/plant_message.dart';
import 'package:flutter_application_1/services/media_url.dart';
import 'package:flutter_application_1/theme/plant_motion.dart';
import 'package:flutter_application_1/widgets/message_bubble.dart';
import 'package:flutter_test/flutter_test.dart';

PlantMessage _photo(String id, {bool animateIn = false}) => PlantMessage(
  id: id,
  chatId: 'c1',
  senderId: 'u1',
  type: MessageType.photo,
  content: '/api/media/message/$id',
  sentAt: DateTime(2026, 1, 1, 12),
);

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  group('mediaImageProvider', () {
    test('возвращает тот же провайдер для одного пути', () {
      final first = mediaImageProvider('/api/media/message/stable');
      final second = mediaImageProvider('/api/media/message/stable');
      expect(first, isNotNull);
      expect(identical(first, second), isTrue);
    });

    test('провайдер не вытесняется соседними картинками', () {
      final first = mediaImageProvider('/api/media/message/keep');
      for (var i = 0; i < 150; i++) {
        mediaImageProvider('/api/media/message/other-$i');
      }
      expect(identical(mediaImageProvider('/api/media/message/keep'), first), isTrue);
    });
  });

  testWidgets('фото не перезагружается при пересборке пузыря', (tester) async {
    await tester.pumpWidget(_wrap(MessageBubble(message: _photo('m1'), isMine: false)));
    final before = tester.widget<Image>(find.byType(Image)).image;

    await tester.pumpWidget(_wrap(MessageBubble(message: _photo('m1'), isMine: false)));
    final after = tester.widget<Image>(find.byType(Image)).image;

    expect(identical(before, after), isTrue);
  });

  testWidgets('появление со сдвигом — только у свежего сообщения', (tester) async {
    await tester.pumpWidget(_wrap(MessageBubble(message: _photo('m2'), isMine: false)));
    expect(find.byType(FadeSlideIn), findsNothing);

    await tester.pumpWidget(
      _wrap(MessageBubble(message: _photo('m3', animateIn: true), isMine: false, animateIn: true)),
    );
    expect(find.byType(FadeSlideIn), findsOneWidget);
    await tester.pumpAndSettle();
  });
}
