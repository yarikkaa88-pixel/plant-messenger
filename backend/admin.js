/// Админ-панель PLANT: вход, статистика, пользователи, настройки приложения,
/// сборки и ссылки на сайты.
///
/// Панель живёт в том же Express-приложении, что и API, поэтому авторизация —
/// httpOnly cookie с токеном сессии (плюс поддержка заголовка Authorization).

const express = require('express');
const bcrypt = require('bcryptjs');
const multer = require('multer');
const rateLimit = require('express-rate-limit');
const crypto = require('crypto');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { getSettings, saveSettings, releaseToJson, RELEASE_FIELDS } = require('./app_settings');
const webPush = require('./web_push');
const { deleteAccount } = require('./accounts');
const { pushStatus, sendTestPush } = require('./push');

const SESSION_COOKIE = 'plant_admin';
const SESSION_TTL_MS = 7 * 24 * 60 * 60 * 1000;
const PLATFORMS = new Set(['android', 'ios']);

function parseCookies(header) {
  const out = {};
  for (const part of String(header || '').split(';')) {
    const index = part.indexOf('=');
    if (index === -1) continue;
    out[part.slice(0, index).trim()] = decodeURIComponent(part.slice(index + 1).trim());
  }
  return out;
}

function cookieValue(req, name) {
  return parseCookies(req.headers.cookie)[name];
}

function sessionCookie(token, maxAgeMs) {
  const attrs = [
    `${SESSION_COOKIE}=${token}`,
    'Path=/',
    'HttpOnly',
    'SameSite=Strict',
    `Max-Age=${Math.floor(maxAgeMs / 1000)}`,
  ];
  if (String(process.env.PUBLIC_BASE_URL || '').startsWith('https://')) attrs.push('Secure');
  return attrs.join('; ');
}

/// Первый админ создаётся при старте, если в таблице ещё никого нет.
/// Пароль по умолчанию можно переопределить переменными окружения.
async function seedAdmin(db) {
  const count = await db.adminUser.count();
  if (count > 0) return null;

  const login = process.env.ADMIN_LOGIN || 'mryonk';
  const password = process.env.ADMIN_PASSWORD || '236345';
  const admin = await db.adminUser.create({
    data: { login, passwordHash: bcrypt.hashSync(password, 10) },
  });
  console.log(`Admin created: ${admin.login}`);
  return admin;
}

async function createReleaseStorage({ supabase, supabaseBucket, file }) {
  const buffer = fs.readFileSync(file.path);

  if (supabase) {
    const key = `releases/${Date.now().toString(36)}-${path.basename(file.path)}`;
    const { error } = await supabase.storage
      .from(supabaseBucket)
      .upload(key, buffer, { contentType: file.mimetype, upsert: false });
    if (!error) {
      return { storage: 'supabase', data: null, url: key, sizeBytes: buffer.length };
    }
    console.error('release upload to supabase failed:', error.message);
  }

  return { storage: 'db', data: buffer.toString('base64'), url: null, sizeBytes: buffer.length };
}

/// Размер файла по внешней ссылке: нужен только для красивого текста на сайте,
/// поэтому ошибки и таймауты не должны ломать загрузку.
async function remoteSize(url) {
  try {
    const response = await fetch(url, { method: 'HEAD', redirect: 'follow', signal: AbortSignal.timeout(8000) });
    const size = Number(response.headers.get('content-length'));
    return Number.isFinite(size) && size > 0 ? size : 0;
  } catch {
    return 0;
  }
}

