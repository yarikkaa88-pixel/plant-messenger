/// Service worker веб-версии PLANT. Занимается только push-уведомлениями:
/// страницу он не кэширует, чтобы не отдавать старое приложение после деплоя.

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

self.addEventListener('push', (event) => {
  let payload = {};
  try {
    payload = event.data ? event.data.json() : {};
  } catch (_) {
    payload = { body: event.data ? event.data.text() : '' };
  }

  const title = payload.title || 'PLANT';
  const options = {
    body: payload.body || 'Новое сообщение',
    icon: '/icons/icon-192.png',
    badge: '/icons/icon-192.png',
    tag: payload.tag || 'plant-message',
    renotify: true,
    data: { url: payload.url || '/m' },
  };

  event.waitUntil(self.registration.showNotification(title, options));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const target = event.notification.data?.url || '/m';

  event.waitUntil(
    (async () => {
      const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      for (const client of windows) {
        if (client.url.includes('/m')) {
          await client.focus();
          client.postMessage({ type: 'open-chat', url: target });
          return;
        }
      }
      await self.clients.openWindow(target);
    })()
  );
});
