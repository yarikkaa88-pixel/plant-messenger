# PLANT — заметки по проекту

## Пуш в GitHub
- `GITHUB_TOKEN` из окружения — установочный токен GitHub App, только чтение:
  `git push` и `POST /git/refs` отвечают 403. Для пуша есть SSH-ключ
  `/workspace/.ssh/gh_plant` (пользователь yarikkaa88-pixel, права на запись):
  `GIT_SSH_COMMAND="ssh -i /workspace/.ssh/gh_plant -o IdentitiesOnly=yes" git push origin main:deploy`.
- Render собирает ветку `deploy`; изменения обычно пушатся сразу в `deploy` и `main`.
- В песочнице нет `ssh` из коробки: перед первым пушем `sudo apt-get update && sudo apt-get install -y openssh-client`.

## Продакшн-инфраструктура
- **API (Render, Docker):** https://plant-api-n9p4.onrender.com — сервис `plant-api`, id `srv-dcgin8uc6qcc73f2d5sg`, план free, регион Frankfurt, ветка `deploy`.
- **БД (Supabase, Frankfurt `eu-central-1`):** проект `hlllsmouubhaixorxnha`.
  Подключение только через пулер `aws-1-eu-central-1.pooler.supabase.com:5432`,
  пользователь `postgres.hlllsmouubhaixorxnha`, режим session (через него же идут
  миграции). Прямой хост `db.<ref>.supabase.co` — IPv6-only, из Render недоступен.
