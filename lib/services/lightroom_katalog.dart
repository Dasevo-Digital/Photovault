import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as roh;

/// Ein Katalog von Lightroom Classic (`.lrcat`), wie ihn der Umzug liest
/// (#661).
///
/// **Warum der Katalog und nicht die XMP-Beilagen.** Lightroom schreibt
/// Sterne, Farbmarken, Schlagwörter und Beschreibung auf Wunsch auch neben
/// die Fotos – Sammlungen, Ablehnungen und Stapel aber nur in den Katalog.
/// Wer bis hierher umzog, liess genau das zurück.
///
/// **Gelesen wird eine Kopie, nie das Original.** Der Katalog ist eine
/// SQLite-Datei; schon das Öffnen kann bei SQLite eine Datei neben dem
/// Katalog anlegen oder ein liegengebliebenes Journal zurückspielen. Die
/// Kopie liegt in einem eigenen Arbeitsordner und wird nur lesend geöffnet
/// ([lies]); das Original fasst danach niemand an.
///
/// **Was die Tabellen bedeuten.** Adobe beschreibt das Format nicht. Gelesen
/// wird nur, was veröffentlichte Beschreibungen und andere Programme, die
/// Kataloge übernehmen, übereinstimmend nennen: die Ordnerkette
/// `AgLibraryRootFolder` → `AgLibraryFolder` → `AgLibraryFile` →
/// `Adobe_images.rootFile`; `rating`, `pick` (1 markiert, -1 abgelehnt),
/// `colorLabels` (der Text der Farbmarke) und `masterImage` (gesetzt bei
/// einer virtuellen Kopie) an `Adobe_images`; Schlagwörter über
/// `AgLibraryKeyword`/`AgLibraryKeywordImage`; Sammlungen über
/// `AgLibraryCollection` (`creationId`, `parent`, `systemOnly`) und
/// `AgLibraryCollectionImage`; die Beschreibung aus `AgLibraryIPTC.caption`;
/// Stapel aus `AgLibraryFolderStackImage` (`stack`, `image`, `position`,
/// die kleinste Position oben).
/// Den Ort nimmt der Umzug aus dem XMP, das der Katalog je Foto führt
/// (`Adobe_AdditionalMetadata.xmp`), denn dessen Form legt die XMP-Norm
/// fest. Fehlt eine Spalte, die nicht unbedingt nötig ist, fehlt nur ihre
/// Angabe.
class LightroomKatalog {
  const LightroomKatalog({
    required this.pfad,
    required this.wurzeln,
    required this.fotos,
    required this.sammlungen,
    this.version,
    this.virtuelleKopien = 0,
    this.ohneDatei = 0,
    this.intelligenteSammlungen = 0,
    this.sonstigeSammlungen = 0,
    this.unbekannteFarben = const {},
    this.stapel = 0,
  });

  /// Wo das Original liegt – für Stammordner, die Lightroom relativ zum
  /// Katalog führt.
  final String pfad;

  /// `Adobe_DBVersion`, etwa `1300025`; `null`, wenn der Katalog keine nennt.
  final String? version;
  final List<LightroomWurzel> wurzeln;

  /// Je Datei ein Foto. Virtuelle Kopien sind eingerechnet: Ihre Sammlungen
  /// gehören zum Foto, Sterne und Farbe bleiben die des Originals.
  final List<LightroomFoto> fotos;

  /// Die gewöhnlichen Sammlungen mit mindestens einem Foto.
  final List<LightroomSammlung> sammlungen;

  final int virtuelleKopien;

  /// Fotos, deren Datei-, Ordner- oder Stammordner-Eintrag fehlt oder
  /// unbrauchbar ist – Lightroom lässt solche Reste liegen.
  final int ohneDatei;

  /// Intelligente Sammlungen sind Regeln, keine Fotolisten. Sie zählen hier
  /// nur, damit der Plan sagt, dass sie nicht mitkommen.
  final int intelligenteSammlungen;

  /// Bücher, Diashows, Drucke, Webgalerien und Veröffentlichungen.
  final int sonstigeSammlungen;

  /// Farbmarken, deren Text keiner der fünf Farben entspricht (Lightroom
  /// erlaubt eigene Namen), mit ihrer Häufigkeit.
  final Map<String, int> unbekannteFarben;

  /// Stapel mit mindestens zwei Fotos.
  final int stapel;

  /// Höchstens so viele Fotos – dieselbe Grenze wie beim übrigen Umzug.
  static const hoechstensFotos = 200000;

