/// Публичная часть сайта: конфигурация приложения, список сборок и скачивание.
const express = require('express');
const { publicConfig, releaseToJson, RELEASE_FIELDS } = require('./app_settings');

function createAppSiteRouter({ db, supabase, supabaseBucket }) {
  const router = express.Router();

  router.get('/config', async (_req, res) => {
    const config = await publicConfig(db);
    const sites = await db.siteEntry.findMany({
      where: { enabled: true },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    });
    res.json({ ...config, sites });
  });

  router.get('/releases', async (_req, res) => {
    const rows = await db.appRelease.findMany({
      orderBy: { createdAt: 'desc' },
      take: 50,
      select: RELEASE_FIELDS,
    });
    res.json({ releases: rows.map(releaseToJson) });
  });

  router.get('/download/:platform', async (req, res) => {
    const platform = String(req.params.platform || '').toLowerCase();
    const release = await db.appRelease.findFirst({
      where: { platform, isLatest: true },
      orderBy: { createdAt: 'desc' },
    });
    if (!release) return res.status(404).json({ error: 'no_release' });

    await db.appRelease.update({
      where: { id: release.id },
      data: { downloads: { increment: 1 } },
    });

    const fileName = release.fileName || `plant-${release.version}-${platform}`;

    if (release.storage === 'supabase' && supabase && release.url) {
      const { data } = supabase.storage.from(supabaseBucket).getPublicUrl(release.url);
      if (data?.publicUrl) return res.redirect(302, data.publicUrl);
    }
    if (release.storage === 'url' && release.url) {
      return res.redirect(302, release.url);
    }
    if (!release.data) return res.status(404).json({ error: 'no_file' });

    const buffer = Buffer.from(release.data, 'base64');
    res.setHeader('Content-Type', release.mimeType || 'application/octet-stream');
    res.setHeader('Content-Length', buffer.length);
    res.setHeader('Content-Disposition', `attachment; filename="${fileName.replace(/"/g, '')}"`);
    res.setHeader('Cache-Control', 'public, max-age=300');
    res.end(buffer);
  });

  return router;
}

module.exports = { createAppSiteRouter };
