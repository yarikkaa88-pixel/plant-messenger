import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../config/app_version.dart';
import 'api_client.dart';

/// Настройки, которыми управляет админ-панель: обслуживание, обязательное
/// обновление и общее уведомление.
@immutable
class AppConfig {
  const AppConfig({
    this.maintenance = false,
    this.maintenanceMessage = 'Приложение временно недоступно — идут технические работы.',
    this.forceUpdate = false,
    this.minVersionAndroid = '1.0.0',
    this.minVersionIos = '1.0.0',
    this.announcementEnabled = false,
    this.announcement = '',
    this.latestVersion,
  });

  final bool maintenance;
  final String maintenanceMessage;
  final bool forceUpdate;
  final String minVersionAndroid;
  final String minVersionIos;
  final bool announcementEnabled;
  final String announcement;
  final String? latestVersion;

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    final announcement = json['announcement'] as Map<String, dynamic>?;
    final minVersion = json['minVersion'] as Map<String, dynamic>?;
    final latest = json['latest'] as Map<String, dynamic>?;
    final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
    final release = latest?[platform] as Map<String, dynamic>?;
    return AppConfig(
      maintenance: json['maintenance'] as bool? ?? false,
      maintenanceMessage:
          json['maintenanceMessage'] as String? ?? 'Приложение временно недоступно — идут технические работы.',
      forceUpdate: json['forceUpdate'] as bool? ?? false,
      minVersionAndroid: minVersion?['android'] as String? ?? '1.0.0',
      minVersionIos: minVersion?['ios'] as String? ?? '1.0.0',
      announcementEnabled: announcement?['enabled'] as bool? ?? false,
      announcement: announcement?['text'] as String? ?? '',
      latestVersion: release?['version'] as String?,
    );
  }

  String get minVersion => defaultTargetPlatform == TargetPlatform.iOS ? minVersionIos : minVersionAndroid;

  /// Обновление обязательно, если админ включил флаг и наша версия ниже минимальной.
  bool get updateRequired => forceUpdate && AppVersion.compare(minVersion, AppVersion.current) > 0;

  bool get hasAnnouncement => announcementEnabled && announcement.trim().isNotEmpty;
}

/// Слушает изменения, чтобы экран-«ворота» пересобирался сам, когда режим
/// обслуживания включают или снимают.
class AppConfigService extends ChangeNotifier {
  AppConfigService._();

  static final AppConfigService instance = AppConfigService._();

  final ApiClient _api = ApiClient();

  AppConfig _config = const AppConfig();
  bool _loaded = false;
  Timer? _timer;

  AppConfig get config => _config;
  bool get loaded => _loaded;

  /// Ссылка на страницу загрузки: она живёт на том же домене, что и API.
  String get downloadUrl => ApiConfig.baseUrl;

  /// Раз в минуту перечитываем флаги: так включённые «техработы» и баннер
  /// доходят до всех открытых приложений, а не только до тех, что стартовали.
  void startAutoRefresh() {
    _timer ??= Timer.periodic(const Duration(seconds: 60), (_) => load());
  }

  Future<void> load() async {
    try {
      final json = await _api.getJson('/api/app/config');
      _config = AppConfig.fromJson(json);
      _loaded = true;
      notifyListeners();
    } catch (_) {
      // Сервер недоступен — работаем с настройками по умолчанию, приложение
      // не должно блокироваться из-за недоступной админки.
    }
  }
}
