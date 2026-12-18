import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../app_navigator.dart';
import '../models/plant_call.dart';
import '../screens/call_screen.dart';
import 'realtime_service.dart';

enum CallPhase { idle, outgoing, incoming, connecting, active, finished }

/// Один звонок: собеседник, направление, состояние и медиа-рендереры.
class CallSession {
  CallSession({required this.peer, required this.video, required this.outgoing, this.chatId});

  final CallPeer peer;
  final bool video;
  final bool outgoing;
  final String? chatId;

  String? callId;
  CallPhase phase = CallPhase.idle;
  String? error;
  String? endReason;
  DateTime? activeSince;
  int durationSec = 0;
  bool muted = false;
  bool cameraOn = true;
  bool speakerOn = false;

  /// Пока пришёл только вызов и человек ещё не нажал «Ответить».
  bool get ringing => phase == CallPhase.incoming;
  bool get connected => phase == CallPhase.active;
}

/// Звонки через WebRTC: сервер сводит участников и пересылает SDP/ICE,
/// звук и видео идут напрямую между устройствами.
class CallService extends ChangeNotifier {
  CallService._();

  static final CallService instance = CallService._();

  static const _iceServers = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ],
    'sdpSemantics': 'unified-plan',
    'bundlePolicy': 'max-bundle',
  };

  CallSession? _session;
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  final _localRenderer = RTCVideoRenderer();
  final _remoteRenderer = RTCVideoRenderer();
  bool _renderersReady = false;

  /// ICE и offer могут прийти раньше, чем готовы соединение или согласие
  /// собеседника — копим их и разбираем, когда всё готово.
  final _pendingSignals = <Map<String, dynamic>>[];
  final _pendingIce = <RTCIceCandidate>[];
  bool _remoteDescriptionSet = false;
  bool _offerSent = false;
  Route<void>? _route;
  bool _initialized = false;
  Timer? _ticker;
  Timer? _closeTimer;
  StreamSubscription<Map<String, dynamic>>? _events;

  CallSession? get session => _session;
  RTCVideoRenderer get localRenderer => _localRenderer;
  RTCVideoRenderer get remoteRenderer => _remoteRenderer;

  /// Подписка на события сокета. Вызывается один раз при старте приложения.
  void initialize() {
    if (_initialized) return;
    _initialized = true;
    _events = RealtimeService.instance.callEvents.listen(_onEvent);
  }

  Future<void> _ensureRenderers() async {
    if (_renderersReady) return;
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
    _renderersReady = true;
  }

  void _onEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    final data = (event['data'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    switch (type) {
      case 'incoming':
        _onIncoming(data);
      case 'ringing':
        _onRinging(data);
      case 'accepted':
        _onAccepted(data);
      case 'signal':
        _onSignal(data);
      case 'finished':
        _onFinished(data);
      case 'failed':
        _onFailed(data);
    }
  }

  void _onIncoming(Map<String, dynamic> data) {
    // Уже в звонке — второй не берём, сервер сам пришлёт вызывающему «занято».
    if (_session != null) return;
    final from = data['from'];
    if (from is! Map) return;
    final peer = CallPeer.fromJson(from.cast<String, dynamic>());
    final session = CallSession(
      peer: peer,
      video: data['kind'] == 'video',
      outgoing: false,
      chatId: data['chatId'] as String?,
    )..callId = data['callId'] as String?;
    if (session.callId == null) return;
    session.phase = CallPhase.incoming;
    _session = session;
    _openScreen();
    notifyListeners();
  }

  Future<void> _onRinging(Map<String, dynamic> data) async {
    final session = _session;
    if (session == null || !session.outgoing) return;
    session.callId ??= data['callId'] as String?;
    session.phase = CallPhase.outgoing;
    notifyListeners();
    // Медиа и offer готовим сразу: к моменту ответа соединение уже начнёт
    // устанавливаться, и первый звук не задерживается.
    await _startMediaAndOffer();
  }

  void _onAccepted(Map<String, dynamic> data) {
    final session = _session;
    if (session == null || session.callId != data['callId']) return;
    session.phase = CallPhase.connecting;
    notifyListeners();
  }

  void _onSignal(Map<String, dynamic> data) {
    final session = _session;
    if (session == null || session.callId != data['callId']) return;
    final signal = (data['data'] as Map?)?.cast<String, dynamic>();
    if (signal == null) return;
    // Согласие ещё не дано — разберём сигналы после «Ответить».
    if (session.phase == CallPhase.incoming) {
      _pendingSignals.add(signal);
      return;
    }
    unawaited(_applySignal(signal));
  }

  void _onFinished(Map<String, dynamic> data) {
    final session = _session;
    if (session == null || session.callId != data['callId']) return;
    _close(
      reason: data['reason'] as String?,
      durationSec: data['durationSec'] as int?,
      notifyPeer: false,
    );
  }

  void _onFailed(Map<String, dynamic> data) {
    final session = _session;
    if (session == null) return;
    session.error = _failureText(data['reason'] as String?);
    _close(reason: session.error, keepError: true, notifyPeer: false);
  }

  String _failureText(String? reason) {
    switch (reason) {
      case 'offline':
        return 'Собеседник не в сети';
      case 'busy':
        return 'Собеседник уже разговаривает';
      case 'unavailable':
        return 'Звонок недоступен';
      default:
        return 'Не удалось позвонить';
    }
  }

  /// Начать звонок. Возвращает false, если уже идёт другой разговор.
  bool startCall({required CallPeer peer, required bool video, String? chatId}) {
    if (_session != null) return false;
    final session = CallSession(peer: peer, video: video, outgoing: true, chatId: chatId);
    session.phase = CallPhase.outgoing;
    _session = session;
    _openScreen();
    RealtimeService.instance.inviteCall(calleeId: peer.id, video: video, chatId: chatId);
    notifyListeners();
    return true;
  }

  /// Ответить на входящий: только после этого включаем камеру и микрофон.
  Future<void> accept() async {
    final session = _session;
    if (session == null || session.phase != CallPhase.incoming) return;
    session.phase = CallPhase.connecting;
    notifyListeners();
    RealtimeService.instance.acceptCall(session.callId!);
    await _ensurePeer();
    final queued = List<Map<String, dynamic>>.from(_pendingSignals);
    _pendingSignals.clear();
    for (final signal in queued) {
      await _applySignal(signal);
    }
  }

  void decline() {
    final session = _session;
    if (session == null || session.phase == CallPhase.finished) return;
    _close(reason: 'declined');
  }

  /// Завершить звонок: пока собеседник не ответил — это отмена, иначе сброс.
  void hangup() {
    final session = _session;
    if (session == null || session.phase == CallPhase.finished) return;
    _close(reason: 'hangup');
  }

  /// Закрыть экран звонка вручную (после ошибки или завершения).
  void dismiss() {
    _closeTimer?.cancel();
    _closeTimer = null;
    _session = null;
    notifyListeners();
    _closeScreen();
  }

  void toggleMute() {
    final stream = _localStream;
    final session = _session;
    if (stream == null || session == null) return;
    session.muted = !session.muted;
    for (final track in stream.getAudioTracks()) {
      track.enabled = !session.muted;
    }
    notifyListeners();
  }

  Future<void> toggleCamera() async {
    final session = _session;
    if (session == null || !session.video) return;
    session.cameraOn = !session.cameraOn;
    for (final track in _localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = session.cameraOn;
    }
    notifyListeners();
  }

  Future<void> switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? <MediaStreamTrack>[];
    for (final track in tracks) {
      try {
        await Helper.switchCamera(track);
      } catch (_) {
        // На вебе переключение камер не поддерживается — молча пропускаем.
      }
    }
  }

  Future<void> _startMediaAndOffer() async {
    final session = _session;
    if (session == null || _offerSent) return;
    await _ensurePeer();
    final pc = _pc;
    if (pc == null || _offerSent) return;
    _offerSent = true;
    try {
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      RealtimeService.instance.sendCallSignal(session.callId!, {
        'type': 'offer',
        'sdp': offer.sdp,
      });
    } catch (err) {
      session.error = 'Не удалось установить соединение';
      _close(reason: session.error, keepError: true);
    }
  }

  Future<void> _ensurePeer() async {
    final session = _session;
    if (session == null) return;
    await _ensureRenderers();
    if (_pc != null) return;

    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': session.video
            ? {'facingMode': 'user', 'width': 1280, 'height': 720}
            : false,
      });
    } catch (err) {
      session.error = session.video
          ? 'Нет доступа к камере и микрофону'
          : 'Нет доступа к микрофону';
      _close(reason: session.error, keepError: true);
      return;
    }

    _localRenderer.srcObject = _localStream;
    final pc = await createPeerConnection(_iceServers);
    _pc = pc;

    for (final track in _localStream!.getTracks()) {
      await pc.addTrack(track, _localStream!);
    }

    pc.onIceCandidate = (candidate) {
      final value = candidate.candidate;
      if (value == null || value.isEmpty) return;
      final callId = _session?.callId;
      if (callId == null) return;
      RealtimeService.instance.sendCallSignal(callId, {
        'type': 'ice',
        'candidate': value,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      });
    };

    pc.onTrack = (event) {
      if (event.streams.isEmpty) return;
      _remoteRenderer.srcObject = event.streams.first;
      notifyListeners();
    };

    pc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _markActive();
      } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _close(reason: 'connection_lost');
      }
    };

    notifyListeners();
  }

  Future<void> _applySignal(Map<String, dynamic> signal) async {
    final session = _session;
    if (session == null) return;
    try {
      await _applySignalUnsafe(signal);
    } catch (err) {
      session.error = 'Не удалось установить соединение';
      _close(reason: session.error, keepError: true);
    }
  }

  Future<void> _applySignalUnsafe(Map<String, dynamic> signal) async {
    final session = _session;
    if (session == null) return;
    final type = signal['type'] as String?;
    if (type == 'offer') {
      await _ensurePeer();
      final pc = _pc;
      if (pc == null) return;
      await pc.setRemoteDescription(RTCSessionDescription(signal['sdp'] as String?, 'offer'));
      _remoteDescriptionSet = true;
      await _flushIce();
      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);
      RealtimeService.instance.sendCallSignal(session.callId!, {
        'type': 'answer',
        'sdp': answer.sdp,
      });
    } else if (type == 'answer') {
      final pc = _pc;
      if (pc == null) return;
      await pc.setRemoteDescription(RTCSessionDescription(signal['sdp'] as String?, 'answer'));
      _remoteDescriptionSet = true;
      await _flushIce();
    } else if (type == 'ice') {
      final candidate = RTCIceCandidate(
        signal['candidate'] as String?,
        signal['sdpMid'] as String?,
        signal['sdpMLineIndex'] as int?,
      );
      if (!_remoteDescriptionSet) {
        _pendingIce.add(candidate);
        return;
      }
      await _pc?.addCandidate(candidate);
    }
  }

  Future<void> _flushIce() async {
    final queued = List<RTCIceCandidate>.from(_pendingIce);
    _pendingIce.clear();
    for (final candidate in queued) {
      await _pc?.addCandidate(candidate);
    }
  }

  void _markActive() {
    final session = _session;
    if (session == null || session.phase == CallPhase.active) return;
    session.phase = CallPhase.active;
    session.activeSince = DateTime.now();
    session.durationSec = 0;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = _session;
      if (current == null) return;
      current.durationSec += 1;
      notifyListeners();
    });
    notifyListeners();
  }

  void _openScreen() {
    if (_route != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = appNavigatorKey.currentState;
      if (navigator == null || _route != null) return;
      final route = MaterialPageRoute<void>(builder: (_) => const CallScreen());
      _route = route;
      navigator.push(route).whenComplete(() => _route = null);
    });
  }

  /// Убрать экран звонка, даже если поверх успели открыть что-то ещё.
  void _closeScreen() {
    final route = _route;
    if (route == null) return;
    _route = null;
    appNavigatorKey.currentState?.removeRoute(route);
  }

  /// Закрыть звонок на своей стороне: остановить медиа и убрать экран.
  void _close({
    String? reason,
    int? durationSec,
    bool keepError = false,
    bool notifyPeer = true,
  }) {
    final session = _session;
    // Уже закрыт (например, мы сами оборвали, а сервер прислал подтверждение):
    // повторное закрытие не должно стирать показанную ошибку.
    if (session == null || session.phase == CallPhase.finished) return;
    if (notifyPeer) _notifyPeerEnd(session);
    session.phase = CallPhase.finished;
    session.endReason = reason;
    if (durationSec != null && durationSec > session.durationSec) {
      session.durationSec = durationSec;
    }
    _ticker?.cancel();
    _ticker = null;
    notifyListeners();
    _teardown();

    // Ошибку показываем, пока человек сам не закроет: иначе он не успеет
    // прочитать, почему звонок не состоялся.
    if (keepError) return;

    _closeTimer?.cancel();
    _closeTimer = Timer(const Duration(milliseconds: 1200), () {
      // За это время могли начать новый звонок — его не трогаем.
      if (_session != session) return;
      _session = null;
      if (!keepError) session.error = null;
      notifyListeners();
      _closeScreen();
    });
  }

  /// Сказать серверу, что звонок с нашей стороны закончен: иначе собеседник
  /// продолжает ждать (например, если не дали доступ к микрофону).
  void _notifyPeerEnd(CallSession session) {
    final callId = session.callId;
    if (callId == null) return;
    final realtime = RealtimeService.instance;
    switch (session.phase) {
      case CallPhase.incoming:
        realtime.declineCall(callId);
      case CallPhase.outgoing:
        realtime.cancelCall(callId);
      case CallPhase.connecting:
      case CallPhase.active:
        realtime.endCall(callId);
      case CallPhase.idle:
      case CallPhase.finished:
        break;
    }
  }

  void _teardown() {
    for (final track in _localStream?.getTracks() ?? <MediaStreamTrack>[]) {
      track.stop();
    }
    _localStream = null;
    _localRenderer.srcObject = null;
    _remoteRenderer.srcObject = null;
    _pc?.close();
    _pc = null;
    _remoteDescriptionSet = false;
    _offerSent = false;
    _pendingIce.clear();
    _pendingSignals.clear();
  }

  @override
  void dispose() {
    _events?.cancel();
    _ticker?.cancel();
    _closeTimer?.cancel();
    _teardown();
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }
}
