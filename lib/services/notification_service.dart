import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'plant_data_service.dart';
import 'realtime_service.dart';
import 'web_push_service.dart';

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
  bool _fcmReady = false;
  bool _foreground = true;
  bool _refreshBound = false;
  String? _activeChatId;

  /// Готовы ли push через Firebase (нужны ключи на сервере и в приложении).
  bool get pushEnabled => _fcmReady;

  /// Чат, который прямо сейчас открыт на экране. Для него уведомление не нужно.
  void setActiveChat(String? chatId) => _activeChatId = chatId;

  StreamSubscription<Map<String, dynamic>>? _messagesSub;

  /// Подписка на сообщения из сокета: пока приложение запущено, уведомления
  /// показываем сами и не зависим от push-сервера.
  void attachRealtime() {
    _messagesSub ??= RealtimeService.instance.messages.listen((payload) {
      final chatId = payload['chatId'];
      if (chatId is! String || chatId.isEmpty) return;
      if (payload['senderId'] == PlantDataService.instance.currentUserId) return;

      final senderName = payload['senderName'];
      final chatName = payload['chatName'];
      final preview = payload['preview'];

      showIncoming(
        chatId: chatId,
        title: chatName is String && chatName.isNotEmpty
            ? '$chatName · ${senderName is String ? senderName : 'PLANT'}'
            : (senderName is String && senderName.isNotEmpty ? senderName : 'PLANT'),
        body: preview is String && preview.isNotEmpty ? preview : 'Новое сообщение',
      );
    });
  }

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

  /// Инициализация локальных уведомлений и, если получится, Firebase.
  ///
  /// Локальные уведомления поднимаются всегда: они не требуют ключей Firebase
  /// и показывают сообщения, пришедшие по сокету, пока приложение запущено.
  /// Firebase нужен только для push при закрытом приложении — если ключей нет,
  /// метод вернёт false, а остальное продолжит работать.
  Future<bool> init() async {
    if (_initialized) return _fcmReady;

    // На вебе нет ни локальных уведомлений, ни FCM: там уведомления приходят
    // через service worker (Web Push), см. WebPushService.
    if (kIsWeb) {
      _initialized = true;
      return false;
    }

    await _initLocal();
    _initialized = true;

    _fcmReady = await _initFirebase();
    if (_fcmReady) {
      await _requestPermissions();
    }
    return _fcmReady;
  }

  Future<void> _initLocal() async {
    if (kIsWeb) return;
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _local.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (response) {
        final target = response.payload;
        if (target != null && target.isNotEmpty) {
          _openChatController.add(target);
        }
      },
    );

    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
  }

  Future<bool> _initFirebase() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Приложение открыто — FCM баннер не показывает, показываем сами.
      FirebaseMessaging.onMessage.listen(_onForegroundMessage);

      // Нажатие на уведомление, когда приложение было в фоне.
      FirebaseMessaging.onMessageOpenedApp.listen(_onMessageOpened);

      // Приложение запущено именно нажатием на уведомление (было закрыто).
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        _onMessageOpened(initial);
      }
      return true;
    } catch (e, stack) {
      debugPrint('Firebase недоступен, push отключены: $e\n$stack');
      return false;
    }
  }

  Future<void> _requestPermissions() async {
    if (kIsWeb) return;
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
    if (!_fcmReady) return;
    try {
      if (!await _waitForApnsToken()) return;

      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await _uploadToken(token);

      // Токен может обновиться (переустановка, восстановление и т.п.).
      if (!_refreshBound) {
        _refreshBound = true;
        FirebaseMessaging.instance.onTokenRefresh.listen(_uploadToken);
      }
    } catch (e) {
      debugPrint('registerToken failed: $e');
    }
  }

  /// На iOS FCM-токен можно запросить только после того, как система выдала
  /// APNs-токен — иначе вызов падает или возвращает null. Ждём его с таймаутом.
  Future<bool> _waitForApnsToken() async {
    if (kIsWeb || !Platform.isIOS) return true;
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
      final platform = kIsWeb
          ? 'web'
          : Platform.isIOS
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
    if (!_fcmReady) return;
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

  /// Показать уведомление о сообщении, пришедшем по сокету.
  /// Работает без Firebase, пока приложение запущено (в том числе в фоне,
  /// пока система не выгрузила процесс).
  Future<void> showIncoming({
    required String chatId,
    required String title,
    required String body,
  }) async {
    if (!_initialized) return;
    if (chatId.isEmpty) return;
    // Чат открыт на экране — уведомление только мешает.
    if (_foreground && chatId == _activeChatId) return;

    if (kIsWeb) {
      WebPushService.showLocal(title: title, body: body);
      return;
    }

    try {
      await _local.show(
        chatId.hashCode ^ DateTime.now().millisecondsSinceEpoch,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: chatId,
      );
    } catch (e) {
      debugPrint('showIncoming failed: $e');
    }
  }

  /// Приложение на переднем плане: Android не показывает баннер автоматически.
  void _onForegroundMessage(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;
    final target = _payloadFor(message);
    if (target == null) return;

    showIncoming(
      chatId: target,
      title: notification.title ?? 'PLANT',
      body: notification.body ?? '',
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
