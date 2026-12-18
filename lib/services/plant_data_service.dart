import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/plant_call.dart';
import '../models/plant_channel.dart';
import '../models/plant_chat.dart';
import '../models/plant_message.dart';
import '../models/plant_user.dart';
import 'api_client.dart';
import 'picked_media.dart';
import 'notification_service.dart';
import 'realtime_service.dart';

/// Пользовательский сервис данных: авторизация, чаты, каналы, монеты.
/// Почти весь код — внутренний. Поглядите [instance] как единственную точку входа.

class PlantDataService extends ChangeNotifier {
  PlantDataService(this._prefs, this._api);

  /// Размер страницы истории; сервер отдаёт столько же.
  static const int _messagesPageSize = 50;

  static const _tokenKey = 'plant_token';
  static const _userKey = 'plant_user_json';
  static const _onlineKey = 'plant_online';

  final SharedPreferences _prefs;
  final ApiClient _api;

  static PlantDataService? _instance;

  static PlantDataService get instance {
    final service = _instance;
    if (service == null) {
      throw StateError('PlantDataService не инициализирован.');
    }
    return service;
  }

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final api = ApiClient();
    final service = PlantDataService(prefs, api);
    service._listenForBan();

    final token = prefs.getString(_tokenKey);
    if (token != null) {
      api.setToken(token);
      try {
        RealtimeService.instance.connect(token);
      } catch (_) {
        // Игнорируем ошибку подключения при старте
      }
      final userJson = prefs.getString(_userKey);
      if (userJson != null) {
        try {
          service._currentUser = PlantUser.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
        } catch (_) {}
      }
    }

    _instance = service;

