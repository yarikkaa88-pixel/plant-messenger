/// Настройки приложения и сайта: обслуживание, обязательное обновление,
/// общее уведомление, а также сборка публичной конфигурации для клиента
/// и страницы загрузки.

const DEFAULTS = {
  maintenance: '0',
  maintenanceMessage: 'Приложение временно недоступно — идут технические работы.',
  forceUpdate: '0',
  minVersionAndroid: '1.0.0',
  minVersionIos: '1.0.0',
  announcement: '',
  announcementEnabled: '0',
};

/// Поля сборки без самого файла: base64-медиа в списках не нужен, а тянуть
/// десятки мегабайт из базы на каждый запрос конфигурации нельзя.
const RELEASE_FIELDS = {
  id: true,
  platform: true,
  version: true,
  build: true,
  fileName: true,
  mimeType: true,
  sizeBytes: true,
  notes: true,
  storage: true,
  url: true,
  isLatest: true,
  downloads: true,
  createdAt: true,
};

const BOOLEAN_KEYS = new Set(['maintenance', 'forceUpdate', 'announcementEnabled']);

const TEXT_KEYS = new Set([
  'maintenanceMessage',
  'minVersionAndroid',
  'minVersionIos',
  'announcement',
]);

async function getSettings(db) {
  const rows = await db.appSetting.findMany();
  const stored = Object.fromEntries(rows.map((row) => [row.key, row.value]));
  return { ...DEFAULTS, ...stored };
}

/// Приводит входные значения к строкам и отбрасывает неизвестные ключи.
function normalizeSettings(patch) {
  const result = {};
  for (const [key, raw] of Object.entries(patch || {})) {
    if (!BOOLEAN_KEYS.has(key) && !TEXT_KEYS.has(key)) continue;
    if (BOOLEAN_KEYS.has(key)) {
      result[key] = raw === true || raw === '1' || raw === 1 || raw === 'true' ? '1' : '0';
    } else {
      result[key] = String(raw ?? '').slice(0, 2000);
    }
  }
  return result;
}

async function saveSettings(db, patch) {
  const values = normalizeSettings(patch);
  for (const [key, value] of Object.entries(values)) {
    await db.appSetting.upsert({
      where: { key },
      create: { key, value },
      update: { value },
    });
  }
  return getSettings(db);
}

function releaseToJson(row) {
  if (!row) return null;
  return {
    id: row.id,
    platform: row.platform,
    version: row.version,
    build: row.build,
    fileName: row.fileName,
    mimeType: row.mimeType,
    sizeBytes: row.sizeBytes,
    notes: row.notes,
    downloads: row.downloads,
    isLatest: row.isLatest,
    createdAt: row.createdAt,
    url: `/api/app/download/${row.platform}`,
  };
}

async function latestReleases(db) {
  const rows = await db.appRelease.findMany({
    where: { isLatest: true },
    orderBy: { createdAt: 'desc' },
    select: RELEASE_FIELDS,
  });
  return {
    android: releaseToJson(rows.find((row) => row.platform === 'android')),
    ios: releaseToJson(rows.find((row) => row.platform === 'ios')),
  };
}

/// Конфигурация для клиента мессенджера и страницы загрузки.
async function publicConfig(db) {
  const settings = await getSettings(db);
  const latest = await latestReleases(db);
  return {
    maintenance: settings.maintenance === '1',
    maintenanceMessage: settings.maintenanceMessage,
    forceUpdate: settings.forceUpdate === '1',
    minVersion: {
      android: settings.minVersionAndroid,
      ios: settings.minVersionIos,
    },
    announcement: {
      enabled: settings.announcementEnabled === '1',
      text: settings.announcement,
    },
    latest,
  };
}

module.exports = {
  DEFAULTS,
  RELEASE_FIELDS,
  getSettings,
  saveSettings,
  publicConfig,
  latestReleases,
  releaseToJson,
};
