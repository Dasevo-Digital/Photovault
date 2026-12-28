'use strict';

// --- Hochladen ------------------------------------------------------------------
//
// Was auf dem Telefon die Sicherung der Kamerarolle ist, ist im Browser
// das Hochladen: Dateien oder einen ganzen Ordner auswählen (auf dem Telefon
// öffnet das die Fotomediathek) oder ins Fenster ziehen. Es geht derselbe Weg
// wie die App – tus in Stücken an /api/v1/hochladen, danach derselbe Import.
// Ein Stück bleibt weit unter der Grenze eines Reverse Proxys; bricht die
// Verbindung ab, fragt der Browser nach, wie weit der Server ist, und macht
// dort weiter.
//
// Wie beim Import am Rechner (#524):
// - Vorher rechnet der Browser die SHA-256 jeder Datei und fragt den Server
//   (/api/v1/pruefsummen), was er schon hat. Das geht nicht erst über die
//   Leitung. Die Summe geht mit, damit der Server prüft, ob angekommen ist,
//   was losging.
// - XMP-Beilagen neben einem Foto (`name.xmp` oder `name.ext.xmp`) liest der
//   Server (/api/v1/beilage); Sterne, Farbe, Schlagwörter, Beschreibung und
//   Ort kommen mit dem Foto. Eine darktable-Bearbeitung darin geht danach an
//   /api/v1/darktable, wenn der Server darktable hat.
// - Ein entpackter Google-Takeout-Ordner bringt seine JSON-Beilagen mit
//   (Aufnahmezeit, Ort, Beschreibung, Favorit, Album aus metadata.json) –
//   nach denselben Regeln wie der Umzug in der Rechner-App
//   (lib/services/umzugsquelle.dart).
// - Antwortet der Server vorübergehend nicht (429, 5xx, keine Verbindung),
//   wartet der Browser und versucht es erneut, mit denselben Pausen wie die
//   App. Was danach noch scheitert, lässt sich gezielt erneut hochladen.
// - Danach zeigt „Jetzt ansehen“ genau die Fotos dieses Laufs, und „In ein
//   Album legen …“ legt sie zusammen in ein Album.
// - Gibt es Regeln für neue Fotos oder Kameravorgaben, zeigt der Browser
//   vorher, was sie mit jeder neuen Datei tun werden, und danach im Beleg,
//   was sie getan haben (#528, siehe „Vorschau und Beleg“ unten).

const HL_STUECK = 8 * 1024 * 1024;
const HL_TUS = { 'Tus-Resumable': '1.0.0', 'X-PV-Web': '1' };
// Wie TusHochladen im Kern (ladeBeharrlich): fünf Pausen, dann aufgeben.
const HL_PAUSEN = [2, 5, 10, 20, 30];
const HL_VORUEBERGEHEND = new Set([408, 425, 429, 500, 502, 503, 504]);
// Vorprüfung in Bündeln: höchstens so viele Dateien oder Bytes, bevor das
// erste davon hochgeht.
const HL_BUENDEL_DATEIEN = 200;
const HL_BUENDEL_BYTES = 1024 * 1024 * 1024;
// Bis zu dieser Grösse rechnet der Browser selbst (crypto.subtle, in einem
// Stück im Speicher); darüber und ohne sichere Verbindung rechnet Sha256
// unten in Stücken.
const HL_SUBTLE_BIS = 64 * 1024 * 1024;
const HL_LESESTUECK = 4 * 1024 * 1024;
const HL_BEILAGE_BIS = 2 * 1024 * 1024;
const HL_TAKEOUT_BIS = 1024 * 1024;
const HL_ANGABEN_BIS = 4096;
const HL_MERKER_IDS = 'pv-hochgeladen';

const hl = {
  laeuft: false, abbrechen: false, warteschlange: [], gesamt: 0, fertig: 0,
  neu: 0, da: 0, kammer: 0, uebersprungen: 0,
  // { eintrag, grund, nochmal } – nochmal: ob ein neuer Versuch helfen kann.
  fehler: [],
  // Was ein Abbruch liegen liess.
  offen: [],
  // Die Aufnahmen dieses Laufs, neue und schon vorhandene.
  ids: [],
  // Je Eintrag, was geschah – für den Beleg (#528).
  beleg: new Map(),
  ohneBeilage: false, ohneDarktable: false,
};

// Erst in die Fotokammer statt gleich in die Bibliothek (#336, kammer.js).
// Der Haken gilt nur in diesem Browser.
const KAMMER_MERKER = 'pv-kammer-erst';
function kammerAn() {
  try { return localStorage.getItem(KAMMER_MERKER) === '1'; } catch (_) { return false; }
}
function kammerSetzen(an) {
  try { if (an) localStorage.setItem(KAMMER_MERKER, '1'); else localStorage.removeItem(KAMMER_MERKER); } catch (_) { /* privat */ }
}

// Eine Datei, die so nicht hochgeht – ein neuer Versuch änderte nichts.
class HlAbgelehnt extends Error {}

// --- SHA-256 ------------------------------------------------------------------
//
// crypto.subtle gibt es nur über HTTPS (oder localhost) und nur für Daten, die
// ganz im Speicher liegen. Für ein Video von mehreren Gigabyte und für einen
// Server im Heimnetz ohne Zertifikat rechnet diese Klasse in Stücken.

const SHA256_K = new Uint32Array([
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
]);

class Sha256 {
  constructor() {
    this.h = new Uint32Array([0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]);
    this.w = new Uint32Array(64);
    this.rest = new Uint8Array(64);
    this.restLaenge = 0;
    this.laenge = 0;
  }

  update(daten) {
    this.laenge += daten.length;
    let i = 0;
    if (this.restLaenge) {
      i = Math.min(64 - this.restLaenge, daten.length);
      this.rest.set(daten.subarray(0, i), this.restLaenge);
      this.restLaenge += i;
      if (this.restLaenge < 64) return this;
      this.block(this.rest, 0);
      this.restLaenge = 0;
    }
    for (; i + 64 <= daten.length; i += 64) this.block(daten, i);
    if (i < daten.length) {
      this.rest.set(daten.subarray(i));
      this.restLaenge = daten.length - i;
    }
    return this;
  }

  block(d, o) {
    const w = this.w;
    for (let j = 0; j < 16; j++) {
      const p = o + 4 * j;
      w[j] = (d[p] << 24) | (d[p + 1] << 16) | (d[p + 2] << 8) | d[p + 3];
    }
    for (let j = 16; j < 64; j++) {
      const x = w[j - 15], y = w[j - 2];
      const s0 = ((x >>> 7) | (x << 25)) ^ ((x >>> 18) | (x << 14)) ^ (x >>> 3);
      const s1 = ((y >>> 17) | (y << 15)) ^ ((y >>> 19) | (y << 13)) ^ (y >>> 10);
      w[j] = (w[j - 16] + s0 + w[j - 7] + s1) | 0;
    }
    const h = this.h;
    let a = h[0], b = h[1], c = h[2], e4 = h[3], e = h[4], f = h[5], g = h[6], hh = h[7];
    for (let j = 0; j < 64; j++) {
      const S1 = ((e >>> 6) | (e << 26)) ^ ((e >>> 11) | (e << 21)) ^ ((e >>> 25) | (e << 7));
      const t1 = (hh + S1 + ((e & f) ^ (~e & g)) + SHA256_K[j] + w[j]) | 0;
      const S0 = ((a >>> 2) | (a << 30)) ^ ((a >>> 13) | (a << 19)) ^ ((a >>> 22) | (a << 10));
      const t2 = (S0 + ((a & b) ^ (a & c) ^ (b & c))) | 0;
      hh = g; g = f; f = e; e = (e4 + t1) | 0; e4 = c; c = b; b = a; a = (t1 + t2) | 0;
    }
    h[0] += a; h[1] += b; h[2] += c; h[3] += e4; h[4] += e; h[5] += f; h[6] += g; h[7] += hh;
  }

  hex() {
    const bits = this.laenge * 8;
    const ende = new Uint8Array(this.restLaenge < 56 ? 64 - this.restLaenge : 128 - this.restLaenge);
    ende[0] = 0x80;
    const n = ende.length;
    const hoch = Math.floor(bits / 4294967296), tief = bits >>> 0;
    for (let i = 0; i < 4; i++) {
      ende[n - 8 + i] = (hoch >>> (24 - 8 * i)) & 255;
      ende[n - 4 + i] = (tief >>> (24 - 8 * i)) & 255;
    }
    this.update(ende);
    return [...this.h].map((x) => x.toString(16).padStart(8, '0')).join('');
  }
}

const hlHex = (puffer) => [...new Uint8Array(puffer)].map((b) => b.toString(16).padStart(2, '0')).join('');

