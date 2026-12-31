import '../services/kalenderquellen.dart';
import '../services/kalendertermine.dart';
import 'verbindung.dart';

/// Die Kalender einer Bibliothek auf dem Server (#763) – über
/// `/api/v1/familienkalender`. Rechner und Telefon bekommen dieselben Termine;
/// die Abo-Adresse geht einmal zum Server und kommt nie zurück.
class Serverkalender implements Kalenderverwaltung {
  Serverkalender(this.verbindung);

  final Serververbindung verbindung;

  @override
  bool get mitAbo => true;

  @override
  bool get mitPartnern => true;

  /// Ein Serverfehler mit einer Kennung `pv_kalender_…` wird zum
  /// [Kalenderfehler]; alles andere bleibt, wie es ist.
  Future<T> _mit<T>(Future<T> Function() arbeit) async {
    try {
      return await arbeit();
    } on Serverfehler catch (e) {
      final j = jsonOderNull(e.text);
      final kennung = j is Map ? j['fehler'] : null;
      if (kennung is String && kennung.startsWith('pv_kalender_')) {
        throw Kalenderfehler(kennung);
      }
      rethrow;
    }
  }

  static Kalenderquelle _quelle(Map<String, Object?> j) =>
      Kalenderquelle.ausJson(j['quelle']) ??
      (throw const Kalenderfehler('pv_kalender_unbekannt'));

  @override
  Future<Kalenderstand> stand() async => Kalenderstand.ausJson(
    await _mit(() => verbindung.hole('/api/v1/familienkalender')),
  );

  @override
  Future<Kalenderquelle> dateiHinzufuegen(String name, String inhalt) async =>
      _quelle(
        await _mit(
          () => verbindung.schicke('/api/v1/familienkalender/datei', {
            'name': name,
            'inhalt': inhalt,
          }),
        ),
      );

  @override
  Future<Kalenderquelle> aboHinzufuegen(String adresse, {String? name}) async =>
      _quelle(
        await _mit(
          () => verbindung.schicke('/api/v1/familienkalender/abo', {
            'adresse': adresse,
            'name': ?name,
          }),
        ),
      );

  @override
  Future<void> schalte(String id, {required bool aktiv}) => _mit(
    () => verbindung.schicke(
      '/api/v1/familienkalender/quellen/${Uri.encodeComponent(id)}',
      {'aktiv': aktiv},
    ),
  );

  @override
  Future<void> entferne(String id) => _mit(() async {
    final r = await verbindung.anfrage(
      'DELETE',
      '/api/v1/familienkalender/quellen/${Uri.encodeComponent(id)}',
      zeitlimit: const Duration(seconds: 30),
    );
    if (r.statusCode >= 300) {
      throw Serverfehler.aus(r.statusCode, r.body, r.headers);
    }
  });

  @override
  Future<Kalenderquelle> rufeAb(String id) async => _quelle(
    await _mit(
      () => verbindung.schicke(
        '/api/v1/familienkalender/quellen/${Uri.encodeComponent(id)}/abrufen',
        const <String, Object?>{},
        zeitlimit: const Duration(seconds: 90),
      ),
    ),
  );

  @override
  Future<void> setzeAusschluss(List<String> woerter) => _mit(
    () => verbindung.schicke('/api/v1/familienkalender/einstellungen', {
      'ausschluss': woerter,
    }),
  );

  @override
  Future<void> setzeAnPartner(bool an) => _mit(
    () => verbindung.schicke('/api/v1/familienkalender/einstellungen', {
      'anPartner': an,
    }),
  );

  @override
  Future<List<Termin>> termine() => holeTermine(verbindung);
}

/// Die Termine aus der Antwort von `/api/v1/familienkalender/termine`. Ein Server
/// ohne Kalender (vor #763) antwortet 404 – das ist keine, aber auch kein
/// Fehler, der eine Oberfläche aufhalten soll.
List<Termin> termineAusAntwort(Map<String, Object?> j) {
  final roh = j['termine'];
  return [
    if (roh is List)
      for (final t in roh) ?Termin.ausJson(t),
  ];
}

/// Holt die Termine vom Server; ein Server ohne Kalender (404) liefert
/// keine. Andere Fehler gehen weiter.
Future<List<Termin>> holeTermine(Serververbindung verbindung) async {
  try {
    return termineAusAntwort(
      await verbindung.hole('/api/v1/familienkalender/termine'),
    );
  } on Serverfehler catch (e) {
    if (e.status == 404) return const [];
    rethrow;
  }
}
