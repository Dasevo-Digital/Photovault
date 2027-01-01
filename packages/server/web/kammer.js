'use strict';

// --- Fotokammer (#336) ---------------------------------------------------------
//
// Fotos, die schon auf dem Server liegen, aber erst nach „Freigeben“ in die
// Bibliothek kommen – bis dahin stehen sie nirgends sonst, nicht in der
// Zeitleiste, nicht in der Suche, nicht auf dem Handy. Hochladen legt sie
// hierher, wenn „Neue Uploads erst in die Fotokammer“ angehakt ist (siehe
// hochladen.js; der Haken gilt nur in diesem Browser), und aus der
// Zeitleiste kommen sie über „Fotokammer“ in der Auswahlleiste (#337).
//
// Sichten: Eine Kachel anklicken wählt sie aus, doppelt klicken zeigt das
// Foto gross. Dort blättern die Pfeiltasten, die Leertaste wählt aus, Esc
// schliesst. Danach die Auswahl freigeben – und mit „Auswahl umkehren“ den
// Rest verwerfen.
//
// Urteilen wie am Rechner und am Handy (#345, #358): Im grossen Bild
// vergeben 1 bis 5 Sterne (dieselbe Zahl noch einmal nimmt sie zurück,
// 0 ebenso), X lehnt ab und blättert weiter. Der Server merkt sich das je
// Foto; die Sterne kommen beim Freigeben mit in die Bibliothek. „Sichtung
// abschliessen“ gibt alles frei, was nicht abgelehnt ist, und verwirft
// danach das Abgelehnte – erst, wenn das Freigeben ganz geklappt hat.
//
// Bewerten und weiter (#790): Umschalt + Zahl oder Umschalt + X setzt das
// Urteil und zeigt gleich das nächste Foto. „Nach dem Bewerten weiter“ im
// grossen Bild tut das auch ohne Umschalt; den Schalter merkt sich jeder
// Browser selbst.

const kammer = { eintraege: [], auswahl: new Set(), offen: -1, arbeit: false, bytes: 0, urteileUnterwegs: new Set(), urteile: 0 };

// „1 Foto“, nicht „1 Fotos“.
const kammerFotos = (n) => (n === 1 ? t('1 Foto') : t('{n} Fotos', { n }));

// So viele auf einmal: Der Server importiert sie nacheinander, ein RAW
// braucht Sekunden, und ein Proxy davor wartet nicht ewig.
const KAMMER_STAPEL = 4;

async function zeigeKammer() {
  markiereNav('fotokammer');
  zeigeBereich(['fotokammer']);
  $('kammer-erst').checked = kammerAn();
  await ladeKammer();
}

async function ladeKammer() {
  const d = await api('/api/v1/kammer');
  kammer.eintraege = d.eintraege;
  kammer.bytes = d.bytes;
  const da = new Set(d.eintraege.map((e) => e.id));
  for (const id of [...kammer.auswahl]) if (!da.has(id)) kammer.auswahl.delete(id);
  zeichneKammer();
}

function zeichneKammer() {
  const ziel = $('kammer-raster');
  ziel.replaceChildren();
  const n = kammer.eintraege.length;
  $('kammer-hinweis').textContent = n === 0
    ? t('Die Fotokammer ist leer. Ist „Neue Uploads erst in die Fotokammer“ angehakt, landen hochgeladene Fotos zuerst hier.')
    : t('{fotos}, {g}. Klicken wählt aus, doppelt klicken zeigt das Foto groß.', { fotos: kammerFotos(n), g: groesse(kammer.bytes) });
  kammer.eintraege.forEach((e, i) => {
    const k = el('button', 'kammerkachel');
    k.type = 'button';
    k.title = e.name;
    k.dataset.id = e.id;
    // Ohne Masse hat der Server keine Vorschau machen können – dann gar
    // nicht erst nach einer fragen.
    if (e.breite) {
      const img = el('img');
      img.loading = 'lazy';
      img.alt = '';
      img.src = `/api/v1/kammer/${e.id}/miniatur`;
      img.addEventListener('error', () => img.replaceWith(el('span', 'ohne', e.name)));
      k.append(img);
    } else {
      k.append(el('span', 'ohne', e.name));
    }
    if (e.art === 'VIDEO') k.append(el('span', 'video', '▶'));
    zeichneUrteil(k, e);
    k.classList.toggle('gewaehlt', kammer.auswahl.has(e.id));
    k.addEventListener('click', () => { umschalteKammer(e.id); });
    k.addEventListener('dblclick', () => oeffneKammer(i));
    ziel.append(k);
  });
  kammerKnoepfe();
}

