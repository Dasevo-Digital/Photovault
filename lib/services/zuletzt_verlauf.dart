import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/neuester_stand.dart';
import 'package:kern/services/zuletzt.dart';
import 'package:path/path.dart' as p;

import 'library_location.dart';

/// Der Verlauf dieses Rechners für „Zuletzt angesehen“ und „Zuletzt
/// geteilt“ (#764), dazu die Listen, wie Entdecken und die Seite
/// „Zuletzt“ sie zeigen.
///
/// **Wo er liegt.** In `zuletzt.json` im Datenordner der App, neben
/// `location.json` – nicht in der Bibliothek: Er gilt nur für diesen
/// Rechner, und die Bibliothek wird abgeglichen und gesichert. Eine
/// Schemaerhöhung braucht er so auch nicht.
///
/// Gesperrte Fotos und solche im Papierkorb merkt er sich gar nicht erst;
/// was erst danach gesperrt wird, lassen die Listen beim Anzeigen weg
/// ([Zuletztabfragen.aufnahmenDesVerlaufs]).
abstract final class Zuletztverlauf {
  static Future<Zuletztablage>? _ablage;

  /// Was der Server als geteilt meldet, je Verbindung eine Minute
  /// vorgehalten.
  static final _server = Expando<Serverteilungen>('zuletzt');

  /// Die Ablage, beim ersten Mal aus der Datei gelesen.
  static Future<Zuletztablage> ablage() {
    final da = _ablage;
    if (da != null) return da;
    final neu = _ablage = () async {
      // Unter `flutter test` nie der Datenordner der App: Jeder Test, der
      // ein Vollbild zwei Sekunden offen hält, schriebe sonst dorthin.
      // Tests, die den Verlauf prüfen, geben ihre Ablage vor
      // ([nutzeFuerTests]).
      final ordner = Platform.environment['FLUTTER_TEST'] == 'true'
          ? await Directory.systemTemp.createTemp('pv_zuletzt_')
          : await LibraryLocation.datenordner();
      final a = Zuletztablage(File(p.join(ordner.path, 'zuletzt.json')));
      await a.lade();
      return a;
    }();
    // Ein Fehler (etwa kein Datenordner) wird nicht festgehalten.
    unawaited(
      neu.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_ablage, neu)) _ablage = null;
        },
      ),
    );
    return neu;
  }

  @visibleForTesting
  static void nutzeFuerTests(Zuletztablage ablage) =>
      _ablage = Future.value(ablage);

  @visibleForTesting
  static void zuruecksetzenFuerTests() => _ablage = null;

  /// [a] stand lange genug im Vollbild ([zuletztAngesehenAb]).
  static Future<void> merkeAngesehen(AssetData a) async {
    if (a.isLocked || a.isTrashed) return;
    try {
      await (await ablage()).merkeAngesehen(a.id);
    } catch (e) {
      debugPrint('Zuletzt angesehen nicht gemerkt: $e');
    }
  }

  /// [aufnahmen] wurden geteilt oder exportiert.
  static Future<void> merkeGeteilt(Iterable<AssetData> aufnahmen) async {
    final ids = [
      for (final a in aufnahmen)
        if (!a.isLocked && !a.isTrashed) a.id,
    ];
    if (ids.isEmpty) return;
    try {
      await (await ablage()).merkeGeteilt(ids);
    } catch (e) {
      debugPrint('Zuletzt geteilt nicht gemerkt: $e');
    }
  }

  /// Die eigenen Links und Albumteilungen vom Server, solange der Rechner
  /// mit einem verbunden ist.
  static Future<List<Verlaufseintrag>> Function()? vomServer(
    Abgleich? abgleich,
  ) {
    if (abgleich == null) return null;
    final s = _server[abgleich] ??= Serverteilungen(
      () => abgleich.verbindung.hole('api/v1/zuletzt/geteilt'),
    );
    return s.eintraege;
  }

  /// Die Liste [art], neu geladen, wenn sich die Bibliothek oder der
  /// Verlauf ändert.
  static Stream<List<AssetData>> strom(
    AppDatabase db,
    Zuletztart art, {
    Abgleich? abgleich,
    int grenze = zuletztGrenze,
  }) async* {
    final a = await ablage();
    yield* neuesterStand(
      aenderungen: db.zuletztAenderungen(a),
      fenster: const Duration(seconds: 2),
      laden: (_) => ladeZuletzt(
        db,
        art,
        ablage: a,
        vomServer: art == Zuletztart.geteilt ? vomServer(abgleich) : null,
        grenze: grenze,
      ),
    );
  }
}