// `null` nach einem Abbruch.
async function hlPruefsumme(datei) {
  if (datei.size <= HL_SUBTLE_BIS && window.crypto && crypto.subtle) {
    try {
      return hlHex(await crypto.subtle.digest('SHA-256', await datei.arrayBuffer()));
    } catch (x) {
      // Lesefehler gehen nach oben; ein Browser ohne SHA-256 rechnet unten.
      if (x && x.name === 'NotReadableError') throw x;
    }
  }
  const summe = new Sha256();
  for (let pos = 0; pos < datei.size; pos += HL_LESESTUECK) {
    if (hl.abbrechen) return null;
    summe.update(new Uint8Array(await datei.slice(pos, pos + HL_LESESTUECK).arrayBuffer()));
  }
  return summe.hex();
}

// --- Dateien sammeln --------------------------------------------------------
//
// Ein Eintrag ist `{ datei, pfad, beilage }`: `pfad` relativ zum gewählten
// oder abgelegten Ordner, `beilage` die XMP-Datei daneben.

// Was der Server annimmt, nach Endung – dieselbe Liste wie im Dateidialog
// (unterstuetzteEndungen im Kern).
const hlEndungen = new Set(($('hochladen-datei').accept || '').split(',')
  .map((x) => x.trim().toLowerCase()).filter((x) => x.startsWith('.') && x !== '.xmp'));
const hlEndung = (name) => { const i = name.lastIndexOf('.'); return i > 0 ? name.slice(i).toLowerCase() : ''; };
const hlOhneEndung = (name) => { const i = name.lastIndexOf('.'); return i > 0 ? name.slice(0, i) : name; };
const hlOrdnerVon = (pfad) => { const i = pfad.lastIndexOf('/'); return i >= 0 ? pfad.slice(0, i + 1) : ''; };
const HL_SYSTEM = new Set(['thumbs.db', 'desktop.ini', '__macosx', '@eadir', '$recycle.bin', 'system volume information']);
// Versteckte und vom System angelegte Dateien und Ordner bleiben liegen.
const hlVersteckt = (pfad) => pfad.split('/').some((teil) => teil.startsWith('.') || HL_SYSTEM.has(teil.toLowerCase()));
const hlFotoOderVideo = (datei) => hlEndungen.has(hlEndung(datei.name));

// Ordnet XMP-Beilagen zu und lässt weg, was kein Foto oder Video ist. Aus
// einem Ordner zählt das als übersprungen; einzeln gewählt entscheidet der
// Server und sagt, warum nicht.
function hlSammle(roh) {
  const beilagen = new Map();
  const jsons = [];
  const dateien = [];
  for (const e of roh) {
    if (hlVersteckt(e.pfad)) continue;
    if (hlEndung(e.datei.name) === '.xmp') {
      beilagen.set(e.pfad.toLowerCase(), e.datei);
      continue;
    }
    // Takeout-Beilagen; andere JSON-Dateien eines Takeouts zählen nicht als
    // übersprungen.
    if (hlEndung(e.datei.name) === '.json') {
      jsons.push(e);
      continue;
    }
    if (e.pfad.includes('/') && !hlFotoOderVideo(e.datei)) {
      hl.uebersprungen++;
      continue;
    }
    dateien.push(e);
  }
  // Wie beilageNeben in der App: `name.xmp` oder `name.ext.xmp` im selben
  // Ordner; liegen beide, gilt die neuere.
  for (const e of dateien) {
    const ordner = hlOrdnerVon(e.pfad).toLowerCase();
    const name = e.datei.name.toLowerCase();
    const kandidaten = [beilagen.get(`${ordner}${hlOhneEndung(name)}.xmp`), beilagen.get(`${ordner}${name}.xmp`)].filter(Boolean);
    e.beilage = kandidaten.sort((x, y) => (y.lastModified || 0) - (x.lastModified || 0))[0] || null;
    e.takeoutDateien = [];
    e.takeoutWerte = [];
  }
  // Takeout: `name.ext.json` oder `name.ext.supplemental-metadata.json`
  // gehört zu `name.ext`. Der Rest (gekürzte Namen, metadata.json der
  // Alben) wird vorher gelesen – siehe hlTakeoutRest.
  const medien = new Map(dateien.map((e) => [e.pfad.toLowerCase(), e]));
  const rest = [];
  for (const j of jsons) {
    const ziel = medien.get(j.pfad.toLowerCase().replace(/(\.supplemental-metadata)?\.json$/, ''));
    if (ziel) ziel.takeoutDateien.push(j.datei); else rest.push(j);
  }
  return { dateien, rest };
}

// JSON-Beilagen, die nicht nach ihrem Namen zu einem Foto passen: ein
// `title`, der ein Foto im selben Ordner nennt (Takeout kürzt lange Namen),
// oder metadata.json mit dem Namen des Albums für den ganzen Ordner.
async function hlTakeoutRest(rest, dateien) {
  const medien = new Map(dateien.map((e) => [e.pfad.toLowerCase(), e]));
  const alben = new Map();
  for (let i = 0; i < rest.length; i++) {
    const j = rest[i];
    if (i % 50 === 0) hlZeige(t('Liest Takeout-Angaben … {i} von {n}', { i: i + 1, n: rest.length }));
    if (j.datei.size > HL_TAKEOUT_BIS) continue;
    let wert;
    try { wert = JSON.parse(await j.datei.text()); } catch (_) { continue; }
    if (!wert || typeof wert !== 'object' || Array.isArray(wert)) continue;
    const titel = wert.title;
    const ordner = hlOrdnerVon(j.pfad).toLowerCase();
    if (j.datei.name.toLowerCase() === 'metadata.json' && typeof titel === 'string' && titel.trim() && titel.length <= 200) {
      alben.set(ordner, titel.trim());
    }
    if (typeof titel === 'string' && !/[/\\]/.test(titel) && hlEndungen.has(hlEndung(titel))) {
      const ziel = medien.get(`${ordner}${titel.toLowerCase()}`);
      if (ziel) ziel.takeoutWerte.push(wert);
    }
  }
  for (const e of dateien) e.album = alben.get(hlOrdnerVon(e.pfad).toLowerCase()) || null;
}

// Was Takeout zu einem Foto weiss, über die Angaben aus der XMP-Beilage
// gelegt – wie Umzugsquelle.lies: Zeit, Ort, Beschreibung und Favorit aus
// Takeout, Sterne, Farbe und Schlagwörter aus XMP.
function hlMitTakeout(angaben, w, album) {
  const neu = { ...angaben };
  if (w) {
    const zeit = w.photoTakenTime ? w.photoTakenTime.timestamp : undefined;
    if (zeit !== undefined && zeit !== null) {
      const sekunden = typeof zeit === 'string' && /^-?\d+$/.test(zeit) ? Number(zeit) : NaN;
      if (!Number.isFinite(sekunden) || Math.abs(sekunden) > 253402300799) throw new HlAbgelehnt(t('Takeout-Datum unlesbar'));
      neu.aufgenommenAm = new Date(sekunden * 1000).toISOString();
    }
    const geo = w.geoData;
    const breite = geo ? geo.latitude : null, laenge = geo ? geo.longitude : null;
    if (typeof breite === 'number' && typeof laenge === 'number' && Number.isFinite(breite) && Number.isFinite(laenge) &&
        Math.abs(breite) <= 90 && Math.abs(laenge) <= 180 && (breite !== 0 || laenge !== 0)) {
      neu.breite = breite;
      neu.laenge = laenge;
    }
    if (typeof w.description === 'string' && w.description) neu.beschreibung = w.description;
    if (w.favorited === true) neu.favorit = true;
  }
  if (album) neu.alben = [album];
  return neu;
}

// Als Text für die Upload-Metadaten. Passt er nicht, fehlen Beschreibung
// und Schlagwörter – wie Beilagenangaben.alsText.
function hlAngabenText(angaben) {
  const bytes = (o) => new TextEncoder().encode(JSON.stringify(o)).length;
  if (bytes(angaben) <= HL_ANGABEN_BIS) return JSON.stringify(angaben);
  const { beschreibung, schlagwoerter, ...rest } = angaben;
  if (bytes(rest) <= HL_ANGABEN_BIS) return JSON.stringify(rest);
  throw new HlAbgelehnt(t('Angaben zu umfangreich'));
}

const hlAusListe = (dateien) => [...dateien].map((d) => ({ datei: d, pfad: d.webkitRelativePath || d.name }));

// Ordner aus dem Ziehen: Ihre Einträge gibt es nur während des Ereignisses,
// darum holt der Aufrufer sie vorher heraus.
async function hlAusEintraegen(eintraege) {
  const roh = [];
  const datei = (e) => new Promise((ok, nein) => e.file(ok, nein));
  const lies = (leser) => new Promise((ok, nein) => leser.readEntries(ok, nein));
  async function gehe(e, ordner) {
    if (e.isFile) {
      try { roh.push({ datei: await datei(e), pfad: `${ordner}${e.name}` }); } catch (_) { /* nicht lesbar */ }
      return;
    }
    if (!e.isDirectory || hlVersteckt(e.name)) return;
    const leser = e.createReader();
    // readEntries liefert in Teilen (in Chrome je 100), bis es leer ist.
    for (;;) {
      let teil;
      try { teil = await lies(leser); } catch (_) { break; }
      if (!teil.length) break;
      for (const k of teil) await gehe(k, `${ordner}${e.name}/`);
    }
  }
  for (const e of eintraege) await gehe(e, '');
  return roh;
}