function createAdminRouter({ db, supabase, supabaseBucket, jwtSecret, onUserBanned, onUserDeleted, publicBaseUrl }) {
  const router = express.Router();

  const loginLimiter = rateLimit({
    windowMs: 15 * 60 * 1000,
    limit: 10,
    standardHeaders: true,
    legacyHeaders: false,
    message: { error: 'too_many_attempts' },
  });

  const releaseUpload = multer({
    storage: multer.diskStorage({ destination: os.tmpdir() }),
    limits: { fileSize: 400 * 1024 * 1024 },
  });

  async function adminAuth(req, res, next) {
    const header = req.headers.authorization;
    const token = header?.startsWith('Bearer ') ? header.slice(7) : cookieValue(req, SESSION_COOKIE);
    if (!token) return res.status(401).json({ error: 'unauthorized' });

    const session = await db.adminSession.findUnique({
      where: { token },
      include: { admin: true },
    });
    if (!session || session.expiresAt < new Date()) {
      if (session) await db.adminSession.delete({ where: { token } }).catch(() => {});
      return res.status(401).json({ error: 'unauthorized' });
    }
    req.admin = { id: session.admin.id, login: session.admin.login };
    next();
  }

  router.post('/login', loginLimiter, async (req, res) => {
    const login = String(req.body?.login || '').trim().toLowerCase();
    const password = String(req.body?.password || '');
    if (!login || !password) return res.status(400).json({ error: 'empty_credentials' });

    const admin = await db.adminUser.findUnique({ where: { login } });
    if (!admin || !bcrypt.compareSync(password, admin.passwordHash)) {
      return res.status(401).json({ error: 'invalid_credentials' });
    }

    const token = crypto.randomBytes(32).toString('hex');
    await db.adminSession.create({
      data: {
        token,
        adminId: admin.id,
        expiresAt: new Date(Date.now() + SESSION_TTL_MS),
      },
    });
    res.setHeader('Set-Cookie', sessionCookie(token, SESSION_TTL_MS));
    res.json({ token, admin: { id: admin.id, login: admin.login } });
  });

  router.post('/logout', async (req, res) => {
    const token = cookieValue(req, SESSION_COOKIE) || req.headers.authorization?.slice(7);
    if (token) await db.adminSession.deleteMany({ where: { token } });
    res.setHeader('Set-Cookie', sessionCookie('', 0));
    res.json({ ok: true });
  });

  router.get('/me', adminAuth, (req, res) => res.json({ admin: req.admin }));

  router.get('/stats', adminAuth, async (_req, res) => {
    const [users, chats, messages, channels, posts, banned, releases] = await Promise.all([
      db.user.count(),
      db.chat.count(),
      db.message.count(),
      db.channel.count(),
      db.channelPost.count(),
      db.user.count({ where: { isBanned: true } }),
      db.appRelease.findMany({ select: { downloads: true } }),
    ]);

    const [daily] = await Promise.all([
      db.$queryRawUnsafe(
        `SELECT to_char(date_trunc('day', created_at), 'YYYY-MM-DD') AS day, count(*)::int AS count
           FROM users
          WHERE created_at > now() - interval '7 days'
          GROUP BY 1 ORDER BY 1`
      ),
    ]);
    const [active] = await db.$queryRawUnsafe(
      `SELECT count(DISTINCT sender_id)::int AS senders FROM messages WHERE sent_at > now() - interval '24 hours'`
    );
    const topCoins = await db.$queryRawUnsafe(
      `SELECT nickname, coins FROM users ORDER BY coins DESC LIMIT 5`
    );

    res.json({
      users,
      chats,
      messages,
      channels,
      posts,
      banned,
      messagesPerDay: daily,
      activeSenders24h: active?.senders || 0,
      downloads: releases.reduce((sum, row) => sum + (row.downloads || 0), 0),
      topCoins,
      push: await pushStatus().catch(() => ({ configured: false, tokens: 0 })),
    });
  });

  router.get('/push/status', adminAuth, async (_req, res) => {
    const fcm = await pushStatus().catch(() => ({ configured: false, tokens: 0 }));
    const web = await webPush.webPushStatus(db).catch(() => ({ subscriptions: 0 }));
    res.json({ ...fcm, web });
  });

  /// Проверка push: отправляет уведомление на устройства пользователя с
  /// указанным тегом. Нужна, чтобы понять, доходят ли уведомления до телефона.
  router.post('/push/test', adminAuth, async (req, res) => {
    const tag = String(req.body?.tag || '').trim().replace(/^@/, '');
    if (!tag) return res.status(400).json({ error: 'tag_required' });

    const user = await db.user.findFirst({ where: { tag }, select: { id: true, tag: true } });
    if (!user) return res.status(404).json({ error: 'user_not_found' });

    const result = await sendTestPush(user.id).catch((e) => {
      console.error('push test failed:', e.message);
      return { configured: true, sent: 0, total: 0, error: e.message };
    });
    const web = await webPush
      .sendTestWebPush(db, user.id, publicBaseUrl)
      .catch((e) => ({ sent: 0, total: 0, error: e.message }));
    res.json({ ...result, web, tag: user.tag });
  });

  router.get('/users', adminAuth, async (req, res) => {
    const query = String(req.query.query || '').trim();
    const limit = Math.min(Number(req.query.limit) || 25, 100);
    const page = Math.max(Number(req.query.page) || 1, 1);
    const offset = (page - 1) * limit;

    const users = await db.$queryRawUnsafe(
      `SELECT u.id, u.nickname, u.tag, u.phone, u.coins, u.rank,
              u.is_banned AS "isBanned", u.ban_reason AS "banReason",
              u.created_at AS "createdAt",
              (SELECT count(*) FROM messages m WHERE m.sender_id = u.id)::int AS "messages"
         FROM users u
        WHERE $1 = '' OR u.nickname ILIKE '%' || $1 || '%'
              OR u.tag ILIKE '%' || $1 || '%' OR u.phone ILIKE '%' || $1 || '%'
        ORDER BY u.created_at DESC
        LIMIT $2 OFFSET $3`,
      query,
      limit,
      offset
    );
    const [{ total }] = await db.$queryRawUnsafe(
      `SELECT count(*)::int AS total FROM users u
        WHERE $1 = '' OR u.nickname ILIKE '%' || $1 || '%'
              OR u.tag ILIKE '%' || $1 || '%' OR u.phone ILIKE '%' || $1 || '%'`,
      query
    );

    res.json({ users, total, page, limit });
  });

  router.post('/users/:id/ban', adminAuth, async (req, res) => {
    const banned = Boolean(req.body?.banned);
    const reason = String(req.body?.reason || '').slice(0, 300) || null;
    const [user] = await db.$queryRawUnsafe(
      `UPDATE users
          SET is_banned = $1, ban_reason = $2, banned_at = $3
        WHERE id = $4
        RETURNING id, nickname, is_banned AS "isBanned", ban_reason AS "banReason"`,
      banned,
      banned ? reason : null,
      banned ? new Date() : null,
      req.params.id
    );
    if (!user) return res.status(404).json({ error: 'not_found' });
    // Бан должен действовать сразу на всех устройствах, а не после перезапуска.
    if (onUserBanned) onUserBanned(user.id, banned, reason);
    res.json({ user });
  });

  /// Полное удаление аккаунта из панели. В отличие от бана необратимо:
  /// уходят сообщения, личные чаты, каналы и подписки.
  router.delete('/users/:id', adminAuth, async (req, res) => {
    if (!(await db.user.findUnique({ where: { id: req.params.id } }))) {
      return res.status(404).json({ error: 'not_found' });
    }
    try {
      await deleteAccount({ db, io: null, userId: req.params.id });
      if (onUserDeleted) onUserDeleted(req.params.id);
      res.json({ ok: true });
    } catch (error) {
      console.error('admin delete user failed:', error.message);
      res.status(500).json({ error: 'delete_failed' });
    }
  });

  router.post('/users/:id/coins', adminAuth, async (req, res) => {
    const amount = Math.trunc(Number(req.body?.amount));
    if (!Number.isFinite(amount) || amount === 0) {
      return res.status(400).json({ error: 'invalid_amount' });
    }
    const [user] = await db.$queryRawUnsafe(
      `UPDATE users SET coins = GREATEST(0, coins + $1) WHERE id = $2 RETURNING id, nickname, coins`,
      amount,
      req.params.id
    );
    if (!user) return res.status(404).json({ error: 'not_found' });
    res.json({ user });
  });

  router.post('/users/:id/rank', adminAuth, async (req, res) => {
    const rank = String(req.body?.rank || '').trim().slice(0, 32) || null;
    const [user] = await db.$queryRawUnsafe(
      `UPDATE users SET rank = $1 WHERE id = $2 RETURNING id, nickname, rank`,
      rank,
      req.params.id
    );
    if (!user) return res.status(404).json({ error: 'not_found' });
    res.json({ user });
  });

  router.get('/config', adminAuth, async (_req, res) => {
    res.json({ settings: await getSettings(db) });
  });

  router.put('/config', adminAuth, async (req, res) => {
    res.json({ settings: await saveSettings(db, req.body) });
  });

  router.get('/releases', adminAuth, async (_req, res) => {
    const rows = await db.appRelease.findMany({
      orderBy: { createdAt: 'desc' },
      select: RELEASE_FIELDS,
    });
    res.json({ releases: rows.map(releaseToJson) });
  });

  router.post('/releases', adminAuth, releaseUpload.single('file'), async (req, res) => {
    const platform = String(req.body?.platform || '').toLowerCase();
    const version = String(req.body?.version || '').trim();
    const link = String(req.body?.url || '').trim();
    if (!PLATFORMS.has(platform)) return res.status(400).json({ error: 'bad_platform' });
    if (!version) return res.status(400).json({ error: 'empty_version' });
    if (!req.file && !/^https?:\/\//i.test(link)) return res.status(400).json({ error: 'empty_file' });

    try {
      // Без файла сборка живёт по внешней ссылке (GitHub Releases, CDN): так
      // база не пухнет на десятки мегабайт и скачивание не упирается в Render.
      const stored = req.file
        ? await createReleaseStorage({ supabase, supabaseBucket, file: req.file })
        : { storage: 'url', data: null, url: link, sizeBytes: await remoteSize(link) };
      await db.appRelease.updateMany({ where: { platform }, data: { isLatest: false } });
      const release = await db.appRelease.create({
        data: {
          platform,
          version,
          build: Math.max(1, Number(req.body?.build) || 1),
          fileName: req.file
            ? req.file.originalname || path.basename(req.file.path)
            : decodeURIComponent(link.split('/').pop() || `plant-${version}-${platform}`),
          mimeType: req.file?.mimetype || (platform === 'ios' ? 'application/octet-stream' : 'application/vnd.android.package-archive'),
          notes: String(req.body?.notes || '').slice(0, 2000),
          ...stored,
        },
      });
      res.status(201).json({ release: releaseToJson(release) });
    } finally {
      if (req.file) fs.promises.unlink(req.file.path).catch(() => {});
    }
  });

  router.post('/releases/:id/latest', adminAuth, async (req, res) => {
    const release = await db.appRelease.findUnique({
      where: { id: req.params.id },
      select: RELEASE_FIELDS,
    });
    if (!release) return res.status(404).json({ error: 'not_found' });
    await db.appRelease.updateMany({ where: { platform: release.platform }, data: { isLatest: false } });
    const updated = await db.appRelease.update({ where: { id: release.id }, data: { isLatest: true } });
    res.json({ release: releaseToJson(updated) });
  });

  router.delete('/releases/:id', adminAuth, async (req, res) => {
    const release = await db.appRelease.findUnique({
      where: { id: req.params.id },
      select: { id: true, platform: true, storage: true, url: true, isLatest: true },
    });
    if (!release) return res.status(404).json({ error: 'not_found' });
    if (supabase && release.storage === 'supabase' && release.url) {
      await supabase.storage.from(supabaseBucket).remove([release.url]).catch(() => {});
    }
    await db.appRelease.delete({ where: { id: release.id } });
    if (release.isLatest) {
      const next = await db.appRelease.findFirst({
        where: { platform: release.platform },
        orderBy: { createdAt: 'desc' },
        select: { id: true },
      });
      if (next) await db.appRelease.update({ where: { id: next.id }, data: { isLatest: true } });
    }
    res.json({ ok: true });
  });

  router.get('/sites', adminAuth, async (_req, res) => {
    const sites = await db.siteEntry.findMany({ orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }] });
    res.json({ sites });
  });

  router.post('/sites', adminAuth, async (req, res) => {
    const name = String(req.body?.name || '').trim();
    const url = String(req.body?.url || '').trim();
    if (!name || !/^https?:\/\//.test(url)) return res.status(400).json({ error: 'bad_site' });
    const site = await db.siteEntry.create({
      data: {
        name: name.slice(0, 60),
        url: url.slice(0, 300),
        description: String(req.body?.description || '').slice(0, 200),
        enabled: req.body?.enabled !== false,
        sortOrder: Number(req.body?.sortOrder) || 0,
      },
    });
    res.status(201).json({ site });
  });

  router.patch('/sites/:id', adminAuth, async (req, res) => {
    const data = {};
    if (req.body?.name !== undefined) data.name = String(req.body.name).slice(0, 60);
    if (req.body?.url !== undefined) data.url = String(req.body.url).slice(0, 300);
    if (req.body?.description !== undefined) data.description = String(req.body.description).slice(0, 200);
    if (req.body?.enabled !== undefined) data.enabled = Boolean(req.body.enabled);
    if (req.body?.sortOrder !== undefined) data.sortOrder = Number(req.body.sortOrder) || 0;
    const site = await db.siteEntry.update({ where: { id: req.params.id }, data }).catch(() => null);
    if (!site) return res.status(404).json({ error: 'not_found' });
    res.json({ site });
  });

  router.delete('/sites/:id', adminAuth, async (req, res) => {
    await db.siteEntry.delete({ where: { id: req.params.id } }).catch(() => {});
    res.json({ ok: true });
  });

  return router;
}

module.exports = { createAdminRouter, seedAdmin, SESSION_COOKIE, parseCookies };
