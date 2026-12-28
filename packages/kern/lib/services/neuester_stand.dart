import 'dart:async';

/// Der Kalendertag von [zeit] in Ortszeit, ohne Uhrzeit.
DateTime kalendertag(DateTime zeit) =>
    DateTime(zeit.year, zeit.month, zeit.day);

/// Ein Strom mit dem jeweils neuesten Ergebnis von [laden] – für
/// Abschnitte wie den Rückblick, die von der Bibliothek *und* vom
/// heutigen Tag abhängen (#648, #642).
///
/// **Warum nicht `asyncMap`.** Vorher hing der Rückblick in Entdecken als
/// `erinnerungsAenderungen().asyncMap(_laden)` an der Bibliothek. Die
/// Meldungen kommen bei einem Import oder einer Gesichtsanalyse alle
/// 400 ms, und `asyncMap` arbeitet jede einzelne ab: Dauerte ein Laden
/// länger, stauten sich die Meldungen und wurden noch nach dem Ende des
/// Imports Lauf für Lauf nachgeholt. Hier gilt:
///
/// - **Die erste Meldung lädt sofort.** Wer ein Foto in den Papierkorb
///   legt, sieht es ohne Verzug verschwinden.
///   Das gilt auch gleich nach dem Öffnen: Das erste Laden zählt nicht
///   als Lauf, nach dem ein Fenster abzuwarten wäre.
/// - **Danach höchstens ein Laden je [fenster].** Was während eines Ladens
///   oder innerhalb des Fensters eintrifft, wird zu genau *einem* Nachlauf
///   zusammengefasst – mit dem Stand von dann, nicht mit dem jeder
///   einzelnen Meldung. Ein Rückblick muss nicht live sein.
/// - **Nie zwei zugleich.** Ein Laden, das länger dauert als das Fenster,
///   schiebt den Nachlauf hinter sich, statt einen zweiten zu starten.
///
/// **Der Tag gehört zum Laden.** [laden] bekommt den heutigen Tag als
/// Argument, festgestellt bei jedem Laden aus [jetzt]. Vorher legte der
/// Rückblick ihn einmal je Programmstart fest und zeigte auf einem Rechner,
/// der über Mitternacht lief, tagelang denselben Tag. Ob ein neuer Tag
/// begonnen hat, prüft der Strom alle [tagespruefung] und bei jeder Meldung
/// von [tagPruefen] (etwa der Rückkehr aus dem Hintergrund); dann lädt er
/// sofort, am Fenster vorbei.
///
/// Gibt [laden] einen Fehler, kommt er als Fehler im Strom; die nächste
/// Meldung versucht es neu. Ein Fehler in [aenderungen] selbst wird
/// übergangen.
Stream<T> neuesterStand<T>({
  required Stream<void> aenderungen,
  required Future<T> Function(DateTime heute) laden,
  Duration fenster = const Duration(seconds: 5),
  DateTime Function() jetzt = DateTime.now,
  Duration tagespruefung = const Duration(minutes: 1),
  Stream<void>? tagPruefen,
}) {
  late final StreamController<T> regler;
  StreamSubscription<void>? horcher, wecker;
  Timer? sperre, uhr;
  var beendet = false;
  var laeuft = false;
  // Eine Meldung wartet auf ihren Lauf.
  var offen = false;
  // Der Tag, für den zuletzt geladen wurde.
  DateTime? geladenFuer;

  late void Function() weiter;

  Future<void> lade() async {
    laeuft = true;
    offen = false;
    final heute = kalendertag(jetzt());
    // Das erste Laden (beim Öffnen) öffnet kein Fenster: Sonst wartete
    // die erste echte Änderung danach – ein Foto in den Papierkorb, ein
    // übernommener Ausschluss – bis zu [fenster] lang, nur weil der
    // Abschnitt eben erst aufging.
    final erstes = geladenFuer == null;
    geladenFuer = heute;
    if (!erstes) {
      sperre = Timer(fenster, () {
        sperre = null;
        weiter();
      });
    }
    try {
      final ergebnis = await laden(heute);
      if (!beendet) regler.add(ergebnis);
    } catch (fehler, spur) {
      if (!beendet) regler.addError(fehler, spur);
    } finally {
      laeuft = false;
      weiter();
    }
  }

  weiter = () {
    if (beendet || !offen || laeuft || sperre != null) return;
    unawaited(lade());
  };

  void gemeldet() {
    offen = true;
    weiter();
  }

  void pruefeTag() {
    final tag = geladenFuer;
    if (beendet || tag == null || kalendertag(jetzt()) == tag) return;
    // Ein neuer Tag wartet nicht auf das Fenster. Läuft gerade ein Laden
    // für den alten, folgt der Nachlauf gleich danach.
    sperre?.cancel();
    sperre = null;
    gemeldet();
  }

  regler = StreamController<T>(
    onListen: () {
      // Auch [aenderungen] kann scheitern: `erinnerungsAenderungen()`
      // fragt die Bibliothek, und schliesst sie (Wechseln, Verlegen,
      // Verbinden mit dem Server), während der Abschnitt steht, kommt die
      // Abfrage als Fehler an. Ohne eigenen Abnehmer war das ein
      // unbehandelter Fehler der Zone – im Katalogtest unter Linux ein
      // roter Lauf. Eine gescheiterte Meldung ist keine Änderung; die
      // nächste Meldung lädt wie sonst.
      horcher = aenderungen.listen(
        (_) => gemeldet(),
        onError: (Object _, StackTrace _) {},
      );
      wecker = tagPruefen?.listen((_) => pruefeTag());
      uhr = Timer.periodic(tagespruefung, (_) => pruefeTag());
    },
    onCancel: () async {
      beendet = true;
      sperre?.cancel();
      uhr?.cancel();
      await Future.wait([?horcher?.cancel(), ?wecker?.cancel()]);
    },
  );
  return regler.stream;
}
