part of '../database.dart';

/// Albenordner, Albumbeschreibung und Reihenfolgen von Hand (#542).
///
/// Geschrieben wird nur über die Befehle in `befehle/alben.dart` – sie
/// tragen die Werte schon fertig (Stellen, Ordner), damit Gerät und Server
/// dasselbe schreiben.
extension AlbenordnungAbfragen on AppDatabase {
  /// Die Ordner in ihrer Reihenfolge: erst die verschobenen nach Stelle,
  /// dann die übrigen nach Namen.
  Stream<List<AlbumOrdnerData>> watchAlbumOrdner() =>
      (select(albumOrdner)..orderBy(_ordnerFolge)).watch();

  Future<List<AlbumOrdnerData>> alleAlbumOrdner() =>
      (select(albumOrdner)..orderBy(_ordnerFolge)).get();

  static final _ordnerFolge = <OrderingTerm Function($AlbumOrdnerTable)>[
    (t) => OrderingTerm.asc(t.position.isNull()),
    (t) => OrderingTerm.asc(t.position),
    (t) => OrderingTerm.asc(t.name.collate(Collate.noCase)),
  ];

  Future<void> legeAlbumOrdnerAn(AlbumOrdnerCompanion ordner) =>
      into(albumOrdner).insertOnConflictUpdate(ordner);

  Future<void> benenneAlbumOrdnerUm(String ordnerId, String name) =>
      (update(albumOrdner)..where((t) => t.id.equals(ordnerId))).write(
        AlbumOrdnerCompanion(name: Value(name)),
      );

  /// Löscht den Ordner; seine Alben kommen nach oben, hinter die dort
  /// schon verschobenen (Stelle `null`). Die Alben selbst bleiben.
  Future<void> loescheAlbumOrdner(String ordnerId) => transaction(() async {
    await (update(albums)..where((t) => t.ordnerId.equals(ordnerId))).write(
      const AlbumsCompanion(ordnerId: Value(null), position: Value(null)),
    );
    await (delete(albumOrdner)..where((t) => t.id.equals(ordnerId))).go();
  });

  /// Setzt Ordner und Stelle der Alben aus [alben]. Ein Album, das es
  /// nicht (mehr) gibt, wird übersprungen.
  Future<void> ordneAlbenEin(
    Map<String, ({String? ordnerId, double? position})> alben,
  ) => batch((b) {
    for (final e in alben.entries) {
      b.update(
        albums,
        AlbumsCompanion(
          ordnerId: Value(e.value.ordnerId),
          position: Value(e.value.position),
        ),
        where: (t) => t.id.equals(e.key),
      );
    }
  });

  /// Die Stellen der Ordner aus [stellen].
  Future<void> ordneAlbumOrdnerAn(Map<String, double?> stellen) => batch((b) {
    for (final e in stellen.entries) {
      b.update(
        albumOrdner,
        AlbumOrdnerCompanion(position: Value(e.value)),
        where: (t) => t.id.equals(e.key),
      );
    }
  });

  /// Die Beschreibung eines Albums; leer oder `null` nimmt sie weg.
  Future<void> setzeAlbumBeschreibung(String albumId, String? text) {
    final sauber = text?.trim();
    return (update(albums)..where((t) => t.id.equals(albumId))).write(
      AlbumsCompanion(
        beschreibung: Value(sauber == null || sauber.isEmpty ? null : sauber),
      ),
    );
  }

  /// Wie die Fotos des Albums stehen (siehe [Albumsortierung]).
  Future<void> setzeAlbumSortierung(String albumId, String? sortierung) =>
      (update(albums)..where((t) => t.id.equals(albumId))).write(
        AlbumsCompanion(sortierung: Value(sortierung)),
      );

  /// Das Fotoritual eines Albums (#725) als JSON (siehe `Fotoritual`);
  /// `null` nimmt es weg, das Album und seine Fotos bleiben.
  Future<void> setzeAlbumRitual(String albumId, String? ritual) =>
      (update(albums)..where((t) => t.id.equals(albumId))).write(
        AlbumsCompanion(ritual: Value(ritual)),
      );

  /// Die Alben mit einem Ritual (#725), nach Namen.
  Stream<List<AlbumData>> watchRitualalben() => _ritualalben().watch();

