const test = require('node:test');
const assert = require('node:assert');

const { createCallSignaling } = require('../calls');

/// Мини-подделка io: умеет только то, что нужно сигналингу — отдавать
/// количество сокетов в комнате и рассылать события в комнату пользователя.
function fakeIo({ online = [] } = {}) {
  const sent = [];
  return {
    sent,
    sockets: {
      adapter: {
        rooms: new Map(online.map((id) => [`user:${id}`, new Set(['s'])])),
      },
    },
    to(room) {
      return {
        emit(event, payload) {
          sent.push({ room, event, payload });
        },
      };
    },
    eventsFor(userId, event) {
      return sent.filter((m) => m.room === `user:${userId}` && (!event || m.event === event));
    },
  };
}

/// Подделка prisma: хранит строки в памяти, чтобы проверить, что именно
/// сервер записывает в историю звонков.
function fakeDb({ users = {}, blocked = false } = {}) {
  const calls = new Map();
  let seq = 0;
  return {
    calls,
    blockedUser: {
      findFirst: async () => (blocked ? { blockerId: 'a', blockedId: 'b' } : null),
    },
    user: {
      findUnique: async ({ where }) => users[where.id] ?? null,
    },
    call: {
      create: async ({ data }) => {
        const row = {
          id: `call-${++seq}`,
          status: data.status,
          durationSec: 0,
          ...data,
        };
        calls.set(row.id, row);
        return row;
      },
      update: async ({ where, data }) => {
        const row = calls.get(where.id);
        assert.ok(row, `нет звонка ${where.id}`);
        Object.assign(row, data);
        return row;
      },
    },
  };
}

const USERS = {
  a: { id: 'a', nickname: 'Аня', tag: 'anya', avatarColor: 1, avatarPath: null, isBanned: false },
  b: { id: 'b', nickname: 'Боря', tag: 'borya', avatarColor: 2, avatarPath: null, isBanned: false },
};

function fakeSocket(userId) {
  const handlers = new Map();
  const emitted = [];
  return {
    user: { userId },
    emitted,
    on(event, handler) {
      handlers.set(event, handler);
    },
    emit(event, payload) {
      emitted.push({ event, payload });
    },
    async trigger(event, payload) {
      const handler = handlers.get(event);
      assert.ok(handler, `нет обработчика ${event}`);
      await handler(payload ?? {});
    },
  };
}

function setup({ online = ['a', 'b'], blocked = false } = {}) {
  const io = fakeIo({ online });
  const db = fakeDb({ users: USERS, blocked });
  const signaling = createCallSignaling({
    io,
    db,
    senderSelect: { id: true, nickname: true, tag: true, avatarColor: true, avatarPath: true },
  });
  const caller = fakeSocket('a');
  const callee = fakeSocket('b');
  signaling.register(caller);
  signaling.register(callee);
  return { io, db, signaling, caller, callee };
}

const invite = { calleeId: 'b', kind: 'audio', chatId: 'chat-1' };

test('вызов доходит до собеседника, вызывающий видит гудки', async () => {
  const { io, caller, callee, db } = setup();

  await caller.trigger('call:invite', invite);

  const [incoming] = io.eventsFor('b', 'call:incoming');
  assert.ok(incoming, 'собеседнику не пришёл входящий вызов');
  assert.equal(incoming.payload.kind, 'audio');
  assert.equal(incoming.payload.chatId, 'chat-1');
  assert.equal(incoming.payload.from.nickname, 'Аня');
  assert.ok(caller.emitted.some((m) => m.event === 'call:ringing'));
  assert.equal(db.calls.size, 1);
  assert.equal([...db.calls.values()][0].status, 'ringing');
  void callee;
});

test('согласие собеседника будит вызывающего', async () => {
  const { io, caller, callee } = setup();
  await caller.trigger('call:invite', invite);
  const callId = [...io.eventsFor('b', 'call:incoming')][0].payload.callId;

  await callee.trigger('call:accept', { callId });

  const [accepted] = io.eventsFor('a', 'call:accepted');
  assert.ok(accepted);
  assert.equal(accepted.payload.callId, callId);
});

