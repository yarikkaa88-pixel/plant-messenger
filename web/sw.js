/// Service worker веб-версии PLANT. Только push-уведомления: страницу не
/// кэшируем, чтобы после деплоя не отдавать старое приложение.

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

self.addEventListener('push', (event) => {
  let payload = {};
  try {
    payload = event.data ? event.data.json() : {};
  } catch (_) {
    payload = { body: event.data ? event.data.text() : '' };
  }

  const options = {
    body: payload.body || 'Новое сообщение',
    icon: 'icons/Icon-192.png',
    badge: 'icons/Icon-192.png',
    tag: payload.tag || 'plant-message',
    renotify: true,
    data: { url: payload.url || './' },
  };

  event.waitUntil(self.registration.showNotification(payload.title || 'PLANT', options));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const target = event.notification.data?.url || './';

  event.waitUntil(
    (async () => {
      const url = new URL(target, self.registration.scope).href;
      const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      const opened = windows.find((client) => client.url.includes('/app'));
      if (opened) {
        await opened.focus();
        await opened.navigate(url);
        return;
      }
      await self.clients.openWindow(url);
    })()
  );
});
