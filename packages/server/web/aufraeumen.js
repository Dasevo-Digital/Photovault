'use strict';

// --- Aufräumen (#723) ---------------------------------------------------------
//
// Dieselben Listen wie am Rechner und auf dem Telefon: Bildschirmfotos,
// Empfangenes, Unscharfes, die größten Videos und Monat für Monat. Die
// Listen rechnet der Server (/api/v1/aufraeumen); entschieden wird über die
// Befehle wie überall, darum zeigen alle Geräte denselben Stand.
//
// Je Foto: Behalten (→ oder B, nach rechts wischen) merkt es sich die
// Liste, und sie bietet es nicht wieder an. Archiv (↑ oder A, nach oben)
// gilt sofort. Papierkorb (← oder Entf, nach links) merkt nur vor – in den
// Papierkorb kommt erst etwas nach der Rückfrage am Ende. ↓ oder die
// Leertaste heben ein Foto für später auf, Z nimmt die letzte Entscheidung
// zurück. Wer die Seite vorher verlässt, verwirft die Vormerkungen; es ist
// nichts gelöscht.

const AUFR_LISTEN = [
  { liste: 'bildschirmfotos', titel: 'Bildschirmfotos', text: 'Nach dem Dateinamen oder PNG ohne Kameradaten' },
  { liste: 'empfangen', titel: 'Empfangenes', text: 'Bilder aus Messengern und alles ohne Kameradaten' },
  { liste: 'unscharf', titel: 'Unscharfes', text: 'Das unschärfste Foto zuerst' },
  { liste: 'grosseVideos', titel: 'Größte Videos', text: 'Das größte Video zuerst' },
];

let aufr = null;

const aufrAnzahl = (n) => (n === 1 ? t('1 Aufnahme') : t('{n} Aufnahmen', { n }));

const aufrMonatsname = (jahr, monat) => new Date(jahr, monat - 1, 1)
  .toLocaleDateString(GEBIET, { month: 'long', year: 'numeric' });

async function zeigeAufraeumen(liste, jahr, monat) {
  markiereNav('aufraeumen');
  zeigeBereich(['aufraeumen']);
  $('aufr-hinweis').textContent = '';
  if (liste) await aufrDurchsehen(liste, jahr, monat);
  else await aufrUebersicht();
}

async function aufrUebersicht() {
  aufr = null;
  $('aufr-titel').textContent = t('Aufräumen');
  const ziel = $('aufr-inhalt');
  ziel.replaceChildren(el('p', 'leise', t('Wird geladen …')));
  const d = await api('/api/v1/aufraeumen');
  ziel.replaceChildren(el('p', null, t('Listen zum Durchsehen: Bildschirmfotos, Empfangenes, Unscharfes, die größten Videos und Monat für Monat. Je Foto behalten, ins Archiv oder in den Papierkorb.')));
  for (const l of AUFR_LISTEN) {
    const z = d.listen[l.liste] || { anzahl: 0, bytes: 0 };
    const karte = el('a', 'aufr-karte');
    karte.href = `#/aufraeumen/${l.liste}`;
    karte.append(el('strong', null, t(l.titel)), el('span', 'leise', t(l.text)), el('span', null, `${aufrAnzahl(z.anzahl)} · ${groesseText(z.bytes)}`));
    if (!z.anzahl) karte.classList.add('leer');
    ziel.append(karte);
  }
  ziel.append(el('h3', null, t('Monat für Monat')), el('p', 'leise', t('Alles aus einem Monat, der älteste zuerst')));
  if (!d.monate.length) ziel.append(el('p', 'leise', t('Hier ist nichts mehr durchzusehen.')));
  for (const m of d.monate) {
    const zeile = el('a', 'aufr-karte');
    zeile.href = `#/aufraeumen/monat/${m.jahr}/${m.monat}`;
    zeile.append(el('strong', null, aufrMonatsname(m.jahr, m.monat)), el('span', null, aufrAnzahl(m.anzahl)));
    ziel.append(zeile);
  }
}

