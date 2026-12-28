import 'package:kern/db/database.dart';
import 'package:uuid/uuid.dart';

import 'kamerarolle.dart';
import 'stand.dart';

/// Übernimmt Favoriten und gewählte Alben des Telefons in die Bibliothek
/// (#542) – wie Immich und Ente es tun.
///
/// **Nur hinzufügen.** Ein Favorit des Telefons wird Favorit, ein Foto im
/// gewählten Album des Telefons kommt ins zugeordnete Album der Bibliothek.
/// Zurückgenommen oder entfernt wird nie etwas, und was einmal übernommen
/// ist, merkt sich der Stand: Nimmt jemand in Photo Vault den Favoriten
/// zurück oder ein Foto aus dem Album, kommt es nicht beim nächsten Lauf
/// wieder.
///
/// **Ein Album je Album.** Das Album der Bibliothek wird beim ersten Mal
/// angelegt – oder das gleichnamige genommen, das es schon gibt – und die
/// Zuordnung gemerkt; spätere Läufe legen kein neues an. Ist das Album in
/// der Bibliothek inzwischen gelöscht, bleibt es gelöscht.
///
/// Wie beim Stapeln der Serien zählen nur gesicherte Einträge, die die
/// Kopie der Bibliothek schon kennt; die übrigen kommen beim nächsten Mal.
class Uebernahme {
  const Uebernahme({required this.stand, required this.db});

  final Sicherungsstand stand;
  final AppDatabase db;

  /// Gibt zurück, wie viele Favoriten gesetzt und wie viele Fotos in Alben
  /// gelegt wurden – die Ritualfotos ([ritualfotos]) mitgezählt.
  Future<({int favoriten, int inAlben})> fuehreAus(
    List<Rolleneintrag> alle,
    List<Telefonalbum> alben,
  ) async {
    final e = stand.einstellungen;
    final ritual = await ritualfotos();
    if (!e.favoritenUebernehmen && e.albenUebernehmen.isEmpty) {
      return (favoriten: 0, inAlben: ritual);
    }
    final gesichert = stand.gesichertMitAufnahme();
    var favoriten = 0;
    if (e.favoritenUebernehmen) {
      favoriten = await _favoriten(alle, gesichert);
    }
    var inAlben = ritual;
    for (final a in alben) {
      if (e.albenUebernehmen.contains(a.id)) {
        inAlben += await _album(a, gesichert);
      }
    }
    return (favoriten: favoriten, inAlben: inAlben);
  }

  /// Legt gesicherte Ritualfotos (#725) in das Album ihres Rituals – gleich,
  /// was für Favoriten und Alben des Telefons eingestellt ist: Das Foto
  /// wurde für dieses Album aufgenommen. Gibt zurück, wie viele dazukamen.
  ///
  /// Wie die übrigen Fotos erst, wenn die Kopie der Bibliothek sie kennt;
  /// bis dahin bleiben sie gemerkt. Ist das Album inzwischen gelöscht,
  /// fällt das Foto aus der Liste und bleibt in der Bibliothek.
  Future<int> ritualfotos() async {
    final offen = stand.ritualfotos();
    if (offen.isEmpty) return 0;
    final gesichert = stand.gesichertMitAufnahme();
    final zeilen = await _bekannt([
      for (final r in offen)
        if (gesichert[r.lokal] case final g?) g.aufnahme,
    ]);
    final fertig = <String>[];
    final jeAlbum = <String, Set<String>>{};
    for (final r in offen) {
      final aufnahme = gesichert[r.lokal]?.aufnahme;
      if (aufnahme == null || !zeilen.containsKey(aufnahme)) continue;
      fertig.add(r.lokal);
      if (!await db.albumVorhanden(r.album)) continue;
      jeAlbum.putIfAbsent(r.album, () => {}).add(aufnahme);
    }
    var n = 0;
    for (final MapEntry(key: album, value: ids) in jeAlbum.entries) {
      final drin = await db.imAlbum(album, ids.toList());
      final neu = ids.difference(drin);
      if (neu.isNotEmpty) await db.fuehreAus(AlbumFuellen(album, neu.toList()));
      n += neu.length;
    }
    stand.vergissRitualfotos(fertig);
    return n;
  }

