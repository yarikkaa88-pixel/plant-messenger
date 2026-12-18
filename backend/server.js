require('dotenv').config();

const express = require('express');
const cors = require('cors');
const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs');
const multer = require('multer');
const sharp = require('sharp');
const path = require('path');
const fs = require('fs');
const http = require('http');
const rateLimit = require('express-rate-limit');
const { Server } = require('socket.io');
const { isDirectChat } = require('./chat_rules');
const { checkNickname, checkTag } = require('./user_rules');
const { deleteAccount } = require('./accounts');
const { createClient } = require('@supabase/supabase-js');
const ws = require('ws');
const Sentry = require('@sentry/node');
const { v4: uuidv4 } = require('uuid');
const {
  db,
  initDb,
  userToJson,
  getUserById,
  colorForNickname,
  normalizePhone,
  markOnline,
  markOffline,
} = require('./db');
const { saveToken, removeToken, sendMessagePush, sendChannelPostPush } = require('./push');
const { createCallSignaling } = require('./calls');
const webPush = require('./web_push');
const { createAdminRouter, seedAdmin } = require('./admin');
const { createAppSiteRouter } = require('./app_site');

// Express не ловит отказы асинхронных обработчиков: без этого хендлера
// запрос к ещё не созданной таблице роняет процесс в цикл перезапусков.
process.on('unhandledRejection', (reason) => {
  console.error('Unhandled rejection:', reason?.message || reason);
});

const app = express();
app.set('trust proxy', 1);
let dbReady = false;
const server = http.createServer(app);

const PORT = Number(process.env.PORT || 3000);
const JWT_SECRET = process.env.JWT_SECRET || 'plant-secret-change-in-production';
const PUBLIC_BASE_URL = process.env.PUBLIC_BASE_URL || `http://localhost:${PORT}`;
const CORS_ORIGIN = process.env.CORS_ORIGIN || '*';
const SENTRY_DSN = process.env.SENTRY_DSN || '';
const SUPABASE_URL = process.env.SUPABASE_URL || '';
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || '';
const SUPABASE_BUCKET = process.env.SUPABASE_BUCKET || 'plant-media';

if (SENTRY_DSN) {
  Sentry.init({ dsn: SENTRY_DSN });
}

const uploadsDir = path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadsDir)) fs.mkdirSync(uploadsDir, { recursive: true });
app.use('/uploads', express.static(uploadsDir));

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 25 * 1024 * 1024 },
});

/// Фото с телефона приходят на 3–5 МБ, видео — десятками. Каждый байт потом
/// уходит через Render в трафик и лежит в базе, поэтому картинки пережимаем.
const PHOTO_MAX_SIDE = 1600;
const AVATAR_MAX_SIDE = 512;
const JPEG_QUALITY = 80;

/// Сколько сообщений отдаём в списке чатов и при открытии чата. Остальное
/// клиент догружает страницами: вся переписка в одном ответе — это лишний
/// трафик на каждом обновлении и минуты ожидания на холодном старте.
const MESSAGES_PAGE_SIZE = 50;

const io = new Server(server, {
  cors: { origin: CORS_ORIGIN === '*' ? true : CORS_ORIGIN.split(',') },
});

const supabase = SUPABASE_URL && SUPABASE_SERVICE_ROLE_KEY
  ? createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
      realtime: { transport: ws },
    })
  : null;

/// Бан выставляется из админ-панели, а токен у пользователя остаётся живым,
/// поэтому статус проверяем на каждом запросе — с кэшем на 10 секунд, чтобы
/// не ходить в базу чаще, чем нужно.
const banCache = new Map();

/// Один запрос отвечает сразу на два вопроса: жив ли аккаунт и не забанен ли.
/// Токен живёт 30 дней, поэтому после удаления аккаунта запросы с ним должны
/// отваливаться, а не висеть до истечения срока.
async function accountState(userId) {
  const cached = banCache.get(userId);
  if (cached && Date.now() - cached.at < 10_000) return cached;
  const [row] = await db.$queryRawUnsafe('SELECT is_banned AS banned FROM users WHERE id = $1', userId);
  const state = { exists: Boolean(row), banned: Boolean(row?.banned), at: Date.now() };
  banCache.set(userId, state);
  if (banCache.size > 5000) banCache.clear();
  return state;
}

async function isBanned(userId) {
  return (await accountState(userId)).banned;
}

function banCacheDrop(userId) {
  banCache.delete(userId);
}

/// Реакция на смену бана: сбрасываем кэш и, если забанен, просим клиент
/// показать экран бана, а затем рвём сокеты — иначе приложение продолжит
/// работать в фоне.
function handleBanChange(userId, banned, reason) {
  banCacheDrop(userId);
  if (!banned) return;
  const room = `user:${userId}`;
  io.to(room).emit('user:banned', { reason: reason || 'Аккаунт заблокирован' });
  io.in(room).disconnectSockets(true);
}

async function authMiddleware(req, res, next) {
  const header = req.headers.authorization;
  if (!header?.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Требуется авторизация' });
  }
  try {
    req.user = jwt.verify(header.slice(7), JWT_SECRET);
  } catch {
    return res.status(401).json({ error: 'Недействительный токен' });
  }
  try {
    const state = await accountState(req.user.userId);
    if (!state.exists) return res.status(401).json({ error: 'account_deleted' });
    if (state.banned) return res.status(403).json({ error: 'banned', message: 'Аккаунт заблокирован' });
  } catch (err) {
    console.error('account check failed:', err.message);
  }
  next();
}

/// Создать тестовых пользователей при старте.
/// Пароли берём из переменных окружения и никогда не храним в коде.
/// Если переменные не заданы — демо-пользователи не создаются (это норма для production).
async function seedDemoUsers() {
  const demos = [
    { nickname: 'anna', tag: 'anna', phone: '+79001111111', password: process.env.DEMO_PASSWORD_ANNA },
    { nickname: 'maxim', tag: 'maxim', phone: '+79002222222', password: process.env.DEMO_PASSWORD_MAXIM },
    { nickname: 'elena', tag: 'elena', phone: '+79003333333', password: process.env.DEMO_PASSWORD_ELENA },
    { nickname: 'plant_team', tag: 'plantteam', phone: '+79004444444', password: process.env.DEMO_PASSWORD_TEAM },
  ].filter((demo) => demo.password);

  if (demos.length === 0) return;

  for (const demo of demos) {
    await db.user.upsert({
      where: { nickname: demo.nickname },
      create: {
        nickname: demo.nickname,
        tag: demo.tag,
        phone: demo.phone,
        passwordHash: bcrypt.hashSync(demo.password, 10),
        avatarColor: colorForNickname(demo.nickname),
      },
      update: {},
    });
  }
}

const EXT_BY_MIME = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
  'image/gif': '.gif',
  'image/heic': '.heic',
  'video/mp4': '.mp4',
  'video/quicktime': '.mov',
  'video/webm': '.webm',
};

function mediaFileName(file) {
  const original = path.extname(file.originalname || '').toLowerCase();
  const ext = EXT_BY_MIME[file.mimetype] || original || '';
  return `${Date.now().toString(36)}-${uuidv4().replace(/-/g, '').slice(0, 12)}${ext}`;
}

/// Пережимает картинку перед сохранением: длинную сторону — до maxSide,
/// JPEG — в quality 80. GIF и SVG не трогаем, у них своя логика анимации.
async function compressImage(buffer, mime, maxSide) {
  if (!mime.startsWith('image/') || mime === 'image/gif' || mime === 'image/svg+xml') return null;
  try {
    const resized = sharp(buffer, { failOn: 'none' })
      .rotate()
      .resize({ width: maxSide, height: maxSide, fit: 'inside', withoutEnlargement: true });
    if (mime === 'image/png') {
      return { buffer: await resized.png({ compressionLevel: 9 }).toBuffer(), mime: 'image/png' };
    }
    return { buffer: await resized.jpeg({ quality: JPEG_QUALITY, mozjpeg: true }).toBuffer(), mime: 'image/jpeg' };
  } catch (e) {
    console.error('image compress failed:', e.message);
    return null;
  }
}

