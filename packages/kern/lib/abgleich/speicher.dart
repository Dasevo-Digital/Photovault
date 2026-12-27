import 'verbindung.dart';

/// Der Speicher des Servers (siehe dort `Speicherwaechter`): knapp heisst
/// warnen, voll heisst, er nimmt keine neuen Fotos an.
class Serverspeicher {
  const Serverspeicher({
    required this.stufe,
    this.gesamt,
    this.frei,
    this.konto,
  });

  factory Serverspeicher.ausJson(Map<String, Object?> j) => Serverspeicher(
    stufe: '${j['stufe'] ?? 'unbekannt'}',
    gesamt: (j['gesamt'] as num?)?.toInt(),
    frei: (j['frei'] as num?)?.toInt(),
    konto: switch (j['konto']) {
      final Map<Object?, Object?> k => Kontobelegung.ausJson(k.cast()),
      _ => null,
    },
  );

  /// `ausreichend`, `knapp`, `voll` oder `unbekannt`.
  final String stufe;

  /// Bytes; `null`, wenn der Server nicht messen konnte.
  final int? gesamt;
  final int? frei;

  /// Was das eigene Konto belegt – nur, wenn es eine Grenze hat (#698).
  final Kontobelegung? konto;

  bool get knapp => stufe == 'knapp';
  bool get voll => stufe == 'voll';

  /// Fragt den Server. `null`, wenn er das noch nicht kann (vor 3.33).
  static Future<Serverspeicher?> hole(Serververbindung v) async {
    try {
      return Serverspeicher.ausJson(await v.hole('api/v1/speicher'));
    } on Serverfehler catch (f) {
      if (f.status == 404) return null;
      rethrow;
    }
  }

  /// Ob [f] heisst: Das Konto hat seine Grenze erreicht (#698), nicht der
  /// Server seinen Platz. Ein älterer Server sagt es nie.
  static bool kontingentVoll(Serverfehler f) =>
      f.status == 507 && f.text.contains('pv_kontingent_voll');

  /// Ob sich für die Anzeige etwas geändert hat – die Stufe oder der freie
  /// Platz um mindestens ein Gigabyte, beim Konto ebenso.
  static bool anders(Serverspeicher? a, Serverspeicher? b) =>
      a?.stufe != b?.stufe ||
      ((a?.frei ?? 0) ~/ (1 << 30)) != ((b?.frei ?? 0) ~/ (1 << 30)) ||
      a?.konto?.stufe != b?.konto?.stufe ||
      ((a?.konto?.belegt ?? 0) ~/ (1 << 30)) !=
          ((b?.konto?.belegt ?? 0) ~/ (1 << 30));
}

/// Was die Bibliothek eines Kontos auf dem Server belegt (#698, siehe dort
/// `Kontostand`) – in Bytes.
class Kontobelegung {
  const Kontobelegung({
    required this.belegt,
    this.grenze,
    this.papierkorb = 0,
    this.stufe = 'ausreichend',
  });

  factory Kontobelegung.ausJson(Map<String, Object?> j) => Kontobelegung(
    belegt:
        (j['belegt'] as num?)?.toInt() ?? (j['gesamt'] as num?)?.toInt() ?? 0,
    grenze: (j['grenze'] as num?)?.toInt(),
    papierkorb: (j['papierkorb'] as num?)?.toInt() ?? 0,
    stufe: '${j['stufe'] ?? 'ausreichend'}',
  );

  final int belegt;

  /// `null` ohne Grenze.
  final int? grenze;

  /// Was davon im Papierkorb liegt – Leeren gibt es frei.
  final int papierkorb;

  /// `ausreichend`, `knapp` (ab 90 % der Grenze) oder `voll`.
  final String stufe;

  bool get knapp => stufe == 'knapp';
  bool get voll => stufe == 'voll';
}
