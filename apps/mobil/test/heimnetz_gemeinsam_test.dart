import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kern/abgleich/heimnetz.dart';
import 'package:photo_vault_mobil/gemeinsam.dart';
import 'package:photo_vault_mobil/sitzung.dart';

/// Widget und Teilen-Erweiterung bekommen die Heimadresse samt
/// Fingerabdruck mit der Verbindung (#699, GemeinsameVerbindung.swift).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const kanal = MethodChannel('de.dasevo.photovault/gemeinsam');
  final bote =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> aufrufe;

  setUp(() {
    aufrufe = [];
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    bote.setMockMethodCallHandler(kanal, (aufruf) async {
      aufrufe.add(aufruf);
      return null;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    bote.setMockMethodCallHandler(kanal, null);
  });

  test('mit Heimadresse gehen Adresse und Fingerabdruck mit', () async {
    final heim = Heimadresse(Uri.parse('https://nas.example:8791/'), 'ab' * 32);
    await Gemeinsam.setze(
      Uri.parse('https://fotos.example/'),
      'token',
      heim: heim,
    );
    expect(aufrufe.single.method, 'setze');
    expect(aufrufe.single.arguments, {
      'server': 'https://fotos.example/',
      'token': 'token',
      'heim': 'https://nas.example:8791/',
      'fingerabdruck': 'ab' * 32,
    });
  });

  test('ohne Heimadresse nur Server und Token', () async {
    await Gemeinsam.setze(Uri.parse('https://fotos.example/'), 'token');
    expect(aufrufe.single.arguments, {
      'server': 'https://fotos.example/',
      'token': 'token',
    });
  });

  test('ohne Sitzung keine Angabe zum Heimnetz', () {
    expect(Sitzung().imHeimnetz, isNull);
  });
}
