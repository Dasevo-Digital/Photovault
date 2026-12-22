import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

import '../db/database.dart';
import '../protokoll.dart';
import '../services/asset_display_path.dart';
import '../services/storage_paths.dart';
import 'verbindung.dart';

/// Holt Dateien einer verbundenen Bibliothek vom Server – jede einmal,
/// auch wenn mehrere zugleich nach ihr fragen (das Raster fragt dieselbe
/// Miniatur aus mehreren Bausteinen).
class Dateibeschaffung {
  Dateibeschaffung(this.paths, this.verbindung);

  final StoragePaths paths;
  final Serververbindung verbindung;
  final _laufend = <String, Future<void>>{};

  /// Holt [relativ] nach `paths.absolute(relativ)`. Wirft
  /// [KeineVerbindung], wenn der Server nicht erreichbar ist.
  Future<void> hole(String relativ) => _laufend.putIfAbsent(relativ, () async {
    try {
      final ziel = paths.absolute(relativ);
      if (await ziel.exists()) return;
      await verbindung.ladeHerunter(adresse(relativ), ziel);
    } finally {
      // Mit Block, nicht als Pfeil: `_laufend.remove` gibt den Lauf selbst
      // zurück, und eine Zukunft, die ihn zurückgibt, übernimmt seinen
      // Ausgang. Scheiterte das Holen (Server fort), scheiterte sie mit –
      // unbeachtet, und der Fehler kam als unbehandelte Ausnahme an, obwohl
      // der Aufrufer ihn längst abgefangen hatte.
      unawaited(
        Future<void>(() {
          _laufend.remove(relativ);
        }),
      );
    }
  });

  /// Wo der Server die Datei [relativ] der Bibliothek ausliefert – und
  /// die volle Auflösung eines Fotos (siehe [vollbildPfad]).
  static String adresse(String relativ) {
    // Eine ältere Kopie unter Windows kann noch `\\` tragen.
    final teile = relativ.replaceAll(r'\', '/').split('/');
    if (teile.length == 4 && teile[0] == 'previews' && teile[1] == 'voll') {
      return 'api/v1/aufnahmen/${Uri.encodeComponent(teile[2])}/voll';
    }
    return 'api/v1/dateien/'
        '${[for (final t in teile) Uri.encodeComponent(t)].join('/')}';
  }

  /// Wo die Kopie die volle Auflösung von [a] ablegt (#256), wenn der
  /// Server sie erst wandeln muss – HEIC, RAW und DNG liest das Handy nicht
  /// selbst. Unter den Vorschauen, damit der Zwischenspeicher sie mit
  /// begrenzt; die Quelle steckt im Namen, damit eine spätere
  /// Restaurierung nicht hinter einer alten Fassung verschwindet. Geholt
  /// wird es wie jede andere Datei über [StoragePaths.bereit].
  static String vollbildPfad(AssetData a) {
    final quelle = sha1.convert(utf8.encode(vollbildQuelle(a))).toString();
    return 'previews/voll/${a.id}/${quelle.substring(0, 12)}.jpg';
  }

  /// Bringt eine hier geschriebene abgeleitete Datei zum Server (siehe
  /// [StoragePaths.ablege]).
  Future<void> lege(String relativ) =>
      verbindung.legeAb(adresse(relativ), paths.absolute(relativ));

  /// Verbindet [paths] mit dieser Beschaffung – holen und ablegen (siehe
  /// [StoragePaths.beschaffe] und [StoragePaths.ablege]).
  void binde() {
    paths.beschaffe = hole;
    paths.ablege = lege;
  }
}

/// Lädt im Hintergrund vor, was das Raster und die Personen sofort zeigen:
/// Miniaturen, Gesichts- und Tierausschnitte. Klein genug, um alle zu halten, und
/// danach geht die Bibliothek auch offline durchzublättern. Vorschauen
/// und Originale kommen erst, wenn sie jemand öffnet.
class Vorrat {
  Vorrat(this.db, this.beschaffung, {this.gleichzeitig = 4, this.darf});

  final AppDatabase db;
  final Dateibeschaffung beschaffung;
  final int gleichzeitig;

  /// Ob der Lauf weiter holen darf – gefragt vor dem Lauf und nach je
  /// [buendel] Dateien. Das Telefon füllt den Vorrat nur im WLAN (#539):
  /// Verlässt es das WLAN mitten im Lauf, hört er auf, statt die übrigen
  /// Miniaturen über Mobilfunk zu holen. `null` heisst immer.
  final Future<bool> Function()? darf;

  /// Nach so vielen Dateien fragt der Lauf wieder [darf].
  static const buendel = 25;

  /// Ab so vielen Pfaden, die noch nicht als vorhanden gemerkt sind, sieht
  /// der Lauf in einem eigenen Isolate auf der Platte nach (#641).
  ///
  /// **Warum.** [_vorhanden] lebt nur im Speicher. Nach jedem Start des
  /// Telefons sah der erste Lauf deshalb jede Miniatur und jeden Ausschnitt
  /// einzeln nach, eine Datei nach der anderen abgewartet – bei 150.000
  /// Fotos samt Gesichtern rund 250.000 Abfragen im Isolate der Oberfläche,
  /// während dort Zeitleiste, Abgleich und Kamerarolle anliefen, und die
  /// erste fehlende Miniatur kam erst nach dem ganzen Durchlauf. Für
  /// wenige Pfade – die Läufe danach sehen nur Neues nach – lohnt sich ein
  /// eigener Isolate nicht; sie bleiben, wie sie waren.
  static const imIsolatAb = 1000;

