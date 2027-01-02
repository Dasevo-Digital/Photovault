import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/exif_camera.dart';
import 'package:kern/services/lensfun_datenbank.dart';
import 'package:photo_vault/l10n/app_localizations.dart';
import 'package:photo_vault/services/modelltexte.dart';
import 'package:photo_vault/services/native_image_converter.dart'
    show Objektivkorrekturstand;
import 'package:photo_vault/widgets/objektivprofil_anzeige.dart';
import 'package:kern/services/model_catalog.dart';

/// Was das Entwickeln zum Lensfun-Profil sagt (#792): welches Profil es
/// gefunden hat und was es korrigiert – oder klar, dass es keines gibt und
/// warum.
void main() {
  const xml = '''<lensdatabase version="2">
  <mount><name>Sony E</name></mount>
  <camera><maker>Sony</maker><model>ILCE-7M3</model>
    <mount>Sony E</mount><cropfactor>1</cropfactor></camera>
  <lens><maker>Sony</maker><model>FE 24-70mm f/2.8 GM</model>
    <mount>Sony E</mount><cropfactor>1</cropfactor>
    <calibration>
      <distortion model="ptlens" focal="24" a="0.01" b="-0.03" c="0"/>
      <tca model="poly3" focal="24" vr="1.0003" vb="0.9998"/>
      <vignetting model="pa" focal="24" aperture="2.8" distance="1000" k1="-0.6" k2="0.1" k3="0"/>
    </calibration></lens>
</lensdatabase>''';
  final db = LensfunDatenbank.ausXml([xml]);
  const kamera = CameraInfo(
    make: 'SONY',
    model: 'ILCE-7M3',
    lensModel: 'FE 24-70mm F2.8 GM',
    focalLengthMm: 24,
    fNumber: 2.8,
  );
  Objektivsuche suche(CameraInfo k) => db.suche(
    hersteller: k.make,
    modell: k.model,
    objektiv: k.lensModel,
    brennweite: k.focalLengthMm,
    blende: k.fNumber,
  );

  Future<void> zeige(
    WidgetTester tester, {
    required Objektivkorrekturstand stand,
    required Objektivsuche? s,
    CameraInfo k = kamera,
    bool coreImage = false,
    String sprache = 'de',
  }) => tester.pumpWidget(
    MaterialApp(
      locale: Locale(sprache),
      localizationsDelegates: AppTexte.localizationsDelegates,
      supportedLocales: AppTexte.supportedLocales,
      home: Scaffold(
        body: ObjektivprofilHinweis(
          stand: stand,
          suche: s,
          kamera: k,
          coreImageKenntObjektiv: coreImage,
        ),
      ),
    ),
  );

  String? zeile(WidgetTester tester) {
    final f = find.byKey(const ValueKey('objektivprofil'));
    return f.evaluate().isEmpty ? null : tester.widget<Text>(f).data;
  }

  testWidgets('ein gefundenes Profil nennt Objektiv, Kamera und Teile', (
    tester,
  ) async {
    await zeige(
      tester,
      stand: Objektivkorrekturstand.nichtInDatenbank,
      s: suche(kamera),
    );
    expect(
      zeile(tester),
      'Profil aus Lensfun: Sony FE 24-70mm f/2.8 GM an Sony ILCE-7M3. '
      'Korrigiert: Verzeichnung, Farbquerfehler, Randabdunklung.',
    );
    final t = AppTexte.of(tester.element(find.byType(ObjektivprofilHinweis)));
    expect(find.text(t.entwObjektivHandHinweis), findsOneWidget);
  });

  testWidgets('mit den Daten einer Sony-Kamera ohne die Verzeichnung', (
    tester,
  ) async {
    await zeige(
      tester,
      stand: Objektivkorrekturstand.ausDerDatei,
      s: suche(kamera),
    );
    final text = zeile(tester)!;
    expect(text, contains('Korrigiert: Farbquerfehler, Randabdunklung.'));
    expect(text, contains('Die Verzeichnung korrigieren die Daten der Kamera'));
  });

  testWidgets('kein Profil sagt es deutlich, mit Grund', (tester) async {
    await zeige(
      tester,
      stand: Objektivkorrekturstand.nichtInDatenbank,
      s: Objektivsuche.ohneDatenbank,
    );
    expect(zeile(tester), startsWith('Kein Objektivprofil:'));
    expect(zeile(tester), contains('KI-Modelle'));

    const fremd = CameraInfo(make: 'Leica', model: 'Q3', lensModel: 'Summilux');
    await zeige(
      tester,
      stand: Objektivkorrekturstand.nichtInDatenbank,
      s: suche(fremd),
      k: fremd,
    );
    expect(
      zeile(tester),
      'Kein Objektivprofil: Lensfun kennt die Kamera Leica Q3 nicht.',
    );

    const anderes = CameraInfo(
      make: 'SONY',
      model: 'ILCE-7M3',
      lensModel: 'FE 85mm F1.8',
      focalLengthMm: 85,
      fNumber: 1.8,
    );
    await zeige(
      tester,
      stand: Objektivkorrekturstand.nichtInDatenbank,
      s: suche(anderes),
      k: anderes,
    );
    expect(
      zeile(tester),
      'Kein Objektivprofil: Lensfun kennt das Objektiv FE 85mm F1.8 an '
      'dieser Kamera nicht.',
    );

    const ohneBrennweite = CameraInfo(
      make: 'SONY',
      model: 'ILCE-7M3',
      lensModel: 'FE 24-70mm F2.8 GM',
    );
    await zeige(
      tester,
      stand: Objektivkorrekturstand.nichtInDatenbank,
      s: suche(ohneBrennweite),
      k: ohneBrennweite,
      sprache: 'en',
    );
    expect(
      zeile(tester),
      'No lens profile: the file does not give the focal length.',
    );
  });

  testWidgets('keine Zeile, wo Lensfun nicht gilt', (tester) async {
    // Am Mac, wenn Core Image das Objektiv selbst kennt.
    await zeige(
      tester,
      stand: Objektivkorrekturstand.verfuegbar,
      s: suche(kamera),
      coreImage: true,
    );
    expect(zeile(tester), isNull);
    // Kein RAW, und solange noch gesucht wird.
    await zeige(
      tester,
      stand: Objektivkorrekturstand.keinRaw,
      s: suche(kamera),
    );
    expect(zeile(tester), isNull);
    await zeige(
      tester,
      stand: Objektivkorrekturstand.nichtInDatenbank,
      s: null,
    );
    expect(zeile(tester), isNull);
  });

  test('der Hersteller steht nicht doppelt da', () {
    expect(mitHersteller('Canon', 'Canon EOS R5'), 'Canon EOS R5');
    expect(mitHersteller('Sony', 'ILCE-7M3'), 'Sony ILCE-7M3');
    expect(mitHersteller('Nikon Corporation', 'Nikon Z 6_2'), 'Nikon Z 6_2');
    expect(mitHersteller('', 'X100V'), 'X100V');
  });

  test('der Katalog nennt die Objektivprofile samt Lizenz', () {
    for (final sprache in ['de', 'en']) {
      final t = lookupAppTexte(Locale(sprache));
      final id = ModelCatalog.objektivprofile.id;
      expect(modellTitel(t, id), contains('Lensfun'));
      expect(modellLizenz(t, id), startsWith('CC BY-SA 3.0'));
      final bytes = ModelCatalog.objektivprofile.files.fold<int>(
        0,
        (n, f) => n + f.bytes,
      );
      var mb = (bytes / 1000000).toStringAsFixed(1);
      if (sprache == 'de') mb = mb.replaceAll('.', ',');
      expect(modellBeschreibung(t, id), contains('$mb MB'));
      expect(
        modellBeschreibung(t, id),
        contains('${ModelCatalog.objektivprofile.files.length} '),
      );
    }
  });
}
