const test = require('node:test');
const assert = require('node:assert');
const { isDirectChat } = require('../chat_rules');

const chat = (...userIds) => ({ id: 'c', participants: userIds.map((userId) => ({ userId })) });

test('переписка двух людей — личный чат', () => {
  assert.equal(isDirectChat(chat('me', 'other')), true);
});

test('группа с общим участником не считается личной перепиской', () => {
  assert.equal(isDirectChat(chat('me', 'other', 'third')), false);
});

test('чат без участников не считается личным', () => {
  assert.equal(isDirectChat({ id: 'c' }), false);
  assert.equal(isDirectChat({ id: 'c', participants: [] }), false);
  assert.equal(isDirectChat(undefined), false);
});

test('из списка кандидатов выбирается именно личный чат', () => {
  const candidates = [chat('me', 'other', 'third'), chat('me', 'other')];
  const picked = candidates.find(isDirectChat);
  assert.equal(picked.participants.length, 2);
});

test('если личного чата нет, выбор пустой — сервер создаст новый', () => {
  const candidates = [chat('me', 'other', 'third')];
  assert.equal(candidates.find(isDirectChat), undefined);
});
