import base64
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import release

REPO = Path(__file__).resolve().parents[2]
ZIELE = {'windows_ssh': 'testwin', 'linux_ssh': 'testlinux'}


class Laeufer:
    """Ein gestellter Testrechner: merkt sich jeden Aufruf, antwortet auf
    ssh mit [antwort]."""

    def __init__(self, antwort, code=0):
        self.antwort, self.code, self.aufrufe = antwort, code, []

    def __call__(self, befehl):
        self.aufrufe.append(befehl)
        text = self.antwort if befehl[0] == 'ssh' else ''
        return subprocess.CompletedProcess(befehl, self.code if befehl[0] == 'ssh' else 0, text, '')

    def scp(self):
        return [a for a in self.aufrufe if a[0] == 'scp']


class Bereitlegen(unittest.TestCase):
    """Der Upload-Ordner auf den Testrechnern (#286)."""

    def setUp(self):
        self.ordner = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.ordner)
        (self.ordner / 'SHA256SUMS.txt').write_text('a' * 64 + '  x\n')

    def test_liegt_das_paket_dort_kommen_nur_die_summen(self):
        l = Laeufer('ZIEL Desktop/PhotoVault-Release-v1.2.3-Upload\nDA\n')
        release.fern_bereitlegen(ZIELE, 'linux', '1.2.3', self.ordner, runner=l)
        befehl = l.aufrufe[0][-1]
        self.assertIn('mkdir -p ~/Desktop/PhotoVault-Release-v1.2.3-Upload', befehl)
        self.assertIn('mv -f ~/Desktop/PhotoVault-1.2.3-x86_64.flatpak', befehl)
        self.assertEqual(l.scp(), [[
            'scp', '-q', str(self.ordner / 'SHA256SUMS.txt'),
            'testlinux:Desktop/PhotoVault-Release-v1.2.3-Upload/SHA256SUMS.txt',
        ]])

    def test_fehlt_es_dort_geht_es_von_hier_hinueber(self):
        (self.ordner / 'PhotoVault-1.2.3-windows-x64.zip').write_bytes(b'zip')
        l = Laeufer('ZIEL Desktop/PhotoVault-Release-v1.2.3-Upload\r\n')
        release.fern_bereitlegen(ZIELE, 'windows', '1.2.3', self.ordner, runner=l)
        ziele = [a[-1] for a in l.scp()]
        self.assertEqual(ziele, [
            'testwin:Desktop/PhotoVault-Release-v1.2.3-Upload/PhotoVault-1.2.3-windows-x64.zip',
            'testwin:Desktop/PhotoVault-Release-v1.2.3-Upload/SHA256SUMS.txt',
        ])
        code = base64.b64decode(l.aufrufe[0][-1].split('EncodedCommand ')[1]).decode('utf-16le')
        self.assertIn("GetFolderPath('Desktop')", code)
        self.assertIn('Move-Item', code)

    def test_fehlt_es_hier_und_dort_bricht_es_ab(self):
        l = Laeufer('ZIEL Desktop/PhotoVault-Release-v1.2.3-Upload\n')
        with self.assertRaises(SystemExit):
            release.fern_bereitlegen(ZIELE, 'linux', '1.2.3', self.ordner, runner=l)
        self.assertEqual(l.scp(), [])

    def test_ohne_ordner_dort_bricht_es_ab(self):
        l = Laeufer('', code=255)
        with self.assertRaises(SystemExit):
            release.fern_bereitlegen(ZIELE, 'linux', '1.2.3', self.ordner, runner=l)


class Wiederholen(unittest.TestCase):
    """Schritte, die aus dem Netz laden, versuchen es noch einmal (#294)."""

    def setUp(self):
        self.ordner = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.ordner)
        self.zaehler = self.ordner / 'n'
        # Scheitert zweimal, dann geht es. Als Liste: Ein Text liefe unter
        # Windows durch cmd.exe, nicht durch sh.
        self.befehl = [sys.executable, '-c',
                       'import pathlib, sys\n'
                       'p = pathlib.Path(sys.argv[1])\n'
                       'n = int(p.read_text()) + 1 if p.exists() else 1\n'
                       'p.write_text(str(n))\n'
                       'sys.exit(0 if n >= 3 else 1)\n',
                       str(self.zaehler)]

    def test_beim_dritten_mal_klappt_es(self):
        with unittest.mock.patch('release.time.sleep') as schlafen:
            release.lauf(self.befehl, cwd=self.ordner, versuche=3, pause=5)
        self.assertEqual(self.zaehler.read_text().strip(), '3')
        self.assertEqual(schlafen.call_count, 2)

    def test_ohne_versuche_bricht_es_gleich_ab(self):
        with unittest.mock.patch('release.time.sleep') as schlafen:
            with self.assertRaises(SystemExit):
                release.lauf(self.befehl, cwd=self.ordner)
        self.assertEqual(self.zaehler.read_text().strip(), '1')
        schlafen.assert_not_called()


class BasisImages(unittest.TestCase):
    """Was vor dem Server-Bau bereitliegen soll, folgt dem Dockerfile."""

    def test_aus_den_arg_vorgaben(self):
        d = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, d)
        (d / 'Dockerfile').write_text(
            'ARG DART_FASSUNG=9.8.7\nARG DEBIAN=forky-slim\nARG UBUNTU=99.04\n'
            'FROM dart:${DART_FASSUNG} AS bau\nFROM debian:${DEBIAN}\n')
        self.assertEqual(release.basis_images(d / 'Dockerfile'), ['dart:9.8.7', 'debian:forky-slim'])

    def test_das_echte_dockerfile(self):
        images = release.basis_images(REPO / 'packages/server/Dockerfile')
        self.assertEqual(len(images), 2)
        self.assertTrue(images[0].startswith('dart:'))


