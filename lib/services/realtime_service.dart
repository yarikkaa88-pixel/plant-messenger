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
  final _callController = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get messages => _messageController.stream;

  /// Сервер прислал бан: приложение обязано выйти и показать причину.
  Stream<String> get banned => _bannedController.stream;

  /// Группу удалили — её надо убрать из списка у всех участников.
  Stream<String> get chatDeleted => _chatDeletedController.stream;

  /// События звонков: {'type': incoming|ringing|accepted|signal|finished|failed, 'data': {...}}.
  Stream<Map<String, dynamic>> get callEvents => _callController.stream;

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

    void forwardCall(String type) {
      socket.on('call:$type', (data) {
        _callController.add({
          'type': type,
          'data': data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
        });
      });
    }

    for (final type in ['incoming', 'ringing', 'accepted', 'signal', 'finished', 'failed']) {
      forwardCall(type);
    }

    socket.on('user:banned', (data) {
      final reason = data is Map ? (data['reason'] as String? ?? '') : '';
      _bannedController.add(reason.isEmpty ? 'Аккаунт заблокирован' : reason);
    });

    socket.connect();
    _socket = socket;
  }

  void joinChat(String chatId) => _socket?.emit('chat:join', chatId);

  void leaveChat(String chatId) => _socket?.emit('chat:leave', chatId);

  void inviteCall({required String calleeId, required bool video, String? chatId}) {
    _socket?.emit('call:invite', {
      'calleeId': calleeId,
      'kind': video ? 'video' : 'audio',
      if (chatId != null) 'chatId': chatId,
    });
  }

  void acceptCall(String callId) => _socket?.emit('call:accept', {'callId': callId});

  void declineCall(String callId) => _socket?.emit('call:decline', {'callId': callId});

  void cancelCall(String callId) => _socket?.emit('call:cancel', {'callId': callId});

  void endCall(String callId) => _socket?.emit('call:end', {'callId': callId});

  void sendCallSignal(String callId, Map<String, dynamic> data) =>
      _socket?.emit('call:signal', {'callId': callId, 'data': data});

  void disconnect() {
    _socket?.dispose();
    _socket = null;
  }

  void dispose() {
    disconnect();
    _messageController.close();
    _callController.close();
  }
}