  /// Die längste Beschreibung oder das längste XMP, das gelesen wird.
  static const _hoechstensXmp = 16 * 1024 * 1024;

  /// Liest die Kopie [kopie] des Katalogs, der unter [original] liegt.
  ///
  /// Synchron, für ein eigenes Isolat. Wirft [FormatException], wenn die
  /// Datei kein Lightroom-Katalog ist oder mehr Fotos hat, als ein Umzug
  /// trägt.
  static LightroomKatalog lies(
    String kopie, {
    required String original,
    void Function(int)? fortschritt,
  }) {
    final kopf = File(kopie).openSync();
    try {
      final bytes = kopf.readSync(16);
      if (utf8.decode(bytes, allowMalformed: true) != 'SQLite format 3\u0000') {
        throw const FormatException('pv_lightroom_katalog');
      }
    } finally {
      kopf.closeSync();
    }
    final db = roh.sqlite3.open(kopie, mode: roh.OpenMode.readOnly);
    try {
      db.execute('PRAGMA query_only = 1');
      return _Leser(db, original, fortschritt).lies();
    } on roh.SqliteException {
      throw const FormatException('pv_lightroom_katalog');
    } finally {
      db.close();
    }
  }
}

/// Ein Stammordner, wie Lightroom ihn kennt.
class LightroomWurzel {
  const LightroomWurzel({
    required this.id,
    required this.name,
    required this.absolut,
    this.relativ,
  });
  final int id;
  final String name;

  /// `absolutePath`, auf dem Rechner, auf dem der Katalog zuletzt lief.
  final String absolut;

  /// `relativePathFromCatalog`: der Weg vom Ordner des Katalogs, wenn der
  /// Stammordner auf demselben Laufwerk liegt.
  final String? relativ;

  /// Wo der Ordner hier zu suchen ist, ohne zu fragen: am alten Ort, sonst
  /// neben dem Katalog. `null`, wenn er an keinem davon zu lesen ist.
  Future<String?> vermuteterOrt(String katalog) async {
    if (await lesbarerOrdner(absolut)) return absolut;
    final r = relativ;
    if (r == null || r.isEmpty || p.isAbsolute(r)) return null;
    final neben = p.normalize(
      p.joinAll([p.dirname(katalog), ...r.split(RegExp(r'[/\\]'))]),
    );
    return await lesbarerOrdner(neben) ? neben : null;
  }
}

/// Ob sich [pfad] als Ordner lesen lässt. In der Sandbox von macOS sagt
/// `exists` dazu nichts: Ein Ordner kann da sein und trotzdem verschlossen.
Future<bool> lesbarerOrdner(String pfad) async {
  try {
    await Directory(pfad).list().isEmpty;
    return true;
  } on FileSystemException {
    return false;
  }
}

/// Was neben dem Katalog liegt: Sperre, Journal oder WAL.
enum Nebendatei { vorhanden, fehlt, unklar }

/// Ob [pfad] da ist (#661). `typeSync` meldet einen verweigerten Zugriff
/// wie eine fehlende Datei; in der Sandbox von macOS sieht ein WAL, das die
/// Dateiwahl nicht freigegeben hat, deshalb aus wie keines. Erst das Öffnen
/// unterscheidet „nicht da“ von „nicht erlaubt“ ([Nebendatei.unklar]).
Nebendatei lightroomNebendatei(String pfad) {
  if (FileSystemEntity.typeSync(pfad, followLinks: false) !=
      FileSystemEntityType.notFound) {
    return Nebendatei.vorhanden;
  }
  try {
    File(pfad).openSync().closeSync();
    return Nebendatei.vorhanden;
  } on PathNotFoundException {
    return Nebendatei.fehlt;
  } on FileSystemException {
    return Nebendatei.unklar;
  }
}

/// Ein Foto des Katalogs mit dem, was der Umzug von ihm übernimmt.
class LightroomFoto {
  const LightroomFoto({
    required this.id,
    required this.wurzel,
    required this.teile,
    this.begleiter = const [],
    this.sterne,
    this.farbe,
    this.abgelehnt = false,
    this.markiert = false,
    this.schlagwoerter = const [],
    this.beschreibung,
    this.breite,
    this.laenge,
    this.sammlungen = const [],
    this.stapel,
    this.stapelRang = 0,
  });

  /// `Adobe_images.id_local` des Originals.
  final int id;
  final int wurzel;

  /// Der Weg unter dem Stammordner, Stück für Stück, mit dem Dateinamen.
  final List<String> teile;

