/// Мобильная заглушка: push на Android и iOS идёт через FCM, браузерных
/// подписок там нет.
abstract final class WebPushService {
  static bool get isSupported => false;

  static String get permission => 'unsupported';

  static Future<bool> subscribe({required String token}) async => false;

  static Future<bool> unsubscribe({required String token}) async => false;

  static Future<bool> hasSubscription() async => false;

  static void showLocal({required String title, required String body}) {}
}
