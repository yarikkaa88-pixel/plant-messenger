import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/app_version.dart';
import 'package:flutter_application_1/models/plant_user.dart';
import 'package:flutter_application_1/services/app_config_service.dart';
import 'package:flutter_application_1/widgets/plant_announcement.dart';
import 'package:flutter_application_1/widgets/plant_rank_chip.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppVersion', () {
    test('сравнивает версии по частям', () {
      expect(AppVersion.compare('1.2.0', '1.1.9'), 1);
      expect(AppVersion.compare('1.0.0', '1.0.0'), 0);
      expect(AppVersion.compare('1.0.0', '1.0.1'), -1);
      expect(AppVersion.compare('1.10.0', '1.9.0'), 1);
      expect(AppVersion.compare('2', '1.9.9'), 1);
    });
  });

  group('AppConfig', () {
    test('обязательное обновление включается только при отставании версии', () {
      final blocked = AppConfig.fromJson({
        'forceUpdate': true,
        'minVersion': {'android': '9.9.9', 'ios': '9.9.9'},
      });
      final allowed = AppConfig.fromJson({
        'forceUpdate': true,
        'minVersion': {'android': '0.0.1', 'ios': '0.0.1'},
      });
      final switchedOff = AppConfig.fromJson({
        'forceUpdate': false,
        'minVersion': {'android': '9.9.9', 'ios': '9.9.9'},
      });

      expect(blocked.updateRequired, isTrue);
      expect(allowed.updateRequired, isFalse);
      expect(switchedOff.updateRequired, isFalse);
    });

    test('уведомление показывается только когда есть текст', () {
      expect(const AppConfig(announcementEnabled: true, announcement: '  ').hasAnnouncement, isFalse);
      expect(const AppConfig(announcementEnabled: true, announcement: 'Привет').hasAnnouncement, isTrue);
      expect(const AppConfig(announcement: 'Привет').hasAnnouncement, isFalse);
    });

    test('читает настройки из ответа сервера', () {
      final config = AppConfig.fromJson({
        'maintenance': true,
        'maintenanceMessage': 'Скоро вернёмся',
        'announcement': {'enabled': true, 'text': 'Новая версия'},
        'latest': {'android': {'version': '1.4.0'}, 'ios': {'version': '1.3.0'}},
      });

      expect(config.maintenance, isTrue);
      expect(config.maintenanceMessage, 'Скоро вернёмся');
      expect(config.announcement, 'Новая версия');
      expect(config.latestVersion, isNotNull);
    });
  });

  group('PlantUser', () {
    test('читает звание из ответа сервера', () {
      final user = PlantUser.fromJson({
        'id': '1',
        'nickname': 'anna',
        'tag': 'anna',
        'phone': '+79000000000',
        'rank': 'тестер',
      });
      expect(user.rank, 'тестер');

      final withoutRank = PlantUser.fromJson({
        'id': '2',
        'nickname': 'maxim',
        'tag': 'maxim',
        'phone': '+79000000001',
        'rank': '   ',
      });
      expect(withoutRank.rank, isNull);
    });
  });

  testWidgets('баннер уведомления показывает текст и закрывается', (tester) async {
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlantAnnouncement(text: 'Обновились до 1.2', onClose: () => closed = true),
        ),
      ),
    );

    expect(find.text('Обновились до 1.2'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(closed, isTrue);
  });

  testWidgets('звание отображается рядом с ником', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              Text('anna'),
              PlantRankChip('тестер'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('anna'), findsOneWidget);
    expect(find.text('тестер'), findsOneWidget);
  });
}
