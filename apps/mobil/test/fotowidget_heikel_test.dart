// #727: Bei der Wahl der Quelle des Android-Widgets „Fotos aus …“ fragt die
// Auswahl den Server nach heiklen Fotos; „Weglassen“ merkt sich das Widget.
// Kotlin läuft hier nicht – geprüft wird am Quelltext, gebaut mit
// `flutter build apk --debug`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _kotlin = 'android/app/src/main/kotlin/de/dasevo/photovault';

Set<String> _namen(String datei) => {
  for (final m in RegExp(
    r'<(?:string|plurals) name="([^"]+)"',
  ).allMatches(File(datei).readAsStringSync()))
    m.group(1)!,
};

void main() {
  test('die Wahl fragt bei Album und Person, nicht bei geteilten Alben', () {
    final wahl = File('$_kotlin/FotowidgetWahl.kt').readAsStringSync();
    expect(wahl, contains('v.schicke("api/v1/heikel"'));
    expect(wahl, contains('if (art != "album" && art != "person")'));
    expect(wahl, contains('.put("art", "trotzdemTeilen")'));
    // Ohne Antwort des Servers wird weggelassen, nicht ungefragt gezeigt.
    expect(
      wahl,
      contains('ohne = if (gemerkt) emptyList() else heikel.map { it.id }'),
    );
  });

  test('das Widget zeigt nichts, was weggelassen wurde', () {
    final widget = File('$_kotlin/Fotowidget.kt').readAsStringSync();
    expect(widget, contains('it.optString("id") !in ohne'));
    expect(widget, contains('stand.ohne(id)'));
  });

  test('jeder Text des Widgets steht auf Deutsch und Englisch', () {
    final en = _namen('android/app/src/main/res/values/fotowidget.xml');
    final de = _namen('android/app/src/main/res/values-de/fotowidget.xml');
    expect(de, en);
    expect(en, contains('fotowidget_heikel_text'));
  });
}