function zeichneUrteil(k, e) {
  k.classList.toggle('abgelehnt', !!e.abgelehnt);
  for (const alt of k.querySelectorAll('.sterne, .nein')) alt.remove();
  if (e.abgelehnt) k.append(el('span', 'nein', '✕'));
  else if (e.sterne > 0) k.append(el('span', 'sterne', '★'.repeat(e.sterne)));
}

// Wie am Handy: Sterne heben eine Ablehnung auf, Ablehnen nimmt die Sterne.
// Die Kachel zeigt das Urteil sofort; lehnt der Server ab, kommt das alte
// zurück.
async function urteile(e, urteil) {
  const vorher = { sterne: e.sterne || 0, abgelehnt: !!e.abgelehnt };
  Object.assign(e, urteil);
  zeigeUrteil(e);
  kammer.urteile++;
  const lauf = api('/api/v1/kammer/sichten', { methode: 'POST', json: { ids: [e.id], ...urteil } });
  kammer.urteileUnterwegs.add(lauf);
  try {
    await lauf;
  } catch (x) {
    Object.assign(e, vorher);
    zeigeUrteil(e);
    meldung(x.message, true);
  } finally {
    kammer.urteileUnterwegs.delete(lauf);
  }
}

function zeigeUrteil(e) {
  const k = document.querySelector(`.kammerkachel[data-id="${e.id}"]`);
  if (k) zeichneUrteil(k, e);
  kammerKnoepfe();
}

function vergibSterne(n) {
  const e = kammer.eintraege[kammer.offen];
  if (!e || kammer.arbeit) return;
  urteile(e, { sterne: (e.sterne || 0) === n ? 0 : n, abgelehnt: false });
}

function lehneAb() {
  const e = kammer.eintraege[kammer.offen];
  if (!e || kammer.arbeit) return;
  const jetzt = !e.abgelehnt;
  urteile(e, jetzt ? { abgelehnt: true, sterne: 0 } : { abgelehnt: false });
  if (jetzt) blaettereKammer(1);
}

// Setzt statt umzuschalten: Dieselbe Zahl noch einmal nähme die Sterne
// sonst weg, und wer weitergeht, sähe das nicht mehr.
function bewerteUndWeiter(urteil) {
  const e = kammer.eintraege[kammer.offen];
  if (!e || kammer.arbeit) return;
  urteile(e, urteil);
  blaettereKammer(1);
}

const KAMMER_WEITER_MERKER = 'pv-kammer-weiter';
let kammerWeiter = (() => { try { return localStorage.getItem(KAMMER_WEITER_MERKER) === '1'; } catch (_) { return false; } })();

function zeigeKammerWeiter() {
  const b = $('kammer-gross-weiter');
  b.classList.toggle('an', kammerWeiter);
  b.setAttribute('aria-pressed', String(kammerWeiter));
}

// Welche Urteilstaste gedrückt ist: 0 bis 5, 'x' oder null. Mit Umschalt
// meldet e.key das Zeichen über der Ziffer („!“, „§“ …), je Tastatur ein
// anderes; e.code bleibt die Lage der Taste.
function kammerTaste(e) {
  if (e.metaKey || e.ctrlKey || e.altKey) return null;
  if (e.key === 'x' || e.key === 'X') return 'x';
  if (e.shiftKey) {
    const lage = /^(?:Digit|Numpad)([0-5])$/.exec(e.code || '');
    return lage ? Number(lage[1]) : null;
  }
  return /^[0-5]$/.test(e.key) ? Number(e.key) : null;
}

function umschalteKammer(id) {
  if (!kammer.auswahl.delete(id)) kammer.auswahl.add(id);
  const k = document.querySelector(`.kammerkachel[data-id="${id}"]`);
  if (k) k.classList.toggle('gewaehlt', kammer.auswahl.has(id));
  kammerKnoepfe();
}

