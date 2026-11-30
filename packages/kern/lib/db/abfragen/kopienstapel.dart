part of '../database.dart';

/// Stapel aus einem Foto und seinen Messenger-Kopien (#513).
///
/// Wer ein Foto über einen Messenger schickt oder bekommt, hat danach oft
/// zwei Dateien in der Bibliothek: das Original von der Kamera und eine
/// verkleinerte, neu komprimierte Kopie ohne Kamera, Ort und Aufnahmezeit,
/// die der Messenger unter einem Zufallsnamen ablegt
/// (`5f0c2e7a-1b3d-….jpg` neben `…0A1B2C3D-….HEIC`). Der Formatstapel
/// (#361) erkennt sie nicht und soll es auch nicht: Name und Zeit haben
/// nichts gemeinsam. Erkannt wird am Bildinhalt
/// (`auswertung/kopienstapeln.dart`), gestapelt hier.
///
/// Es gilt derselbe Schalter wie für die Formate: Für den Nutzer ist das
/// JPEG aus dem Messenger dasselbe Foto wie das HEIC daneben.
const kopienstapelPraefix = '${variantenstapelPraefix}kopie-';

bool istKopienstapel(String? stackId) =>
    stackId?.startsWith(kopienstapelPraefix) ?? false;

/// Ob der Schalter „Gleiche Aufnahme in mehreren Formaten stapeln“ diesen
/// Stapel gebildet hat – als Formatstapel oder als Stapel mit
/// Messenger-Kopien. Solche Stapel löst das Ausschalten wieder auf; was
/// eine Bearbeitung hinzufügt, gehört deshalb nicht hinein (#363).
bool istSchalterstapel(String? stackId) =>
    istFormatstapel(stackId) || istKopienstapel(stackId);

/// Unter diesem Schlüssel merkt sich `verworfene_serien`, dass jemand den
/// Stapel einer Messenger-Kopie von Hand aufgelöst hat: Diese Aufnahme
/// wird nicht wieder als Kopie gestapelt.
String kopieausnahme(String assetId) => 'kopie:$assetId';

const _kopiegastPraefix = 'kopiegast:';

/// Unter diesem Schlüssel merkt sich `verworfene_serien`, dass das Stapeln
/// die Kopie [assetId] in den fremden Stapel [stackId] gelegt hat – eine
/// Serie oder Varianten, in denen ihr Original liegt. Wie [formatgast].
String kopiegast(String assetId, String stackId) =>
    '$_kopiegastPraefix$assetId|$stackId';

bool _ohneText(String? s) => s == null || s.trim().isEmpty;

/// Ob [a] eine Messenger-Kopie sein kann: ein Bild ohne Kamera und ohne
/// Ort, mit bekannten Massen. Genau das streichen Messenger beim Versand.
/// Die Aufnahmezeit zählt nicht mit: Manche legen sie im Dateinamen ab,
/// und die Ablage liest sie von dort.
bool istKopiekandidat(AssetData a) =>
    a.type == 'IMAGE' &&
    !a.isTrashed &&
    !a.isLocked &&
    _ohneText(a.cameraMake) &&
    _ohneText(a.cameraModel) &&
    a.latitude == null &&
    (a.widthPx ?? 0) > 0 &&
    (a.heightPx ?? 0) > 0;

/// Ob [a] das Original einer Messenger-Kopie sein kann: ein Bild, das eine
/// Kamera beschrieben hat.
bool kannKopieoriginalSein(AssetData a) =>
    a.type == 'IMAGE' &&
    !a.isTrashed &&
    !a.isLocked &&
    !_ohneText(a.cameraModel) &&
    (a.widthPx ?? 0) > 0 &&
    (a.heightPx ?? 0) > 0;

/// So weit dürfen die Seitenverhältnisse von Kopie und Original
/// auseinanderliegen. Messenger verkleinern, schneiden aber nicht zu; an
/// den 20 echten Kopien einer Bibliothek war die Abweichung jeweils null.
const kopieSeitenSpielraum = 0.01;

/// Ob die Masse einer Kopie zu einem Original passen: dasselbe
/// Seitenverhältnis in derselben Lage und nicht grösser.
bool kopieMassePassen(
  int kopieBreite,
  int kopieHoehe,
  int originalBreite,
  int originalHoehe,
) {
  if (kopieBreite <= 0 ||
      kopieHoehe <= 0 ||
      originalBreite <= 0 ||
      originalHoehe <= 0) {
    return false;
  }
  if (kopieBreite * kopieHoehe > originalBreite * originalHoehe) return false;
  final verhaeltnis =
      (kopieBreite / kopieHoehe) / (originalBreite / originalHoehe);
  return (verhaeltnis - 1).abs() <= kopieSeitenSpielraum;
}

