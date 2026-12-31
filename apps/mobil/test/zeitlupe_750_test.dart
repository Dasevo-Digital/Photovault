// #750: Von einer Zeitlupe geht auch die Fassung zum Server, die die
// Fotos-App abspielt – und dieselbe nur einmal, obwohl sie bei jedem
// Rendern andere Bytes hat.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/sicherung/kamerarolle.dart';
import 'package:photo_vault_mobil/sicherung/photo_manager_rolle.dart';

void main() {
  abbruch768();
  kennzeichen772();

  test('#750 erkennt die Zeitlupe am Untertyp', () {
    expect(PhotoManagerRolle.istZeitlupe(1 << 17), isTrue);
    // Mit anderen Untertypen zusammen, etwa einem Bildschirmvideo.
    expect(PhotoManagerRolle.istZeitlupe((1 << 17) | (1 << 15)), isTrue);
    expect(PhotoManagerRolle.istZeitlupe(0), isFalse);
    expect(PhotoManagerRolle.istZeitlupe(1 << 15), isFalse);
    // Live Photo.
    expect(PhotoManagerRolle.istZeitlupe(1 << 3), isFalse);
  });

  Future<(Object?, Bereitstellung, List<String?>)> lade({
    bool zeitlupe = true,
    bool bearbeitet = false,
    String? bekannt,
    required Future<Map<String, String>?> Function() kanal,
    Duration frist = const Duration(minutes: 30),
  }) async {
    final b = Bereitstellung(bekannteVideofassung: bekannt);
    final gefragt = <String?>[];
    final f = await PhotoManagerRolle.videofassungLaden(
      b,
      zeitlupe: zeitlupe,
      bearbeitet: () async => bearbeitet,
      kanal: (k) {
        gefragt.add(k);
        return kanal();
      },
      frist: frist,
    );
    return (f?.path, b, gefragt);
  }

  group('#769 vorher gefragt', () {
    Future<(Object?, Bereitstellung, List<String?>, List<String?>)> frage(
      Future<bool> Function(Bereitstellung b) antwort, {
      bool nurFassung = false,
    }) async {
      final vorher = <String?>[];
      late final Bereitstellung b;
      b = Bereitstellung(
        nurFassung: nurFassung,
        vorDerFassung: (o) {
          vorher.add(o?.path);
          return antwort(b);
        },
      );
      final gefragt = <String?>[];
      final f = await PhotoManagerRolle.videofassungLaden(
        b,
        original: nurFassung ? null : File('/tmp/clip.mov'),
        zeitlupe: true,
        bearbeitet: () async => false,
        kanal: (k) async {
          gefragt.add(k);
          return {'kennzeichen': 'zeitlupe:ab'};
        },
      );
      return (f?.path, b, gefragt, vorher);
    }

    test('der Server kennt die Fassung: die Rolle fragt mit ihr', () async {
      final (pfad, b, gefragt, vorher) = await frage((b) async {
        b.bekannteVideofassung = 'zeitlupe:ab';
        return true;
      });
      expect(vorher, ['/tmp/clip.mov']);
      expect(gefragt, ['zeitlupe:ab']);
      expect(pfad, isNull);
      expect(b.videofassung, 'zeitlupe:ab');
      expect(b.videofassungGescheitert, isFalse);
    });

    test('keine nötig: nichts gerendert, kein Fehlschlag', () async {
      final (pfad, b, gefragt, _) = await frage((_) async => false);
      expect(gefragt, isEmpty);
      expect(pfad, isNull);
      expect(b.videofassung, isNull);
      expect(b.videofassungGescheitert, isFalse);
    });

    test('#780 nur die Fassung: gefragt ohne Datei, die Prüfsumme kennt der '
        'Lauf', () async {
      final (pfad, b, gefragt, vorher) = await frage((b) async {
        b.bekannteVideofassung = 'zeitlupe:ab';
        return true;
      }, nurFassung: true);
      expect(vorher, [null]);
      expect(gefragt, ['zeitlupe:ab']);
      expect(pfad, isNull);
      expect(b.videofassung, 'zeitlupe:ab');
    });

    test('ohne Original und ohne „nur Fassung“ wird nicht gefragt', () async {
      final vorher = <String?>[];
      final b = Bereitstellung(
        vorDerFassung: (o) async {
          vorher.add(o?.path);
          return false;
        },
      );
      final f = await PhotoManagerRolle.videofassungLaden(
        b,
        zeitlupe: true,
        bearbeitet: () async => false,
        kanal: (_) async => {
          'kennzeichen': 'zeitlupe:ab',
          'pfad': '/tmp/f.mov',
        },
      );
      expect(vorher, isEmpty);
      expect(f?.path, '/tmp/f.mov');
      expect(b.videofassung, 'zeitlupe:ab');
    });
  });

  test('#750 neue Fassung: Datei und Kennzeichen', () async {
    final (pfad, b, gefragt) = await lade(
      kanal: () async => {
        'kennzeichen': 'zeitlupe:ohne',
        'pfad': '/tmp/zusatzfotos/x/IMG_0100_bearbeitet.mov',
      },
    );
    expect(pfad, '/tmp/zusatzfotos/x/IMG_0100_bearbeitet.mov');
    expect(b.videofassung, 'zeitlupe:ohne');
    expect(b.videofassungGescheitert, isFalse);
    expect(gefragt, [null]);
  });

  test('#750 schon gegangen: keine Datei, das Kennzeichen bleibt', () async {
    final (pfad, b, gefragt) = await lade(
      bekannt: 'zeitlupe:ohne',
      kanal: () async => {'kennzeichen': 'zeitlupe:ohne'},
    );
    expect(pfad, isNull);
    expect(b.videofassung, 'zeitlupe:ohne');
    expect(b.videofassungGescheitert, isFalse);
    expect(gefragt, ['zeitlupe:ohne']);
  });

  test('#750 ein gewöhnliches Video fragt den Kanal gar nicht', () async {
    final (pfad, b, gefragt) = await lade(
      zeitlupe: false,
      kanal: () async => fail('nicht fragen'),
    );
    expect(pfad, isNull);
    expect(b.videofassung, isNull);
    expect(b.videofassungGescheitert, isFalse);
    expect(gefragt, isEmpty);
  });

  test('#750 ein in Fotos bearbeitetes Video wird gefragt', () async {
    final (pfad, b, _) = await lade(
      zeitlupe: false,
      bearbeitet: true,
      kanal: () async => {
        'kennzeichen': 'bearbeitet:ab12',
        'pfad': '/tmp/zusatzfotos/y/FullSizeRender.mov',
      },
    );
    expect(pfad, '/tmp/zusatzfotos/y/FullSizeRender.mov');
    expect(b.videofassung, 'bearbeitet:ab12');
  });

  test('#750 ein Server bis 3.90: nicht fragen, nichts vermerken', () async {
    final b = Bereitstellung(videofassungen: false);
    final f = await PhotoManagerRolle.videofassungLaden(
      b,
      zeitlupe: true,
      bearbeitet: () async => true,
      kanal: (_) async => fail('nicht fragen'),
    );
    expect(f, isNull);
    expect(b.videofassung, isNull);
    expect(b.videofassungGescheitert, isFalse);
  });

  test('#750 nichts zu holen: kein Fehlschlag', () async {
    final (pfad, b, _) = await lade(kanal: () async => null);
    expect(pfad, isNull);
    expect(b.videofassung, isNull);
    expect(b.videofassungGescheitert, isFalse);
  });

  test(
    '#750 scheitert es, ist das vermerkt – das Original geht trotzdem',
    () async {
      for (final kanal in <Future<Map<String, String>?> Function()>[
        () async => {'fehler': 'Export abgebrochen'},
        () async => throw PlatformException(code: 'fotos'),
        () async => throw MissingPluginException(),
        () => Completer<Map<String, String>?>().future,
      ]) {
        final (pfad, b, _) = await lade(
          kanal: kanal,
          frist: const Duration(milliseconds: 50),
        );
        expect(pfad, isNull);
        expect(b.videofassung, isNull);
        expect(b.videofassungGescheitert, isTrue);
      }
    },
  );

  test('#750 bricht der Lauf ab, wartet es nicht weiter', () async {
    final b = Bereitstellung();
    final f = PhotoManagerRolle.videofassungLaden(
      b,
      zeitlupe: true,
      bearbeitet: () async => false,
      kanal: (_) => Completer<Map<String, String>?>().future,
    );
    await Future<void>.delayed(Duration.zero);
    b.brichAb();
    expect(await f, isNull);
    expect(b.videofassungGescheitert, isFalse);
  });
}

