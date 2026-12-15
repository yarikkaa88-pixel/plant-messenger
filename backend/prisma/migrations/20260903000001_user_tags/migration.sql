ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "tag" TEXT;
WITH normalized AS (
  SELECT "id", CASE WHEN lower(regexp_replace("nickname", '[^a-z0-9]', '', 'g')) = '' THEN 'user' || substr(md5("id"), 1, 8) ELSE lower(regexp_replace("nickname", '[^a-z0-9]', '', 'g')) END AS base
  FROM "users"
), ranked AS (
  SELECT "id", base, row_number() OVER (PARTITION BY base ORDER BY "id") AS n FROM normalized
)
UPDATE "users" u SET "tag" = CASE WHEN r.n = 1 THEN r.base ELSE r.base || r.n::text END FROM ranked r WHERE u."id" = r."id";
CREATE UNIQUE INDEX IF NOT EXISTS "users_tag_key" ON "users"("tag");
ALTER TABLE "users" ALTER COLUMN "tag" SET NOT NULL;