class PrePush(unittest.TestCase):
    """Ein Tag auf einem schon geprüften main-Commit läuft nicht noch
    einmal durch alle Tests (#287)."""

    def setUp(self):
        # Der Hook ist ein Bash-Skript für Mac und Linux. Unter Windows fände
        # dieser Aufruf die WSL-Hülle in System32 und liefe gar nicht.
        if os.name == 'nt':
            self.skipTest('Der Hook läuft nur auf Mac und Linux.')
        self.repo = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.repo)

        def git(*a):
            return subprocess.run(['git', *a], cwd=self.repo, check=True, text=True,
                                  capture_output=True).stdout.strip()

        self.git = git
        git('init', '-q', '-b', 'main')
        git('config', 'user.email', 'pruefung')
        git('config', 'user.name', 'test')
        (self.repo / '.githooks').mkdir()
        shutil.copy(REPO / '.githooks/pre-push', self.repo / '.githooks/pre-push')
        (self.repo / 'tool').mkdir()
        # Die Datenschutzprüfung als Attrappe, die sich meldet.
        pruefung = self.repo / 'tool/pruefe_repository_datenschutz.sh'
        pruefung.write_text('#!/bin/sh\necho DATENSCHUTZ\n')
        pruefung.chmod(0o755)
        git('add', '.')
        git('commit', '-q', '-m', 'eins')
        self.eins = git('rev-parse', 'HEAD')
        (self.repo / 'neu.txt').write_text('x')
        git('add', '.')
        git('commit', '-q', '-m', 'zwei')
        self.zwei = git('rev-parse', 'HEAD')
        # Was der Server hat: main bis „eins“.
        git('update-ref', 'refs/remotes/origin/main', self.eins)

    def hook(self, zeilen):
        umgebung = {k: v for k, v in os.environ.items() if not k.startswith('GIT_')}
        return subprocess.run(['bash', '.githooks/pre-push', 'origin', 'https://example.invalid/r.git'],
                              cwd=self.repo, input=zeilen, text=True, capture_output=True, env=umgebung)

    def test_marke_auf_geprueftem_commit_nur_datenschutz(self):
        self.git('tag', '-a', 'v1', '-m', 'eins', self.eins)
        tag = self.git('rev-parse', 'v1')
        r = self.hook(f'refs/tags/v1 {tag} refs/tags/v1 {"0" * 40}\n')
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn('DATENSCHUTZ', r.stderr)
        self.assertIn('nur Datenschutz', r.stderr)

    def test_marke_auf_neuem_commit_alle_pruefungen(self):
        self.git('tag', '-a', 'v2', '-m', 'zwei', self.zwei)
        tag = self.git('rev-parse', 'v2')
        r = self.hook(f'refs/tags/v2 {tag} refs/tags/v2 {"0" * 40}\n')
        # Die übrigen Schritte gibt es in diesem Repo nicht – dass der Hook
        # an ihnen scheitert, zeigt, dass er sie laufen lässt.
        self.assertNotIn('nur Datenschutz', r.stderr)
        self.assertIn('pre-push: python3', r.stderr)

    def test_main_immer_alle_pruefungen(self):
        r = self.hook(f'refs/heads/main {self.eins} refs/heads/main {self.eins}\n')
        self.assertNotIn('nur Datenschutz', r.stderr)
        self.assertIn('pre-push: python3', r.stderr)


class Notarisieren(unittest.TestCase):
    """Apple notarisiert das Mac-Paket (#319, #89, #382)."""

    ZIELE = {'mac_signatur': 'ABC', 'mac_notar_profil': 'pv-notar'}

    def laufe(self, antworten):
        """Spielt notarytool mit [antworten] nach – je Einreichung (stdout,
        stderr, Code) oder nur stdout; merkt sich jeden Aufruf."""
        aufrufe = []
        antworten = [a if isinstance(a, tuple) else (a, '', 0) for a in antworten]

        def run(befehl, **kw):
            aufrufe.append(befehl)
            aus, fehler, code = antworten.pop(0)
            return subprocess.CompletedProcess(befehl, code, aus, fehler)

        def lauf(befehl, **kw):
            aufrufe.append(befehl)
            return '' if kw.get('ausgabe') else 0

        with unittest.mock.patch('release.subprocess.run', side_effect=run), \
                unittest.mock.patch('release.lauf', side_effect=lauf), \
                unittest.mock.patch('release.time.sleep') as schlafen:
            try:
                release._notarisiere_mac('9.9.9', Path('/gibt/es/nicht'), self.ZIELE)
            except SystemExit as e:
                return aufrufe, schlafen, e
        return aufrufe, schlafen, None

    @staticmethod
    def art(aufrufe):
        return [' '.join(a[:3]) for a in aufrufe]

    def test_angenommen_heftet_das_ticket_an_und_packt_neu(self):
        aufrufe, _, fehler = self.laufe(['{"id": "x1", "status": "Accepted"}'])
        self.assertIsNone(fehler)
        self.assertIn('xcrun stapler staple', self.art(aufrufe))
        self.assertEqual(aufrufe[-1][0], 'ditto')

    def test_abgelehnt_holt_die_begruendung_und_schickt_nicht_noch_einmal(self):
        aufrufe, schlafen, fehler = self.laufe(['{"id": "x2", "status": "Invalid", "message": "nein"}'])
        self.assertIsNotNone(fehler)
        self.assertIn('Invalid', str(fehler))
        arten = self.art(aufrufe)
        self.assertEqual(arten.count('xcrun notarytool submit'), 1)
        self.assertIn('xcrun notarytool log', arten)
        self.assertNotIn('xcrun stapler staple', arten)
        schlafen.assert_not_called()

    def test_zeit_um_reicht_nicht_noch_einmal_ein(self):
        # Nach --timeout liegt das Paket weiter bei Apple: eine zweite
        # Einreichung wartete nur noch einmal sechs Stunden.
        aufrufe, schlafen, fehler = self.laufe([('{"id": "x5", "status": "In Progress"}', '', 1)])
        self.assertIsNotNone(fehler)
        self.assertIn('x5', str(fehler))
        self.assertEqual(self.art(aufrufe).count('xcrun notarytool submit'), 1)
        schlafen.assert_not_called()

    def test_ohne_einreichung_ein_zweiter_versuch_mit_grund(self):
        with unittest.mock.patch('builtins.print') as drucke:
            aufrufe, schlafen, fehler = self.laufe([
                ('', 'Error: No Keychain password item found for profile', 69),
                '{"id": "x3", "status": "Accepted"}',
            ])
        self.assertIsNone(fehler)
        self.assertEqual(self.art(aufrufe).count('xcrun notarytool submit'), 2)
        self.assertEqual(schlafen.call_count, 1)
        gedruckt = ' '.join(str(c.args[0]) for c in drucke.call_args_list if c.args)
        self.assertIn('Keychain password item', gedruckt, 'der Grund geht nicht verloren')

    def test_zweimal_ohne_einreichung_bricht_ab(self):
        aufrufe, _, fehler = self.laufe([('Fehler', '', 1), ('Fehler', '', 1)])
        self.assertIsNotNone(fehler)
        self.assertNotIn('xcrun stapler staple', self.art(aufrufe))

    def test_vorspann_vor_dem_json_zaehlt_nicht_als_keine_antwort(self):
        aufrufe, schlafen, fehler = self.laufe(['Waiting...\n{"id": "x4", "status": "Accepted"}\n'])
        self.assertIsNone(fehler)
        self.assertEqual(self.art(aufrufe).count('xcrun notarytool submit'), 1)
        schlafen.assert_not_called()

    def test_langer_lauf_ohne_kennung_reicht_nicht_noch_einmal_ein(self):
        uhr = iter([0, 7200, 7200, 7200])
        with unittest.mock.patch('release.time.monotonic', side_effect=lambda: next(uhr)):
            aufrufe, schlafen, fehler = self.laufe([('', 'Verbindung weg', 1)])
        self.assertIsNotNone(fehler)
        self.assertEqual(self.art(aufrufe).count('xcrun notarytool submit'), 1)
        schlafen.assert_not_called()

    def test_json_mit_nachspann_und_verschachtelt(self):
        self.assertEqual(release._letztes_json('{\n "id": "a",\n "status": "Accepted"\n}\nfertig')['status'], 'Accepted')
        self.assertEqual(release._letztes_json('{"id": "a", "x": {"status": "innen"}, "status": "Accepted"}')['status'], 'Accepted')

    def test_json_auch_eingerueckt_nach_vorspann(self):
        self.assertEqual(release._letztes_json('{\n  "status": "Invalid"\n}')['status'], 'Invalid')
        self.assertEqual(release._letztes_json('Warte …\n{\n  "id": "a",\n  "status": "Accepted"\n}\n')['id'], 'a')
        self.assertEqual(release._letztes_json('kein json'), {})

    def test_ohne_profil_bleibt_es_unnotarisiert(self):
        with unittest.mock.patch('release.lauf') as lauf:
            release._notarisiere_mac('9.9.9', Path('/x'), {'mac_signatur': 'ABC'})
        lauf.assert_not_called()