extension Kopienstapel on AppDatabase {
  /// Kennung und Masse aller möglichen Kopien, die noch in keinem Stapel
  /// liegen und nicht von Hand ausgenommen sind ([kopieausnahme]).
  Future<List<({String id, int breite, int hoehe})>> kopiekandidaten() async {
    final zeilen = await customSelect(
      'SELECT id, width_px, height_px FROM assets '
      "WHERE type = 'IMAGE' AND is_trashed = 0 AND is_locked = 0 "
      'AND stack_id IS NULL '
      "AND (camera_make IS NULL OR trim(camera_make) = '') "
      "AND (camera_model IS NULL OR trim(camera_model) = '') "
      'AND latitude IS NULL AND width_px > 0 AND height_px > 0 '
      'AND NOT EXISTS (SELECT 1 FROM verworfene_serien v '
      "WHERE v.schluessel = 'kopie:' || assets.id)",
      readsFrom: {assets, verworfeneSerien},
    ).get();
    return [
      for (final z in zeilen)
        (
          id: z.read<String>('id'),
          breite: z.read<int>('width_px'),
          hoehe: z.read<int>('height_px'),
        ),
    ];
  }

  /// Kennung und Masse aller möglichen Originale ([kannKopieoriginalSein]).
  Future<List<({String id, int breite, int hoehe})>> kopieoriginale() async {
    final zeilen = await customSelect(
      'SELECT id, width_px, height_px FROM assets '
      "WHERE type = 'IMAGE' AND is_trashed = 0 AND is_locked = 0 "
      "AND camera_model IS NOT NULL AND trim(camera_model) <> '' "
      'AND width_px > 0 AND height_px > 0',
      readsFrom: {assets},
    ).get();
    return [
      for (final z in zeilen)
        (
          id: z.read<String>('id'),
          breite: z.read<int>('width_px'),
          hoehe: z.read<int>('height_px'),
        ),
    ];
  }

  /// Legt jede Kopie verdeckt unter ihr Original. Gibt zurück, wie viele
  /// Kopien dazukamen.
  ///
  /// Alles wird mit dem Stand von jetzt noch einmal geprüft: Zwischen dem
  /// Erkennen und dem Stapeln kann jemand eine Datei gestapelt, gesperrt
  /// oder in den Papierkorb gelegt haben.
  ///
  /// - Liegt das Original frei, entsteht ein neuer Stapel mit ihm als
  ///   Titelbild. Angaben der Kopie (Alben, Favorit, Sterne, Farbe,
  ///   eigene Schlagwörter, Beschreibung) ziehen auf das Original um wie
  ///   im Formatstapel: Sonst verschwände das Foto aus seinem Album.
  /// - Liegt es in einem Schalterstapel ([istSchalterstapel]), kommt die
  ///   Kopie dazu, und ihre Angaben gehen an dessen Titelbild – das ist
  ///   dieselbe Aufnahme.
  /// - Liegt es in einer Serie oder in Varianten, kommt die Kopie als Gast
  ///   dazu, aber nur ohne eigene Angaben und so im Archiv wie das
  ///   Titelbild ([kopiegast], wie `_nimmInStapelAuf`).
  Future<int> stapleKopien(
    List<({String kopie, String original})> paare,
  ) => transaction(() async {
    var n = 0;
    final erledigt = <String>{};
    for (final paar in paare) {
      if (!erledigt.add(paar.kopie) || paar.kopie == paar.original) continue;
      final kopie = await assetById(paar.kopie);
      final original = await assetById(paar.original);
      if (kopie == null ||
          original == null ||
          kopie.stackId != null ||
          !istKopiekandidat(kopie) ||
          !kannKopieoriginalSein(original) ||
          !kopieMassePassen(
            kopie.widthPx!,
            kopie.heightPx!,
            original.widthPx!,
            original.heightPx!,
          )) {
        continue;
      }
      if ((await _vorhandeneSchluessel([kopieausnahme(kopie.id)])).isNotEmpty) {
        continue;
      }
      final stapel = original.stackId;
      if (stapel == null) {
        await _uebertrageAngaben(
          original.id,
          [kopie.id],
          beschreibungenVerbinden: false,
          verschieben: true,
        );
        await createStack(variantenstapelId('kopie-${const Uuid().v4()}'), [
          original.id,
          kopie.id,
        ], original.id);
        await _richteArchivAus(original, [original, kopie]);
        n++;
        continue;
      }
      final bisher = await assetsInStack(stapel);
      final titel = bisher
          .where((a) => a.isStackCover && !a.isTrashed && !a.isLocked)
          .firstOrNull;
      if (titel == null) continue;
      if (istSchalterstapel(stapel)) {
        await _uebertrageAngaben(
          titel.id,
          [kopie.id],
          beschreibungenVerbinden: false,
          verschieben: true,
        );
        await createStack(stapel, [
          for (final a in bisher) a.id,
          kopie.id,
        ], titel.id);
        await _richteArchivAus(titel, [titel, kopie]);
        n++;
        continue;
      }
      if (kopie.linkedAssetId != null ||
          kopie.isArchived != titel.isArchived ||
          (await _mitAngaben([kopie])).isNotEmpty) {
        continue;
      }
      await createStack(stapel, [
        for (final a in bisher) a.id,
        kopie.id,
      ], titel.id);
      await verwirfSerienvorschlag(kopiegast(kopie.id, stapel));
      n++;
    }
    return n;
  });