    // Проверка связи идёт в фоне: на бесплатном хостинге первый ответ после
    // простоя занимает до минуты, и запуск приложения не должен её ждать.
    unawaited(service._refreshOnline());
  }

  Future<void> _refreshOnline() async {
    final online = await _api.checkHealth();
    if (online == _online) return;
    _online = online;
    await _prefs.setBool(_onlineKey, online);
    notifyListeners();
  }

  PlantUser? _currentUser;
  String? _bannedReason;
  StreamSubscription<String>? _banSub;
  StreamSubscription<String>? _chatDeletedSub;
  List<PlantChat> _chats = [];
  List<PlantChannel> _channels = [];
  final Map<String, PlantUser> _userCache = {};
  bool _loading = false;
  bool _online = true;
  String? _lastError;

  bool get isLoading => _loading;
  String? get lastError => _lastError;
  bool get isOnline => _online;
  String? get currentUserId => _currentUser?.id;
  PlantUser? get currentUser => _currentUser;

  /// Причина блокировки, если аккаунт забанили во время работы.
  String? get bannedReason => _bannedReason;

  void _listenForBan() {
    _banSub ??= RealtimeService.instance.banned.listen(_handleBanned);
    _chatDeletedSub ??= RealtimeService.instance.chatDeleted.listen(_handleChatDeleted);
    ApiClient.onAccountBanned = _handleBanned;
    ApiClient.onAccountDeleted = _handleAccountDeleted;
  }

  void _handleChatDeleted(String chatId) {
    if (_chats.every((chat) => chat.id != chatId)) return;
    _chats = _chats.where((chat) => chat.id != chatId).toList();
    notifyListeners();
  }

  /// Бан пришёл с сервера — выходим из аккаунта и держим причину для экрана.
  /// Пока пользователь не вошёл, бан обрабатывает экран входа.
  void _handleBanned(String reason) {
    if (_currentUser == null || _bannedReason != null) return;
    _bannedReason = reason;
    unawaited(clearSession(keepBanReason: true));
    notifyListeners();
  }

  /// Аккаунта больше нет — молча выходим, экран входа разберётся сам.
  void _handleAccountDeleted() {
    if (_currentUser == null) return;
    unawaited(clearSession());
  }

  void clearBanReason() {
    if (_bannedReason == null) return;
    _bannedReason = null;
    notifyListeners();
  }
  List<PlantChat> get myChats => List.unmodifiable(_chats);
  List<PlantChannel> get myChannels => List.unmodifiable(_channels);

  ApiClient get api => _api;

  /// Свежий профиль текущего пользователя из сервиса.
  /// Держите [PlantUser?] от `widget.user`, а не от `context.read()` в профиле — монеты обновятся.
  PlantUser? get currentUserFresh => _currentUser;

  Future<void> setSession({required String token, required PlantUser user}) async {
    _api.setToken(token);
    RealtimeService.instance.connect(token);
    _currentUser = user;
    _userCache[user.id] = user;
    await _prefs.setString(_tokenKey, token);
    await _prefs.setString(_userKey, jsonEncode(user.toJson()));
    // После входа токен известен — можно привязать FCM-токен устройства.
    await NotificationService.instance.registerToken();
    await refreshAll();
  }

  Future<void> updateProfile({bool? hidePhone, File? avatarFile, PickedMedia? avatarMedia}) async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      final fields = <String, String>{if (hidePhone != null) 'hidePhone': hidePhone.toString()};
      final json = await _api.postMultipart(
        '/api/auth/profile',
        fields: fields,
        file: avatarFile,
        media: avatarMedia,
        fileField: 'avatar',
      );
      _currentUser = PlantUser.fromJson(json);
      await _prefs.setString(_userKey, jsonEncode(_currentUser!.toJson()));
      _lastError = null;
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Удаление своего аккаунта. Сервер убирает пользователя и личные чаты,
  /// поэтому сессию чистим в любом случае: токен после этого уже не работает.
  Future<bool> deleteAccount() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    var deleted = false;
    try {
      await _api.delete('/api/auth/me');
      deleted = true;
    } on ApiException catch (e) {
      // 401 — аккаунта уже нет, для человека это тот же результат.
      deleted = e.statusCode == 401;
      _lastError = deleted ? null : e.message;
    } catch (e) {
      _lastError = e.toString();
    } finally {
      if (deleted) await clearSession();
      _loading = false;
      notifyListeners();
    }
    return deleted;
  }

  /// Авто-обновление после успешного входа: не блокировать экран, но показать реальные данные.
  Future<void> refreshAllSoft() async {
    if (_currentUser == null) return;
    try {
      _loading = true;
      notifyListeners();
      await Future.wait([refreshChats(), refreshChannels()]);
    } catch (_) {
      // Если сервер недоступен — ничего не ломаем, позволим UI показать статус офлайн.
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> clearSession({bool keepBanReason = false}) async {
    // Отвязываем push-токен, пока у сервера ещё есть авторизация.
    await NotificationService.instance.unregisterToken();
    _api.setToken(null);
    RealtimeService.instance.disconnect();
    _currentUser = null;
    _chats = [];
    _channels = [];
    _userCache.clear();
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_userKey);
    if (!keepBanReason) _bannedReason = null;
    notifyListeners();
  }

  Future<void> refreshAll() async {
    if (_currentUser == null) return;
    _loading = true;
    _lastError = null;
    notifyListeners();

    try {
      await Future.wait([refreshChats(), refreshChannels()]);
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> refreshChats() async {
    final list = await _api.getJsonList('/api/chats');
    _chats = list.map((raw) {
      final json = raw as Map<String, dynamic>;
      return _chatFromApi(json, previous: getChatById(json['id'] as String));
    }).toList();
    notifyListeners();
    unawaited(_loadMissingChatUsers());
  }

  /// Ответ /api/chats может прийти без профиля собеседника (например, после
  /// перезахода). Догружаем такие профили отдельно, чтобы чат не остался
  /// без имени.
  Future<void> _loadMissingChatUsers() async {
    final me = currentUserId;
    if (me == null) return;
    final missing = <String>{};
    for (final chat in _chats) {
      if (chat.participantIds.length > 2) continue;
      final otherId = chat.otherUserId(me);
      if (otherId != null && !_userCache.containsKey(otherId)) missing.add(otherId);
    }
    if (missing.isEmpty) return;
    await Future.wait(missing.map((id) => fetchUserById(id, force: true)));
    notifyListeners();
  }

  /// История звонков для вкладки «Звонки»: последние 50 в обе стороны.
  Future<List<PlantCall>> fetchCalls() async {
    final list = await _api.getJsonList('/api/calls');
    return list.map((e) => PlantCall.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> refreshChannels() async {
    final list = await _api.getJsonList('/api/channels');
    _channels = list.map((e) => PlantChannel.fromJson(e as Map<String, dynamic>)).toList();
    notifyListeners();
  }

  PlantChat _chatFromApi(Map<String, dynamic> json, {PlantChat? previous}) {
    final otherUser = json['otherUser'];
    if (otherUser != null) {
      final user = PlantUser.fromJson(otherUser as Map<String, dynamic>);
      _userCache[user.id] = user;
    }

    final seen = <String>{};
    final page =
        (json['messages'] as List? ?? [])
            .map((m) => PlantMessage.fromJson(m as Map<String, dynamic>))
            .where((m) => seen.add(m.id))
            .toList()
          ..sort((a, b) => a.sentAt.compareTo(b.sentAt));
    // Сервер присылает последнюю страницу истории. Уже загруженные старые
    // сообщения оставляем, иначе после каждого обновления список схлопывался
    // бы до 50 штук и прокрутка прыгала вверх.
    final messages = previous == null ? page : _mergeMessages(page, previous.messages);

    return PlantChat(
      id: json['id'] as String,
      participantIds: (json['participantIds'] as List? ?? []).cast<String>(),
      name: json['name'] as String?,
      ownerId: json['ownerId'] as String?,
      avatarPath: json['avatarPath'] as String?,
      adminIds: (json['adminIds'] as List? ?? []).cast<String>(),
      messages: messages,
      hasMoreMessages: json['hasMoreMessages'] as bool? ?? previous?.hasMoreMessages ?? false,
    );
  }

  /// Объединяет страницы истории по id: свежая версия сообщения побеждает.
  List<PlantMessage> _mergeMessages(List<PlantMessage> fresh, List<PlantMessage> older) {
    final byId = <String, PlantMessage>{for (final m in older) m.id: m};
    for (final m in fresh) {
      byId[m.id] = m;
    }
    final merged = byId.values.toList()..sort((a, b) => a.sentAt.compareTo(b.sentAt));
    return merged;
  }

  PlantUser? getUserById(String id) => _userCache[id];

  /// Обновить локальный профиль текущего пользователя с сервера.
  /// Вызывается при открытии вкладки «Профиль», иначе монеты остаются
  /// такими, какими были при входе.
  Future<void> refreshCurrentUser() async {
    if (_currentUser == null) return;
    try {
      final json = await _api.getJson('/api/auth/me');
      _currentUser = PlantUser.fromJson(json);
      _userCache[_currentUser!.id] = _currentUser!;
      await _prefs.setString(_userKey, jsonEncode(_currentUser!.toJson()));
      notifyListeners();
    } catch (_) {
      // Можно не ломать экран — пусть покажется прежнее состояние.
    }
  }

  /// [force] игнорирует кэш: монеты и статус «в сети» меняются, а список
  /// чатов обновляется не мгновенно, поэтому профиль всегда перечитываем.
  Future<PlantUser?> fetchUserById(String id, {bool force = false}) async {
    if (!force && _userCache.containsKey(id)) return _userCache[id];
    try {
      final json = await _api.getJson('/api/users/$id');
      final user = PlantUser.fromJson(json);
      _userCache[id] = user;
      return user;
    } catch (_) {
      return null;
    }
  }

  Future<List<PlantUser>> searchUsers(String query) async {
    if (query.trim().isEmpty) return [];
    final list = await _api.getJsonList('/api/users/search', query: {'q': query.trim()});
    return list.map((e) {
      final user = PlantUser.fromJson(e as Map<String, dynamic>);
      _userCache[user.id] = user;
      return user;
    }).toList();
  }

  Future<List<PlantChannel>> searchChannels(String query) async {
    if (query.trim().isEmpty) return [];
    final list = await _api.getJsonList('/api/channels/search', query: {'q': query.trim()});
    return list.map((e) => PlantChannel.fromJson(e as Map<String, dynamic>)).toList();
  }

  PlantChat? getChatById(String id) {
    for (final c in _chats) {
      if (c.id == id) return c;
    }
    return null;
  }

  PlantChannel? getChannelById(String id) {
    for (final c in _channels) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<PlantChat> getOrCreateChat(String otherUserId) async {
    final json = await _api.postJson('/api/chats', {'otherUserId': otherUserId});
    // Существующий чат приходит короткой карточкой без сообщений: если
    // заменить ею локальную копию, из списка пропадёт последнее сообщение.
    final chat = _chatFromApi(json, previous: getChatById(json['id'] as String));
    final index = _chats.indexWhere((c) => c.id == chat.id);
    if (index >= 0) {
      _chats[index] = chat;
    } else {
      _chats.insert(0, chat);
    }
    notifyListeners();
    // Ответ без otherUser: профиль собеседника догружаем, иначе новый чат
    // повисит в списке безымянным до открытия.
    unawaited(_loadMissingChatUsers());
    return chat;
  }

  Future<void> loadChatMessages(String chatId) async {
    final json = await _api.getJson('/api/chats/$chatId');
    final chat = _chatFromApi(json, previous: getChatById(chatId));
    final index = _chats.indexWhere((c) => c.id == chatId);
    if (index >= 0) {
      _chats[index] = chat;
    } else {
      _chats.add(chat);
    }
    notifyListeners();
  }

  /// Догружает страницу истории старше уже загруженной. Возвращает число
  /// добавленных сообщений — по нему экран понимает, есть ли ещё.
  Future<int> loadOlderMessages(String chatId) async {
    final index = _chats.indexWhere((c) => c.id == chatId);
    if (index < 0) return 0;
    final chat = _chats[index];
    if (!chat.hasMoreMessages || chat.messages.isEmpty) return 0;

    final oldest = chat.messages.first.sentAt.toUtc().toIso8601String();
    final json = await _api.getJson(
      '/api/chats/$chatId/messages?before=${Uri.encodeQueryComponent(oldest)}&limit=$_messagesPageSize',
    );
    final page = (json['messages'] as List? ?? [])
        .map((m) => PlantMessage.fromJson(m as Map<String, dynamic>))
        .toList();
    final hasMore = json['hasMore'] as bool? ?? false;
    _chats[index] = chat.copyWith(
      messages: _mergeMessages(page, chat.messages),
      hasMoreMessages: hasMore,
    );
    notifyListeners();
    return page.length;
  }

  Future<void> sendMessage({
    required String chatId,
    required MessageType type,
    required String content,
    String? fileName,
    File? file,
    PickedMedia? media,
  }) async {
    final fields = {
      'type': type.name,
      if (type == MessageType.text) 'content': content,
      if (fileName != null) 'fileName': fileName,
    };

    final json = await _api.postMultipart('/api/chats/$chatId/messages', fields: fields, file: file, media: media);

    final message = PlantMessage.fromJson(json);
    final index = _chats.indexWhere((c) => c.id == chatId);
    if (index < 0) {
      await loadChatMessages(chatId);
      return;
    }
    final chat = _chats[index];
    // Событие из сокета могло уже перечитать чат с сервера и принести это же
    // сообщение — тогда второй раз его не добавляем.
    if (chat.messages.any((m) => m.id == message.id)) return;
    _chats[index] = chat.copyWith(messages: [...chat.messages, message]);
    notifyListeners();
  }

  Future<PlantChannel> createChannel({required String name, required String description}) async {
    final json = await _api.postJson('/api/channels', {'name': name, 'description': description});
    final channel = PlantChannel.fromJson(json);
    _channels.insert(0, channel);
    notifyListeners();
    return channel;
  }

  Future<void> subscribeToChannel(String channelId) async {
    await _api.postJson('/api/channels/$channelId/subscribe', {});
    await refreshChannel(channelId);
  }

  Future<void> refreshChannel(String channelId) async {
    final json = await _api.getJson('/api/channels/$channelId');
    final channel = PlantChannel.fromJson(json);
    final index = _channels.indexWhere((c) => c.id == channelId);
    if (index >= 0) {
      _channels[index] = channel;
    } else {
      _channels.add(channel);
    }
    notifyListeners();
  }

  Future<void> addChannelPost({
    required String channelId,
    required MessageType type,
    required String content,
    String? fileName,
    File? file,
    PickedMedia? media,
  }) async {
    final fields = {
      'type': type.name,
      if (type == MessageType.text) 'content': content,
      if (fileName != null) 'fileName': fileName,
    };

    await _api.postMultipart('/api/channels/$channelId/posts', fields: fields, file: file, media: media);
    await refreshChannel(channelId);
  }

  Future<void> toggleReaction({required String channelId, required String postId, required String emoji}) async {
    await _api.postJson('/api/channels/$channelId/posts/$postId/reactions', {'emoji': emoji});
    await refreshChannel(channelId);
  }

  Future<void> addComment({required String channelId, required String postId, required String text}) async {
    await _api.postJson('/api/channels/$channelId/posts/$postId/comments', {'text': text});
    await refreshChannel(channelId);
  }

  Future<bool> leaveChannel(String channelId) async {
    try {
      await _api.delete('/api/channels/$channelId/subscribe');
      _channels.removeWhere((channel) => channel.id == channelId);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteChannel(String channelId) async {
    try {
      await _api.delete('/api/channels/$channelId');
      _channels.removeWhere((channel) => channel.id == channelId);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<PlantChat> createGroupChat({required String name, required List<String> userIds}) async {
    final json = await _api.postJson('/api/chats/group', {'name': name.trim(), 'userIds': userIds});
    final chat = _chatFromApi(json);
    _chats.insert(0, chat);
    notifyListeners();
    return chat;
  }

  Future<void> updateGroupChat(String chatId, {String? name, File? avatarFile, PickedMedia? avatarMedia}) async {
    await _api.postMultipart(
      '/api/chats/$chatId/settings',
      fields: {if (name != null) 'name': name},
      file: avatarFile,
      media: avatarMedia,
      fileField: 'avatar',
    );
    await loadChatMessages(chatId);
  }

  Future<void> addGroupAdmin(String chatId, String userId) async {
    await _api.postJson('/api/chats/$chatId/admins', {'userId': userId});
    await loadChatMessages(chatId);
  }

  Future<void> removeGroupAdmin(String chatId, String userId) async {
    await _api.delete('/api/chats/$chatId/admins/$userId');
    await loadChatMessages(chatId);
  }

  Future<void> addGroupMember(String chatId, String userId) async {
    await _api.postJson('/api/chats/$chatId/members', {'userId': userId});
    await loadChatMessages(chatId);
  }

  Future<void> removeGroupMember(String chatId, String userId) async {
    await _api.delete('/api/chats/$chatId/members/$userId');
    await loadChatMessages(chatId);
  }

  /// Удалить группу целиком. Доступно владельцу, админу группы и админу
  /// платформы — сервер проверяет права сам.
  Future<void> deleteGroupChat(String chatId) async {
    await _api.delete('/api/chats/$chatId');
    _chats.removeWhere((chat) => chat.id == chatId);
    notifyListeners();
  }

  /// Покинуть групповой чат (удаляет себя из участников).
  Future<bool> leaveGroupChat(String chatId) async {
    try {
      await _api.delete('/api/chats/$chatId/leave');
      _chats.removeWhere((chat) => chat.id == chatId);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> updateChannelAvatar(String channelId, {File? avatarFile, PickedMedia? avatarMedia}) async {
    await _api.postMultipart(
      '/api/channels/$channelId/settings',
      fields: const {},
      file: avatarFile,
      media: avatarMedia,
      fileField: 'avatar',
    );
    await refreshChannel(channelId);
  }

  /// Обновить название и/или описание канала.
  Future<void> updateChannel(String channelId, {String? name, String? description}) async {
    await _api.postMultipart(
      '/api/channels/$channelId/settings',
      fields: {if (name != null) 'name': name, if (description != null) 'description': description},
    );
    await refreshChannel(channelId);
  }

  /// Кандидаты в подписчики: сервер отдаёт только тех, с кем уже есть
  /// переписка в обе стороны.
  Future<List<PlantUser>> fetchChannelMemberCandidates(String channelId) async {
    final list = await _api.getJsonList('/api/channels/$channelId/member-candidates');
    return list.map((e) {
      final user = PlantUser.fromJson(e as Map<String, dynamic>);
      _userCache[user.id] = user;
      return user;
    }).toList();
  }

  /// Люди, с которыми уже была переписка. Только их можно добавить
  /// в группу — так же, как в канал.
  Future<List<PlantUser>> fetchContactCandidates() async {
    final list = await _api.getJsonList('/api/users/contacts');
    return list.map((e) {
      final user = PlantUser.fromJson(e as Map<String, dynamic>);
      _userCache[user.id] = user;
      return user;
    }).toList();
  }

  Future<void> addChannelMember(String channelId, String userId) async {
    await _api.postJson('/api/channels/$channelId/members', {'userId': userId});
    await refreshChannel(channelId);
  }

  Future<void> removeChannelMember(String channelId, String userId) async {
    await _api.delete('/api/channels/$channelId/members/$userId');
    await refreshChannel(channelId);
  }

  Future<void> addChannelAdmin(String channelId, String userId) async {
    await _api.postJson('/api/channels/$channelId/admins', {'userId': userId});
    await refreshChannel(channelId);
  }

  Future<void> removeChannelAdmin(String channelId, String userId) async {
    await _api.delete('/api/channels/$channelId/admins/$userId');
    await refreshChannel(channelId);
  }

  Future<void> banChannelUser(String channelId, String userId) async {
    await _api.postJson('/api/channels/$channelId/bans', {'userId': userId});
    await refreshChannel(channelId);
  }

  Future<void> deleteChannelComment(String channelId, String postId, String commentId) async {
    await _api.delete('/api/channels/$channelId/posts/$postId/comments/$commentId');
    await refreshChannel(channelId);
  }

  Future<void> deleteMessage(String chatId, String messageId) async {
    await _api.delete('/api/chats/$chatId/messages/$messageId');
    final index = _chats.indexWhere((c) => c.id == chatId);
    if (index >= 0) {
      final chat = _chats[index];
      _chats[index] = chat.copyWith(messages: chat.messages.where((m) => m.id != messageId).toList());
      notifyListeners();
    }
  }

  Future<void> editMessage(String chatId, String messageId, String newContent) async {
    final json = await _api.putJson('/api/chats/$chatId/messages/$messageId', {'content': newContent});
    final updated = PlantMessage.fromJson(json);
    final index = _chats.indexWhere((c) => c.id == chatId);
    if (index >= 0) {
      final chat = _chats[index];
      _chats[index] = chat.copyWith(messages: chat.messages.map((m) => m.id == messageId ? updated : m).toList());
      notifyListeners();
    }
  }

  Future<void> deleteChannelPost(String channelId, String postId) async {
    await _api.delete('/api/channels/$channelId/posts/$postId');
    await refreshChannel(channelId);
  }

  Future<void> editChannelPost(String channelId, String postId, String newContent) async {
    await _api.putJson('/api/channels/$channelId/posts/$postId', {'content': newContent});
    await refreshChannel(channelId);
  }

  Future<void> transferCoins(String toUserId, int amount) async {
    await _api.postJson('/api/coins/transfer', {'toUserId': toUserId, 'amount': amount});
    if (_currentUser != null) {
      _currentUser = _currentUser!.copyWith(coins: _currentUser!.coins - amount);
      await _prefs.setString(_userKey, jsonEncode(_currentUser!.toJson()));
      notifyListeners();
    }
  }

  /// Заблокировать пользователя в личном чёрном списке.
  Future<void> blockUser(String userId) async {
    await _api.postJson('/api/users/$userId/block', {});
  }

  /// Разблокировать пользователя.
  Future<void> unblockUser(String userId) async {
    await _api.delete('/api/users/$userId/block');
  }

  /// Узнать, заблокирован ли пользователь текущим пользователем.
  Future<bool> isUserBlocked(String userId) async {
    try {
      final json = await _api.getJson('/api/users/$userId/block');
      return json['blocked'] == true;
    } catch (_) {
      return false;
    }
  }

  static String formatTime(DateTime dt) {
    final now = DateTime.now();
    if (now.difference(dt).inDays == 0) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    if (now.difference(dt).inDays == 1) return 'Вчера';
    if (now.difference(dt).inDays < 7) {
      const days = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
      return days[dt.weekday - 1];
    }
    return '${dt.day}.${dt.month}';
  }
}
