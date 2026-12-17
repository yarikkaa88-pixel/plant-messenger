/// Удаление аккаунта. Каскад в схеме уже убирает сообщения, участия в чатах,
/// каналы, подписки и токены; здесь остаётся то, что каскад не решает: личные
/// чаты, которые после ухода человека остались без собеседника.

/// Личный чат — не больше двух участников. Такие чаты удаляем целиком, иначе
/// у второго человека остаётся безымянная переписка с самим собой.
function directChatIds(memberships) {
  return memberships.filter((m) => m.participantIds.length <= 2).map((m) => m.chatId);
}

async function deleteAccount({ db, io, userId }) {
  const rows = await db.chatParticipant.findMany({
    where: { userId },
    select: { chatId: true, chat: { select: { participants: { select: { userId: true } } } } },
  });
  const memberships = rows.map((row) => ({
    chatId: row.chatId,
    participantIds: row.chat.participants.map((p) => p.userId),
  }));
  const doomed = directChatIds(memberships);

  await db.$transaction([
    db.chat.deleteMany({ where: { id: { in: doomed } } }),
    db.user.delete({ where: { id: userId } }),
  ]);

  for (const chatId of doomed) {
    io?.to(`chat:${chatId}`).emit('chat:deleted', { chatId });
  }
  io?.to(`user:${userId}`).disconnectSockets(true);
  return { deletedChats: doomed };
}

module.exports = { directChatIds, deleteAccount };
