import '../db/database.dart';

/// Was beim Durchsehen einer Aufräumliste mit einer Aufnahme geschieht.
enum Aufraeumentscheid {
  /// Bleibt, und die Liste bietet sie nicht mehr an (abgeglichen).
  behalten,

  /// Ins Archiv: aus der Zeitleiste, aber nicht gelöscht.
  archiv,

  /// Für den Papierkorb vorgemerkt – erst [Aufraeumdurchgang.abschliessen]
  /// legt sie hinein, nach einer Rückfrage.
  papierkorb,

  /// Später entscheiden; ändert nichts.
  spaeter,
}

/// Ein Durchgang durch eine Aufräumliste (#723), für Rechner und Telefon.
///
/// **Nichts wird ohne Bestätigung gelöscht.** Behalten und Archiv gelten
/// sofort und gehen als Befehle an die Geräte – beides schadet nichts und
/// lässt sich zurücknehmen. Der Papierkorb wird nur vorgemerkt und erst
/// mit [abschliessen] gefüllt, das die Oberfläche nach einer Rückfrage
/// aufruft. [rueckgaengig] nimmt die letzte Entscheidung zurück, gleich
/// welcher Art.
class Aufraeumdurchgang {
  Aufraeumdurchgang(this.db, this.liste, List<AssetData> posten)
    : posten = List.unmodifiable(posten);

  final AppDatabase db;
  final Aufraeumliste liste;
  final List<AssetData> posten;
  final _entscheide = <Aufraeumentscheid>[];
  List<String>? _inDenPapierkorb;

  /// Wie viele Aufnahmen schon entschieden sind; die nächste ist
  /// [aktuell].
  int get position => _entscheide.length;

  /// Die Aufnahme, um die es jetzt geht, oder `null` am Ende der Liste.
  AssetData? get aktuell => position < posten.length ? posten[position] : null;

  bool get amEnde => aktuell == null;

  /// Ob [abschliessen] schon gelaufen ist.
  bool get abgeschlossen => _inDenPapierkorb != null;

  /// Wie oft [e] gewählt wurde.
  int anzahl(Aufraeumentscheid e) => _entscheide.where((x) => x == e).length;

  /// Die für den Papierkorb vorgemerkten Aufnahmen.
  List<AssetData> get vorgemerkt => [
    for (var i = 0; i < _entscheide.length; i++)
      if (_entscheide[i] == Aufraeumentscheid.papierkorb) posten[i],
  ];

  /// Der Platz der vorgemerkten Aufnahmen – frei, sobald der Papierkorb
  /// geleert ist.
  int get freiwerdendeBytes =>
      vorgemerkt.fold(0, (s, a) => s + a.fileSizeBytes);

  /// Entscheidet über [aktuell].
  Future<void> entscheide(Aufraeumentscheid e) async {
    final a = aktuell;
    if (a == null || abgeschlossen) return;
    switch (e) {
      case Aufraeumentscheid.behalten:
        await db.fuehreAus(AufraeumenBehalten([a.id], liste.name));
      case Aufraeumentscheid.archiv:
        await db.fuehreAus(ArchivSetzen([a.id], true));
      case Aufraeumentscheid.papierkorb:
      case Aufraeumentscheid.spaeter:
        break;
    }
    _entscheide.add(e);
  }

  /// Nimmt die letzte Entscheidung zurück; `false`, wenn es keine gibt.
  Future<bool> rueckgaengig() async {
    if (_entscheide.isEmpty || abgeschlossen) return false;
    final e = _entscheide.removeLast();
    final a = posten[_entscheide.length];
    switch (e) {
      case Aufraeumentscheid.behalten:
        await db.fuehreAus(AufraeumenBehalten([a.id], liste.name, an: false));
      case Aufraeumentscheid.archiv:
        await db.fuehreAus(ArchivSetzen([a.id], false));
      case Aufraeumentscheid.papierkorb:
      case Aufraeumentscheid.spaeter:
        break;
    }
    return true;
  }

  /// Legt die vorgemerkten Aufnahmen in den Papierkorb – erst nach der
  /// Rückfrage der Oberfläche. Gibt ihre Kennungen zurück, für ein
  /// „Rückgängig“ mit [AusDemPapierkorb].
  Future<List<String>> abschliessen() async {
    final schon = _inDenPapierkorb;
    if (schon != null) return schon;
    final ids = [for (final a in vorgemerkt) a.id];
    if (ids.isNotEmpty) await db.fuehreAus(InDenPapierkorb(ids));
    return _inDenPapierkorb = ids;
  }
}
