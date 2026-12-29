import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/gemeinsam.dart';

/// #753: Ein misslungener Ausschluss aus den Gerätesicherungen verschwand
/// mit den Fehlern von Widget und Teilen. Kopie und Token gingen dann
/// unbemerkt mit in iCloud- und Rechner-Backups.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const kanal = MethodChannel('de.dasevo.photovault/gemeinsam');
  final bote =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final aufrufe = <String>[];
  var scheitertNoch = 0;
  final protokoll = <String>[];
  late DebugPrintCallback vorher;

  setUp(() {
    aufrufe.clear();
    protokoll.clear();
    scheitertNoch = 0;
    vorher = debugPrint;
    debugPrint = (m, {wrapWidth}) => protokoll.add('$m');
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    bote.setMockMethodCallHandler(kanal, (aufruf) async {
      aufrufe.add(aufruf.method);
      if (scheitertNoch > 0) {
        scheitertNoch--;
        throw PlatformException(code: 'backup', message: 'nein');
      }
      return null;
    });
  });

  tearDown(() {
    debugPrint = vorher;
    debugDefaultTargetPlatformOverride = null;
    bote.setMockMethodCallHandler(kanal, null);
  });

  test('ein Fehler kommt an und steht im Protokoll', () async {
    scheitertNoch = 2;
    expect(await Gemeinsam.ohneBackup('/kopie'), isFalse);
    expect(aufrufe, ['ohneBackup', 'ohneBackup']);
    expect(protokoll.single, contains('Gerätesicherungen'));
    expect(protokoll.single, contains('backup'));
  });

  test('ein einmaliger Fehler heilt im zweiten Versuch', () async {
    scheitertNoch = 1;
    expect(await Gemeinsam.ohneBackup('/kopie'), isTrue);
    expect(aufrufe, ['ohneBackup', 'ohneBackup']);
    expect(protokoll, isEmpty);
  });

  test('ohne Fehler ein Aufruf', () async {
    expect(await Gemeinsam.ohneBackup('/kopie'), isTrue);
    expect(aufrufe, ['ohneBackup']);
  });

  test('Widget und Teilen bleiben bei Fehlern still', () async {
    scheitertNoch = 1;
    await Gemeinsam.setzeAppSperre(true);
    expect(aufrufe, ['appSperre']);
    expect(protokoll, isEmpty);
  });

  test('ohne Kanal (Tests, Hintergrund-Engine) kein Fehler', () async {
    bote.setMockMethodCallHandler(kanal, null);
    expect(await Gemeinsam.ohneBackup('/kopie'), isTrue);
  });
}
