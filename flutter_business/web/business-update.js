// Keeps an open dashboard on the latest published version.
// The deploy stamps each build into <meta name="alin-business-build">. When a
// newer build is published, a tab coming back after a minute or more reloads
// itself; an open tab shows a bar with a reload button.
(function () {
  var meta = document.querySelector('meta[name="alin-business-build"]');
  var current = meta && meta.content;
  if (!current || !window.fetch) return;

  var newer = null;
  var checking = null;
  var hiddenAt = 0;

  function check() {
    if (checking) return checking;
    checking = fetch('./index.html?update-check=' + Date.now(), {
      cache: 'no-store',
      credentials: 'same-origin'
    })
      .then(function (response) { return response.ok ? response.text() : ''; })
      .then(function (html) {
        var match = html.match(/name="alin-business-build" content="([^"]+)"/);
        if (match && match[1] && match[1] !== current) newer = match[1];
        return newer;
      })
      .catch(function () { return newer; })
      .then(function (value) { checking = null; return value; });
    return checking;
  }

  function showBar() {
    if (document.getElementById('alin-update-bar')) return;
    var bar = document.createElement('div');
    bar.id = 'alin-update-bar';
    bar.setAttribute('dir', 'rtl');
    bar.setAttribute('role', 'status');
    bar.style.cssText = [
      'position:fixed', 'top:0', 'left:0', 'right:0', 'z-index:2147483647',
      'display:flex', 'align-items:center', 'justify-content:space-between', 'gap:12px',
      'padding:calc(env(safe-area-inset-top) + 10px) 14px 10px',
      'background:#102B4E', 'color:#fff',
      'font:600 15px/1.4 system-ui,-apple-system,"Segoe UI",Tahoma,sans-serif',
      'box-shadow:0 4px 16px rgba(0,0,0,.2)'
    ].join(';');
    var text = document.createElement('span');
    text.textContent = 'نزلت نسخة جديدة من لوحة التحكم';
    var button = document.createElement('button');
    button.type = 'button';
    button.textContent = 'حدّث هسه';
    button.style.cssText = 'border:0;border-radius:10px;padding:8px 16px;background:#17B6AD;color:#fff;font:inherit;cursor:pointer';
    button.addEventListener('click', function () { location.reload(); });
    bar.appendChild(text);
    bar.appendChild(button);
    document.body.appendChild(bar);
  }

  document.addEventListener('visibilitychange', function () {
    if (document.hidden) {
      hiddenAt = Date.now();
      return;
    }
    var wasAway = hiddenAt && Date.now() - hiddenAt > 60000;
    check().then(function (value) {
      if (!value) return;
      if (wasAway) location.reload();
      else showBar();
    });
  });

  setTimeout(function () { check().then(function (v) { if (v) showBar(); }); }, 30000);
  setInterval(function () { check().then(function (v) { if (v) showBar(); }); }, 5 * 60 * 1000);
})();