  Future<List<AlbumData>> ritualalben() => _ritualalben().get();

  SimpleSelectStatement<$AlbumsTable, AlbumData> _ritualalben() =>
      select(albums)
        ..where((t) => t.ritual.isNotNull())
        ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]);

  /// Wann die sichtbaren Fotos der Alben [albumIds] aufgenommen wurden, je
  /// Album – für die Serie und die Erinnerung eines Rituals (#725). Ohne
  /// Papierkorb und Gesperrtes, wie das Album selbst.
  Future<Map<String, List<DateTime>>> ritualAufnahmezeiten(
    List<String> albumIds,
  ) async {
    final aus = <String, List<DateTime>>{for (final id in albumIds) id: []};
    if (albumIds.isEmpty) return aus;
    final q =
        selectOnly(
            albumAssets,
          ).join([innerJoin(assets, assets.id.equalsExp(albumAssets.assetId))])
          ..addColumns([albumAssets.albumId, assets.fileCreatedAt])
          ..where(
            albumAssets.albumId.isIn(albumIds) &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false),
          );
    for (final z in await q.get()) {
      final zeit = z.read(assets.fileCreatedAt);
      if (zeit == null) continue;
      aus[z.read(albumAssets.albumId)!]!.add(zeit);
    }
    return aus;
  }

  /// Die Stellen der Fotos in der eigenen Reihenfolge des Albums. Nur
  /// Fotos, die im Album liegen – ein Befehl legt nichts hinein.
  Future<void> setzeAlbumReihenfolge(
    String albumId,
    Map<String, double?> stellen,
  ) => batch((b) {
    for (final e in stellen.entries) {
      b.update(
        albumAssets,
        AlbumAssetsCompanion(position: Value(e.value)),
        where: (t) => t.albumId.equals(albumId) & t.assetId.equals(e.key),
      );
    }
  });

  /// Die gespeicherten Stellen der Fotos in [albumId] – für die
  /// Oberfläche, die beim Ziehen die neuen ausrechnet ([neueStellen]).
  Future<Map<String, double?>> albumStellen(String albumId) async => {
    for (final z in await (select(
      albumAssets,
    )..where((t) => t.albumId.equals(albumId))).get())
      z.assetId: z.position,
  };

  /// Das Album [albumId] oder `null`.
  Future<AlbumData?> albumMitKennung(String albumId) =>
      (select(albums)..where((t) => t.id.equals(albumId))).getSingleOrNull();

  /// Dasselbe als Strom – für die Albumansicht, die Beschreibung und
  /// Reihenfolge zeigt und mitbekommen soll, wenn ein anderes Gerät sie
  /// ändert.
  Stream<AlbumData?> watchAlbum(String albumId) =>
      (select(albums)..where((t) => t.id.equals(albumId))).watchSingleOrNull();

  /// Die Reihenfolge der Fotos in einem Album nach [sortierung] (siehe
  /// [Albumsortierung]): die eigene nach Stelle, Fotos ohne Stelle danach
  /// nach Aufnahmedatum; sonst wie die Kachelwand ([_sortierterme]).
  List<OrderingTerm> _albumSortierterme(String? sortierung) {
    final raster = Albumsortierung.raster(sortierung);
    if (raster != null) {
      return [for (final t in _sortierterme(raster)) t(assets)];
    }
    return [
      // Ohne `NULLS LAST`: Ein älteres SQLite auf einem Server kennt es
      // nicht.
      OrderingTerm.asc(albumAssets.position.isNull()),
      OrderingTerm.asc(albumAssets.position),
      OrderingTerm.desc(coalesce([assets.datumVon, assets.fileCreatedAt])),
    ];
  }
}

/// Eine Abfrage, die erst beim Ausführen entsteht – für [_gedrosselt], wenn
/// die Abfrage von einem Wert abhängt, der sich ändern kann (die
/// Sortierung eines Albums).
class _Nachgefragt<T> extends Selectable<T> {
  _Nachgefragt(this._hole);
  final Future<List<T>> Function() _hole;

  @override
  Future<List<T>> get() => _hole();

  @override
  Stream<List<T>> watch() => Stream.fromFuture(get());
}
