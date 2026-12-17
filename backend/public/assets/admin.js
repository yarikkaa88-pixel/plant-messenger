const $ = (id) => document.getElementById(id);

const state = {
  token: sessionStorage.getItem('plant_admin_token') || '',
  page: 1,
  limit: 25,
  query: '',
  config: null,
  users: [],
};

const PLATFORM_LABEL = { android: 'Android', ios: 'iOS' };

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (ch) => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;',
  })[ch]);
}

function showToast(message, isError = false) {
  const toast = $('toast');
  toast.textContent = message;
  toast.classList.toggle('error', isError);
  toast.classList.add('show');
  clearTimeout(showToast.timer);
  showToast.timer = setTimeout(() => toast.classList.remove('show'), 3000);
}

function formatSize(bytes) {
  if (!bytes) return '—';
  const mb = bytes / (1024 * 1024);
  return mb >= 1 ? `${mb.toFixed(1)} МБ` : `${Math.max(1, Math.round(bytes / 1024))} КБ`;
}

function formatDate(value) {
  if (!value) return '—';
  return new Date(value).toLocaleDateString('ru-RU', { day: '2-digit', month: 'short', year: 'numeric' });
}

async function api(path, options = {}) {
  const headers = Object.assign({}, options.headers || {});
  if (state.token) headers.Authorization = `Bearer ${state.token}`;
  if (options.body && !(options.body instanceof FormData)) {
    headers['Content-Type'] = 'application/json';
    options.body = JSON.stringify(options.body);
  }
  const response = await fetch(`/api/admin${path}`, { credentials: 'same-origin', ...options, headers });
  if (response.status === 401) {
    state.token = '';
    sessionStorage.removeItem('plant_admin_token');
    showLogin();
    throw new Error('unauthorized');
  }
  const data = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(data.error || 'request_failed');
  return data;
}

/* ── Вход ──────────────────────────────────────────────── */
function showLogin() {
  $('login-card').hidden = false;
  $('panel').hidden = true;
  $('admin-name').hidden = true;
  $('logout').hidden = true;
}

function showPanel(admin) {
  $('login-card').hidden = true;
  $('panel').hidden = false;
  $('admin-name').hidden = false;
  $('logout').hidden = false;
  $('admin-name').textContent = admin?.login ? `@${admin.login}` : 'админ';
  loadStats();
  loadUsers();
  loadConfig();
  loadSites();
  loadReleases();
}

$('login-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  $('login-error').textContent = '';
  $('login-submit').disabled = true;
  try {
    const response = await fetch('/api/admin/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      credentials: 'same-origin',
      body: JSON.stringify({
        login: $('login-name').value.trim(),
        password: $('login-password').value,
      }),
    });
    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      $('login-error').textContent =
        data.error === 'too_many_attempts' ? 'Слишком много попыток, подожди 15 минут' : 'Неверный логин или пароль';
      return;
    }
    state.token = data.token;
    sessionStorage.setItem('plant_admin_token', data.token);
    showPanel(data.admin);
  } catch {
    $('login-error').textContent = 'Сервер недоступен';
  } finally {
    $('login-submit').disabled = false;
  }
});

$('logout').addEventListener('click', async (event) => {
  event.preventDefault();
  await fetch('/api/admin/logout', { method: 'POST', credentials: 'same-origin' }).catch(() => {});
  state.token = '';
  sessionStorage.removeItem('plant_admin_token');
  showLogin();
});

/* ── Вкладки ───────────────────────────────────────────── */
document.querySelectorAll('.side button').forEach((button) => {
  button.addEventListener('click', () => {
    document.querySelectorAll('.side button').forEach((item) => item.classList.remove('active'));
    document.querySelectorAll('.tab').forEach((tab) => tab.classList.remove('active'));
    button.classList.add('active');
    $(`tab-${button.dataset.tab}`).classList.add('active');
    if (button.dataset.tab === 'stats') loadStats();
    if (button.dataset.tab === 'users') loadUsers();
  });
});