  /// Die Namen der Begleitbilder im selben Ordner ([lightroomBegleiter]):
  /// das JPEG neben einer Rohdatei, wenn Lightroom beide als ein Foto
  /// führt.
  final List<String> begleiter;

  /// [teile] und je Begleitbild der Weg dorthin.
  List<List<String>> get dateien => [
    teile,
    for (final b in begleiter) [...teile.take(teile.length - 1), b],
  ];

  /// 1 bis 5; `null` = unbewertet.
  final int? sterne;

  /// Eine der fünf Farben der Bibliothek.
  final String? farbe;
  final bool abgelehnt;

  /// Mit der Flagge als „markiert“ ausgewählt.
  final bool markiert;
  final List<String> schlagwoerter;
  final String? beschreibung;
  final double? breite, laenge;

  /// Kennungen aus [LightroomKatalog.sammlungen].
  final List<int> sammlungen;

  /// Der Stapel, in dem das Foto liegt, und sein Platz darin (0 = oben).
  final int? stapel;
  final int stapelRang;
}

/// Eine gewöhnliche Sammlung, die ein Album wird.
class LightroomSammlung {
  const LightroomSammlung({
    required this.id,
    required this.name,
    required this.album,
    required this.fotos,
    this.ordner,
  });
  final int id;

  /// Wie sie in Lightroom heisst.
  final String name;

  /// Der Name des Albums – eindeutig unter den übernommenen Sammlungen.
  final String album;

  /// Die Sammlungssätze darüber, von aussen nach innen mit „ / “ verbunden
  /// (Albenordner haben nur eine Ebene); `null` = oben.
  final String? ordner;

  /// Wie viele Fotos sie im Katalog hat.
  final int fotos;
}

class _Leser {
  _Leser(this.db, this.original, this.fortschritt);
  final roh.Database db;
  final String original;
  final void Function(int)? fortschritt;

  final _spalten = <String, Set<String>>{};

  Set<String> spalten(String tabelle) => _spalten.putIfAbsent(
    tabelle,
    () => {
      for (final r in db.select('PRAGMA table_info("$tabelle")'))
        (r['name'] as String).toLowerCase(),
    },
  );

  bool hat(String tabelle, List<String> namen) =>
      namen.every((n) => spalten(tabelle).contains(n.toLowerCase()));

  /// Die Spalte, wenn es sie gibt, sonst `NULL` – ältere Kataloge kennen
  /// nicht jede.
  String spalte(String tabelle, String name, [String alias = '']) =>
      spalten(tabelle).contains(name.toLowerCase()) ? '$alias$name' : 'NULL';