class MacBau(unittest.TestCase):
    """Ein halbes Mac-Paket bleibt nicht liegen (#382)."""

    def setUp(self):
        self.u = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.u)

    def baue(self, scheitern):
        (self.u / 'PhotoVault-9.9.9-macos.zip').write_text('alt')
        (self.u / 'Photo Vault.app').mkdir()

        def lauf(befehl, **kw):
            if isinstance(befehl, list) and befehl[:2] == ['rm', '-rf']:
                for p in befehl[2:]:
                    shutil.rmtree(p, ignore_errors=True) if Path(p).is_dir() else Path(p).unlink(missing_ok=True)
            if isinstance(befehl, str) and befehl.startswith('ps'):
                return ''
            return '' if kw.get('ausgabe') else 0

        def packe(fassung, u):
            (u / f'PhotoVault-{fassung}-macos.zip').write_text('signiert, nicht notarisiert')
            (u / 'Photo Vault.app').mkdir(exist_ok=True)

        with unittest.mock.patch('release.lauf', side_effect=lauf), \
                unittest.mock.patch('release._signiere_mac'), \
                unittest.mock.patch('release._packe_mac', side_effect=packe), \
                unittest.mock.patch('release._notarisiere_mac', side_effect=scheitern):
            release._baue_mac('9.9.9', self.u, {})

    def test_scheitert_die_notarisierung_liegt_nichts_da(self):
        with self.assertRaises(SystemExit):
            self.baue(SystemExit('abgelehnt'))
        self.assertFalse((self.u / 'PhotoVault-9.9.9-macos.zip').exists())
        self.assertFalse((self.u / 'Photo Vault.app').exists())

    def test_auch_bei_ctrl_c(self):
        with self.assertRaises(KeyboardInterrupt):
            self.baue(KeyboardInterrupt())
        self.assertFalse((self.u / 'PhotoVault-9.9.9-macos.zip').exists())


