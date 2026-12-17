import 'package:flutter/widgets.dart';

import '../services/media_url.dart';

enum MessageType { text, photo, videoCircle, file }

/// Автор сообщения. Сервер кладёт его прямо в сообщение: в группе по одному
/// senderId не видно, кто написал, а отдельный запрос на каждый пузырь — лишний.
class MessageAuthor {
  const MessageAuthor({
    required this.id,
    required this.nickname,
    required this.tag,
    this.avatarPath,
  });

  final String id;
  final String nickname;
  final String tag;
  final String? avatarPath;

  ImageProvider? avatarProvider() => mediaImageProvider(avatarPath);

  Map<String, dynamic> toJson() => {
        'id': id,
        'nickname': nickname,
        'tag': tag,
        'avatarPath': avatarPath,
      };

  factory MessageAuthor.fromJson(Map<String, dynamic> json) => MessageAuthor(
        id: json['id'] as String,
        nickname: json['nickname'] as String? ?? '',
        tag: json['tag'] as String? ?? '',
        avatarPath: json['avatarPath'] as String?,
      );
}

class PlantMessage {
  const PlantMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.type,
    required this.content,
    required this.sentAt,
    this.fileName,
    this.sender,
  });

  final String id;
  final String chatId;
  final String senderId;
  final MessageType type;
  final String content;
  final String? fileName;
  final DateTime sentAt;

  /// Кто написал. В личных чатах не нужен, в группах без него не разобраться.
  final MessageAuthor? sender;

  bool isMine(String currentUserId) => senderId == currentUserId;

  String get preview {
    return switch (type) {
      MessageType.text => content,
      MessageType.photo => '📷 Фото',
      MessageType.videoCircle => '⭕ Видеокружок',
      MessageType.file => '📎 ${fileName ?? 'Файл'}',
    };
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'chatId': chatId,
        'senderId': senderId,
        'type': type.name,
        'content': content,
        'fileName': fileName,
        'sentAt': sentAt.toIso8601String(),
        'sender': sender?.toJson(),
      };

  factory PlantMessage.fromJson(Map<String, dynamic> json) => PlantMessage(
        id: json['id'] as String,
        chatId: json['chatId'] as String,
        senderId: json['senderId'] as String,
        type: MessageType.values.byName(json['type'] as String),
        content: json['content'] as String,
        fileName: json['fileName'] as String?,
        sentAt: DateTime.parse(json['sentAt'] as String),
        sender: json['sender'] is Map<String, dynamic>
            ? MessageAuthor.fromJson(json['sender'] as Map<String, dynamic>)
            : null,
      );
}
