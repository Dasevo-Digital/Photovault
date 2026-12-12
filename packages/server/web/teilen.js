'use strict';

// Die Seite einer Freigabe (Issue #106): Wer den Link hat, sieht genau die
// Aufnahmen darin – Bilder ohne Metadaten, Videos als H.264 –, und lädt
// Originale nur, wenn der Besitzer es erlaubt hat. Diese Seite spricht nur
// mit /api/v1/teilen/<link>, nie mit der übrigen Schnittstelle.

const $ = (id) => document.getElementById(id);
const el = (tag, klasse, text) => {
  const e = document.createElement(tag);
  if (klasse) e.className = klasse;
  if (text !== undefined) e.textContent = text;
  return e;
};
const link = location.pathname.split('/').filter(Boolean).pop() || '';
const basis = `/api/v1/teilen/${encodeURIComponent(link)}`;
const datei = (id, art, pruefen) => `${basis}/${encodeURIComponent(id)}/${art}${pruefen ? '?pruefen=1' : ''}`;
const datumZeit = new Intl.DateTimeFormat(GEBIET, { dateStyle: 'medium', timeStyle: 'short' });
const tagFormat = new Intl.DateTimeFormat(GEBIET, { dateStyle: 'long' });

let freigabe = null;
let offen = -1;
let lauf = 0;

function hinweis(text) {
  $('teilen-hinweis').textContent = text || '';
  $('teilen-hinweis').hidden = !text;
}

async function lade() {
  let r;
  try { r = await holen(basis, { credentials: 'same-origin' }); } catch (_) { hinweis(t('Keine Verbindung zum Server.')); return; }
  if (r.status === 404) { hinweis(t('Diese Freigabe gibt es nicht oder nicht mehr.')); return; }
  if (r.status === 401) { $('teilen-passwort').hidden = false; return; }
  if (!r.ok) { hinweis(t('Die Freigabe ließ sich nicht laden.')); return; }
  freigabe = await r.json();
  $('teilen-passwort').hidden = true;
  zeige();
}

function zeige() {
  const d = freigabe;
  document.title = d.titel;
  $('teilen-titel').textContent = d.titel;
  // Die Beschreibung des Albums (#542), wenn der Link eines teilt.
  $('teilen-beschreibung').hidden = !d.beschreibung;
  $('teilen-beschreibung').textContent = d.beschreibung || '';
  const n = d.aufnahmen.length;
  $('teilen-unterzeile').textContent = [
    n === 1 ? t('1 Aufnahme') : t('{n} Aufnahmen', { n }),
    d.ablauf ? t('Gültig bis {datum}', { datum: tagFormat.format(new Date(d.ablauf)) }) : null,
  ].filter(Boolean).join(' · ');
  const raster = $('teilen-raster');
  raster.replaceChildren();
  $('teilen-beitragen').hidden = !d.hochladen;
  if (!n) hinweis(d.hochladen ? t('Noch leer – lade die ersten Fotos hoch.') : t('Hier liegt nichts mehr.'));
  d.aufnahmen.forEach((a, i) => {
    const k = el('button', 'kachel');
    k.type = 'button';
    const img = el('img');
    img.alt = '';
    img.loading = 'lazy';
    img.decoding = 'async';
    img.src = datei(a.id, 'miniatur');
    k.append(img);
    if (a.art === 'video') k.append(el('span', 'marke', a.dauer != null ? `${videodauer(a.dauer)} ▶` : '▶'));
    k.addEventListener('click', () => oeffne(i));
    raster.append(k);
  });
}

$('teilen-passwort').addEventListener('submit', async (e) => {
  e.preventDefault();
  const passwort = e.target.passwort.value;
  $('teilen-fehler').textContent = '';
  let r;
  try {
    r = await holen(`${basis}/passwort`, {
      method: 'POST',
      credentials: 'same-origin',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ passwort }),
    });
  } catch (_) { $('teilen-fehler').textContent = t('Keine Verbindung zum Server.'); return; }
  if (r.status === 204) { e.target.passwort.value = ''; lade(); return; }
  $('teilen-fehler').textContent = r.status === 429
    ? t('Zu viele Versuche – bitte später noch einmal.')
    : t('Das Passwort stimmt nicht.');
});

