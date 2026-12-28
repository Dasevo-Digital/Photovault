part of 'befehl.dart';

/// Ein neues Album. Die Kennung vergibt, wer den Befehl erzeugt – so kann
/// ein Gerät offline weiterarbeiten und das Album gleich füllen.
final class AlbumAnlegen extends Befehl<void> {
  const AlbumAnlegen(this.albumId, this.name, this.angelegtAm);

  static AlbumAnlegen aus(Map<String, Object?> w) => AlbumAnlegen(
    w['albumId']! as String,
    w['name']! as String,
    DateTime.parse(w['angelegtAm']! as String),
  );

  final String albumId;
  final String name;
  final DateTime angelegtAm;

  @override
  String get art => 'albumAnlegen';

  @override
  Map<String, Object?> get werte => {
    'albumId': albumId,
    'name': name,
    // In UTC: Ohne Zeitzone läse der Server den Zeitpunkt in seiner
    // eigenen, und Gerät und Server hielten verschiedene Zeilen.
    'angelegtAm': angelegtAm.toUtc().toIso8601String(),
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.createAlbum(
    AlbumsCompanion.insert(id: albumId, name: name, createdAt: angelegtAm),
  );
}

/// Aufnahmen in ein Album legen.
final class AlbumFuellen extends Befehl<void> {
  const AlbumFuellen(this.albumId, this.ids);

  static AlbumFuellen aus(Map<String, Object?> w) =>
      AlbumFuellen(w['albumId']! as String, _kennungen(w['ids']));

  final String albumId;
  final List<String> ids;

  @override
  String get art => 'albumFuellen';

  @override
  Map<String, Object?> get werte => {'albumId': albumId, 'ids': ids};

  @override
  Future<void> anwenden(AppDatabase db) => db.addAssetsToAlbum(albumId, ids);
}

/// Aufnahmen aus einem Album nehmen; mit [albumLoeschen] auch das Album –
/// wenn es erst für diese Aktion angelegt wurde.
final class AusAlbumNehmen extends Befehl<void> {
  const AusAlbumNehmen(this.albumId, this.ids, {this.albumLoeschen = false});

  static AusAlbumNehmen aus(Map<String, Object?> w) => AusAlbumNehmen(
    w['albumId']! as String,
    _kennungen(w['ids']),
    albumLoeschen: w['albumLoeschen']! as bool,
  );

  final String albumId;
  final List<String> ids;
  final bool albumLoeschen;

  @override
  String get art => 'ausAlbumNehmen';

  @override
  Map<String, Object?> get werte => {
    'albumId': albumId,
    'ids': ids,
    'albumLoeschen': albumLoeschen,
  };

  @override
  Future<void> anwenden(AppDatabase db) => ids.length == 1 && !albumLoeschen
      ? db.removeAssetFromAlbum(albumId, ids.single)
      : db.nimmAusAlbum(albumId, ids, albumLoeschen: albumLoeschen);
}

/// Das Titelbild eines Albums; `null` nimmt die Wahl zurück.
final class AlbumTitelbildSetzen extends Befehl<void> {
  const AlbumTitelbildSetzen(this.albumId, this.id);

  static AlbumTitelbildSetzen aus(Map<String, Object?> w) =>
      AlbumTitelbildSetzen(w['albumId']! as String, w['id'] as String?);

  final String albumId;
  final String? id;

  @override
  String get art => 'albumTitelbildSetzen';

  @override
  Map<String, Object?> get werte => {'albumId': albumId, 'id': id};

  @override
  Future<void> anwenden(AppDatabase db) => db.setzeAlbumTitelbild(albumId, id);
}

/// Die Beschreibung eines Albums (#542); `null` oder leer nimmt sie weg.
final class AlbumBeschreibungSetzen extends Befehl<void> {
  const AlbumBeschreibungSetzen(this.albumId, this.beschreibung);

  static AlbumBeschreibungSetzen aus(Map<String, Object?> w) =>
      AlbumBeschreibungSetzen(
        w['albumId']! as String,
        w['beschreibung'] as String?,
      );

  final String albumId;
  final String? beschreibung;

  @override
  String get art => 'albumBeschreibungSetzen';

  @override
  Map<String, Object?> get werte => {
    'albumId': albumId,
    'beschreibung': beschreibung,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.setzeAlbumBeschreibung(albumId, beschreibung);
}

/// Das Fotoritual eines Albums (#725): Rhythmus und Uhrzeit, zu der das
/// Handy ans Foto erinnert; `null` beendet das Ritual, Album und Fotos
/// bleiben.
final class AlbumRitualSetzen extends Befehl<void> {
  const AlbumRitualSetzen(this.albumId, this.ritual);

