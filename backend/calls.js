/// Сигналинг звонков поверх Socket.IO.
///
/// Сервер не трогает медиа: он только сводит двух участников, пересылает
/// SDP/ICE и ведёт историю звонка в таблице `calls`. Звук и видео идут
/// напрямую между устройствами (WebRTC), поэтому нагрузка на сервер
/// не зависит от длительности разговора.
const RING_TIMEOUT_MS = 45_000;

function peerOf(call, userId) {
  return call.callerId === userId ? call.calleeId : call.callerId;
}

function roomOf(userId) {
  return `user:${userId}`;
}

async function isBlockedPair(db, a, b) {
  const row = await db.blockedUser.findFirst({
    where: {
      OR: [
        { blockerId: a, blockedId: b },
        { blockerId: b, blockedId: a },
      ],
    },
  });
  return Boolean(row);
}

async function finishCall(activeCalls, db, callId, status) {
  const call = activeCalls.get(callId);
  if (!call) return null;
  if (call.timer) clearTimeout(call.timer);
  activeCalls.delete(callId);

  const endedAt = new Date();
  const durationSec = call.accepted
    ? Math.max(0, Math.round((endedAt.getTime() - call.answeredAt) / 1000))
    : 0;

  try {
    await db.call.update({
      where: { id: callId },
      data: { status, endedAt, durationSec },
    });
  } catch (err) {
    console.error('call update failed:', err.message);
  }

  return { call, durationSec, endedAt };
}

function createCallSignaling({ io, db, senderSelect }) {
  /// Активные вызовы этого сервера: по ним отклоняется второй звонок,
  /// находится вторая сторона для пересылки сигналов и закрывается звонок
  /// при обрыве связи.
  /// callId -> { callerId, calleeId, kind, chatId, accepted, answeredAt, timer }
  const activeCalls = new Map();

  /// Кто-то из пары сейчас в звонке (или звонит) — новый вызов не пропускаем.
  const busyFor = (userId) => {
    for (const call of activeCalls.values()) {
      if (call.callerId === userId || call.calleeId === userId) return call;
    }
    return null;
  };

  const peerJson = (user) =>
    user
      ? {
          id: user.id,
          nickname: user.nickname,
          tag: user.tag,
          avatarColor: user.avatarColor,
          avatarPath: user.avatarPath,
        }
      : null;

  const emitTo = (userId, event, payload) => io.to(roomOf(userId)).emit(event, payload);

  function register(socket) {
    const userId = socket.user?.userId;
    if (!userId) return;

    /// Вызов закончился — сообщаем обеим сторонам и чистим состояние.
    const notifyEnd = async (callId, status, reason) => {
      const call = activeCalls.get(callId);
      if (!call) return;
      const result = await finishCall(activeCalls, db, callId, status);
      if (!result) return;
      const payload = {
        callId,
        status,
        reason: reason || null,
        durationSec: result.durationSec,
        endedAt: result.endedAt.toISOString(),
      };
      emitTo(call.callerId, 'call:finished', payload);
      emitTo(call.calleeId, 'call:finished', payload);
    };

    socket.on('call:invite', async (payload = {}) => {
      const calleeId = typeof payload.calleeId === 'string' ? payload.calleeId : null;
      const kind = payload.kind === 'video' ? 'video' : 'audio';
      const chatId = typeof payload.chatId === 'string' ? payload.chatId : null;
      if (!calleeId || calleeId === userId) {
        return socket.emit('call:failed', { reason: 'bad_target' });
      }

      const busy = busyFor(userId);
      if (busy) return socket.emit('call:failed', { reason: 'busy' });
      if (busyFor(calleeId)) return socket.emit('call:failed', { reason: 'busy' });
      if (await isBlockedPair(db, userId, calleeId)) {
        return socket.emit('call:failed', { reason: 'unavailable' });
      }

      const callee = await db.user.findUnique({
        where: { id: calleeId },
        select: { ...senderSelect, isBanned: true },
      });
      if (!callee || callee.isBanned) return socket.emit('call:failed', { reason: 'unavailable' });

      const online = (io.sockets.adapter.rooms.get(roomOf(calleeId))?.size || 0) > 0;
      if (!online) return socket.emit('call:failed', { reason: 'offline' });

      const caller = await db.user.findUnique({ where: { id: userId }, select: senderSelect });

      const row = await db.call.create({
        data: { callerId: userId, calleeId, chatId, kind, status: 'ringing' },
      });

      const call = {
        callerId: userId,
        calleeId,
        kind,
        chatId,
        accepted: false,
        answeredAt: 0,
        timer: null,
      };
      call.timer = setTimeout(() => {
        notifyEnd(row.id, 'missed', 'no_answer');
      }, RING_TIMEOUT_MS);
      activeCalls.set(row.id, call);

      emitTo(calleeId, 'call:incoming', {
        callId: row.id,
        kind,
        chatId,
        from: peerJson(caller),
      });
      socket.emit('call:ringing', { callId: row.id, kind, to: peerJson(callee) });
    });

    socket.on('call:accept', async (payload = {}) => {
      const call = activeCalls.get(payload.callId);
      if (!call || call.calleeId !== userId || call.accepted) return;
      if (call.timer) clearTimeout(call.timer);
      call.accepted = true;
      call.answeredAt = Date.now();
      call.timer = null;
      await db.call
        .update({ where: { id: payload.callId }, data: { status: 'accepted', answeredAt: new Date() } })
        .catch((err) => console.error('call accept failed:', err.message));
      emitTo(call.callerId, 'call:accepted', { callId: payload.callId });
    });

    socket.on('call:decline', async (payload = {}) => {
      const call = activeCalls.get(payload.callId);
      if (!call || call.calleeId !== userId) return;
      await notifyEnd(payload.callId, 'declined', 'declined');
    });

    socket.on('call:cancel', async (payload = {}) => {
      const call = activeCalls.get(payload.callId);
      if (!call || call.callerId !== userId) return;
      await notifyEnd(payload.callId, 'canceled', 'canceled');
    });

    socket.on('call:end', async (payload = {}) => {
      const call = activeCalls.get(payload.callId);
      if (!call || (call.callerId !== userId && call.calleeId !== userId)) return;
      await notifyEnd(payload.callId, 'ended', 'hangup');
    });

    /// SDP и ICE пересылаются как есть: сервер в них не разбирается.
    socket.on('call:signal', (payload = {}) => {
      const call = activeCalls.get(payload.callId);
      if (!call || (call.callerId !== userId && call.calleeId !== userId)) return;
      emitTo(peerOf(call, userId), 'call:signal', {
        callId: payload.callId,
        data: payload.data ?? null,
      });
    });

    /// Связь пропала посреди звонка — собеседник не должен висеть в трубке.
    socket.on('disconnect', async () => {
      for (const [callId, call] of activeCalls) {
        if (call.callerId !== userId && call.calleeId !== userId) continue;
        const stillOnline = (io.sockets.adapter.rooms.get(roomOf(userId))?.size || 0) > 0;
        if (stillOnline) continue;
        await notifyEnd(callId, call.accepted ? 'ended' : 'missed', 'disconnected');
      }
    });
  }

  return { register, activeCalls };
}

module.exports = { createCallSignaling, RING_TIMEOUT_MS };
