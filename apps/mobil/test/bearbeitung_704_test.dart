// #704: Eine in der Fotos-App bearbeitete Aufnahme kommt über den eigenen
// Kanal als JPEG mit Aufnahmedaten; photo_manager (neu kodiert, ohne
// Angaben) bleibt nur der Rückfall.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/sicherung/photo_manager_rolle.dart';

void main() {
  final rueckfallDatei = File('rueckfall.jpg');

  Future<(File?, int)> lade(Future<String?> Function() kanal) async {
    var rueckfaelle = 0;
    final f = await PhotoManagerRolle.bearbeitungLaden(
      kanal: kanal,
      rueckfall: () async {
        rueckfaelle++;
        return rueckfallDatei;
      },
    );
    return (f, rueckfaelle);
  }

  test('#704 die Bearbeitung kommt über den eigenen Kanal', () async {
    final (f, rueckfaelle) = await lade(
      () async => '/tmp/zusatzfotos/x/FullSizeRender-jpeg.jpg',
    );
    expect(f?.path, '/tmp/zusatzfotos/x/FullSizeRender-jpeg.jpg');
    expect(rueckfaelle, 0);
  });

  test('#704 ohne Ergebnis des Kanals der bisherige Weg', () async {
    for (final kanal in <Future<String?> Function()>[
      () async => null,
      () async => throw PlatformException(code: 'fotos'),
      () async => throw MissingPluginException(),
    ]) {
      final (f, rueckfaelle) = await lade(kanal);
      expect(f, rueckfallDatei);
      expect(rueckfaelle, 1);
    }
  });
}
