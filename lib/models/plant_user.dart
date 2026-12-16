import 'package:flutter/material.dart';

import '../services/media_url.dart';

class PlantUser {
  const PlantUser({
    required this.id,
    required this.nickname,
    required this.tag,
    required this.phone,
    this.avatarColor = 0xFF2D6B32,
    this.online = false,
    this.avatarPath,
    this.hidePhone = false,
    this.coins = 0,
    this.rank,
    this.isAdmin = false,
  });

  final String id;
  final String nickname;
  final String tag;
  final String phone;
  final int avatarColor;
  final bool online;
  final String? avatarPath;
  final bool hidePhone;
  final int coins;

  /// Звание рядом с ником, выдаётся из админ-панели.
  final String? rank;

  /// Администратор платформы: может удалять группы и каналы.
  final bool isAdmin;

  String get displayPhone => hidePhone ? phone.replaceRange(4, 7, '***') : phone;

  Map<String, dynamic> toJson() => {
    'id': id,
    'nickname': nickname,
    'tag': tag,
    'phone': phone,
    'avatarColor': avatarColor,
    'online': online,
    'avatarPath': avatarPath,
    'hidePhone': hidePhone,
    'coins': coins,
    'rank': rank,
    'isAdmin': isAdmin,
  };

  factory PlantUser.fromJson(Map<String, dynamic> json) => PlantUser(
    id: json['id'] as String,
    nickname: json['nickname'] as String,
    tag: json['tag'] as String? ?? json['nickname'] as String,
    phone: json['phone'] as String,
    avatarColor: json['avatarColor'] as int? ?? 0xFF2D6B32,
    online: json['online'] as bool? ?? false,
    avatarPath: json['avatarPath'] as String?,
    hidePhone: json['hidePhone'] as bool? ?? false,
    coins: json['coins'] as int? ?? 0,
    rank: _parseRank(json['rank']),
    isAdmin: json['isAdmin'] as bool? ?? false,
  );

  PlantUser copyWith({bool? online, String? avatarPath, bool? hidePhone, int? coins, String? rank}) => PlantUser(
    id: id,
    nickname: nickname,
    tag: tag,
    phone: phone,
    avatarColor: avatarColor,
    online: online ?? this.online,
    avatarPath: avatarPath ?? this.avatarPath,
    hidePhone: hidePhone ?? this.hidePhone,
    coins: coins ?? this.coins,
    rank: rank ?? this.rank,
  );

  static String? _parseRank(Object? value) {
    final text = value is String ? value.trim() : '';
    return text.isEmpty ? null : text;
  }

  ImageProvider avatarProvider() => mediaImageProvider(avatarPath) ?? const AssetImage('default_avatar.png');
}
