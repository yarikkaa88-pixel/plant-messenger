const test = require('node:test');
const assert = require('node:assert');
const { directChatIds } = require('../accounts');

const membership = (chatId, ...participantIds) => ({ chatId, participantIds });

test('личная переписка уходит вместе с аккаунтом', () => {
  assert.deepEqual(directChatIds([membership('direct', 'me', 'other')]), ['direct']);
});

test('группы остаются: из них просто выходит один участник', () => {
  assert.deepEqual(directChatIds([membership('group', 'me', 'a', 'b')]), []);
});

test('переписка с самим собой не остаётся сиротой', () => {
  assert.deepEqual(directChatIds([membership('self', 'me')]), ['self']);
});

test('смешанный список: удаляются только личные чаты', () => {
  const ids = directChatIds([
    membership('g1', 'me', 'a', 'b'),
    membership('d1', 'me', 'a'),
    membership('d2', 'me', 'b'),
  ]);
  assert.deepEqual(ids, ['d1', 'd2']);
});

test('без чатов ничего не удаляется', () => {
  assert.deepEqual(directChatIds([]), []);
});
