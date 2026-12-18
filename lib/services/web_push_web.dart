import 'dart:js_interop';

import '../config/api_config.dart';

/// Вся работа с браузером (service worker, PushManager, разрешения) живёт в
/// `web/index.html` под именем `plantPush`: так не нужен пакет `web` и не
/// приходится дублировать подписку на двух языках.
@JS('plantPush.isSupported')
external bool _isSupported();

@JS('plantPush.permission')
external String _permission();

@JS('plantPush.hasSubscription')
external JSPromise<JSBoolean> _hasSubscription();

@JS('plantPush.subscribe')
external JSPromise<JSBoolean> _subscribe(JSString apiBase, JSString token);

@JS('plantPush.unsubscribe')
external JSPromise<JSBoolean> _unsubscribe(JSString apiBase, JSString token);

@JS('plantPush.showLocal')
external void _showLocal(JSString title, JSString body);

abstract final class WebPushService {
  static bool get isSupported => _isSupported();

  /// 'granted', 'denied', 'default' или 'unsupported'.
  static String get permission => _permission();

  static Future<bool> subscribe({required String token}) async {
    if (!isSupported) return false;
    final result = await _subscribe(ApiConfig.baseUrl.toJS, token.toJS).toDart;
    return result.toDart;
  }

  static Future<bool> unsubscribe({required String token}) async {
    if (!isSupported) return false;
    final result = await _unsubscribe(ApiConfig.baseUrl.toJS, token.toJS).toDart;
    return result.toDart;
  }

  static Future<bool> hasSubscription() async {
    if (!isSupported) return false;
    final result = await _hasSubscription().toDart;
    return result.toDart;
  }

  /// Уведомление о сообщении, пришедшем по сокету, пока вкладка открыта.
  static void showLocal({required String title, required String body}) {
    if (!isSupported) return;
    _showLocal(title.toJS, body.toJS);
  }
}
