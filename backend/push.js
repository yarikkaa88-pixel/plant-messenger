/// Отправка push-уведомлений через Firebase Cloud Messaging.
///
/// Firebase инициализируется лениво и только если заданы креденшелы.
/// Это позволяет запускать сервер без Firebase — тогда push просто
/// не отправляются, а остальной функционал работает как обычно.
const path = require('path');
const fs = require('fs');
const admin = require('firebase-admin');

// В firebase-admin v14 модуль messaging вынесен из корня пакета:
// вместо admin.messaging() используется getMessaging() из 'firebase-admin/messaging'.
// Импортируем лениво, чтобы работать и со старыми версиями.
let latestMessaging = null;
try {
  latestMessaging = require('firebase-admin/messaging');
} catch (_) {
  latestMessaging = null;
}

const { db } = require('./db');

let messaging = null;
let initAttempted = false;

/// Креденшелы можно передать одним из способов (в порядке приоритета):
/// 1. FIREBASE_SERVICE_ACCOUNT — JSON сервисного аккаунта целиком (для Railway/хостингов).
/// 2. FIREBASE_SERVICE_ACCOUNT_PATH — путь до JSON-файла.
/// 3. GOOGLE_APPLICATION_CREDENTIALS — стандартная переменная Google.
/// 4. Автопоиск: файл `*firebase-adminsdk*.json` в backend/ или в корне проекта.
function loadServiceAccount() {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (raw && raw.trim()) {
    try {
      return JSON.parse(raw);
    } catch (e) {
      console.error('FIREBASE_SERVICE_ACCOUNT: не удалось разобрать JSON:', e.message);
      return null;
    }
  }

  const filePath = process.env.FIREBASE_SERVICE_ACCOUNT_PATH;
  if (filePath && filePath.trim()) {
    const resolved = path.isAbsolute(filePath)
      ? filePath
      : path.join(__dirname, filePath);
    try {
      return JSON.parse(fs.readFileSync(resolved, 'utf8'));
    } catch (e) {
      console.error(`FIREBASE_SERVICE_ACCOUNT_PATH (${resolved}): ${e.message}`);
      return null;
    }
  }

  return findServiceAccountFile();
}

/// Ищем скачанный из Firebase ключ рядом с сервером, чтобы не требовать
/// настройки переменных при локальном запуске. Смотрим backend/, корень
/// проекта и текущую рабочую папку — ключ часто кладут в корень.
function findServiceAccountFile() {
  const searchDirs = [
    __dirname,
    path.join(__dirname, '..'),
    path.join(__dirname, '..', '..'),
    process.cwd(),
  ];
  const seen = new Set();

  for (const dir of searchDirs) {
    if (seen.has(dir)) continue;
    seen.add(dir);

    let entries;
    try {
      entries = fs.readdirSync(dir);
    } catch (_) {
      continue;
    }

    const match = entries.find(
      (name) =>
        name.endsWith('.json') &&
        /adminsdk|service[-_]?account/i.test(name) &&
        !name.includes('package'),
    );
    if (!match) continue;

    const full = path.join(dir, match);
    try {
      const parsed = JSON.parse(fs.readFileSync(full, 'utf8'));
      // Отсеиваем google-services.json и прочие файлы с другим содержимым.
      if (parsed.type !== 'service_account' || !parsed.private_key) continue;
      console.log(`FCM: ключ сервисного аккаунта найден: ${full}`);
      return parsed;
    } catch (_) {
      continue;
    }
  }

  return null;
}

/// Число уже инициализированных приложений Firebase.
/// В firebase-admin v14 `admin.apps` больше нет — используем getApps().
function initializedAppCount() {
  if (typeof admin.getApps === 'function') return admin.getApps().length;
  return Array.isArray(admin.apps) ? admin.apps.length : 0;
}

/// Получить конструктор сертификата — в v14 он в admin.cert,
/// в старых версиях — в admin.credential.cert.
function certFrom(serviceAccount) {
  const certFn = typeof admin.cert === 'function'
    ? admin.cert
    : admin.credential?.cert;
  if (typeof certFn !== 'function') {
    throw new Error('не найден метод cert() у firebase-admin');
  }
  return certFn.call(admin.credential || admin, serviceAccount);
}

function initMessaging() {
  if (initAttempted) return messaging;
  initAttempted = true;

  const serviceAccount = loadServiceAccount();
  const hasAdc = Boolean(process.env.GOOGLE_APPLICATION_CREDENTIALS);

  if (!serviceAccount && !hasAdc) {
    console.warn('FCM: креденшелы не заданы — push-уведомления отключены.');
    return null;
  }

  try {
    if (initializedAppCount() === 0) {
      admin.initializeApp(
        serviceAccount
          ? {
              credential: certFrom(serviceAccount),
              projectId: serviceAccount.project_id,
            }
          : {},
      );
    }
    messaging = createMessaging();
    console.log('FCM: firebase-admin инициализирован.');
  } catch (e) {
    console.error('FCM: ошибка инициализации firebase-admin:', e.message);
    messaging = null;
  }
  return messaging;
}

/// Получить инстанс Messaging с учётом версии SDK.
function createMessaging() {
  if (latestMessaging && typeof latestMessaging.getMessaging === 'function') {
    return latestMessaging.getMessaging();
  }
  if (typeof admin.messaging === 'function') {
    return admin.messaging();
  }
  throw new Error('не найден Messaging API у firebase-admin');
}

/// Сохранить FCM-токен устройства за пользователем.
/// Токен уникален: если он уже был привязан к другому аккаунту (например,
/// пользователь вышел и вошёл под другим), привязка переезжает к новому.
async function saveToken(userId, token, platform = 'android') {
  return db.pushToken.upsert({
    where: { token },
    create: { userId, token, platform },
    update: { userId, platform },
  });
}