  Future<int>? _lauf;
  bool _nochmal = false;

  /// Wie viele Dateien der Vorrat beim letzten Lauf hätte halten sollen –
  /// `null` vor dem ersten.
  int? get gesamt => _gesamt;
  int? _gesamt;

  /// Wie viele davon da sind.
  int get vorhanden => _vorhanden.length;

  /// Was schon da ist – es wird nicht bei jedem Lauf wieder auf der
  /// Platte nachgesehen (#434). Bei 30 000 Fotos und 60 000 Gesichtern
  /// waren das sonst je Lauf rund 90 000 Dateisystemaufrufe.
  final _vorhanden = <String>{};

  /// Füllt den Vorrat auf; ein Aufruf während eines Laufs hängt einen
  /// weiteren an. Gibt zurück, wie viele Dateien geholt wurden.
  Future<int> fuelle() {
    if (_lauf != null) {
      _nochmal = true;
      return _lauf!;
    }
    return _lauf = _fuelle().whenComplete(() {
      _lauf = null;
      if (_nochmal) {
        _nochmal = false;
        unawaited(fuelle());
      }
    });
  }

  Future<int> _fuelle() async {
    // Gleich als Menge, einmal: Bis 3.87 entstand sie zweimal aus der Liste.
    final pfade = <String>{
      for (final z
          in await db
              .customSelect(
                'SELECT thumbnail_relative_path AS p FROM assets '
                'WHERE thumbnail_relative_path IS NOT NULL '
                'UNION SELECT crop_relative_path FROM faces '
                'WHERE crop_relative_path IS NOT NULL '
                'UNION SELECT cover_face_crop_path FROM people '
                'WHERE cover_face_crop_path IS NOT NULL '
                'UNION SELECT ausschnitt FROM tierfunde '
                'WHERE ausschnitt IS NOT NULL',
              )
              .get())
        z.read<String>('p'),
    };
    // Was nicht mehr in der Datenbank steht, braucht keiner zu merken.
    _vorhanden.retainAll(pfade);
    _gesamt = pfade.length;
    final erlaubt = darf;
    if (erlaubt != null && !await erlaubt()) return 0;
    final fehlt = await _sieheNach([
      for (final p in pfade)
        if (!_vorhanden.contains(p)) p,
    ]);
    var geholt = 0;
    var i = 0;
    var aus = false;
    Future<void> arbeiter() async {
      while (!aus && i < fehlt.length) {
        final p = fehlt[i++];
        if (erlaubt != null && i % buendel == 0 && !await erlaubt()) {
          aus = true;
          return;
        }
        try {
          await beschaffung.hole(p);
          _vorhanden.add(p);
          geholt++;
        } on Serverfehler catch (f) {
          protokoll('Vorrat: $p – $f');
        }
      }
    }

    await Future.wait([for (var k = 0; k < gleichzeitig; k++) arbeiter()]);
    return geholt;
  }

  /// Sieht nach, welche der [offen]en Pfade schon auf der Platte liegen,
  /// merkt sie in [_vorhanden] und gibt die übrigen zurück, in derselben
  /// Reihenfolge. Unbrauchbare Pfade fallen weg.
  Future<List<String>> _sieheNach(List<String> offen) async {
    if (offen.length >= imIsolatAb) {
      final basis = beschaffung.paths.wurzelpfad;
      final (:da, :fehlt) = await _sieheImIsolatNach(basis, offen);
      _vorhanden.addAll(da);
      return fehlt;
    }
    final fehlt = <String>[];
    for (final p in offen) {
      try {
        if (await beschaffung.paths.absolute(p).exists()) {
          _vorhanden.add(p);
        } else {
          fehlt.add(p);
        }
      } on ArgumentError {
        // Ein unbrauchbarer Pfad in der Datenbank – nicht unser Thema.
      }
    }
    return fehlt;
  }
}

/// [Vorrat._sieheNach] für viele Pfade, in einem eigenen Isolate (#641).
/// Ausserhalb der Klasse, damit der Isolate nur die Wurzel [basis] und die
/// Pfade mitbekommt und nicht den Vorrat samt Datenbank und Verbindung.
Future<({Set<String> da, List<String> fehlt})> _sieheImIsolatNach(
  String basis,
  List<String> pfade,
) => Isolate.run(() {
  final da = <String>{};
  final fehlt = <String>[];
  for (final relativ in pfade) {
    try {
      if (File(StoragePaths.pfadUnter(basis, relativ)).existsSync()) {
        da.add(relativ);
      } else {
        fehlt.add(relativ);
      }
    } on ArgumentError {
      // Ein unbrauchbarer Pfad in der Datenbank – nicht unser Thema.
    }
  }
  return (da: da, fehlt: fehlt);
});
