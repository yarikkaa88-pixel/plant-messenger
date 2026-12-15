import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'plant_data_service.dart';

/// Обработчик сообщений, пришедших когда приложение полностью закрыто.
/// Должен быть функцией верхнего уровня (не методом класса) — этого требует FCM:
/// приложение запускается в отдельном изоляте, и только так обработчик доступен.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Здесь можно, например, обновить счётчик непрочитанных в SharedPreferences.
  // Показ уведомления в системном трее берёт на себя сама FCM (для notification-сообщений),
  // поэтому отдельно показывать ничего не нужно.
  debugPrint('FCM (background): ${message.messageId} ${message.data}');
}

/// Единая точка работы с push-уведомлениями.
///
/// Схема: сервер при новом сообщении шлёт FCM-сообщение на токены всех
/// участников чата. Android сам показывает уведомление, когда приложение в фоне
/// или закрыто. Когда приложение открыто, FCM не показывает баннер — тогда мы
/// показываем уведомление сами через flutter_local_notifications.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _foreground = true;

  /// Навигация по нажатию на уведомление.
  /// Эмитит `chatId` или `channelId` (что не пусто) — решает подписчик.
  final _openChatController = StreamController<String>.broadcast();
  Stream<String> get onOpenChat => _openChatController.stream;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'plant_messages',
    'Сообщения PLANT',
    description: 'Уведомления о новых сообщениях и постах в каналах',
    importance: Importance.high,
    playSound: true,
  );

  /// Инициализация Firebase и локальных уведомлений.
  /// Безопасно вызывать, даже если Firebase ещё не настроен — в этом случае
  /// метод вернёт false и уведомления просто не будут работать, но приложение
  /// продолжит запускаться.
  Future<bool> init() async {
    if (_initialized) return true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _local.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
        onDidReceiveNotificationResponse: (response) {
          final chatId = response.payload;
          if (chatId != null && chatId.isNotEmpty) {
            _openChatController.add(chatId);
          }
        },
      );

      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);

      await _requestPermissions();

      // Приложение открыто — показываем уведомление сами.
      FirebaseMessaging.onMessage.listen(_onForegroundMessage);

      // Нажатие на уведомление, когда приложение было в фоне.
      FirebaseMessaging.onMessageOpenedApp.listen(_onMessageOpened);

      // Приложение запущено именно нажатием на уведомление (было закрыто).
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        _onMessageOpened(initial);
      }

      _initialized = true;
      return true;
    } catch (e, stack) {
      debugPrint('NotificationService.init failed: $e\n$stack');
      return false;
    }
  }

  Future<void> _requestPermissions() async {
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (_) {}

    if (Platform.isAndroid) {
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    }
  }

  /// Получить FCM-токен устройства и отправить его на сервер.
  /// Вызывается после входа/регистрации, когда известен токен авторизации.
  Future<void> registerToken() async {
    if (!_initialized) return;
    try {
      if (!await _waitForApnsToken()) return;

      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await _uploadToken(token);

      // Токен может обновиться (переустановка, восстановление и т.п.).
      FirebaseMessaging.instance.onTokenRefresh.listen(_uploadToken);
    } catch (e) {
      debugPrint('registerToken failed: $e');
    }
  }

  /// На iOS FCM-токен можно запросить только после того, как система выдала
  /// APNs-токен — иначе вызов падает или возвращает null. Ждём его с таймаутом.
  Future<bool> _waitForApnsToken() async {
    if (!Platform.isIOS) return true;
    for (var attempt = 0; attempt < 10; attempt++) {
      final apns = await FirebaseMessaging.instance.getAPNSToken();
      if (apns != null) return true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    debugPrint('APNs-токен так и не получен (проверь Push Notifications capability)');
    return false;
  }

  Future<void> _uploadToken(String token) async {
    try {
      final platform = Platform.isIOS
          ? 'ios'
          : Platform.isAndroid
              ? 'android'
              : 'web';
      await PlantDataService.instance.api.postJson('/api/push/register', {
        'token': token,
        'platform': platform,
      });
    } catch (e) {
      debugPrint('push token upload failed: $e');
    }
  }

  /// Отвязать токен от пользователя при выходе из аккаунта.
  Future<void> unregisterToken() async {
    if (!_initialized) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await PlantDataService.instance.api.delete('/api/push/register', body: {
        'token': token,
      });
    } catch (e) {
      debugPrint('push token removal failed: $e');
    }
  }

  /// Приложение на переднем плане: Android не показывает баннер автоматически.
  void _onForegroundMessage(RemoteMessage message) {
    if (!_foreground) return;
    final notification = message.notification;
    if (notification == null) return;

    _local.show(
      notification.hashCode,
      notification.title ?? 'PLANT',
      notification.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: _payloadFor(message),
    );
  }

  /// Цель для перехода: чат или канал — смотря что пришло в data.
  String? _payloadFor(RemoteMessage message) {
    final chatId = message.data['chatId'];
    if (chatId is String && chatId.isNotEmpty) return chatId;
    final channelId = message.data['channelId'];
    if (channelId is String && channelId.isNotEmpty) return channelId;
    return null;
  }

  void _onMessageOpened(RemoteMessage message) {
    final target = _payloadFor(message);
    if (target != null) {
      _openChatController.add(target);
    }
  }

  /// Отслеживание состояния приложения: в фоне FCM показывает уведомление сам,
  /// дублировать его локальным не нужно.
  void setForeground(bool value) => _foreground = value;
}