  LightroomKatalog lies() {
    if (!hat('Adobe_images', ['id_local', 'rootFile']) ||
        !hat('AgLibraryFile', ['id_local', 'folder']) ||
        !hat('AgLibraryFolder', ['id_local', 'rootFolder', 'pathFromRoot']) ||
        !hat('AgLibraryRootFolder', ['id_local', 'absolutePath']) ||
        !(hat('AgLibraryFile', ['idx_filename']) ||
            hat('AgLibraryFile', ['baseName', 'extension']))) {
      throw const FormatException('pv_lightroom_katalog');
    }
    String? version;
    if (hat('Adobe_variablesTable', ['name', 'value'])) {
      version = db
          .select(
            "SELECT value FROM Adobe_variablesTable WHERE name = 'Adobe_DBVersion'",
          )
          .firstOrNull?['value']
          ?.toString();
    }

    final wurzeln = [
      for (final r in db.select(
        'SELECT id_local, absolutePath, '
        '${spalte('AgLibraryRootFolder', 'name')} AS name, '
        '${spalte('AgLibraryRootFolder', 'relativePathFromCatalog')} AS rel '
        'FROM AgLibraryRootFolder ORDER BY id_local',
      ))
        if (_ganz(r['id_local']) case final id?)
          if (_pfadteil(r['absolutePath']) case final absolut?)
            LightroomWurzel(
              id: id,
              name:
                  _text(r['name']) ??
                  absolut
                      .split(RegExp(r'[/\\]'))
                      .lastWhere((s) => s.isNotEmpty, orElse: () => absolut),
              absolut: absolut,
              relativ: _pfadteil(r['rel']),
            ),
    ];
    final wurzelIds = {for (final w in wurzeln) w.id};

    final ordner = <int, (int, List<String>)>{};
    for (final r in db.select(
      'SELECT id_local, rootFolder, pathFromRoot FROM AgLibraryFolder',
    )) {
      final id = _ganz(r['id_local']), wurzel = _ganz(r['rootFolder']);
      if (id == null || wurzel == null || !wurzelIds.contains(wurzel)) {
        continue;
      }
      final teile = _teile(r['pathFromRoot']?.toString() ?? '');
      if (teile != null) ordner[id] = (wurzel, teile);
    }

    // `idx_filename` ist der ganze Dateiname; ältere Kataloge kennen nur
    // Grundname und Endung.
    const zusammengesetzt =
        "baseName || CASE WHEN extension = '' THEN '' ELSE '.' || extension END";
    final teilnamen = hat('AgLibraryFile', ['baseName', 'extension']);
    final name = !hat('AgLibraryFile', ['idx_filename'])
        ? zusammengesetzt
        : teilnamen
        ? "COALESCE(NULLIF(idx_filename, ''), $zusammengesetzt)"
        : 'idx_filename';
    final dateien = <int, (int, List<String>, List<String>)>{};
    for (final r in db.select(
      'SELECT id_local, folder, $name AS name, '
      '${spalte('AgLibraryFile', 'baseName')} AS grund, '
      '${spalte('AgLibraryFile', 'sidecarExtensions')} AS neben '
      'FROM AgLibraryFile',
    )) {
      final id = _ganz(r['id_local']), o = _ganz(r['folder']);
      final n = _pfadteil(r['name']);
      final wo = o == null ? null : ordner[o];
      if (id == null || wo == null || n == null || !_sichererName(n)) continue;
      dateien[id] = (
        wo.$1,
        [...wo.$2, n],
        lightroomBegleiter(n, _pfadteil(r['grund']), r['neben']),
      );
    }

    // Erst die Originale, dann die Kopien: Eine Kopie gehört zum Foto ihres
    // Originals.
    final bilder = <int, _Rohfoto>{};
    final kopieVon = <int, int>{};
    final unbekannt = <String, int>{};
    var ohneDatei = 0;
    var gelesen = 0;
    for (final r in db.select(
      'SELECT id_local, rootFile, '
      '${spalte('Adobe_images', 'masterImage')} AS master, '
      '${spalte('Adobe_images', 'rating')} AS rating, '
      '${spalte('Adobe_images', 'pick')} AS pick, '
      '${spalte('Adobe_images', 'colorLabels')} AS label '
      'FROM Adobe_images ORDER BY id_local',
    )) {
      if (++gelesen % 1000 == 0) fortschritt?.call(gelesen);
      final id = _ganz(r['id_local']);
      if (id == null) continue;
      final master = _ganz(r['master']);
      if (master != null && master != id) {
        kopieVon[id] = master;
        continue;
      }
      final datei = switch (_ganz(r['rootFile'])) {
        final f? => dateien[f],
        null => null,
      };
      if (datei == null) {
        ohneDatei++;
        continue;
      }
      if (bilder.length >= LightroomKatalog.hoechstensFotos) {
        throw const FormatException('pv_umzug_metadaten_budget');
      }
      final sterne = (_zahl(r['rating'])?.round() ?? 0).clamp(0, 5);
      final pick = _zahl(r['pick'])?.round() ?? 0;
      final label = _text(r['label']);
      final farbe = label == null ? null : lightroomFarbe(label);
      if (label != null && farbe == null) {
        unbekannt[label] = (unbekannt[label] ?? 0) + 1;
      }
      bilder[id] = _Rohfoto(
        datei.$1,
        datei.$2,
        begleiter: datei.$3,
        sterne: sterne > 0 ? sterne : null,
        farbe: farbe,
        abgelehnt: pick == -1,
        markiert: pick == 1,
      );
    }
    // Eine Kopie, deren Original fehlt, hat nichts, woran sie hängen kann.
    kopieVon.removeWhere((_, m) => !bilder.containsKey(m));
    int? zuFoto(Object? bild) {
      final id = _ganz(bild);
      if (id == null) return null;
      final ziel = kopieVon[id] ?? id;
      return bilder.containsKey(ziel) ? ziel : null;
    }

    _schlagwoerter(bilder, zuFoto);
    if (hat('AgLibraryIPTC', ['image', 'caption'])) {
      for (final r in db.select(
        'SELECT image, caption FROM AgLibraryIPTC '
        'WHERE caption IS NOT NULL AND length(caption) <= 65536',
      )) {
        // Die Beschreibung des Originals, nicht die einer Kopie.
        final foto = switch (_ganz(r['image'])) {
          final id? => bilder[id],
          null => null,
        };
        foto?.beschreibung = _text(r['caption']);
      }
    }
    _orte(bilder);
    final sammlungen = _sammlungen(bilder, zuFoto);
    final stapel = _stapel(bilder, zuFoto);

    return LightroomKatalog(
      pfad: original,
      version: version,
      wurzeln: wurzeln,
      fotos: [
        for (final e in bilder.entries)
          LightroomFoto(
            id: e.key,
            wurzel: e.value.wurzel,
            teile: e.value.teile,
            begleiter: e.value.begleiter,
            sterne: e.value.sterne,
            farbe: e.value.farbe,
            abgelehnt: e.value.abgelehnt,
            markiert: e.value.markiert,
            schlagwoerter: e.value.schlagwoerter.toList(),
            beschreibung: e.value.beschreibung,
            breite: e.value.breite,
            laenge: e.value.laenge,
            sammlungen: e.value.sammlungen.toList(),
            stapel: e.value.stapel,
            stapelRang: e.value.stapelRang,
          ),
      ],
      sammlungen: sammlungen.liste,
      virtuelleKopien: kopieVon.length,
      ohneDatei: ohneDatei,
      intelligenteSammlungen: sammlungen.intelligente,
      sonstigeSammlungen: sammlungen.sonstige,
      unbekannteFarben: unbekannt,
      stapel: stapel,
    );
  }

