window.CV = (function () {
  function foglio() { return document.querySelector('.foglio'); }
  function dim() {
    const f = foglio();
    const cs = getComputedStyle(f);
    const mt = parseFloat(cs.paddingTop), mb = parseFloat(cs.paddingBottom);
    return { W: +f.dataset.w, H: +f.dataset.h, mt: isNaN(mt) ? +f.dataset.my : mt, mb: isNaN(mb) ? +f.dataset.my : mb };
  }

  const T_MIN = 0.6, T_MAX = 1.2;
  function fattore(t) {
    const f = foglio();
    const k = t < 1 ? 1 - (1 - t) * 0.55 : 1 + (t - 1) * 0.5;
    f.style.setProperty('--ks', t.toFixed(4));
    f.style.setProperty('--k', k.toFixed(4));
  }

  function impagina() {
    const f = foglio();
    const voluto = +f.dataset.pagine || 0;
    fattore(1);
    let r = passo();
    let t = 1, rispettato = true;
    if (voluto > 0) {
      const sta = function (x) { fattore(x); return passo().pagine <= voluto; };
      if (r.pagine > voluto) {
        if (!sta(T_MIN)) { t = 1; rispettato = false; }
        else {
          let lo = T_MIN, hi = 1;
          for (let i = 0; i < 8; i++) { const m = (lo + hi) / 2; if (sta(m)) lo = m; else hi = m; }
          t = lo;
        }
      } else if (sta(T_MAX)) {
        t = T_MAX;
      } else {
        let lo = 1, hi = T_MAX;
        for (let i = 0; i < 7; i++) { const m = (lo + hi) / 2; if (sta(m)) lo = m; else hi = m; }
        t = lo;
      }
      t = Math.floor(t * 1000) / 1000;
      fattore(t);
      r = passo();
    }
    r.fattore = t;
    r.voluto = voluto;
    r.rispettato = rispettato;
    return r;
  }

  function adatta(n, contenitore) {
    n.style.fontSize = '';
    const cs = getComputedStyle(contenitore), r0 = contenitore.getBoundingClientRect();
    const sx = r0.left + parseFloat(cs.paddingLeft), dx = r0.right - parseFloat(cs.paddingRight);
    for (let k = 0; k < 4; k++) {
      const rg = document.createRange();
      rg.selectNodeContents(n);
      let a = Infinity, b = -Infinity;
      Array.prototype.forEach.call(rg.getClientRects(), function (r) { if (r.width > 0) { a = Math.min(a, r.left); b = Math.max(b, r.right); } });
      const fuori = Math.max(b - dx, sx - a);
      if (!(fuori > 0.5)) return;
      const fs = parseFloat(getComputedStyle(n).fontSize);
      n.style.fontSize = Math.max(fs * 0.5, fs * (b - a - fuori) / (b - a) - 0.2).toFixed(2) + 'px';
    }
  }

  function adattaTitoli() {
    const n = document.querySelector('.intestazione .nome');
    if (n) adatta(n, n.closest('.intestazione'));
    document.querySelectorAll('.titolo-sezione').forEach(function (t) {
      const c = t.closest('.colonna-principale, .colonna-laterale');
      if (c) adatta(t, c);
    });
  }

  function passo() {
    const f = foglio(), d = dim();
    f.querySelectorAll('.spinta, .confine').forEach(function (s) { s.remove(); });
    f.style.minHeight = '';
    adattaTitoli();
    const base = function () { return f.getBoundingClientRect().top; };
    const blocchi = Array.prototype.slice.call(f.querySelectorAll('[data-blocco]'));
    let spinte = 0;
    blocchi.forEach(function (b) {
      let fondo = b;
      if (b.dataset.blocco === 'titolo') {
        const sez = b.closest('section');
        const primo = sez && sez.querySelector('[data-blocco]:not([data-blocco="titolo"])');
        if (primo) fondo = primo;
      }
      const b0 = base();
      const top = b.getBoundingClientRect().top - b0;
      const bottom = fondo.getBoundingClientRect().bottom - b0;
      const p = Math.floor((top + 0.5) / d.H);
      const limite = (p + 1) * d.H - d.mb;
      if (bottom > limite + 0.5 && (bottom - top) <= d.H - d.mt - d.mb) {
        const obiettivo = (p + 1) * d.H + d.mt;
        const s = document.createElement('div');
        s.className = 'spinta';
        s.style.height = (obiettivo - top) + 'px';
        b.parentElement.insertBefore(s, b);
        const nuovo = b.getBoundingClientRect().top - base();
        s.style.height = ((obiettivo - top) + (obiettivo - nuovo)) + 'px';
        spinte++;
      }
    });
    const altezzaContenuto = f.scrollHeight;
    const pagine = Math.max(1, Math.ceil((altezzaContenuto - 1) / d.H));
    f.style.minHeight = (pagine * d.H) + 'px';
    for (let k = 1; k < pagine; k++) {
      const c = document.createElement('div');
      c.className = 'confine';
      c.style.top = (k * d.H) + 'px';
      f.appendChild(c);
    }
    return { pagine: pagine, altezza: pagine * d.H, spinte: spinte, blocchi: blocchi.length };
  }

  function verifica() {
    const f = foglio(), d = dim();
    const b0 = f.getBoundingClientRect().top;
    const guasti = [];
    f.querySelectorAll('[data-blocco]').forEach(function (b) {
      const r = b.getBoundingClientRect();
      const top = r.top - b0, bottom = r.bottom - b0;
      if (r.height === 0) return;
      const p = Math.floor((top + 0.5) / d.H);
      const limite = (p + 1) * d.H - d.mb;
      if (bottom > limite + 1) {
        guasti.push({ id: b.dataset.id || '', blocco: b.dataset.blocco, pagina: p + 1, top: top, bottom: bottom, limite: limite });
      }
    });
    return guasti;
  }

  function sostituisci(id, html) {
    const el = document.querySelector('[data-id="' + id + '"]');
    if (!el) return false;
    const t = document.createElement('template');
    t.innerHTML = html.trim();
    const nuovo = t.content.firstElementChild;
    if (el.classList.contains('selezionato')) nuovo.classList.add('selezionato');
    el.replaceWith(nuovo);
    return true;
  }

  function sfuma(id, ms) {
    const el = document.querySelector('[data-id="' + id + '"]');
    if (!el) return false;
    const h = el.getBoundingClientRect().height;
    el.style.overflow = 'hidden';
    el.style.maxHeight = h + 'px';
    el.getBoundingClientRect();
    el.style.transition = 'opacity ' + ms + 'ms ease-out, max-height ' + ms + 'ms ease-out, margin ' + ms + 'ms ease-out';
    el.style.opacity = '0';
    el.style.maxHeight = '0px';
    el.style.marginTop = '0px';
    el.style.marginBottom = '0px';
    return true;
  }

  function scorriA(id) {
    const el = document.querySelector('[data-id="' + id + '"]');
    if (!el) return;
    const r = el.getBoundingClientRect();
    if (r.top < 0 || r.bottom > window.innerHeight) el.scrollIntoView({ block: 'center', behavior: 'smooth' });
  }

  function evidenzia(id) {
    document.querySelectorAll('.selezionato').forEach(function (e) { e.classList.remove('selezionato'); });
    if (!id) return;
    const e = document.querySelector('[data-id="' + id + '"]');
    if (e) e.classList.add('selezionato');
  }

  function testoPagina() { return document.body.innerText; }

  function misure() {
    const f = foglio(), d = dim();
    const b0 = f.getBoundingClientRect().top;
    const fondo = function (sel) {
      let m = 0;
      f.querySelectorAll(sel).forEach(function (e) { const r = e.getBoundingClientRect(); if (r.height > 0) m = Math.max(m, r.bottom - b0); });
      return m;
    };
    const ultimo = fondo('[data-blocco]');
    const pagine = Math.max(1, Math.ceil((f.scrollHeight - 1) / d.H));
    const inizioUltima = (pagine - 1) * d.H;
    const riempimento = Math.max(0, Math.min(1, (ultimo - inizioUltima - d.mt) / (d.H - d.mt - d.mb)));
    const int = f.querySelector('.intestazione');
    const altInt = int ? int.getBoundingClientRect().height : 0;
    const foto = f.querySelector('.foto');
    const rf = foto ? foto.getBoundingClientRect() : null;
    const colonna = function (sel) {
      const c = f.querySelector(sel); if (!c) return 0;
      let top = Infinity, bot = 0;
      Array.prototype.forEach.call(c.children, function (e) { const r = e.getBoundingClientRect(); if (r.height > 0) { top = Math.min(top, r.top); bot = Math.max(bot, r.bottom); } });
      return bot > 0 ? bot - top : 0;
    };
    const fuori = [];
    const fr = f.getBoundingClientRect();
    f.querySelectorAll('[data-id]').forEach(function (e) {
      const r = e.getBoundingClientRect();
      if (r.width > 0 && (r.right > fr.right + 1 || e.scrollWidth > e.clientWidth + 2)) fuori.push(e.dataset.id);
    });
    let caratteri = 0;
    const p = f.querySelector('.colonna-principale .v-testo p, .colonna-principale ul.punti li');
    if (p) {
      const w = p.getBoundingClientRect().width;
      const fs = parseFloat(getComputedStyle(p).fontSize) || 10;
      caratteri = Math.round(w / (fs * 0.5));
    }
    const corpo = parseFloat(getComputedStyle(f).fontSize) || 10;
    const titoliNascosti = [];
    f.querySelectorAll('section[data-id]').forEach(function (s) {
      const h = s.querySelector(':scope > .titolo-sezione');
      if (h && h.getBoundingClientRect().height === 0) titoliNascosti.push(s.dataset.id);
    });
    return { pagine: pagine, riempimento: riempimento, altezzaPagina: d.H, intestazione: altInt,
             foto: rf ? [rf.width, rf.height] : null, principale: colonna('.colonna-principale'), laterale: colonna('.colonna-laterale'),
             fuori: fuori, caratteriRiga: caratteri, corpo: corpo, titoliNascosti: titoliNascosti };
  }

  return { impagina: impagina, verifica: verifica, sostituisci: sostituisci, sfuma: sfuma, scorriA: scorriA, evidenzia: evidenzia, testoPagina: testoPagina, misure: misure };
})();