function kammerKnoepfe() {
  const n = kammer.auswahl.size;
  const alle = n > 0 && n === kammer.eintraege.length;
  $('kammer-alle').textContent = alle ? t('Keine auswählen') : t('Alle auswählen');
  $('kammer-alle').hidden = kammer.eintraege.length === 0;
  $('kammer-umkehren').hidden = kammer.eintraege.length === 0;
  $('kammer-freigeben').disabled = n === 0 || kammer.arbeit;
  $('kammer-verwerfen').disabled = n === 0 || kammer.arbeit;
  $('kammer-freigeben').textContent = n ? t('{n} freigeben', { n }) : t('Freigeben');
  $('kammer-verwerfen').textContent = n ? t('{n} verwerfen', { n }) : t('Verwerfen');
  $('kammer-abschliessen').hidden = !kammer.eintraege.some((e) => e.abgelehnt);
  $('kammer-abschliessen').disabled = kammer.arbeit;
  if (kammer.offen >= 0) zeigeKammerGross();
}

// Gibt [ids] in kleinen Stapeln frei; die Gründe der gescheiterten in
// [fehler]. Mit [ohneAbgelehnte] bleibt, was der Server beim Eintreffen
// als abgelehnt kennt – beim Abschliessen einer Sichtung (#396).
async function gibFrei(ids, ohneAbgelehnte = false) {
  let neu = 0;
  const fehler = [];
  try {
    for (let i = 0; i < ids.length; i += KAMMER_STAPEL) {
      // Gezählt ab 1 wie überall: das erste Foto des Stapels (bisher der
      // Index, also „0 von 6“).
      $('kammer-hinweis').textContent = t('Gebe frei … {i} von {n}', { i: i + 1, n: ids.length });
      const teil = { ids: ids.slice(i, i + KAMMER_STAPEL) };
      if (ohneAbgelehnte) teil.ohneAbgelehnte = true;
      const r = await api('/api/v1/kammer/freigeben', { methode: 'POST', json: teil });
      for (const e of r.ergebnisse) {
        if (e.ausgang === 'imported' || e.ausgang === 'duplicateSkipped') neu++;
        else if (e.ausgang !== 'abgelehnt') fehler.push(e.fehler || e.ausgang);
      }
    }
  } catch (x) {
    fehler.push(x.message);
  }
  return { neu, fehler };
}

function freigabeMeldung(neu, fehler, zusatz) {
  meldung([
    t('{n} in die Bibliothek übernommen', { n: neu }),
    ...(zusatz ? [zusatz] : []),
    ...(fehler.length ? [t('{n} nicht: {grund}', { n: fehler.length, grund: [...new Set(fehler)].join('; ') })] : []),
  ].join(' · '), fehler.length > 0);
}

async function kammerFreigeben() {
  const ids = kammer.eintraege.filter((e) => kammer.auswahl.has(e.id)).map((e) => e.id);
  if (!ids.length || kammer.arbeit) return;
  kammer.arbeit = true;
  kammerKnoepfe();
  let ergebnis = { neu: 0, fehler: [] };
  try {
    ergebnis = await gibFrei(ids);
  } finally {
    kammer.arbeit = false;
    kammer.auswahl.clear();
    // Neues erscheint in der Zeitleiste.
    if (ergebnis.neu) zeitleiste.leeren();
    await ladeKammer().catch(() => {});
  }
  freigabeMeldung(ergebnis.neu, ergebnis.fehler);
}

