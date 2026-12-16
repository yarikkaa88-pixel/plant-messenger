import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../config/api_config.dart';

/// Приводит путь медиа с сервера к абсолютному адресу.
///
/// Сервер отдаёт либо абсолютный URL (хранилище), либо относительный путь
/// вида `/uploads/...` и `/api/media/...`, либо, для старых записей, data URL.
String? resolveMediaUrl(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  if (raw.startsWith('data:')) return raw;
  if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
  if (raw.startsWith('/')) return '${ApiConfig.baseUrl}$raw';
  return raw;
}

const int _providerCacheLimit = 200;
final Map<String, ImageProvider> _providerCache = <String, ImageProvider>{};

/// Провайдер картинки по пути из сообщения.
///
/// Кэш нужен из-за старых base64-записей: без него каждая пересборка списка
/// заново декодирует всю строку и лента начинает подтормаживать. Провайдер
/// обязан оставаться тем же объектом: новый экземпляр заставляет `Image`
/// заново разрешать поток и на кадр показывать пустоту вместо фото.
ImageProvider? mediaImageProvider(String? raw) {
  final path = resolveMediaUrl(raw);
  if (path == null) return null;

  final cached = _providerCache.remove(path);
  if (cached != null) {
    _providerCache[path] = cached;
    return cached;
  }

  ImageProvider? provider;
  if (path.startsWith('data:')) {
    final comma = path.indexOf(',');
    if (comma == -1) return null;
    provider = MemoryImage(base64Decode(path.substring(comma + 1)));
  } else if (path.startsWith('http')) {
    provider = NetworkImage(path);
  } else if (!kIsWeb) {
    final file = File(path);
    provider = file.existsSync() ? FileImage(file) : null;
  }

  if (provider == null) return null;
  if (_providerCache.length >= _providerCacheLimit) {
    _providerCache.remove(_providerCache.keys.first);
  }
  _providerCache[path] = provider;
  return provider;
}