  /// Ordnet die Fotos ihren Stapeln zu und gibt zurück, wie viele es sind.
  /// Eine virtuelle Kopie stapelt Lightroom mit ihrem Original; hier ist sie
  /// dasselbe Foto, und ein Stapel aus nur einem fällt weg.
  int _stapel(Map<int, _Rohfoto> bilder, int? Function(Object?) zuFoto) {
    if (!hat('AgLibraryFolderStackImage', ['stack', 'image', 'position'])) {
      return 0;
    }
    final jeStapel = <int, List<(double, int)>>{};
    for (final r in db.select(
      'SELECT stack, image, position FROM AgLibraryFolderStackImage',
    )) {
      final stapel = _ganz(r['stack']), foto = zuFoto(r['image']);
      if (stapel == null || stapel <= 0 || foto == null) continue;
      final platz = _zahl(r['position']);
      jeStapel.putIfAbsent(stapel, () => []).add((
        platz != null && platz.isFinite ? platz : double.infinity,
        foto,
      ));
    }
    var anzahl = 0;
    for (final e in jeStapel.entries) {
      final reihe = e.value..sort((a, b) => a.$1.compareTo(b.$1));
      final fotos = <int>{
        for (final (_, f) in reihe)
          if (bilder[f]!.stapel == null) f,
      }.toList();
      if (fotos.length < 2) continue;
      anzahl++;
      for (var i = 0; i < fotos.length; i++) {
        bilder[fotos[i]]!
          ..stapel = e.key
          ..stapelRang = i;
      }
    }
    return anzahl;
  }

  /// Schlagwörter wie in einem Export aus Lightroom: das vergebene selbst
  /// und, wenn es „Enthaltende Stichwörter exportieren“ trägt, die darüber,
  /// soweit diese „Beim Exportieren einschließen“ tragen. So kommt dasselbe
  /// an wie auf dem Weg über XMP.
  void _schlagwoerter(
    Map<int, _Rohfoto> bilder,
    int? Function(Object?) zuFoto,
  ) {
    if (!hat('AgLibraryKeyword', ['id_local', 'name']) ||
        !hat('AgLibraryKeywordImage', ['image', 'tag'])) {
      return;
    }
    final woerter =
        <int, ({String? name, int? oben, bool export, bool eltern})>{
          for (final r in db.select(
            'SELECT id_local, name, '
            '${spalte('AgLibraryKeyword', 'parent')} AS parent, '
            '${spalte('AgLibraryKeyword', 'includeOnExport')} AS export, '
            '${spalte('AgLibraryKeyword', 'includeParents')} AS eltern '
            'FROM AgLibraryKeyword',
          ))
            ?_ganz(r['id_local']): (
              name: _text(r['name']),
              oben: _ganz(r['parent']),
              export: (_zahl(r['export']) ?? 1) != 0,
              eltern: (_zahl(r['eltern']) ?? 1) != 0,
            ),
        };
    final jeWort = <int, List<String>>{};
    List<String> namen(int id) => jeWort.putIfAbsent(id, () {
      final w = woerter[id];
      final eigener = w?.name;
      if (w == null || eigener == null) return const [];
      final alle = [eigener];
      if (w.eltern) {
        final gesehen = {id};
        var oben = w.oben;
        while (oben != null && gesehen.add(oben) && gesehen.length < 64) {
          final o = woerter[oben];
          if (o == null) break;
          if (o.name case final n? when o.export) alle.add(n);
          oben = o.oben;
        }
      }
      return alle;
    });
    for (final r in db.select('SELECT image, tag FROM AgLibraryKeywordImage')) {
      final foto = zuFoto(r['image']), tag = _ganz(r['tag']);
      if (foto == null || tag == null) continue;
      bilder[foto]!.schlagwoerter.addAll(namen(tag));
    }
  }

