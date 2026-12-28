import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/services/import_plan.dart';
import 'package:photo_vault_server/photo_vault_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// #722 am Server: Eine Regel auf die Herkunft legt Bildschirmfotos und
/// Bilder aus Boten beim Hochladen ins Archiv – mit und ohne Plan –, und
/// der Browser legt sie über die Befehle an wie am Rechner.
void main() {
  late Directory ordner;
  late Serverdatenbank sdb;
  late Kontodienst konten;
  late Bibliotheken bibliotheken;
  late Kontobereich bereich;
  late AppDatabase db;
  late Handler api;
  late String token;

  Future<Response> frag(String m, String pfad, [Object? j]) async => api(
    Request(
      m,
      Uri.parse('http://server/api/v1/$pfad'),
      headers: {
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      body: j == null ? null : jsonEncode(j),
    ),
  );

  Future<Map<String, Object?>> liesJson(
    String m,
    String pfad, [
    Object? j,
  ]) async {
    final r = await frag(m, pfad, j);
    final text = await r.readAsString();
    expect(r.statusCode, lessThan(300), reason: text);
    return text.isEmpty ? {} : (jsonDecode(text) as Map).cast();
  }

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('pv_regel_archiv_');
    sdb = Serverdatenbank.imSpeicher();
    konten = Kontodienst(
      sdb,
      Tresorschluessel(List.filled(32, 9)),
      passwort: const Passwort(speicher: 64, durchgaenge: 1),
      totpPflicht: false,
    );
    bibliotheken = Bibliotheken(
      wurzel: Directory('${ordner.path}/bibliotheken'),
      eingang: Directory('${ordner.path}/eingang'),
      ruhe: const Duration(hours: 1),
    );
    final erika = await konten.legeAn('erika', 'ein langes passwort');
    bereich = await bibliotheken.fuer(erika.id);
    db = bereich.bibliothek.db;
    api = baueApi(konten: konten, bibliotheken: bibliotheken);
    token = konten.meldeAn(erika.id, 'Rechner', 'x').token;
    // Wie der Browser: die Zeile mit den Spaltennamen der Datenbank.
    await liesJson('POST', 'befehle', {
      'art': 'regelSpeichern',
      'werte': {
        'regel': {
          'id': 'web1',
          'name': 'Empfangenes',
          'trigger_type': 'herkunft',
          'region_center_lat': null,
          'region_center_lon': null,
          'region_radius_km': null,
          'ai_tag_term': 'empfangen',
          'date_from': null,
          'date_to': null,
          'target_album_id': null,
          'auto_favorite': false,
          'auto_archive': true,
        },
      },
    });
  });

  tearDown(() async {
    await bibliotheken.schliesseAlle();
    sdb.schliesse();
    await ordner.delete(recursive: true);
  });

  /// Ein JPEG, allein in einem eigenen Ordner – so, wie Hochladen es an den
  /// Import gibt. Mit [hersteller] trägt es Kameradaten.
  File foto(String name, int farbe, {String? hersteller}) {
    final bild = img.Image(width: 32, height: 24)
      ..clear(img.ColorRgb8(farbe, 90, 200 - farbe));
    if (hersteller != null) {
      bild.exif.imageIfd['Make'] = hersteller;
      bild.exif.imageIfd['Model'] = 'T1';
    }
    return File('${ordner.path}/quelle_$farbe/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(img.encodeJpg(bild));
  }

  Future<bool> archiviert(Map<String, Object?> r) async {
    expect(r['ausgang'], 'imported', reason: '${r['fehler']}');
    return (await db.assetById(r['aufnahme']! as String))!.isArchived;
  }

  test('der Browser liest die Regel mit Auslöser und Aktion', () async {
    final d = await liesJson('GET', 'regeln');
    final r = (d['regeln']! as List).single as Map;
    expect(r['ausloeser'], 'herkunft');
    expect(r['begriff'], 'empfangen');
    expect(r['archivieren'], isTrue);
  });

  test(
    'Hochladen ohne Plan: Boten-Bild ins Archiv, Kamerafoto nicht',
    () async {
      final bote = await bereich.hochladen.importiereDatei(
        foto('IMG-20241224-WA0003.jpg', 20),
        {'name': 'IMG-20241224-WA0003.jpg'},
      );
      final kamera = await bereich.hochladen.importiereDatei(
        foto('DSCF0001.jpg', 40, hersteller: 'Testkamera'),
        {'name': 'DSCF0001.jpg'},
      );
      expect(await archiviert(bote), isTrue);
      expect(await archiviert(kamera), isFalse);
    },
  );

  /// Ein Video ohne lesbare Kameradaten, wie viele Kameras es ablegen.
  File video(String name, int n) => File('${ordner.path}/film_$n/$name')
    ..createSync(recursive: true)
    ..writeAsBytesSync(List.generate(4096, (i) => (i * n) % 251));

  test(
    'Hochladen: ein Kameravideo ohne Hersteller bleibt, eines aus dem Messenger nicht',
    () async {
      final eigen = await bereich.hochladen.importiereDatei(
        video('MVI_0001.MOV', 3),
        {'name': 'MVI_0001.MOV'},
      );
      final bote = await bereich.hochladen.importiereDatei(
        video('VID-20241224-WA0001.mp4', 5),
        {'name': 'VID-20241224-WA0001.mp4'},
      );
      expect(await archiviert(eigen), isFalse);
      expect(await archiviert(bote), isTrue);

      // Mit Plan genauso.
      final stand = await ImportPlanDienst(
        db,
        bereich.bibliothek.importe,
      ).aktuellerRegelstand();
      final datei = video('MVI_0002.MOV', 7);
      final r = await bereich.hochladen.importiereDatei(datei, {
        'name': 'MVI_0002.MOV',
        'sha256': sha256.convert(datei.readAsBytesSync()).toString(),
        'regelstand': stand,
      });
      expect(await archiviert(r), isFalse);
      expect((r['regeln'] as Map?)?['archivieren'] ?? false, isFalse);
    },
  );

  test('Hochladen mit Plan: der Beleg nennt das Archiv', () async {
    final stand = await ImportPlanDienst(
      db,
      bereich.bibliothek.importe,
    ).aktuellerRegelstand();
    final datei = foto('Screenshot_20241224-101500.jpg', 60);
    final r = await bereich.hochladen.importiereDatei(datei, {
      'name': 'Screenshot_20241224-101500.jpg',
      'sha256': sha256.convert(datei.readAsBytesSync()).toString(),
      'regelstand': stand,
    });
    expect(await archiviert(r), isTrue);
    final beleg = r['regeln']! as Map;
    expect(beleg['archivieren'], isTrue);
    expect(beleg['regeln'], ['Empfangenes']);
  });

  test('der Beleg trägt das Archiv auch ohne Treffer', () {
    final leer = Hochladen.regelbeleg(
      const ImportPlanEintrag(pfad: 'a.jpg', art: ImportPlanArt.neu),
    );
    expect(leer['archivieren'], isFalse);
  });

  test('auf Vorhandenes anwenden, mit Probelauf', () async {
    await bereich.hochladen.importiereDatei(
      foto('IMG-20241224-WA0003.jpg', 80),
      {'name': 'IMG-20241224-WA0003.jpg'},
    );
    // Zurückgeholt: Erst Anwenden legt es wieder hinein.
    final id = (await db.select(db.assets).get()).single.id;
    await db.fuehreAus(ArchivSetzen([id], false));
    final probe = await liesJson('POST', 'regeln/web1/anwenden?probe=1', {});
    expect(probe['treffer'], 1);
    expect((await db.assetById(id))!.isArchived, isFalse);
    await liesJson('POST', 'regeln/web1/anwenden', {});
    expect((await db.assetById(id))!.isArchived, isTrue);
  });

  test('der Browser bietet Auslöser und Aktion an, auf Deutsch und Englisch', () {
    final app = File('web/app.js').readAsStringSync();
    final seite = File('web/index.html').readAsStringSync();
    final laden = File('web/hochladen.js').readAsStringSync();
    final texte = File('web/texte.js').readAsStringSync();
    expect(seite, contains('<option value="herkunft">'));
    expect(seite, contains('data-ausloeser="herkunft"'));
    expect(seite, contains('<input name="archivieren" type="checkbox">'));
    expect(app, contains('auto_archive: f.archivieren.checked'));
    expect(app, contains("w.ai_tag_term = 'empfangen';"));
    // Gleich nach dem Speichern die Vorschau auf Vorhandenes.
    expect(app, contains('autoregelAnwenden(regel, { still: true })'));
    expect(laden, contains('if (p.archivieren)'));
    for (final d in [
      'Herkunft: Bildschirmfoto/Messenger',
      'Wie der Suchfilter „Empfangen“: Bildschirmfotos, Bilder aus Messengern und Fotos ohne Kameradaten, auch Scans.',
      'Ins Archiv legen',
      'Ins Archiv',
      'Ins Archiv gelegt',
    ]) {
      expect(
        app.contains("t('$d'") || seite.contains(d) || laden.contains(d),
        isTrue,
        reason: d,
      );
      expect(texte, contains("  '$d': '"), reason: d);
    }
  });
}
