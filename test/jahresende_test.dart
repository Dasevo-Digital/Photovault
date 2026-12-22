import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kern/services/jahresende.dart';

/// Die Karte „Dein Jahr“ zum Jahresende (#684): wann sie erscheint, für
/// welches Jahr, und dass sie weggeklickt bleibt.
void main() {
  test('vom 20.12. bis 31.01., für das Jahr, das zu Ende geht', () {
    expect(jahresendeJahr(DateTime(2026, 12, 19)), isNull);
    expect(jahresendeJahr(DateTime(2026, 12, 20)), 2026);
    expect(jahresendeJahr(DateTime(2026, 12, 31, 23, 59)), 2026);
    expect(jahresendeJahr(DateTime(2027, 1, 1)), 2026);
    expect(jahresendeJahr(DateTime(2027, 1, 31, 23, 59)), 2026);
    expect(jahresendeJahr(DateTime(2027, 2, 1)), isNull);
    expect(jahresendeJahr(DateTime(2026, 7, 1)), isNull);
  });

  test('weggeklickt bleibt sie weg, im nächsten Jahr kommt sie wieder', () {
    expect(jahresendeKarteFuer(DateTime(2026, 12, 22), {}), 2026);
    expect(jahresendeKarteFuer(DateTime(2026, 12, 22), {2026}), isNull);
    expect(jahresendeKarteFuer(DateTime(2027, 1, 10), {2026}), isNull);
    expect(jahresendeKarteFuer(DateTime(2027, 12, 20), {2026}), 2027);
  });

  test('der gemerkte Text: lesbar, robust, nur die jüngsten Jahre', () {
    expect(jahresendeAusJson(jahresendeAlsJson({2026, 2024})), {2024, 2026});
    expect(jahresendeAusJson(null), isEmpty);
    expect(jahresendeAusJson('kaputt'), isEmpty);
    expect(jahresendeAusJson('[2026]'), isEmpty);
    expect(jahresendeAusJson('{"weggeklickt":[2026,"x"]}'), {2026});
    expect(
      jahresendeAusJson(
        jahresendeAlsJson({2019, 2020, 2021, 2022, 2023, 2024, 2025}),
      ),
      {2021, 2022, 2023, 2024, 2025},
    );
  });

  test('der Merker schreibt eine Datei je Gerät', () async {
    final ordner = Directory.systemTemp.createTempSync('pv_jahresende');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final datei = File(
      '${ordner.path}/unter/ordner/${JahresendeMerker.dateiname}',
    );
    final merker = JahresendeMerker(datei);
    expect(await merker.weggeklickt(), isEmpty, reason: 'ohne Datei');
    await merker.wegklicken(2026);
    await merker.wegklicken(2026);
    await merker.wegklicken(2027);
    expect(await JahresendeMerker(datei).weggeklickt(), {2026, 2027});
    expect(File('${datei.path}.neu').existsSync(), isFalse);
    datei.writeAsStringSync('{');
    expect(await merker.weggeklickt(), isEmpty, reason: 'kaputt = nichts');
  });
}