/* ── Статистика ────────────────────────────────────────── */
async function loadStats() {
  try {
    const data = await api('/stats');
    const cards = [
      ['Пользователи', data.users],
      ['Заблокированы', data.banned],
      ['Чаты', data.chats],
      ['Сообщения', data.messages],
      ['Каналы', data.channels],
      ['Посты', data.posts],
      ['Активны за сутки', data.activeSenders24h],
      ['Скачиваний', data.downloads],
    ];
    $('stats-grid').innerHTML = cards
      .map(([label, value]) => `<div class="stat"><b>${Number(value || 0).toLocaleString('ru-RU')}</b><span>${label}</span></div>`)
      .join('');

    $('stats-days').innerHTML = (data.messagesPerDay || data.daily || [])
      .map((row) => `<tr><td>${escapeHtml(row.day)}</td><td>${row.count}</td></tr>`)
      .join('') || '<tr><td colspan="2" class="muted">Нет данных</td></tr>';

    $('stats-coins').innerHTML = (data.topCoins || [])
      .map((row) => `<tr><td>${escapeHtml(row.nickname)}</td><td>${row.coins}</td></tr>`)
      .join('') || '<tr><td colspan="2" class="muted">Нет данных</td></tr>';

    renderPushStatus(data.push);
  } catch (error) {
    if (error.message !== 'unauthorized') showToast('Не удалось загрузить статистику', true);
  }
}

/// Состояние push: настроен ли сервер и сколько устройств подписано.
function renderPushStatus(push) {
  const node = $('push-status');
  if (!node) return;
  if (!push) {
    node.textContent = 'Статус недоступен';
    return;
  }
  if (!push.configured) {
    node.textContent = 'Сервер не отправляет push: не задан ключ сервисного аккаунта Firebase (FIREBASE_SERVICE_ACCOUNT).';
    return;
  }
  node.textContent = `Firebase подключён · устройств с push: ${push.tokens || 0}`;
}

async function sendPushTest() {
  const tag = $('push-tag').value.trim();
  if (!tag) {
    showToast('Укажи тег получателя', true);
    return;
  }
  try {
    const result = await api('/push/test', { method: 'POST', body: { tag } });
    if (!result.configured) {
      showToast('Push не настроен на сервере', true);
    } else if (!result.total) {
      showToast('У получателя нет зарегистрированных устройств', true);
    } else {
      showToast(`Отправлено: ${result.sent} из ${result.total}`);
    }
  } catch (error) {
    showToast(error.message === 'user_not_found' ? 'Пользователь не найден' : 'Не удалось отправить', true);
  }
}

/* ── Пользователи ──────────────────────────────────────── */
async function loadUsers() {
  try {
    const data = await api(
      `/users?query=${encodeURIComponent(state.query)}&page=${state.page}&limit=${state.limit}`
    );
    state.users = data.users || [];
    $('users-page').textContent = `Страница ${data.page} · всего ${data.total}`;
    $('users-body').innerHTML = state.users
      .map((user) => {
        const badges = [
          user.isBanned ? '<span class="badge banned">забанен</span>' : '',
          user.rank ? `<span class="badge rank">${escapeHtml(user.rank)}</span>` : '',
        ].join(' ');
        return `<tr>
          <td>
            <strong>${escapeHtml(user.nickname)}</strong> ${badges}
            <div class="muted" style="font-size: 12.5px">@${escapeHtml(user.tag)} · ${escapeHtml(user.phone || '')}</div>
          </td>
          <td>${user.coins}</td>
          <td>${user.isBanned ? `<span class="badge banned">бан</span>` : '<span class="badge">активен</span>'}</td>
          <td>
            <div class="row-actions">
              <button class="btn btn-ghost btn-sm" data-action="coins" data-id="${user.id}">+ монеты</button>
              <button class="btn btn-ghost btn-sm" data-action="rank" data-id="${user.id}">звание</button>
              <button class="btn ${user.isBanned ? 'btn-ghost' : 'btn-danger'} btn-sm" data-action="ban" data-id="${user.id}">
                ${user.isBanned ? 'разбанить' : 'забанить'}
              </button>
              <button class="btn btn-ghost btn-sm" data-action="delete" data-id="${user.id}" title="Удалить аккаунт навсегда">удалить</button>
            </div>
          </td>
        </tr>`;
      })
      .join('') || '<tr><td colspan="5" class="muted">Никого не нашли</td></tr>';
  } catch (error) {
    if (error.message !== 'unauthorized') showToast('Не удалось загрузить пользователей', true);
  }
}