  /// Der Ort aus dem XMP, das der Katalog je Foto führt. Lightroom legt es
  /// als Text ab oder, seit Classic 13, gepackt: vier Bytes Länge, dann ein
  /// zlib-Strom.
  void _orte(Map<int, _Rohfoto> bilder) {
    if (!hat('Adobe_AdditionalMetadata', ['image', 'xmp'])) return;
    for (final r in db.select(
      'SELECT image, xmp FROM Adobe_AdditionalMetadata '
      'WHERE length(xmp) <= ${LightroomKatalog._hoechstensXmp}',
    )) {
      final id = _ganz(r['image']);
      final foto = id == null ? null : bilder[id];
      if (foto == null) continue;
      final text = lightroomXmp(r['xmp']);
      if (text == null || !text.contains('GPSLatitude')) continue;
      final ort = xmpOrt(text);
      if (ort != null) {
        foto
          ..breite = ort.$1
          ..laenge = ort.$2;
      }
    }
  }

  ({List<LightroomSammlung> liste, int intelligente, int sonstige}) _sammlungen(
    Map<int, _Rohfoto> bilder,
    int? Function(Object?) zuFoto,
  ) {
    if (!hat('AgLibraryCollection', ['id_local', 'name'])) {
      return (liste: const [], intelligente: 0, sonstige: 0);
    }
    final zeilen = <int, ({String name, int? oben, String art, bool system})>{
      for (final r in db.select(
        'SELECT id_local, name, '
        '${spalte('AgLibraryCollection', 'parent')} AS parent, '
        '${spalte('AgLibraryCollection', 'creationId')} AS art, '
        '${spalte('AgLibraryCollection', 'systemOnly')} AS system '
        'FROM AgLibraryCollection',
      ))
        ?_ganz(r['id_local']): (
          name: (_text(r['name']) ?? '').trim(),
          oben: _ganz(r['parent']),
          art: _text(r['art']) ?? _sammlungsart,
          system: switch (r['system']) {
            null => false,
            final num n => n != 0,
            final Object o => !{'', '0'}.contains(o.toString().trim()),
          },
        ),
    };
    var intelligente = 0, sonstige = 0;
    final gewoehnliche = <int>[];
    for (final e in zeilen.entries) {
      if (e.value.art == _satzart) continue;
      if (e.value.art == _intelligenteArt) {
        intelligente++;
      } else if (e.value.art != _sammlungsart || e.value.system) {
        // Die Schnellsammlung ist eine Ablage, kein Album.
        if (!e.value.system) sonstige++;
      } else if (e.value.name.isNotEmpty) {
        gewoehnliche.add(e.key);
      }
    }
    final mitglieder = <int, Set<int>>{};
    if (hat('AgLibraryCollectionImage', ['collection', 'image'])) {
      for (final r in db.select(
        'SELECT collection, image FROM AgLibraryCollectionImage',
      )) {
        final s = _ganz(r['collection']), foto = zuFoto(r['image']);
        if (s != null && foto != null) {
          mitglieder.putIfAbsent(s, () => {}).add(foto);
        }
      }
    }
    String? ordnerVon(int id) {
      final saetze = <String>[];
      final gesehen = {id};
      var oben = zeilen[id]?.oben;
      while (oben != null && gesehen.add(oben) && gesehen.length < 64) {
        final z = zeilen[oben];
        if (z == null || z.art != _satzart) break;
        if (z.name.isNotEmpty) saetze.add(z.name);
        oben = z.oben;
      }
      if (saetze.isEmpty) return null;
      return _kuerze(saetze.reversed.join(' / '));
    }

    final roheListe = [
      for (final id in gewoehnliche..sort())
        if (mitglieder[id]?.isNotEmpty ?? false)
          (id: id, name: zeilen[id]!.name, ordner: ordnerVon(id)),
    ];
    // Alben heissen in der Bibliothek eindeutig; Lightroom erlaubt dieselbe
    // Sammlung in mehreren Sätzen.
    final haeufig = <String, int>{};
    for (final s in roheListe) {
      haeufig[s.name] = (haeufig[s.name] ?? 0) + 1;
    }
    final vergeben = <String>{};
    final liste = <LightroomSammlung>[];
    for (final s in roheListe) {
      var album = _kuerze(
        (haeufig[s.name] ?? 0) > 1 && s.ordner != null
            ? '${s.name} (${s.ordner})'
            : s.name,
      );
      for (var n = 2; !vergeben.add(album); n++) {
        album = _kuerze('${s.name} ($n)');
      }
      final fotos = mitglieder[s.id]!;
      for (final f in fotos) {
        bilder[f]!.sammlungen.add(s.id);
      }
      liste.add(
        LightroomSammlung(
          id: s.id,
          name: s.name,
          album: album,
          ordner: s.ordner,
          fotos: fotos.length,
        ),
      );
    }
    return (liste: liste, intelligente: intelligente, sonstige: sonstige);
  }
}