/// Медиа живёт в Supabase Storage, если он настроен, иначе в БД как data URL.
/// В БД пишем короткий URL, а не сам файл: иначе каждый список сообщений тянет
/// мегабайты base64 и фотографии в переписке «отваливаются».
async function saveMedia(file, { maxSide = PHOTO_MAX_SIDE } = {}) {
  const originalMime = file.mimetype || 'application/octet-stream';
  const compressed = await compressImage(file.buffer, originalMime, maxSide);
  // Пережатый файл иногда тяжелее исходного (уже сжатый PNG) — берём меньший.
  const prepared = compressed && compressed.buffer.length < file.buffer.length
    ? compressed
    : { buffer: file.buffer, mime: originalMime };
  const mime = prepared.mime;
  const buffer = prepared.buffer;
  const fileName = file.originalname || 'file';
  const key = mediaFileName({ ...file, mimetype: mime });

  if (supabase) {
    try {
      const { error } = await supabase.storage
        .from(SUPABASE_BUCKET)
        .upload(key, buffer, { contentType: mime, upsert: false });
      if (!error) {
        const { data } = supabase.storage.from(SUPABASE_BUCKET).getPublicUrl(key);
        if (data?.publicUrl) return { content: data.publicUrl, fileName };
      } else {
        console.error('supabase upload failed:', error.message);
      }
    } catch (e) {
      console.error('supabase upload error:', e.message);
    }
  }

  // Без внешнего хранилища держим файл в БД: диск на Render пересоздаётся при
  // каждом деплое, и фотографии в истории переставали открываться. В JSON эти
  // байты не попадают — наружу отдаётся /api/media/:kind/:id.
  return {
    content: `data:${mime};base64,${buffer.toString('base64')}`,
    fileName,
  };
}

/// Автор нужен в самом сообщении: в группе по одному senderId не понять,
/// кто написал, а дёргать /api/users/:id на каждый пузырь — лишние запросы.
const MESSAGE_SENDER_SELECT = { id: true, nickname: true, tag: true, avatarPath: true, avatarColor: true };

function senderToJson(sender) {
  if (!sender) return null;
  return {
    id: sender.id,
    nickname: sender.nickname,
    tag: sender.tag,
    avatarPath: mediaUrl(sender.avatarPath, 'user', sender.id),
    avatarColor: sender.avatarColor,
  };
}

function messageToJson(row, currentUserId) {
  return {
    id: row.id,
    chatId: row.chatId,
    senderId: row.senderId,
    sender: senderToJson(row.sender),
    type: row.type,
    content: mediaUrl(row.content, 'message', row.id),
    fileName: row.fileName,
    sentAt: row.sentAt,
    isMine: row.senderId === currentUserId,
  };
}

/// Старые записи хранят медиа как base64 прямо в поле. Отдаём их отдельным
/// адресом, чтобы списки чатов оставались лёгкими и картинки кэшировались.
function mediaUrl(value, kind, id) {
  if (!value || !value.startsWith('data:')) return value;
  return `/api/media/${kind}/${id}`;
}

function postToJson(post, reactionsByEmoji, comments) {
  return {
    id: post.id,
    channelId: post.channelId,
    type: post.type,
    content: mediaUrl(post.content, 'post', post.id),
    fileName: post.fileName,
    sentAt: post.sentAt,
    reactions: reactionsByEmoji,
    comments,
  };
}

function channelToJson(channel, posts = []) {
  return {
    id: channel.id,
    name: channel.name,
    description: channel.description,
    ownerId: channel.ownerId,
    avatarPath: mediaUrl(channel.avatarPath, 'channel', channel.id),
    subscriberIds: channel.subscribers.map((s) => s.userId),
    adminIds: (channel.admins || []).map((a) => a.userId),
    bannedUserIds: (channel.bans || []).map((b) => b.userId),
    posts,
  };
}

async function getChannelModerator(channelId, userId) {
  const channel = await db.channel.findUnique({
    where: { id: channelId },
    include: { admins: true },
  });
  if (!channel) return { channel: null, isModerator: false, isOwner: false };
  const isOwner = channel.ownerId === userId;
  return {
    channel,
    isOwner,
    isModerator: isOwner || channel.admins.some((admin) => admin.userId === userId),
  };
}

/// Переписка «в обе стороны»: у каждого должно быть хотя бы одно сообщение
/// в общем чате. По ней решаем, кого можно добавить в канал.
async function hasCorrespondence(firstId, secondId) {
  if (!firstId || !secondId || firstId === secondId) return false;
  const [row] = await db.$queryRawUnsafe(
    `SELECT
       EXISTS (
         SELECT 1 FROM messages m
          WHERE m.sender_id = $1
            AND m.chat_id IN (SELECT chat_id FROM chat_participants WHERE user_id = $2)
       ) AS "outgoing",
       EXISTS (
         SELECT 1 FROM messages m
          WHERE m.sender_id = $2
            AND m.chat_id IN (SELECT chat_id FROM chat_participants WHERE user_id = $1)
       ) AS "incoming"`,
    firstId,
    secondId
  );
  return Boolean(row?.outgoing && row?.incoming);
}

/// Люди, с которыми у пользователя уже есть переписка в обе стороны.
/// Из них собираются подписчики канала и участники группы: добавить
/// случайного человека по тегу нельзя.
async function contactCandidates(userId) {
  return db.$queryRawUnsafe(
    `SELECT u.id, u.nickname, u.tag, u.phone, u.avatar_color AS "avatarColor",
            u.avatar_path AS "avatarPath", u.hide_phone AS "hidePhone", u.coins,
            u.rank, u.is_banned AS "isBanned"
       FROM users u
      WHERE u.id <> $1
        AND EXISTS (
          SELECT 1 FROM messages m
           WHERE m.sender_id = $1
             AND m.chat_id IN (SELECT chat_id FROM chat_participants WHERE user_id = u.id)
        )
        AND EXISTS (
          SELECT 1 FROM messages m
           WHERE m.sender_id = u.id
             AND m.chat_id IN (SELECT chat_id FROM chat_participants WHERE user_id = $1)
        )
      ORDER BY u.nickname
      LIMIT 200`,
    userId
  );
}

/// Администратор платформы — тот, чей тег совпадает с логином в админ-панели.
async function isPlatformAdmin(userId) {
  try {
    const [row] = await db.$queryRawUnsafe(
      `SELECT EXISTS (
         SELECT 1 FROM users u
           JOIN admin_users a ON lower(a.login) = lower(u.tag)
          WHERE u.id = $1
       ) AS "isAdmin"`,
      userId
    );
    return Boolean(row?.isAdmin);
  } catch (err) {
    console.error('platform admin lookup failed:', err.message);
    return false;
  }
}

async function isChannelBanned(channelId, userId) {
  return Boolean(await db.channelBan.findUnique({
    where: { channelId_userId: { channelId, userId } },
  }));
}

async function getReactions(postId) {
  const rows = await db.postReaction.findMany({ where: { postId } });
  const reactions = {};
  for (const row of rows) {
    if (!reactions[row.emoji]) reactions[row.emoji] = [];
    reactions[row.emoji].push(row.userId);
  }
  return reactions;
}

const authLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 20,
  standardHeaders: true,
});

const messageLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 60,
  standardHeaders: true,
});

app.use(cors({ origin: CORS_ORIGIN === '*' ? true : CORS_ORIGIN.split(','), credentials: true }));
app.use(express.json({ limit: '50mb' }));
// Порт открывается раньше, чем база готова, иначе Render считает деплой
// неудачным. В это окно API честно отвечает 503 вместо падения на пустых таблицах.
app.use('/api', (req, res, next) => {
  if (dbReady || req.path === '/health' || req.path === '/ready') return next();
  res.status(503).json({ error: 'Сервис запускается, попробуйте через минуту' });
});
app.use('/api/auth', authLimiter);
app.use('/api/chats/:id/messages', messageLimiter);
app.use('/api/channels/:id/posts', messageLimiter);

// Старая веб-версия /m заменена приложением на Flutter: ссылки из закладок
// и старых уведомлений ведут туда же.
app.get('/m', (_req, res) => res.redirect(302, '/app/'));

