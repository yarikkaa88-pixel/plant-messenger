const test = require('node:test');
const assert = require('node:assert');
const { NICKNAME_MAX, TAG_MIN, TAG_MAX, checkNickname, checkTag } = require('../user_rules');

test('ник в 40 символов проходит, 41 — уже нет', () => {
  assert.equal(NICKNAME_MAX, 40);
  assert.equal(checkNickname('a'.repeat(40)).ok, true);
  assert.deepEqual(checkNickname('a'.repeat(41)), { ok: false, error: 'nickname_too_long' });
});

test('ник обрезается и схлопывается: лишние пробелы не считаются', () => {
  assert.equal(checkNickname('  Иван   Петров  ').value, 'Иван Петров');
  assert.equal(checkNickname(' ').ok, false);
  assert.equal(checkNickname(undefined).error, 'empty_nickname');
});

test('ник из 40 символов с пробелами по краям проходит', () => {
  assert.equal(checkNickname(`  ${'я'.repeat(40)}  `).ok, true);
});

test('тег от 3 до 10 символов', () => {
  assert.equal(TAG_MIN, 3);
  assert.equal(TAG_MAX, 10);
  assert.equal(checkTag('abc').ok, true);
  assert.equal(checkTag('a'.repeat(10)).ok, true);
  assert.equal(checkTag('ab').error, 'tag_too_short');
  assert.equal(checkTag('a'.repeat(11)).error, 'tag_too_long');
});

test('тег приводится к нижнему регистру и не терпит посторонних символов', () => {
  assert.equal(checkTag('  AnnA  ').value, 'anna');
  assert.equal(checkTag('анна').error, 'invalid_tag');
  assert.equal(checkTag('an na').error, 'invalid_tag');
  assert.equal(checkTag('anna!').error, 'invalid_tag');
  assert.equal(checkTag('').error, 'invalid_tag');
});
