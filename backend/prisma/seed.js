const bcrypt = require('bcryptjs');
const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

const AVATAR_COLORS = [0x2d6b32, 0x3d8b48, 0x4a9b54, 0x1b521b, 0x2a6b32];

function colorForNickname(nickname) {
  let hash = 0;
  for (let i = 0; i < nickname.length; i++) {
    hash = nickname.charCodeAt(i) + ((hash << 5) - hash);
  }
  return AVATAR_COLORS[Math.abs(hash) % AVATAR_COLORS.length];
}

async function main() {
  // Пароли берём из переменных окружения — не храним учётки в исходниках.
  // Без этих переменных демо-пользователи не создаются.
  const demos = [
    { nickname: 'anna', tag: 'anna', phone: '+79001111111', password: process.env.DEMO_PASSWORD_ANNA },
    { nickname: 'maxim', tag: 'maxim', phone: '+79002222222', password: process.env.DEMO_PASSWORD_MAXIM },
    { nickname: 'elena', tag: 'elena', phone: '+79003333333', password: process.env.DEMO_PASSWORD_ELENA },
    { nickname: 'plant_team', tag: 'plantteam', phone: '+79004444444', password: process.env.DEMO_PASSWORD_TEAM },
  ].filter((d) => d.password);

  if (demos.length === 0) {
    console.log('Демо-пользователи не созданы: не заданы DEMO_PASSWORD_* в .env');
    return;
  }

  for (const d of demos) {
    await prisma.user.upsert({
      where: { nickname: d.nickname },
      create: {
        nickname: d.nickname,
        tag: d.tag,
        phone: d.phone,
        passwordHash: bcrypt.hashSync(d.password, 10),
        avatarColor: colorForNickname(d.nickname),
      },
      update: {},
    });
  }
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