$('users-body').addEventListener('click', async (event) => {
  const button = event.target.closest('button[data-action]');
  if (!button) return;
  const user = state.users.find((row) => row.id === button.dataset.id);
  if (!user) return;

  if (button.dataset.action === 'coins') {
    const raw = prompt(`Сколько PlantCoin начислить пользователю ${user.nickname}?\nМожно указать отрицательное число.`, '100');
    if (raw === null) return;
    const amount = Number(raw);
    if (!Number.isFinite(amount) || amount === 0) return showToast('Нужно число, не ноль', true);
    await api(`/users/${user.id}/coins`, { method: 'POST', body: { amount } });
    showToast(`Начислено ${amount} PlantCoin`);
    loadUsers();
  }

  if (button.dataset.action === 'rank') {
    const rank = prompt(`Звание для ${user.nickname} (пусто — убрать)`, user.rank || '');
    if (rank === null) return;
    await api(`/users/${user.id}/rank`, { method: 'POST', body: { rank } });
    showToast(rank ? `Звание: ${rank}` : 'Звание убрано');
    loadUsers();
  }

  if (button.dataset.action === 'delete') {
    const answer = prompt(
      `Удалить ${user.nickname} (@${user.tag}) навсегда?\n` +
        'Уйдут сообщения, личные чаты, каналы и подписки — вернуть нельзя.\n' +
        'Напишите УДАЛИТЬ, чтобы подтвердить.',
      ''
    );
    if (answer === null) return;
    if (answer.trim().toUpperCase() !== 'УДАЛИТЬ') return showToast('Удаление отменено', true);
    try {
      await api(`/users/${user.id}`, { method: 'DELETE' });
      showToast('Аккаунт удалён');
      loadUsers();
    } catch (error) {
      if (error.message !== 'unauthorized') showToast('Не удалось удалить аккаунт', true);
    }
    return;
  }

  if (button.dataset.action === 'ban') {
    try {
      if (!user.isBanned) {
        const reason = prompt(`Причина бана для ${user.nickname}`, 'Нарушение правил');
        if (reason === null) return;
        await api(`/users/${user.id}/ban`, { method: 'POST', body: { banned: true, reason } });
        showToast('Пользователь забанен и выкинут со всех устройств');
      } else {
        await api(`/users/${user.id}/ban`, { method: 'POST', body: { banned: false } });
        showToast('Пользователь разбанен');
      }
      loadUsers();
    } catch (error) {
      if (error.message !== 'unauthorized') showToast('Не удалось изменить бан', true);
    }
  }
});

$('user-search').addEventListener('click', () => {
  state.query = $('user-query').value.trim();
  state.page = 1;
  loadUsers();
});

$('user-query').addEventListener('keydown', (event) => {
  if (event.key === 'Enter') {
    event.preventDefault();
    $('user-search').click();
  }
});

$('users-prev').addEventListener('click', () => {
  if (state.page > 1) {
    state.page -= 1;
    loadUsers();
  }
});

$('users-next').addEventListener('click', () => {
  state.page += 1;
  loadUsers();
});