/// #768: Ein Abbruch beendete nur das Warten in Dart; das Rendern drüben
/// lief weiter, und ein „Jetzt sichern“ danach renderte dieselbe Zeitlupe
/// ein zweites Mal gleichzeitig.
void abbruch768() {
  test('#768 bricht der Lauf ab, bricht auch das Rendern ab', () async {
    final b = Bereitstellung();
    var abgebrochen = 0;
    final f = PhotoManagerRolle.videofassungLaden(
      b,
      zeitlupe: true,
      bearbeitet: () async => false,
      kanal: (_) => Completer<Map<String, String>?>().future,
      abbrechen: () async => abgebrochen++,
    );
    await Future<void>.delayed(Duration.zero);
    expect(abgebrochen, 0);
    b.brichAb();
    expect(await f, isNull);
    await Future<void>.delayed(Duration.zero);
    expect(abgebrochen, 1);
  });

  test('#768 nach der Frist ebenso', () async {
    final b = Bereitstellung();
    var abgebrochen = 0;
    final f = await PhotoManagerRolle.videofassungLaden(
      b,
      zeitlupe: true,
      bearbeitet: () async => false,
      kanal: (_) => Completer<Map<String, String>?>().future,
      abbrechen: () async => abgebrochen++,
      frist: const Duration(milliseconds: 20),
    );
    expect(f, isNull);
    expect(b.videofassungGescheitert, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(abgebrochen, 1);
  });
}

/// #772: das Kennzeichen allein, ohne Original.
void kennzeichen772() {
  test('#772 Kennzeichen aus dem Kanal', () async {
    Future<String?> lies(Map<String, String>? w) =>
        PhotoManagerRolle.kennzeichenLaden('a', kanal: (_) async => w);
    expect(await lies({'kennzeichen': 'bearbeitet:ab'}), 'bearbeitet:ab');
    expect(await lies({}), isNull, reason: 'keine Bearbeitung');
    await expectLater(lies({'fehler': 'iCloud'}), throwsStateError);
    await expectLater(lies(null), throwsStateError);
  });
}