// Сайт со сборками и админ-панель живут на том же домене, что и API.
app.use(express.static(path.join(__dirname, 'public'), { extensions: ['html'] }));
app.use('/api/app', createAppSiteRouter({ db, supabase, supabaseBucket: SUPABASE_BUCKET }));
app.use(
  '/api/admin',
  createAdminRouter({
    db,
    supabase,
    supabaseBucket: SUPABASE_BUCKET,
    jwtSecret: JWT_SECRET,
    onUserBanned: handleBanChange,
    // Удалённый из панели аккаунт должен исчезнуть и с устройств: рвём сокеты.
    onUserDeleted: (userId) => {
      banCacheDrop(userId);
      io.to(`user:${userId}`).disconnectSockets(true);
    },
    publicBaseUrl: PUBLIC_BASE_URL,
  })
);

io.use(async (socket, next) => {
  const token = socket.handshake.auth?.token;
  if (!token) return next(new Error('unauthorized'));
  let payload;
  try {
    payload = jwt.verify(token, JWT_SECRET);
  } catch {
    return next(new Error('unauthorized'));
  }
  try {
    const state = await accountState(payload.userId);
    if (!state.exists) return next(new Error('unauthorized'));
    if (state.banned) return next(new Error('banned'));
  } catch (err) {
    console.error('socket account check failed:', err.message);
  }
  socket.user = payload;
  return next();
});

io.on('connection', (socket) => {
  const userId = socket.user?.userId;
  if (userId) {
    socket.join(`user:${userId}`);
    markOnline(userId);
  }
  socket.on('disconnect', () => {
    if (userId) markOffline(userId);
  });
  socket.on('chat:join', (chatId) => {
    socket.join(`chat:${chatId}`);
  });
  socket.on('chat:leave', (chatId) => {
    socket.leave(`chat:${chatId}`);
  });
});

const callSignaling = createCallSignaling({ io, db, senderSelect: MESSAGE_SENDER_SELECT });
io.on('connection', (socket) => callSignaling.register(socket));

/// История звонков для вкладки «Звонки»: последние 50 в обе стороны.
app.get('/api/calls', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const rows = await db.call.findMany({
    where: { OR: [{ callerId: userId }, { calleeId: userId }] },
    orderBy: { startedAt: 'desc' },
    take: 50,
    include: {
      caller: { select: MESSAGE_SENDER_SELECT },
      callee: { select: MESSAGE_SENDER_SELECT },
    },
  });
  res.json(
    rows.map((row) => {
      const outgoing = row.callerId === userId;
      return {
        id: row.id,
        chatId: row.chatId,
        kind: row.kind,
        status: row.status,
        outgoing,
        startedAt: row.startedAt.toISOString(),
        durationSec: row.durationSec,
        peer: senderToJson(outgoing ? row.callee : row.caller),
      };
    })
  );
});

app.post('/api/auth/register', async (req, res) => {
  const { name, tag, password, phone } = req.body;
  if (!String(name || '').trim() || !String(tag || '').trim() || !password || !phone?.trim()) {
    return res.status(400).json({ error: 'Заполните все поля' });
  }
  const nickname = checkNickname(name);
  if (!nickname.ok) return res.status(400).json({ error: nickname.error });
  const checkedTag = checkTag(tag);
  if (!checkedTag.ok) return res.status(400).json({ error: checkedTag.error });
  const nick = nickname.value;
  const normalizedTag = checkedTag.value;
  const ph = phone.trim();
  if (await db.user.findUnique({ where: { tag: normalizedTag } })) return res.status(409).json({ error: 'tag_taken' });
  if (await db.user.findUnique({ where: { phone: ph } })) {
    return res.status(409).json({ error: 'phone_taken' });
  }
  const user = await db.user.create({
    data: {
      nickname: nick,
      tag: normalizedTag,
      passwordHash: bcrypt.hashSync(password, 10),
      phone: ph,
      avatarColor: colorForNickname(nick),
    },
  });
  const token = jwt.sign({ userId: user.id }, JWT_SECRET, { expiresIn: '30d' });
  res.json({ token, user: userToJson(user) });
});

/// Удаление своего аккаунта. Клиент после ответа чистит сессию: токен станет
/// недействительным, потому что пользователя больше нет.
app.delete('/api/auth/me', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  try {
    await deleteAccount({ db, io, userId });
    banCacheDrop(userId);
    res.json({ ok: true });
  } catch (err) {
    console.error('account delete failed:', err.message);
    res.status(500).json({ error: 'delete_failed' });
  }
});

app.post('/api/auth/login', async (req, res) => {
  const { tag, password } = req.body;
  if (!tag?.trim() || !password) return res.status(400).json({ error: 'empty_fields' });
  const row = await db.user.findUnique({ where: { tag: tag.trim() } });
  if (!row) return res.status(401).json({ error: 'user_not_found' });
  if (!bcrypt.compareSync(password, row.passwordHash)) return res.status(401).json({ error: 'wrong_password' });
  if (row.isBanned) return res.status(403).json({ error: 'banned', message: row.banReason || 'Аккаунт заблокирован' });
  const token = jwt.sign({ userId: row.id }, JWT_SECRET, { expiresIn: '30d' });
  res.json({ token, user: userToJson(row) });
});

app.get('/api/auth/me', authMiddleware, async (req, res) => {
  res.json(await getUserById(req.user.userId));
});

app.post('/api/auth/profile', authMiddleware, upload.single('avatar'), async (req, res) => {
  const userId = req.user.userId;
  const { hidePhone } = req.body;
  const data = {};
  if (hidePhone !== undefined) data.hidePhone = hidePhone === 'true';
  if (req.file) {
    console.log('Avatar file received:', req.file.originalname, req.file.size);
    const saved = await saveMedia(req.file, { maxSide: AVATAR_MAX_SIDE });
    data.avatarPath = saved.content;
    console.log('Avatar saved:', saved.content.substring(0, 60) + '...');
  } else {
    console.log('No avatar file, body:', Object.keys(req.body));
  }
  await db.user.update({ where: { id: userId }, data });
  const updated = await getUserById(userId);
  console.log('Profile updated:', updated.nickname, 'avatarPath:', updated.avatarPath ? 'yes' : 'no', 'hidePhone:', updated.hidePhone);
  res.json(updated);
});

app.get('/api/users/search', authMiddleware, async (req, res) => {
  const q = (req.query.q || '').trim().toLowerCase();
  if (!q) return res.json([]);
  const users = await db.user.findMany({ where: { id: { not: req.user.userId } } });
  const phoneQ = normalizePhone(q);
  const results = users
    .filter((u) => u.tag.toLowerCase().includes(q) || normalizePhone(u.phone).includes(phoneQ))
    .map(userToJson);
  res.json(results);
});

app.get('/api/users/:id', authMiddleware, async (req, res) => {
  const user = await getUserById(req.params.id);
  if (!user) return res.status(404).json({ error: 'not_found' });
  res.json(user);
});

/// Заблокировать пользователя.
app.post('/api/users/:id/block', authMiddleware, async (req, res) => {
  const blockerId = req.user.userId;
  const blockedId = req.params.id;
  if (blockerId === blockedId) return res.status(400).json({ error: 'invalid_user' });
  if (!(await db.user.findUnique({ where: { id: blockedId } }))) return res.status(404).json({ error: 'not_found' });
  await db.blockedUser.upsert({
    where: { blockerId_blockedId: { blockerId, blockedId } },
    create: { blockerId, blockedId },
    update: {},
  });
  res.json({ ok: true });
});

/// Разблокировать пользователя.
app.delete('/api/users/:id/block', authMiddleware, async (req, res) => {
  await db.blockedUser.deleteMany({
    where: { blockerId: req.user.userId, blockedId: req.params.id },
  });
  res.json({ ok: true });
});

/// Список заблокированных пользователей.
app.get('/api/users/blocked', authMiddleware, async (req, res) => {
  const rows = await db.blockedUser.findMany({ where: { blockerId: req.user.userId } });
  res.json(rows.map((r) => r.blockedId));
});

/// Проверить, заблокирован ли пользователь.
app.get('/api/users/:id/block', authMiddleware, async (req, res) => {
  const row = await db.blockedUser.findUnique({
    where: { blockerId_blockedId: { blockerId: req.user.userId, blockedId: req.params.id } },
  });
  res.json({ blocked: Boolean(row) });
});

/// Зарегистрировать FCM-токен устройства для push-уведомлений.
app.post('/api/push/register', authMiddleware, async (req, res) => {
  const { token, platform } = req.body;
  if (!token?.trim()) return res.status(400).json({ error: 'empty_token' });
  await saveToken(req.user.userId, token.trim(), platform || 'android');
  res.json({ ok: true });
});