- **Хранилище медиа:** Supabase Storage, публичный бакет `plant-media`
  (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_BUCKET`). Пока переменных
  не было, медиа писалась base64 в базу и съедала её.
- Миграции выполняет сам сервер при старте (`prepareDatabase` → `prisma migrate deploy`),
  с повтором и паузой, если база недоступна. Порт открывается раньше базы, поэтому
  до готовности `/api/*` отвечает 503, а `/api/health` — 200.
- Neon (`ep-super-credit-...`) исчерпал бесплатную квоту и отключён; данные остались
  там и не перенесены.
- Дашборд: https://dashboard.render.com/web/srv-dcgin8uc6qcc73f2d5sg

## Особенности Render free
- Инстанс засыпает после ~15 минут без запросов: первый запрос после сна отвечает 30–60 с.
- Автодеплой по пушу не работает (GitHub App к Render не подключён). Деплой вручную:
  `POST https://api.render.com/v1/services/srv-dcgin8uc6qcc73f2d5sg/deploys -d '{"clearCache":"do_not_clear"}'`
  либо кнопкой Manual Deploy в дашборде.

## Медиа
- В JSON сообщения/поста/аватара уходит не файл, а адрес: `/api/media/:kind/:id`
  (старые записи хранят base64 в поле, эндпоинт его декодирует и кэширует на год).
- Загрузка: Supabase Storage при заданных `SUPABASE_URL` и `SUPABASE_SERVICE_ROLE_KEY`,
  иначе файл остаётся в БД. Диск Render пересоздаётся при деплое, поэтому
  `uploads/` для новых файлов не используется — только для старых путей.
- Клиент приводит любой вариант (`data:`, `http`, `/uploads/...`) к абсолютному
  адресу в `lib/services/media_url.dart`; сетевые картинки идут через
  `cached_network_image`, то есть кэшируются на диске, а не только в памяти.
- Сжатие: `saveMedia` пережимает картинки через `sharp` (фото — 1600 px по длинной
  стороне, аватары — 512 px, JPEG q80) и берёт результат, только если он легче
  исходника. Лимит загрузки — 25 МБ (`file_too_large` при превышении).
- История сообщений отдаётся страницами по 50: `/api/chats` и `/api/chats/:id`
  возвращают последнюю страницу и `hasMoreMessages`, более ранние —
  `GET /api/chats/:id/messages?before=<ISO>&limit=50` (`{messages, hasMore}`).
  Клиент догружает их при прокрутке вверх и объединяет страницы по id.
- Место в базе освобождает `npm run free-space` в `backend/` (по умолчанию отчёт,
  с `--apply` пережимает уже сохранённые фото и убирает base64-копии сборок).
- В JSON сообщения приходит `sender` (`id`, `nickname`, `tag`, `avatarPath`): в группе
  по одному `senderId` не видно, кто написал. Приложение подписывает чужие сообщения
  в группах (`MessageBubble.showAuthor`), веб-версия — тоже.
- Личная переписка — ровно два участника (`backend/chat_rules.js`, `isDirectChat`).
  `POST /api/chats` выбирает только такой чат: иначе поиск человека из общей группы
  открывал саму группу. Правило покрыто `npm test` в `backend/`.

## Сборка Flutter
```bash
# Web — тот же код, что в мобильном приложении, раздаётся с бэкенда по /app/
flutter build web --release --base-href /app/ --pwa-strategy=none

# Android (нужны JDK 21 и Android SDK с platform 36)
flutter build apk --release --dart-define=API_URL=https://plant-api-n9p4.onrender.com
```
Адрес по умолчанию (без `--dart-define`) задан в `lib/config/api_config.dart` → `_hardcodedUrl`.

## Android toolchain
- Flutter 3.50 требует Gradle ≥ 9.3.1 и AGP ≥ 9.1.1; в проекте Gradle 9.9.4 и AGP 9.5.3.
- `compileSdk = 36` в `app/build.gradle.kts`; для плагинов он принудительно поднимается в корневом `build.gradle.kts` (блок `subprojects { afterEvaluate ... }`), иначе `file_picker` тянет API 34.
- `jvmTarget` задаётся через `kotlin { compilerOptions { ... } }` — старый `kotlinOptions` в Kotlin 2.2 ломает сборку.
- Release-сборка подписана debug-ключом (`signingConfig = signingConfigs.getByName("debug")`).

## Проверка API
```bash
API_BASE=https://plant-api-n9p4.onrender.com python3 /workspace/test_api.py
```
Покрывает: Socket.IO handshake, логин, создание чата, отправку и чтение сообщения, поиск, каналы, список чатов.

## Сайт загрузки и админ-панель
- Сайт живёт в `backend/public` и раздаётся тем же Express (`express.static`), адреса: `/` (скачивание), `/admin` (панель).
- Вход в панель скрыт: три клика по логотипу на главной → модалка логина.
- Админ хранится отдельно от пользователей мессенджера: таблицы `admin_users`, `admin_sessions` (cookie-сессия `plant_admin`).
  При первом старте создаётся `mryonk` / `236345` (`seedAdmin` в `backend/admin.js`) — сменить пароль можно в `admin_users.password_hash`.
- API: `/api/admin/login|logout|stats|users|users/:id/ban|coins|rank|config|sites|releases`,
  публично — `/api/app/config`, `/api/app/releases`, `/api/app/download/:platform`.
- Настройки и сборки: `app_settings` (ключи в `backend/app_settings.js`), `app_releases` (файл в base64 в поле `data`), `site_entries`.
  Списки всегда читаются через `RELEASE_FIELDS` — без `data`, иначе `/api/app/config` тянет десятки мегабайт.
- Схема создаётся идемпотентно в `start()` (`ALTER TABLE ... ADD COLUMN IF NOT EXISTS`, `CREATE TABLE IF NOT EXISTS`) — Prisma-миграции для этих таблиц не заведены.
- Клиент: `lib/services/app_config_service.dart` (кэш настроек), `lib/screens/maintenance_screen.dart`,
  `PlantRankChip` рядом с ником, баннер уведомления в `home_screen.dart`, блокирующее окно обновления.
  Версия клиента — `lib/config/app_version.dart`, её сравнивают с `minVersion` из панели.

## Присутствие, баны и группы
- `online` в JSON пользователя считается по открытым сокетам (`presence` в `backend/db.js`),
  `isAdmin` — совпадение `users.tag` с логином в `admin_users`. Клиент кэширует список чатов,
  поэтому профиль читает `/api/users/:id` с `force: true`.
- Бан: `POST /api/admin/users/:id/ban` вызывает `handleBanChange` — сбрасывает кэш бана,
  шлёт сокет-событие `user:banned` с причиной и рвёт сокеты. Причина приходит в `message`
  ответа с `error: 'banned'`, клиент показывает `BannedScreen` и выходит из аккаунта.
- Группы: `DELETE /api/chats/:id` (владелец, админ группы, админ платформы), событие `chat:deleted`.
  Прямые чаты удалять нельзя — вернётся `not_a_group`.
- Каналы: в подписчики можно добавить только того, с кем есть переписка в обе стороны
  (`hasCorrespondence`), список кандидатов — `GET /api/channels/:id/member-candidates`.
- Группы: то же правило. Кандидаты — `GET /api/users/contacts`, сервер проверяет
  `hasCorrespondence` и при создании группы, и при добавлении участника.
- Обслуживание: клиент перечитывает `/api/app/config` раз в минуту и при возврате в приложение,
  экран накрывает и уже открытые экраны (`popUntil` в `main.dart`).

## Сборки в CI
- `.github/workflows/build_android.yml` — release-APK на ubuntu (артефакт `plant-apk`, 30 дней).
- `.github/workflows/build_ipa.yml` — unsigned IPA на macOS (артефакт `plant-ipa`).
- Оба запускаются пушем в `main`/`deploy`; в коммитах только с документацией
  ставьте `[skip ci]`, иначе каждый пуш тратит macOS-минуты.
- Готовые артефакты забираются в GitHub Releases, а не в базу: см. ниже.

## Где хранятся сборки
- Крупные файлы в базе не держим: APK лежит в GitHub Releases
  (`v1.0.0-android`, asset `plant-1.0.0.apk`), а `app_releases.storage = 'url'`
  и `url` указывает на него. `/api/app/download/:platform` отвечает 302 на ссылку.
- Почему: Render free отдавал 73 МБ base64 из Neon дольше двух минут и обрывал
  соединение; через GitHub Releases тот же файл скачивается за ~2.5 с.
- В админке («Файлы приложения») можно либо загрузить файл, либо вставить ссылку —
  ссылка предпочтительна, она не занимает место в Neon и не грузит инстанс.

## Логотип и сплэш
- Знак PLANT — зелёная планета с кольцом. В приложении его рисует
  `PlanetMarkPainter` (`lib/widgets/plant_title.dart`), иконки платформ генерирует
  `flutter_launcher_icons` из `app_icon.png` и `assets/icon/app_icon_foreground.png`
  (фон адаптивной иконки `#0E7C4A`).
- Сплэш Android — `drawable*/splash_logo.png` в `launch_background.xml`,
  iOS — `Assets.xcassets/LaunchImage.imageset`. Исходники генерируются тем же скриптом, что и иконка.
- Favicon сайта и знак в шапке (`data-icon="planet"` в `backend/public/assets/icons.js`) повторяют тот же знак.

## Звонки

Аудио и видео 1-на-1 на WebRTC: медиа идёт напрямую между устройствами, сервер
только сводит участников и хранит историю.

- Сигналинг — `backend/calls.js` поверх Socket.IO, комнаты `user:<id>`.
  События: `call:invite` → `call:incoming`/`call:ringing`, затем `call:accept`,
  `call:decline`, `call:cancel`, `call:end`, `call:signal` (SDP/ICE как есть),
  `call:finished`, `call:failed`. Гудки 45 с, потом статус `missed`.
- Таблица `calls` (миграция `20261218000000_calls`), история — `GET /api/calls`.
- Клиент: `lib/services/call_service.dart` (peer connection, очередь ICE),
  экран — `lib/screens/call_screen.dart`, история — `lib/screens/calls_tab.dart`.
- ICE-серверы: только публичный STUN Google. Для звонков между разными
  мобильными операторами нужен TURN (например, coturn) — без него часть
  соединений за симметричным NAT не установится.
- Проверка сигналинга без двух телефонов: `npm i --no-save socket.io-client`
  в `backend/`, затем скрипт, который логинится двумя тестовыми аккаунтами,
  открывает два сокета и проходит `invite → accept → signal → end`, после чего
  читает `GET /api/calls`. Так проверены прод-сигналинг и запись истории.
- Ошибки показываются на экране звонка, пока их не закроют кнопкой «Закрыть»;
  любой локальный сброс (`_close`) сам сообщает серверу `cancel`/`decline`/`end`,
  иначе второй участник продолжает ждать.

## Уведомления
- Пока приложение запущено, уведомления приходят по сокету: `message:new` несёт
  `senderName`, `preview`, `chatName`, и `NotificationService.attachRealtime()`
  показывает локальное уведомление. Открытый чат (`setActiveChat`) не уведомляется.
- Firebase нужен только для push при закрытом приложении. Без `FIREBASE_SERVICE_ACCOUNT`
  сервер push не отправляет, но локальные уведомления продолжают работать.
- Диагностика в админке: `GET /api/admin/push/status` (`configured`, `tokens`) и
  `POST /api/admin/push/test` с `{ "tag": "..." }` — карточка «Уведомления» в первой вкладке.

## Сборки и публикация
- CI (`.github/workflows/`) собирает `plant-apk` и `plant-ipa` на каждый пуш в `main`/`deploy`;
  артефакты забираются через GitHub API по `actions/runs/:id/artifacts`.
- APK собирается с `--split-per-abi`: в артефакте лежат `app-arm64-v8a-release.apk`,
  `app-armeabi-v7a-release.apk` и `app-x86_64-release.apk`. Универсальный APK со всеми
  ABI весит под 92 МБ и не проходит в Supabase (лимит 50 МБ на файл).
- Крупные файлы на сайт **не заливать в базу**: загрузка APK на 55 МБ через
  `POST /api/admin/releases` роняет Render (OOM, 502). Правильный путь — залить файл
  в GitHub Release и зарегистрировать сборку ссылкой: поле `url`, хранилище `url`,
  `/api/app/download/:platform` отдаёт 302 на неё.
- Версия живёт в двух местах: `pubspec.yaml` и `lib/config/app_version.dart` — менять вместе.
- Лимиты имени и тега заданы дважды: `backend/user_rules.js` (проверяет сервер)
  и `lib/config/user_limits.dart` (maxLength в полях) — менять вместе.
- Удаление аккаунта: `DELETE /api/auth/me` для себя и `DELETE /api/admin/users/:id`
  для панели, обе дороги ведут в `backend/accounts.js`. Каскад схемы убирает
  сообщения и подписки, отдельно удаляются личные чаты без собеседника.
- Порядок публикации: пуш в `main` и `deploy` → CI собирает APK/IPA → файлы в GitHub Release
  → регистрация ссылкой в админке (`POST /api/admin/releases`, поле `url`) → только потом
  `minVersion` и `forceUpdate`, и последним шагом снятие обслуживания. Иначе человек попадает
  на экран «обновитесь», а скачивать ещё нечего.

## Веб-версия и уведомления на iOS
- `/app/` — Flutter-сборка того же приложения: интерфейс один в один с мобильным.
  Собирается в Dockerfile первым этапом (`flutter build web`) и кладётся в
  `backend/public/app`, отдаётся обычной статикой. Старая ручная веб-версия `/m`
  (PWA на `backend/public/m.html`) осталась в репозитории, но `/m` теперь редиректит на `/app/`.
- Веб-специфика живёт за conditional export: `lib/services/web_push_service.dart`
  (`web_push_stub.dart` / `web_push_web.dart`), `lib/services/picked_media.dart`
  (`PickedMedia` вместо `File` для загрузок из браузера).
- Подписка на push — тумблер «Уведомления в браузере» в профиле
  (`_ProfileTabState._toggleWebPush`), показывается только при `kIsWeb`.
- Клик по уведомлению открывает `/app/?chat=<id>`; `_openFromWebLink` в `home_screen.dart`
  разбирает параметр и открывает чат (service worker `web/sw.js` навигирует вкладку).
- Зачем: нативное push на iOS возможно только с платным Apple Developer Program.
  Web Push работает на iOS 16.4+ для сайта, добавленного на экран «Домой».
- Как включить на iPhone: Safari → «Поделиться» → «На экран Домой» → открыть
  иконку PLANT → профиль → «Уведомления в браузере».
- Сервер: `backend/web_push.js`. VAPID-ключи генерируются при первом обращении и
  лежат в `app_settings` (`web_push_public_key`, `web_push_private_key`); можно
  переопределить через env `VAPID_PUBLIC_KEY` / `VAPID_PRIVATE_KEY`.
- Таблица `web_push_subscriptions` создаётся при старте (`ensureTable`), миграция не нужна.
- Эндпоинты: `GET /api/push/web/key` (публичный), `POST|DELETE /api/push/web/subscribe` (auth).
- Отправка идёт в `POST /api/chats/:id/messages` параллельно с FCM; подписки,
  ответившие 404/410, удаляются.
- Админка: `/api/admin/push/status` отдаёт `{configured, tokens, web:{subscriptions}}`,
  `/api/admin/push/test` шлёт и FCM, и web push.
- Локальная проверка без БД: мок-сервер статики + `/api/*` на порту 12000
  (`python3` http.server), страница открывается через `https://work-1-<...>/m`.