// --- Anfragen -----------------------------------------------------------------

// Upload-Metadata: Schlüssel und Base64-Wert, durch Kommas getrennt.
function hlMeta(werte) {
  return Object.entries(werte).map(([k, v]) => {
    const bytes = new TextEncoder().encode(String(v));
    let roh = '';
    for (const b of bytes) roh += String.fromCharCode(b);
    return `${k} ${btoa(roh)}`;
  }).join(',');
}

async function hlFrage(pfad, methode, kopf, inhalt) {
  const r = await holen(pfad, { method: methode, credentials: 'same-origin', headers: { ...HL_TUS, ...kopf }, body: inhalt });
  if (r.status === 401) { zeigeAnmeldung(); throw new Error('nicht angemeldet'); }
  return r;
}

// Wartet, lässt sich aber abbrechen.
async function hlWarte(sekunden) {
  const ende = Date.now() + sekunden * 1000;
  while (Date.now() < ende && !hl.abbrechen) await new Promise((weiter) => setTimeout(weiter, 200));
}

function hlPause(antwort, versuch) {
  const nach = antwort ? Number(antwort.headers.get('Retry-After')) : 0;
  return nach > 0 && nach <= 120 ? nach : HL_PAUSEN[Math.min(versuch, HL_PAUSEN.length - 1)];
}

// Eine Anfrage, die bei 429, 5xx oder ohne Verbindung nach einer Pause neu
// losgeht – höchstens fünfmal. Gibt die letzte Antwort zurück.
async function hlBeharrlich(anfrage, warten) {
  for (let versuch = 0; ; versuch++) {
    let r = null, fehler = null;
    try { r = await anfrage(); } catch (x) {
      if (x.message === 'nicht angemeldet') throw x;
      fehler = x;
    }
    if (r && !HL_VORUEBERGEHEND.has(r.status)) return r;
    if (versuch >= HL_PAUSEN.length || hl.abbrechen) {
      if (r) return r;
      throw fehler;
    }
    const s = hlPause(r, versuch);
    if (warten) warten(s);
    await hlWarte(s);
  }
}

// Die XMP-Beilage liest der Server; der Browser schickt sie nur hin. Ein
// älterer Server ohne /api/v1/beilage lädt die Fotos eben ohne.
async function hlLiesBeilage(e) {
  if (!e.beilage || hl.ohneBeilage || e.beilage.size > HL_BEILAGE_BIS) return null;
  let xmp;
  try { xmp = await e.beilage.text(); } catch (_) { return null; }
  try {
    const r = await api('/api/v1/beilage', { methode: 'POST', json: { xmp } });
    if (r.darktable) e.darktable = xmp;
    return r.angaben ? JSON.parse(r.angaben) : null;
  } catch (x) {
    if (x.message === 'nicht angemeldet') throw x;
    if (x.status === 404) hl.ohneBeilage = true;
    return null;
  }
}

// Was mit dem Foto kommt: XMP und Takeout. Eine unlesbare oder mehrdeutige
// Takeout-Beilage hält das Foto an, wie beim Umzug am Rechner: Einmal ohne
// seine Angaben aufgenommen, liesse es sich nicht mit ihnen nachholen –
// der zweite Versuch wäre eine Dublette.
async function hlLiesAngaben(e) {
  let angaben = await hlLiesBeilage(e);
  const werte = [...(e.takeoutWerte || [])];
  for (const f of e.takeoutDateien || []) {
    let w;
    try {
      if (f.size > HL_TAKEOUT_BIS) throw new Error();
      w = JSON.parse(await f.text());
    } catch (_) {
      throw new HlAbgelehnt(t('Takeout-Angaben unlesbar'));
    }
    if (w && typeof w === 'object' && !Array.isArray(w)) werte.push(w);
  }
  if (new Set(werte.map((w) => JSON.stringify(w))).size > 1) throw new HlAbgelehnt(t('Takeout-Angaben nicht eindeutig'));
  if (werte.length || e.album) angaben = hlMitTakeout(angaben || {}, werte[0], e.album);
  if (angaben && Object.keys(angaben).length) e.angaben = hlAngabenText(angaben);
}

// Eine darktable-Bearbeitung aus der Beilage: Der Server rechnet sie im
// Hintergrund (#351). Hat er kein darktable, bleibt es beim Original.
async function hlDarktable(id, xmp) {
  if (hl.ohneDarktable) return;
  try {
    const r = await holen(`/api/v1/darktable/${encodeURIComponent(id)}`, {
      method: 'PUT', credentials: 'same-origin',
      headers: { 'X-PV-Web': '1', 'Content-Type': 'application/xml' }, body: xmp,
    });
    if (r.status === 501) hl.ohneDarktable = true;
  } catch (_) { /* egal: Das Foto ist da. */ }
}

// Gründe des Servers, die die Seite in Worte fasst.
const HL_GRUENDE = {
  pv_import_regeln_geaendert: 'Die Regeln haben sich seit der Prüfung geändert – erneut versuchen',
};

// [regeln]: was die Regeln dem neuen Foto gaben (#528), wenn der Server es
// meldet.
function hlErgebnis(ausgang, aufnahme, kammer, fehler, regeln) {
  if (ausgang === 'imported') return { ausgang: 'neu', id: aufnahme, regeln: regeln || null };
  if (ausgang === 'kammer') return { ausgang: 'kammer', id: kammer };
  if (ausgang === 'duplicateSkipped') return kammer && !aufnahme ? { ausgang: 'kammer', id: kammer } : { ausgang: 'da', id: aufnahme };
  return { ausgang: 'abgelehnt', grund: fehler ? t(HL_GRUENDE[fehler] || fehler) : t('Der Server konnte die Datei nicht aufnehmen'), nochmal: true };
}

function hlRegelnAusKopf(text) {
  if (!text) return null;
  try { return JSON.parse(decodeURIComponent(text)); } catch (_) { return null; }
}

// Passte der Beleg nicht in die Kopfzeile, steht er im Stand des Uploads.
async function hlRegelnAusStand(ort) {
  try {
    const r = await hlFrage(ort, 'GET', {});
    if (!r.ok) return null;
    const j = await r.json();
    return (j.ergebnis && j.ergebnis.regeln) || null;
  } catch (x) {
    if (x.message === 'nicht angemeldet') throw x;
    return null;
  }
}

// Ging die letzte Antwort verloren, weiss der Server das Ergebnis noch –
// oder er importiert gerade. Höchstens eine Minute warten, wie die App.
// Mit dem Ergebnis ist der Upload des Eintrags [e] erledigt (#703).
async function hlNachfragen(ort, e) {
  const bis = Date.now() + 60000;
  for (;;) {
    const r = await hlBeharrlich(() => hlFrage(ort, 'GET', {}));
    if (r.status === 404) { e.ort = null; return { ausgang: 'neuanfang', pause: 1 }; }
    if (!r.ok) return { ausgang: 'abgelehnt', grund: t('Fehler {n}', { n: r.status }), nochmal: true };
    const j = await r.json();
    if (j.ergebnis) {
      e.ort = null;
      return hlErgebnis(j.ergebnis.ausgang, j.ergebnis.aufnahme, j.ergebnis.kammer, j.ergebnis.fehler, j.ergebnis.regeln);
    }
    if (Date.now() > bis || hl.abbrechen) return { ausgang: 'abgelehnt', grund: t('Der Server hat nicht rechtzeitig geantwortet'), nochmal: true };
    await hlWarte(2);
  }
}

// Gibt einen Upload auf dem Server auf, ohne auf die Antwort zu warten.
function hlVerwirf(ort) {
  hlFrage(ort, 'DELETE', {}).catch(() => {});
}

// Ein früherer Versuch derselben Datei, der auf dem Server liegen blieb
// (#703): wie weit er ist – oder null, wenn er nicht mehr taugt; dann geht
// er weg. Bis 3.89 legte „Erneut versuchen“ einen neuen Upload ab Byte 0 an,
// und der halbe alte blieb im Eingang des Servers liegen.
async function hlFortsetzen(e, metadaten, warten) {
  const { ort } = e;
  if (!ort) return null;
  e.ort = null;
  // Anders angekündigt (eine neue Vorschau, die Fotokammer): neu anlegen.
  if (e.ortMeta !== metadaten) { hlVerwirf(ort); return null; }
  let stand;
  try {
    stand = await hlBeharrlich(() => hlFrage(ort, 'HEAD', {}), warten);
  } catch (x) {
    if (x.message === 'nicht angemeldet') throw x;
    return null;
  }
  if (!stand.ok || Number(stand.headers.get('Upload-Length')) !== e.datei.size) {
    if (stand.status !== 404 && stand.status !== 410) hlVerwirf(ort);
    return null;
  }
  e.ort = ort;
  return Number(stand.headers.get('Upload-Offset') || 0);
}

