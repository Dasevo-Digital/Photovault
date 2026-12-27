import 'dart:convert';
import 'dart:io';

import 'package:kern/services/jahresrueckblick.dart';

/// Für jahresrueckblick_test.dart (#694): Die „Tage mit Fotos“ eines Jahres
/// [args.first], in dem an jedem Tag mittags fotografiert wurde – gezählt in
/// der Zeitzone dieses Prozesses (`TZ`). Dazu die Tage rund um die
/// Umstellungen auf Sommer- und Winterzeit in Europa, Nordamerika und auf
/// der Lord-Howe-Insel (halbe Stunde).
void main(List<String> args) {
  final jahr = int.parse(args.first);
  Jahresaufnahme foto(DateTime wann) => (
    id: '$wann',
    wann: wann,
    video: false,
    favorit: false,
    bewertung: 0,
    schaerfe: null,
    land: null,
    ort: null,
    datumGeraten: false,
    monatOffen: false,
    tagOffen: false,
  );
  int tage(Iterable<(int, int)> monatUndTag) => jahreszahlen([
    for (final (m, t) in monatUndTag) foto(DateTime(jahr, m, t, 12)),
  ]).tage;

  stdout.write(
    jsonEncode({
      'jahr': jahreszahlen([
        for (
          var d = DateTime(jahr, 1, 1, 12);
          d.year == jahr;
          d = DateTime(d.year, d.month, d.day + 1, 12)
        )
          foto(d),
      ]).tage,
      'europaFruehling': tage([(3, 28), (3, 29), (3, 30), (3, 31)]),
      'europaHerbst': tage([(10, 24), (10, 25), (10, 26)]),
      'amerikaFruehling': tage([(3, 7), (3, 8), (3, 9)]),
      'lordHowe': tage([(4, 4), (4, 5), (4, 6), (10, 3), (10, 4), (10, 5)]),
    }),
  );
}
