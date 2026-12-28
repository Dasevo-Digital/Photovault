// #722: Regeln auf die Herkunft sehen eine Aufnahme einzeln an – in Dart,
// was der Suchfilter „empfangen“ in SQL prüft.
import 'package:kern/db/database.dart';
import 'package:kern/services/regelpruefung.dart';
import 'package:kern/services/search_filters.dart';
import 'package:test/test.dart';

void main() {
  Aufnahmeherkunft von(String? hersteller, String name) =>
      herkunftVon(hersteller: hersteller, dateiname: name);

  test('mit Hersteller und gewöhnlichem Namen: aus einer Kamera', () {
    expect(von('Apple', 'IMG_0001.HEIC'), Aufnahmeherkunft.kamera);
    expect(von('FUJIFILM', 'DSCF1234.JPG'), Aufnahmeherkunft.kamera);
  });

  test('ohne Hersteller: empfangen, auch ein leerer', () {
    expect(von(null, 'IMG_0001.PNG'), Aufnahmeherkunft.empfangen);
    expect(von('', 'scan.tif'), Aufnahmeherkunft.empfangen);
  });

  test('Namen von Boten und Bildschirmfotos, gross oder klein', () {
    for (final name in [
      'IMG-20240512-WA0003.jpg',
      'VID-20240512-WA0001.mp4',
      'signal-2024-05-12-101500.jpg',
      'photo_2024-05-12_10-15-00.jpg',
      'video_2024-05-12_10-15-00.mp4',
      'Screenshot_20240512-101500.png',
      'Screen Shot 2024-05-12 at 10.15.00.png',
      'Bildschirmfoto 2024-05-12 um 10.15.00.png',
      'SCR-20240512-abc.png',
    ]) {
      expect(von('Apple', name), Aufnahmeherkunft.empfangen, reason: name);
    }
  });

  test('ähnliche Namen bleiben Kamerafotos', () {
    // `photo_____-__-__%` verlangt genau vier Zeichen nach dem Unterstrich.
    expect(von('Apple', 'photo_2024.jpg'), Aufnahmeherkunft.kamera);
    expect(von('Apple', 'mein-screenshot.png'), Aufnahmeherkunft.kamera);
    expect(von('Apple', 'IMG_20240512_WA.jpg'), Aufnahmeherkunft.kamera);
  });

  test('die SQL-Fassung nennt dieselben Muster', () {
    final sql = empfangenSql('assets.');
    for (final m in botennamen) {
      expect(sql, contains("lower(assets.original_file_name) LIKE '$m'"));
    }
    expect(sql, startsWith('(NOT ('));
  });

  group('regelTrifftZu mit der Herkunft', () {
    const regel = AutomationRuleData(
      id: 'r',
      name: 'Empfangenes',
      triggerType: 'herkunft',
      aiTagTerm: 'empfangen',
      autoFavorite: false,
      autoArchive: true,
    );

    test('trifft Empfangenes, nicht Kamerafotos', () {
      expect(
        regelTrifftZu(regel, herkunft: Aufnahmeherkunft.empfangen),
        isTrue,
      );
      expect(regelTrifftZu(regel, herkunft: Aufnahmeherkunft.kamera), isFalse);
    });

    test('ohne bekannte Herkunft nie – etwa nach der Bilderkennung', () {
      expect(regelTrifftZu(regel, kiTags: const ['Strand']), isFalse);
      expect(regelTrifftZu(regel, herkunft: Aufnahmeherkunft.alle), isFalse);
    });
  });
}