async function kammerAbschliessen() {
  if (kammer.arbeit) return;
  // Beschäftigt schon beim Warten: Ein zweiter Klick brächte sonst eine
  // zweite Rückfrage (#382).
  kammer.arbeit = true;
  kammerKnoepfe();
  // Freigegeben und verworfen wird nur, was hier schon zu sehen war: Was
  // inzwischen hinzukam, auch schon abgelehnt, hat niemand gesichtet und
  // bleibt in der Kammer. Den Stand aber frisch, denn ein anderes Gerät
  // kann anders geurteilt haben. Vorher die eigenen Urteile ankommen
  // lassen; begann beim Holen noch eines, noch einmal (#382).
  const gesehen = new Set(kammer.eintraege.map((e) => e.id));
  let frisch = false;
  for (let runde = 0; runde < 3; runde++) {
    await Promise.allSettled([...kammer.urteileUnterwegs]);
    const begonnen = kammer.urteile;
    try {
      await ladeKammer();
      frisch = true;
    } catch (_) {
      frisch = false;
      break;
    }
    if (begonnen === kammer.urteile && !kammer.urteileUnterwegs.size) break;
  }
  kammer.arbeit = false;
  kammerKnoepfe();
  // Ohne frischen Stand nicht weiter – verworfen ist endgültig. Und nicht,
  // wenn inzwischen eine andere Seite offen ist.
  if (!frisch) {
    meldung(t('Die Fotokammer liess sich nicht neu laden.'), true);
    return;
  }
  if (!location.hash.startsWith('#/fotokammer')) return;
  const weg = kammer.eintraege.filter((e) => e.abgelehnt && gesehen.has(e.id)).map((e) => e.id);
  const rest = kammer.eintraege.filter((e) => !e.abgelehnt && gesehen.has(e.id)).map((e) => e.id);
  if (!weg.length) return;
  const abgelehnt = weg.length === 1 ? t('1 abgelehntes Foto') : t('{n} abgelehnte Fotos', { n: weg.length });
  if (!confirm(rest.length
    ? t('{weg} endgültig verwerfen und {rest} in die Bibliothek übernehmen?', { weg: abgelehnt, rest: kammerFotos(rest.length) })
    : t('{weg} endgültig verwerfen?', { weg: abgelehnt }))) return;
  kammer.arbeit = true;
  kammerKnoepfe();
  let ergebnis = { neu: 0, fehler: [] };
  let verworfen = null;
  try {
    // Erst freigeben: Scheitert das, ist noch nichts verworfen.
    if (rest.length) ergebnis = await gibFrei(rest, true);
    if (!ergebnis.fehler.length) {
      verworfen = (await api('/api/v1/kammer/verwerfen', { methode: 'POST', json: { ids: weg, nurAbgelehnte: true } })).verworfen;
    }
  } catch (x) {
    ergebnis.fehler.push(x.message);
  } finally {
    kammer.arbeit = false;
    kammer.auswahl.clear();
    if (ergebnis.neu) zeitleiste.leeren();
    await ladeKammer().catch(() => {});
  }
  freigabeMeldung(ergebnis.neu, ergebnis.fehler, verworfen === null
    ? t('Abgelehntes bleibt, bis alles freigegeben ist')
    : t('{n} verworfen', { n: verworfen }));
}

async function kammerVerwerfen() {
  const ids = [...kammer.auswahl];
  if (!ids.length || kammer.arbeit) return;
  if (!confirm(ids.length === 1
    ? t('Ein Foto endgültig verwerfen? Die Fotokammer hat keinen Papierkorb – es liegt dann nur noch dort, woher es kam. Fotos aus der Zeitleiste bleiben bis zum Ablauf im Papierkorb.')
    : t('{n} Fotos endgültig verwerfen? Die Fotokammer hat keinen Papierkorb – sie liegen dann nur noch dort, woher sie kamen. Fotos aus der Zeitleiste bleiben bis zum Ablauf im Papierkorb.', { n: ids.length }))) return;
  kammer.arbeit = true;
  kammerKnoepfe();
  try {
    const r = await api('/api/v1/kammer/verwerfen', { methode: 'POST', json: { ids } });
    meldung(t('{n} verworfen', { n: r.verworfen }));
  } catch (x) {
    meldung(x.message, true);
  } finally {
    kammer.arbeit = false;
    kammer.auswahl.clear();
    await ladeKammer().catch(() => {});
  }
}

// --- Gross ansehen ---------------------------------------------------------------

function oeffneKammer(i) {
  kammer.offen = i;
  $('kammer-gross').hidden = false;
  zeigeKammerGross();
}

function schliesseKammer() {
  kammer.offen = -1;
  $('kammer-gross').hidden = true;
  $('kammer-gross-bild').removeAttribute('src');
}

