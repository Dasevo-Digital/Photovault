"""Explizit freizugebende Wartung; keine Serverzugriffe beim Import."""
import hashlib
import json
import os
import shlex
import subprocess
import time
import uuid
from pathlib import Path

GB = 1024 ** 3


def _ssh_optionen(ziele):
    return ['-i', os.path.expanduser(ziele['server_schluessel']), '-o',
            'UserKnownHostsFile=' + os.path.expanduser(ziele['server_known_hosts']),
            '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10']


def _fern_code():
    return Path(__file__).with_name('server_wartung_fern.py').read_text()


def _daten(ziele):
    daten = ziele.get('server_daten')
    if not isinstance(daten, str) or not daten.startswith('/') or daten == '/':
        raise SystemExit('server_daten muss den zuvor inventarisierten absoluten Datenordner nennen.')
    return daten


def fern(ziele, args):
    """Führt eine Aktion des Fernmoduls aus und liefert dessen JSON-Antwort (letzte Zeile)."""
    r = subprocess.run(['ssh', *_ssh_optionen(ziele), ziele['server_ssh'], 'python3 - ' + shlex.quote(json.dumps(args))],
                       input=_fern_code(), text=True, capture_output=True)
    if r.returncode != 0:
        fehler = r.stderr.strip().splitlines()
        raise SystemExit('Serverabfrage „' + str(args.get('aktion', '?')) + '“ fehlgeschlagen'
                         + (': ' + fehler[-1] if fehler else '.'))
    zeilen = r.stdout.strip().splitlines()
    if not zeilen:
        raise SystemExit('Serverabfrage ohne Antwort.')
    return json.loads(zeilen[-1])


def bestand(ziele, paket):
    """Nur lesend: Platz, Sicherungsbedarf für dieses Paket und Rückfallkopien (#585)."""
    return fern(ziele, {'aktion': 'bestand', 'daten': _daten(ziele), 'paketgroesse': paket.stat().st_size})


def aufraeumen(ziele, kennungen):
    """Löscht genau die genannten Rückfallkopien; der Aufrufer hat sie zuvor bestätigen lassen."""
    return fern(ziele, {'aktion': 'aufraeumen', 'daten': _daten(ziele), 'kennungen': list(kennungen)})


def gb(anzahl):
    return ('%.1f' % (anzahl / GB)).replace('.', ',') + ' GB'


def _platz(orte):
    werte = {(o['frei'], o['gesamt']) for o in orte.values()}
    if len(werte) == 1:
        frei, gesamt = werte.pop()
        return 'Frei an ' + ', '.join(orte) + ': ' + gb(frei) + ' von ' + gb(gesamt) + '.'
    return 'Frei: ' + '; '.join(ort + ' ' + gb(o['frei']) + ' von ' + gb(o['gesamt']) for ort, o in orte.items()) + '.'


def _bedarf(b):
    def noetig(umfang):
        return gb(umfang * 2 + b['zusatz'])
    return ('Sicherung und Rückweg brauchen das Doppelte des Umfangs plus ' + gb(b['zusatz']) + ' Reserve. '
            + 'Vollsicherung ' + gb(b['voll']) + ', nötig ' + noetig(b['voll']) + ': '
            + ('passt' if b['umfang'] == 'voll' else 'passt nicht') + '; '
            + 'Zustandssicherung ' + gb(b['zustand']) + ', nötig ' + noetig(b['zustand']) + ': '
            + ('passt' if b['umfang'] else 'passt nicht, es fehlen ' + gb(b['fehlt'])) + '.')


def _kopie(nummer, k, juengste):
    zeit = time.strftime('%d.%m.%Y %H:%M', time.localtime(k['zeit'])) if k['zeit'] else 'ohne Datum      '
    was = 'vor dem Update auf ' + k['version'] if k['version'] else 'Fassung unbekannt'
    hinweise = []
    if not k['programm']:
        hinweise.append('nur Sicherung')
    if not k['sicherung']:
        hinweise.append('nur Vorprogramm')
    if juengste:
        hinweise.append('jüngste, aktueller Rückweg')
    return ('  %2d  %s…  %s  %8s  %s' % (nummer, k['kennung'][:8], zeit, gb(k['groesse']), was)
            + ('  [' + ', '.join(hinweise) + ']' if hinweise else ''))