/// Убрать FCM-токен (выход из аккаунта — чтобы push не приходят на чужое устройство).
app.delete('/api/push/register', authMiddleware, async (req, res) => {
  const token = req.body?.token;
  if (token?.trim()) await removeToken(token.trim());
  res.json({ ok: true });
});

/// Публичный VAPID-ключ: браузеру он нужен до входа в аккаунт, чтобы создать
/// подписку на уведомления.
app.get('/api/push/web/key', async (_req, res) => {
  try {
    res.json({ publicKey: await webPush.publicKey(db, PUBLIC_BASE_URL) });
  } catch (error) {
    console.error('web push key failed:', error.message);
    res.status(500).json({ error: 'web_push_unavailable' });
  }
});

/// Подписка браузера (веб-версия в Safari на iOS — единственный способ
/// получить уведомления без Apple Developer Program).
app.post('/api/push/web/subscribe', authMiddleware, async (req, res) => {
  try {
    await webPush.saveSubscription(db, req.user.userId, req.body?.subscription);
    res.json({ ok: true });
  } catch (error) {
    res.status(400).json({ error: error.message === 'invalid_subscription' ? 'invalid_subscription' : 'subscribe_failed' });
  }
});

app.delete('/api/push/web/subscribe', authMiddleware, async (req, res) => {
  await webPush.removeSubscription(db, req.body?.endpoint);
  res.json({ ok: true });
});

app.get('/api/chats', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const memberships = await db.chatParticipant.findMany({
    where: { userId },
    include: {
      chat: {
        include: {
          participants: { include: { user: true } },
          admins: true,
          _count: { select: { messages: true } },
          messages: {
            orderBy: { sentAt: 'desc' },
            take: MESSAGES_PAGE_SIZE,
            include: { sender: { select: MESSAGE_SENDER_SELECT } },
          },
        },
      },
    },
  });
  const chats = memberships.map((m) => {
    const participants = m.chat.participants.map((p) => p.userId);
    const other = m.chat.participants.find((p) => p.userId !== userId)?.user ?? null;
    const messages = m.chat.messages.slice().reverse().map((msg) => messageToJson(msg, userId));
    return {
      id: m.chat.id,
      name: m.chat.name,
      ownerId: m.chat.ownerId,
      avatarPath: mediaUrl(m.chat.avatarPath, 'chat', m.chat.id),
      adminIds: (m.chat.admins || []).map((a) => a.userId),
      participantIds: participants,
      otherUser: other ? userToJson(other) : null,
      messages,
      hasMoreMessages: m.chat._count.messages > messages.length,
      lastMessage: messages.length ? messages[messages.length - 1] : null,
    };
  });
  chats.sort((a, b) => new Date(b.lastMessage?.sentAt || 0) - new Date(a.lastMessage?.sentAt || 0));
  res.json(chats);
});

app.post('/api/chats', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const { otherUserId } = req.body;
  if (!otherUserId || otherUserId === userId) return res.status(400).json({ error: 'invalid_user' });
  if (!(await db.user.findUnique({ where: { id: otherUserId } }))) return res.status(404).json({ error: 'user_not_found' });

  // Личная переписка — это ровно два участника. Раньше хватало «оба состоят
  // в чате», и поиск сокурсника из общей группы открывал саму группу.
  const candidates = await db.chat.findMany({
    where: {
      AND: [
        { participants: { some: { userId } } },
        { participants: { some: { userId: otherUserId } } },
      ],
    },
    include: { participants: { select: { userId: true } } },
  });
  const existing = candidates.find(isDirectChat);
  if (existing) {
    return res.json({
      id: existing.id,
      participantIds: existing.participants.map((p) => p.userId),
      ownerId: existing.ownerId,
      adminIds: [],
    });
  }

  const chat = await db.chat.create({
    data: {
      ownerId: userId,
      participants: {
        create: [{ userId }, { userId: otherUserId }],
      },
    },
  });
  res.status(201).json({ id: chat.id, participantIds: [userId, otherUserId], ownerId: userId, adminIds: [] });
});

app.get('/api/chats/:id', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const chat = await db.chat.findUnique({
    where: { id: req.params.id },
    include: {
      participants: true,
      admins: true,
      _count: { select: { messages: true } },
      messages: {
        orderBy: { sentAt: 'desc' },
        take: MESSAGES_PAGE_SIZE,
        include: { sender: { select: MESSAGE_SENDER_SELECT } },
      },
    },
  });
  if (!chat) return res.status(404).json({ error: 'not_found' });
  if (!chat.participants.some((p) => p.userId === userId)) return res.status(403).json({ error: 'forbidden' });
  const messages = chat.messages.slice().reverse().map((m) => messageToJson(m, userId));
  res.json({
    id: chat.id,
    name: chat.name,
    ownerId: chat.ownerId,
    avatarPath: mediaUrl(chat.avatarPath, 'chat', chat.id),
    adminIds: (chat.admins || []).map((a) => a.userId),
    participantIds: chat.participants.map((p) => p.userId),
    messages,
    hasMoreMessages: chat._count.messages > messages.length,
  });
});

/// Страница истории вверх: отдаёт сообщения старше `before`, чтобы клиент
/// не тянул всю переписку при каждом открытии чата.
app.get('/api/chats/:id/messages', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const member = await db.chatParticipant.findUnique({
    where: { chatId_userId: { chatId: req.params.id, userId } },
  });
  if (!member) return res.status(403).json({ error: 'forbidden' });

  const limit = Math.min(Math.max(Number(req.query.limit) || MESSAGES_PAGE_SIZE, 1), 100);
  const before = req.query.before ? new Date(String(req.query.before)) : null;
  const where = { chatId: req.params.id };
  if (before && !Number.isNaN(before.getTime())) where.sentAt = { lt: before };

  const rows = await db.message.findMany({
    where,
    orderBy: { sentAt: 'desc' },
    take: limit + 1,
    include: { sender: { select: MESSAGE_SENDER_SELECT } },
  });
  const hasMore = rows.length > limit;
  const page = rows.slice(0, limit).reverse();
  res.json({ messages: page.map((m) => messageToJson(m, userId)), hasMore });
});

app.post('/api/chats/:id/messages', authMiddleware, upload.single('file'), async (req, res) => {
  const userId = req.user.userId;
  const chatId = req.params.id;
  const member = await db.chatParticipant.findUnique({ where: { chatId_userId: { chatId, userId } } });
  if (!member) return res.status(403).json({ error: 'forbidden' });

  let payload = { content: req.body.content || '', fileName: req.body.fileName || null };
  if (req.file) payload = await saveMedia(req.file);
  if (!payload.content) return res.status(400).json({ error: 'empty_content' });

  // Двойной тап по «отправить» успевает уйти двумя запросами. Повтор того же
  // текста тем же автором в том же чате в пределах пары секунд считаем дублем.
  if (!req.file && (req.body.type || 'text') === 'text') {
    const recent = await db.message.findFirst({
      where: {
        chatId,
        senderId: userId,
        type: 'text',
        content: payload.content,
        sentAt: { gte: new Date(Date.now() - 3000) },
      },
      orderBy: { sentAt: 'desc' },
      include: { sender: { select: MESSAGE_SENDER_SELECT } },
    });
    if (recent) return res.status(200).json(messageToJson(recent, userId));
  }

  const row = await db.message.create({
    data: {
      chatId,
      senderId: userId,
      type: req.body.type || 'text',
      content: payload.content,
      fileName: payload.fileName,
    },
    include: { sender: { select: MESSAGE_SENDER_SELECT } },
  });
  const json = messageToJson(row, userId);
  const sender = await getUserById(userId);
  const chat = await db.chat.findUnique({
    where: { id: chatId },
    include: { participants: true },
  });
  const preview = json.type === 'text'
    ? (json.content || '').slice(0, 150)
    : json.type === 'photo'
      ? '📷 Фото'
      : json.type === 'videoCircle'
        ? '⭕ Видеокружок'
        : `📎 ${json.fileName || 'Файл'}`;
  const senderName = sender?.nickname || 'PLANT';

  // Отправляем лёгкое событие: большие base64-медиа превышают лимит
  // пакета socket.io (1MB) и обрывают соединение. Клиент перезагружает
  // чат по факту события, полный контент ему не нужен. Имя отправителя и
  // текст нужны, чтобы показать уведомление, не делая лишний запрос.
  io.to(`chat:${chatId}`).emit('message:new', {
    id: json.id,
    chatId: json.chatId,
    senderId: json.senderId,
    senderName,
    preview,
    chatName: chat?.name || null,
  });

  // Push на устройства участников, у которых приложение закрыто или в фоне.
  sendMessagePush({
    chatId,
    senderId: userId,
    senderName,
    preview,
    isGroup: Boolean(chat?.name) || (chat?.participants?.length || 0) > 2,
    groupName: chat?.name || null,
  }).catch((e) => console.error('push failed:', e.message));

  // Дублируем в веб-версию: у iOS нет нативных пушей без Apple Developer,
  // зато есть push для сайта, добавленного на экран «Домой».
  webPush
    .sendMessageWebPush(db, {
      chatId,
      senderId: userId,
      senderName,
      preview,
      isGroup: !chat?.name && chat?.participants?.length > 2,
      groupName: chat?.name || null,
      subject: PUBLIC_BASE_URL,
    })
    .catch((e) => console.error('web push failed:', e.message));

  res.status(201).json(json);
});

