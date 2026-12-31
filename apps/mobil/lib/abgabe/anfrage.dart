import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Was eine andere App wissen will, wenn sie Photo Vault nach einem Foto
/// fragt (#761, android/…/Abgabe.kt): welche Arten sie nimmt, ob mehrere,
/// und wie sie heisst.
@immutable
class Abgabeanfrage {
  const Abgabeanfrage({
    this.bilder = true,
    this.videos = true,
    this.originalErlaubt = true,
    this.mehrere = false,
    this.aufrufer,
  });

  /// Aus den Arten (MIME), die die App nennt.
  ///
  /// - Keine oder `*/*`: alles.
  /// - `image/…` und `vnd.android.cursor.dir/image` (so fragen ältere Apps
  ///   mit `PICK` und der Adresse der Mediathek): Fotos; `video/…` und
  ///   `vnd.android.cursor.dir/video`: Videos.
  /// - Nennt sie für Fotos oder Videos nur einzelne Arten (`image/jpeg`
  ///   statt `image/*`), nimmt sie womöglich kein HEIC, RAW oder MOV: Dann
  ///   gibt es kein Original, nur JPEG und MP4.
  factory Abgabeanfrage.ausArten(
    List<String> arten, {
    bool mehrere = false,
    String? aufrufer,
  }) {
    final klein = [
      for (final a in arten)
        if (a.trim().isNotEmpty) a.trim().toLowerCase(),
    ];
    if (klein.isEmpty || klein.any((a) => a == '*/*' || a == '*')) {
      return Abgabeanfrage(mehrere: mehrere, aufrufer: aufrufer);
    }
    bool art(String vorsatz) => klein.any(
      (a) =>
          a.startsWith('$vorsatz/') || a == 'vnd.android.cursor.dir/$vorsatz',
    );
    bool alle(String vorsatz) => klein.any(
      (a) => a == '$vorsatz/*' || a == 'vnd.android.cursor.dir/$vorsatz',
    );
    final bilder = art('image');
    final videos = art('video');
    return Abgabeanfrage(
      bilder: bilder,
      videos: videos,
      originalErlaubt: (!bilder || alle('image')) && (!videos || alle('video')),
      mehrere: mehrere,
      aufrufer: aufrufer,
    );
  }

  /// Ob Fotos gefragt sind.
  final bool bilder;

  /// Ob Videos gefragt sind.
  final bool videos;

  /// Ob die App jede Art von Foto bzw. Video nimmt – sonst gibt es nur die
  /// Fassung ohne Ort (JPEG, MP4).
  final bool originalErlaubt;

  /// `EXTRA_ALLOW_MULTIPLE`: Mehrere auf einmal.
  final bool mehrere;

  /// Der Name der App, die fragt – für die Überschrift.
  final String? aufrufer;

  /// Weder Fotos noch Videos – etwa eine App, die nur PDFs nimmt und
  /// trotzdem `*/*` an das System gibt.
  bool get nichtsPassendes => !bilder && !videos;

  /// Ob eine Aufnahme dieser Art angeboten wird.
  bool passt({required bool video}) => video ? videos : bilder;
}

/// Eine fertige Datei für die aufrufende App: wo sie liegt, wie sie heisst
/// und welche Art sie hat (`null`: Android schliesst aus der Endung).
typedef Abgabedatei = ({String pfad, String name, String? art});

/// Der Weg zur Activity, die gefragt wurde – in Tests eine Attrappe.
abstract interface class Abgabekanal {
  /// Was die aufrufende App will.
  Future<Abgabeanfrage> anfrage();

  /// Gibt [dateien] zurück und schliesst die Auswahl.
  Future<void> fertig(List<Abgabedatei> dateien);

  /// Schliesst ohne Ergebnis.
  Future<void> abbrechen();
}

/// Die Activity `Abgabe.kt`.
class Systemabgabe implements Abgabekanal {
  const Systemabgabe();

  static const _kanal = MethodChannel('de.dasevo.photovault/abgabe');

  @override
  Future<Abgabeanfrage> anfrage() async {
    final m =
        await _kanal.invokeMapMethod<String, Object?>('anfrage') ?? const {};
    return Abgabeanfrage.ausArten(
      [for (final a in (m['arten'] as List?) ?? const []) '$a'],
      mehrere: m['mehrere'] == true,
      aufrufer: m['aufrufer'] as String?,
    );
  }

  @override
  Future<void> fertig(List<Abgabedatei> dateien) =>
      _kanal.invokeMethod<void>('fertig', {
        'dateien': [
          for (final d in dateien) {'pfad': d.pfad, 'art': d.art},
        ],
      });

  @override
  Future<void> abbrechen() => _kanal.invokeMethod<void>('abbrechen');
}
