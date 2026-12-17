/// Веб-версия PLANT: переписка и push-уведомления для тех, кто не может
/// поставить приложение (на iOS — единственный способ получать уведомления
/// без Apple Developer Program).

const TOKEN_KEY = 'plant_web_token';

const state = {
  token: localStorage.getItem(TOKEN_KEY),
  user: null,
  chats: [],
  chatId: null,
  messages: [],
  hasMoreMessages: false,
  socket: null,
  subscribed: false,
};

const $ = (id) => document.getElementById(id);

const isIos =
  /iPad|iPhone|iPod/.test(navigator.userAgent) ||
  (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
const isStandalone =
  window.matchMedia('(display-mode: standalone)').matches || window.navigator.standalone === true;

/// Render на бесплатном тарифе просыпается до минуты, поэтому 502 на первом
/// запросе — норма, а не ошибка.
async function api(path, { method = 'GET', body } = {}) {
  for (let attempt = 0; ; attempt++) {
    const response = await fetch(path, {
      method,
      headers: {
        'Content-Type': 'application/json',
        ...(state.token ? { Authorization: `Bearer ${state.token}` } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
    });
    if (method === 'GET' && attempt < 2 && [502, 503, 504].includes(response.status)) {
      await new Promise((resolve) => setTimeout(resolve, 2000));
      continue;
    }
    const text = await response.text();
    let data = null;
    try {
      data = text ? JSON.parse(text) : null;
    } catch (_) {
      data = null;
    }
    if (!response.ok) {
      const error = new Error(data?.message || data?.error || `Ошибка ${response.status}`);
      error.status = response.status;
      throw error;
    }
    return data;
  }
}

let toastTimer = null;
function toast(text) {
  const node = $('toast');
  node.textContent = text;
  node.hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    node.hidden = true;
  }, 3200);
}

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (char) => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;',
  }[char]));
}

function formatTime(iso) {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return '';
  const today = new Date();
  const sameDay = date.toDateString() === today.toDateString();
  const time = date.toLocaleTimeString('ru-RU', { hour: '2-digit', minute: '2-digit' });
  return sameDay ? time : `${date.toLocaleDateString('ru-RU', { day: '2-digit', month: '2-digit' })} ${time}`;
}

function chatTitle(chat) {
  if (chat?.name) return chat.name;
  if (chat?.otherUser?.nickname) return chat.otherUser.nickname;
  const count = chat?.participantIds?.length || 0;
  return count > 2 ? `Группа · ${count}` : 'Чат';
}

function previewOf(message) {
  if (!message) return 'Нет сообщений';
  if (message.type === 'photo') return 'Фото';
  if (message.type === 'videoCircle') return 'Видеокружок';
  if (message.type === 'file') return `Файл: ${message.fileName || 'вложение'}`;
  return message.content || '';
}

function showView(name) {
  for (const view of ['auth-view', 'chats-view', 'chat-view']) {
    $(view).hidden = view !== `${name}-view`;
  }
  $('back-btn').hidden = name !== 'chat';
  $('bell-btn').hidden = name === 'auth';
}

async function boot(attempt = 0) {
  if (!state.token) {
    showView('auth');
    registerServiceWorker();
    return;
  }
  registerServiceWorker();
  try {
    state.user = await api('/api/auth/me');
  } catch (error) {
    if (error.status === 401) {
      logout();
      return;
    }
    if (attempt < 2) {
      toast('Сервер просыпается, подождите…');
      await new Promise((resolve) => setTimeout(resolve, 3000));
      return boot(attempt + 1);
    }
    toast('Сервер недоступен, попробуйте позже');
    showView('auth');
    return;
  }
  await enterApp();
}

async function enterApp() {
  $('title').textContent = 'PLANT';
  $('subtitle').textContent = state.user ? `@${state.user.tag}` : 'веб-версия';
  showView('chats');
  connectSocket();
  await detectSubscription();
  renderNotifySlot();
  await loadChats();
  const chatFromLink = new URLSearchParams(location.search).get('chat');
  if (chatFromLink) openChat(chatFromLink);
}

