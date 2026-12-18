// Ждём звонок из браузера, отвечаем и смотрим, какой SDP он пришлёт.
const { io } = require('socket.io-client');
const BASE = 'https://plant-api-n9p4.onrender.com';
(async () => {
  const r = await fetch(`${BASE}/api/auth/login`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ tag: 'callcheck', password: 'x12345' }),
  });
  const auth = await r.json();
  const s = io(BASE, { auth: { token: auth.token }, transports: ['websocket'] });
  await new Promise((res, rej) => { s.on('connect', res); s.on('connect_error', rej); });
  console.log('слушаю входящие как', auth.user.nickname);
  s.on('call:incoming', (d) => {
    console.log('входящий от', d.from.nickname, d.kind);
    setTimeout(() => s.emit('call:accept', { callId: d.callId }), 800);
  });
  s.on('call:signal', (d) => {
    const sdp = String(d.data?.sdp || '');
    console.log('получен', d.data?.type, '| длина SDP', sdp.length, '| строк', sdp.split('\r\n').length);
    console.log('аудио в SDP:', /m=audio/.test(sdp), '| видео в SDP:', /m=video/.test(sdp));
    console.log(sdp.split('\r\n').slice(0, 6).join(' / '));
    setTimeout(() => s.emit('call:end', { callId: d.callId }), 500);
  });
  s.on('call:finished', (d) => { console.log('итог:', d.status, 'длительность', d.durationSec); process.exit(0); });
  setTimeout(() => { console.log('время вышло'); process.exit(0); }, 90000);
})().catch((e) => { console.error('ОШИБКА:', e.message); process.exit(1); });