/* ── Настройки приложения ──────────────────────────────── */
function setToggle(button, value) {
  button.setAttribute('aria-pressed', value ? 'true' : 'false');
}

function toggleValue(button) {
  return button.getAttribute('aria-pressed') === 'true';
}

// Переключатель сохраняем сразу: иначе легко забыть про кнопку «Сохранить»
// и решить, что отключение приложения не работает.
['toggle-maintenance', 'toggle-force', 'toggle-announcement'].forEach((id) => {
  $(id).addEventListener('click', async () => {
    setToggle($(id), !toggleValue($(id)));
    await saveConfig();
  });
});

async function loadConfig() {
  try {
    const data = await api('/config');
    state.config = data.settings;
    setToggle($('toggle-maintenance'), data.settings.maintenance === '1');
    setToggle($('toggle-force'), data.settings.forceUpdate === '1');
    setToggle($('toggle-announcement'), data.settings.announcementEnabled === '1');
    $('maintenance-message').value = data.settings.maintenanceMessage || '';
    $('announcement-text').value = data.settings.announcement || '';
    $('min-android').value = data.settings.minVersionAndroid || '';
    $('min-ios').value = data.settings.minVersionIos || '';
  } catch (error) {
    if (error.message !== 'unauthorized') showToast('Не удалось загрузить настройки', true);
  }
}

async function saveConfig() {
  try {
    await api('/config', {
      method: 'PUT',
      body: {
        maintenance: toggleValue($('toggle-maintenance')),
        forceUpdate: toggleValue($('toggle-force')),
        announcementEnabled: toggleValue($('toggle-announcement')),
        maintenanceMessage: $('maintenance-message').value,
        announcement: $('announcement-text').value,
        minVersionAndroid: $('min-android').value.trim() || '1.0.0',
        minVersionIos: $('min-ios').value.trim() || '1.0.0',
      },
    });
    showToast(
      toggleValue($('toggle-maintenance'))
        ? 'Приложение отключено — все увидят экран обслуживания'
        : 'Настройки сохранены'
    );
  } catch {
    showToast('Не удалось сохранить', true);
  }
}

$('save-config').addEventListener('click', saveConfig);
$('push-test').addEventListener('click', sendPushTest);

/* ── Сайты ─────────────────────────────────────────────── */
async function loadSites() {
  try {
    const data = await api('/sites');
    $('sites-body').innerHTML = (data.sites || [])
      .map(
        (site) => `<tr>
          <td><strong>${escapeHtml(site.name)}</strong><div class="muted" style="font-size: 12.5px">${escapeHtml(site.description || '')}</div></td>
          <td><a href="${escapeHtml(site.url)}" target="_blank" rel="noopener">${escapeHtml(site.url)}</a></td>
          <td>${site.enabled ? '<span class="badge">включён</span>' : '<span class="badge muted">выключен</span>'}</td>
          <td>
            <div class="row-actions">
              <button class="btn btn-ghost btn-sm" data-site-toggle="${site.id}" data-enabled="${site.enabled}">
                ${site.enabled ? 'Выключить' : 'Включить'}
              </button>
              <button class="btn btn-danger btn-sm" data-site-delete="${site.id}">Удалить</button>
            </div>
          </td>
        </tr>`
      )
      .join('') || '<tr><td colspan="4" class="muted">Пока нет ссылок</td></tr>';
  } catch (error) {
    if (error.message !== 'unauthorized') showToast('Не удалось загрузить сайты', true);
  }
}

$('sites-body').addEventListener('click', async (event) => {
  const toggle = event.target.closest('button[data-site-toggle]');
  if (toggle) {
    await api(`/sites/${toggle.dataset.siteToggle}`, {
      method: 'PATCH',
      body: { enabled: toggle.dataset.enabled !== 'true' },
    });
    loadSites();
    return;
  }
  const remove = event.target.closest('button[data-site-delete]');
  if (remove) {
    await api(`/sites/${remove.dataset.siteDelete}`, { method: 'DELETE' });
    loadSites();
  }
});