test('SDP и ICE пересылаются только второй стороне', async () => {
  const { io, caller, callee } = setup();
  await caller.trigger('call:invite', invite);
  const callId = [...io.eventsFor('b', 'call:incoming')][0].payload.callId;
  await callee.trigger('call:accept', { callId });

  await caller.trigger('call:signal', { callId, data: { type: 'offer', sdp: 'v=0' } });

  const [signal] = io.eventsFor('b', 'call:signal');
  assert.equal(signal.payload.data.sdp, 'v=0');
  assert.equal(io.eventsFor('a', 'call:signal').length, 0, 'сигнал вернулся отправителю');
});

test('отклонение закрывает звонок у обоих и пишется в историю', async () => {
  const { io, caller, callee, db } = setup();
  await caller.trigger('call:invite', invite);
  const callId = [...io.eventsFor('b', 'call:incoming')][0].payload.callId;

  await callee.trigger('call:decline', { callId });

  assert.equal(io.eventsFor('a', 'call:finished')[0].payload.status, 'declined');
  assert.equal(io.eventsFor('b', 'call:finished')[0].payload.status, 'declined');
  assert.equal(db.calls.get(callId).status, 'declined');
  void caller;
});

test('после разговора в историю пишется длительность', async () => {
  const { io, caller, callee, db } = setup();
  await caller.trigger('call:invite', invite);
  const callId = [...io.eventsFor('b', 'call:incoming')][0].payload.callId;
  await callee.trigger('call:accept', { callId });

  await caller.trigger('call:end', { callId });

  const row = db.calls.get(callId);
  assert.equal(row.status, 'ended');
  assert.ok(row.endedAt instanceof Date);
  assert.ok(Number.isInteger(row.durationSec));
  assert.equal(io.eventsFor('b', 'call:finished')[0].payload.status, 'ended');
});

test('занятому собеседнику второй звонок не уходит', async () => {
  const { io, caller, callee } = setup();
  await caller.trigger('call:invite', invite);
  const callId = [...io.eventsFor('b', 'call:incoming')][0].payload.callId;
  await callee.trigger('call:accept', { callId });

  await caller.trigger('call:invite', { calleeId: 'b' });

  const failed = caller.emitted.find((m) => m.event === 'call:failed');
  assert.equal(failed.payload.reason, 'busy');
});

test('офлайн-собеседник получает отказ, звонок не создаётся', async () => {
  const { caller, db } = setup({ online: ['a'] });

  await caller.trigger('call:invite', invite);

  assert.equal(caller.emitted.find((m) => m.event === 'call:failed').payload.reason, 'offline');
  assert.equal(db.calls.size, 0);
});

test('заблокировавший не может позвонить', async () => {
  const { caller, db } = setup({ blocked: true });

  await caller.trigger('call:invite', invite);

  assert.equal(caller.emitted.find((m) => m.event === 'call:failed').payload.reason, 'unavailable');
  assert.equal(db.calls.size, 0);
});

test('чужой не может ответить или переслать сигнал по звонку', async () => {
  const { io, signaling, caller } = setup();
  await caller.trigger('call:invite', invite);
  const callId = [...io.eventsFor('b', 'call:incoming')][0].payload.callId;

  const stranger = fakeSocket('c');
  signaling.register(stranger);
  await stranger.trigger('call:accept', { callId });
  await stranger.trigger('call:signal', { callId, data: { type: 'offer' } });

  assert.equal(io.eventsFor('a', 'call:accepted').length, 0);
  assert.equal(io.eventsFor('b', 'call:signal').length, 0);
});

test('обрыв связи завершает звонок, чтобы собеседник не висел', async () => {
  const { io, caller, callee, db } = setup();
  await caller.trigger('call:invite', invite);
  const callId = [...io.eventsFor('b', 'call:incoming')][0].payload.callId;
  await callee.trigger('call:accept', { callId });

  io.sockets.adapter.rooms.delete('user:a');
  await caller.trigger('disconnect');

  assert.equal(io.eventsFor('b', 'call:finished')[0].payload.status, 'ended');
  assert.equal(db.calls.get(callId).status, 'ended');
});