async function loadChats() {
  try {
    state.chats = await api('/api/chats');
  } catch (error) {
    toast(error.message);
    return;
  }
  renderChats();
}

function renderChats() {
  const list = $('chats-list');
  list.innerHTML = '';
  $('chats-empty').hidden = state.chats.length > 0;

  for (const chat of state.chats) {
    const item = document.createElement('li');
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'm-chat-row';
    button.addEventListener('click', () => openChat(chat.id));

    const title = chatTitle(chat);
    button.innerHTML = `
      <span class="m-avatar">${escapeHtml(title.slice(0, 1).toUpperCase())}</span>
      <span class="m-chat-text">
        <span class="m-chat-name">${escapeHtml(title)}</span>
        <span class="m-chat-preview">${escapeHtml(previewOf(chat.lastMessage))}</span>
      </span>
      <span class="m-chat-time">${escapeHtml(formatTime(chat.lastMessage?.sentAt))}</span>
    `;
    item.append(button);
    list.append(item);
  }
}

async function openChat(chatId) {
  state.chatId = chatId;
  state.messages = [];
  state.hasMoreMessages = false;
  const chat = state.chats.find((row) => row.id === chatId);
  $('title').textContent = chat ? chatTitle(chat) : 'Чат';
  $('subtitle').textContent = chat?.name ? 'группа' : 'переписка';
  showView('chat');
  state.socket?.emit('chat:join', chatId);
  await loadMessages();
}

/// Сервер отдаёт последнюю страницу истории; уже загруженные старые
/// сообщения держим, иначе каждое новое сообщение отбрасывало бы их.
function mergeMessages(fresh, older) {
  const byId = new Map();
  for (const message of older) byId.set(message.id, message);
  for (const message of fresh) byId.set(message.id, message);
  return [...byId.values()].sort((a, b) => new Date(a.sentAt) - new Date(b.sentAt));
}

async function loadMessages() {
  if (!state.chatId) return;
  try {
    const chat = await api(`/api/chats/${state.chatId}`);
    state.messages = mergeMessages(chat.messages || [], state.messages);
    state.hasMoreMessages = Boolean(chat.hasMoreMessages);
    renderMessages();
  } catch (error) {
    toast(error.message);
  }
}

async function loadOlderMessages() {
  const oldest = state.messages[0]?.sentAt;
  if (!state.chatId || !state.hasMoreMessages || !oldest) return;
  try {
    const page = await api(
      `/api/chats/${state.chatId}/messages?before=${encodeURIComponent(oldest)}&limit=50`,
    );
    state.messages = mergeMessages(page.messages || [], state.messages);
    state.hasMoreMessages = Boolean(page.hasMore);
    renderMessages();
  } catch (error) {
    toast(error.message);
  }
}

function renderMessages() {
  const box = $('messages');
  const chat = state.chats.find((row) => row.id === state.chatId);
  const isGroup = (chat?.participantIds?.length || 0) > 2 || Boolean(chat?.name);
  const wasAtBottom = box.scrollHeight - box.scrollTop - box.clientHeight < 80;
  box.innerHTML = '';
  if (state.hasMoreMessages) {
    const more = document.createElement('button');
    more.type = 'button';
    more.className = 'm-more';
    more.textContent = 'Показать более ранние';
    more.addEventListener('click', loadOlderMessages);
    box.append(more);
  }
  for (const message of state.messages) {
    const bubble = document.createElement('div');
    bubble.className = `m-msg${message.isMine ? ' mine' : ''}`;

    // В группе по тексту не понять, кто написал: подписываем чужие сообщения.
    if (isGroup && !message.isMine && message.sender?.nickname) {
      const author = document.createElement('span');
      author.className = 'm-msg-author';
      author.textContent = message.sender.nickname;
      bubble.append(author);
    }

    if (message.type === 'photo') {
      const image = document.createElement('img');
      image.src = message.content;
      image.alt = 'Фото';
      image.loading = 'lazy';
      bubble.append(image);
    } else if (message.type === 'text') {
      bubble.append(document.createTextNode(message.content));
    } else {
      const file = document.createElement('span');
      file.className = 'm-msg-file';
      file.textContent = previewOf(message);
      bubble.append(file);
    }

    const time = document.createElement('span');
    time.className = 'm-msg-time';
    time.textContent = formatTime(message.sentAt);
    bubble.append(time);
    box.append(bubble);
  }
  if (wasAtBottom) box.scrollTop = box.scrollHeight;
}