app.put('/api/chats/:chatId/messages/:messageId', authMiddleware, async (req, res) => {
  const { chatId, messageId } = req.params;
  const userId = req.user.userId;
  const row = await db.message.findUnique({ where: { id: messageId, chatId } });
  if (!row) return res.status(404).json({ error: 'not_found' });
  if (row.senderId !== userId) return res.status(403).json({ error: 'forbidden' });
  const { content } = req.body;
  if (!content?.trim()) return res.status(400).json({ error: 'empty_content' });
  const updated = await db.message.update({
    where: { id: messageId },
    data: { content: content.trim() },
    include: { sender: { select: MESSAGE_SENDER_SELECT } },
  });
  const json = messageToJson(updated, userId);
  io.to(`chat:${chatId}`).emit('message:updated', json);
  res.json(json);
});

app.delete('/api/chats/:chatId/messages/:messageId', authMiddleware, async (req, res) => {
  const { chatId, messageId } = req.params;
  const userId = req.user.userId;
  const row = await db.message.findUnique({ where: { id: messageId, chatId } });
  if (!row) return res.status(404).json({ error: 'not_found' });
  if (row.senderId !== userId) return res.status(403).json({ error: 'forbidden' });
  await db.message.delete({ where: { id: messageId } });
  io.to(`chat:${chatId}`).emit('message:deleted', { id: messageId, chatId, senderId: userId });
  res.json({ ok: true });
});


app.get('/api/channels/search', authMiddleware, async (req, res) => {
  const q = (req.query.q || '').trim().toLowerCase();
  if (!q) return res.json([]);
  const channels = await db.channel.findMany({
    where: {
      name: { contains: q, mode: 'insensitive' },
    },
    orderBy: { createdAt: 'desc' },
    include: { subscribers: true, admins: true, bans: true },
  });
  res.json(channels.map((ch) => channelToJson(ch)));
});

app.get('/api/channels', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const channels = await db.channel.findMany({
    where: {
      OR: [
        { ownerId: userId },
        { subscribers: { some: { userId } } },
        { admins: { some: { userId } } },
      ],
    },
    orderBy: { createdAt: 'desc' },
    include: {
      subscribers: true,
      admins: true,
      bans: true,
      posts: { orderBy: { sentAt: 'asc' } },
    },
  });
  const result = [];
  for (const ch of channels) {
    const posts = [];
    for (const post of ch.posts) {
      const comments = await db.postComment.findMany({
        where: { postId: post.id },
        orderBy: { sentAt: 'asc' },
        include: { user: true },
      });
      posts.push(postToJson(post, await getReactions(post.id), comments.map((c) => ({
        id: c.id,
        userId: c.userId,
        userName: c.user.nickname,
        text: c.text,
        sentAt: c.sentAt,
      }))));
    }
    result.push(channelToJson(ch, posts));
  }
  res.json(result);
});

app.post('/api/channels', authMiddleware, async (req, res) => {
  const { name, description } = req.body;
  const userId = req.user.userId;
  if (!name?.trim()) return res.status(400).json({ error: 'empty_name' });
  const duplicate = await db.channel.findFirst({ where: { name: { equals: name.trim(), mode: 'insensitive' } } });
  if (duplicate) return res.status(409).json({ error: 'channel_name_taken' });
  const channel = await db.channel.create({
    data: {
      name: name.trim(),
      description: (description || '').trim(),
      ownerId: userId,
      subscribers: { create: { userId } },
    },
  });
  res.status(201).json(channelToJson({ ...channel, subscribers: [{ userId }], admins: [], bans: [] }));
});

app.get('/api/channels/:id', authMiddleware, async (req, res) => {
  const channel = await db.channel.findUnique({
    where: { id: req.params.id },
    include: { subscribers: true, admins: true, bans: true, posts: { orderBy: { sentAt: 'asc' } } },
  });
  if (!channel) return res.status(404).json({ error: 'not_found' });
  const posts = [];
  for (const post of channel.posts) {
    const comments = await db.postComment.findMany({
      where: { postId: post.id },
      orderBy: { sentAt: 'asc' },
      include: { user: true },
    });
    posts.push(postToJson(post, await getReactions(post.id), comments.map((c) => ({
      id: c.id,
      userId: c.userId,
      userName: c.user.nickname,
      text: c.text,
      sentAt: c.sentAt,
    }))));
  }
  res.json(channelToJson(channel, posts));
});

app.post('/api/channels/:id/subscribe', authMiddleware, async (req, res) => {
  const channelId = req.params.id;
  const userId = req.user.userId;
  if (!(await db.channel.findUnique({ where: { id: channelId } }))) return res.status(404).json({ error: 'not_found' });
  if (await isChannelBanned(channelId, userId)) return res.status(403).json({ error: 'banned' });
  await db.channelSubscriber.upsert({
    where: { channelId_userId: { channelId, userId } },
    create: { channelId, userId },
    update: {},
  });
  res.json({ ok: true });
});

app.delete('/api/channels/:id/subscribe', authMiddleware, async (req, res) => {
  const channel = await db.channel.findUnique({ where: { id: req.params.id } });
  if (!channel) return res.status(404).json({ error: 'not_found' });
  if (channel.ownerId === req.user.userId) return res.status(400).json({ error: 'owner_cannot_leave' });
  await db.channelSubscriber.deleteMany({ where: { channelId: channel.id, userId: req.user.userId } });
  // Выход из канала также снимает права администратора
  await db.channelAdmin.deleteMany({ where: { channelId: channel.id, userId: req.user.userId } });
  res.json({ ok: true });
});

app.delete('/api/channels/:id', authMiddleware, async (req, res) => {
  const channel = await db.channel.findUnique({ where: { id: req.params.id } });
  if (!channel) return res.status(404).json({ error: 'not_found' });
  const moderator = await getChannelModerator(channel.id, req.user.userId);
  if (!moderator.isModerator) return res.status(403).json({ error: 'forbidden' });
  await db.channel.delete({ where: { id: channel.id } });
  res.json({ ok: true });
});

app.post('/api/chats/group', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const name = String(req.body.name || '').trim();
  const ids = Array.isArray(req.body.userIds) ? req.body.userIds.filter((id) => typeof id === 'string') : [];
  const uniqueIds = [...new Set([userId, ...ids])];
  if (!name || uniqueIds.length < 3) return res.status(400).json({ error: 'group_requires_three_users' });
  const users = await db.user.findMany({ where: { id: { in: uniqueIds } }, select: { id: true } });
  if (users.length !== uniqueIds.length) return res.status(404).json({ error: 'user_not_found' });
  // В группу, как и в канал, попадают только те, с кем уже была переписка.
  for (const id of uniqueIds) {
    if (id === userId) continue;
    if (!(await hasCorrespondence(userId, id))) return res.status(403).json({ error: 'no_correspondence' });
  }
  const chat = await db.chat.create({ data: { name, ownerId: userId, participants: { create: uniqueIds.map((id) => ({ userId: id })) }, admins: { create: { userId } } } });
  res.status(201).json({ id: chat.id, name, ownerId: userId, avatarPath: null, adminIds: [userId], participantIds: uniqueIds, messages: [] });
});