// Die Uploads, die ein Eintrag sich für „Erneut versuchen“ gemerkt hat und
// die nun niemand mehr fortsetzt (#703).
function hlVerwirfGemerkte() {
  for (const e of [...hl.fehler.map((f) => f.eintrag), ...hl.offen]) {
    if (e.ort) hlVerwirf(e.ort);
    e.ort = null;
  }
}

// Ein Versuch für eine Datei, vom Anlegen bis zum Ergebnis des Imports.
// `neuanfang`: Der Server hat den Upload verworfen (#316) – noch einmal von
// vorn. [regelstand]: der des Plans, den die Vorschau zeigte (#528).
// Endet er ohne Ergebnis des Servers, behält der Eintrag den Upload (e.ort),
// und der nächste Versuch macht dort weiter, wo der Server steht (#703).
async function hlVersuch(e, fortschritt, warten, regelstand) {
  const { datei } = e;
  const meta = { filename: datei.name, geaendert: datei.lastModified || Date.now() };
  if (kammerAn()) meta.kammer = 1;
  else if (regelstand) meta.regelstand = regelstand;
  if (e.sha256) meta.sha256 = e.sha256;
  if (e.angaben) meta.xmp = e.angaben;
  const metadaten = hlMeta(meta);
  let ort = null;
  let versatz = await hlFortsetzen(e, metadaten, warten);
  if (versatz !== null) {
    ort = e.ort;
    if (datei.size > 0 && versatz >= datei.size) return hlNachfragen(ort, e);
    fortschritt(datei.size ? versatz / datei.size : 1);
  } else {
    versatz = 0;
    const angelegt = await hlBeharrlich(() => hlFrage('/api/v1/hochladen', 'POST', {
      'Upload-Length': String(datei.size),
      'Upload-Metadata': metadaten,
    }), warten);
    if (angelegt.status === 415) return { ausgang: 'abgelehnt', grund: (await angelegt.text()).trim() || t('Format nicht unterstützt') };
    // Die Grenze des Kontos (#698) ist kein voller Server.
    if (angelegt.status === 507) return { ausgang: 'abgelehnt', grund: (await angelegt.text()).includes('pv_kontingent_voll') ? t('Die Speichergrenze deines Kontos ist erreicht') : t('Kein Platz auf dem Server'), nochmal: true };
    // Grösser, als der Server annimmt – kein Platzmangel. Die Grenze schickt er mit.
    if (angelegt.status === 413) {
      const grenze = Number(angelegt.headers.get('Tus-Max-Size')) || 0;
      return { ausgang: 'abgelehnt', grund: grenze ? t('Datei zu gross ({groesse}, höchstens {grenze})', { groesse: groesse(datei.size), grenze: groesse(grenze) }) : t('Datei zu gross ({groesse})', { groesse: groesse(datei.size) }) };
    }
    if (angelegt.status !== 201) return { ausgang: 'abgelehnt', grund: t('Fehler {n}', { n: angelegt.status }), nochmal: true };
    ort = angelegt.headers.get('Location');
    e.ort = ort;
    e.ortMeta = metadaten;
  }
  let pannen = 0;
  for (;;) {
    if (hl.abbrechen) { e.ort = null; try { await hlFrage(ort, 'DELETE', {}); } catch (_) { /* egal */ } return { ausgang: 'abgebrochen' }; }
    let r = null;
    try {
      r = await hlFrage(ort, 'PATCH', {
        'Upload-Offset': String(versatz),
        'Content-Type': 'application/offset+octet-stream',
      }, datei.slice(versatz, versatz + HL_STUECK));
    } catch (x) {
      if (x.message === 'nicht angemeldet') throw x;
    }
    if (r && r.status === 503 && (await r.clone().text()).trim() === 'pv_import_voruebergehend') {
      e.ort = null;
      return { ausgang: 'neuanfang', pause: hlPause(r, 1) };
    }
    if (r && r.status === 404) { e.ort = null; return { ausgang: 'neuanfang', pause: 1 }; }
    if (!r || HL_VORUEBERGEHEND.has(r.status)) {
      // Die Verbindung riss ab oder der Server war kurz weg: warten, dann
      // nachfragen, wie weit er ist, und dort weiter.
      if (pannen >= HL_PAUSEN.length) return { ausgang: 'abgelehnt', grund: r ? t('Fehler {n}', { n: r.status }) : t('Keine Verbindung zum Server.'), nochmal: true };
      const s = hlPause(r, pannen++);
      warten(s);
      await hlWarte(s);
      const stand = await hlBeharrlich(() => hlFrage(ort, 'HEAD', {}), warten);
      if (stand.status === 404) { e.ort = null; return { ausgang: 'neuanfang', pause: 1 }; }
      if (!stand.ok) return { ausgang: 'abgelehnt', grund: t('Fehler {n}', { n: stand.status }), nochmal: true };
      versatz = Number(stand.headers.get('Upload-Offset') || 0);
      if (datei.size > 0 && versatz >= datei.size) return hlNachfragen(ort, e);
      continue;
    }
    if (r.status === 409) {
      // Ein anderer Stand als gedacht – oder schon fertig importiert.
      const ist = r.headers.get('Upload-Offset');
      if (ist === null) return hlNachfragen(ort, e);
      versatz = Number(ist);
      if (versatz >= datei.size) return hlNachfragen(ort, e);
      continue;
    }
    if (r.status === 507) return { ausgang: 'abgelehnt', grund: t('Kein Platz auf dem Server'), nochmal: true };
    if (!r.ok) return { ausgang: 'abgelehnt', grund: t('Fehler {n}', { n: r.status }), nochmal: true };
    pannen = 0;
    versatz = Number(r.headers.get('Upload-Offset') || versatz);
    fortschritt(datei.size ? versatz / datei.size : 1);
    const ausgang = r.headers.get('Pv-Ausgang');
    if (ausgang) {
      e.ort = null;
      const fehler = r.headers.get('Pv-Fehler');
      let grund = null;
      try { grund = fehler ? decodeURIComponent(fehler) : null; } catch (_) { grund = fehler; }
      const erg = hlErgebnis(ausgang, r.headers.get('Pv-Aufnahme'), r.headers.get('Pv-Kammer'), grund, hlRegelnAusKopf(r.headers.get('Pv-Regeln')));
      if (erg.ausgang === 'neu' && meta.regelstand && !erg.regeln) erg.regeln = await hlRegelnAusStand(ort);
      return erg;
    }
    if (versatz >= datei.size) return hlNachfragen(ort, e);
  }
}

async function hlDatei(e, fortschritt, warten, regelstand) {
  for (let neu = 0; ; neu++) {
    const r = await hlVersuch(e, fortschritt, warten, regelstand);
    if (r.ausgang !== 'neuanfang') return r;
    if (neu >= 2) return { ausgang: 'abgelehnt', grund: t('Der Server konnte die Datei nicht aufnehmen'), nochmal: true };
    warten(r.pause);
    await hlWarte(r.pause);
    if (hl.abbrechen) return { ausgang: 'abgebrochen' };
  }
}

// --- Vorschau und Beleg (#528) ----------------------------------------------
//
// Wie „Import prüfen“ in der Rechner-App: Gibt es Regeln für neue Fotos oder
// Kameravorgaben, zeigt der Browser vor dem Hochladen, was sie mit jeder
// neuen Datei tun werden. Rechnen tut das der Server, mit demselben
// ImportPlanDienst wie der Rechner (/api/v1/importplan). Der Browser liest
// keine Aufnahmedaten; er wählt nur aus, welche Stellen einer Datei er
// dafür schickt (hlStellen). Der Upload trägt dann den Regelstand dieses
// Plans: Ändern sich die Regeln bis dahin, lehnt der Server die Datei ab,
// statt etwas anderes zu tun, als hier stand.
//
// Danach hält der Beleg je Datei fest, was geschah und welche Regeln
// gegriffen haben. Das meldet der Server mit dem Ergebnis (Pv-Regeln), aus
// der ganzen Datei gerechnet – fand die Vorschau in den Auszügen weniger,
// steht dort „Anders als in der Vorschau“.

// Anfang und Ende jeder Datei. Am Anfang stehen EXIF und XMP von JPEG, HEIC
// und den RAW-Formaten, am Ende manches PNG-Kästchen. Bei ISO-Medien (MP4,
// MOV, HEIC, CR3) kommen die Köpfe aller Kästen der obersten Ebene dazu und
// `moov` und `meta` ganz: Bei Videos steht `moov` oft hinter den Bilddaten.
const HL_KOPF = 128 * 1024;
const HL_ENDE = 32 * 1024;
const HL_KASTEN_BIS = 4 * 1024 * 1024;
const HL_ISO = new Set(['.mp4', '.mov', '.m4v', '.3gp', '.3g2', '.heic', '.heif', '.avif', '.cr3']);
// Wie viel eine Anfrage an /api/v1/importplan trägt (Hochladen.plane).
const HL_STELLEN = 16;
const HL_PLAN_DATEIEN = 100;
const HL_PLAN_BYTES = 4608 * 1024;

// Die Regeln änderten sich, während der Server plante.
class HlRegelnGeaendert extends Error {}

