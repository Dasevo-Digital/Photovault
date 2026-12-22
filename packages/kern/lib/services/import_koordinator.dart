import 'dart:async';
import 'package:path/path.dart' as p;
import '../auswertung/fortschritt.dart';
import '../db/database.dart';
import 'import_plan.dart';
import 'import_service.dart';

/// Der lokale Importablauf kennt seine Dienste, aber keine Widgets und
/// keinen veränderlichen globalen Bibliothekszustand.
class ImportKoordinator {
  const ImportKoordinator({
    required this.db,
    required this.importe,
    required this.nachbearbeiten,
    required this.starteAnalyse,
  });
  final AppDatabase db;
  final ImportService importe;
  final Future<void> Function(String id, {bool regelnAnwenden}) nachbearbeiten;
  final Future<void> Function() starteAnalyse;

  Stream<ImportProgress> importiere(
    List<String> pfade, {
    ImportPlan? plan,
  }) async* {
    final pruefung = ImportPlanDienst(db, importe);
    final pruefsummen = plan?.pruefsummen;
    if (pruefsummen != null && pfade.any((p) => !pruefsummen.containsKey(p))) {
      throw const FormatException('pv_import_auswahl');
    }
    final nachPfad = plan?.nachPfad;
    var done = 0;
    try {
      yield ImportProgress(0, pfade.length);
      for (final pfad in pfade) {
        if (plan != null &&
            plan.regelstand != await pruefung.aktuellerRegelstand()) {
          throw const FormatException('pv_import_regeln_geaendert');
        }
        final eintrag = nachPfad?[pfad];
        final result = await importe.importFile(
          pfad,
          erwartetePruefsumme: pruefsummen?[pfad],
          erwarteteAngaben: eintrag?.angaben,
          beiEintrag: plan == null
              ? null
              : (id) => pruefung.uebernehme(plan, eintrag!, id),
        );
        if (result.outcome == ImportOutcome.imported &&
            result.assetId != null) {
          await nachbearbeiten(result.assetId!, regelnAnwenden: plan == null);
        }
        yield ImportProgress(
          ++done,
          pfade.length,
          currentFile: p.basename(pfad),
          pfad: pfad,
          assetId: result.outcome == ImportOutcome.imported
              ? result.assetId
              : null,
          duplikat: result.outcome == ImportOutcome.duplicateSkipped,
          gescheitert: result.outcome == ImportOutcome.failed,
          grund: result.outcome == ImportOutcome.failed
              ? result.grund ?? result.error
              : null,
          pruefsumme: result.pruefsumme,
        );
      }
    } finally {
      // Auch nach einem Abbruch (IMP-039): Was bis dahin hereinkam, wird
      // ausgewertet wie nach einem ganzen Lauf.
      if (done > 0 && await db.autoAnalyzeAfterImportEnabled()) {
        unawaited(starteAnalyse());
      }
    }
  }
}
