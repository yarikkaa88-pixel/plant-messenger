import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/api_config.dart';

class RealtimeService {
  RealtimeService._();

  static final RealtimeService instance = RealtimeService._();

  io.Socket? _socket;
  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  final _bannedController = StreamController<String>.broadcast();
  final _chatDeletedController = StreamController<String>.broadcast();

  Stream<Map<String, dynamic>> get messages => _messageController.stream;

  /// Сервер прислал бан: приложение обязано выйти и показать причину.
  Stream<String> get banned => _bannedController.stream;

  /// Группу удалили — её надо убрать из списка у всех участников.
  Stream<String> get chatDeleted => _chatDeletedController.stream;

  void connect(String token) {
    if (_socket != null) return;

    final socket = io.io(
      ApiConfig.wsUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableForceNew()
          .setAuth({'token': token})
          .build(),
    );

    socket.on('message:new', (data) {
      if (data is Map) {
        _messageController.add(Map<String, dynamic>.from(data));
      }
    });

    socket.on('chat:deleted', (data) {
      final chatId = data is Map ? data['chatId'] as String? : null;
      if (chatId != null) _chatDeletedController.add(chatId);
    });

    socket.on('user:banned', (data) {
      final reason = data is Map ? (data['reason'] as String? ?? '') : '';
      _bannedController.add(reason.isEmpty ? 'Аккаунт заблокирован' : reason);
    });

    socket.connect();
    _socket = socket;
  }

  void joinChat(String chatId) => _socket?.emit('chat:join', chatId);

  void leaveChat(String chatId) => _socket?.emit('chat:leave', chatId);

  void disconnect() {
    _socket?.dispose();
    _socket = null;
  }

  void dispose() {
    disconnect();
    _messageController.close();
  }
}
