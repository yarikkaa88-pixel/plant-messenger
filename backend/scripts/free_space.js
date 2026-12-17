/// Освобождает место в базе, ничего не удаляя из переписки.
///
/// 1. Показывает, что занимает место (размеры таблиц и вес медиа).
/// 2. Пережимает уже сохранённые фото тем же способом, что и новые загрузки.
/// 3. Выбрасывает base64-копии сборок, у которых есть ссылка на файл.
///
/// Запуск (по умолчанию — только отчёт, ничего не меняет):
///   DATABASE_URL=... node scripts/free_space.js
///   DATABASE_URL=... node scripts/free_space.js --apply
require('dotenv').config();
const sharp = require('sharp');
const { db } = require('../db');

const PHOTO_MAX_SIDE = 1600;
const AVATAR_MAX_SIDE = 512;
const JPEG_QUALITY = 80;
const APPLY = process.argv.includes('--apply');

function mb(bytes) {
  return `${(bytes / 1024 / 1024).toFixed(2)} МБ`;
}

async function tableSizes() {
  return db.$queryRawUnsafe(`
    SELECT c.relname AS table, pg_total_relation_size(c.oid) AS bytes
      FROM pg_class c
      JOIN pg_namespace n ON n.oid = c.relnamespace
     WHERE n.nspname = 'public' AND c.relkind = 'r'
     ORDER BY bytes DESC
  `);
}

/// Пережимает data URL картинки. Возвращает null, если выигрыша нет.
async function shrinkDataUrl(value, maxSide) {
  if (!value || !value.startsWith('data:image/')) return null;
  const comma = value.indexOf(',');
  if (comma === -1) return null;
  const mime = value.slice(5, comma).split(';')[0];
  if (mime === 'image/gif' || mime === 'image/svg+xml') return null;
  const source = Buffer.from(value.slice(comma + 1), 'base64');
  try {
    const resized = sharp(source, { failOn: 'none' })
      .rotate()
      .resize({ width: maxSide, height: maxSide, fit: 'inside', withoutEnlargement: true });
    const target =
      mime === 'image/png'
        ? await resized.png({ compressionLevel: 9 }).toBuffer()
        : await resized.jpeg({ quality: JPEG_QUALITY, mozjpeg: true }).toBuffer();
    const targetMime = mime === 'image/png' ? 'image/png' : 'image/jpeg';
    const encoded = `data:${targetMime};base64,${target.toString('base64')}`;
    return encoded.length < value.length ? { value: encoded, saved: value.length - encoded.length } : null;
  } catch (e) {
    console.error('  пропуск: не удалось пережать картинку:', e.message);
    return null;
  }
}

/// Проходит по таблице с медиа и пережимает то, что стало легче.
async function shrinkColumn({ label, rows, column, maxSide, save }) {
  let scanned = 0;
  let changed = 0;
  let saved = 0;
  for (const row of rows) {
    scanned += 1;
    const result = await shrinkDataUrl(row[column], maxSide);
    if (!result) continue;
    changed += 1;
    saved += result.saved;
    if (APPLY) await save(row.id, result.value);
  }
  const note = APPLY ? '' : ' (примерно, без записи)';
  console.log(`${label}: просмотрено ${scanned}, пережато ${changed}, экономия ${mb(saved)}${note}`);
  return saved;
}

async function dropReleaseBlobs() {
  const releases = await db.appRelease.findMany({
    where: { data: { not: null }, storage: { in: ['url', 'supabase'] } },
    select: { id: true, data: true },
  });
  const saved = releases.reduce((sum, row) => sum + (row.data?.length || 0), 0);
  const note = APPLY ? '' : ' (без записи)';
  console.log(`сборки с копией в базе: ${releases.length}, лишних байт ${mb(saved)}${note}`);
  if (APPLY && releases.length) {
    await db.appRelease.updateMany({
      where: { id: { in: releases.map((row) => row.id) } },
      data: { data: null },
    });
  }
  return saved;
}

async function main() {
  console.log(APPLY ? 'Режим записи: изменения будут сохранены.' : 'Режим отчёта: ничего не меняем, добавь --apply.');

  const sizes = await tableSizes();
  console.log('\nТаблицы:');
  for (const row of sizes) console.log(`  ${row.table}: ${mb(Number(row.bytes))}`);

  console.log('\nМедиа:');
  const messageRows = await db.$queryRawUnsafe(
    `SELECT id, content FROM messages WHERE content LIKE 'data:image/%'`,
  );
  const postRows = await db.$queryRawUnsafe(
    `SELECT id, content FROM channel_posts WHERE content LIKE 'data:image/%'`,
  );
  const userRows = await db.$queryRawUnsafe(
    `SELECT id, avatar_path AS "avatarPath" FROM users WHERE avatar_path LIKE 'data:image/%'`,
  );
  const chatRows = await db.$queryRawUnsafe(
    `SELECT id, avatar_path AS "avatarPath" FROM chats WHERE avatar_path LIKE 'data:image/%'`,
  );
  const channelRows = await db.$queryRawUnsafe(
    `SELECT id, avatar_path AS "avatarPath" FROM channels WHERE avatar_path LIKE 'data:image/%'`,
  );

  let saved = 0;
  saved += await shrinkColumn({
    label: '  фото в сообщениях',
    rows: messageRows,
    column: 'content',
    maxSide: PHOTO_MAX_SIDE,
    save: (id, content) => db.message.update({ where: { id }, data: { content } }),
  });
  saved += await shrinkColumn({
    label: '  фото в каналах',
    rows: postRows,
    column: 'content',
    maxSide: PHOTO_MAX_SIDE,
    save: (id, content) => db.channelPost.update({ where: { id }, data: { content } }),
  });
  saved += await shrinkColumn({
    label: '  аватары пользователей',
    rows: userRows,
    column: 'avatarPath',
    maxSide: AVATAR_MAX_SIDE,
    save: (id, avatarPath) => db.user.update({ where: { id }, data: { avatarPath } }),
  });
  saved += await shrinkColumn({
    label: '  аватары чатов',
    rows: chatRows,
    column: 'avatarPath',
    maxSide: AVATAR_MAX_SIDE,
    save: (id, avatarPath) => db.chat.update({ where: { id }, data: { avatarPath } }),
  });
  saved += await shrinkColumn({
    label: '  аватары каналов',
    rows: channelRows,
    column: 'avatarPath',
    maxSide: AVATAR_MAX_SIDE,
    save: (id, avatarPath) => db.channel.update({ where: { id }, data: { avatarPath } }),
  });
  saved += await dropReleaseBlobs();

  console.log(`\nИтого к освобождению: ${mb(saved)}`);
  if (APPLY) {
    console.log('Место вернёт VACUUM: Neon делает это сам, при желании можно ускорить VACUUM FULL.');
  }
}

module.exports = { shrinkDataUrl, tableSizes };

if (require.main === module) {
  main()
    .catch((e) => {
      console.error('Ошибка:', e.message);
      process.exitCode = 1;
    })
    .finally(() => db.$disconnect());
}