app.post('/api/chats/:id/settings', authMiddleware, upload.single('avatar'), async (req, res) => {
  const chat = await db.chat.findUnique({ where: { id: req.params.id }, include: { admins: true } });
  if (!chat) return res.status(404).json({ error: 'not_found' });
  const uid = req.user.userId;
  if (chat.ownerId !== uid && !chat.admins.some((a) => a.userId === uid)) return res.status(403).json({ error: 'forbidden' });
  const data = {};
  if (typeof req.body.name === 'string' && req.body.name.trim()) data.name = req.body.name.trim();
  if (req.file) data.avatarPath = (await saveMedia(req.file, { maxSide: AVATAR_MAX_SIDE })).content;
  await db.chat.update({ where: { id: chat.id }, data });
  res.json({ ok: true });
});

app.post('/api/chats/:id/admins', authMiddleware, async (req, res) => {
  const chat = await db.chat.findUnique({ where: { id: req.params.id }, include: { admins: true } });
  const userId = req.user.userId;
  const newAdminId = req.body.userId;
  if (!chat) return res.status(404).json({ error: 'not_found' });
  if (chat.ownerId !== userId) return res.status(403).json({ error: 'forbidden' });
  if (!newAdminId || !chat.participants.some((p) => p.userId === newAdminId)) return res.status(400).json({ error: 'invalid_user' });
  await db.chatAdmin.upsert({ where: { chatId_userId: { chatId: chat.id, userId: newAdminId } }, create: { chatId: chat.id, userId: newAdminId }, update: {} });
  res.json({ ok: true });
});

/// Снять права администратора (владелец группы).
app.delete('/api/chats/:id/admins/:userId', authMiddleware, async (req, res) => {
  const chat = await db.chat.findUnique({ where: { id: req.params.id }, include: { admins: true } });
  if (!chat) return res.status(404).json({ error: 'not_found' });
  if (chat.ownerId !== req.user.userId) return res.status(403).json({ error: 'forbidden' });
  await db.chatAdmin.deleteMany({ where: { chatId: chat.id, userId: req.params.userId } });
  res.json({ ok: true });
});

/// Добавить участника в группу (владелец/админ).
app.post('/api/chats/:id/members', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const chat = await db.chat.findUnique({ where: { id: req.params.id }, include: { admins: true, participants: true } });
  if (!chat) return res.status(404).json({ error: 'not_found' });
  if (chat.ownerId !== userId && !chat.admins.some((a) => a.userId === userId)) return res.status(403).json({ error: 'forbidden' });
  const newMemberId = req.body.userId;
  if (!newMemberId || !(await db.user.findUnique({ where: { id: newMemberId } }))) {
    return res.status(400).json({ error: 'invalid_user' });
  }
  if (!(await hasCorrespondence(userId, newMemberId))) {
    return res.status(403).json({ error: 'no_correspondence' });
  }
  if (chat.participants.some((p) => p.userId === newMemberId)) return res.json({ ok: true });
  await db.chatParticipant.create({ data: { chatId: chat.id, userId: newMemberId } });
  res.json({ ok: true });
});

/// Удалить участника из группы (владелец/админ).
app.delete('/api/chats/:id/members/:userId', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const chat = await db.chat.findUnique({ where: { id: req.params.id }, include: { admins: true } });
  if (!chat) return res.status(404).json({ error: 'not_found' });
  if (chat.ownerId !== userId && !chat.admins.some((a) => a.userId === userId))
    return res.status(403).json({ error: 'forbidden' });
  const targetId = req.params.userId;
  if (targetId === chat.ownerId) return res.status(400).json({ error: 'invalid_user' });
  if (targetId !== userId && chat.admins.some((a) => a.userId === targetId) && chat.ownerId !== userId)
    return res.status(403).json({ error: 'forbidden' });
  await db.chatParticipant.deleteMany({ where: { chatId: chat.id, userId: targetId } });
  await db.chatAdmin.deleteMany({ where: { chatId: chat.id, userId: targetId } });
  res.json({ ok: true });
});

/// Удалить групповой чат. Доступно владельцу, администратору группы и
/// администратору платформы — последнему, чтобы можно было убрать мусор.
app.delete('/api/chats/:id', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const chat = await db.chat.findUnique({
    where: { id: req.params.id },
    include: { admins: true, participants: true },
  });
  if (!chat) return res.status(404).json({ error: 'not_found' });
  if (!chat.name) return res.status(400).json({ error: 'not_a_group' });
  const allowed =
    chat.ownerId === userId ||
    chat.admins.some((admin) => admin.userId === userId) ||
    (await isPlatformAdmin(userId));
  if (!allowed) return res.status(403).json({ error: 'forbidden' });
  await db.chat.delete({ where: { id: chat.id } });
  io.to(`chat:${chat.id}`).emit('chat:deleted', { chatId: chat.id });
  res.json({ ok: true });
});

/// Покинуть групповой чат (свой выход).
app.delete('/api/chats/:id/leave', authMiddleware, async (req, res) => {
  const userId = req.user.userId;
  const chat = await db.chat.findUnique({ where: { id: req.params.id } });
  if (!chat) return res.status(404).json({ error: 'not_found' });
  if (chat.ownerId === userId) return res.status(400).json({ error: 'owner_cannot_leave' });
  await db.chatParticipant.deleteMany({ where: { chatId: chat.id, userId } });
  await db.chatAdmin.deleteMany({ where: { chatId: chat.id, userId } });
  res.json({ ok: true });
});

app.post('/api/channels/:id/settings', authMiddleware, upload.single('avatar'), async (req, res) => {
  const { channel, isOwner } = await getChannelModerator(req.params.id, req.user.userId);
  if (!channel) return res.status(404).json({ error: 'not_found' });
  if (!isOwner) return res.status(403).json({ error: 'forbidden' });
  const data = {};
  if (typeof req.body.name === 'string' && req.body.name.trim()) {
    const newName = req.body.name.trim();
    if (newName.toLowerCase() !== channel.name.toLowerCase()) {
      const duplicate = await db.channel.findFirst({
        where: { name: { equals: newName, mode: 'insensitive' }, id: { not: channel.id } },
      });
      if (duplicate) return res.status(409).json({ error: 'channel_name_taken' });
    }
    data.name = newName;
  }
  if (typeof req.body.description === 'string') data.description = req.body.description.trim();
  if (req.file) data.avatarPath = (await saveMedia(req.file, { maxSide: AVATAR_MAX_SIDE })).content;
  if (Object.keys(data).length === 0) return res.status(400).json({ error: 'empty_fields' });
  await db.channel.update({ where: { id: channel.id }, data });
  res.json({ ok: true });
});

/// Добавить подписчика в канал (владелец/админ).
/// Добавлять можно только тех, с кем уже есть переписка в обе стороны —
/// так в канал не попадают случайные люди.
app.post('/api/channels/:id/members', authMiddleware, async (req, res) => {
  const { userId } = req.body;
  const { channel, isModerator } = await getChannelModerator(req.params.id, req.user.userId);
  if (!channel) return res.status(404).json({ error: 'not_found' });
  if (!isModerator) return res.status(403).json({ error: 'forbidden' });
  if (!userId || !(await db.user.findUnique({ where: { id: userId } }))) {
    return res.status(400).json({ error: 'invalid_user' });
  }
  if (!(await hasCorrespondence(req.user.userId, userId))) {
    return res.status(403).json({ error: 'no_correspondence' });
  }
  await db.channelBan.deleteMany({ where: { channelId: channel.id, userId } });
  await db.channelSubscriber.upsert({
    where: { channelId_userId: { channelId: channel.id, userId } },
    create: { channelId: channel.id, userId },
    update: {},
  });
  res.json({ ok: true });
});

/// Кого можно добавить в канал: только люди, с которыми у модератора уже
/// есть переписка в обе стороны.
app.get('/api/channels/:id/member-candidates', authMiddleware, async (req, res) => {
  const { channel, isModerator } = await getChannelModerator(req.params.id, req.user.userId);
  if (!channel) return res.status(404).json({ error: 'not_found' });
  if (!isModerator) return res.status(403).json({ error: 'forbidden' });
  const rows = await contactCandidates(req.user.userId);
  res.json(rows.map(userToJson));
});

/// Кого можно добавить в группу: тот же набор, что и для канала — только
/// собеседники, с которыми уже была переписка.
app.get('/api/users/contacts', authMiddleware, async (req, res) => {
  const rows = await contactCandidates(req.user.userId);
  res.json(rows.map(userToJson));
});

