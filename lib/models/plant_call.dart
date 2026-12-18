/// Собеседник звонка: сервер отдаёт только публичные поля профиля.
class CallPeer {
  const CallPeer({
    required this.id,
    required this.nickname,
    required this.tag,
    this.avatarColor = 0xFF2D6B32,
    this.avatarPath,
  });

  final String id;
  final String nickname;
  final String tag;
  final int avatarColor;
  final String? avatarPath;

  factory CallPeer.fromJson(Map<String, dynamic> json) => CallPeer(
    id: json['id'] as String,
    nickname: json['nickname'] as String? ?? 'Собеседник',
    tag: json['tag'] as String? ?? '',
    avatarColor: json['avatarColor'] as int? ?? 0xFF2D6B32,
    avatarPath: json['avatarPath'] as String?,
  );
}

/// Запись в истории звонков.
class PlantCall {
  const PlantCall({
    required this.id,
    required this.peer,
    required this.video,
    required this.status,
    required this.outgoing,
    required this.startedAt,
    required this.durationSec,
    this.chatId,
  });

  final String id;
  final CallPeer peer;
  final bool video;

  /// ringing | accepted | declined | missed | canceled | ended
  final String status;
  final bool outgoing;
  final DateTime startedAt;
  final int durationSec;
  final String? chatId;

  bool get missed => !outgoing && (status == 'missed' || status == 'declined');

  factory PlantCall.fromJson(Map<String, dynamic> json) => PlantCall(
    id: json['id'] as String,
    peer: CallPeer.fromJson(json['peer'] as Map<String, dynamic>),
    video: json['kind'] == 'video',
    status: json['status'] as String? ?? 'ended',
    outgoing: json['outgoing'] as bool? ?? true,
    startedAt: DateTime.tryParse(json['startedAt'] as String? ?? '')?.toLocal() ?? DateTime.now(),
    durationSec: json['durationSec'] as int? ?? 0,
    chatId: json['chatId'] as String?,
  );
}

/// «2:07» для длительности разговора.
String formatCallDuration(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  if (minutes >= 60) {
    final hours = minutes ~/ 60;
    return '$hours:${(minutes % 60).toString().padLeft(2, '0')}:${rest.toString().padLeft(2, '0')}';
  }
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}
