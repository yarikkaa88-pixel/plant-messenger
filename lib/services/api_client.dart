import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import 'picked_media.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  /// Вызывается, когда сервер сообщает о блокировке аккаунта: приложение
  /// должно показать причину и выйти, даже если запрос шёл из глубины экранов.
  static void Function(String reason)? onAccountBanned;

  /// Аккаунт удалили из панели, пока приложение работало: токен больше не
  /// годится, клиенту остаётся выйти на экран входа.
  static void Function()? onAccountDeleted;

  final http.Client _client;
  String? _token;
  String? _resolvedBaseUrl;

  String get baseUrl => ApiConfig.baseUrl;

  void setToken(String? token) => _token = token;
  String? get token => _token;

  String? get lastError => null;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (_token != null) 'Authorization': 'Bearer $_token',
  };

  Future<Map<String, dynamic>> postJson(String path, Map<String, dynamic> body) async {
    final resolvedBaseUrl = await _resolveBaseUrl();
    final response = await _client.post(Uri.parse('$resolvedBaseUrl$path'), headers: _headers, body: jsonEncode(body));
    return _parseObject(response);
  }

  Future<Map<String, dynamic>> getJson(String path, {Map<String, String>? query}) async {
    final resolvedBaseUrl = await _resolveBaseUrl();
    final uri = Uri.parse('$resolvedBaseUrl$path').replace(queryParameters: query);
    return _parseObject(await _getWithWake(uri));
  }

  Future<List<dynamic>> getJsonList(String path, {Map<String, String>? query}) async {
    final resolvedBaseUrl = await _resolveBaseUrl();
    final uri = Uri.parse('$resolvedBaseUrl$path').replace(queryParameters: query);
    return _parseList(await _getWithWake(uri));
  }

  /// Бесплатный Render гасит контейнер после 15 минут простоя, и первый запрос
  /// висит до минуты или сразу отдаёт 502. GET повторять безопасно, поэтому
  /// дожидаемся пробуждения сервера и пробуем ещё раз.
  Future<http.Response> _getWithWake(Uri uri) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 45));
        if (attempt < 2 && _isColdStart(response.statusCode)) {
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }
        return response;
      } catch (_) {
        if (attempt >= 2) rethrow;
        await checkHealth();
      }
    }
  }

  static bool _isColdStart(int status) => status == 502 || status == 503 || status == 504;

  Future<Map<String, dynamic>> putJson(String path, Map<String, dynamic> body) async {
    final resolvedBaseUrl = await _resolveBaseUrl();
    final response = await _client.put(Uri.parse('$resolvedBaseUrl$path'), headers: _headers, body: jsonEncode(body));
    return _parseObject(response);
  }

  Future<Map<String, dynamic>> delete(String path, {Map<String, dynamic>? body}) async {
    final resolvedBaseUrl = await _resolveBaseUrl();
    final request = http.Request('DELETE', Uri.parse('$resolvedBaseUrl$path'));
    if (_token != null) {
      request.headers['Authorization'] = 'Bearer $_token';
    }
    request.headers['Content-Type'] = 'application/json';
    if (body != null) request.body = jsonEncode(body);
    final streamed = await _client.send(request);
    final response = await http.Response.fromStream(streamed);
    return _parseObject(response);
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required Map<String, String> fields,
    File? file,
    PickedMedia? media,
    String fileField = 'file',
  }) async {
    final resolvedBaseUrl = await _resolveBaseUrl();
    final request = http.MultipartRequest('POST', Uri.parse('$resolvedBaseUrl$path'));
    if (_token != null) {
      request.headers['Authorization'] = 'Bearer $_token';
    }
    request.fields.addAll(fields);

    if (media != null) {
      request.files.add(http.MultipartFile.fromBytes(
        fileField,
        media.bytes,
        filename: media.name,
        contentType: _mediaTypeFor(media.name),
      ));
    } else if (file != null) {
      request.files.add(await http.MultipartFile.fromPath(fileField, file.path, contentType: _mediaTypeFor(file.path)));
    }

    final streamed = await _client.send(request);
    final response = await http.Response.fromStream(streamed);
    return _parseObject(response);
  }

  /// MIME по расширению: multer на сервере отклоняет аватары без явного типа.
  MediaType _mediaTypeFor(String pathOrName) {
    final ext = pathOrName.split('.').last.toLowerCase();
    MediaType mediaType;
    if (ext == 'jpg' || ext == 'jpeg') {
      mediaType = MediaType('image', 'jpeg');
    } else if (ext == 'png') {
      mediaType = MediaType('image', 'png');
    } else if (ext == 'webp') {
      mediaType = MediaType('image', 'webp');
    } else if (ext == 'gif') {
      mediaType = MediaType('image', 'gif');
    } else if (ext == 'bmp') {
      mediaType = MediaType('image', 'bmp');
    } else if (ext == 'heic' || ext == 'heif') {
      mediaType = MediaType('image', 'heic');
    } else if (ext == 'mp4') {
      mediaType = MediaType('video', 'mp4');
    } else if (ext == 'mov') {
      mediaType = MediaType('video', 'quicktime');
    } else if (ext == 'webm') {
      mediaType = MediaType('video', 'webm');
    } else {
      // Fallback: без явного типа multer может отдать octet-stream,
      // из-за чего бэкенд отклонял аватарки (image_required).
      mediaType = MediaType('application', 'octet-stream');
    }
    return mediaType;
  }

  Map<String, dynamic> _parseObject(http.Response response) {
    final decoded = _decode(response);

    if (response.statusCode >= 400) {
      final error = decoded is Map ? decoded['error'] as String? : null;
      final message = decoded is Map ? decoded['message'] as String? : null;
      _notifyBanned(error, message);
      throw ApiException(message ?? _errorMessage(error, response.statusCode), statusCode: response.statusCode, code: error);
    }

    if (decoded is! Map<String, dynamic>) {
      throw ApiException('Неверный ответ сервера');
    }
    return decoded;
  }

  List<dynamic> _parseList(http.Response response) {
    final decoded = _decode(response);

    if (response.statusCode >= 400) {
      final error = decoded is Map ? decoded['error'] as String? : null;
      final message = decoded is Map ? decoded['message'] as String? : null;
      _notifyBanned(error, message);
      throw ApiException(message ?? _errorMessage(error, response.statusCode), statusCode: response.statusCode, code: error);
    }

    if (decoded is! List) {
      throw ApiException('Неверный ответ сервера');
    }
    return decoded;
  }

  /// Блокировку аккаунта сервер помечает кодом `banned` и присылает причину
  /// в `message`; у бана в канале причины нет — его не путаем с баном аккаунта.
  void _notifyBanned(String? code, String? message) {
    if (code == 'account_deleted') {
      onAccountDeleted?.call();
      return;
    }
    if (code != 'banned' || message == null) return;
    onAccountBanned?.call(message);
  }

  /// Render на холодном старте отдаёт HTML от своего прокси, а не JSON:
  /// такое тело не должно превращаться в FormatException у пользователя.
  dynamic _decode(http.Response response) {
    if (response.body.isEmpty) return <String, dynamic>{};
    try {
      return jsonDecode(response.body);
    } on FormatException {
      if (response.statusCode >= 400) {
        throw ApiException('Сервер недоступен (${response.statusCode})', statusCode: response.statusCode);
      }
      throw ApiException('Неверный ответ сервера', statusCode: response.statusCode);
    }
  }

  String _errorMessage(String? code, int status) {
    return switch (code) {
      'empty_fields' => 'Заполните все поля',
      'user_not_found' => 'Пользователь не найден',
      'wrong_password' => 'Неверный пароль',
      'nickname_taken' => 'Этот ник уже занят',
      'phone_taken' => 'Этот номер уже зарегистрирован',
      'tag_taken' => 'Этот тег уже занят',
      'invalid_tag' => 'Тег должен содержать только строчные английские буквы и цифры',
      'channel_name_taken' => 'Канал с таким названием уже существует',
      'empty_name' => 'Введите название канала',
      'owner_cannot_leave' => 'Владелец не может покинуть свой канал',
      'forbidden' => 'Недостаточно прав для этого действия',
      'banned' => 'Вы заблокированы в этом канале',
      'no_correspondence' => 'Добавить можно только того, с кем уже есть переписка',
      'not_a_group' => 'Это не групповой чат',
      'image_required' => 'Выберите файл изображения',
      'not_found' => 'Не найдено',
      'group_requires_three_users' => 'Для группового чата нужно минимум 3 участника',
      'empty_content' => 'Пустое сообщение',
      'file_too_large' => 'Файл слишком большой — до 25 МБ',
      'upload_failed' => 'Не удалось загрузить файл',
      _ => status == 401 ? 'Ошибка авторизации' : 'Ошибка сервера ($status)',
    };
  }

  Future<bool> checkHealth() async {
    final resolvedBaseUrl = await _resolveBaseUrl();
    // Free-планы хостингов (Render и подобные) засыпают и отвечают до минуты,
    // поэтому даём запас по времени и одну повторную попытку.
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _client
            .get(Uri.parse('$resolvedBaseUrl/api/health'))
            .timeout(const Duration(seconds: 45));
        if (response.statusCode == 200) return true;
      } catch (_) {
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }
    }
    return false;
  }

  Future<String> _resolveBaseUrl() async {
    if (_resolvedBaseUrl != null) return _resolvedBaseUrl!;
    _resolvedBaseUrl = ApiConfig.baseUrl;
    return _resolvedBaseUrl!;
  }
}
