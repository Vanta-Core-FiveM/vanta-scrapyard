// vanta-scrapyard page: shows the wanted list the server sent. Read only; every name is put in as text.
(() => {
    const IN_GAME = typeof GetParentResourceName === 'function';
    const $ = (id) => document.getElementById(id);
    const post = (name, data) => IN_GAME
        ? fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) }).then((r) => r.json()).catch(() => ({}))
        : Promise.resolve(console.log('[preview]', name, data));

    $('boardIcon').innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M5 17h14M6 17l1.5-5h9L18 17"/><circle cx="8" cy="18" r="1.5"/><circle cx="16" cy="18" r="1.5"/><path d="M9 8l3-4 3 4"/></svg>';

    let vehicles = [];

    function render() {
        const q = $('boardSearch').value.trim().toLowerCase();
        const list = $('boardList');
        list.textContent = '';
        const shown = vehicles.filter((v) => !q || v.toLowerCase().includes(q));
        for (const name of shown) {
            const li = document.createElement('li');
            li.textContent = name;
            li.title = name;
            list.appendChild(li);
        }
        if (!shown.length) {
            const li = document.createElement('li');
            li.className = 'is-empty';
            li.textContent = 'Nothing here';
            list.appendChild(li);
        }
        $('boardCount').textContent = String(vehicles.length);
    }

    function open(d) {
        vehicles = Array.isArray(d.vehicles) ? d.vehicles.filter((v) => typeof v === 'string').map((v) => v.slice(0, 60)) : [];
        if (typeof d.title === 'string') $('boardTitle').textContent = d.title;
        if (typeof d.subtitle === 'string') $('boardSub').textContent = d.subtitle;
        $('boardSearch').value = '';
        render();
        $('board').classList.remove('is-hidden');
        $('boardSearch').focus();
    }

    function close() {
        if ($('board').classList.contains('is-hidden')) return;
        $('board').classList.add('is-hidden');
        post('close');
    }

    $('boardSearch').addEventListener('input', render);
    $('boardClose').addEventListener('click', close);
    window.addEventListener('keydown', (e) => { if (e.key === 'Escape') close(); });
    window.addEventListener('message', (e) => {
        const d = e.data || {};
        if (d.action === 'list') open(d);
    });

    if (IN_GAME) {
        post('vantaAccent').then((d) => { if (d && /^#[0-9a-f]{3,8}$/i.test(d.accent || '')) document.documentElement.style.setProperty('--v-accent', d.accent); });
    } else {
        // Browser preview with sample data
        document.body.style.background = 'radial-gradient(ellipse at 60% 40%, #64748b, #1e293b 60%, #0f172a)';
        open({ vehicles: ['Obey 9F', 'Bravado Banshee', 'Albany Alpha', 'Gallivanter Baller', 'Bravado Bison', 'Enus Huntley S', 'Ocelot F620', 'Declasse Asea', 'Lampadati Pigalle', 'Vapid Bullet', '<b>not bold</b>'] });
    }
})();
