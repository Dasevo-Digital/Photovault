/// Wer ist dieses Tier? Vorschläge für unbenannte Tierfunde und Gruppen
/// der übrigen (#542).
///
/// **Gerechnet in der Oberfläche, nicht gespeichert.** Bei den Gesichtern
/// steht ein Vorschlag in der Datenbank, weil es Zehntausende sind und die
/// Wiedererkennung lernt. Tiere sind auf den meisten Bibliotheken ein paar
/// hundert Funde; die Rechnung dauert Millisekunden. Ungespeichert gilt
/// sie sofort für jedes neu benannte Tier, braucht keinen Lauf und
/// verhält sich verbunden wie allein gleich – ein verbundenes Gerät dürfte
/// gar keine Ergebnisse schreiben.
library;

import 'dart:typed_data';

import 'embedding_codec.dart';
import 'face_clustering_service.dart';
import 'personenvorschlag.dart';

/// Ein Fund, wie die Rechnung ihn braucht.
typedef Tierfundvektor = ({String id, String? tierId, Float32List vektor});

/// Was die Rechnung vorschlägt.
class Tiervorschlaege {
  const Tiervorschlaege(this.vorschlaege, this.gruppen);

  /// Je unbenanntem Fund das Tier, das es sein könnte, und wie ähnlich.
  final Map<String, ({String tierId, double aehnlichkeit})> vorschlaege;

  /// Unbenannte Funde ohne Vorschlag, die einander ähneln – mindestens
  /// zwei je Gruppe, die grösste zuerst. Wer eine Gruppe benennt, benennt
  /// alle darin.
  final List<List<String>> gruppen;

  static const leer = Tiervorschlaege({}, []);
}

/// Ab hier wird ein benanntes Tier vorgeschlagen (Kosinus zum Mittel
/// seiner Funde).
///
/// Gemessen mit DINOv2 an vier Tieren und 35 fremden, absichtlich
/// ähnlichen (gleiche Rasse, gleiche Farbe), je drei bestätigte Fotos als
/// Kern: Bei dieser Schwelle kamen rund 85 % der übrigen Fotos der eigenen
/// Tiere als Vorschlag, gut jeder zehnte Vorschlag nannte das falsche
/// Tier, und ein fremdes Tier bekam in etwa einem von zehn Fällen einen
/// Namen vorgeschlagen. Vorgeschlagen ist nicht zugeordnet – bestätigt
/// wird von Hand.
const tierVorschlagSchwelle = 0.55;

/// Ab hier landen zwei unbenannte Funde in derselben Gruppe.
///
/// Deutlich höher als [tierVorschlagSchwelle]: Hier werden zwei einzelne
/// Fotos verglichen statt eines Fotos mit dem Mittel vieler, und eine
/// Gruppe wächst über Ketten (A gleicht B, B gleicht C). An denselben
/// Messbildern waren bei 0,75 neun von zehn gruppierten Funden beim Tier,
/// das in ihrer Gruppe die Mehrheit hat, und gut die Hälfte der Fotos der
/// eigenen Tiere landete in einer Gruppe; bei 0,6 war es nur noch jeder
/// zweite. Die Gruppen sollen nur den Anfang leicht machen – sobald ein
/// Tier ein paar Fotos hat, übernehmen die Vorschläge.
const tierGruppenSchwelle = 0.75;

/// Rechnet [Tiervorschlaege] aus [funde] – benannten und unbenannten.
Tiervorschlaege tiervorschlaege(
  List<Tierfundvektor> funde, {
  double vorschlagSchwelle = tierVorschlagSchwelle,
  double gruppenSchwelle = tierGruppenSchwelle,
}) {
  final kerne = personenkerne([
    for (final f in funde)
      if (f.tierId != null) (personId: f.tierId!, vektor: f.vektor),
  ]);
  final vorschlaege = <String, ({String tierId, double aehnlichkeit})>{};
  final ohne = <String, Float32List>{};
  for (final f in funde) {
    if (f.tierId != null) continue;
    final treffer = kerne.isEmpty
        ? null
        : besterTreffer(
            f.vektor,
            kerne,
            schwelleFuer: (_) => vorschlagSchwelle,
          );
    if (treffer == null) {
      ohne[f.id] = f.vektor;
    } else {
      vorschlaege[f.id] = (
        tierId: treffer.personId,
        aehnlichkeit: treffer.aehnlichkeit,
      );
    }
  }
  final gruppen = ohne.length < 2
      ? <List<String>>[]
      : clusterFaces(FaceClusterInput(ohne, gruppenSchwelle));
  return Tiervorschlaege(vorschlaege, gruppen);
}

/// Die Funde aus der Datenbank, soweit sie eine Einbettung haben.
List<Tierfundvektor> tierfundvektoren(
  Iterable<({String id, String? tierId, Uint8List? einbettung})> zeilen,
) => [
  for (final z in zeilen)
    if (z.einbettung case final e? when e.isNotEmpty)
      (id: z.id, tierId: z.tierId, vektor: floatsFromEmbeddingBlob(e)),
];
