DELETE FROM "post_reactions"
WHERE "user_id" IN (SELECT "id" FROM "users" WHERE "nickname" = 'plantcoin_bot');

DELETE FROM "post_comments"
WHERE "user_id" IN (SELECT "id" FROM "users" WHERE "nickname" = 'plantcoin_bot');

DELETE FROM "channel_admins"
WHERE "user_id" IN (SELECT "id" FROM "users" WHERE "nickname" = 'plantcoin_bot');

DELETE FROM "channel_bans"
WHERE "user_id" IN (SELECT "id" FROM "users" WHERE "nickname" = 'plantcoin_bot');

DELETE FROM "channel_subscribers"
WHERE "user_id" IN (SELECT "id" FROM "users" WHERE "nickname" = 'plantcoin_bot');

DELETE FROM "messages"
WHERE "sender_id" IN (SELECT "id" FROM "users" WHERE "nickname" = 'plantcoin_bot');

DELETE FROM "chat_participants"
WHERE "user_id" IN (SELECT "id" FROM "users" WHERE "nickname" = 'plantcoin_bot');

DELETE FROM "users" WHERE "nickname" = 'plantcoin_bot';
