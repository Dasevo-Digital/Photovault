import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:kern/db/database.dart';

/// Für `test/rueckblick_test.dart` (#680): Welche Aufnahmen auf voller
/// Ortszeit-Stunde gelten, in der Zeitzone dieses Prozesses (`TZ`).
///
/// Die Zeiten sind Ortszeit, mit dem Versatz, der damals galt: Auf Lord
/// Howe ist August Winter (+10:30), Januar Sommer (+11:00); Kathmandu
/// rechnete bis 1986 mit +5:30, seitdem mit +5:45.
Future<void> main() async {
  final db = AppDatabase(NativeDatabase.memory());
  try {
    final aufnahmen = {
      'winterMitternacht': DateTime(2006, 8, 27),
      'winterHalb': DateTime(2006, 8, 27, 14, 30),
      'winterKrumm': DateTime(2006, 8, 27, 14, 32, 8),
      'sommerMitternacht': DateTime(2007, 1, 27),
      'sommerHalb': DateTime(2007, 1, 27, 9, 30),
      'sommerKrumm': DateTime(2007, 1, 27, 9, 41, 5),
      'frueherMitternacht': DateTime(1985, 8, 27),
      'frueherViertel': DateTime(1985, 8, 27, 10, 15),
      'frueherKrumm': DateTime(1985, 8, 27, 10, 17, 3),
    };
    for (final MapEntry(key: id, value: wann) in aufnahmen.entries) {
      await db.insertAsset(
        AssetsCompanion.insert(
          id: id,
          originalFileName: '$id.jpg',
          relativePath: 'originals/$id.jpg',
          checksum: 'c$id',
          type: 'IMAGE',
          fileCreatedAt: wann,
          importedAt: DateTime(2026),
          datumGeprueft: const Value(false),
        ),
      );
    }
    List<String> ids(Iterable<AssetData> liste) =>
        [for (final a in liste) a.id]..sort();
    final anTagen = await db.assetsAnTagen([
      DateTime(2026, 8, 27),
      DateTime(2026, 1, 27),
    ]);
    stdout.write(
      jsonEncode({
        'august': ids(await db.assetsOnThisDay(DateTime(2026, 8, 27))),
        'januar': ids(await db.assetsOnThisDay(DateTime(2026, 1, 27))),
        'anTagen': ids(anTagen.values.expand((l) => l)),
        'auffaellig': await db.countAuffaelligeAufnahmedaten(),
      }),
    );
  } finally {
    await db.close();
  }
}
