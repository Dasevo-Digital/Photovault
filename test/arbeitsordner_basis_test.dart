import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault/services/darktable_bruecke.dart';

/// **Wo „Bearbeiten in …“ seine Arbeitskopien ablegt (#741).**
///
/// Ausserhalb von macOS stand fest `<HOME>/Pictures` da. Auf einem
/// deutschen Linux heisst der Bilderordner `~/Bilder`, und die App legte
/// einen zweiten, englischen an; unter Windows übersah sie einen von
/// OneDrive umgeleiteten Ordner, und ein HOME von MSYS schlug USERPROFILE.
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

    test('nimmt den von OneDrive umgeleiteten Bilderordner', () {
      const ausgabe =
          '\r\n'
          r'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion'
          r'\Explorer\User Shell Folders'
          '\r\n'
          r'    My Pictures    REG_EXPAND_SZ    %OneDrive%\Bilder'
          '\r\n\r\n';
      expect(
        basis(ausgabe, ordner: {r'D:\Konten\nutzer\OneDrive\Bilder'}),
        r'D:\Konten\nutzer\OneDrive\Bilder',
      );
      expect(gefragt.single, contains('My Pictures'));
      expect(gefragt.single.join(' '), contains('User Shell Folders'));
    });

    test('was es nicht gibt oder sich nicht auflösen lässt, gilt nicht', () {
      const unbekannt = '    My Pictures    REG_EXPAND_SZ    %Fehlt%\\Bilder';
      expect(basis(unbekannt), r'D:\Konten\nutzer\Pictures');
      const fehlt = r'    My Pictures    REG_SZ    D:\Bilder';
      expect(basis(fehlt), r'D:\Konten\nutzer\Pictures');
      expect(basis(fehlt, ordner: {r'D:\Bilder'}), r'D:\Bilder');
    });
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