$('add-site').addEventListener('click', async () => {
  const name = $('site-name').value.trim();
  const url = $('site-url').value.trim();
  if (!name || !url) return showToast('Нужны название и адрес', true);
  try {
    await api('/sites', { method: 'POST', body: { name, url, description: $('site-description').value.trim() } });
    $('site-name').value = '';
    $('site-url').value = '';
    $('site-description').value = '';
    showToast('Сайт добавлен');
    loadSites();
  } catch {
    showToast('Не удалось добавить сайт', true);
  }
});

/* ── Сборки ────────────────────────────────────────────── */
async function loadReleases() {
  try {
    const data = await api('/releases');
    $('releases-body').innerHTML = (data.releases || [])
      .map(
        (release) => `<tr>
          <td><span class="badge">${PLATFORM_LABEL[release.platform] || escapeHtml(release.platform)}</span></td>
          <td><strong>${escapeHtml(release.version)}</strong> <span class="muted">(${release.build})</span></td>
          <td>${formatSize(release.sizeBytes)}</td>
          <td>${release.downloads || 0}</td>
          <td>${release.isLatest ? '<span class="badge">актуальная</span>' : `<span class="badge muted">${formatDate(release.createdAt)}</span>`}</td>
          <td>
            <div class="row-actions">
              ${release.isLatest ? '' : `<button class="btn btn-ghost btn-sm" data-latest="${release.id}">Сделать актуальной</button>`}
              <button class="btn btn-danger btn-sm" data-delete="${release.id}">Удалить</button>
            </div>
          </td>
        </tr>`
      )
      .join('') || '<tr><td colspan="6" class="muted">Сборок пока нет</td></tr>';
  } catch (error) {
    if (error.message !== 'unauthorized') showToast('Не удалось загрузить сборки', true);
  }
}

$('releases-body').addEventListener('click', async (event) => {
  const latest = event.target.closest('button[data-latest]');
  if (latest) {
    await api(`/releases/${latest.dataset.latest}/latest`, { method: 'POST' });
    showToast('Сборка стала актуальной');
    loadReleases();
    return;
  }
  const remove = event.target.closest('button[data-delete]');
  if (remove) {
    if (!confirm('Удалить сборку?')) return;
    await api(`/releases/${remove.dataset.delete}`, { method: 'DELETE' });
    loadReleases();
  }
});

$('upload-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const file = $('upload-file').files[0];
  const link = $('upload-url').value.trim();
  if (!file && !link) return showToast('Выбери файл или укажи ссылку', true);

  const form = new FormData();
  form.append('platform', $('upload-platform').value);
  form.append('version', $('upload-version').value.trim());
  form.append('build', $('upload-build').value || '1');
  form.append('notes', $('upload-notes').value);
  if (file) form.append('file', file);
  if (!file && link) form.append('url', link);

  $('upload-submit').disabled = true;
  $('upload-error').textContent = '';
  $('upload-progress').textContent = 'Загрузка…';
  try {
    await api('/releases', { method: 'POST', body: form });
    $('upload-progress').textContent = '';
    $('upload-file').value = '';
    $('upload-url').value = '';
    $('upload-notes').value = '';
    showToast('Сборка загружена');
    loadReleases();
  } catch (error) {
    $('upload-progress').textContent = '';
    $('upload-error').textContent =
      error.message === 'empty_file' ? 'Нужен файл или ссылка' : 'Не удалось загрузить сборку';
  } finally {
    $('upload-submit').disabled = false;
  }
});

/* ── Старт ─────────────────────────────────────────────── */
window.hydrateIcons();

(async function start() {
  if (!state.token) return showLogin();
  try {
    const data = await api('/me');
    showPanel(data.admin);
  } catch {
    showLogin();
  }
})();
