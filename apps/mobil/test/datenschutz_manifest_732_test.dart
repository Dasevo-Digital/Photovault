// #732: Apple prüft das Datenschutz-Manifest jeder Erweiterung für sich
// (ITMS-91053). Wer UserDefaults nutzt, nennt es mit Grund; der
// Zwischenspeicher des Widgets geht nicht ins Backup.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Die Gründe, die das Manifest in [ordner] für [kategorie] nennt.
Set<String> _gruende(String ordner, String kategorie) {
  final xml = File('ios/$ordner/PrivacyInfo.xcprivacy').readAsStringSync();
  final eintrag = RegExp(
    '<string>$kategorie</string>\\s*'
    r'<key>NSPrivacyAccessedAPITypeReasons</key>\s*<array>(.*?)</array>',
    dotAll: true,
  ).firstMatch(xml);
  if (eintrag == null) return const {};
  return {
    for (final m in RegExp(
      r'<string>([^<]+)</string>',
    ).allMatches(eintrag.group(1)!))
      m.group(1)!,
  };
}

/// Ob ein Swift-Code im Ordner der Erweiterung [ordner] UserDefaults
/// aufruft.
bool _nutztUserDefaults(String ordner) => Directory('ios/$ordner')
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.swift'))
    .any((f) => f.readAsStringSync().contains('UserDefaults'));

void main() {
  const userDefaults = 'NSPrivacyAccessedAPICategoryUserDefaults';

  for (final ordner in ['Erinnerung', 'AnPhotoVault', 'Sofortsicherung']) {
    test('$ordner: UserDefaults steht mit Grund im Manifest', () {
      expect(_nutztUserDefaults(ordner), isTrue, reason: 'sonst entbehrlich');
      expect(_gruende(ordner, userDefaults), contains('CA92.1'));
    });
  }

  test('die Teilen-Erweiterung nennt weiter die Dateizeiten', () {
    expect(
      _gruende('AnPhotoVault', 'NSPrivacyAccessedAPICategoryFileTimestamp'),
      contains('C617.1'),
    );
  });

  test('der Zwischenspeicher des Widgets geht nicht ins Backup', () {
    final widget = File(
      'ios/Erinnerung/ErinnerungWidget.swift',
    ).readAsStringSync();
    expect(widget, contains('isExcludedFromBackup = true'));
    expect(widget, contains('ohneBackup(ordner)'));
  });
}
