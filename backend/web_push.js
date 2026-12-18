const webpush = require('web-push');

/// Web Push — единственный способ отдать уведомления на iPhone без платного
/// Apple Developer Program: iOS 16.4+ умеет push для сайтов, добавленных на
/// экран «Домой». Ключи VAPID живут в app_settings, чтобы не заводить новые
/// переменные окружения в панели Render.

const PUBLIC_KEY_SETTING = 'web_push_public_key';
const PRIVATE_KEY_SETTING = 'web_push_private_key';

let vapid = null;

async function ensureTable(db) {
  await db.$executeRawUnsafe(`CREATE TABLE IF NOT EXISTS "web_push_subscriptions" (
    "endpoint" TEXT NOT NULL,
    "user_id" TEXT NOT NULL,
    "p256dh" TEXT NOT NULL,
    "auth" TEXT NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "web_push_subscriptions_pkey" PRIMARY KEY ("endpoint")
  )`);
  await db.$executeRawUnsafe(
    'CREATE INDEX IF NOT EXISTS "web_push_subscriptions_user_id_idx" ON "web_push_subscriptions"("user_id")'
  );
}

async function readSetting(db, key) {
  const rows = await db.$queryRawUnsafe('SELECT "value" FROM "app_settings" WHERE "key" = $1', key);
  return rows[0]?.value || null;
}

async function writeSetting(db, key, value) {
  await db.$executeRawUnsafe(
    'INSERT INTO "app_settings" ("key", "value") VALUES ($1, $2) ON CONFLICT ("key") DO UPDATE SET "value" = EXCLUDED."value"',
    key,
    value
  );
}

async function ensureVapid(db, subject) {
  if (vapid) return vapid;

  let publicKey = process.env.VAPID_PUBLIC_KEY || (await readSetting(db, PUBLIC_KEY_SETTING));
  let privateKey = process.env.VAPID_PRIVATE_KEY || (await readSetting(db, PRIVATE_KEY_SETTING));

  if (!publicKey || !privateKey) {
    const generated = webpush.generateVAPIDKeys();
    publicKey = generated.publicKey;
    privateKey = generated.privateKey;
    await writeSetting(db, PUBLIC_KEY_SETTING, publicKey);
    await writeSetting(db, PRIVATE_KEY_SETTING, privateKey);
    console.log('Web Push: сгенерированы VAPID-ключи.');
  }

  webpush.setVapidDetails(subject || 'https://plant-api-n9p4.onrender.com', publicKey, privateKey);
  vapid = { publicKey, privateKey };
  return vapid;
}

async function publicKey(db, subject) {
  const keys = await ensureVapid(db, subject);
  return keys.publicKey;
}

/// Подписка привязана к браузеру, а не к аккаунту: при входе под другим
/// пользователем она переезжает, иначе уведомления уходили бы не туда.
async function saveSubscription(db, userId, subscription) {
  const endpoint = subscription?.endpoint;
  const p256dh = subscription?.keys?.p256dh;
  const auth = subscription?.keys?.auth;
  if (!endpoint || !p256dh || !auth) throw new Error('invalid_subscription');

  await db.$executeRawUnsafe(
    `INSERT INTO "web_push_subscriptions" ("endpoint", "user_id", "p256dh", "auth")
     VALUES ($1, $2, $3, $4)
     ON CONFLICT ("endpoint") DO UPDATE SET "user_id" = EXCLUDED."user_id"`,
    endpoint,
    userId,
    p256dh,
    auth
  );
}

async function removeSubscription(db, endpoint) {
  if (!endpoint) return;
  await db.$executeRawUnsafe('DELETE FROM "web_push_subscriptions" WHERE "endpoint" = $1', endpoint);
}

/// Prisma не превращает JS-массив в Postgres-массив предсказуемо,
/// поэтому плейсхолдеры строим руками.
function placeholders(count, from = 1) {
  return Array.from({ length: count }, (_, i) => `$${from + i}`).join(', ');
}

async function subscriptionsForUsers(db, userIds) {
  if (!userIds.length) return [];
  const rows = await db.$queryRawUnsafe(
    `SELECT "endpoint", "p256dh", "auth" FROM "web_push_subscriptions" WHERE "user_id" IN (${placeholders(userIds.length)})`,
    ...userIds
  );
  return rows.map((row) => ({
    endpoint: row.endpoint,
    keys: { p256dh: row.p256dh, auth: row.auth },
  }));
}

async function deliver(db, subject, userIds, payload) {
  await ensureVapid(db, subject);
  const subscriptions = await subscriptionsForUsers(db, userIds);
  if (!subscriptions.length) return { sent: 0, total: 0 };

  const body = JSON.stringify(payload);
  let sent = 0;
  const stale = [];

  await Promise.all(
    subscriptions.map(async (subscription) => {
      try {
        await webpush.sendNotification(subscription, body, { TTL: 3600, urgency: 'high' });
        sent += 1;
      } catch (error) {
        // 404/410 — подписка отозвана (приложение удалили или переустановили).
        if (error.statusCode === 404 || error.statusCode === 410) {
          stale.push(subscription.endpoint);
        } else {
          console.error('Web Push: ошибка отправки:', error.statusCode || error.message);
        }
      }
    })
  );

  if (stale.length) {
    await db.$executeRawUnsafe(
      `DELETE FROM "web_push_subscriptions" WHERE "endpoint" IN (${placeholders(stale.length)})`,
      ...stale
    );
  }

  return { sent, total: subscriptions.length };
}

async function sendMessageWebPush(db, { chatId, senderId, senderName, preview, isGroup, groupName, subject }) {
  const participants = await db.chatParticipant.findMany({ where: { chatId } });
  const recipientIds = participants.map((p) => p.userId).filter((id) => id !== senderId);
  if (!recipientIds.length) return { sent: 0, total: 0 };

  const title = isGroup && groupName ? `${groupName} · ${senderName}` : senderName;
  return deliver(db, subject, recipientIds, {
    title,
    body: preview || 'Новое сообщение',
    url: `/app/?chat=${chatId}`,
    tag: `chat-${chatId}`,
  });
}

async function sendTestWebPush(db, userId, subject) {
  return deliver(db, subject, [userId], {
    title: 'PLANT',
    body: 'Уведомления работают 🌿',
    url: '/m',
    tag: 'test',
  });
}

async function webPushStatus(db) {
  const rows = await db.$queryRawUnsafe('SELECT COUNT(*)::int AS count FROM "web_push_subscriptions"');
  return { subscriptions: rows[0]?.count || 0 };
}

module.exports = {
  ensureTable,
  publicKey,
  saveSubscription,
  removeSubscription,
  sendMessageWebPush,
  sendTestWebPush,
  webPushStatus,
};