async function hlStellen(datei) {
  const n = datei.size;
  const wichtig = [[0, Math.min(n, HL_KOPF)], [Math.max(0, n - HL_ENDE), n]];
  const koepfe = [];
  if (HL_ISO.has(hlEndung(datei.name))) {
    let pos = 0;
    for (let k = 0; k < 64 && pos + 8 <= n; k++) {
      const v = new DataView(await datei.slice(pos, pos + 16).arrayBuffer());
      let laenge = v.getUint32(0);
      const art = String.fromCharCode(v.getUint8(4), v.getUint8(5), v.getUint8(6), v.getUint8(7));
      if (laenge === 1 && v.byteLength >= 16) laenge = v.getUint32(8) * 4294967296 + v.getUint32(12);
      else if (laenge === 0) laenge = n - pos;
      if (laenge < 8) break;
      if ((art === 'moov' || art === 'meta') && laenge <= HL_KASTEN_BIS) wichtig.push([pos, Math.min(n, pos + laenge)]);
      else koepfe.push([pos, Math.min(n, pos + 16)]);
      pos += laenge;
    }
  }
  const zusammen = (stellen) => {
    const r = [];
    for (const [ab, bis] of [...stellen].sort((a, b) => a[0] - b[0])) {
      const letzte = r[r.length - 1];
      if (letzte && ab <= letzte[1]) letzte[1] = Math.max(letzte[1], bis); else r.push([ab, bis]);
    }
    return r;
  };
  // Die Köpfe nur, solange Platz ist: Ohne sie fehlt höchstens der Weg zu
  // einem Kasten, den die Leser dann nicht finden.
  let stellen = zusammen(wichtig);
  for (const k of koepfe) {
    const mit = zusammen([...stellen, k]);
    if (mit.length <= HL_STELLEN) stellen = mit;
  }
  return stellen;
}

async function hlBase64(blob) {
  const bytes = new Uint8Array(await blob.arrayBuffer());
  let roh = '';
  for (let i = 0; i < bytes.length; i += 0x8000) roh += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
  return btoa(roh);
}

async function hlAuszug(e) {
  const d = e.datei;
  const stuecke = [];
  let bytes = 0;
  for (const [ab, bis] of await hlStellen(d)) {
    stuecke.push([ab, await hlBase64(d.slice(ab, bis))]);
    bytes += bis - ab;
  }
  const json = { name: d.name, groesse: d.size, stuecke };
  if (d.lastModified) json.geaendert = d.lastModified;
  if (e.sha256) json.sha256 = e.sha256;
  return { bytes, json };
}

// Ob es Regeln gibt, die beim Import greifen. Ohne sie braucht es keine
// Vorschau, und in die Fotokammer auch nicht: Dort greifen sie erst beim
// Freigeben.
async function hlPlanstand() {
  if (kammerAn()) return null;
  let r;
  try {
    r = await hlBeharrlich(() => hlFrage('/api/v1/importplan', 'GET', {}));
  } catch (x) {
    if (x.message === 'nicht angemeldet') throw x;
    return null;
  }
  if (!r.ok) return null;
  const j = await r.json();
  return j.regeln || j.vorgaben ? j : null;
}

async function hlPlanAnfrage(dateien) {
  const r = await hlBeharrlich(() => hlFrage('/api/v1/importplan', 'POST', { 'Content-Type': 'application/json' }, JSON.stringify({ dateien })));
  if (r.status === 409) throw new HlRegelnGeaendert();
  if (!r.ok) throw new Error(t('Fehler {n}', { n: r.status }));
  return r.json();
}

// Der Plan für [neue], in Anfragen zu höchstens 100 Dateien und 4,5 MB.
// Alle Teile müssen unter demselben Regelstand entstehen.
async function hlPlane(neue) {
  let regelstand = null, spaetereRegeln = 0, teil = [], bytes = 0;
  const schicke = async () => {
    if (!teil.length) return;
    const j = await hlPlanAnfrage(teil.map(([, a]) => a.json));
    if (regelstand !== null && j.regelstand !== regelstand) throw new HlRegelnGeaendert();
    regelstand = j.regelstand;
    spaetereRegeln = j.spaetereRegeln || 0;
    teil.forEach(([e], k) => { e.plan = (j.dateien || [])[k] || { art: 'fehler' }; });
    teil = [];
    bytes = 0;
  };
  for (let i = 0; i < neue.length && !hl.abbrechen; i++) {
    hlZeige(t('Prüft, welche Regeln greifen … {i} von {n}', { i: i + 1, n: neue.length }));
    const a = await hlAuszug(neue[i]);
    if (teil.length && (teil.length >= HL_PLAN_DATEIEN || bytes + a.bytes > HL_PLAN_BYTES)) await schicke();
    teil.push([neue[i], a]);
    bytes += a.bytes;
  }
  if (!hl.abbrechen) await schicke();
  return { regelstand, spaetereRegeln };
}

// Alles, was die Vorschau zeigt: Beilagen lesen, Doppeltes erkennen, den
// Plan holen. `null`, wenn nichts Neues dabei ist.
async function hlBereiteVor(auftrag, vorhanden) {
  const neue = [];
  const gesehen = new Set();
  let zeigen = false;
  for (const e of auftrag) {
    e.plan = null;
    e.ausgelassen = false;
    if (e.sha256 && vorhanden[e.sha256]) continue;
    zeigen = true;
    if (e.sha256 && gesehen.has(e.sha256)) { e.plan = { art: 'doppelt' }; continue; }
    if (e.sha256) gesehen.add(e.sha256);
    if (!hlFotoOderVideo(e.datei)) { e.plan = { art: 'format' }; continue; }
    if (new TextEncoder().encode(e.datei.name).length > 255) { e.plan = { art: 'fehler' }; continue; }
    neue.push(e);
  }
  if (!zeigen) return null;
  for (let i = 0; i < neue.length && !hl.abbrechen; i++) {
    const e = neue[i];
    if (e.angabenGelesen || !(e.beilage || (e.takeoutDateien || []).length || (e.takeoutWerte || []).length || e.album)) continue;
    hlZeige(t('Liest Beilagen … {i} von {n}', { i: i + 1, n: neue.length }));
    await hlLiesAngabenEinmal(e);
  }
  const zuPlanen = neue.filter((e) => !e.abgelehnt);
  for (let versuch = 0; ; versuch++) {
    try {
      return await hlPlane(zuPlanen);
    } catch (x) {
      if (!(x instanceof HlRegelnGeaendert)) throw x;
      if (versuch >= 2) throw new Error(t('Die Regeln ändern sich gerade. Bitte gleich noch einmal versuchen.'));
    }
  }
}

// Beilagen einmal lesen. Eine abgelehnte (Takeout mehrdeutig oder
// unlesbar) hält das Foto an; das steht dann in der Vorschau.
async function hlLiesAngabenEinmal(e) {
  if (e.angabenGelesen) return;
  try {
    await hlLiesAngaben(e);
  } catch (x) {
    if (!(x instanceof HlAbgelehnt)) throw x;
    e.abgelehnt = x.message;
  }
  e.angabenGelesen = true;
}

const hlWaehlbar = (e) => !e.abgelehnt && !!e.plan && (e.plan.art === 'neu' || e.plan.art === 'fehler');
const hlTreffer = (p) => !!p && ((p.regeln || []).length > 0 || !!p.vorgabe);

function hlBeilageText(angaben) {
  if (!angaben) return '';
  let a;
  try { a = JSON.parse(angaben); } catch (_) { return ''; }
  const teile = [];
  if (a.sterne) teile.push('★'.repeat(Math.min(5, a.sterne)));
  if (a.aufgenommenAm) { const d = new Date(a.aufgenommenAm); if (!Number.isNaN(d.getTime())) teile.push(datumZeit.format(d)); }
  if ((a.alben || []).length) teile.push(t('Album: {namen}', { namen: a.alben.join(', ') }));
  if ((a.schlagwoerter || []).length) teile.push(t('Schlagwörter: {namen}', { namen: a.schlagwoerter.join(', ') }));
  if (a.breite !== undefined && a.laenge !== undefined) teile.push(t('mit Ort'));
  if (a.favorit) teile.push(t('Favorit'));
  if (a.beschreibung) teile.push(t('mit Beschreibung'));
  return teile.join(' · ');
}

// Was die Regeln tun werden (Vorschau) oder getan haben (Beleg, [danach]),
// in Zeilen.
function hlRegelZeilen(p, danach) {
  if (!p) return [];
  const zeilen = [];
  const wer = [];
  if ((p.regeln || []).length) wer.push(t('Regeln: {namen}', { namen: p.regeln.join(', ') }));
  if (p.vorgabe) wer.push(t('Kameravorgabe: {name}', { name: p.vorgabe }));
  zeilen.push(wer.length ? wer.join(' · ') : danach ? t('Keine Regel hat gegriffen') : t('Keine Regel greift'));
  const was = [];
  if ((p.alben || []).length) was.push(t('Alben: {namen}', { namen: p.alben.join(', ') }));
  if ((p.tags || []).length) was.push(t('Schlagwörter: {namen}', { namen: p.tags.join(', ') }));
  if (p.favorit) was.push(danach ? t('Als Favorit markiert') : t('Als Favorit markieren'));
  if (p.archivieren) was.push(danach ? t('Ins Archiv gelegt') : t('Ins Archiv legen'));
  if (was.length) zeilen.push(was.join(' · '));
  if ((p.ohneZiel || []).length) zeilen.push(t('Zielalbum gelöscht ({namen}) – das Foto kommt ohne dieses Album herein.', { namen: p.ohneZiel.join(', ') }));
  return zeilen;
}