function connectSocket() {
  if (state.socket || typeof io === 'undefined' || !state.token) return;
  state.socket = io({ auth: { token: state.token } });
  state.socket.on('message:new', (payload) => {
    if (payload?.chatId && payload.chatId === state.chatId) loadMessages();
    loadChats();
  });
  state.socket.on('chat:deleted', () => loadChats());
}

async function logout() {
  // Подписка привязана к аккаунту: без отвязки уведомления продолжали бы
  // приходить на этот браузер после смены пользователя.
  if (state.subscribed) await disableNotifications();
  localStorage.removeItem(TOKEN_KEY);
  state.token = null;
  state.user = null;
  state.chats = [];
  state.chatId = null;
  state.socket?.disconnect();
  state.socket = null;
  showView('auth');
}

// ── Уведомления ─────────────────────────────────────────────

function registerServiceWorker() {
  try {
    if (!('serviceWorker' in navigator)) return;
    navigator.serviceWorker.register('/sw.js', { scope: '/' }).catch((error) => {
      console.warn('sw register failed', error);
    });
  } catch (error) {
    console.warn('sw unavailable', error);
  }
}

/// `navigator.serviceWorker.ready` не завершится, если регистрация не удалась,
/// поэтому для проверки состояния берём только уже существующую регистрацию.
async function currentRegistration() {
  if (!('serviceWorker' in navigator)) return null;
  try {
    return await navigator.serviceWorker.getRegistration('/');
  } catch (_) {
    return null;
  }
}

function withTimeout(promise, ms, message) {
  return Promise.race([
    promise,
    new Promise((_, reject) => setTimeout(() => reject(new Error(message)), ms)),
  ]);
}

function renderNotifySlot() {
  const slot = $('notify-slot');
  slot.innerHTML = '';
  $('bell-btn').classList.toggle('active', state.subscribed);

  const box = document.createElement('div');
  box.className = 'm-notify';

  const text = document.createElement('span');
  const button = document.createElement('button');
  button.type = 'button';
  button.className = 'btn btn-primary';

  if (state.subscribed) {
    text.textContent = 'Уведомления включены — сообщения придут, даже когда вкладка закрыта.';
    button.textContent = 'Выключить';
    button.classList.remove('btn-primary');
    button.classList.add('btn-ghost');
    button.addEventListener('click', disableNotifications);
  } else if (isIos && !isStandalone) {
    text.innerHTML =
      'На iPhone уведомления работают только из установленного приложения: нажмите <strong>Поделиться → На экран «Домой»</strong>, откройте PLANT с иконки и включите уведомления здесь.';
    button.textContent = 'Как это?';
    button.addEventListener('click', () =>
      toast('Safari: кнопка «Поделиться» внизу → «На экран Домой» → откройте иконку PLANT')
    );
  } else {
    text.textContent = 'Включите уведомления, чтобы не пропускать сообщения.';
    button.textContent = 'Включить';
    button.addEventListener('click', enableNotifications);
  }

  box.append(text, button);
  slot.append(box);
}

