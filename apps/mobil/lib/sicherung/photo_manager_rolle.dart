import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:photo_manager/photo_manager.dart';

import 'kamerarolle.dart';

/// Die Kamerarolle über `photo_manager`: MediaStore unter Android, die
/// Fotomediathek unter iOS.
///
/// Gesichert wird das **Original** (`originFile`) mit allen Aufnahmedaten.
/// Unter Android braucht das `ACCESS_MEDIA_LOCATION`, sonst entfernt das
/// System den Ort aus der Datei; unter iOS lädt `originFile` ein Original,
/// das nur in iCloud liegt, erst herunter. Ein Live Photo besteht aus Bild
/// und Video; beide gehen unter demselben Namensstamm zum Server, der sie
/// daran wieder zusammenfügt.
///
/// **Bearbeitete Fotos (#271).** Unter iOS bleibt das Original einer
/// Bearbeitung in der Fotos-App unverändert; bis 3.50.3 kam die
/// Bearbeitung deshalb nie auf den Server. Hat ein Foto Anpassungen, geht
/// die bearbeitete Fassung als dritter Teil mit (`bearbeitet`, ein JPEG);
/// der Server legt sie über das Original. Sie kommt wie die Serien über
/// den eigenen Kanal, mit ihren Aufnahmedaten (#704, siehe
/// [bearbeitungLaden]).
///
/// **Serien (#314).** Von einer Serie liefert das Plugin nur das Titelbild.
/// Die übrigen Bilder kommen über einen eigenen Kanal dazu
/// (`ios/Gemeinsam/Zusatzfotos.swift`), auch ihre Dateien.
class PhotoManagerRolle implements Kamerarolle {
  PhotoManagerRolle({this.alben = const []});

  /// Die Kennungen der gewählten Alben; leer heisst alle Fotos.
  final List<String> alben;

  static const _seite = 500;

  static const _zusatzkanal = MethodChannel('de.dasevo.photovault/zusatzfotos');

  /// `PHAssetMediaSubtypeVideoHighFrameRate`: eine Zeitlupe (#750).
  static const _zeitlupe = 1 << 17;

  /// Ob [subtype] (`AssetEntity.subtype`, unter iOS `mediaSubtypes`) eine
  /// Zeitlupe ist.
  @visibleForTesting
  static bool istZeitlupe(int subtype) => subtype & _zeitlupe != 0;

  /// Die Alben zur Auswahl, „Alle Fotos“ zuerst.
  static Future<List<AssetPathEntity>> albenZurAuswahl() =>
      PhotoManager.getAssetPathList(type: RequestType.common);

  /// Die Alben [alben] mit Namen und den Kennungen ihrer Einträge – für die
  /// Übernahme in Alben der Bibliothek (#542). Ein Album, das es nicht mehr
  /// gibt, fehlt in der Liste.
  static Future<List<Telefonalbum>> albenMitEintraegen(
    List<String> alben,
  ) async {
    if (alben.isEmpty) return const [];
    final aus = <Telefonalbum>[];
    for (final pfad in await albenZurAuswahl()) {
      if (pfad.isAll || !alben.contains(pfad.id)) continue;
      final n = await pfad.assetCountAsync;
      final ids = <String>{};
      for (var start = 0; start < n; start += _seite) {
        final ende = start + _seite < n ? start + _seite : n;
        for (final a in await pfad.getAssetListRange(start: start, end: ende)) {
          ids.add(a.id);
        }
      }
      aus.add(Telefonalbum(id: pfad.id, name: pfad.name, eintraege: ids));
    }
    return aus;
  }

