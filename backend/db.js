const { PrismaClient } = require('@prisma/client');

const db = new PrismaClient();

function initDb() {
  return db.$connect();
}

const AVATAR_COLORS = [0x2d6b32, 0x3d8b48, 0x4a9b54, 0x1b521b, 0x2a6b32];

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
    online: false,
    avatarPath: row.avatarPath
      ? (row.avatarPath.startsWith('data:') ? `/api/media/user/${row.id}` : row.avatarPath)
      : null,
    hidePhone,
    coins: row.coins || 0,
    rank: row.rank || null,
    isBanned: row.isBanned || false,
  };
}

async function getUserById(id) {
  const [user] = await db.$queryRawUnsafe(
    'SELECT id, nickname, tag, phone, avatar_color AS "avatarColor", avatar_path AS "avatarPath", hide_phone AS "hidePhone", coins, rank, is_banned AS "isBanned" FROM users WHERE id = $1',
    id
  );
  return userToJson(user || null);
}

function normalizePhone(phone) {
  return phone.replace(/[\s\-()+]/g, '');
}

module.exports = { db, initDb, userToJson, getUserById, colorForNickname, normalizePhone };
