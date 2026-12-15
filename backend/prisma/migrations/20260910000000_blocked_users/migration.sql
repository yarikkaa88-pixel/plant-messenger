CREATE TABLE IF NOT EXISTS "blocked_users" (
  "blocker_id" TEXT NOT NULL,
  "blocked_id" TEXT NOT NULL,
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "blocked_users_pkey" PRIMARY KEY ("blocker_id", "blocked_id"),
  CONSTRAINT "blocked_users_blocker_fkey" FOREIGN KEY ("blocker_id") REFERENCES "users"("id") ON DELETE CASCADE,
  CONSTRAINT "blocked_users_blocked_fkey" FOREIGN KEY ("blocked_id") REFERENCES "users"("id") ON DELETE CASCADE
);