  Future<int> _favoriten(
    List<Rolleneintrag> alle,
    Map<String, ({int geaendert, String aufnahme})> gesichert,
  ) async {
    final schon = stand.uebernommeneFavoriten();
    final offen = <String, String>{
      for (final x in alle)
        if (x.favorit && !schon.contains(x.id))
          if (gesichert[x.id] case final g?) x.id: g.aufnahme,
    };
    if (offen.isEmpty) return 0;
    final zeilen = await _bekannt(offen.values);
    final setzen = <String>{};
    final erledigt = <String>[];
    for (final MapEntry(key: lokal, value: aufnahme) in offen.entries) {
      final z = zeilen[aufnahme];
      if (z == null) continue;
      erledigt.add(lokal);
      if (!z.isFavorite) setzen.add(aufnahme);
    }
    if (setzen.isNotEmpty) {
      await db.fuehreAus(FavoritSetzen(setzen.toList(), true));
    }
    stand.merkeFavoriten(erledigt);
    return setzen.length;
  }

  Future<int> _album(
    Telefonalbum a,
    Map<String, ({int geaendert, String aufnahme})> gesichert,
  ) async {
    final schon = stand.uebernommenIn(a.id);
    final offen = <String, String>{
      for (final lokal in a.eintraege)
        if (!schon.contains(lokal))
          if (gesichert[lokal] case final g?) lokal: g.aufnahme,
    };
    if (offen.isEmpty) return 0;
    final zeilen = await _bekannt(offen.values);
    if (zeilen.isEmpty) return 0;
    final albumId = await _albumFuer(a);
    if (albumId == null) return 0;
    final bekannt = {
      for (final MapEntry(key: lokal, value: aufnahme) in offen.entries)
        if (zeilen.containsKey(aufnahme)) lokal: aufnahme,
    };
    final drin = await db.imAlbum(albumId, bekannt.values.toSet().toList());
    final neu = {
      for (final aufnahme in bekannt.values)
        if (!drin.contains(aufnahme)) aufnahme,
    };
    if (neu.isNotEmpty) {
      await db.fuehreAus(AlbumFuellen(albumId, neu.toList()));
    }
    stand.merkeIn(a.id, bekannt.keys);
    return neu.length;
  }

  /// Das Album der Bibliothek zu [a] – gemerkt, gleichnamig oder neu.
  /// `null`, wenn das gemerkte inzwischen gelöscht ist.
  Future<String?> _albumFuer(Telefonalbum a) async {
    final gemerkt = stand.albumZu(a.id);
    if (gemerkt != null) {
      return await db.albumVorhanden(gemerkt) ? gemerkt : null;
    }
    final name = a.name.trim();
    final gleich = (await db.alleAlben())
        .where((x) => x.name.trim().toLowerCase() == name.toLowerCase())
        .firstOrNull;
    final id = gleich?.id ?? const Uuid().v4();
    if (gleich == null) {
      await db.fuehreAus(AlbumAnlegen(id, name, DateTime.now()));
    }
    stand.ordneZu(a.id, id);
    return id;
  }

  /// Die Zeilen der Kopie zu [aufnahmen] – ohne Papierkorb und Gesperrtes.
  Future<Map<String, AssetData>> _bekannt(Iterable<String> aufnahmen) async {
    final ids = aufnahmen.toSet().toList();
    final aus = <String, AssetData>{};
    for (var i = 0; i < ids.length; i += 500) {
      final teil = ids.sublist(i, i + 500 > ids.length ? ids.length : i + 500);
      for (final z in await (db.select(
        db.assets,
      )..where((t) => t.id.isIn(teil))).get()) {
        if (!z.isTrashed && !z.isLocked) aus[z.id] = z;
      }
    }
    return aus;
  }
}