  @override
  Future<List<Rolleneintrag>> eintraege({required bool videos}) async {
    final zusatz = await _zusatzfotos();
    final pfade = await PhotoManager.getAssetPathList(
      type: videos ? RequestType.common : RequestType.image,
      onlyAll: alben.isEmpty,
    );
    final gewaehlt = alben.isEmpty
        ? pfade.where((x) => x.isAll)
        : pfade.where((x) => alben.contains(x.id));
    final gesehen = <String>{};
    final aus = <Rolleneintrag>[];
    for (final pfad in gewaehlt) {
      final n = await pfad.assetCountAsync;
      for (var start = 0; start < n; start += _seite) {
        final ende = start + _seite < n ? start + _seite : n;
        for (final a in await pfad.getAssetListRange(start: start, end: ende)) {
          if (gesehen.add(a.id)) aus.add(_eintrag(a, zusatz[a.id]));
        }
      }
    }
    for (final z in zusatz.values) {
      if ((videos || !z.video) && gesehen.add(z.id)) aus.add(_zusatzeintrag(z));
    }
    aus.sort((a, b) => b.aufgenommen.compareTo(a.aufgenommen));
    return aus;
  }

  /// Löscht über das System (#729):
  /// - **iOS** und **ab Android 11** in den Papierkorb – „Zuletzt gelöscht“
  ///   in Fotos bzw. der Papierkorb der Galerie, je 30 Tage. Vorher löschte
  ///   Android 11 und neuer endgültig (`deleteWithIds` nimmt dort
  ///   `createDeleteRequest`), anders als das iPhone.
  /// - **Android 10** ohne Papierkorb; das System fragt je Aufnahme einzeln
  ///   (siehe [Loeschweise.einzeln]).
  /// - **Android 7 bis 9** ohne Papierkorb und ohne Rückfrage des Systems;
  ///   dafür braucht die App `WRITE_EXTERNAL_STORAGE`, sonst wirft das
  ///   Plugin.
  ///
  /// Wirft [PlatformException], wenn das System das Löschen ablehnt.
  @override
  Future<int> loesche(List<String> ids) async {
    if (ids.isEmpty) return 0;
    if (await loeschweise() == Loeschweise.papierkorb) {
      // Das Plugin braucht die Einträge; wer schon weg ist, fehlt – sonst
      // scheiterte der ganze Auftrag an ihm. Was schon im Papierkorb der
      // Galerie liegt, muss nicht noch einmal dorthin.
      final da = await aufDemTelefon(ids);
      if (da.isEmpty) return 0;
      return (await PhotoManager.editor.android.moveToTrash(da)).length;
    }
    if (await loeschweise() == Loeschweise.sofort) {
      // Unter Android 7 bis 9 gehört das Schreibrecht zur selben Gruppe
      // wie das Lesen: Ist das erteilt, gibt es das System ohne Dialog.
      await PhotoManager.requestPermissionExtend();
    }
    return (await PhotoManager.editor.deleteWithIds(ids)).length;
  }

  /// Wie dieses Telefon löscht (#729); einmal gefragt, dann gemerkt.
  static Future<Loeschweise> loeschweise() =>
      _loeschweise ??= _frageLoeschweise();
  static Future<Loeschweise>? _loeschweise;

  static Future<Loeschweise> _frageLoeschweise() async {
    if (!Platform.isAndroid) {
      return Platform.isIOS
          ? Loeschweise.zuletztGeloescht
          : Loeschweise.papierkorb;
    }
    return loeschweiseFuer(await androidVersion());
  }

  /// Die Löschweise unter Android mit der API-Stufe [sdk] (`null`:
  /// unbekannt, dann wie ab Android 11).
  @visibleForTesting
  static Loeschweise loeschweiseFuer(int? sdk) => switch (sdk) {
    null => Loeschweise.papierkorb,
    >= 30 => Loeschweise.papierkorb,
    29 => Loeschweise.einzeln,
    _ => Loeschweise.sofort,
  };

