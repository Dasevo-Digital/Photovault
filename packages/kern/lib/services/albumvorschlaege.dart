/// **„Passt zu diesem Album“** (#602).
///
/// Ein Album füllt man selten in einem Zug. Was später dazukommt, liegt
/// irgendwo in der Bibliothek: dieselbe Feier aus einem anderen Telefon,
/// der dritte Tag desselben Urlaubs, dieselben Leute ein Jahr später.
/// Hier wird nach drei Hinweisen gesucht, und nur der erste trägt allein:
///
/// * **Bild** – das ähnlichste Foto des Albums im Bildraum (CLIP), nicht
///   der Mittelwert: Ein Urlaubsalbum hat Strand und Stadt, und ihr Mittel
///   gleicht keinem von beiden (derselbe Grund wie bei den
///   Gesichtsvorschlägen).
/// * **Zeit** – aufgenommen im Zeitraum des Albums, drei Tage Spiel.
/// * **Personen** – jemand ist darauf, der im Album oft vorkommt.
///
/// Zeit und Personen heben ein Foto, das schon ähnlich aussieht, über die
/// Schwelle; ein Foto, das nur zur selben Zeit entstand, schlägt die Suche
/// nicht vor – sonst wäre jedes Foto jener Woche dabei.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../berechne.dart';
import '../db/database.dart';

/// Wie viele Fotos des Albums höchstens verglichen werden – gleichmässig
/// über das Album gezogen (siehe `stichprobe` in face_suggestions.dart).
const albumHoechstensVergleiche = 60;

/// Ab hier gilt ein Foto allein nach dem Bild als passend …
const albumPasstAb = 0.82;

/// … und ab hier, wenn Zeit oder Personen dazu passen.
const albumPasstMitHinweisAb = 0.72;

/// Wie viele Vorschläge höchstens.
const albumHoechstensVorschlaege = 80;

/// Ein vorgeschlagenes Foto: wie ähnlich es dem nächsten Albumfoto ist und
/// welche Hinweise dazukamen.
typedef Albumvorschlag = ({
  String id,
  double aehnlichkeit,
  bool imZeitraum,
  bool gleichePersonen,
});

/// Das ähnlichste Albumfoto zu jedem Kandidaten – rein, ohne Datenbank.
/// Liefert nur, was über [albumPasstMitHinweisAb] liegt.
Map<String, double> naechsteImAlbum(
  List<Float32List> album,
  Map<String, Float32List> kandidaten,
) {
  final probe = album.length <= albumHoechstensVergleiche
      ? album
      : [
          for (var i = 0; i < albumHoechstensVergleiche; i++)
            album[(i * album.length / albumHoechstensVergleiche).floor()],
        ];
  final aus = <String, double>{};
  for (final e in kandidaten.entries) {
    var beste = -1.0;
    for (final a in probe) {
      final s = _skalar(a, e.value);
      if (s > beste) beste = s;
    }
    if (beste >= albumPasstMitHinweisAb) aus[e.key] = beste;
  }
  return aus;
}

/// Wählt aus den Ähnlichkeiten ([naechsteImAlbum]) und den Hinweisen aus
/// – rein, ohne Datenbank.
List<Albumvorschlag> waehleAlbumvorschlaege({
  required Map<String, double> aehnlich,
  required Map<String, DateTime> wann,
  required DateTime? von,
  required DateTime? bis,
  required Map<String, Set<String>> personenJeFoto,
  required Set<String> albumPersonen,
}) {
  final spiel = const Duration(days: 3);
  final liste = <Albumvorschlag>[];
  for (final MapEntry(key: id, value: s) in aehnlich.entries) {
    final w = wann[id];
    final imZeitraum =
        w != null &&
        von != null &&
        bis != null &&
        !w.isBefore(von.subtract(spiel)) &&
        !w.isAfter(bis.add(spiel));
    final gleichePersonen = (personenJeFoto[id] ?? const <String>{}).any(
      albumPersonen.contains,
    );
    if (s >= albumPasstAb || imZeitraum || gleichePersonen) {
      liste.add((
        id: id,
        aehnlichkeit: s,
        imZeitraum: imZeitraum,
        gleichePersonen: gleichePersonen,
      ));
    }
  }
  double wert(Albumvorschlag v) =>
      v.aehnlichkeit +
      (v.imZeitraum ? 0.05 : 0) +
      (v.gleichePersonen ? 0.05 : 0);
  liste.sort((a, b) => wert(b).compareTo(wert(a)));
  return liste.length <= albumHoechstensVorschlaege
      ? liste
      : liste.sublist(0, albumHoechstensVorschlaege);
}