/// Отвязать токен (выход из аккаунта).
async function removeToken(token) {
  await db.pushToken.deleteMany({ where: { token } });
}

/// Отправить уведомление о новом сообщении всем участникам чата,
/// кроме автора. Возвращает число успешно отправленных уведомлений.
async function sendMessagePush({ chatId, senderId, senderName, preview, isGroup, groupName }) {
  const client = initMessaging();
  if (!client) return 0;

  try {
    const participants = await db.chatParticipant.findMany({ where: { chatId } });
    const recipientIds = participants
      .map((p) => p.userId)
      .filter((id) => id !== senderId);
    if (recipientIds.length === 0) return 0;

    const tokens = await db.pushToken.findMany({
      where: { userId: { in: recipientIds } },
    });
    if (tokens.length === 0) return 0;

    const title = isGroup && groupName ? `${groupName} · ${senderName}` : senderName;
    const data = { chatId, type: 'message' };

    // Шлём пачкой до 500 токенов (лимит FCM sendEachForMulticast).
    let sent = 0;
    for (let i = 0; i < tokens.length; i += 500) {
      const batch = tokens.slice(i, i + 500);
      const response = await client.sendEachForMulticast({
        tokens: batch.map((t) => t.token),
        notification: { title, body: preview },
        data,
        android: {
          priority: 'high',
          notification: {
            channelId: 'plant_messages',
            sound: 'default',
          },
        },
        apns: {
          payload: { aps: { sound: 'default', badge: 1 } },
        },
      });
      sent += response.successCount;

      // Удаляем мёртвые токены, чтобы не копить мусор.
      const stale = [];
      response.responses.forEach((r, index) => {
        if (r.success) return;
        const code = r.error?.code || '';
        if (
          code === 'messaging/registration-token-not-registered' ||
          code === 'messaging/invalid-registration-token'
        ) {
          stale.push(batch[index].token);
        }
      });
      if (stale.length) {
        await db.pushToken.deleteMany({ where: { token: { in: stale } } });
      }
    }
    return sent;
  } catch (e) {
    console.error('FCM: ошибка отправки push:', e.message);
    return 0;
  }
}

/// Отправить уведомление о новом посте в канале всем подписчикам,
/// кроме автора поста. Возвращает число успешно отправленных уведомлений.
async function sendChannelPostPush({ channelId, authorId, channelName, preview, postType, fileName }) {
  const client = initMessaging();
  if (!client) return 0;

  try {
    const subscribers = await db.channelSubscriber.findMany({ where: { channelId } });
    const recipientIds = subscribers
      .map((s) => s.userId)
      .filter((id) => id !== authorId);
    if (recipientIds.length === 0) return 0;

    const tokens = await db.pushToken.findMany({
      where: { userId: { in: recipientIds } },
    });
    if (tokens.length === 0) return 0;

    const body = postType === 'photo'
      ? '📷 Фото'
      : postType === 'videoCircle'
        ? '⭕ Видеокружок'
        : postType === 'file'
          ? `📎 ${fileName || 'Файл'}`
          : (preview || '').slice(0, 150);

    let sent = 0;
    for (let i = 0; i < tokens.length; i += 500) {
      const batch = tokens.slice(i, i + 500);
      const response = await client.sendEachForMulticast({
        tokens: batch.map((t) => t.token),
        notification: { title: channelName, body },
        data: { channelId, type: 'channel_post' },
        android: {
          priority: 'high',
          notification: { channelId: 'plant_messages', sound: 'default' },
        },
        apns: { payload: { aps: { sound: 'default', badge: 1 } } },
      });
      sent += response.successCount;

      const stale = [];
      response.responses.forEach((r, index) => {
        if (r.success) return;
        const code = r.error?.code || '';
        if (
          code === 'messaging/registration-token-not-registered' ||
          code === 'messaging/invalid-registration-token'
        ) {
          stale.push(batch[index].token);
        }
      });
      if (stale.length) {
        await db.pushToken.deleteMany({ where: { token: { in: stale } } });
      }
    }
    return sent;
  } catch (e) {
    console.error('FCM: ошибка отправки push о посте:', e.message);
    return 0;
  }
}

/// Состояние push: настроен ли Firebase и сколько устройств подписано.
/// Нужно админке, чтобы понять, почему уведомления не приходят.
async function pushStatus() {
  const client = initMessaging();
  const tokens = await db.pushToken.count();
  return { configured: Boolean(client), tokens };
}

/// Тестовое уведомление на все устройства пользователя.
async function sendTestPush(userId) {
  const client = initMessaging();
  if (!client) return { configured: false, sent: 0, total: 0 };

  const tokens = await db.pushToken.findMany({ where: { userId } });
  if (tokens.length === 0) return { configured: true, sent: 0, total: 0 };

  const response = await client.sendEachForMulticast({
    tokens: tokens.map((t) => t.token),
    notification: { title: 'PLANT', body: 'Уведомления работают 🌿' },
    data: { type: 'test' },
    android: {
      priority: 'high',
      notification: { channelId: 'plant_messages', sound: 'default' },
    },
    apns: { payload: { aps: { sound: 'default', badge: 1 } } },
  });

  const stale = [];
  response.responses.forEach((r, index) => {
    const code = r.error?.code || '';
    if (code === 'messaging/registration-token-not-registered' || code === 'messaging/invalid-registration-token') {
      stale.push(tokens[index].token);
    }
  });
  if (stale.length) await db.pushToken.deleteMany({ where: { token: { in: stale } } });

  return { configured: true, sent: response.successCount, total: tokens.length };
}

module.exports = {
  saveToken,
  removeToken,
  sendMessagePush,
  sendChannelPostPush,
  pushStatus,
  sendTestPush,
};
