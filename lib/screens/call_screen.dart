import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../models/plant_call.dart';
import '../services/call_service.dart';
import '../services/media_url.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_avatar.dart';

/// Экран разговора: входящий вызов, гудки и сам разговор.
/// Один экран на все состояния — так переход не мигает и не теряет медиа.
class CallScreen extends StatelessWidget {
  const CallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CallService.instance,
      builder: (context, _) {
        final session = CallService.instance.session;
        if (session == null) {
          return const Scaffold(backgroundColor: PlantColors.darkGreen);
        }
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (session.ringing) {
              CallService.instance.decline();
            } else {
              CallService.instance.hangup();
            }
          },
          child: Scaffold(
            backgroundColor: PlantColors.darkGreen,
            body: _CallBody(session: session),
          ),
        );
      },
    );
  }
}

class _CallBody extends StatelessWidget {
  const _CallBody({required this.session});

  final CallSession session;

  @override
  Widget build(BuildContext context) {
    final videoActive = session.video && session.phase != CallPhase.incoming;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (videoActive) _RemoteVideo(session: session),
        if (!videoActive || session.phase == CallPhase.finished) _Portrait(session: session),
        if (videoActive && session.cameraOn) _LocalPreview(session: session),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            child: Column(
              children: [
                if (!videoActive) const Spacer(flex: 1),
                if (videoActive) const SizedBox(height: 8),
                if (videoActive) _VideoHeader(session: session),
                const Spacer(),
                _Controls(session: session),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait({required this.session});

  final CallSession session;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlantAvatar(
            image: mediaImageProvider(session.peer.avatarPath),
            label: session.peer.nickname,
            icon: Icons.person_rounded,
            radius: 62,
          ),
          const SizedBox(height: 22),
          Text(
            session.peer.nickname,
            style: PlantText.title(size: 24, color: Colors.white),
            textAlign: TextAlign.center,
          ),
          if (session.peer.tag.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '@${session.peer.tag}',
              style: PlantText.body(size: 14, color: Colors.white70),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            _statusText(session),
            style: PlantText.body(size: 15.5, color: Colors.white70),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

String _statusText(CallSession session) {
  if (session.error != null) return session.error!;
  switch (session.phase) {
    case CallPhase.incoming:
      return session.video ? 'Входящий видеозвонок' : 'Входящий звонок';
    case CallPhase.outgoing:
      return 'Звоним…';
    case CallPhase.connecting:
      return 'Соединяем…';
    case CallPhase.active:
      return formatCallDuration(session.durationSec);
    case CallPhase.finished:
      if (session.endReason == 'declined') return 'Вызов отклонён';
      if (session.endReason == 'no_answer') return 'Нет ответа';
      if (session.endReason == 'connection_lost') return 'Связь прервалась';
      if (session.endReason == 'disconnected') return 'Собеседник отключился';
      return 'Звонок завершён';
    case CallPhase.idle:
      return '';
  }
}

class _VideoHeader extends StatelessWidget {
  const _VideoHeader({required this.session});

  final CallSession session;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            '${session.peer.nickname} · ${_statusText(session)}',
            style: PlantText.body(size: 13.5, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _RemoteVideo extends StatelessWidget {
  const _RemoteVideo({required this.session});

  final CallSession session;

  @override
  Widget build(BuildContext context) {
    final stream = CallService.instance.remoteRenderer.srcObject;
    if (stream == null) {
      return const ColoredBox(color: Color(0xFF0B1410));
    }
    return RTCVideoView(
      CallService.instance.remoteRenderer,
      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
    );
  }
}

class _LocalPreview extends StatelessWidget {
  const _LocalPreview({required this.session});

  final CallSession session;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 60,
      right: 18,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 108,
          height: 152,
          child: ColoredBox(
            color: const Color(0xFF13201A),
            child: RTCVideoView(
              CallService.instance.localRenderer,
              mirror: true,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            ),
          ),
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.session});

  final CallSession session;

  @override
  Widget build(BuildContext context) {
    if (session.phase == CallPhase.finished || session.error != null) {
      return _RoundButton(
        icon: Icons.close_rounded,
        label: 'Закрыть',
        background: Colors.white.withValues(alpha: 0.16),
        onTap: () => CallService.instance.dismiss(),
      );
    }

    if (session.ringing) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _RoundButton(
            icon: Icons.call_end_rounded,
            label: 'Отклонить',
            background: PlantColors.danger,
            onTap: () => CallService.instance.decline(),
          ),
          _RoundButton(
            icon: session.video ? Icons.videocam_rounded : Icons.call_rounded,
            label: 'Ответить',
            background: PlantColors.brandBright,
            onTap: () => CallService.instance.accept(),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _RoundButton(
              icon: session.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
              label: session.muted ? 'Вкл. микрофон' : 'Выкл. микрофон',
              background: session.muted
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.16),
              color: session.muted ? PlantColors.ink : Colors.white,
              onTap: () => CallService.instance.toggleMute(),
            ),
            if (session.video)
              _RoundButton(
                icon: session.cameraOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
                label: session.cameraOn ? 'Выкл. камеру' : 'Вкл. камеру',
                background: session.cameraOn
                    ? Colors.white.withValues(alpha: 0.16)
                    : Colors.white,
                color: session.cameraOn ? Colors.white : PlantColors.ink,
                onTap: () => CallService.instance.toggleCamera(),
              ),
            if (session.video)
              _RoundButton(
                icon: Icons.cameraswitch_rounded,
                label: 'Сменить камеру',
                background: Colors.white.withValues(alpha: 0.16),
                onTap: () => CallService.instance.switchCamera(),
              ),
          ],
        ),
        const SizedBox(height: 26),
        _RoundButton(
          icon: Icons.call_end_rounded,
          label: 'Завершить',
          background: PlantColors.danger,
          onTap: () => CallService.instance.hangup(),
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.background,
    required this.onTap,
    this.color = Colors.white,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: background,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 64,
              height: 64,
              child: Icon(icon, color: color, size: 26),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: PlantText.caption(size: 11.5, color: Colors.white70)),
      ],
    );
  }
}
