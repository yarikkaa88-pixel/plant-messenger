import 'package:shared_preferences/shared_preferences.dart';

import '../config/user_limits.dart';
import '../models/plant_user.dart';
import 'api_client.dart';
import 'plant_data_service.dart';

enum LoginResult {
  success,
  emptyFields,
  userNotFound,
  wrongPassword,
  banned,
  networkError,
}

enum RegisterResult {
  success,
  emptyFields,
  nicknameTaken,
  tagTaken,
  invalidTag,
  nicknameTooLong,
  tagLength,
  phoneTaken,
  networkError,
}

class AuthService {
  AuthService(this._prefs);

  static const _loginKey = 'plant_login';

  final SharedPreferences _prefs;

  static AuthService? _instance;

  static AuthService get instance {
    final service = _instance;
    if (service == null) {
      throw StateError('AuthService не инициализирован.');
    }
    return service;
  }

  static Future<void> init() async {
    _instance = AuthService(await SharedPreferences.getInstance());
  }

  /// Причина бана с сервера, чтобы экран входа показал её как есть.
  String? _lastBanReason;
  String? get lastBanReason => _lastBanReason;

  bool get hasSavedLogin => _prefs.containsKey(_loginKey);
  String? get savedLogin => _prefs.getString(_loginKey);

  Future<RegisterResult> register({
    required String name,
    required String tag,
    required String password,
    required String phone,
  }) async {
    if (name.trim().isEmpty || tag.trim().isEmpty || password.isEmpty || phone.trim().isEmpty) {
      return RegisterResult.emptyFields;
    }
    if (name.trim().length > kNicknameMaxLength) return RegisterResult.nicknameTooLong;
    if (tag.trim().length < kTagMinLength || tag.trim().length > kTagMaxLength) {
      return RegisterResult.tagLength;
    }

    try {
      final data = PlantDataService.instance;
      final response = await data.api.postJson('/api/auth/register', {
        'name': name.trim(),
        'tag': tag.trim(),
        'password': password,
        'phone': phone.trim(),
      });

      final token = response['token'] as String;
      final user = PlantUser.fromJson(response['user'] as Map<String, dynamic>);
      await data.setSession(token: token, user: user);
      await _prefs.setString(_loginKey, tag.trim());
      return RegisterResult.success;
    } on ApiException catch (e) {
      return switch (e.code) {
        'nickname_taken' => RegisterResult.nicknameTaken,
        'tag_taken' => RegisterResult.tagTaken,
        'invalid_tag' => RegisterResult.invalidTag,
        'nickname_too_long' => RegisterResult.nicknameTooLong,
        'tag_too_long' || 'tag_too_short' => RegisterResult.tagLength,
        'phone_taken' => RegisterResult.phoneTaken,
        _ => RegisterResult.networkError,
      };
    } catch (_) {
      return RegisterResult.networkError;
    }
  }

  Future<LoginResult> login({
    required String tag,
    required String password,
  }) async {
    if (tag.trim().isEmpty || password.isEmpty) {
      return LoginResult.emptyFields;
    }

    try {
      final data = PlantDataService.instance;
      final response = await data.api.postJson('/api/auth/login', {
        'tag': tag.trim(),
        'password': password,
      });

      final token = response['token'] as String;
      final user = PlantUser.fromJson(response['user'] as Map<String, dynamic>);
      await data.setSession(token: token, user: user);
      await _prefs.setString(_loginKey, tag.trim());
      return LoginResult.success;
    } on ApiException catch (e) {
      _lastBanReason = e.code == 'banned' ? e.message : null;
      return switch (e.code) {
        'user_not_found' => LoginResult.userNotFound,
        'wrong_password' => LoginResult.wrongPassword,
        'banned' => LoginResult.banned,
        _ => LoginResult.networkError,
      };
    } catch (_) {
      return LoginResult.networkError;
    }
  }

  Future<void> logout() async {
    await PlantDataService.instance.clearSession();
  }
}
