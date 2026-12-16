/* Набор иконок интерфейса. Инлайн-SVG вместо эмодзи: они одинаково
   выглядят на всех платформах и не зависят от шрифтов системы. */
(function () {
  const svg = (body, size = 20) =>
    `<svg viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

  window.PLANT_ICONS = {
    leaf: `<svg viewBox="0 0 24 24" width="20" height="20" fill="currentColor" aria-hidden="true"><path d="M20 4c0 8-4.6 13-10.4 13-2 0-3.4-.6-4.4-1.6C7.6 10 12.6 6 20 4Z" opacity=".95"/><path d="M4 21c.4-4.3 2.2-7.6 5.6-10" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>`,
    planet: `<svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true"><g transform="rotate(-20 12 12)"><path d="M1.9 12a10.1 3.5 0 0 1 20.2 0" fill="none" stroke="#FFFFFF" stroke-opacity=".55" stroke-width="1.7" stroke-linecap="round"/><circle cx="12" cy="12" r="6.3" fill="#C6F2A2"/><circle cx="9.9" cy="9.9" r="2.6" fill="#FFFFFF" fill-opacity=".45"/><path d="M1.9 12a10.1 3.5 0 0 0 20.2 0" fill="none" stroke="#FFFFFF" stroke-width="1.9" stroke-linecap="round"/></g></svg>`,
    android: svg('<path d="M7 9h10v7a2 2 0 0 1-2 2H9a2 2 0 0 1-2-2V9Z"/><path d="M7 9a5 5 0 0 1 10 0"/><path d="M8 5 6.6 3.4M16 5l1.4-1.6M10.5 7h.01M13.5 7h.01"/>'),
    apple: svg('<path d="M16.2 12.7c0-2 1.6-2.9 1.7-3-1-1.4-2.4-1.6-2.9-1.6-1.2-.1-2.3.7-2.9.7-.6 0-1.5-.7-2.5-.7-1.3 0-2.5.8-3.2 2-1.4 2.4-.4 5.9 1 7.8.7 1 1.5 2 2.5 2 1 0 1.4-.6 2.6-.6 1.2 0 1.5.6 2.6.6 1.1 0 1.8-1 2.5-2 .5-.7.8-1.4 1-1.9-2.4-.9-2.4-3.3-2.4-3.3Z"/><path d="M14.4 6.4c.5-.6.9-1.5.8-2.4-.8.1-1.7.6-2.3 1.2-.5.5-.9 1.4-.8 2.3.9.1 1.8-.5 2.3-1.1Z"/>'),
    link: svg('<path d="M10.5 13.5a3.5 3.5 0 0 0 5 0l2.5-2.5a3.5 3.5 0 0 0-5-5L11.8 7"/><path d="M13.5 10.5a3.5 3.5 0 0 0-5 0L6 13a3.5 3.5 0 0 0 5 5l1.2-1.2"/>'),
    megaphone: svg('<path d="M4 10v4h3l6 4V6L7 10H4Z"/><path d="M17 9.5a4 4 0 0 1 0 5"/>'),
    tools: svg('<path d="M14.5 6.5a3.5 3.5 0 0 1 4.6 4.6l-8 8L6 20l.9-5.1 8-8Z"/><path d="M5 5l3 3"/>'),
    chart: svg('<path d="M4 20V9M10 20V4M16 20v-7M22 20H2"/>'),
    users: svg('<circle cx="9" cy="8" r="3.2"/><path d="M3 20c0-3.3 2.7-5.5 6-5.5s6 2.2 6 5.5"/><path d="M16 5.2a3 3 0 0 1 0 5.6M17.5 20c0-2.2-.7-3.9-2-5"/>'),
    gear: svg('<path d="M4 7h9M19 7h1M4 17h1M11 17h9"/><circle cx="16" cy="7" r="2.2"/><circle cx="8" cy="17" r="2.2"/>'),
    box: svg('<path d="M12 3 3.5 7.5v9L12 21l8.5-4.5v-9L12 3Z"/><path d="M3.5 7.5 12 12l8.5-4.5M12 12v9"/>'),
    logout: svg('<path d="M15 4h3a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-3"/><path d="M10 8l-4 4 4 4M6 12h9"/>'),
  };

  window.hydrateIcons = function hydrateIcons(root = document) {
    root.querySelectorAll('[data-icon]').forEach((node) => {
      const icon = window.PLANT_ICONS[node.dataset.icon];
      if (icon) node.innerHTML = icon;
    });
  };
})();