def bericht(stand):
    """Zeilen der Platzmeldung vor dem Update (#585)."""
    zeilen = [_platz(stand['bedarf']['orte']), _bedarf(stand['bedarf'])]
    kopien = stand['kopien']
    if kopien:
        zeilen.append('Rückfallkopien auf dem Server (' + str(len(kopien)) + ', zusammen '
                      + gb(sum(k['groesse'] for k in kopien)) + '):')
        zeilen.extend(_kopie(i + 1, k, i == len(kopien) - 1) for i, k in enumerate(kopien))
    else:
        zeilen.append('Keine Rückfallkopien auf dem Server.')
    return zeilen


def auswahl(antwort, anzahl):
    """Nummern aus der Antwort; „alte“ = alle außer der jüngsten; leer = keine; None, wenn unverständlich."""
    text = antwort.strip().lower()
    if not text:
        return []
    if text == 'alte':
        return list(range(1, anzahl))
    nummern = []
    for teil in text.replace(',', ' ').split():
        if not teil.isdigit() or not 1 <= int(teil) <= anzahl or int(teil) in nummern:
            return None
        nummern.append(int(teil))
    return nummern


def aufraeumen_anbieten(ziele, stand, *, eingabe=input, ausgabe=print):
    """Bietet die Rückfallkopien zum Löschen an; gelöscht wird nur nach Auswahl und „ja“ (#585).

    Liefert die Serverantwort nach dem Löschen, sonst None.
    """
    kopien = stand['kopien']
    if not kopien:
        return None
    antwort = eingabe('Rückfallkopien löschen? Nummern mit Leerzeichen, „alte“ für alle außer der jüngsten, Enter für keine: ')
    nummern = auswahl(antwort, len(kopien))
    if nummern is None:
        ausgabe('Eingabe nicht verstanden; nichts gelöscht.')
        return None
    if not nummern:
        return None
    gewaehlt = [kopien[n - 1] for n in nummern]
    ausgabe('Zu löschen: ' + ', '.join(k['kennung'][:8] + '…' for k in gewaehlt)
            + ', zusammen ' + gb(sum(k['groesse'] for k in gewaehlt)) + '.')
    if eingabe('Zum Bestätigen „ja“ eingeben: ').strip().lower() != 'ja':
        ausgabe('Nichts gelöscht.')
        return None
    ergebnis = aufraeumen(ziele, [k['kennung'] for k in gewaehlt])
    ausgabe('Gelöscht: ' + ', '.join(ergebnis['geloescht']))
    ausgabe(_platz(ergebnis['orte']))
    return ergebnis


def vorbereiten(ziele, paket, *, eingabe=input, ausgabe=print):
    """Vor dem Update: Platz melden, Aufräumen anbieten, den Stand danach liefern (#585)."""
    stand = bestand(ziele, paket)
    for zeile in bericht(stand):
        ausgabe(zeile)
    if aufraeumen_anbieten(ziele, stand, eingabe=eingabe, ausgabe=ausgabe) is not None:
        stand = bestand(ziele, paket)
        ausgabe(_bedarf(stand['bedarf']))
    return stand


def nachbericht(ziele, paket, vorher, *, ausgabe=print):
    """Nach dem Update: Platz und die neue Rückfallkopie."""
    stand = bestand(ziele, paket)
    bekannt = {k['kennung'] for k in vorher['kopien']}
    ausgabe(_platz(stand['bedarf']['orte']))
    for k in stand['kopien']:
        if k['kennung'] not in bekannt:
            ausgabe('Neue Rückfallkopie ' + k['kennung'][:8] + '… (' + gb(k['groesse']) + ', '
                    + (k['umfang'] or 'Umfang unbekannt') + '); insgesamt ' + str(len(stand['kopien']))
                    + ' Rückfallkopien, ' + gb(sum(x['groesse'] for x in stand['kopien'])) + '.')
    return stand


def aktualisieren(ziele, paket, fassung):
    if not paket.is_file():
        raise SystemExit('Serverpaket fehlt.')
    daten = _daten(ziele)
    kennung = uuid.uuid4().hex
    mit = _ssh_optionen(ziele)
    name = '/tmp/pv-wartung-' + kennung + '.tar.gz'
    digest = hashlib.sha256()
    with paket.open('rb') as quelle:
        for block in iter(lambda: quelle.read(1024 * 1024), b''):
            digest.update(block)
    subprocess.run(['scp', '-q', *mit, str(paket), ziele['server_ssh'] + ':' + name], check=True)
    args = json.dumps({'aktion': 'aktualisieren', 'paket': name, 'sha256': digest.hexdigest(), 'daten': daten,
                       'fassung': fassung, 'kennung': kennung})
    subprocess.run(['ssh', *mit, ziele['server_ssh'], 'python3 - ' + shlex.quote(args)],
                   input=_fern_code(), text=True, check=True)