// „m:ss“, ab einer Stunde „h:mm:ss“.
function videodauer(sekunden) {
  const g = Math.round(sekunden);
  const h = Math.floor(g / 3600), m = Math.floor((g % 3600) / 60), s = String(g % 60).padStart(2, '0');
  return h ? `${h}:${String(m).padStart(2, '0')}:${s}` : `${m}:${s}`;
}

// --- Beitragen (Issue #106) -------------------------------------------------
//
// Hat der Besitzer es erlaubt, laden Gäste eigene Fotos und Videos hoch.
// Sie gehen nicht sofort ins Album: Der Server prüft jede Datei
// abgeschottet, schreibt sie neu, und der Besitzer nimmt sie an.

const VON_MERKER = 'pv-teilen-von';
try { $('teilen-von').value = localStorage.getItem(VON_MERKER) || ''; } catch (_) { /* privat */ }
$('teilen-von').addEventListener('change', () => {
  try { localStorage.setItem(VON_MERKER, $('teilen-von').value.trim()); } catch (_) { /* privat */ }
});

// 503 heisst: gerade zu viele auf einmal (#426) – nach Retry-After noch
// einmal, eine Weile lang, statt die Datei aufzugeben.
async function schickeDatei(datei, zeile) {
  for (let versuch = 0; ; versuch++) {
    const { status, warten } = await schickeDateiEinmal(datei, zeile);
    if (status !== 503) return status;
    if (versuch >= 40) {
      zeile.stand.textContent = t('Hat nicht geklappt.');
      zeile.li.classList.add('fehler');
      zeile.balken.hidden = true;
      return status;
    }
    zeile.stand.textContent = t('wartet …');
    await new Promise((weiter) => setTimeout(weiter, Math.min(Math.max(warten, 2), 60) * 1000));
  }
}

function schickeDateiEinmal(datei, zeile) {
  return new Promise((fertig) => {
    const q = new URLSearchParams({ name: datei.name, geaendert: String(datei.lastModified || '') });
    const von = $('teilen-von').value.trim();
    if (von) q.set('von', von);
    const x = new XMLHttpRequest();
    x.open('POST', `${basis}/beitrag?${q}`);
    x.setRequestHeader('X-PV-Teilen', '1');
    x.upload.addEventListener('progress', (e) => {
      if (e.lengthComputable) zeile.balken.value = e.loaded / e.total;
    });
    x.addEventListener('load', () => {
      if (x.status === 503) {
        zeile.balken.value = 0;
        fertig({ status: 503, warten: Number(x.getResponseHeader('Retry-After')) || 5 });
        return;
      }
      const texte = {
        202: t('Hochgeladen – erscheint nach der Freigabe'),
        401: t('Bitte die Seite neu laden.'),
        413: t('Zu gross'),
        429: t('Zu viele Dateien – bitte später weiter.'),
        507: t('Kein Platz mehr auf dem Server.'),
      };
      zeile.stand.textContent = texte[x.status] || t('Hat nicht geklappt.');
      zeile.li.classList.add(x.status === 202 ? 'fertig' : 'fehler');
      zeile.balken.hidden = true;
      fertig({ status: x.status });
    });
    x.addEventListener('error', () => {
      zeile.stand.textContent = t('Keine Verbindung zum Server.');
      zeile.li.classList.add('fehler');
      zeile.balken.hidden = true;
      fertig({ status: 0 });
    });
    x.send(datei);
  });
}

$('teilen-dateien').addEventListener('change', async (e) => {
  const dateien = [...e.target.files];
  e.target.value = '';
  const zeilen = dateien.map((d) => {
    const li = el('li');
    const balken = el('progress');
    balken.max = 1;
    balken.value = 0;
    const stand = el('span', 'leise', t('wartet …'));
    li.append(el('span', 'name', d.name), balken, stand);
    $('teilen-uploads').prepend(li);
    return { li, balken, stand };
  });
  // Eine nach der anderen: Am Telefon über Mobilfunk teilen sich sonst
  // alle dieselbe Leitung, und keine wird fertig.
  for (let i = 0; i < dateien.length; i++) {
    zeilen[i].stand.textContent = '';
    const status = await schickeDatei(dateien[i], zeilen[i]);
    if (status === 429 || status === 507 || status === 401) {
      for (const z of zeilen.slice(i + 1)) z.stand.textContent = t('nicht gesendet');
      break;
    }
  }
});