class Entwurf(unittest.TestCase):
    """Was im Entwurf schon liegt, bleibt nur, wenn es dasselbe ist (#382)."""

    def setUp(self):
        self.u = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.u)
        (self.u / 'RELEASE-TEXT-v9.9.9.md').write_text('# Photo Vault 9.9.9')
        self.mac = 'PhotoVault-9.9.9-macos.zip'
        (self.u / self.mac).write_bytes(b'neu notarisiert!')

    def laufe(self, oben_summe, entwurf=True, groesse=None, extra=(), nachtragen=False, lokale_summe=None,
              pruefen=False, anhang=None):
        import hashlib
        lokal = hashlib.sha256((self.u / self.mac).read_bytes()).hexdigest()
        (self.u / 'SHA256SUMS.txt').write_text(f'{lokale_summe or lokal}  {self.mac}\n')
        rel = {'id': 7, 'draft': entwurf, 'assets': [
            {'id': 1, 'name': self.mac, 'size': groesse or (self.u / self.mac).stat().st_size},
            {'id': 2, 'name': 'SHA256SUMS.txt', 'size': 90, 'browser_download_url': 'x'},
            *extra,
        ]}
        anfragen = []

        def gitea(z, pfad, daten=None, methode=None, kopf=None, tok=None):
            anfragen.append((methode or 'GET', pfad.split('?')[0]))
            if pfad == '/releases/tags/v9.9.9':
                return 200, rel
            if methode == 'POST':
                return 201, {'size': 1}
            if methode == 'DELETE':
                return 204, None
            return 200, rel

        summe = lokal if oben_summe == 'gleich' else 'f' * 64
        with unittest.mock.patch('release.ziele', return_value={}), \
                unittest.mock.patch('release.pruefe_releasepakete'), \
                unittest.mock.patch('release.release_dateien',return_value=[self.mac]), \
                unittest.mock.patch('release.lauf'), \
                unittest.mock.patch('release.token', return_value='t'), \
                unittest.mock.patch('release.upload_ordner', return_value=self.u), \
                unittest.mock.patch('release.gitea', side_effect=gitea), \
                unittest.mock.patch('release._lade_anhang', return_value=f'{summe}  {self.mac}\n'), \
                unittest.mock.patch('release._sha256_anhang',
                                    return_value=hashlib.sha256(anhang or (self.u / self.mac).read_bytes()).hexdigest()):
            try:
                release.entwurf(unittest.mock.Mock(fassung='9.9.9', nachtragen=nachtragen, pruefen=pruefen))
            except SystemExit as e:
                return anfragen, e
        return anfragen, None

    def test_gleich_bleibt(self):
        anfragen, fehler = self.laufe('gleich')
        self.assertIsNone(fehler)
        self.assertNotIn(('DELETE', '/releases/7/assets/1'), anfragen)
        self.assertNotIn(('DELETE', '/releases/7/assets/2'), anfragen)

    def test_gleich_gross_aber_anders_wird_ersetzt(self):
        anfragen, fehler = self.laufe('anders')
        self.assertIsNone(fehler)
        self.assertIn(('DELETE', '/releases/7/assets/1'), anfragen)
        self.assertIn(('DELETE', '/releases/7/assets/2'), anfragen)

    def test_veroeffentlicht_wird_nichts_ersetzt(self):
        anfragen, fehler = self.laufe('anders', entwurf=False)
        self.assertIsNotNone(fehler)
        self.assertNotIn('DELETE', [m for m, _ in anfragen])
        self.assertNotIn('POST', [m for m, _ in anfragen])
        self.assertNotIn('PATCH', [m for m, _ in anfragen], 'auch der Text bleibt')

    def test_veroeffentlicht_ohne_nachtragen_nicht_einmal_gleiches(self):
        anfragen, fehler = self.laufe('gleich', entwurf=False)
        self.assertIsNotNone(fehler)
        self.assertEqual([m for m, _ in anfragen], ['GET'])

    def test_nachtragen_legt_fehlendes_dazu_ohne_neuen_text(self):
        flatpak = 'PhotoVault-9.9.9-x86_64.flatpak'
        (self.u / flatpak).write_bytes(b'neu')
        anfragen, fehler = self.laufe('gleich', entwurf=False, nachtragen=True)
        self.assertIsNone(fehler)
        self.assertIn(('POST', '/releases/7/assets'), anfragen)
        self.assertNotIn(('DELETE', '/releases/7/assets/1'), anfragen, 'das Mac-Paket bleibt')
        self.assertNotIn('PATCH', [m for m, _ in anfragen])

    def test_veraltetes_paket_im_entwurf_kommt_weg(self):
        # Hier nicht mehr gebaut (etwa nach einem gescheiterten Neubau):
        # Es darf nicht mitveröffentlicht werden.
        alt = {'id': 3, 'name': 'PhotoVault-9.9.9-windows-x64.zip', 'size': 5}
        anfragen, fehler = self.laufe('gleich', extra=(alt,))
        self.assertIsNone(fehler)
        self.assertIn(('DELETE', '/releases/7/assets/3'), anfragen)

    def test_von_hand_ersetzte_datei_faellt_auf(self):
        # Die SHA256SUMS.txt hier ist veraltet, die Datei gleich gross:
        # Gerechnet wird aus der Datei.
        import hashlib
        alt = hashlib.sha256((self.u / self.mac).read_bytes()).hexdigest()
        (self.u / self.mac).write_bytes(b'neu notarisiert?')
        neu = hashlib.sha256(b'neu notarisiert?').hexdigest()
        # Oben liegt die alte Fassung, und die SHA256SUMS.txt hier nennt
        # noch deren Summe – beide gleich gross.
        with unittest.mock.patch('builtins.print'):
            anfragen, fehler = self.laufe('gleich', lokale_summe=alt)
        self.assertIsNone(fehler)
        self.assertEqual(release.summen_lesen((self.u / 'SHA256SUMS.txt').read_text())[self.mac], neu)

    def test_pruefen_ersetzt_einen_anderen_anhang(self):
        # Gleich gross und richtig genannt, die Bytes oben aber andere: Nur
        # mit --pruefen fällt das auf, und dann wird ersetzt (#395).
        anfragen, fehler = self.laufe('gleich', anhang=b'anders notariert')
        self.assertIsNone(fehler)
        self.assertNotIn(('DELETE', '/releases/7/assets/1'), anfragen)
        anfragen, fehler = self.laufe('gleich', pruefen=True, anhang=b'anders notariert')
        self.assertIsNone(fehler)
        self.assertIn(('DELETE', '/releases/7/assets/1'), anfragen)

    def test_pruefen_laesst_gleiches(self):
        anfragen, fehler = self.laufe('gleich', pruefen=True)
        self.assertIsNone(fehler)
        self.assertNotIn(('DELETE', '/releases/7/assets/1'), anfragen)

    def test_summen_lesen(self):
        self.assertEqual(release.summen_lesen('a' * 64 + '  x.zip\nunsinn\n' + 'b' * 64 + ' *y.zip\n'),
                         {'x.zip': 'a' * 64, 'y.zip': 'b' * 64})



