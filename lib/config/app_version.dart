/// Версия приложения. Держим её в коде, а не в pubspec, чтобы клиент мог
/// сравнить себя с минимальной версией из админ-панели без лишних плагинов.
abstract final class AppVersion {
  static const String current = '1.0.4';
  static const int build = 5;

  /// Сравнение версий вида «1.2.10» > «1.2.9». Возвращает -1, 0 или 1.
  static int compare(String a, String b) {
    final left = _parts(a);
    final right = _parts(b);
    final length = left.length > right.length ? left.length : right.length;
    for (var i = 0; i < length; i++) {
      final l = i < left.length ? left[i] : 0;
      final r = i < right.length ? right[i] : 0;
      if (l != r) return l > r ? 1 : -1;
    }
    return 0;
  }

  static List<int> _parts(String version) => version
      .split('.')
      .map((chunk) => int.tryParse(chunk.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .toList();
}
