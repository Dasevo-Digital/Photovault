import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault/services/darktable_bruecke.dart';

/// **Wo „Bearbeiten in …“ seine Arbeitskopien ablegt (#741).**
///
/// Ausserhalb von macOS stand fest `<HOME>/Pictures` da. Auf einem
/// deutschen Linux heisst der Bilderordner `~/Bilder`, und die App legte
/// einen zweiten, englischen an; unter Windows übersah sie einen
/// umgeleiteten Ordner, und ein HOME von MSYS schlug USERPROFILE. Einen
/// Bilderordner unter OneDrive meidet sie mit Absicht: Die Arbeitskopien
/// sind Klartext.
///
/// Umgebung, Dateien und Registrierung kommen hier von aussen: Die CI
/// läuft nur unter Linux, und echte Ordner des Prüfrechners zählen nicht.
void main() {
  group('Linux', () {
    const heim = '/home/nutzer';

    String basis({
      Map<String, String> umgebung = const {'HOME': heim},
      Map<String, String> dateien = const {},
      Set<String> ordner = const {'/home/nutzer/Bilder'},
    }) => arbeitsordnerBasis(
      umgebung: umgebung,
      system: 'linux',
      lies: (pfad) => dateien[pfad],
      gibtEs: ordner.contains,
    );

    test('nimmt den Bilderordner aus user-dirs.dirs', () {
      expect(
        basis(
          dateien: {
            '/home/nutzer/.config/user-dirs.dirs':
                '# Kommentar\n'
                'XDG_DESKTOP_DIR="\$HOME/Schreibtisch"\n'
                'XDG_PICTURES_DIR="\$HOME/Bilder"\n',
          },
        ),
        '/home/nutzer/Bilder',
      );
    });

    test('XDG_CONFIG_HOME geht vor ~/.config', () {
      expect(
        basis(
          umgebung: {'HOME': heim, 'XDG_CONFIG_HOME': '/home/nutzer/.konfig'},
          dateien: {
            '/home/nutzer/.konfig/user-dirs.dirs':
                'XDG_PICTURES_DIR="\$HOME/Bilder"\n',
            '/home/nutzer/.config/user-dirs.dirs':
                'XDG_PICTURES_DIR="\$HOME/Fotos"\n',
          },
          ordner: {'/home/nutzer/Bilder', '/home/nutzer/Fotos'},
        ),
        '/home/nutzer/Bilder',
      );
    });

    test('die Umgebung geht vor der Datei', () {
      expect(
        basis(
          umgebung: {'HOME': heim, 'XDG_PICTURES_DIR': '/daten/Bilder'},
          dateien: {
            '/home/nutzer/.config/user-dirs.dirs':
                'XDG_PICTURES_DIR="\$HOME/Fotos"\n',
          },
          ordner: {'/daten/Bilder', '/home/nutzer/Fotos'},
        ),
        '/daten/Bilder',
      );
    });

    test('wie in der Shell gilt die letzte Zeile, auch ein fester Pfad', () {
      expect(
        basis(
          dateien: {
            '/home/nutzer/.config/user-dirs.dirs':
                'XDG_PICTURES_DIR="\$HOME/Bilder"\n'
                '#XDG_PICTURES_DIR="/falsch"\r\n'
                'XDG_PICTURES_DIR="/daten/Meine \\"Bilder\\""\r\n',
          },
          ordner: {'/daten/Meine "Bilder"'},
        ),
        '/daten/Meine "Bilder"',
      );
    });

    test('der Heimordner selbst heisst abgeschaltet und gilt nicht', () {
      // So schreibt xdg-user-dirs einen abgeschalteten Ordner. Bisher lagen
      // die Arbeitsordner dann lose im Heimordner.
      for (final wert in [r'$HOME/', r'$HOME', r'${HOME}/.', '/home/nutzer/']) {
        expect(
          basis(
            dateien: {
              '/home/nutzer/.config/user-dirs.dirs':
                  'XDG_PICTURES_DIR="$wert"\n',
            },
            ordner: const {heim, '/home/nutzer/Bilder'},
          ),
          '/home/nutzer/Pictures',
          reason: wert,
        );
      }
      expect(
        basis(
          umgebung: const {'HOME': '$heim/', 'XDG_PICTURES_DIR': heim},
          ordner: const {heim, '$heim/'},
        ),
        '/home/nutzer/Pictures',
      );
      // Gegenprobe: ein Ordner darunter gilt.
      expect(
        basis(
          dateien: {
            '/home/nutzer/.config/user-dirs.dirs':
                'XDG_PICTURES_DIR="\$HOME/Bilder"\n',
          },
        ),
        '/home/nutzer/Bilder',
      );
    });

    test('ohne Datei oder Ordner bleibt es bei ~/Pictures', () {
      expect(basis(), '/home/nutzer/Pictures');
      expect(
        basis(
          dateien: {
            '/home/nutzer/.config/user-dirs.dirs':
                'XDG_PICTURES_DIR="\$HOME/Bilder"\n',
          },
          ordner: const {},
        ),
        '/home/nutzer/Pictures',
      );
      // Ein relativer Wert ist nicht erlaubt, und $HOMEX ist nicht $HOME.
      expect(
        basis(
          dateien: {
            '/home/nutzer/.config/user-dirs.dirs':
                'XDG_PICTURES_DIR="Bilder"\n'
                'XDG_PICTURES_DIR="\$HOMEX/Bilder"\n',
          },
          ordner: const {'Bilder', '/home/nutzer/Bilder'},
        ),
        '/home/nutzer/Pictures',
      );
    });
  });

  group('Windows', () {
    // Ein Profil abseits von C:\Users – USERPROFILE kann überall liegen.
    const profil = r'D:\Konten\nutzer';
    final umgebung = {
      'USERPROFILE': profil,
      // Von MSYS oder Git für Windows systemweit gesetzt.
      'HOME': '/c/msys64/home/nutzer',
      'OneDrive': r'D:\Konten\nutzer\OneDrive',
    };
    late List<List<String>> gefragt;

    setUp(() => gefragt = []);

    String basis(String? antwort, {Set<String> ordner = const {}}) =>
        arbeitsordnerBasis(
          umgebung: umgebung,
          system: 'windows',
          registrierung: (argumente) {
            gefragt.add(argumente);
            return antwort;
          },
          gibtEs: ordner.contains,
        );

    test('USERPROFILE geht vor HOME', () {
      expect(basis(null), r'D:\Konten\nutzer\Pictures');
    });

    String ausgabe(String wert) =>
        '\r\n'
        r'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion'
        r'\Explorer\User Shell Folders'
        '\r\n'
        '    My Pictures    REG_EXPAND_SZ    $wert'
        '\r\n\r\n';

    test('nimmt einen umgeleiteten Bilderordner', () {
      expect(basis(ausgabe(r'E:\Fotos'), ordner: {r'E:\Fotos'}), r'E:\Fotos');
      expect(gefragt.single, contains('My Pictures'));
      expect(gefragt.single.join(' '), contains('User Shell Folders'));
    });

    test('meidet einen Bilderordner unter OneDrive', () {
      // Die Klartextkopien gingen sonst in die Cloud, und beim Sperren
      // verschwänden sie nur auf diesem Rechner.
      const lokal = r'D:\Konten\nutzer\Pictures';
      expect(
        basis(
          ausgabe(r'%OneDrive%\Bilder'),
          ordner: {r'D:\Konten\nutzer\OneDrive\Bilder'},
        ),
        lokal,
      );
      // Auch ohne Variable, an einem Ordnernamen wie beim Geschäftskonto,
      // und gross oder klein geschrieben.
      expect(
        basis(
          ausgabe(r'D:\Konten\nutzer\OneDrive - Firma\Bilder'),
          ordner: {r'D:\Konten\nutzer\OneDrive - Firma\Bilder'},
        ),
        lokal,
      );
      expect(
        basis(
          ausgabe(r'd:\konten\NUTZER\onedrive\Bilder'),
          ordner: {r'd:\konten\NUTZER\onedrive\Bilder'},
        ),
        lokal,
      );
    });

    test('unterOneDrive', () {
      const env = {
        'OneDriveCommercial': r'E:\Sync\Firma',
        'onedriveconsumer': r'E:\Sync\Privat',
      };
      expect(unterOneDrive(r'E:\Sync\Firma\Bilder', env), isTrue);
      expect(unterOneDrive(r'E:\Sync\Privat', env), isTrue);
      expect(unterOneDrive(r'E:\Sync\Bilder', env), isFalse);
      expect(unterOneDrive(r'D:\Konten\nutzer\OneDrive\Bilder', {}), isTrue);
      expect(unterOneDrive(r'D:\Konten\nutzer\Pictures', {}), isFalse);
    });

    test('was es nicht gibt oder sich nicht auflösen lässt, gilt nicht', () {
      const unbekannt = '    My Pictures    REG_EXPAND_SZ    %Fehlt%\\Bilder';
      expect(basis(unbekannt), r'D:\Konten\nutzer\Pictures');
      const fehlt = r'    My Pictures    REG_SZ    D:\Bilder';
      expect(basis(fehlt), r'D:\Konten\nutzer\Pictures');
      expect(basis(fehlt, ordner: {r'D:\Bilder'}), r'D:\Bilder');
    });
  });

  test('der Ort von 3.89: Pictures unter HOME, wie damals berechnet', () {
    String? frueher(String basis, String system, Map<String, String> env) =>
        fruehereArbeitsordnerBasis(basis, umgebung: env, system: system);
    expect(
      frueher('/home/nutzer/Bilder', 'linux', const {'HOME': '/home/nutzer'}),
      '/home/nutzer/Pictures',
    );
    // Ein englisches System: Es bleibt derselbe Ordner.
    expect(
      frueher('/home/nutzer/Pictures', 'linux', const {
        'HOME': '/home/nutzer/',
      }),
      isNull,
    );
    // Unter Windows schlug damals ein HOME von MSYS das USERPROFILE.
    const profil = {'USERPROFILE': r'D:\Konten\nutzer'};
    expect(
      frueher(r'D:\Konten\nutzer\Pictures', 'windows', {
        ...profil,
        'HOME': '/c/msys64/home/nutzer',
      }),
      r'/c/msys64/home/nutzer\Pictures',
    );
    expect(frueher(r'd:\konten\NUTZER\pictures', 'windows', profil), isNull);
    expect(
      frueher(r'E:\Fotos', 'windows', profil),
      r'D:\Konten\nutzer\Pictures',
    );
    // Unter macOS hat sich nichts geändert.
    expect(
      frueher('/Users/nutzer', 'macos', const {'HOME': '/Users/test'}),
      isNull,
    );
  });

  test('macOS: direkt in HOME, in der Sandbox der Container', () {
    expect(
      arbeitsordnerBasis(
        umgebung: const {'HOME': '/Users/nutzer/Library/Containers/x/Data'},
        system: 'macos',
        lies: (_) => fail('liest unter macOS keine Datei'),
        registrierung: (_) => fail('fragt unter macOS keine Registrierung'),
      ),
      '/Users/nutzer/Library/Containers/x/Data',
    );
  });
}
