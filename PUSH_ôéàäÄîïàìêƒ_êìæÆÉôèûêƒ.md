# 📲 Настройка push-уведомлений (Firebase Cloud Messaging)

Код уже написан и подключён. Осталось создать проект в Firebase и положить
два файла с конфигурацией. Это делается один раз и только вручную — файлы
скачиваются в настройках проекта Firebase, создать их кодом невозможно.

---

## Шаг 1. Создать проект Firebase

1. Открой [console.firebase.google.com](https://console.firebase.google.com)
   и войди под своим Google-аккаунтом.
2. Нажми **«Создать проект»** (Add project).
3. Название — например `plant-messenger`. Google Analytics можно отключить — он не нужен.
4. Дождись создания проекта (около минуты).

---

## Шаг 2. Добавить Android-приложение и скачать `google-services.json`

1. На странице проекта нажми иконку **Android** (робот) — «Добавить приложение».
2. **Android package name** — обязательно точно такой:
   ```
   com.example.flutter_application_1
   ```
   > Если позже сменишь `applicationId` в `android/app/build.gradle.kts` —
   > пакет в Firebase нужно будет поменять на такой же, иначе push не заработают.
3. Псевдоним приложения — любые слова, на работу не влияет.
4. SHA-1 **не нужен** для уведомлений (он нужен только для входа через Google). Можно пропустить.
5. Нажми **«Зарегистрировать приложение»**.
6. Скачай файл **`google-services.json`**.
7. Положи его сюда (имя файла менять нельзя):
   ```
   flutter_application_1/android/app/google-services.json
   ```

---

## Шаг 3. Скачать сервисный ключ для бэкенда

Push отправляет **сервер**, поэтому ему тоже нужен свой ключ.

1. В Firebase открой ⚙️ **Настройки проекта** → вкладка **Сервисные аккаунты**
   (Project settings → Service accounts).
2. Нажми **«Создать новый закрытый ключ»** (Generate new private key) → **Создать ключ**.
3. Скачается JSON-файл. Переименуй его в `firebase-service-account.json`.
4. Положи его в папку бэкенда:
   ```
   flutter_application_1/backend/firebase-service-account.json
   ```

> ⚠️ Это секретный ключ — он уже добавлен в `.gitignore`, в git не попадёт.
> Никому его не пересылай.

Затем открой `flutter_application_1/backend/.env` и убедись, что там есть строка:
```
FIREBASE_SERVICE_ACCOUNT_PATH=firebase-service-account.json
```

Если бэкенд развёрнут на хостинге (Railway / Render), файл туда не залить
через папку — вместо этого задай переменную окружения
`FIREBASE_SERVICE_ACCOUNT` и вставь туда **всё содержимое JSON одной строкой**.

> ✅ **Ключ уже добавлен в корень проекта** (`plant-83e6c-firebase-adminsdk-*.json`).
> Сервер находит его автоматически, ничего настраивать не надо — только на хостинге
> задай переменную окружения. Проверить, что ключ подхватился, можно в логах:
> `FCM: ключ сервисного аккаунта найден: ...` и `FCM: firebase-admin инициализирован.`

---

## Шаг 4. iOS (iPhone) — если нужны push на айфон

На iOS push идут через сервис Apple (APNs), поэтому нужны ещё три вещи.

### 4.1. Добавить iOS-приложение в Firebase

1. В Firebase нажми **«Добавить приложение» → iOS**.
2. **Bundle ID** — обязательно точно такой (он отличается от Android!):
   ```
   com.plant.messenger
   ```
3. Скачай **`GoogleService-Info.plist`**.
4. Положи его в **`flutter_application_1/ios/Runner/`** — и обязательно добавь
   в Xcode: открой `ios/Runner.xcworkspace`, правой кнопкой по папке **Runner** →
   **Add Files to "Runner"**, выбери файл, галочку *Copy items if needed*.

### 4.2. Включить Push Notifications в Xcode

1. Открой `flutter_application_1/ios/Runner.xcworkspace` в Xcode.
2. Выбери проект **Runner** → таргет **Runner** → **Signing & Capabilities**.
3. Проверь, что **Team** выбран (нужен платный Apple Developer аккаунт для push).
4. Нажми **+ Capability** и добавь:
   - **Push Notifications**
   - **Background Modes** → галочки **Remote notifications**

> Файл `ios/Runner/Runner.entitlements` и подключение его в проекте я уже сделал,
> и `UIBackgroundModes` в `Info.plist` тоже прописан. Но **команда разработчика
> (Team) и capabilities привязываются к твоему Apple-аккаунту** — это нужно
> проставить в Xcode вручную.

### 4.3. Загрузить APNs-ключ в Firebase

1. В Firebase: ⚙️ **Настройки проекта** → **Cloud Messaging**.
2. В блоке **Apple app configuration** загрузи **APNs Authentication Key**
   (`.p8`) или сертификат. Ключ создаётся в
   [Apple Developer → Keys](https://developer.apple.com/account/resources/authkeys/list).

Без этого шага Firebase не сможет доставить push на iPhone.

---

## Шаг 5. Пересобрать приложение

Файл `google-services.json` (и `GoogleService-Info.plist`) подключается на этапе
сборки, поэтому нужно пересобрать приложение.

```powershell
cd c:\Users\User\Desktop\PLANT\flutter_application_1
flutter clean
flutter pub get
flutter run
```

> При первом запуске Android 13+ и iOS спросят разрешение на уведомления —
> обязательно нажми **«Разрешить»**, иначе уведомления не покажутся.

---

## Шаг 6. Проверить, что работает

1. Установи приложение на **два** устройства (или телефон + эмулятор).
2. Войди под **разными** аккаунтами.
3. С одного напиши сообщение другому.
4. Сверни приложение на втором устройстве (не закрывай) — должно прийти уведомление.
5. Теперь **полностью закрой** приложение на втором устройстве и отправь сообщение ещё раз —
   уведомление должно прийти даже при закрытом приложении.
6. Нажми на уведомление — откроется нужный чат (или канал).
7. Для каналов: подпишись на канал и попроси владельца опубликовать пост —
   уведомление должно прийти всем подписчикам.

Если уведомления не приходят, посмотри в логах сервера строку:
- `FCM: ключ сервисного аккаунта найден: ...` — ключ найден автоматически.
- `FCM: firebase-admin инициализирован.` — всё хорошо, всё подключилось.
- `FCM: креденшелы не заданы — push-уведомления отключены.` — не найден ключ;
  проверь Шаг 3.
- `FCM: ошибка отправки push: ...` — Firebase ответил ошибкой (частая причина на iOS —
  не загружен APNs-ключ, см. Шаг 4.3).

---

## Как это устроено в коде

| Файл | Что делает |
|---|---|
| `lib/services/notification_service.dart` | Просит разрешение, получает FCM-токен, показывает уведомление, когда приложение открыто, обрабатывает нажатие |
| `lib/main.dart` | Инициализирует Firebase при запуске, отслеживает свёрнуто ли приложение |
| `lib/services/plant_data_service.dart` | Привязывает токен к аккаунту при входе и отвязывает при выходе |
| `lib/screens/home_screen.dart` | Открывает нужный чат/канал при нажатии на уведомление |
| `android/app/src/main/AndroidManifest.xml` | Разрешение `POST_NOTIFICATIONS` + канал уведомлений |
| `android/settings.gradle.kts`, `android/app/build.gradle.kts` | Подключают плагин Google Services + desugaring |
| `ios/Runner/AppDelegate.swift` | Делегат уведомлений (UIScene) + регистрация APNs |
| `ios/Runner/Runner.entitlements` | `aps-environment` — включает APNs |
| `ios/Runner/Info.plist` | Background mode `remote-notification` |
| `backend/push.js` | Отправка push через Firebase Admin SDK (сообщения и посты каналов) |
| `backend/server.js` | Роут `/api/push/register`, отправка при новом сообщении и новом посте |
| `backend/prisma/schema.prisma` | Таблица `push_tokens` — хранит устройства пользователей |

Логика: когда приходит новое сообщение или публикуется пост в канале, сервер находит
получателей (участников чата или подписчиков канала), кроме автора, берёт их
FCM-токены и шлёт уведомление. Если приложение у получателя открыто — покажет
всплывающее уведомление; если свёрнуто или закрыто — системное уведомление
(на Android от Android, на iPhone — от Apple через APNs).