function hlDatumText(iso) {
  const d = new Date(iso);
  return Number.isNaN(d.getTime()) ? '' : datumZeit.format(d);
}

function hlPlanZeile(e, gewaehlt, neuZaehlen) {
  const p = e.plan || {};
  const li = el('li');
  if (hlTreffer(p)) li.classList.add('treffer');
  const wahl = el('input');
  wahl.type = 'checkbox';
  wahl.checked = gewaehlt.has(e);
  wahl.disabled = !hlWaehlbar(e);
  wahl.addEventListener('change', () => {
    if (wahl.checked) gewaehlt.add(e); else gewaehlt.delete(e);
    neuZaehlen();
  });
  const name = el('label');
  name.append(wahl, el('span', null, e.pfad));
  li.append(name);
  const status = e.abgelehnt ? t('Wird nicht hochgeladen: {grund}', { grund: e.abgelehnt })
    : p.art === 'neu' ? t('Neu')
    : p.art === 'doppelt' ? t('Gleicher Inhalt schon in dieser Auswahl')
    : p.art === 'format' ? t('Format nicht unterstützt')
    : p.art === 'vorhanden' ? t('Schon in der Bibliothek')
    : t('Nicht prüfbar – die Regeln greifen beim Import');
  const kopf = [status];
  if (p.datum) kopf.push(hlDatumText(p.datum) + (p.geschaetzt ? ` (${t('geschätzt')})` : ''));
  li.append(el('div', 'klein', kopf.join(' · ')));
  if (p.art === 'neu' && !e.abgelehnt) for (const z of hlRegelZeilen(p)) li.append(el('div', 'klein', z));
  const beilage = hlBeilageText(e.angaben);
  if (beilage) li.append(el('div', 'klein', t('Aus der Beilage: {angaben}', { angaben: beilage })));
  return li;
}

let hlVorschauFertig = null;

// Zeigt den Plan und wartet: die gewählten Einträge oder `null` für
// Abbrechen.
function hlVorschau(auftrag, plan) {
  const liste = auftrag.filter((e) => e.plan || e.abgelehnt);
  const gewaehlt = new Set(liste.filter(hlWaehlbar));
  const da = auftrag.length - liste.length;
  const bilanz = () => {
    const bytes = [...gewaehlt].reduce((n, e) => n + e.datei.size, 0);
    const doppelt = liste.filter((e) => e.plan && e.plan.art === 'doppelt').length;
    const nicht = liste.filter((e) => !hlWaehlbar(e) && !(e.plan && e.plan.art === 'doppelt')).length;
    const mitRegeln = liste.filter((e) => hlWaehlbar(e) && hlTreffer(e.plan)).length;
    $('hlplan-bilanz').textContent = [
      t('{n} ausgewählt ({groesse})', { n: gewaehlt.size, groesse: groesse(bytes) }),
      t('{n} mit Regeln', { n: mitRegeln }),
      da + doppelt ? t('{n} schon da', { n: da + doppelt }) : null,
      nicht ? t('{n} nicht übernehmbar', { n: nicht }) : null,
    ].filter(Boolean).join(' · ');
    $('hlplan-los').textContent = !gewaehlt.size ? t('Weiter ohne Hochladen')
      : gewaehlt.size === 1 ? t('1 Datei hochladen') : t('{n} Dateien hochladen', { n: gewaehlt.size });
  };
  $('hlplan-liste').replaceChildren(...liste.map((e) => hlPlanZeile(e, gewaehlt, bilanz)));
  $('hlplan-nur').checked = false;
  $('hlplan-liste').classList.remove('nur-treffer');
  $('hlplan-spaeter').hidden = !plan.spaetereRegeln;
  $('hlplan-spaeter').textContent = t('{n} Regeln für erkannte Bildinhalte werden erst nach der Bildanalyse ausgewertet.', { n: plan.spaetereRegeln });
  bilanz();
  hlZeige(t('Bitte prüfen, was hochgehen soll'));
  return new Promise((fertig) => {
    hlVorschauFertig = (los) => {
      hlVorschauFertig = null;
      if ($('hlplan-dialog').open) $('hlplan-dialog').close();
      $('hlplan-liste').replaceChildren();
      fertig(los ? gewaehlt : null);
    };
    $('hlplan-dialog').showModal();
  });
}

$('hlplan-los').addEventListener('click', () => { if (hlVorschauFertig) hlVorschauFertig(true); });
$('hlplan-abbrechen').addEventListener('click', () => { if (hlVorschauFertig) hlVorschauFertig(false); });
$('hlplan-dialog').addEventListener('cancel', (ev) => { ev.preventDefault(); if (hlVorschauFertig) hlVorschauFertig(false); });
$('hlplan-nur').addEventListener('change', () => $('hlplan-liste').classList.toggle('nur-treffer', $('hlplan-nur').checked));

// --- Beleg ---

function hlBelege(e, ergebnis, mehr) {
  hl.beleg.set(e, { pfad: e.pfad, ergebnis, plan: e.plan && e.plan.art === 'neu' ? e.plan : null, beilage: hlBeilageText(e.angaben), ...(mehr || {}) });
}

const HL_BELEG_ERGEBNIS = {
  neu: 'Neu', da: 'Schon da', doppelt: 'Gleicher Inhalt schon in dieser Auswahl', kammer: 'In der Fotokammer',
  abgelehnt: 'Abgelehnt', ausgelassen: 'Nicht ausgewählt', offen: 'Nicht hochgeladen',
};

// Gaben die Regeln dem Foto etwas anderes, als die Vorschau sagte? Die
// Vorschau kennt nur Auszüge; das Ergebnis kommt aus der ganzen Datei.
function hlAnders(b) {
  if (!b.plan || !b.regeln) return false;
  const kurz = (p) => JSON.stringify([[...(p.regeln || [])].sort(), p.vorgabe || '', [...(p.alben || [])].sort(), [...(p.tags || [])].sort(), !!p.favorit]);
  return kurz(b.plan) !== kurz(b.regeln);
}

function hlZeigeBeleg() {
  const belege = [...hl.beleg.values()];
  const zaehle = (art) => belege.filter((b) => b.ergebnis === art).length;
  $('hlbeleg-bilanz').textContent = [
    t('{n} Dateien', { n: belege.length }),
    zaehle('neu') ? t('{n} neu', { n: zaehle('neu') }) : null,
    belege.some((b) => hlTreffer(b.regeln)) ? t('{n} mit Regeln', { n: belege.filter((b) => hlTreffer(b.regeln)).length }) : null,
    zaehle('abgelehnt') ? t('{n} abgelehnt', { n: zaehle('abgelehnt') }) : null,
  ].filter(Boolean).join(' · ');
  $('hlbeleg-liste').replaceChildren(...belege.map((b) => {
    const li = el('li');
    if (hlTreffer(b.regeln)) li.classList.add('treffer');
    li.append(el('div', null, b.pfad));
    li.append(el('div', 'klein', [t(HL_BELEG_ERGEBNIS[b.ergebnis] || b.ergebnis), b.grund].filter(Boolean).join(': ')));
    if (b.regeln) for (const z of hlRegelZeilen(b.regeln, true)) li.append(el('div', 'klein', z));
    if (b.beilage) li.append(el('div', 'klein', t('Aus der Beilage: {angaben}', { angaben: b.beilage })));
    if (hlAnders(b)) li.append(el('div', 'klein hl-anders', t('Anders als in der Vorschau')));
    return li;
  }));
  $('hlbeleg-nur').checked = false;
  $('hlbeleg-liste').classList.remove('nur-treffer');
  $('hlbeleg-dialog').showModal();
}