const _satzart = 'com.adobe.ag.library.group';
const _sammlungsart = 'com.adobe.ag.library.collection';
const _intelligenteArt = 'com.adobe.ag.library.smart_collection';

class _Rohfoto {
  _Rohfoto(
    this.wurzel,
    this.teile, {
    this.begleiter = const [],
    this.sterne,
    this.farbe,
    this.abgelehnt = false,
    this.markiert = false,
  });
  final int wurzel;
  final List<String> teile, begleiter;
  final int? sterne;
  final String? farbe;
  final bool abgelehnt, markiert;
  final schlagwoerter = <String>{};
  String? beschreibung;
  double? breite, laenge;
  final sammlungen = <int>{};
  int? stapel;
  int stapelRang = 0;
}

/// Endungen der Begleitdateien, die Bilder sind.
const _begleitbilder = {'jpg', 'jpeg', 'jpe', 'heic', 'heif'};

/// Die Begleitbilder der Datei [name] (#661) aus
/// `AgLibraryFile.sidecarExtensions`, etwa `JPG` oder `JPG,xmp`.
///
/// Ist „JPEG-Dateien neben Rohdateien als separate Fotos behandeln“ aus,
/// führt Lightroom RAW und JPEG als ein Foto; das JPEG steht nur hier. Der
/// Name ist der Grundname [grund] (sonst [name] ohne Endung) mit der
/// Endung, wie Lightroom sie schreibt. Das XMP ist kein Bild.
List<String> lightroomBegleiter(String name, String? grund, Object? neben) {
  if (neben is! String || neben.isEmpty) return const [];
  final punkt = name.lastIndexOf('.');
  final stamm = grund ?? (punkt > 0 ? name.substring(0, punkt) : name);
  // Gross und klein sind unter macOS und Windows dieselbe Datei.
  final gesehen = {name.toLowerCase()};
  return [
    for (final endung in neben.split(',').map((e) => e.trim()))
      if (_begleitbilder.contains(endung.toLowerCase()))
        if ('$stamm.$endung' case final b
            when _sichererName(b) && gesehen.add(b.toLowerCase()))
          b,
  ];
}

/// Die Farbe der Bibliothek zum Text einer Farbmarke. Lightroom speichert
/// den Namen aus dem Farbmarkensatz, mit dem sie vergeben wurde; erkannt
/// werden die fünf Farben der Vorgabe, englisch und deutsch. Ein eigener
/// Name ergibt `null`.
String? lightroomFarbe(String text) => switch (text.trim().toLowerCase()) {
  'red' || 'rot' => 'red',
  'yellow' || 'gelb' => 'yellow',
  'green' || 'grün' => 'green',
  'blue' || 'blau' => 'blue',
  'purple' || 'lila' || 'violett' => 'purple',
  _ => null,
};

/// Das XMP aus `Adobe_AdditionalMetadata.xmp`: Text, oder vier Bytes Länge
/// (big-endian) und ein zlib-Strom. `null`, wenn es keines ist oder die
/// Länge nicht stimmt.
String? lightroomXmp(Object? wert) {
  if (wert is String) return wert.isEmpty ? null : wert;
  if (wert is! Uint8List || wert.length < 5) return null;
  final laenge = ByteData.sublistView(wert, 0, 4).getUint32(0);
  if (laenge > LightroomKatalog._hoechstensXmp) return null;
  // Stückweise und mit Deckel: Vier Bytes Länge sind eine Behauptung, und
  // ein kleiner Strom kann sich auf Gigabytes entpacken.
  final ausgabe = _BegrenzteAusgabe(laenge);
  try {
    final strom = ZLibDecoder().startChunkedConversion(ausgabe);
    for (var i = 4; i < wert.length; i += 65536) {
      strom.add(
        Uint8List.sublistView(wert, i, (i + 65536).clamp(0, wert.length)),
      );
    }
    strom.close();
  } on Exception {
    return null;
  }
  final bytes = ausgabe.bytes.takeBytes();
  if (bytes.length != laenge) return null;
  return utf8.decode(bytes, allowMalformed: true);
}