function urlBase64ToUint8Array(base64String) {
  const padding = '='.repeat((4 - (base64String.length % 4)) % 4);
  const base64 = (base64String + padding).replace(/-/g, '+').replace(/_/g, '/');
  const raw = atob(base64);
  return Uint8Array.from([...raw].map((char) => char.charCodeAt(0)));
}

async function enableNotifications() {
  if (!('serviceWorker' in navigator) || !('PushManager' in window)) {
    toast('Этот браузер не умеет push-уведомления');
    return;
  }
  try {
    registerServiceWorker();
    const registration = await withTimeout(
      navigator.serviceWorker.ready,
      10000,
      'service worker не активировался'
    );
    const permission = await Notification.requestPermission();
    if (permission !== 'granted') {
      toast('Разрешение на уведомления не выдано');
      return;
    }
    const { publicKey } = await api('/api/push/web/key');
    const existing = await registration.pushManager.getSubscription();
    const subscription =
      existing ||
      (await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: urlBase64ToUint8Array(publicKey),
      }));
    await api('/api/push/web/subscribe', {
      method: 'POST',
      body: { subscription: subscription.toJSON() },
    });
    state.subscribed = true;
    renderNotifySlot();
    toast('Уведомления включены');
  } catch (error) {
    console.warn('push subscribe failed', error);
    toast(
      isIos && !isStandalone
        ? 'Сначала добавьте сайт на экран «Домой» и откройте с иконки'
        : 'Не удалось включить уведомления'
    );
  }
}

async function disableNotifications() {
  try {
    const registration = await currentRegistration();
    const subscription = await registration?.pushManager.getSubscription();
    if (subscription) {
      await api('/api/push/web/subscribe', {
        method: 'DELETE',
        body: { endpoint: subscription.endpoint },
      });
      await subscription.unsubscribe();
    }
  } catch (error) {
    console.warn('push unsubscribe failed', error);
  }
  state.subscribed = false;
  renderNotifySlot();
  toast('Уведомления выключены');
}

async function detectSubscription() {
  if (!('PushManager' in window)) return;
  try {
    const registration = await currentRegistration();
    state.subscribed = Boolean(registration && (await registration.pushManager.getSubscription()));
  } catch (_) {
    state.subscribed = false;
  }
}

// ── События ─────────────────────────────────────────────────

$('login-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const tag = $('login-tag').value.trim().replace(/^@/, '');
  const password = $('login-password').value;
  if (!tag || !password) return;
  try {
    const data = await api('/api/auth/login', { method: 'POST', body: { tag, password } });
    state.token = data.token;
    state.user = data.user;
    localStorage.setItem(TOKEN_KEY, data.token);
    await enterApp();
  } catch (error) {
    toast(error.message === 'wrong_password' ? 'Неверный пароль' : error.message);
  }
});

$('compose-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const input = $('compose-input');
  const content = input.value.trim();
  if (!content || !state.chatId) return;
  input.value = '';
  try {
    await api(`/api/chats/${state.chatId}/messages`, {
      method: 'POST',
      body: { type: 'text', content },
    });
    await loadMessages();
    await loadChats();
  } catch (error) {
    toast(error.message);
    input.value = content;
  }
});

$('back-btn').addEventListener('click', () => {
  state.chatId = null;
  showView('chats');
  $('title').textContent = 'PLANT';
  $('subtitle').textContent = state.user ? `@${state.user.tag}` : 'веб-версия';
  loadChats();
});

$('bell-btn').addEventListener('click', () => {
  if (state.subscribed) return disableNotifications();
  return enableNotifications();
});

/// Клик по уведомлению в уже открытой вкладке: service worker присылает адрес
/// чата, страница сама открывает переписку.
navigator.serviceWorker?.addEventListener('message', (event) => {
  if (event.data?.type !== 'open-chat') return;
  const chatId = new URL(event.data.url, location.origin).searchParams.get('chat');
  if (chatId) openChat(chatId);
});

window.addEventListener('load', async () => {
  await detectSubscription();
  await boot();
});
