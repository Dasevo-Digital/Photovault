import 'package:kern/abgleich/verbindung.dart';

import 'stand.dart';

/// Sagt dem Server, wie ein Lauf der Sicherung ausging (#760), über
/// `POST /api/v1/geraete/stand` – für die Übersicht des Verwalters und die
/// Gesundheitsprüfung, die ein Telefon meldet, das nicht mehr sichert.
///
/// Nur Zähler und ein Kennwort ([sicherungsmeldung]), keine Dateinamen und
/// keine Zeit: Die nimmt der Server, die Uhr des Telefons kann falsch
/// gehen.
///
/// **Stört den Lauf nie.** Ein Server bis 3.91 kennt die Meldung nicht und
/// antwortet 400, ohne Netz kommt sie nicht an; beides bleibt still. Die
/// [frist] ist kurz: Eine Auffrischung unter iOS hört fünf Sekunden vor
/// ihrem Ende auf, damit iOS die App nicht drosselt – die Meldung darf
/// das nicht aufbrauchen.
Future<void> meldeSicherungsstand(
  Serververbindung verbindung,
  Laufbericht bericht, {
  Duration frist = const Duration(seconds: 3),
}) async {
  try {
    await verbindung.schicke(
      'api/v1/geraete/stand',
      sicherungsmeldung(bericht),
      zeitlimit: frist,
    );
  } on Object {
    // Siehe oben: Der nächste Lauf meldet wieder.
  }
}

/// Was [meldeSicherungsstand] schickt: wie viele Aufnahmen noch nicht auf
/// dem Server sind (auch die gescheiterten) und, wenn der Lauf nicht
/// durchkam, warum ([sicherungsfehler]).
Map<String, Object?> sicherungsmeldung(Laufbericht b) => {
  'sicherung': {
    'offen': b.offen + b.fehlgeschlagen,
    'fehler': sicherungsfehler(b),
  },
};

/// Das Kennwort für einen Lauf, der nicht durchkam: der Grund des
/// Abbruchs ([Laufabbruch]) oder `keineAufnahmen`, wenn die Kamerarolle
/// leer war. So sieht es auch aus, wenn der App der Zugriff auf die Fotos
/// entzogen wurde – im Hintergrund fragt sie nicht danach, und ein Lauf
/// über nichts sähe sonst aus wie einer, der alles gesichert hat.
/// `null`: Der Lauf kam durch; der Server zählt ihn als „zuletzt
/// gesichert“.
String? sicherungsfehler(Laufbericht b) =>
    b.abbruch?.name ?? (b.gesamt == 0 ? 'keineAufnahmen' : null);
