import os
import subprocess
import tempfile
import unittest
from pathlib import Path

HOOK = Path(__file__).resolve().parents[2] / '.githooks/pre-push'


def fehlerauszug(protokoll):
    """Führt die Shell-Funktion fehlerauszug aus dem Hook auf [protokoll] aus."""
    zeilen = HOOK.read_text(encoding='utf-8').splitlines()
    start = zeilen.index('fehlerauszug() {')
    ende = zeilen.index('}', start)
    funktion = '\n'.join(zeilen[start:ende + 1])
    with tempfile.NamedTemporaryFile('w', suffix='.log', delete=False, encoding='utf-8') as f:
        f.write(protokoll)
    r = subprocess.run(['bash', '-c', funktion + '\nfehlerauszug "$1"', 'x', f.name],
                       capture_output=True, text=True, check=True)
    return r.stdout


DART_TEST = (
    'Running build hooks...00:00 +0: loading test/_probe_test.dart\n'
    '00:00 +0: geht\n'
    '00:00 +1: scheitert absichtlich\n'
    '00:00 +1 -1: scheitert absichtlich [E]\n'
    '  Expected: <3>\n'
    '    Actual: <2>\n'
    '  Probe\n'
    '  \n'
    '  package:matcher                 expect\n'
    '  test/_probe_test.dart 6:5  main.<fn>\n'
    '  \n'
    '00:00 +1 -1: geht auch\n'
    'Sicherung fertig nach 0 s: 2 neue Dateien\n'
    '00:00 +2 -1: Some tests failed.\n'
    '\n'
    'Failing tests:\n'
    '  test/_probe_test.dart: scheitert absichtlich\n'
    '\n'
    'Consider enabling the flag chain-stack-traces to receive more detailed exceptions.\n'
)


class Fehlerauszug(unittest.TestCase):
    """#592: Der Hook zeigte bei einem Fehlschlag nur die letzten 60 Zeilen,
    und die Ausgaben der Sicherungstests verdrängten den Fehlerblock."""

    def setUp(self):
        # Der Hook ist ein Bash-Skript für Mac und Linux. Unter Windows fände
        # der Aufruf von „bash“ die WSL-Hülle in System32 und liefe gar nicht.
        if os.name == 'nt':
            self.skipTest('Der Hook läuft nur auf Mac und Linux.')

    def test_hook_ist_gueltige_shell(self):
        subprocess.run(['bash', '-n', str(HOOK)], check=True)

    def test_fehlerblock_und_zusammenfassung_ohne_den_rest(self):
        auszug = fehlerauszug(DART_TEST)
        self.assertIn('00:00 +1 -1: scheitert absichtlich [E]\n  Expected: <3>\n    Actual: <2>\n', auszug)
        self.assertIn('Failing tests:\n  test/_probe_test.dart: scheitert absichtlich\n', auszug)
        for ruhig in ['00:00 +0: geht\n', 'geht auch', 'Sicherung fertig', 'Some tests failed']:
            self.assertNotIn(ruhig, auszug)

    def test_unittest_fehler_werden_erkannt(self):
        auszug = fehlerauszug('.F\n======\nFAIL: test_x (test_y.Z)\n------\nTraceback\nAssertionError: 1 != 2\n')
        self.assertEqual(auszug, 'FAIL: test_x (test_y.Z)\n------\nTraceback\nAssertionError: 1 != 2\n')

    def test_ein_block_ist_auf_40_zeilen_begrenzt(self):
        auszug = fehlerauszug('00:01 +0 -1: lang [E]\n' + ''.join(f'  Zeile {i}\n' for i in range(100)) + '00:02 +1 -1: weiter\n')
        self.assertEqual(len(auszug.splitlines()), 40)

    def test_ohne_testfehler_bleibt_der_auszug_leer(self):
        self.assertEqual(fehlerauszug('Analyzing photo_vault...\n  error • Undefined name • lib/a.dart:1:1\n'), '')