/// Удалить подписчика из канала (владелец/админ).
app.delete('/api/channels/:id/members/:userId', authMiddleware, async (req, res) => {
  const { channel, isModerator } = await getChannelModerator(req.params.id, req.user.userId);
  if (!channel) return res.status(404).json({ error: 'not_found' });
  if (!isModerator) return res.status(403).json({ error: 'forbidden' });
  const targetId = req.params.userId;
  if (targetId === channel.ownerId) return res.status(400).json({ error: 'invalid_user' });
  await db.channelSubscriber.deleteMany({ where: { channelId: channel.id, userId: targetId } });
  await db.channelAdmin.deleteMany({ where: { channelId: channel.id, userId: targetId } });
  res.json({ ok: true });
});

app.post('/api/channels/:id/admins', authMiddleware, async (req, res) => {
  const { userId } = req.body;
  const { channel, isOwner } = await getChannelModerator(req.params.id, req.user.userId);
  if (!channel) return res.status(404).json({ error: 'not_found' });
  if (!isOwner) return res.status(403).json({ error: 'forbidden' });
  if (!userId || userId === channel.ownerId || !(await db.user.findUnique({ where: { id: userId } }))) {
    return res.status(400).json({ error: 'invalid_user' });
  }
  await db.channelAdmin.upsert({
    where: { channelId_userId: { channelId: channel.id, userId } },
    create: { channelId: channel.id, userId },
    update: {},
  });
  res.json({ ok: true });
});

app.delete('/api/channels/:id/admins/:userId', authMiddleware, async (req, res) => {
  const { channel, isOwner } = await getChannelModerator(req.params.id, req.user.userId);
  if (!channel) return res.status(404).json({ error: 'not_found' });
  if (!isOwner) return res.status(403).json({ error: 'forbidden' });
  await db.channelAdmin.deleteMany({ where: { channelId: channel.id, userId: req.params.userId } });
  res.json({ ok: true });
});

app.post('/api/channels/:id/bans', authMiddleware, async (req, res) => {
  const { userId } = req.body;
  const { channel, isModerator } = await getChannelModerator(req.params.id, req.user.userId);
  if (!channel) return res.status(404).json({ error: 'not_found' });
  if (!isModerator) return res.status(403).json({ error: 'forbidden' });
  if (!userId || userId === channel.ownerId || channel.admins.some((admin) => admin.userId === userId)) {
    return res.status(400).json({ error: 'invalid_user' });
  }
  await db.channelBan.upsert({
    where: { channelId_userId: { channelId: channel.id, userId } },
    create: { channelId: channel.id, userId },
    update: {},
  });
  await db.channelSubscriber.deleteMany({ where: { channelId: channel.id, userId } });
  res.json({ ok: true });
});

app.post('/api/channels/:id/posts', authMiddleware, upload.single('file'), async (req, res) => {
  const channelId = req.params.id;
  const userId = req.user.userId;
  const { channel: ch, isModerator } = await getChannelModerator(channelId, userId);
  if (!ch) return res.status(404).json({ error: 'not_found' });
  if (!isModerator) return res.status(403).json({ error: 'forbidden' });

  let payload = { content: req.body.content || '', fileName: req.body.fileName || null };
  if (req.file) payload = await saveMedia(req.file);
  if (!payload.content) return res.status(400).json({ error: 'empty_content' });

  const post = await db.channelPost.create({
    data: {
      channelId,
      type: req.body.type || 'text',
      content: payload.content,
      fileName: payload.fileName,
    },
  });

  // Push подписчикам канала (кроме автора поста) — как в Telegram-каналах.
  sendChannelPostPush({
    channelId,
    authorId: userId,
    channelName: ch.name,
    preview: payload.content,
    postType: post.type,
    fileName: payload.fileName,
  }).catch((e) => console.error('channel push failed:', e.message));

  res.status(201).json(postToJson(post, {}, []));
});

app.post('/api/channels/:channelId/posts/:postId/reactions', authMiddleware, async (req, res) => {
  const { channelId, postId } = req.params;
  const { emoji } = req.body;
  const userId = req.user.userId;
  if (!emoji) return res.status(400).json({ error: 'empty_emoji' });
  if (await isChannelBanned(channelId, userId)) return res.status(403).json({ error: 'banned' });
  const post = await db.channelPost.findFirst({ where: { id: postId, channelId } });
  if (!post) return res.status(404).json({ error: 'not_found' });
  const existing = await db.postReaction.findUnique({ where: { postId_userId_emoji: { postId, userId, emoji } } });
  if (existing) {
    await db.postReaction.delete({ where: { postId_userId_emoji: { postId, userId, emoji } } });
  } else {
    await db.postReaction.create({ data: { postId, userId, emoji } });
  }
  res.json({ reactions: await getReactions(postId) });
});

app.post('/api/channels/:channelId/posts/:postId/comments', authMiddleware, async (req, res) => {
  const { channelId, postId } = req.params;
  const { text } = req.body;
  const userId = req.user.userId;
  if (!text?.trim()) return res.status(400).json({ error: 'empty_text' });
  if (await isChannelBanned(channelId, userId)) return res.status(403).json({ error: 'banned' });
  const subscribed = await db.channelSubscriber.findUnique({ where: { channelId_userId: { channelId, userId } } });
  if (!subscribed) return res.status(403).json({ error: 'not_subscribed' });
  const post = await db.channelPost.findFirst({ where: { id: postId, channelId } });
  if (!post) return res.status(404).json({ error: 'not_found' });
  const comment = await db.postComment.create({ data: { postId, userId, text: text.trim() } });
  const user = await getUserById(userId);
  res.status(201).json({
    id: comment.id,
    userId,
    userName: user.nickname,
    text: comment.text,
    sentAt: comment.sentAt,
  });
});

app.delete('/api/channels/:channelId/posts/:postId/comments/:commentId', authMiddleware, async (req, res) => {
  const { channelId, postId, commentId } = req.params;
  const { channel, isModerator } = await getChannelModerator(channelId, req.user.userId);
  if (!channel) return res.status(404).json({ error: 'not_found' });
  if (!isModerator) return res.status(403).json({ error: 'forbidden' });
  const comment = await db.postComment.findFirst({ where: { id: commentId, postId, post: { channelId } } });
  if (!comment) return res.status(404).json({ error: 'not_found' });
  await db.postComment.delete({ where: { id: comment.id } });
  res.json({ ok: true });
});

app.post('/api/coins/transfer', authMiddleware, async (req, res) => {
  const { toUserId, amount } = req.body;
  const userId = req.user.userId;
  if (!toUserId || !amount || amount < 1) return res.status(400).json({ error: 'invalid' });
  const [sender] = await db.$queryRawUnsafe('SELECT id, coins FROM users WHERE id = $1', userId);
  const [receiver] = await db.$queryRawUnsafe('SELECT id, coins FROM users WHERE id = $1', toUserId);
  if (!receiver) return res.status(404).json({ error: 'user_not_found' });
  if ((sender?.coins || 0) < amount) return res.status(400).json({ error: 'not_enough_coins' });
  await db.$executeRawUnsafe('UPDATE users SET coins = coins - $1 WHERE id = $2', amount, userId);
  await db.$executeRawUnsafe('UPDATE users SET coins = coins + $1 WHERE id = $2', amount, toUserId);
  res.json({ ok: true });
});

/* app.post('/api/coins/buy', authMiddleware, async (req, res) => {
  const { amount } = req.body;
  const userId = req.user.userId;
  const validAmounts = [50, 100, 500, 1000];
  if (!validAmounts.includes(amount)) return res.status(400).json({ error: 'invalid_amount' });
  await db.$executeRawUnsafe('UPDATE users SET coins = coins + $1 WHERE id = $2', amount, userId);
  const updated = await getUserById(userId);
  res.json({ coins: updated.coins, message: `Куплено ${amount} PlantCoin` });
}); */

app.get('/api/health', (_, res) => {
  res.json({ status: 'ok', app: 'PLANT', uptime: process.uptime() });
});

