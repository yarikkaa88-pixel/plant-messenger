FROM node:20-alpine

RUN apk add --no-cache openssl

WORKDIR /app/backend

COPY backend/package*.json ./
COPY backend/prisma/ ./prisma/

RUN npm install
RUN DATABASE_URL="postgresql://dummy:dummy@localhost:5432/dummy" npx prisma generate

COPY backend/ .

EXPOSE 3000

# Apply committed migrations on every deploy, then start the API.
CMD ["sh", "-c", "npx prisma migrate deploy && node server.js"]