  /// Die API-Stufe von Android (`Build.VERSION.SDK_INT`); `null` sonst
  /// oder wenn das Plugin fehlt.
  static Future<int?> androidVersion() async {
    if (!Platform.isAndroid) return null;
    try {
      return int.tryParse(await PhotoManager.systemVersion());
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Die Einträge zu [ids], die noch auf dem Telefon liegen (#729).
  ///
  /// [AssetEntity.fromId] findet ab Android 11 auch, was im Papierkorb der
  /// Galerie liegt (photo_manager fragt dort mit `MATCH_INCLUDE`). Seit
  /// [loesche] dorthin löscht, galten gelöschte Fotos sonst noch 30 Tage
  /// als „auf dem Telefon“: für „Auch vom Telefon löschen“, für „Aufs
  /// Gerät“ (dann nicht noch einmal abgelegt) und für den Abgleich mit dem
  /// Papierkorb auf der Sicherungsseite. Unter iOS und bis Android 10 ist
  /// [AssetEntity.isTrashed] immer falsch.
  @visibleForTesting
  static Future<List<AssetEntity>> aufDemTelefon(
    Iterable<String> ids, {
    Future<AssetEntity?> Function(String id) holen = AssetEntity.fromId,
  }) async => [
    for (final id in ids)
      if (await holen(id) case final a? when !a.isTrashed) a,
  ];

  @override
  Future<List<String>> vorhanden(List<String> ids) async {
    final da = [for (final a in await aufDemTelefon(ids)) a.id];
    if (!Platform.isIOS || da.isEmpty) return da;
    final serie = await _zusatzkanal.invokeListMethod<String>('serienglieder', {
      'kennungen': da,
    });
    final glieder = serie!.toSet();
    return da.where((id) => !glieder.contains(id)).toList();
  }

  Future<Map<String, _Zusatzfoto>> _zusatzfotos() async {
    if (!Platform.isIOS) return const {};
    final liste = await _zusatzkanal.invokeListMethod<Map<Object?, Object?>>(
      'liste',
      {'alben': alben},
    );
    return {for (final w in liste!) w['id']! as String: _Zusatzfoto(w)};
  }

  static Rolleneintrag _zusatzeintrag(_Zusatzfoto z) => Rolleneintrag(
    id: z.id,
    geaendert: z.geaendert,
    aufgenommen: z.aufgenommen,
    video: z.video,
    dateien: (_) => _zusatzdateien(z.id),
    serie: z.serie,
    serientitel: z.titel,
    serienauswahl: z.auswahl,
  );

  static Future<List<Rollendatei>?> _zusatzdateien(String id) async {
    // Ein Download aus iCloud lässt sich drüben nicht abbrechen; der Lauf
    // soll trotzdem nicht ewig daran hängen. Beim nächsten Mal wieder.
    final liste = await _zusatzkanal
        .invokeListMethod<Map<Object?, Object?>>('dateien', {'kennung': id})
        .timeout(const Duration(minutes: 10), onTimeout: () => null);
    return liste
        ?.map(
          (w) => Rollendatei(
            teil: w['teil']! as String,
            name: w['name']! as String,
            datei: File(w['pfad']! as String),
          ),
        )
        .toList();
  }

  static Rolleneintrag _eintrag(AssetEntity a, _Zusatzfoto? z) {
    final zeitlupe =
        Platform.isIOS && a.type == AssetType.video && istZeitlupe(a.subtype);
    return Rolleneintrag(
      id: a.id,
      geaendert: a.modifiedDateTime,
      aufgenommen: a.createDateTime,
      video: a.type == AssetType.video,
      dateien: (b) => _dateien(a, b),
      lokal: () => a.isLocallyAvailable(isOrigin: true),
      quelle: a,
      bearbeitetesVideo: a.type == AssetType.video && Platform.isIOS
          ? () async => zeitlupe || await a.darwin.hasAdjustments
          : null,
      // Nur die Bearbeitung, nicht die Zeitlupe: Ihre Fassung ändert sich
      // nicht mit dem Änderungsstand (Favorit, Analyse der Fotos-App).
      bearbeitetAmTelefon: Platform.isIOS
          ? () => a.darwin.hasAdjustments
          : null,
      kennzeichen: Platform.isIOS ? () => kennzeichenLaden(a.id) : null,
      zeitlupe: zeitlupe,
      serie: z?.serie,
      serientitel: z?.titel ?? false,
      serienauswahl: z?.auswahl ?? false,
      favorit: a.isFavorite,
    );
  }

  /// Wie weit das Rendern einer Fassung drüben ist (#770), je Kennung.
  static final _fortschritte = <String, void Function(double)>{};
  static var _hoert = false;

  /// Hört einmal je Isolate auf `videofassungFortschritt` vom Kanal.
  static void _hoereAufFortschritt() {
    if (_hoert) return;
    _hoert = true;
    _zusatzkanal.setMethodCallHandler((aufruf) async {
      if (aufruf.method != 'videofassungFortschritt') return;
      final w = aufruf.arguments;
      if (w is! Map) return;
      final kennung = w['kennung'], anteil = w['anteil'];
      if (kennung is String && anteil is num) {
        _fortschritte[kennung]?.call(anteil.toDouble());
      }
    });
  }

  /// Meldet unter iOS, wie ein Download aus iCloud vorangeht – einer für
  /// alle Abrufe (je Abruf einer liesse einen Kanal liegen); ein Lauf
  /// stellt ohnehin einen Eintrag nach dem anderen bereit.
  static PMProgressHandler? _beobachter;
  static Bereitstellung? _bereitstellung;

  /// Ein Abruf über photo_manager, den [b] abbrechen kann (#437). Ohne
  /// Abbruch hing ein Download aus iCloud, der nie zurückkam, den ganzen
  /// Lauf auf.
  static Future<File?> _lade(
    AssetEntity a,
    Bereitstellung b, {
    bool original = true,
    bool zusatz = false,
  }) async {
    if (b.abgebrochen) return null;
    final abbruch = PMCancelToken();
    b.beiAbbruch(abbruch.cancelRequest);
    PMProgressHandler? beobachter;
    if (Platform.isIOS) {
      beobachter = _beobachter ??= PMProgressHandler()
        ..stream.listen((_) => _bereitstellung?.geht());
      _bereitstellung = b;
    }
    try {
      return await a.loadFile(
        isOrigin: original,
        withSubtype: zusatz,
        cancelToken: abbruch,
        progressHandler: beobachter,
      );
    } finally {
      if (identical(_bereitstellung, b)) _bereitstellung = null;
    }
  }

  /// Das Kennzeichen der Bearbeitung von [kennung], ohne Original (#772,
  /// siehe [Rolleneintrag.kennzeichen]).
  @visibleForTesting
  static Future<String?> kennzeichenLaden(
    String kennung, {
    Future<Map<String, String>?> Function(String kennung)? kanal,
  }) async {
    final w = await (kanal ?? _kennzeichenkanal)(kennung);
    if (w == null) throw StateError('Kein Kennzeichen');
    final fehler = w['fehler'];
    if (fehler != null) throw StateError(fehler);
    return w['kennzeichen'];
  }

  static Future<Map<String, String>?> _kennzeichenkanal(String kennung) =>
      _zusatzkanal.invokeMapMethod<String, String>('kennzeichen', {
        'kennung': kennung,
      });

  static Future<List<Rollendatei>?> _dateien(
    AssetEntity a,
    Bereitstellung b,
  ) async {
    if (a.type == AssetType.image && Platform.isIOS) {
      // Vor den Dateien, siehe [Bereitstellung.kennzeichen]. Ohne Kennzeichen
      // sieht der nächste Lauf das Foto wie bisher neu an.
      try {
        b.kennzeichen = await kennzeichenLaden(a.id);
      } on Object catch (f) {
        debugPrint('Kein Kennzeichen: $f');
      }
    }
    if (b.nurFassung && a.type == AssetType.video && Platform.isIOS) {
      // Nur die Fassung (#780): Den Clip hat der Server schon, und seine
      // Prüfsumme kennt der Lauf.
      final titel = await a.titleAsync;
      return [
        ?await _fassungsdatei(
          a,
          b,
          stamm: titel.isEmpty ? 'Video' : p.basenameWithoutExtension(titel),
        ),
      ];
    }
    final original = await _lade(a, b);
    if (original == null) return null;
    // Der Name auf dem Telefon (IMG_1234.HEIC), mit der Endung der Datei,
    // die tatsächlich kommt – der Server erkennt das Format daran.
    final titel = await a.titleAsync;
    final stamm = titel.isEmpty
        ? p.basenameWithoutExtension(original.path)
        : p.basenameWithoutExtension(titel);
    String name(String pfad, {required String sonst}) {
      final endung = p.extension(pfad);
      return '$stamm${endung.isEmpty ? sonst : endung}';
    }

    final dateien = [
      Rollendatei(
        teil: a.type == AssetType.video ? 'video' : 'bild',
        name: name(
          original.path,
          sonst: titel.isEmpty ? '' : p.extension(titel),
        ),
        datei: original,
      ),
    ];
    if (a.isLivePhoto) {
      final film = await _lade(a, b, zusatz: true);
      if (film != null && film.path != original.path) {
        dateien.add(
          Rollendatei(
            teil: 'video',
            name: name(film.path, sonst: '.MOV'),
            datei: film,
          ),
        );
      }
    }
    if (a.type == AssetType.video && Platform.isIOS) {
      final fassung = await _fassungsdatei(
        a,
        b,
        original: original,
        stamm: stamm,
      );
      if (fassung != null) dateien.add(fassung);
    }
    if (a.type == AssetType.image &&
        Platform.isIOS &&
        await a.darwin.hasAdjustments) {
      final bearbeitet = await bearbeitungLaden(
        kanal: () =>
            _zusatzkanal.invokeMethod<String>('bearbeitung', {'kennung': a.id}),
        rueckfall: () => _lade(a, b, original: false),
      );
      if (bearbeitet != null && bearbeitet.path != original.path) {
        dateien.add(
          Rollendatei(
            teil: 'bearbeitet',
            // Ein eigener Stamm: Ohne Original auf dem Server wird die
            // Datei gewöhnlich aufgenommen und soll dann nicht als Hälfte
            // eines Live Photos gelten.
            name: '${stamm}_bearbeitet.jpg',
            datei: bearbeitet,
          ),
        );
      }
    }
    return dateien;
  }

  /// Die Fassung des Videos [a] als Teil `bearbeitet` (#750), siehe
  /// [videofassungLaden]; `null`, wenn keine geht. [original] fehlt, wenn
  /// nur die Fassung gebraucht wird ([Bereitstellung.nurFassung], #780).
  static Future<Rollendatei?> _fassungsdatei(
    AssetEntity a,
    Bereitstellung b, {
    File? original,
    required String stamm,
  }) async {
    final fortschritt = StreamController<double>();
    _hoereAufFortschritt();
    _fortschritte[a.id] = fortschritt.add;
    final File? fassung;
    try {
      fassung = await videofassungLaden(
        b,
        original: original,
        zeitlupe: istZeitlupe(a.subtype),
        bearbeitet: () => a.darwin.hasAdjustments,
        kanal: (bekannt) => _zusatzkanal.invokeMapMethod<String, String>(
          'videofassung',
          {'kennung': a.id, 'bekannt': ?bekannt},
        ),
        abbrechen: () => _zusatzkanal.invokeMethod<void>(
          'videofassungAbbrechen',
          {'kennung': a.id},
        ),
        fortschritt: fortschritt.stream,
      );
    } finally {
      if (_fortschritte[a.id] == fortschritt.add) _fortschritte.remove(a.id);
      unawaited(fortschritt.close());
    }
    if (fassung == null) return null;
    // Die gerenderte Datei bleibt drüben liegen, bis sie sicher ist
    // (#768); dann braucht es sie nicht mehr.
    b.nachErledigt(
      () => _zusatzkanal.invokeMethod<void>('videofassungErledigt', {
        'kennung': a.id,
      }),
    );
    if (fassung.path == original?.path) return null;
    final endung = p.extension(fassung.path);
    return Rollendatei(
      teil: 'bearbeitet',
      // Ein eigener Stamm wie bei Fotos: Ohne Original auf dem Server wird
      // sie gewöhnlich aufgenommen.
      name: '${stamm}_bearbeitet${endung.isEmpty ? '.mov' : endung}',
      datei: fassung,
    );
  }

  /// Die Bearbeitung eines Fotos aus der Fotos-App (#704): zuerst über
  /// den eigenen Kanal ([kanal], `Zusatzfotos.bearbeitung`), so wie Fotos
  /// sie ablegt – als JPEG mit Aufnahmezeit, Ort, Kamera und HDR. Nur wenn
  /// das nichts bringt, wie bisher über photo_manager ([rueckfall]): Das
  /// rendert die Bearbeitung neu als JPEG in Qualität 1.0, ohne diese
  /// Angaben und um ein Mehrfaches grösser.
  @visibleForTesting
  static Future<File?> bearbeitungLaden({
    required Future<String?> Function() kanal,
    required Future<File?> Function() rueckfall,
  }) async {
    try {
      final pfad = await kanal();
      if (pfad != null) return File(pfad);
    } on PlatformException catch (f) {
      debugPrint('Bearbeitung nicht über den eigenen Kanal: $f');
    } on MissingPluginException {
      // Ohne den Kanal (in Tests, in einer fremden Engine).
    }
    return rueckfall();
  }

  /// Die Fassung eines Videos, wie die Fotos-App es abspielt (#750) – einer
  /// Zeitlupe ([zeitlupe]) oder eines dort bearbeiteten Videos
  /// ([bearbeitet]) –, über den eigenen Kanal ([kanal],
  /// `Zusatzfotos.videofassung`). Trägt ihr Kennzeichen in [b] ein
  /// ([Bereitstellung.videofassung]). `null`, wenn es keine gibt, wenn sie
  /// dieselbe ist, die schon ging ([Bereitstellung.bekannteVideofassung]),
  /// oder wenn sie sich nicht holen lässt
  /// ([Bereitstellung.videofassungGescheitert]); das Original geht dann
  /// trotzdem.
  ///
  /// Nicht über photo_manager: Es exportiert eine Zeitlupe ohne die
  /// Anpassung ihres Tons und ohne Aufnahmedaten.
  ///
  /// Wie weit Download und Rendern sind, kommt über [fortschritt] (#770).
  /// Nur was weiterrückt, zählt als Vorangehen ([Bereitstellung.geht]) und
  /// geht an [Bereitstellung.beiFortschritt]. Bis dahin meldete ein Takt
  /// alle 15 Sekunden Vorangehen, auch wenn das Rendern hing – die Frist
  /// des Laufs griff nie, und erst nach der [frist] von 30 Minuten war
  /// Schluss.
  ///
  /// Bricht der Lauf ab oder ist die [frist] um, beendet [abbrechen] auch
  /// das Rendern drüben (#768, `Zusatzfotos.videofassungAbbrechen`). Bis
  /// dahin lief es weiter, und ein „Jetzt sichern“ danach renderte dieselbe
  /// Zeitlupe ein zweites Mal gleichzeitig.
  ///
  /// Vor dem Rendern fragt [Bereitstellung.vorDerFassung] mit dem
  /// [original] nach, was der Server schon hat (#769) – mit
  /// [Bereitstellung.nurFassung] ohne (#780).
  @visibleForTesting
  static Future<File?> videofassungLaden(
    Bereitstellung b, {
    File? original,
    required bool zeitlupe,
    required Future<bool> Function() bearbeitet,
    required Future<Map<String, String>?> Function(String? bekannt) kanal,
    Future<void> Function()? abbrechen,
    Stream<double>? fortschritt,
    Duration frist = const Duration(minutes: 30),
  }) async {
    if (b.abgebrochen || !b.videofassungen) return null;
    try {
      if (!zeitlupe && !await bearbeitet()) return null;
    } on PlatformException {
      return null;
    }
    Future<void> brichDrubenAb() async {
      try {
        await abbrechen?.call();
      } on PlatformException catch (f) {
        debugPrint('Videofassung nicht abgebrochen: $f');
      } on MissingPluginException {
        // Ohne den Kanal.
      }
    }

    if (b.vorDerFassung case final vor? when original != null || b.nurFassung) {
      if (!await vor(original) || b.abgebrochen) return null;
    }
    final abbruch = Completer<Map<String, String>?>();
    b.beiAbbruch(() async {
      if (!abbruch.isCompleted) abbruch.complete(null);
      await brichDrubenAb();
    });
    var bisher = 0.0;
    final abo = fortschritt?.listen((anteil) {
      if (anteil <= bisher) return;
      bisher = anteil;
      b.geht();
      b.beiFortschritt?.call(anteil);
    });
    try {
      final w = await Future.any([
        kanal(b.bekannteVideofassung),
        abbruch.future,
      ]).timeout(frist);
      if (w == null || b.abgebrochen) return null;
      final kennzeichen = w['kennzeichen'];
      final pfad = w['pfad'];
      if (kennzeichen == null) {
        debugPrint('Videofassung nicht zu holen: ${w['fehler']}');
        b.videofassungGescheitert = true;
        return null;
      }
      if (pfad == null) {
        // Nichts Neues – sonst kam sie wider Erwarten ohne Datei.
        if (kennzeichen == b.bekannteVideofassung) {
          b.videofassung = kennzeichen;
        } else {
          b.videofassungGescheitert = true;
        }
        return null;
      }
      b.videofassung = kennzeichen;
      return File(pfad);
    } on TimeoutException {
      b.videofassungGescheitert = true;
      unawaited(brichDrubenAb());
    } on PlatformException catch (f) {
      debugPrint('Videofassung nicht zu holen: $f');
      b.videofassungGescheitert = true;
    } on MissingPluginException {
      // Ohne den Kanal (in einer fremden Engine).
      b.videofassungGescheitert = true;
    } finally {
      await abo?.cancel();
    }
    return null;
  }

  @override
  Future<void> aufraeumen() async {
    await PhotoManager.clearFileCache();
    if (Platform.isIOS) await _zusatzkanal.invokeMethod<void>('aufraeumen');
  }
}

/// Wie das System Fotos vom Telefon löscht (#729) – danach richten sich
/// die Hinweise vor dem Löschen.
enum Loeschweise {
  /// iOS: nach einer Rückfrage des Systems 30 Tage unter „Zuletzt
  /// gelöscht“ in Fotos.
  zuletztGeloescht,

  /// Ab Android 11: nach einer Rückfrage des Systems 30 Tage im Papierkorb
  /// der Galerie.
  papierkorb,

  /// Android 10: ohne Papierkorb, und das System fragt bei jeder Aufnahme
  /// einzeln – bei vielen auf einmal wären das ebenso viele Dialoge.
  einzeln,

  /// Android 7 bis 9: ohne Papierkorb und ohne Rückfrage des Systems.
  sofort,
}

/// Ein Eintrag von `Zusatzfotos.liste`.
class _Zusatzfoto {
  _Zusatzfoto(Map<Object?, Object?> w)
    : id = w['id']! as String,
      geaendert = _zeit(w['geaendert']),
      aufgenommen = _zeit(w['aufgenommen']),
      video = w['video'] == true,
      serie = w['serie'] as String?,
      titel = w['titel'] == true,
      auswahl = w['auswahl'] == true;

  static DateTime _zeit(Object? ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms! as int);

  final String id;
  final DateTime geaendert;
  final DateTime aufgenommen;
  final bool video;
  final String? serie;
  final bool titel;
  final bool auswahl;
}
