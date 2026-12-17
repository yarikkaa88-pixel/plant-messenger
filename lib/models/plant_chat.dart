import 'plant_message.dart';
import 'package:flutter/material.dart';

import '../services/media_url.dart';

class PlantChat {
  const PlantChat({
    required this.id,
    required this.participantIds,
    this.name,
    this.ownerId,
    this.avatarPath,
    this.adminIds = const [],
    this.messages = const [],
    this.hasMoreMessages = false,
  });

  final String id;
  final List<String> participantIds;
  final String? name;
  final String? ownerId;
  final String? avatarPath;
  final List<String> adminIds;
  final List<PlantMessage> messages;

  /// На сервере остались сообщения старше загруженных — их можно догрузить.
  final bool hasMoreMessages;

  /// Если участников больше двух (или есть явное имя) — это группа.
  bool get isGroup => participantIds.length > 2 || name != null;

  String? otherUserId(String currentUserId) {
    for (final id in participantIds) {
      if (id != currentUserId) return id;
    }
    return null;
  }

  PlantMessage? get lastMessage => messages.isEmpty ? null : messages.last;

  ImageProvider? avatarProvider() => mediaImageProvider(avatarPath);

  Map<String, dynamic> toJson() => {
    'id': id,
    'participantIds': participantIds,
    'name': name,
    'ownerId': ownerId,
    'avatarPath': avatarPath,
    'adminIds': adminIds,
    'messages': messages.map((m) => m.toJson()).toList(),
    'hasMoreMessages': hasMoreMessages,
  };

  factory PlantChat.fromJson(Map<String, dynamic> json) => PlantChat(
    id: json['id'] as String,
    participantIds: (json['participantIds'] as List).cast<String>(),
    name: json['name'] as String?,
    ownerId: json['ownerId'] as String?,
    avatarPath: json['avatarPath'] as String?,
    adminIds: (json['adminIds'] as List? ?? []).cast<String>(),
    messages: (json['messages'] as List? ?? []).map((e) => PlantMessage.fromJson(e as Map<String, dynamic>)).toList(),
    hasMoreMessages: json['hasMoreMessages'] as bool? ?? false,
  );

  PlantChat copyWith({List<PlantMessage>? messages, bool? hasMoreMessages}) => PlantChat(
    id: id,
    participantIds: participantIds,
    name: name,
    ownerId: ownerId,
    avatarPath: avatarPath,
    adminIds: adminIds,
    messages: messages ?? this.messages,
    hasMoreMessages: hasMoreMessages ?? this.hasMoreMessages,
  );
}