// --- Betrachter ------------------------------------------------------------

function videoHinweis(text) {
  $('t-hinweis').textContent = text || '';
  $('t-hinweis').hidden = !text;
}

async function spieleVideo(a, meinLauf) {
  const video = $('t-video');
  videoHinweis(t('Das Video wird vorbereitet …'));
  for (let i = 0; i < 900 && meinLauf === lauf; i++) {
    let r;
    try { r = await holen(datei(a.id, 'video', true), { credentials: 'same-origin' }); } catch (_) { break; }
    if (r.status === 200) {
      if (meinLauf !== lauf) return;
      videoHinweis('');
      video.src = datei(a.id, 'video');
      video.play().catch(() => {});
      return;
    }
    if (r.status !== 202) break;
    await new Promise((fertig) => setTimeout(fertig, 1000));
  }
  if (meinLauf === lauf) videoHinweis(t('Dieses Video lässt sich nicht abspielen.'));
}

function oeffne(i) {
  const d = freigabe;
  if (!d || i < 0 || i >= d.aufnahmen.length) return;
  offen = i;
  lauf++;
  const a = d.aufnahmen[i];
  const bild = $('t-bild'), video = $('t-video');
  video.pause();
  video.removeAttribute('src');
  video.load();
  videoHinweis('');
  if (a.art === 'video') {
    bild.hidden = true;
    video.hidden = false;
    spieleVideo(a, lauf);
  } else {
    video.hidden = true;
    bild.hidden = false;
    // Hat dieser Link schon viele Bilder in der Reihe des Servers, sagt er
    // 503 (#594) – nach einer Weile noch einmal, solange es offen ist.
    const meinLauf = lauf;
    let versuche = 0;
    bild.onerror = () => {
      if (meinLauf !== lauf || ++versuche > 10) return;
      setTimeout(() => {
        if (meinLauf === lauf) bild.src = `${datei(a.id, 'ansicht')}?versuch=${versuche}`;
      }, 3000);
    };
    bild.src = datei(a.id, 'ansicht');
  }
  $('t-laden').hidden = !d.herunterladen;
  if (d.herunterladen) $('t-laden').href = datei(a.id, 'original');
  $('t-zurueck').disabled = i === 0;
  $('t-vor').disabled = i === d.aufnahmen.length - 1;
  $('teilen-betrachter').hidden = false;
  bild.alt = datumZeit.format(new Date(a.aufgenommen));
}

function schliesse() {
  lauf++;
  $('t-video').pause();
  $('teilen-betrachter').hidden = true;
  offen = -1;
}

$('t-zu').addEventListener('click', schliesse);
$('t-zurueck').addEventListener('click', () => oeffne(offen - 1));
$('t-vor').addEventListener('click', () => oeffne(offen + 1));
document.addEventListener('keydown', (e) => {
  if (offen < 0) return;
  if (e.key === 'Escape') schliesse();
  else if (e.key === 'ArrowLeft') oeffne(offen - 1);
  else if (e.key === 'ArrowRight') oeffne(offen + 1);
});
// Wischen zum Blättern.
let start = null;
$('teilen-betrachter').addEventListener('pointerdown', (e) => { start = { x: e.clientX, y: e.clientY }; });
$('teilen-betrachter').addEventListener('pointerup', (e) => {
  if (!start) return;
  const dx = e.clientX - start.x, dy = e.clientY - start.y;
  start = null;
  if (Math.abs(dx) > 60 && Math.abs(dx) > Math.abs(dy)) oeffne(offen + (dx < 0 ? 1 : -1));
  else if (dy > 90 && Math.abs(dy) > Math.abs(dx)) schliesse();
});

lade();
