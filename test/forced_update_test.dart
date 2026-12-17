import 'package:flutter/material.dart';
import 'package:flutter_application_1/widgets/forced_update_dialog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester tester, {VoidCallback? onRetry, VoidCallback? onDownload}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => ForcedUpdateDialog(
                    version: '9.9.9',
                    onRetry: onRetry ?? () {},
                    onDownload: onDownload ?? () {},
                  ),
                ),
                child: const Text('Открыть'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();
  }

  testWidgets('окно показывает версию и не закрывается тапом мимо', (tester) async {
    await show(tester);

    expect(find.text('Нужно обновить PLANT'), findsOneWidget);
    expect(find.textContaining('9.9.9'), findsOneWidget);

    // Тап по затемнению и системная «назад» окно не закрывают.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Нужно обновить PLANT'), findsOneWidget);

    final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
    await widgetsAppState.didPopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Нужно обновить PLANT'), findsOneWidget);
  });

  testWidgets('кнопки «Скачать» и «Проверить снова» вызывают обработчики', (tester) async {
    var downloads = 0;
    var retries = 0;
    await show(tester, onDownload: () => downloads++, onRetry: () => retries++);

    await tester.tap(find.text('Скачать'));
    await tester.pumpAndSettle();
    expect(downloads, 1);

    await tester.tap(find.text('Проверить снова'));
    await tester.pumpAndSettle();
    expect(retries, 1);
  });
}