class _BegrenzteAusgabe implements Sink<List<int>> {
  _BegrenzteAusgabe(this.grenze);
  final int grenze;
  final bytes = BytesBuilder(copy: false);

  @override
  void add(List<int> stueck) {
    if (bytes.length + stueck.length > grenze) {
      throw const FormatException('pv_lightroom_xmp');
    }
    bytes.add(stueck);
  }

  @override
  void close() {}
}

/// Breite und Länge aus `exif:GPSLatitude`/`exif:GPSLongitude`, als
/// Attribut oder als Element. `null`, wenn eines fehlt oder nicht passt.
(double, double)? xmpOrt(String xmp) {
  String? wert(String name) {
    final m = RegExp(
      'exif:$name\\s*=\\s*"([^"]*)"|<exif:$name>([^<]*)</exif:$name>',
    ).firstMatch(xmp);
    return m == null ? null : (m[1] ?? m[2]);
  }

  final b = wert('GPSLatitude'), l = wert('GPSLongitude');
  if (b == null || l == null) return null;
  final breite = xmpKoordinate(b, breite: true);
  final laenge = xmpKoordinate(l, breite: false);
  if (breite == null || laenge == null) return null;
  if (breite == 0 && laenge == 0) return null;
  return (breite, laenge);
}

/// Eine Koordinate in der Form der XMP-Norm (`GPSCoordinate`):
/// `GGG,MM,SSR` oder `GGG,MM.mmR`, R eine Himmelsrichtung.
double? xmpKoordinate(String wert, {required bool breite}) {
  final m = RegExp(
    r'^\s*(\d{1,3}),(\d{1,2}(?:\.\d+)?)(?:,(\d{1,2}(?:\.\d+)?))?([NSEW])\s*$',
  ).firstMatch(wert);
  if (m == null) return null;
  final grad = double.parse(m[1]!);
  final minuten = double.parse(m[2]!);
  final sekunden = m[3] == null ? 0.0 : double.parse(m[3]!);
  final richtung = m[4]!;
  if (minuten >= 60 || sekunden >= 60) return null;
  if (breite ? !'NS'.contains(richtung) : !'EW'.contains(richtung)) {
    return null;
  }
  final v = grad + minuten / 60 + sekunden / 3600;
  if (v > (breite ? 90 : 180)) return null;
  return 'SW'.contains(richtung) ? -v : v;
}

int? _ganz(Object? v) => switch (v) {
  final int i => i,
  final double d when d.isFinite && d == d.roundToDouble() => d.toInt(),
  _ => null,
};

double? _zahl(Object? v) => switch (v) {
  final num n when n.isFinite => n.toDouble(),
  final String s => double.tryParse(s.trim()),
  _ => null,
};

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

/// Ein Datei- oder Ordnername, ein Pfad: wie er im Katalog steht, nur
/// nicht leer. Getrimmt wären ` IMG_1.jpg` und `IMG_1.jpg` im selben
/// Ordner eine Datei (#661): Die eine bekäme die Angaben der anderen, die
/// andere fehlte.
String? _pfadteil(Object? v) => v is String && v.isNotEmpty ? v : null;

String _kuerze(String s) => s.length <= 200 ? s : s.substring(0, 200).trim();

/// Ein Ordnerweg unter dem Stammordner in Stücken; `null`, wenn er aus dem
/// Stammordner herausführte oder selbst ein ganzer Pfad ist.
List<String>? _teile(String weg) {
  if (weg.startsWith('/') ||
      weg.startsWith(r'\') ||
      RegExp(r'^[A-Za-z]:').hasMatch(weg)) {
    return null;
  }
  final teile = [
    for (final t in weg.split(RegExp(r'[/\\]')))
      if (t.isNotEmpty && t != '.') t,
  ];
  return teile.contains('..') ? null : teile;
}

bool _sichererName(String name) =>
    !name.contains('/') &&
    !name.contains(r'\') &&
    name != '.' &&
    name != '..' &&
    !name.contains('\u0000');
