CREATE TABLE IF NOT EXISTS "calls" (
  "id" TEXT NOT NULL,
  "caller_id" TEXT NOT NULL,
  "callee_id" TEXT NOT NULL,
  "chat_id" TEXT,
  "kind" TEXT NOT NULL DEFAULT 'audio',
  "status" TEXT NOT NULL DEFAULT 'ringing',
  "started_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "answered_at" TIMESTAMP(3),
  "ended_at" TIMESTAMP(3),
  "duration_sec" INTEGER NOT NULL DEFAULT 0,
  CONSTRAINT "calls_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "calls_caller_id_fkey" FOREIGN KEY ("caller_id") REFERENCES "users"("id") ON DELETE CASCADE,
  CONSTRAINT "calls_callee_id_fkey" FOREIGN KEY ("callee_id") REFERENCES "users"("id") ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS "calls_caller_id_started_at_idx" ON "calls"("caller_id", "started_at");
CREATE INDEX IF NOT EXISTS "calls_callee_id_started_at_idx" ON "calls"("callee_id", "started_at");