async function aufrDurchsehen(liste, jahr, monat) {
  const eintrag = AUFR_LISTEN.find((l) => l.liste === liste);
  $('aufr-titel').textContent = liste === 'monat' && jahr && monat
    ? aufrMonatsname(Number(jahr), Number(monat))
    : t(eintrag ? eintrag.titel : 'Aufräumen');
  const frage = liste === 'monat' ? `?jahr=${encodeURIComponent(jahr)}&monat=${encodeURIComponent(monat)}` : '';
  const d = await api(`/api/v1/aufraeumen/${encodeURIComponent(liste)}${frage}`);
  aufr = { liste, posten: d.aufnahmen, entscheide: [], weg: null, arbeit: false };
  aufrZeichne();
}

const aufrVorgemerkt = () => aufr.entscheide
  .map((e, i) => (e === 'papierkorb' ? aufr.posten[i] : null))
  .filter(Boolean);
const aufrAnzahlVon = (art) => aufr.entscheide.filter((e) => e === art).length;
const aufrBytes = () => aufrVorgemerkt().reduce((s, a) => s + (a.bytes || 0), 0);

function aufrKnopf(text, klasse, beiKlick) {
  const k = el('button', klasse, text);
  k.type = 'button';
  k.disabled = aufr.arbeit;
  k.addEventListener('click', beiKlick);
  return k;
}

function aufrZeichne() {
  const ziel = $('aufr-inhalt');
  const i = aufr.entscheide.length;
  const a = aufr.posten[i];
  const leiste = el('div', 'aufr-leiste');
  const zurueck = aufrKnopf(t('Rückgängig'), null, () => aufrRueckgaengig());
  zurueck.disabled = aufr.arbeit || !i || aufr.weg !== null;
  leiste.append(zurueck);
  if (a) leiste.append(el('span', 'leise', t('{nummer} von {gesamt}', { nummer: i + 1, gesamt: aufr.posten.length })));
  if (!a) {
    ziel.replaceChildren(leiste, aufrBilanz());
    return;
  }
  const bild = el('div', 'aufr-bild');
  const img = el('img');
  img.alt = a.name || '';
  img.src = a.art === 'video' ? miniaturUrl(a.id, a.stand) : aufnahmeUrl(a.id, 'ansicht', a.stand);
  bild.append(img);
  let start = null;
  bild.addEventListener('pointerdown', (e) => { start = { x: e.clientX, y: e.clientY }; });
  bild.addEventListener('pointerup', (e) => {
    if (!start) return;
    const dx = e.clientX - start.x;
    const dy = e.clientY - start.y;
    start = null;
    if (Math.max(Math.abs(dx), Math.abs(dy)) < 60) return;
    if (Math.abs(dy) > Math.abs(dx)) { if (dy < 0) aufrEntscheide('archiv'); return; }
    aufrEntscheide(dx > 0 ? 'behalten' : 'papierkorb');
  });
  const knoepfe = el('div', 'aufr-knoepfe');
  knoepfe.append(
    aufrKnopf(t('Papierkorb'), null, () => aufrEntscheide('papierkorb')),
    aufrKnopf(t('Später'), null, () => aufrEntscheide('spaeter')),
    aufrKnopf(t('Archiv'), null, () => aufrEntscheide('archiv')),
    aufrKnopf(t('Behalten'), 'haupt', () => aufrEntscheide('behalten')),
  );
  const teile = [leiste, bild, el('p', 'leise', `${a.name} · ${groesseText(a.bytes || 0)}`), knoepfe];
  const vorgemerkt = aufrVorgemerkt();
  if (vorgemerkt.length) teile.push(aufrAbschluss(vorgemerkt));
  teile.push(el('p', 'leise', t('Tasten: → behalten, ↑ Archiv, ← oder Entf Papierkorb, ↓ später, Z rückgängig. Oder wischen: rechts, oben, links.')));
  ziel.replaceChildren(...teile);
}

function aufrAbschluss(vorgemerkt) {
  const zeile = el('p', 'aufr-vorgemerkt');
  zeile.append(
    el('span', null, `${t('Für den Papierkorb vorgemerkt')}: ${vorgemerkt.length} · ${groesseText(aufrBytes())} `),
    aufrKnopf(t('In den Papierkorb legen'), 'haupt', () => aufrInDenPapierkorb()),
  );
  return zeile;
}