function zeigeKammerGross() {
  const e = kammer.eintraege[kammer.offen];
  if (!e) { schliesseKammer(); return; }
  const bild = $('kammer-gross-bild');
  if (bild.dataset.id !== e.id) {
    bild.dataset.id = e.id;
    if (e.breite) bild.src = `/api/v1/kammer/${e.id}/vorschau`;
    else bild.removeAttribute('src');
  }
  const datum = new Date(e.datum);
  $('kammer-gross-titel').textContent = [
    e.name,
    datum.toLocaleString(GEBIET, { dateStyle: 'medium', timeStyle: 'short' }),
    e.modell,
    `${kammer.offen + 1} / ${kammer.eintraege.length}`,
  ].filter(Boolean).join(' · ');
  const gewaehlt = kammer.auswahl.has(e.id);
  $('kammer-gross-waehlen').textContent = gewaehlt ? t('✓ Ausgewählt (Leertaste)') : t('Auswählen (Leertaste)');
  $('kammer-gross-waehlen').classList.toggle('primaer', gewaehlt);
  const sterne = $('kammer-gross-sterne');
  if (!sterne.children.length) {
    for (let n = 1; n <= 5; n++) {
      const b = el('button', '', '★');
      b.type = 'button';
      b.title = n === 1 ? t('1 Stern (1)') : t('{n} Sterne ({n})', { n });
      b.addEventListener('click', () => vergibSterne(n));
      sterne.append(b);
    }
  }
  for (const [i, b] of [...sterne.children].entries()) b.classList.toggle('an', i < (e.sterne || 0));
  $('kammer-gross-ablehnen').classList.toggle('an', !!e.abgelehnt);
  $('kammer-gross-ablehnen').textContent = e.abgelehnt ? t('✕ Abgelehnt (X)') : t('Ablehnen (X)');
  // Das nächste schon holen, damit Blättern nicht wartet.
  const weiter = kammer.eintraege[kammer.offen + 1];
  if (weiter && weiter.breite) new Image().src = `/api/v1/kammer/${weiter.id}/vorschau`;
}

function blaettereKammer(schritt) {
  const neu = Math.min(Math.max(kammer.offen + schritt, 0), kammer.eintraege.length - 1);
  if (neu !== kammer.offen) { kammer.offen = neu; zeigeKammerGross(); }
}

$('kammer-alle').addEventListener('click', () => {
  if (kammer.auswahl.size === kammer.eintraege.length) kammer.auswahl.clear();
  else for (const e of kammer.eintraege) kammer.auswahl.add(e.id);
  zeichneKammer();
});
$('kammer-umkehren').addEventListener('click', () => {
  const neu = kammer.eintraege.map((e) => e.id).filter((id) => !kammer.auswahl.has(id));
  kammer.auswahl = new Set(neu);
  zeichneKammer();
});
$('kammer-freigeben').addEventListener('click', kammerFreigeben);
$('kammer-abschliessen').addEventListener('click', kammerAbschliessen);
$('kammer-gross-ablehnen').addEventListener('click', lehneAb);
$('kammer-verwerfen').addEventListener('click', kammerVerwerfen);
$('kammer-erst').addEventListener('change', (e) => kammerSetzen(e.target.checked));
$('kammer-gross-zu').addEventListener('click', schliesseKammer);
$('kammer-gross-zurueck').addEventListener('click', () => blaettereKammer(-1));
$('kammer-gross-vor').addEventListener('click', () => blaettereKammer(1));
$('kammer-gross-weiter').addEventListener('click', () => {
  kammerWeiter = !kammerWeiter;
  try { localStorage.setItem(KAMMER_WEITER_MERKER, kammerWeiter ? '1' : '0'); } catch (_) { /* privat */ }
  zeigeKammerWeiter();
});
zeigeKammerWeiter();
$('kammer-gross-waehlen').addEventListener('click', () => {
  const e = kammer.eintraege[kammer.offen];
  if (e) umschalteKammer(e.id);
});
document.addEventListener('keydown', (e) => {
  if (kammer.offen < 0) return;
  if (e.key === 'ArrowRight') { e.preventDefault(); blaettereKammer(1); }
  else if (e.key === 'ArrowLeft') { e.preventDefault(); blaettereKammer(-1); }
  else if (e.key === ' ') { e.preventDefault(); const x = kammer.eintraege[kammer.offen]; if (x) umschalteKammer(x.id); }
  else if (e.key === 'Escape') { e.preventDefault(); schliesseKammer(); }
  else {
    const taste = kammerTaste(e);
    if (taste === null) return;
    e.preventDefault();
    // Gehalten wiederholt sich die Taste: nicht Foto um Foto durch die
    // ganze Liste.
    if (e.repeat) return;
    if (e.shiftKey || kammerWeiter) {
      bewerteUndWeiter(taste === 'x' ? { abgelehnt: true, sterne: 0 } : { sterne: taste, abgelehnt: false });
    } else if (taste === 'x') lehneAb();
    else if (taste === 0) { const x = kammer.eintraege[kammer.offen]; if (x && x.sterne) urteile(x, { sterne: 0 }); } else vergibSterne(taste);
  }
});