class Veroeffentlichen(unittest.TestCase):
    """Nichts freigeben, was nicht genau dem Upload-Ordner entspricht (#382)."""

    def setUp(self):
        self.u = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.u)
        self.mac = 'PhotoVault-9.9.9-macos.zip'
        (self.u / self.mac).write_bytes(b'paket')

    def laufe(self, summe=None, extra=(), anhang=b'paket', nicht_geladen=None):
        import hashlib
        h = summe or hashlib.sha256(b'paket').hexdigest()
        if nicht_geladen:
            anhang_summe = {'side_effect': release.AnhangNichtGeladen(nicht_geladen)}
        else:
            anhang_summe = {'return_value': hashlib.sha256(anhang).hexdigest()}
        rel = {'id': 7, 'draft': True, 'tag_name': 'v9.9.9', 'assets': [
            {'id': 1, 'name': self.mac, 'size': 5},
            {'id': 2, 'name': 'SHA256SUMS.txt', 'size': 80, 'browser_download_url': 'x'},
            *extra,
        ]}
        anfragen = []

        def gitea(z, pfad, daten=None, methode=None, kopf=None, tok=None):
            anfragen.append((methode or 'GET', pfad.split('?')[0]))
            if methode == 'PATCH':
                return 200, {**rel, 'draft': False}
            return 200, [rel]

        with unittest.mock.patch('release.ziele', return_value={}), \
                unittest.mock.patch('release.token', return_value='t'), \
                unittest.mock.patch('release.upload_ordner', return_value=self.u), \
                unittest.mock.patch('release.gitea', side_effect=gitea), \
                unittest.mock.patch('release.lauf') as lauf, \
                unittest.mock.patch('release.pruefe_releasepakete'), \
                unittest.mock.patch('release.release_dateien',return_value=[self.mac]), \
                unittest.mock.patch('release._lade_anhang', return_value=f'{h}  {self.mac}\n'), \
                unittest.mock.patch('release._sha256_anhang', **anhang_summe):
            try:
                release.veroeffentlichen(unittest.mock.Mock(fassung='9.9.9'))
                lauf.assert_not_called()
            except SystemExit as e:
                return anfragen, e
        return anfragen, None

    def test_alles_passt(self):
        anfragen, fehler = self.laufe()
        self.assertIsNone(fehler)
        self.assertIn('PATCH', [m for m, _ in anfragen])

    def test_pruefsumme_passt_nicht(self):
        anfragen, fehler = self.laufe(summe='e' * 64)
        self.assertIn('Prüfsumme', str(fehler))
        self.assertNotIn('PATCH', [m for m, _ in anfragen])

    def test_gleich_gross_und_richtig_genannt_aber_anderer_anhang(self):
        # Aus dem Prüfbericht vom 13.11.: Die SHA256SUMS.txt im Entwurf passt,
        # die Grösse auch – der Anhang selbst ist ein anderer (#392).
        anfragen, fehler = self.laufe(anhang=b'kaput')
        self.assertIn('hochgeladene Anhang', str(fehler))
        self.assertIn('--pruefen', str(fehler))
        self.assertNotIn('PATCH', [m for m, _ in anfragen])

    def test_nicht_geladen_heisst_nicht_falsch(self):
        # Ein Netzfehler ist kein falscher Anhang (#395).
        anfragen, fehler = self.laufe(nicht_geladen='URLError: Zeit um')
        self.assertIn('nicht laden (URLError: Zeit um)', str(fehler))
        self.assertNotIn('hochgeladene Anhang', str(fehler))
        self.assertNotIn('PATCH', [m for m, _ in anfragen])

    def test_fremdes_paket_im_entwurf(self):
        anfragen, fehler = self.laufe(extra=({'id': 3, 'name': 'PhotoVault-9.9.9-windows-x64.zip', 'size': 9},))
        self.assertIn('nicht hier', str(fehler))
        self.assertNotIn('PATCH', [m for m, _ in anfragen])


class Hochladen(unittest.TestCase):
    """Ein Anhang kommt mit Wiederholung an, aber nie doppelt (#396)."""

    def laufe(self, antworten, liegt_schon=False):
        posts = []

        def gitea(z, pfad, daten=None, methode=None, kopf=None, tok=None):
            if methode == 'POST':
                posts.append(pfad)
                antwort = antworten.pop(0)
                if isinstance(antwort, Exception):
                    raise antwort
                return antwort
            assets = [{'name': 'a.zip', 'size': 3}] if liegt_schon else []
            return 200, {'assets': assets}

        with unittest.mock.patch('release.gitea', side_effect=gitea), \
                unittest.mock.patch('release.time.sleep'), \
                unittest.mock.patch('builtins.print'):
            st, _ = release._lade_hoch({}, 7, 'a.zip', b'...', {}, 't', groesse=3)
        return st, posts

    def test_beim_zweiten_mal(self):
        st, posts = self.laufe([(502, b'bad gateway'), (201, {'size': 3})])
        self.assertEqual(st, 201)
        self.assertEqual(len(posts), 2)

    def test_angekommen_trotz_fehler_wird_nicht_doppelt_geschickt(self):
        st, posts = self.laufe([release.urllib.error.URLError('Zeit um')], liegt_schon=True)
        self.assertEqual(st, 201)
        self.assertEqual(len(posts), 1)

    def test_gibt_nach_drei_versuchen_auf(self):
        st, posts = self.laufe([(500, b''), (500, b''), (500, b'')])
        self.assertEqual(st, 500)
        self.assertEqual(len(posts), 3)


class LetztesJson(unittest.TestCase):
    def test_die_antwort_mit_kennung_zaehlt(self):
        text = 'Vorspann\n{"id": "abc", "status": "Accepted"}\n{"hinweis": "danach"}\n'
        self.assertEqual(release._letztes_json(text)['id'], 'abc')

    def test_ohne_kennung_das_letzte(self):
        self.assertEqual(release._letztes_json('{"a": 1} {"b": 2}'), {'b': 2})


class Anhang(unittest.TestCase):
    """Das Gitea-Token geht nur an die Adresse selbst (#382)."""

    def test_token_nicht_bei_weiterleitung(self):
        gesehen = {}

        class Antwort:
            def __enter__(self):
                return self

            def __exit__(self, *a):
                return False

            def read(self, n):
                return b'x'

        def oeffne(req, timeout):
            gesehen['offen'] = dict(req.headers)
            gesehen['nur_hier'] = dict(req.unredirected_hdrs)
            return Antwort()

        with unittest.mock.patch('release.urllib.request.urlopen', side_effect=oeffne):
            release._lade_anhang({'browser_download_url': 'https://gitea.example/a'}, 'geheim')
        self.assertNotIn('Authorization', gesehen['offen'])
        self.assertEqual(gesehen['nur_hier'].get('Authorization'), 'token geheim')

    def test_summe_nennt_den_grund(self):
        with unittest.mock.patch('release.urllib.request.urlopen', side_effect=ValueError('kaputt')):
            with self.assertRaisesRegex(release.AnhangNichtGeladen, 'ValueError: kaputt'):
                release._sha256_anhang({'browser_download_url': 'https://gitea.example/a'}, 't')

    def test_jeder_fehler_ist_leer(self):
        with unittest.mock.patch('release.urllib.request.urlopen', side_effect=ValueError('kaputt')):
            self.assertEqual(release._lade_anhang({'browser_download_url': 'x'}, 't'), '')