/// Отдача медиа, которое исторически лежит в БД как base64 data URL.
/// Идентификаторы — uuid, они и так доступны только участникам переписки.
const MEDIA_LOADERS = {
  message: async (id) => (await db.message.findUnique({ where: { id } }))?.content,
  post: async (id) => (await db.channelPost.findUnique({ where: { id } }))?.content,
  user: async (id) => (await db.user.findUnique({ where: { id } }))?.avatarPath,
  chat: async (id) => (await db.chat.findUnique({ where: { id } }))?.avatarPath,
  channel: async (id) => (await db.channel.findUnique({ where: { id } }))?.avatarPath,
};

app.get('/api/media/:kind/:id', async (req, res) => {
  const load = MEDIA_LOADERS[req.params.kind];
  if (!load) return res.status(404).end();
  try {
    const value = await load(req.params.id);
    if (!value || !value.startsWith('data:')) return res.status(404).end();
    const comma = value.indexOf(',');
    if (comma === -1) return res.status(404).end();
    const mime = value.slice(5, comma).split(';')[0] || 'application/octet-stream';
    const buffer = Buffer.from(value.slice(comma + 1), 'base64');
    res.setHeader('Content-Type', mime);
    res.setHeader('Cache-Control', 'public, max-age=31536000, immutable');
    res.send(buffer);
  } catch (e) {
    console.error('media serve error:', e.message);
    res.status(500).end();
  }
});

app.get('/api/ready', async (_, res) => {
  try {
    await db.$queryRaw`SELECT 1`;
    res.json({ status: 'ready' });
  } catch {
    res.status(503).json({ status: 'not_ready' });
  }
});

app.use((err, _req, res, _next) => {
  if (err instanceof multer.MulterError) {
    if (err.code === 'LIMIT_FILE_SIZE') return res.status(413).json({ error: 'file_too_large' });
    return res.status(400).json({ error: 'upload_failed' });
  }
  if (SENTRY_DSN) Sentry.captureException(err);
  console.error(err);
  res.status(500).json({ error: 'internal_error' });
});

const { execFile } = require('child_process');

/// Миграции запускаем асинхронно: execSync заблокировал бы event loop, и
/// health-check Render не получил бы ответа, пока Prisma ждёт базу.
const runShell = (command) =>
  new Promise((resolve, reject) => {
    execFile('sh', ['-c', command], { stdio: 'inherit' }, (err) => (err ? reject(err) : resolve()));
  });

/// На бесплатном Render контейнер поднимается с нуля на каждый холодный старт,
/// поэтому лишние секунды на запуск Prisma CLI видны пользователю. Если все
/// миграции уже применены, запускать CLI незачем.
async function migrationsUpToDate() {
  const dir = path.join(__dirname, 'prisma', 'migrations');
  const local = fs
    .readdirSync(dir, { withFileTypes: true })
    .filter((entry) => entry.isDirectory())
    .map((entry) => entry.name)
    .sort();
  const rows = await db.$queryRawUnsafe('SELECT migration_name FROM "_prisma_migrations" WHERE finished_at IS NOT NULL');
  const applied = rows.map((row) => row.migration_name).sort();
  return local.length === applied.length && local.every((name, i) => name === applied[i]);
}

async function prepareDatabase() {
  let needMigrations = true;
  try {
    needMigrations = !(await migrationsUpToDate());
  } catch (_) {
    // Таблицы миграций ещё нет — значит база пустая, пусть Prisma всё создаст.
  }
  if (needMigrations) {
    console.log('Running migrations...');
    await runShell('npx prisma migrate deploy');
  } else {
    console.log('Migrations already applied');
  }
  await initDb();
  try {
    await db.$executeRawUnsafe('ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "avatar_path" TEXT');
    await db.$executeRawUnsafe('ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "hide_phone" BOOLEAN NOT NULL DEFAULT false');
    await db.$executeRawUnsafe('ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "coins" INTEGER NOT NULL DEFAULT 0');
    await db.$executeRawUnsafe('ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "rank" TEXT');
    await db.$executeRawUnsafe('ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "is_banned" BOOLEAN NOT NULL DEFAULT false');
    await db.$executeRawUnsafe('ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "ban_reason" TEXT');
    await db.$executeRawUnsafe('ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "banned_at" TIMESTAMP(3)');
    await db.$executeRawUnsafe(`CREATE TABLE IF NOT EXISTS "admin_users" (
      "id" TEXT NOT NULL,
      "login" TEXT NOT NULL,
      "password_hash" TEXT NOT NULL,
      "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
      CONSTRAINT "admin_users_pkey" PRIMARY KEY ("id")
    )`);
    await db.$executeRawUnsafe('CREATE UNIQUE INDEX IF NOT EXISTS "admin_users_login_key" ON "admin_users"("login")');
    await db.$executeRawUnsafe(`CREATE TABLE IF NOT EXISTS "admin_sessions" (
      "token" TEXT NOT NULL,
      "admin_id" TEXT NOT NULL,
      "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
      "expires_at" TIMESTAMP(3) NOT NULL,
      CONSTRAINT "admin_sessions_pkey" PRIMARY KEY ("token")
    )`);
    await db.$executeRawUnsafe('CREATE INDEX IF NOT EXISTS "admin_sessions_admin_id_idx" ON "admin_sessions"("admin_id")');
    await db.$executeRawUnsafe(`CREATE TABLE IF NOT EXISTS "app_releases" (
      "id" TEXT NOT NULL,
      "platform" TEXT NOT NULL,
      "version" TEXT NOT NULL,
      "build" INTEGER NOT NULL DEFAULT 1,
      "file_name" TEXT NOT NULL,
      "mime_type" TEXT NOT NULL,
      "size_bytes" INTEGER NOT NULL,
      "notes" TEXT NOT NULL DEFAULT '',
      "storage" TEXT NOT NULL DEFAULT 'db',
      "data" TEXT,
      "url" TEXT,
      "is_latest" BOOLEAN NOT NULL DEFAULT true,
      "downloads" INTEGER NOT NULL DEFAULT 0,
      "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
      CONSTRAINT "app_releases_pkey" PRIMARY KEY ("id")
    )`);
    await db.$executeRawUnsafe('CREATE INDEX IF NOT EXISTS "app_releases_platform_is_latest_idx" ON "app_releases"("platform","is_latest")');
    await db.$executeRawUnsafe(`CREATE TABLE IF NOT EXISTS "app_settings" (
      "key" TEXT NOT NULL,
      "value" TEXT NOT NULL,
      CONSTRAINT "app_settings_pkey" PRIMARY KEY ("key")
    )`);
    await db.$executeRawUnsafe(`CREATE TABLE IF NOT EXISTS "site_entries" (
      "id" TEXT NOT NULL,
      "name" TEXT NOT NULL,
      "url" TEXT NOT NULL,
      "description" TEXT NOT NULL DEFAULT '',
      "enabled" BOOLEAN NOT NULL DEFAULT true,
      "sort_order" INTEGER NOT NULL DEFAULT 0,
      "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
      CONSTRAINT "site_entries_pkey" PRIMARY KEY ("id")
    )`);
    console.log('Schema updated');
  } catch (err) {
    console.error('Schema update failed:', err.message);
  }
  await webPush.ensureTable(db).catch((err) => console.error('Web push table failed:', err.message));
  await seedAdmin(db).catch((err) => console.error('Admin seed failed:', err.message));
  // Сначала создаём бота (его не удаляем)
  await seedDemoUsers();
}

/// База может быть недоступна: у Neon кончается квота, у сети бывают провалы.
/// Порт открываем сразу, а подготовку базы повторяем в фоне — иначе одна
/// недоступность БД роняет весь API и он не оживает сам, когда база вернётся.
async function prepareDatabaseWithRetry() {
  for (let attempt = 1; ; attempt += 1) {
    try {
      await prepareDatabase();
      dbReady = true;
      console.log('Database ready');
      return;
    } catch (err) {
      const delay = Math.min(15_000 * 2 ** Math.min(attempt - 1, 5), 300_000);
      console.error(`Database not ready (attempt ${attempt}): ${err.message}. Retry in ${Math.round(delay / 1000)}s`);
      await new Promise((resolve) => setTimeout(resolve, delay));
    }
  }
}

async function start() {
  server.listen(PORT, '0.0.0.0', () => {
    console.log(`PLANT API: ${PUBLIC_BASE_URL}`);
    console.log(`Health: ${PUBLIC_BASE_URL}/api/health`);
  });
  prepareDatabaseWithRetry();
}

start().catch((err) => {
  console.error('Startup failed', err);
  process.exit(1);
});