  /// Im Archiv (#304) liegt der Stapel nur, wenn alles dort lag, was zu
  /// sehen war – wie im Formatstapel (#372).
  Future<void> _richteArchivAus(
    AssetData titel,
    List<AssetData> sichtbar,
  ) async {
    final archiv = sichtbar.every((a) => a.isArchived);
    if (titel.isArchived == archiv) return;
    await (update(assets)..where((t) => t.id.equals(titel.id))).write(
      AssetsCompanion(isArchived: Value(archiv)),
    );
  }

  /// Zeigt die Messenger-Kopien wieder einzeln: löst ihre Stapel auf und
  /// holt die Gäste aus fremden Stapeln ([kopiegast]). Gibt zurück, wie
  /// viele Aufnahmen es betraf. Wie [loeseFormatstapelAuf] ohne
  /// Ausnahmen: Wer wieder einschaltet, will den Stand von vorher.
  ///
  /// Eine Kopie in einem Formatstapel löst dessen Auflösen mit auf.
  Future<int> loeseKopienstapelAuf() => transaction(() async {
    final n =
        await (update(
          assets,
        )..where((t) => t.stackId.like('$kopienstapelPraefix%'))).write(
          const AssetsCompanion(
            stackId: Value(null),
            isStackCover: Value(false),
            stackSize: Value(null),
          ),
        );
    final marken = await (select(
      verworfeneSerien,
    )..where((t) => t.schluessel.like('$_kopiegastPraefix%'))).get();
    final betroffen = <String>{};
    var gaeste = 0;
    for (final m in marken) {
      await (delete(
        verworfeneSerien,
      )..where((t) => t.schluessel.equals(m.schluessel))).go();
      final rest = m.schluessel.substring(_kopiegastPraefix.length);
      final trenner = rest.indexOf('|');
      if (trenner < 1) continue;
      final id = rest.substring(0, trenner);
      final stackId = rest.substring(trenner + 1);
      final a = await assetById(id);
      if (a == null || a.stackId != stackId || a.isStackCover) continue;
      await _nimmAusStapel(id);
      betroffen.add(stackId);
      gaeste++;
    }
    for (final stackId in betroffen) {
      await _richteStapelNachEntnahme(stackId);
    }
    return n + gaeste;
  });

  /// Merkt sich vor dem Auflösen von Hand, dass die Kopien in [stackId]
  /// nicht wieder gestapelt werden sollen. Das Original bleibt frei für
  /// andere Stapel, etwa seine RAW-Fassung.
  ///
  /// Auch in einem Formatstapel: Dort kann eine Kopie dazugekommen sein,
  /// und käme nach dem Auflösen sonst gleich wieder unter ihr Original.
  Future<void> merkeKopieausnahmen(String stackId) async {
    if (!istSchalterstapel(stackId)) return;
    for (final a in await assetsInStack(stackId)) {
      if (istKopiekandidat(a)) {
        await verwirfSerienvorschlag(kopieausnahme(a.id));
      }
    }
  }
}