class Arbeitsordner(unittest.TestCase):
    """Neben den Worktrees räumt niemand auf – das Werkzeug selbst (#382)."""

    def test_behaelt_die_zwei_neuesten_anderen(self):
        basis = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, basis)
        # Nach der Fassung, nicht nach der Zeit: 3.9.0 ist die jüngste Datei,
        # aber die älteste Fassung (#396).
        for i, v in enumerate(['3.60.0', '3.61.0', '3.62.0', '3.63.0', '3.9.0']):
            d = basis / f'pv-release-{v}'
            d.mkdir()
            (d / 'paket.tar.gz').write_bytes(b'x')
            os.utime(d, (1000 + i, 1000 + i))
        (basis / 'anderes').mkdir()
        # Ein vertippter Lauf: leer, und er verdrängt nichts.
        (basis / 'pv-release-3.99.0').mkdir()
        with unittest.mock.patch('builtins.print'):
            release.arbeitsordner('3.64.0', {'arbeit_basis': str(basis)})
        self.assertEqual(sorted(p.name for p in basis.iterdir()),
                         ['anderes', 'pv-release-3.62.0', 'pv-release-3.63.0', 'pv-release-3.64.0'])

    def test_einspielen_einer_vertippten_fassung_legt_nichts_an(self):
        basis = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, basis)
        z = {'arbeit_basis': str(basis / 'arbeit'), 'upload_basis': str(basis / 'schreibtisch')}
        with unittest.mock.patch('release.ziele', return_value=z):
            with self.assertRaises(SystemExit):
                release.einspielen(unittest.mock.Mock(fassung='3.67.55', linux=True, windows=False,
                                                      mac=False, server=False))
        self.assertEqual(list(basis.iterdir()), [])


if __name__ == '__main__':
    unittest.main()


class OrtBereitstellen(unittest.TestCase):
    """Eigene Ablage der ONNX Runtime (#473): geprüft auf dem Mac, das
    Token nur für den Gitea-Host."""

    def setUp(self):
        import hashlib
        self.temp = Path(tempfile.mkdtemp(prefix='pv_ort_'))
        self.addCleanup(release.entferne_baum, self.temp)
        self.daten = b'ort-archiv'
        self.summe = hashlib.sha256(self.daten).hexdigest()
        self.repo = self.temp / 'repo'
        liste = self.repo / release.ORT_SUMMEN
        liste.parent.mkdir(parents=True)
        liste.write_text(f'# Kopf\n{"0" * 64}  onnxruntime-linux-x64-1.2.3.tgz\n{self.summe}  onnxruntime-linux-x64-1.2.3.tgz\n')
        def git(*a):
            return subprocess.check_output(['git', *a], cwd=self.repo, text=True).strip()
        git('init', '-q'); git('config', 'user.name', 'test'); git('config', 'user.email', '')
        git('add', '.'); git('commit', '-qm', 'liste')
        self.commit = git('rev-parse', 'HEAD')
        self.ablage = self.temp / 'ablage' / '1.2.3'
        self.ablage.mkdir(parents=True)
        self.a = self.temp / 'arbeit'
        patcher = unittest.mock.patch.object(release, 'REPO', self.repo)
        patcher.start(); self.addCleanup(patcher.stop)

    def ziele(self, quelle):
        return {'gitea_api': 'https://gitea.invalid/api/v1/repos/o/r', 'onnxruntime_quelle': quelle}

    def test_ohne_eintrag_bleibt_alles_wie_frueher(self):
        self.assertIsNone(release.ort_bereitstellen({}, self.a, self.commit))
        self.assertFalse(self.a.exists())

    def test_gepruefte_kopie_mit_version_in_der_adresse(self):
        (self.ablage / 'onnxruntime-linux-x64-1.2.3.tgz').write_bytes(self.daten)
        quelle = (self.temp / 'ablage').as_uri() + '/{version}'
        with unittest.mock.patch.object(release, 'token', side_effect=AssertionError('kein Token für file://')):
            ordner = release.ort_bereitstellen(self.ziele(quelle), self.a, self.commit)
        self.assertEqual((ordner / 'onnxruntime-linux-x64-1.2.3.tgz').read_bytes(), self.daten)
        self.assertEqual(sorted(p.name for p in ordner.iterdir()), ['onnxruntime-linux-x64-1.2.3.tgz'])

    def test_falsche_summe_bricht_ab_und_hinterlaesst_nichts(self):
        (self.ablage / 'onnxruntime-linux-x64-1.2.3.tgz').write_bytes(b'anders')
        with self.assertRaises(SystemExit) as fehler:
            release.ort_bereitstellen(self.ziele((self.temp / 'ablage').as_uri() + '/{version}'), self.a, self.commit)
        self.assertIn('Prüfsumme', str(fehler.exception))
        self.assertEqual(list((self.a / 'onnxruntime').iterdir()), [])

    def test_token_nur_an_den_gitea_host(self):
        gesehen = []
        def oeffne(req, timeout=None):
            import io
            gesehen.append((urllib.parse.urlparse(req.full_url).hostname, req.get_header('Authorization')))
            return io.BytesIO(self.daten)
        import urllib.parse
        with unittest.mock.patch.object(release, 'token', return_value='geheim'), \
                unittest.mock.patch.object(release.urllib.request, 'urlopen', side_effect=oeffne):
            release.ort_bereitstellen(self.ziele('https://gitea.invalid/api/packages/o/generic/onnxruntime/{version}'),
                                      self.a, self.commit)
            shutil.rmtree(self.a)
            release.ort_bereitstellen(self.ziele('https://anderswo.invalid/ort/{version}'), self.a, self.commit)
        self.assertEqual(gesehen, [('gitea.invalid', 'token geheim'), ('anderswo.invalid', None)])

    def test_vorhandene_gepruefte_kopie_wird_nicht_neu_geladen(self):
        (self.a / 'onnxruntime').mkdir(parents=True)
        (self.a / 'onnxruntime' / 'onnxruntime-linux-x64-1.2.3.tgz').write_bytes(self.daten)
        with unittest.mock.patch.object(release.urllib.request, 'urlopen', side_effect=AssertionError('geladen')):
            release.ort_bereitstellen(self.ziele('https://gitea.invalid/x/{version}'), self.a, self.commit)

    def test_aeltere_marke_ohne_liste_laedt_selbst(self):
        (self.repo / release.ORT_SUMMEN).unlink()
        subprocess.run(['git', 'commit', '-qam', 'weg'], cwd=self.repo, check=True)
        neu = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=self.repo, text=True).strip()
        self.assertIsNone(release.ort_bereitstellen(self.ziele('https://gitea.invalid/x'), self.a, neu))

    def test_bauskripte_reichen_die_ablage_weiter(self):
        script = release.linux_bau('pv-1.2.3-' + 'a' * 32, 'b' * 40, ort=True)
        if os.name != 'nt':  # Windows-Runner: „bash“ ist dort die WSL-Hülle ohne System
            subprocess.run(['bash', '-n'], input=script, text=True, check=True)
        self.assertIn('export PV_ONNXRUNTIME_QUELLE=file:///tmp/pv-1.2.3-' + 'a' * 32 + '-ort;', script)
        self.assertIn('rm -rf -- "$1" "$3"', script)
        self.assertNotIn('PV_ONNXRUNTIME_QUELLE', release.linux_bau('pv-1.2.3-' + 'a' * 32, 'b' * 40))
        windows = release.WINDOWS_BAU.format(kennung='probe', flutter='test', commit='b' * 40)
        self.assertIn("$ort = Join-Path $env:TEMP 'probe-ort'", windows)
        self.assertIn('$env:PV_ONNXRUNTIME_QUELLE = ([Uri]$ort).AbsoluteUri', windows)
        self.assertIn('Remove-Item -LiteralPath $ort -Recurse -Force', windows)

    def test_echte_liste_passt_zum_leser(self):
        summen = release.ort_pruefsummen((REPO / release.ORT_SUMMEN).read_text())
        self.assertEqual(len(summen['onnxruntime-linux-x64-1.28.3.tgz']), 2)
        self.assertEqual(len(summen['onnxruntime-win-x64-1.28.3.zip']), 1)


