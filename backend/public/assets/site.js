const $ = (id) => document.getElementById(id);

const PLATFORM_LABEL = { android: 'Android', ios: 'iOS' };

function formatSize(bytes) {
  if (!bytes) return '—';
  const mb = bytes / (1024 * 1024);
  return mb >= 1 ? `${mb.toFixed(1)} МБ` : `${Math.max(1, Math.round(bytes / 1024))} КБ`;
}

function formatDate(value) {
  if (!value) return '—';
  const date = new Date(value);
  return date.toLocaleDateString('ru-RU', { day: '2-digit', month: 'short', year: 'numeric' });
}

function showToast(message, isError = false) {
  const toast = $('toast');
  if (!toast) return;
  toast.textContent = message;
  toast.classList.toggle('error', isError);
  toast.classList.add('show');
  clearTimeout(showToast.timer);
  showToast.timer = setTimeout(() => toast.classList.remove('show'), 3200);
}

function renderBanner(config) {
  const slot = $('banner-slot');
  slot.innerHTML = '';

  if (config.maintenance) {
    const node = document.createElement('div');
    node.className = 'notice warn';
    node.innerHTML = `<span data-icon="tools"></span><span>${escapeHtml(config.maintenanceMessage || 'Приложение временно недоступно.')}</span>`;
    slot.appendChild(node);
  }
  if (config.announcement?.enabled && config.announcement.text) {
    const node = document.createElement('div');
    node.className = 'notice';
    node.innerHTML = `<span data-icon="megaphone"></span><span>${escapeHtml(config.announcement.text)}</span>`;
    slot.appendChild(node);
  }
}

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (ch) => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;',
  })[ch]);
}

function renderChips(config) {
  const chips = $('version-chips');
  chips.innerHTML = '';
  const android = config.latest?.android;
  const ios = config.latest?.ios;
  const items = [];
  if (android) items.push(`Android ${android.version}`);
  if (ios) items.push(`iOS ${ios.version}`);
  if (!items.length) items.push('Сборки ещё не загружены');
  items.push('Бесплатно');
  for (const text of items) {
    const chip = document.createElement('span');
    chip.className = text.startsWith('Сборки') ? 'chip muted' : 'chip';
    chip.textContent = text;
    chips.appendChild(chip);
  }
}

function renderDownload(config) {
  for (const platform of ['android', 'ios']) {
    const release = config.latest?.[platform];
    const meta = $(`${platform}-meta`);
    const button = $(`${platform}-btn`);
    if (!release) {
      meta.textContent = 'Пока нет загруженной сборки';
      button.setAttribute('aria-disabled', 'true');
      button.classList.add('muted');
      button.removeAttribute('href');
      continue;
    }
    meta.textContent = `Версия ${release.version} · ${formatSize(release.sizeBytes)} · ${formatDate(release.createdAt)}`;
    button.href = release.url;
  }
}

function renderWhatsNew(config) {
  const release = config.latest?.android || config.latest?.ios;
  const body = $('whatsnew-body');
  const sub = $('whatsnew-sub');
  if (!release) {
    sub.textContent = 'Последняя сборка';
    body.textContent = 'Как только появится новая сборка, здесь будет список изменений.';
    return;
  }
  sub.textContent = `${PLATFORM_LABEL[release.platform] || release.platform} · ${release.version} · ${formatDate(release.createdAt)}`;
  body.textContent = release.notes || 'Список изменений не заполнен.';
  body.style.whiteSpace = 'pre-line';
}

async function loadReleases() {
  const body = $('versions-body');
  try {
    const response = await fetch('/api/app/releases');
    const data = await response.json();
    const rows = data.releases || [];
    if (!rows.length) {
      body.innerHTML = '<tr><td colspan="5" class="muted">Сборок пока нет.</td></tr>';
      return;
    }
    body.innerHTML = rows
      .map(
        (release) => `<tr>
          <td><span class="badge">${PLATFORM_LABEL[release.platform] || escapeHtml(release.platform)}</span></td>
          <td><strong>${escapeHtml(release.version)}</strong> <span class="muted">(${release.build})</span></td>
          <td>${formatSize(release.sizeBytes)}</td>
          <td>${formatDate(release.createdAt)}</td>
          <td>${release.downloads || 0}</td>
        </tr>`
      )
      .join('');
  } catch {
    body.innerHTML = '<tr><td colspan="5" class="muted">Не удалось загрузить список сборок.</td></tr>';
  }
}

function renderSites(sites) {
  const section = $('sites');
  const body = $('sites-body');
  if (!sites?.length) {
    section.hidden = true;
    return;
  }
  section.hidden = false;
  body.innerHTML = sites
    .map(
      (site) => `<div class="dl-row">
        <div class="icon" data-icon="link"></div>
        <div class="meta">
          <strong>${escapeHtml(site.name)}</strong>
          <span>${escapeHtml(site.description || site.url)}</span>
        </div>
        <a class="btn btn-ghost btn-sm" href="${escapeHtml(site.url)}" target="_blank" rel="noopener">Открыть</a>
      </div>`
    )
    .join('');
}

async function loadConfig() {
  try {
    const response = await fetch('/api/app/config');
    const config = await response.json();
    renderBanner(config);
    renderChips(config);
    renderDownload(config);
    renderWhatsNew(config);
    renderSites(config.sites);
  } catch {
    showToast('Сервер недоступен, попробуй позже', true);
  }
}

/* ── Скрытый вход: три клика по логотипу ───────────────── */
let logoClicks = 0;
let logoTimer = null;

function openLogin() {
  $('login-modal').classList.add('open');
  $('login-error').textContent = '';
  $('login-name').value = '';
  $('login-password').value = '';
  setTimeout(() => $('login-name').focus(), 50);
}

function closeLogin() {
  $('login-modal').classList.remove('open');
}

function setupHiddenLogin() {
  $('logo').addEventListener('click', () => {
    logoClicks += 1;
    clearTimeout(logoTimer);
    logoTimer = setTimeout(() => {
      logoClicks = 0;
    }, 1200);
    if (logoClicks >= 3) {
      logoClicks = 0;
      openLogin();
    }
  });

  $('login-modal').addEventListener('click', (event) => {
    if (event.target === $('login-modal')) closeLogin();
  });

  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape') closeLogin();
  });

  $('login-form').addEventListener('submit', async (event) => {
    event.preventDefault();
    const submit = $('login-submit');
    const error = $('login-error');
    submit.disabled = true;
    error.textContent = '';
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
        error.textContent =
          data.error === 'too_many_attempts'
            ? 'Слишком много попыток. Попробуй через 15 минут.'
            : 'Неверный логин или пароль';
        return;
      }
      if (data.token) sessionStorage.setItem('plant_admin_token', data.token);
      window.location.href = '/admin';
    } catch {
      error.textContent = 'Сервер недоступен';
    } finally {
      submit.disabled = false;
    }
  });
}

$('year').textContent = String(new Date().getFullYear());
window.hydrateIcons();
setupHiddenLogin();
loadConfig().then(() => window.hydrateIcons());
loadReleases();
