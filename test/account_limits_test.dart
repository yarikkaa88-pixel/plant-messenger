import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_application_1/config/user_limits.dart';
import 'package:flutter_application_1/screens/register_screen.dart';
import 'package:flutter_application_1/widgets/delete_account_dialog.dart';
import 'package:flutter_application_1/widgets/plant_input.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('лимиты полей', () {
    test('серверные и клиентские ограничения совпадают', () {
      expect(kNicknameMaxLength, 40);
      expect(kTagMinLength, 3);
      expect(kTagMaxLength, 10);
    });

    testWidgets('PlantInput не пускает больше лимита', (tester) async {
      final controller = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlantInput(hint: 'Тег', controller: controller, maxLength: 10),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'a' * 25);
      await tester.pump();

      expect(controller.text.length, 10);
    });

    testWidgets('в форме регистрации имя ограничено 40 символами', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));

      final nameField = find.widgetWithText(PlantInput, 'Имя (до 40 символов)');
      expect(nameField, findsOneWidget);

      await tester.enterText(nameField, 'я' * 60);
      await tester.pump();

      final input = tester.widget<PlantInput>(nameField);
      expect(input.maxLength, kNicknameMaxLength);
      expect(input.controller!.text.length, kNicknameMaxLength);
    });

    testWidgets('в форме регистрации тег ограничен 10 символами', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));

      final tagField = find.widgetWithText(PlantInput, 'Тег (a-z, 0-9, 3–10)');
      await tester.enterText(tagField, 'abcdefghijklmno');
      await tester.pump();

      final input = tester.widget<PlantInput>(tagField);
      expect(input.maxLength, kTagMaxLength);
      expect(input.controller!.text.length, kTagMaxLength);
    });
  });

  group('удаление аккаунта', () {
    test('ответ account_deleted просит клиент выйти', () async {
      var loggedOut = false;
      ApiClient.onAccountDeleted = () => loggedOut = true;

      final client = ApiClient(
        client: MockClient((request) async => http.Response(
              jsonEncode({'error': 'account_deleted'}),
              401,
            )),
      );
      client.setToken('живой-до-удаления');

      await expectLater(client.getJson('/api/auth/me'), throwsA(isA<ApiException>()));
      expect(loggedOut, isTrue);
      ApiClient.onAccountDeleted = null;
    });

    testWidgets('подтверждение возвращает true', (tester) async {
      var result = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result = await confirmDeleteAccount(context),
                child: const Text('удалить'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('удалить'));
      await tester.pumpAndSettle();
      expect(find.text('Удалить аккаунт?'), findsOneWidget);
      expect(find.textContaining('навсегда'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Удалить'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });

    testWidgets('отмена оставляет аккаунт на месте', (tester) async {
      var result = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result = await confirmDeleteAccount(context),
                child: const Text('удалить'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('удалить'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(result, isFalse);
    });
  });
}