/// Die Vorschläge für das Album [albumId], die passenden Zeilen in der
/// Reihenfolge der Vorschläge. Leer ohne Bildvektoren.
Future<List<({AssetData asset, Albumvorschlag vorschlag})>>
albumvorschlaegeFuer(AppDatabase db, String albumId) async {
  final imAlbum = await db.assetsInAlbumOnce(albumId);
  if (imAlbum.isEmpty) return const [];
  final vektoren = await db.einbettungenImSpeicher();
  final drin = {for (final a in imAlbum) a.id};
  final albumVektoren = [for (final a in imAlbum) ?vektoren[a.id]];
  if (albumVektoren.isEmpty) return const [];
  // 60 Albumfotos gegen die ganze Bibliothek sind bei 50 000 Fotos über
  // eine Milliarde Multiplikationen – im eigenen Isolat, sonst steht die
  // App sekundenlang (#617).
  final aehnlich = await berechne(_naechsteImAlbum, (
    album: albumVektoren,
    kandidaten: {
      for (final e in vektoren.entries)
        if (!drin.contains(e.key)) e.key: e.value,
    },
  ));
  if (aehnlich.isEmpty) return const [];

  // Nur für die, die nach dem Bild in Frage kommen, die Zeilen und
  // Gesichter – nicht für die ganze Bibliothek.
  final zeilen = {
    for (final a in await db.assetsByIds(aehnlich.keys.toList()))
      if (!a.isTrashed && !a.isLocked) a.id: a,
  };
  aehnlich.removeWhere((id, _) => !zeilen.containsKey(id));

  final zeiten = [for (final a in imAlbum) a.anzeigeDatum];
  final personenImAlbum = await db.personenJeAufnahme(drin.toList());
  // Wer in mindestens einem Fünftel der Albumfotos vorkommt (und
  // mindestens zweimal): Ein Gast auf einem einzigen Bild macht nicht jedes
  // Foto von ihm passend.
  final zaehler = <String, int>{};
  for (final ps in personenImAlbum.values) {
    for (final p in ps) {
      zaehler[p] = (zaehler[p] ?? 0) + 1;
    }
  }
  final schwelle = math.max(2, (imAlbum.length / 5).ceil());
  final albumPersonen = {
    for (final MapEntry(key: p, value: n) in zaehler.entries)
      if (n >= schwelle) p,
  };

  final gewaehlt = waehleAlbumvorschlaege(
    aehnlich: aehnlich,
    wann: {for (final a in zeilen.values) a.id: a.anzeigeDatum},
    von: zeiten.reduce((a, b) => a.isBefore(b) ? a : b),
    bis: zeiten.reduce((a, b) => a.isAfter(b) ? a : b),
    personenJeFoto: albumPersonen.isEmpty
        ? const {}
        : await db.personenJeAufnahme(aehnlich.keys.toList()),
    albumPersonen: albumPersonen,
  );
  return [for (final v in gewaehlt) (asset: zeilen[v.id]!, vorschlag: v)];
}

Map<String, double> _naechsteImAlbum(
  ({List<Float32List> album, Map<String, Float32List> kandidaten}) e,
) => naechsteImAlbum(e.album, e.kandidaten);

/// Das Skalarprodukt – bei normierten Vektoren (so liefert sie CLIP) die
/// Kosinusähnlichkeit.
double _skalar(Float32List a, Float32List b) {
  var s = 0.0;
  for (var i = 0; i < a.length; i++) {
    s += a[i] * b[i];
  }
  return s;
}