// Als CSV, für Tabellenprogramme: mit Semikolon, wo Deutsch gilt (Excel
// erwartet es dort), sonst mit Komma; mit BOM, damit Umlaute ankommen.
function hlBelegCsv() {
  const trenner = SPRACHE === 'de' ? ';' : ',';
  const feld = (wert) => {
    let s = wert === null || wert === undefined ? '' : String(wert);
    // Kein Feld, das ein Tabellenprogramm als Formel liest.
    if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`;
    return /["\n\r;,]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  const kopf = [t('Datei'), t('Ergebnis'), t('Grund'), t('Regeln'), t('Kameravorgabe'), t('Alben'), t('Schlagwörter'), t('Favorit'), t('Beilage'), t('Hinweis'), t('Aufnahme')];
  const zeilen = [...hl.beleg.values()].map((b) => {
    const r = b.regeln || {};
    return [
      b.pfad, t(HL_BELEG_ERGEBNIS[b.ergebnis] || b.ergebnis), b.grund || '',
      (r.regeln || []).join(', '), r.vorgabe || '', (r.alben || []).join(', '), (r.tags || []).join(', '),
      r.favorit ? t('ja') : '', b.beilage || '', hlAnders(b) ? t('Anders als in der Vorschau') : '', b.id || '',
    ];
  });
  return `﻿${[kopf, ...zeilen].map((z) => z.map(feld).join(trenner)).join('\r\n')}\r\n`;
}

$('hlbeleg-laden').addEventListener('click', () => {
  const a = el('a');
  const jetzt = new Date();
  const zwei = (n) => String(n).padStart(2, '0');
  a.href = URL.createObjectURL(new Blob([hlBelegCsv()], { type: 'text/csv;charset=utf-8' }));
  a.download = `photo-vault-beleg-${jetzt.getFullYear()}-${zwei(jetzt.getMonth() + 1)}-${zwei(jetzt.getDate())}-${zwei(jetzt.getHours())}${zwei(jetzt.getMinutes())}.csv`;
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
});
$('hlbeleg-zu').addEventListener('click', () => $('hlbeleg-dialog').close());
$('hlbeleg-nur').addEventListener('change', () => $('hlbeleg-liste').classList.toggle('nur-treffer', $('hlbeleg-nur').checked));

// --- Ablauf -------------------------------------------------------------------

function hlZeige(text, anteil) {
  // Beim Aufgehen einmal ansagen (#594): Das Feld kommt mit seinem Text in
  // den Baum, und das sagen Bildschirmleser oft nicht an.
  if ($('hochladen-stand').hidden) ansage(text);
  $('hochladen-stand').hidden = false;
  $('hochladen-text').textContent = text;
  if (anteil !== undefined) $('hochladen-balken').value = anteil;
  const teile = [];
  if (hl.neu) teile.push(t('{n} neu', { n: hl.neu }));
  if (hl.da) teile.push(t('{n} schon da', { n: hl.da }));
  if (hl.kammer) teile.push(t('{n} in der Fotokammer', { n: hl.kammer }));
  if (hl.fehler.length) teile.push(t('{n} abgelehnt', { n: hl.fehler.length }));
  if (hl.uebersprungen) teile.push(t('{n} übersprungen (keine Fotos oder Videos)', { n: hl.uebersprungen }));
  $('hochladen-ergebnis').textContent = teile.join(' · ');
  const fertig = !hl.laeuft;
  $('hochladen-abbrechen').hidden = !hl.laeuft;
  $('hochladen-zu').hidden = hl.laeuft;
  $('hochladen-nochmal').hidden = !fertig || !hlNochmalListe().length;
  $('hochladen-ansehen').hidden = !fertig || !hl.ids.length || kammerAn();
  $('hochladen-album').hidden = !fertig || !hl.ids.length || kammerAn();
  $('hochladen-kammer').hidden = !fertig || !hl.kammer;
  $('hochladen-beleg').hidden = !fertig || !hl.beleg.size;
}

function hlZeigeFehler() {
  $('hochladen-fehler').replaceChildren(...hl.fehler.map((f) => el('li', null, `${f.eintrag.pfad}: ${f.grund}`)));
}

const hlNochmalListe = () => [...hl.fehler.filter((f) => f.nochmal).map((f) => f.eintrag), ...hl.offen];

function hlMerkeIds() {
  try { sessionStorage.setItem(HL_MERKER_IDS, JSON.stringify(hl.ids)); } catch (_) { /* privat */ }
}

// Das nächste Bündel: höchstens 200 Dateien oder 1 GB, mindestens eine.
function hlNaechstesBuendel() {
  const buendel = [];
  let bytes = 0;
  while (hl.warteschlange.length && buendel.length < HL_BUENDEL_DATEIEN && (!buendel.length || bytes + hl.warteschlange[0].datei.size <= HL_BUENDEL_BYTES)) {
    const e = hl.warteschlange.shift();
    buendel.push(e);
    bytes += e.datei.size;
  }
  return buendel;
}

async function hlVorpruefen(buendel) {
  const ziel = kammerAn() ? ` · ${t('in die Fotokammer')}` : '';
  for (let i = 0; i < buendel.length && !hl.abbrechen; i++) {
    const e = buendel[i];
    if (e.sha256) continue;
    hlZeige(t('Prüft, was schon da ist … {i} von {n}', { i: i + 1, n: buendel.length }) + ziel);
    try { e.sha256 = await hlPruefsumme(e.datei); } catch (_) { e.sha256 = null; }
  }
  const summen = [...new Set(buendel.map((e) => e.sha256).filter(Boolean))];
  const vorhanden = {};
  // Mit Vorschau ist es die ganze Auswahl; der Server nimmt höchstens 1000
  // Summen je Anfrage.
  for (let i = 0; i < summen.length && !hl.abbrechen; i += HL_BUENDEL_DATEIEN) {
    try {
      Object.assign(vorhanden, (await api('/api/v1/pruefsummen', { methode: 'POST', json: { pruefsummen: summen.slice(i, i + HL_BUENDEL_DATEIEN) } })).vorhanden || {});
    } catch (x) {
      if (x.message === 'nicht angemeldet') throw x;
      // Ohne Antwort eben alles hoch: Der Import erkennt Doppeltes selbst.
    }
  }
  return vorhanden;
}

function hlZaehle(e, r) {
  hlBelege(e, r.ausgang, { grund: r.grund || null, id: r.id || null, regeln: r.regeln || null });
  if (r.ausgang === 'neu' || r.ausgang === 'da') {
    if (r.ausgang === 'neu') hl.neu++; else hl.da++;
    if (r.id) hl.ids.push(r.id);
  } else if (r.ausgang === 'kammer') {
    hl.kammer++;
  } else if (r.ausgang === 'abgelehnt') {
    hl.fehler.push({ eintrag: e, grund: r.grund, nochmal: !!r.nochmal });
    hlZeigeFehler();
  }
}

async function ladeHoch(eintraege) {
  if (!eintraege.length) {
    // Nur Beilagen oder anderes: Das soll man sehen, statt dass nichts geschieht.
    if (!hl.laeuft) hlZeige(t('Keine Fotos oder Videos gefunden'), 1);
    return;
  }
  hl.warteschlange.push(...eintraege);
  hl.gesamt += eintraege.length;
  if (hl.laeuft) return;
  hl.laeuft = true;
  hl.abbrechen = false;
  let verworfen = false, panne = null;
  try {
    while (hl.warteschlange.length && !hl.abbrechen) {
      // Gibt es Regeln, erst die ganze Auswahl prüfen und zeigen, was sie
      // tun werden (#528). Sonst in Bündeln: Das erste geht hoch, bevor
      // das letzte geprüft ist.
      let buendel = [], vorhanden, plan = null;
      try {
        const stand = await hlPlanstand();
        buendel = stand ? hl.warteschlange.splice(0) : hlNaechstesBuendel();
        vorhanden = await hlVorpruefen(buendel);
        if (stand && !hl.abbrechen) {
          try {
            plan = await hlBereiteVor(buendel, vorhanden);
          } catch (x) {
            // Ohne Vorschau geht es wie vor #528: Die Regeln greifen beim
            // Import, nur sieht man es vorher nicht. Das entscheidet, wer
            // hochlädt – gesperrt wird das Hochladen dadurch nicht.
            if (x.message === 'nicht angemeldet' || !confirm(t('Die Vorschau liess sich nicht erstellen ({grund}). Ohne Vorschau hochladen? Die Regeln greifen dann trotzdem.', { grund: x.message }))) throw x;
            for (const e of buendel) { e.plan = null; e.ausgelassen = false; }
            plan = null;
          }
        }
      } catch (x) {
        // Abgemeldet oder kein Plan: Der Rest bleibt für „Erneut versuchen“.
        if (x.message !== 'nicht angemeldet') panne = x.message;
        hl.abbrechen = true;
        hl.offen.push(...buendel);
        break;
      }
      if (hl.abbrechen) { hl.offen.push(...buendel); break; }
      if (plan) {
        const gewaehlt = await hlVorschau(buendel, plan);
        if (!gewaehlt) {
          // Abgebrochen: Nichts davon geht hoch, und nichts zählt.
          verworfen = true;
          hl.abbrechen = true;
          hl.gesamt -= buendel.length;
          break;
        }
        for (const e of buendel) if (hlWaehlbar(e) && !gewaehlt.has(e)) e.ausgelassen = true;
      }
      for (let i = 0; i < buendel.length; i++) {
        const e = buendel[i];
        if (hl.abbrechen) { hl.offen.push(...buendel.slice(i)); break; }
        if (e.sha256 && vorhanden[e.sha256]) {
          // Schon in der Bibliothek (auch im Papierkorb): nicht noch einmal
          // über die Leitung.
          hl.da++;
          hl.ids.push(vorhanden[e.sha256]);
          hlBelege(e, 'da', { id: vorhanden[e.sha256] });
          hl.fertig++;
          continue;
        }
        if (plan && (e.ausgelassen || (e.plan && e.plan.art === 'doppelt'))) {
          // Abgewählt, oder derselbe Inhalt kommt schon mit einer anderen
          // Datei dieser Auswahl.
          if (!e.ausgelassen) hl.da++;
          hlBelege(e, e.ausgelassen ? 'ausgelassen' : 'doppelt');
          hl.fertig++;
          continue;
        }
        const nummer = hl.fertig + 1;
        const text = () => t('{i} von {n}', { i: nummer, n: hl.gesamt }) + ` · ${e.datei.name}` + (kammerAn() ? ` · ${t('in die Fotokammer')}` : '');
        hlZeige(text(), hl.fertig / hl.gesamt);
        const warten = (s) => hlZeige(`${text()} · ${t('Server antwortet nicht, neuer Versuch in {s} s', { s })}`);
        // Den Regelstand trägt nur, was der Plan als neu geprüft hat: Bei
        // einer Datei, die er nicht lesen konnte, greifen die Regeln wie
        // bisher beim Import.
        const regelstand = plan && e.plan && e.plan.art === 'neu' ? plan.regelstand : null;
        let r;
        try {
          await hlLiesAngabenEinmal(e);
          if (e.abgelehnt) throw new HlAbgelehnt(e.abgelehnt);
          r = await hlDatei(e, (anteil) => hlZeige(text(), (hl.fertig + anteil) / hl.gesamt), warten, regelstand);
        } catch (x) {
          r = { ausgang: 'abgelehnt', grund: x.message, nochmal: !(x instanceof HlAbgelehnt) };
          if (x.message === 'nicht angemeldet') hl.abbrechen = true;
        }
        if (r.ausgang === 'abgebrochen') { hl.offen.push(...buendel.slice(i)); break; }
        hlZaehle(e, r);
        if (r.ausgang === 'neu' && r.id && e.darktable) await hlDarktable(r.id, e.darktable);
        // Der Text der Beilage wird nicht mehr gebraucht – ausser für einen
        // neuen Versuch.
        if (r.ausgang !== 'abgelehnt') e.darktable = null;
        hl.fertig++;
      }
    }
  } finally {
    if (hl.abbrechen && !verworfen) hl.offen.push(...hl.warteschlange);
    if (verworfen) hl.gesamt -= hl.warteschlange.length;
    for (const e of hl.offen) hlBelege(e, 'offen');
    const abgebrochen = hl.abbrechen;
    hl.laeuft = false;
    hl.warteschlange = [];
    hl.ids = [...new Set(hl.ids)];
    hlMerkeIds();
    hlZeige(panne ? `${t('Abgebrochen')}: ${panne}` : abgebrochen ? t('Abgebrochen') : t('Fertig'), abgebrochen ? undefined : 1);
    // In der Vorschau abgebrochen, ehe etwas geschah: als wäre nichts gewesen.
    if (verworfen && !hl.beleg.size && !hl.fehler.length) hlZuruecksetzen();
  }
  // Die offene Fotokammer zeigt gleich, was dazukam.
  if (hl.kammer && typeof ladeKammer === 'function' && (location.hash || '').startsWith('#/fotokammer')) ladeKammer().catch(() => {});
  // Neues erscheint in der Zeitleiste.
  if (hl.neu) {
    zeitleiste.leeren();
    // Nicht unter einem offenen Betrachter: Er hängt am Index der Liste, und
    // Entf träfe ein anderes Foto als das gezeigte.
    if ((location.hash || '#/').replace(/^#\/?/, '') === '' && offen < 0) zeigeFotos().catch(() => {});
  }
}

function hlZuruecksetzen() {
  hlVerwirfGemerkte();
  Object.assign(hl, { neu: 0, da: 0, kammer: 0, uebersprungen: 0, fehler: [], offen: [], ids: [], beleg: new Map(), gesamt: 0, fertig: 0, ohneBeilage: false, ohneDarktable: false });
  $('hochladen-fehler').replaceChildren();
  $('hochladen-stand').hidden = true;
}

async function hlBeginne(roh) {
  if (!hl.laeuft) hlZuruecksetzen();
  const { dateien, rest } = hlSammle(roh);
  if (rest.length) await hlTakeoutRest(rest, dateien);
  await ladeHoch(dateien);
}

// Was zuletzt hochging, als eigene Ansicht (#/hochgeladen) – auch nach dem
// Neuladen der Seite, solange der Tab offen ist.
async function zeigeHochgeladen() {
  let ids = hl.ids;
  if (!ids.length) {
    try { ids = JSON.parse(sessionStorage.getItem(HL_MERKER_IDS) || '[]'); } catch (_) { ids = []; }
  }
  markiereNav('fotos');
  zeigeBereich(['raster']);
  let pos = 0;
  const mehr = async () => {
    const stueck = ids.slice(pos, pos + 300);
    const s = stueck.length ? await api('/api/v1/aufnahmen/liste', { methode: 'POST', json: { ids: stueck } }) : { aufnahmen: [] };
    // Erst nach dem Erfolg weiter, wie bei der Suche.
    pos += stueck.length;
    return { aufnahmen: s.aufnahmen, weiter: pos < ids.length ? 'mehr' : null };
  };
  const erste = await mehr();
  zeigeListe({ aufnahmen: erste.aufnahmen, mehr: erste.weiter ? mehr : null }, t('Gerade hochgeladen ({n})', { n: ids.length }));
  if (!ids.length) $('ende').textContent = t('Nichts hochgeladen.');
}

const hlOrdnerMoeglich = 'webkitdirectory' in document.createElement('input') && !matchMedia('(pointer: coarse)').matches;

$('hochladen').addEventListener('click', () => {
  // Am Telefon gibt es keine Ordner, dort öffnet es gleich die Mediathek.
  if (!hlOrdnerMoeglich) { $('hochladen-datei').click(); return; }
  waehle(t('Hochladen'), [
    { text: t('Dateien auswählen …'), hinweis: t('Fotos und Videos, mit XMP-Beilagen'), aktion: () => $('hochladen-datei').click() },
    { text: t('Ordner auswählen …'), hinweis: t('Mit allen Unterordnern; XMP-Beilagen kommen mit'), aktion: () => $('hochladen-ordner').click() },
  ]);
});
for (const id of ['hochladen-datei', 'hochladen-ordner']) {
  $(id).addEventListener('change', (e) => {
    const roh = hlAusListe(e.target.files);
    e.target.value = '';
    hlBeginne(roh).catch((x) => meldung(x.message));
  });
}
$('hochladen-abbrechen').addEventListener('click', () => { hl.abbrechen = true; });
$('hochladen-zu').addEventListener('click', hlZuruecksetzen);
$('hochladen-nochmal').addEventListener('click', () => {
  const nochmal = hlNochmalListe();
  hl.fehler = hl.fehler.filter((f) => !f.nochmal);
  hl.offen = [];
  hlZeigeFehler();
  // Die Zahlen bleiben; der Fortschritt zählt nur die neuen Versuche.
  hl.gesamt = 0;
  hl.fertig = 0;
  ladeHoch(nochmal);
});
$('hochladen-ansehen').addEventListener('click', () => {
  if (location.hash === '#/hochgeladen') zeigeWeg(); else location.hash = '#/hochgeladen';
});
$('hochladen-album').addEventListener('click', () => zeigeAlbumDialog(hl.ids).catch((x) => meldung(x.message)));
$('hochladen-kammer').addEventListener('click', () => { location.hash = '#/fotokammer'; });
$('hochladen-beleg').addEventListener('click', hlZeigeBeleg);

// Ins Fenster ziehen – Dateien und Ordner, nur angemeldet.
const mitDateien = (e) => sitzung && e.dataTransfer && [...e.dataTransfer.types].includes('Files');
let ablageTiefe = 0;
window.addEventListener('dragenter', (e) => { if (!mitDateien(e)) return; e.preventDefault(); ablageTiefe++; $('ablage').hidden = false; });
window.addEventListener('dragover', (e) => { if (!mitDateien(e)) return; e.preventDefault(); e.dataTransfer.dropEffect = 'copy'; });
window.addEventListener('dragleave', (e) => { if (!mitDateien(e)) return; if (--ablageTiefe <= 0) { ablageTiefe = 0; $('ablage').hidden = true; } });
window.addEventListener('drop', (e) => {
  if (!mitDateien(e)) return;
  e.preventDefault();
  ablageTiefe = 0;
  $('ablage').hidden = true;
  // Die Einträge gleich holen: Nach dem Ereignis sind sie leer.
  const items = [...(e.dataTransfer.items || [])].filter((i) => i.kind === 'file');
  const eintraege = items.map((i) => (typeof i.webkitGetAsEntry === 'function' ? i.webkitGetAsEntry() : null));
  const roh = !eintraege.length || eintraege.some((x) => !x)
    ? Promise.resolve(hlAusListe(e.dataTransfer.files))
    : hlAusEintraegen(eintraege);
  roh.then(hlBeginne).catch((x) => meldung(x.message));
});