  static AlbumRitualSetzen aus(Map<String, Object?> w) {
    final r = w['ritual'];
    // Kommt auch aus dem Browser: Ein Ritual, das kein Gerät lesen kann,
    // wäre ein stilles Nichts.
    if (r != null && r is! Map) {
      throw FormatException('Ungültiges Ritual: $r');
    }
    return AlbumRitualSetzen(
      w['albumId']! as String,
      r == null ? null : Fotoritual.ausJson((r as Map).cast<String, Object?>()),
    );
  }

  final String albumId;
  final Fotoritual? ritual;

  @override
  String get art => 'albumRitualSetzen';

  @override
  Map<String, Object?> get werte => {
    'albumId': albumId,
    'ritual': ritual?.alsJson(),
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.setzeAlbumRitual(albumId, ritual?.alsText());
}

/// Wie die Fotos eines Albums stehen (#542): eine der Reihenfolgen der
/// Kachelwand oder die eigene ([Albumsortierung]); `null` ist die Vorgabe.
final class AlbumSortierungSetzen extends Befehl<void> {
  const AlbumSortierungSetzen(this.albumId, this.sortierung);

  static AlbumSortierungSetzen aus(Map<String, Object?> w) {
    final s = w['sortierung'] as String?;
    // Kommt auch aus dem Browser: Ein unbekannter Wert wäre eine Sortierung,
    // die jedes Gerät anders auslegt.
    if (!Albumsortierung.gueltig(s)) {
      throw FormatException('Unbekannte Sortierung: $s');
    }
    return AlbumSortierungSetzen(w['albumId']! as String, s);
  }

  final String albumId;
  final String? sortierung;

  @override
  String get art => 'albumSortierungSetzen';

  @override
  Map<String, Object?> get werte => {
    'albumId': albumId,
    'sortierung': sortierung,
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.setzeAlbumSortierung(albumId, sortierung);
}

/// Stellen von Fotos in der eigenen Reihenfolge eines Albums (#542) –
/// meist nur die gezogenen (siehe [neueStellen]). `null` nimmt die Stelle
/// weg; so stellt „Rückgängig“ den Stand davor her.
final class AlbumReihenfolgeSetzen extends Befehl<void> {
  const AlbumReihenfolgeSetzen(this.albumId, this.stellen);

  static AlbumReihenfolgeSetzen aus(Map<String, Object?> w) =>
      AlbumReihenfolgeSetzen(w['albumId']! as String, _stellen(w['stellen']));

  final String albumId;
  final Map<String, double?> stellen;

  @override
  String get art => 'albumReihenfolgeSetzen';

  @override
  Map<String, Object?> get werte => {'albumId': albumId, 'stellen': stellen};

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.setzeAlbumReihenfolge(albumId, stellen);
}

/// Ein neuer Albenordner (#542). Die Kennung bringt der Aufrufer mit.
final class AlbumOrdnerAnlegen extends Befehl<void> {
  const AlbumOrdnerAnlegen(
    this.ordnerId,
    this.name,
    this.angelegtAm, {
    this.position,
  });

  static AlbumOrdnerAnlegen aus(Map<String, Object?> w) => AlbumOrdnerAnlegen(
    w['ordnerId']! as String,
    w['name']! as String,
    DateTime.parse(w['angelegtAm']! as String),
    position: (w['position'] as num?)?.toDouble(),
  );

  final String ordnerId;
  final String name;
  final DateTime angelegtAm;
  final double? position;

  @override
  String get art => 'albumOrdnerAnlegen';

  @override
  Map<String, Object?> get werte => {
    'ordnerId': ordnerId,
    'name': name,
    'angelegtAm': angelegtAm.toUtc().toIso8601String(),
    'position': position,
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.legeAlbumOrdnerAn(
    AlbumOrdnerCompanion.insert(
      id: ordnerId,
      name: name,
      angelegtAm: angelegtAm,
      position: Value(position),
    ),
  );
}

/// Einen Albenordner umbenennen (#542).
final class AlbumOrdnerUmbenennen extends Befehl<void> {
  const AlbumOrdnerUmbenennen(this.ordnerId, this.name);

  static AlbumOrdnerUmbenennen aus(Map<String, Object?> w) =>
      AlbumOrdnerUmbenennen(w['ordnerId']! as String, w['name']! as String);

  final String ordnerId;
  final String name;

