const { PrismaClient } = require('@prisma/client');

const db = new PrismaClient();

function initDb() {
  return db.$connect();
}

const AVATAR_COLORS = [0x2d6b32, 0x3d8b48, 0x4a9b54, 0x1b521b, 0x2a6b32];

/// Кто сейчас на связи. Значение — число открытых сокетов: у человека может
/// быть телефон, веб и планшет одновременно, и «офлайн» он становится только
/// после закрытия последнего.
const presence = new Map();

function markOnline(userId) {
  if (!userId) return;
  presence.set(userId, (presence.get(userId) || 0) + 1);
}

function markOffline(userId) {
  if (!userId) return;
  const left = (presence.get(userId) || 0) - 1;
  if (left > 0) presence.set(userId, left);
  else presence.delete(userId);
}

function isOnline(userId) {
  return presence.has(userId);
}

function colorForNickname(nickname) {
  let hash = 0;
  for (let i = 0; i < nickname.length; i++) {
    hash = nickname.charCodeAt(i) + ((hash << 5) - hash);
  }
  return AVATAR_COLORS[Math.abs(hash) % AVATAR_COLORS.length];
}

function userToJson(row) {
  if (!row) return null;
  const hidePhone = row.hidePhone || false;
  let phone = row.phone;
  if (hidePhone && phone.length >= 7) {
    phone = phone.slice(0, 4) + '***' + phone.slice(7);
  }
  return {
    id: row.id,
    nickname: row.nickname,
    tag: row.tag,
    phone: phone,
    avatarColor: row.avatarColor,
    online: isOnline(row.id),
    isAdmin: Boolean(row.isAdmin),
    avatarPath: row.avatarPath
      ? (row.avatarPath.startsWith('data:') ? `/api/media/user/${row.id}` : row.avatarPath)
      : null,
    hidePhone,
    coins: row.coins || 0,
    rank: row.rank || null,
    isBanned: row.isBanned || false,
  };
}

const USER_FIELDS = `u.id, u.nickname, u.tag, u.phone, u.avatar_color AS "avatarColor",
            u.avatar_path AS "avatarPath", u.hide_phone AS "hidePhone", u.coins,
            u.rank, u.is_banned AS "isBanned"`;

async function getUserById(id) {
  try {
    const [user] = await db.$queryRawUnsafe(
      `SELECT ${USER_FIELDS},
              EXISTS (SELECT 1 FROM admin_users a WHERE lower(a.login) = lower(u.tag)) AS "isAdmin"
         FROM users u WHERE u.id = $1`,
      id
    );
    return userToJson(user || null);
  } catch (err) {
    // Без таблицы админов профиль всё равно должен открываться.
    console.error('admin flag lookup failed:', err.message);
    const [user] = await db.$queryRawUnsafe(`SELECT ${USER_FIELDS} FROM users u WHERE u.id = $1`, id);
    return userToJson(user || null);
  }
}

function normalizePhone(phone) {
  return phone.replace(/[\s\-()+]/g, '');
}

module.exports = {
  db,
  initDb,
  userToJson,
  getUserById,
  colorForNickname,
  normalizePhone,
  markOnline,
  markOffline,
  isOnline,
};
