const card = document.getElementById('winery-card');
const badge = document.getElementById('card-badge');
const cardId = document.getElementById('card-id');
const cardTitle = document.getElementById('card-title');
const cardSubtitle = document.getElementById('card-subtitle');
const cardRows = document.getElementById('card-rows');

window.addEventListener('message', (event) => {
    const data = event.data || {};
    if (data.action === 'hide') {
        card.classList.add('hidden');
        return;
    }

    if (data.action === 'show') {
        card.classList.remove('hidden');

        const isStation = data.kind === 'station';
        badge.textContent = isStation ? 'STANICE' : 'KEŘ';
        badge.className = isStation ? 'badge station' : 'badge';

        cardId.textContent = data.id ? `#${data.id}` : '';
        cardTitle.textContent = data.title || 'Vinařství';
        cardSubtitle.textContent = data.subtitle || '';

        if (typeof data.x === 'number' && typeof data.y === 'number') {
            card.style.left = `${(data.x * 100).toFixed(2)}%`;
            card.style.top = `${(data.y * 100).toFixed(2)}%`;
            card.style.transform = 'translate(-50%, -100%)';
        }

        cardRows.innerHTML = '';
        if (Array.isArray(data.rows)) {
            for (const row of data.rows) {
                const el = document.createElement('div');
                el.className = 'info-row';

                const lbl = document.createElement('span');
                lbl.className = 'info-label';
                lbl.textContent = row.label || '';

                const val = document.createElement('span');
                val.className = `info-value ${row.statusClass || ''}`;
                val.textContent = row.value || '';

                el.appendChild(lbl);
                el.appendChild(val);
                cardRows.appendChild(el);
            }
        }
    }
});