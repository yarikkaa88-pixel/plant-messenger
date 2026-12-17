/// Ограничения на имя и тег. Живут в одном месте, потому что проверяют их
/// двое: сервер (единственный источник правды) и клиент (счётчик и подсказки).
const NICKNAME_MAX = 40;
const TAG_MIN = 3;
const TAG_MAX = 10;
const TAG_PATTERN = /^[a-z0-9]+$/;

/// Схлопывает пробелы: «  Иван   Петров » → «Иван Петров». Иначе ник из одних
/// пробелов проходил проверку на пустоту.
function normalizeNickname(raw) {
  return String(raw ?? '').replace(/\s+/g, ' ').trim();
}

/// Возвращает { ok: true, value } либо { ok: false, error } — код ошибки
/// уходит клиенту как есть, чтобы приложение показало свой текст.
function checkNickname(raw) {
  const value = normalizeNickname(raw);
  if (!value) return { ok: false, error: 'empty_nickname' };
  if (value.length > NICKNAME_MAX) return { ok: false, error: 'nickname_too_long' };
  return { ok: true, value };
}

function checkTag(raw) {
  const value = String(raw ?? '').trim().toLowerCase();
  if (!TAG_PATTERN.test(value)) return { ok: false, error: 'invalid_tag' };
  if (value.length < TAG_MIN) return { ok: false, error: 'tag_too_short' };
  if (value.length > TAG_MAX) return { ok: false, error: 'tag_too_long' };
  return { ok: true, value };
}

module.exports = { NICKNAME_MAX, TAG_MIN, TAG_MAX, normalizeNickname, checkNickname, checkTag };