  @override
  String get art => 'albumOrdnerUmbenennen';

  @override
  Map<String, Object?> get werte => {'ordnerId': ordnerId, 'name': name};

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.benenneAlbumOrdnerUm(ordnerId, name);
}

/// Einen Albenordner löschen (#542); seine Alben kommen nach oben.
/// Zurück geht es mit [AlbumOrdnerAnlegen] und [AlbenEinordnen].
final class AlbumOrdnerLoeschen extends Befehl<void> {
  const AlbumOrdnerLoeschen(this.ordnerId);

  static AlbumOrdnerLoeschen aus(Map<String, Object?> w) =>
      AlbumOrdnerLoeschen(w['ordnerId']! as String);

  final String ordnerId;

  @override
  String get art => 'albumOrdnerLoeschen';

  @override
  Map<String, Object?> get werte => {'ordnerId': ordnerId};

  @override
  Future<void> anwenden(AppDatabase db) => db.loescheAlbumOrdner(ordnerId);
}

/// Ordner und Stelle von Alben (#542): in einen Ordner legen, nach oben
/// holen, verschieben. `ordnerId` `null` = oben, `position` `null` = hinter
/// den verschobenen, nach Datum.
final class AlbenEinordnen extends Befehl<void> {
  const AlbenEinordnen(this.alben);

  static AlbenEinordnen aus(Map<String, Object?> w) => AlbenEinordnen({
    for (final e in _abbildung(w['alben']).entries)
      e.key: (
        ordnerId: _abbildung(e.value)['ordnerId'] as String?,
        position: (_abbildung(e.value)['position'] as num?)?.toDouble(),
      ),
  });

  final Map<String, ({String? ordnerId, double? position})> alben;

  @override
  String get art => 'albenEinordnen';

  @override
  Map<String, Object?> get werte => {
    'alben': {
      for (final e in alben.entries)
        e.key: {'ordnerId': e.value.ordnerId, 'position': e.value.position},
    },
  };

  @override
  Future<void> anwenden(AppDatabase db) => db.ordneAlbenEin(alben);
}

/// Die Reihenfolge der Albenordner (#542).
final class AlbumOrdnerAnordnen extends Befehl<void> {
  const AlbumOrdnerAnordnen(this.stellen);

  static AlbumOrdnerAnordnen aus(Map<String, Object?> w) =>
      AlbumOrdnerAnordnen(_stellen(w['stellen']));

  final Map<String, double?> stellen;

  @override
  String get art => 'albumOrdnerAnordnen';

  @override
  Map<String, Object?> get werte => {'stellen': stellen};

  @override
  Future<void> anwenden(AppDatabase db) => db.ordneAlbumOrdnerAn(stellen);
}

/// Kennung → Stelle aus JSON; eine ganze Zahl (aus dem Browser) zählt als
/// Kommazahl.
Map<String, double?> _stellen(Object? w) => {
  for (final e in _abbildung(w).entries) e.key: (e.value as num?)?.toDouble(),
};

/// Eine Suche als intelligentes Album merken.
final class SucheMerken extends Befehl<void> {
  const SucheMerken(this.sucheId, this.name, this.filter);

  static SucheMerken aus(Map<String, Object?> w) => SucheMerken(
    w['sucheId']! as String,
    w['name']! as String,
    SearchFilters.fromJson((w['filter']! as Map).cast<String, dynamic>()),
  );

  final String sucheId;
  final String name;
  final SearchFilters filter;

  @override
  String get art => 'sucheMerken';

  @override
  Map<String, Object?> get werte => {
    'sucheId': sucheId,
    'name': name,
    // Über Text und zurück: So steht hier, was jsonEncode daraus macht
    // (Aufzählungen als Namen, Daten als Text), und nicht ein Objekt,
    // das erst beim Versand scheitert.
    'filter': jsonDecode(jsonEncode(filter.toJson())),
  };

  @override
  Future<void> anwenden(AppDatabase db) =>
      db.createSavedSearch(sucheId, name, filter);
}

/// Eine gemerkte Suche vergessen.
final class SucheVergessen extends Befehl<void> {
  const SucheVergessen(this.sucheId);

  static SucheVergessen aus(Map<String, Object?> w) =>
      SucheVergessen(w['sucheId']! as String);

  final String sucheId;

  @override
  String get art => 'sucheVergessen';

  @override
  Map<String, Object?> get werte => {'sucheId': sucheId};

  @override
  Future<void> anwenden(AppDatabase db) => db.deleteSavedSearch(sucheId);
}