class MacAppStore(unittest.TestCase):
    """Die Fassung für den Mac App Store (#529)."""

    TEAM = 'ABCDE12345'

    def rechte(self, **mehr):
        r = {
            'com.apple.security.app-sandbox': True,
            'com.apple.security.files.user-selected.read-write': True,
            'com.apple.security.network.client': True,
            'com.apple.application-identifier': f'{self.TEAM}.de.dasevo.photovault.mac',
            'com.apple.developer.team-identifier': self.TEAM,
            'com.apple.security.temporary-exception.files.absolute-path.read-only': ['/Volumes/'],
        }
        r.update(mehr)
        return r

    def test_buildnummer_steigt_mit_fassung_und_lauf(self):
        self.assertEqual(release.store_buildnummer('3.79.0'), '379000')
        self.assertEqual(release.store_buildnummer('3.79.0', 1), '379001')
        self.assertEqual(release.store_buildnummer('3.79.1'), '379010')
        self.assertEqual(release.store_buildnummer('3.80.0'), '380000')
        self.assertEqual(release.store_buildnummer('4.0.0'), '400000')
        folge = ['3.79.0', '3.79.1', '3.79.12', '3.80.0', '3.99.99', '4.0.0']
        zahlen = [int(release.store_buildnummer(f, 9)) for f in folge]
        self.assertEqual(zahlen, sorted(zahlen))
        # Der letzte Lauf einer Fassung bleibt unter dem ersten der nächsten.
        self.assertLess(int(release.store_buildnummer('3.79.0', 9)),
                        int(release.store_buildnummer('3.79.1', 0)))

    def test_buildnummer_ausserhalb_der_stellen_bricht_ab(self):
        for fassung, lauf_nr in [('3.100.0', 0), ('3.79.100', 0), ('3.79.0', 10), ('3.79.0', -1)]:
            with self.subTest(fassung=fassung, lauf=lauf_nr), self.assertRaises(SystemExit):
                release.store_buildnummer(fassung, lauf_nr)

    def test_exportoptionen(self):
        import plistlib
        o = plistlib.loads(release.store_exportoptionen(self.TEAM, 'upload'))
        self.assertEqual(o['method'], 'app-store-connect')
        self.assertEqual(o['destination'], 'upload')
        self.assertEqual(o['teamID'], self.TEAM)
        self.assertEqual(o['signingStyle'], 'automatic')
        self.assertIs(o['manageAppVersionAndBuildNumber'], False)

    def test_passende_rechte(self):
        self.assertEqual(release.store_rechte_maengel(self.rechte(), self.TEAM), [])

    def test_fehlerhafte_rechte(self):
        faelle = {
            'Sandbox': self.rechte(**{'com.apple.security.app-sandbox': False}),
            'get-task-allow': self.rechte(**{'com.apple.security.get-task-allow': True}),
            'application-identifier': self.rechte(
                **{'com.apple.application-identifier': f'{self.TEAM}.de.dasevo.photovault.mac.test'}),
            'team-identifier': self.rechte(**{'com.apple.developer.team-identifier': 'X'}),
            # Die Ausnahme für die früheren Container gehört nur zur
            # Developer-ID-Fassung.
            'home-relative-path': self.rechte(**{
                'com.apple.security.temporary-exception.files.home-relative-path.read-write':
                    ['/Library/Containers/com.example.photoVault/']}),
            'cs.': self.rechte(**{'com.apple.security.cs.disable-library-validation': True}),
        }
        for was, rechte in faelle.items():
            with self.subTest(was):
                m = release.store_rechte_maengel(rechte, self.TEAM)
                self.assertTrue(m)
                self.assertTrue(any(was.split('-')[0].lower() in x.lower() for x in m), m)

    def test_echte_store_rechte_passen(self):
        """Store.entitlements trägt nichts, was die Prüfung ablehnt – bis auf
        die Kennungen, die erst die Signatur einsetzt."""
        import plistlib
        datei = plistlib.loads((REPO / 'macos/Runner/Store.entitlements').read_bytes())
        datei.update({'com.apple.application-identifier': f'{self.TEAM}.de.dasevo.photovault.mac',
                      'com.apple.developer.team-identifier': self.TEAM})
        self.assertEqual(release.store_rechte_maengel(datei, self.TEAM), [])
        self.assertIs(datei['com.apple.security.app-sandbox'], True)
        # Und die Developer-ID-Fassung trägt wirklich mehr – sonst wäre die
        # zweite Datei überflüssig.
        rel = plistlib.loads((REPO / 'macos/Runner/Release.entitlements').read_bytes())
        rel.update({'com.apple.application-identifier': f'{self.TEAM}.de.dasevo.photovault.mac',
                    'com.apple.developer.team-identifier': self.TEAM})
        self.assertTrue(release.store_rechte_maengel(rel, self.TEAM))

    def test_ressourcenbuendel_verlieren_nur_ihre_entwicklersignatur(self):
        """ITMS-90284 bei 3.81.0 (381000): Ressourcen-Bündel aus Swift
        Package Manager behielten die Signatur aus dem Archiv."""
        import plistlib
        with tempfile.TemporaryDirectory() as t:
            app = Path(t) / 'Photo Vault.app'
            res = app / 'Contents/Resources'

            def buendel(name, programm=None, signiert=True):
                b = res / name / 'Contents'
                b.mkdir(parents=True)
                info = {'CFBundleIdentifier': name}
                if programm:
                    info['CFBundleExecutable'] = programm
                    (b / 'MacOS').mkdir()
                    (b / 'MacOS' / programm).write_bytes(b'\0')
                (b / 'Info.plist').write_bytes(plistlib.dumps(info))
                if signiert:
                    (b / '_CodeSignature').mkdir()
                    (b / '_CodeSignature/CodeResources').write_text('x')
                return b

            nur_daten = buendel('share_plus_share_plus.bundle')
            ohne_siegel = buendel('ohne.bundle', signiert=False)
            mit_programm = buendel('helfer.bundle', programm='helfer')
            self.assertEqual([b.name for b in release.store_ressourcenbuendel(app)],
                             ['ohne.bundle', 'share_plus_share_plus.bundle'])
            self.assertEqual(release.store_ressourcenbuendel_entsiegeln(app),
                             ['share_plus_share_plus.bundle'])
            self.assertFalse((nur_daten / '_CodeSignature').exists())
            self.assertTrue((nur_daten / 'Info.plist').exists())
            self.assertFalse((ohne_siegel / '_CodeSignature').exists())
            self.assertTrue((mit_programm / '_CodeSignature/CodeResources').exists())
            self.assertEqual(release.store_ressourcenbuendel_entsiegeln(Path(t) / 'fehlt.app'), [])

    @unittest.skipUnless(shutil.which('codesign'), 'codesign gibt es nur unter macOS')
    def test_signatur_maengel_melden_unsignierte_teile(self):
        with tempfile.TemporaryDirectory() as t:
            app = Path(t) / 'Photo Vault.app'
            (app / 'Contents/Frameworks').mkdir(parents=True)
            (app / 'Contents/Frameworks/libx.dylib').write_bytes(b'kein Mach-O')
            m = release.store_signatur_maengel(app)
            self.assertEqual(len(m), 2)
            self.assertTrue(all(x.endswith('nicht signiert') for x in m))
            self.assertTrue(any('libx.dylib' in x for x in m))

    def test_profil(self):
        gut = {'Platform': ['OSX'], 'Entitlements': {
            'com.apple.application-identifier': f'{self.TEAM}.de.dasevo.photovault.mac'}}
        self.assertEqual(release.store_profil_maengel(gut, self.TEAM), [])
        self.assertTrue(release.store_profil_maengel(dict(gut, ProvisionedDevices=['x']), self.TEAM))
        self.assertTrue(release.store_profil_maengel(dict(gut, ProvisionsAllDevices=True), self.TEAM))
        self.assertTrue(release.store_profil_maengel(dict(gut, Platform=['iOS']), self.TEAM))
        self.assertTrue(release.store_profil_maengel({'Platform': ['OSX'], 'Entitlements': {}}, self.TEAM))

    def test_xcconfig(self):
        def xcconfig(*defines, name='3.80.0', nummer='380000'):
            d = ','.join(base64.b64encode(x.encode()).decode() for x in defines)
            return (f'// This is a generated file\nFLUTTER_ROOT=/x\nFLUTTER_BUILD_NAME={name}\n'
                    f'FLUTTER_BUILD_NUMBER={nummer}\nDART_DEFINES={d}\nDART_OBFUSCATION=false\n')
        self.assertEqual(release.store_xcconfig_maengel(
            xcconfig('FLUTTER_VERSION=3', 'PV_STORE=true'), '3.80.0', '380000'), [])
        self.assertTrue(release.store_xcconfig_maengel(xcconfig('FLUTTER_VERSION=3'), '3.80.0', '380000'))
        self.assertTrue(release.store_xcconfig_maengel(xcconfig('PV_STORE=false'), '3.80.0', '380000'))
        self.assertTrue(release.store_xcconfig_maengel(
            xcconfig('PV_STORE=true', nummer='3.80.0'), '3.80.0', '380000'))

    def test_zugang_erscheint_nicht_in_der_anzeige(self):
        befehl = ['xcodebuild', '-allowProvisioningUpdates', '-authenticationKeyPath', '/x/AuthKey.p8',
                  '-authenticationKeyID', 'KEYID123', '-authenticationKeyIssuerID', 'aussteller-1',
                  'PV_RECHTE=Store', 'archive']
        anzeige = ' '.join(release._ohne_zugang(befehl))
        for geheim in ['/x/AuthKey.p8', 'KEYID123', 'aussteller-1']:
            self.assertNotIn(geheim, anzeige)
        self.assertIn('-authenticationKeyID …', anzeige)
        self.assertTrue(anzeige.endswith('PV_RECHTE=Store archive'))

    def test_probe_laedt_nie_hoch(self):
        args = unittest.mock.Mock(fassung='3.80.0', probe=True, hochladen=True, lauf=0)
        with unittest.mock.patch.object(release, 'ziele', return_value={'mac_team': self.TEAM}), \
                self.assertRaises(SystemExit) as e:
            release.store(args)
        self.assertIn('nie hoch', str(e.exception))
