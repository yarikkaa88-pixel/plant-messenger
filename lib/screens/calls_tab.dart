import 'dart:async';

import 'package:flutter/material.dart';

import '../models/plant_call.dart';
import '../services/call_service.dart';
import '../services/media_url.dart';
import '../services/plant_data_service.dart';
import '../services/realtime_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_avatar.dart';
import '../widgets/plant_glass.dart';

/// Вкладка «Звонки»: история разговоров и быстрый повторный вызов.
class CallsTab extends StatefulWidget {
  const CallsTab({super.key});

  @override
  State<CallsTab> createState() => _CallsTabState();
}

class _CallsTabState extends State<CallsTab> {
  List<PlantCall> _calls = [];
  bool _loading = true;
  String? _error;
  StreamSubscription<Map<String, dynamic>>? _callEvents;

  @override
  void initState() {
    super.initState();
    _load();
    // После разговора история должна обновиться сама, без перезахода.
    _callEvents = RealtimeService.instance.callEvents.listen((event) {
      if (event['type'] == 'finished') _load();
    });
  }

  @override
  void dispose() {
    _callEvents?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final calls = await PlantDataService.instance.fetchCalls();
      if (!mounted) return;
      setState(() {
        _calls = calls;
        _error = null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Не удалось загрузить историю звонков';
        _loading = false;
      });
    }
  }

  void _call(CallPeer peer, {required bool video, String? chatId}) {
    final started = CallService.instance.startCall(peer: peer, video: video, chatId: chatId);
    if (!started) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сначала завершите текущий разговор')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: PlantColors.brand));
    }
    if (_error != null) {
      return _Empty(
        icon: Icons.wifi_off_rounded,
        title: _error!,
        subtitle: 'Проверьте соединение и попробуйте снова',
        onRetry: () {
          setState(() => _loading = true);
          _load();
        },
      );
    }
    if (_calls.isEmpty) {
      return const _Empty(
        icon: Icons.call_rounded,
        title: 'Звонков пока нет',
        subtitle: 'Позвонить можно из чата или из профиля человека',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: PlantColors.brand,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 120),
        itemCount: _calls.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final call = _calls[index];
          return _CallRow(
            call: call,
            onAudio: () => _call(call.peer, video: false, chatId: call.chatId),
            onVideo: () => _call(call.peer, video: true, chatId: call.chatId),
          );
        },
      ),
    );
  }
}

class _CallRow extends StatelessWidget {
  const _CallRow({required this.call, required this.onAudio, required this.onVideo});

  final PlantCall call;
  final VoidCallback onAudio;
  final VoidCallback onVideo;

  IconData get _icon {
    if (call.missed) return Icons.call_missed_rounded;
    if (call.outgoing) return Icons.call_made_rounded;
    return Icons.call_received_rounded;
  }

  Color get _iconColor => call.missed ? PlantColors.danger : PlantColors.brand;

  String get _subtitle {
    final parts = <String>[];
    if (call.missed) {
      parts.add('Пропущенный');
    } else if (call.outgoing) {
      parts.add('Исходящий');
    } else {
      parts.add('Входящий');
    }
    if (call.video) parts.add('видео');
    if (call.durationSec > 0) parts.add(formatCallDuration(call.durationSec));
    return parts.join(' · ');
  }

  String get _time {
    final now = DateTime.now();
    final at = call.startedAt;
    final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
    if (sameDay) {
      return '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (at.year == yesterday.year && at.month == yesterday.month && at.day == yesterday.day) {
      return 'вчера';
    }
    return '${at.day.toString().padLeft(2, '0')}.${at.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return PlantGlass(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Row(
        children: [
          PlantAvatar(
            image: mediaImageProvider(call.peer.avatarPath),
            label: call.peer.nickname,
            icon: Icons.person_rounded,
            radius: 22,
            ring: false,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  call.peer.nickname,
                  style: PlantText.header(size: 15.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(_icon, size: 13, color: _iconColor),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _subtitle,
                        style: PlantText.caption(
                          size: 12.5,
                          color: call.missed ? PlantColors.danger : PlantColors.muted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(_time, style: PlantText.caption(size: 11.5, color: PlantColors.muted)),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onAudio,
            tooltip: 'Аудиозвонок',
            icon: const Icon(Icons.call_rounded, size: 20, color: PlantColors.brand),
          ),
          IconButton(
            onPressed: onVideo,
            tooltip: 'Видеозвонок',
            icon: const Icon(Icons.videocam_rounded, size: 21, color: PlantColors.brand),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onRetry,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: PlantColors.brandWash, shape: BoxShape.circle),
              child: Icon(icon, size: 38, color: PlantColors.brand),
            ),
            const SizedBox(height: 18),
            Text(title, style: PlantText.title(size: 19), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: PlantText.body(size: 14.5, color: PlantColors.muted),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              TextButton(onPressed: onRetry, child: const Text('Повторить')),
            ],
          ],
        ),
      ),
    );
  }
}
