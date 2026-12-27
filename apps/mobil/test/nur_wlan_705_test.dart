// #705: „Nur im WLAN“ sicherte auch über den persönlichen Hotspot eines
// anderen Telefons. connectivity_plus meldet ihn als `wifi`; das System
// kennzeichnet ihn aber als teuer.
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/sicherung/hintergrund.dart';
import 'package:photo_vault_mobil/sicherung/netz.dart';
import 'package:photo_vault_mobil/sicherung/stand.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const nurWlan = Sicherungseinstellungen(an: true);
  const auchMobil = Sicherungseinstellungen(an: true, nurWlan: false);

  Future<bool> passt(Sicherungseinstellungen e, Netzlage lage) =>
      netzPasst(e, netz: () async => lage);

  test('#705 netzPasst: Hotspot oder Datensparmodus ist mit „Nur im WLAN“ '
      'kein WLAN', () async {
    expect(await passt(nurWlan, Netzlage.frei), isTrue);
    expect(await passt(nurWlan, Netzlage.teuer), isFalse);
    expect(await passt(nurWlan, Netzlage.keins), isFalse);
    expect(await passt(auchMobil, Netzlage.teuer), isTrue);
    expect(await passt(auchMobil, Netzlage.keins), isFalse);
  });

  test(
    '#705 bewerteNetz: WLAN, das das System als teuer meldet, ist teuer',
    () {
      const wlan = [ConnectivityResult.wifi];
      expect(bewerteNetz(wlan, teuer: false), Netzlage.frei);
      expect(bewerteNetz(wlan, teuer: true), Netzlage.teuer);
      // Ohne Antwort der nativen Seite zählt die Schnittstelle wie bisher.
      expect(bewerteNetz(wlan), Netzlage.frei);
      expect(bewerteNetz(const [ConnectivityResult.ethernet]), Netzlage.frei);
      expect(
        bewerteNetz(const [ConnectivityResult.mobile], teuer: false),
        Netzlage.teuer,
      );
      expect(bewerteNetz(const [ConnectivityResult.none]), Netzlage.keins);
      expect(bewerteNetz(const []), Netzlage.keins);
    },
  );

  test('#705 netzlageDesTelefons fragt das System nur im WLAN', () async {
    var gefragt = 0;
    Future<bool?> teuer() async {
      gefragt++;
      return true;
    }

    expect(
      await netzlageDesTelefons(
        arten: () async => [ConnectivityResult.wifi],
        teuer: teuer,
      ),
      Netzlage.teuer,
    );
    expect(gefragt, 1);
    expect(
      await netzlageDesTelefons(
        arten: () async => [ConnectivityResult.mobile],
        teuer: teuer,
      ),
      Netzlage.teuer,
    );
    expect(
      await netzlageDesTelefons(
        arten: () async => [ConnectivityResult.none],
        teuer: teuer,
      ),
      Netzlage.keins,
    );
    expect(gefragt, 1);
  });

  test(
    '#705 netzTeuer liest den Kanal und übersteht ein fehlendes Plugin',
    () async {
      const kanal = MethodChannel('de.dasevo.photovault/netz');
      final bote =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      expect(await netzTeuer(), isNull);
      bote.setMockMethodCallHandler(kanal, (aufruf) async {
        expect(aufruf.method, 'teuer');
        return true;
      });
      addTearDown(() => bote.setMockMethodCallHandler(kanal, null));
      expect(await netzTeuer(), isTrue);
      bote.setMockMethodCallHandler(
        kanal,
        (_) async => throw PlatformException(code: 'netz'),
      );
      expect(await netzTeuer(), isNull);
    },
  );
}