function aufrBilanz() {
  const box = el('div', 'aufr-bilanz');
  if (!aufr.posten.length) {
    box.append(el('h3', null, t('Hier ist nichts mehr durchzusehen.')));
    return box;
  }
  box.append(
    el('h3', null, t('Durchgesehen')),
    el('p', null, t('{behalten} behalten, {archiv} ins Archiv, {papierkorb} für den Papierkorb vorgemerkt.', {
      behalten: aufrAnzahlVon('behalten'), archiv: aufrAnzahlVon('archiv'), papierkorb: aufrAnzahlVon('papierkorb'),
    })),
  );
  const vorgemerkt = aufrVorgemerkt();
  if (aufr.weg === null && vorgemerkt.length) {
    box.append(aufrAbschluss(vorgemerkt));
    return box;
  }
  const bytes = aufrBytes();
  box.append(el('p', 'aufr-gewonnen', bytes > 0
    ? t('{groesse} gewonnen, sobald der Papierkorb geleert ist.', { groesse: groesseText(bytes) })
    : t('Kein Platz gewonnen: Nichts ging in den Papierkorb.')));
  if (aufr.weg && aufr.weg.length) {
    box.append(aufrKnopf(t('Rückgängig'), null, async () => {
      await aufrArbeit(() => befehl('ausDemPapierkorb', { ids: aufr.weg }));
      aufr.weg = null;
      aufrZeichne();
    }));
  }
  const weiter = el('a', null, t('Zur Übersicht'));
  weiter.href = '#/aufraeumen';
  box.append(el('p', null), weiter);
  return box;
}

async function aufrArbeit(was) {
  if (aufr.arbeit) return false;
  aufr.arbeit = true;
  try {
    await was();
    return true;
  } catch (x) {
    $('aufr-hinweis').textContent = x.message;
    return false;
  } finally {
    aufr.arbeit = false;
  }
}

async function aufrEntscheide(art) {
  if (!aufr || aufr.weg !== null) return;
  const a = aufr.posten[aufr.entscheide.length];
  if (!a) return;
  const ok = await aufrArbeit(async () => {
    if (art === 'behalten') await befehl('aufraeumenBehalten', { ids: [a.id], liste: aufr.liste });
    if (art === 'archiv') await befehl('archivSetzen', { ids: [a.id], an: true });
  });
  if (!ok) return;
  aufr.entscheide.push(art);
  aufrZeichne();
}

async function aufrRueckgaengig() {
  if (!aufr || !aufr.entscheide.length || aufr.weg !== null) return;
  const i = aufr.entscheide.length - 1;
  const art = aufr.entscheide[i];
  const a = aufr.posten[i];
  const ok = await aufrArbeit(async () => {
    if (art === 'behalten') await befehl('aufraeumenBehalten', { ids: [a.id], liste: aufr.liste, an: false });
    if (art === 'archiv') await befehl('archivSetzen', { ids: [a.id], an: false });
  });
  if (!ok) return;
  aufr.entscheide.pop();
  aufrZeichne();
}

async function aufrInDenPapierkorb() {
  const ids = aufrVorgemerkt().map((a) => a.id);
  if (!ids.length || aufr.weg !== null) return;
  const frage = t('{anzahl} in den Papierkorb legen? Sobald er geleert ist, werden {groesse} frei.', { anzahl: aufrAnzahl(ids.length), groesse: groesseText(aufrBytes()) });
  if (!confirm(frage)) return;
  if (!(await aufrArbeit(() => befehl('inDenPapierkorb', { ids })))) return;
  aufr.weg = ids;
  // Der Rest der Liste bleibt für ein anderes Mal.
  aufr.posten = aufr.posten.slice(0, aufr.entscheide.length);
  aufrZeichne();
}

document.addEventListener('keydown', (e) => {
  if (!aufr || $('bereich-aufraeumen').hidden) return;
  if (e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement) return;
  if (e.metaKey || e.ctrlKey || e.altKey) {
    if (e.key === 'z') { e.preventDefault(); aufrRueckgaengig(); }
    return;
  }
  const art = {
    ArrowRight: 'behalten', b: 'behalten',
    ArrowUp: 'archiv', a: 'archiv',
    ArrowLeft: 'papierkorb', Delete: 'papierkorb', Backspace: 'papierkorb',
    ArrowDown: 'spaeter', ' ': 'spaeter',
  }[e.key];
  if (e.key === 'z') { e.preventDefault(); aufrRueckgaengig(); return; }
  if (!art) return;
  e.preventDefault();
  aufrEntscheide(art);
});
