import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:kern/db/database.dart';

/// Eine Kopie im Speicher für Widget-Tests, deren Ströme beim Abbestellen
/// gleich enden.
///
/// Drift hält eine Abfrage nach dem letzten Zuhörer sonst noch einen Takt
/// (`Timer.run`), falls gleich wieder einer kommt. Baut eine Seite mit
/// einem solchen Strom im letzten Bild eines Tests ab, bleibt dieser Timer
/// in der falschen Zeit des Tests liegen, und der Test scheitert – je nach
/// Takt mal ja, mal nein.
AppDatabase testkopie() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);
