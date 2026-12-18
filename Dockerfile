# Веб-версия собирается из того же кода, что и мобильная, поэтому интерфейс
# совпадает один в один. Сборка идёт отдельным этапом, а в рантайм-образ
# попадает только готовый build/web.
FROM debian:bookworm-slim AS web

RUN apt-get update \
 && apt-get install -y --no-install-recommends curl ca-certificates git unzip xz-utils \
 && rm -rf /var/lib/apt/lists/*

# Та же версия, что в CI: веб-сборка и мобильная не должны расходиться.
ARG FLUTTER_VERSION=3.50.3
RUN curl -fsSL -o /tmp/flutter.tar.xz \
      "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
 && tar -xJf /tmp/flutter.tar.xz -C /opt \
 && rm /tmp/flutter.tar.xz \
 && git config --global --add safe.directory /opt/flutter

ENV PATH=/opt/flutter/bin:$PATH

WORKDIR /src
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get
COPY lib ./lib
COPY web ./web
COPY app_icon.png default_avatar.png ./
RUN flutter build web --release --base-href /app/ --pwa-strategy=none \
 && rm -f build/web/flutter_service_worker.js

FROM node:20-alpine

RUN apk add --no-cache openssl

WORKDIR /app/backend

COPY backend/package*.json ./
COPY backend/prisma/ ./prisma/

RUN npm install
RUN DATABASE_URL="postgresql://dummy:dummy@localhost:5432/dummy" npx prisma generate

COPY backend/ .
COPY --from=web /src/build/web ./public/app

EXPOSE 3000

# Миграции выполняет сам сервер при старте и повторяет их, если база недоступна:
# падение migrate не должно превращаться в отказ всего сервиса.
CMD ["node", "server.js"]
