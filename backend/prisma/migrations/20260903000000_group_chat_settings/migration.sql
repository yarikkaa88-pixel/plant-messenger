ALTER TABLE "chats" ADD COLUMN IF NOT EXISTS "name" TEXT;
ALTER TABLE "chats" ADD COLUMN IF NOT EXISTS "owner_id" TEXT;
ALTER TABLE "chats" ADD COLUMN IF NOT EXISTS "avatar_path" TEXT;
CREATE TABLE IF NOT EXISTS "chat_admins" ("chat_id" TEXT NOT NULL, "user_id" TEXT NOT NULL, CONSTRAINT "chat_admins_pkey" PRIMARY KEY ("chat_id", "user_id"), CONSTRAINT "chat_admins_chat_fkey" FOREIGN KEY ("chat_id") REFERENCES "chats"("id") ON DELETE CASCADE, CONSTRAINT "chat_admins_user_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE);
