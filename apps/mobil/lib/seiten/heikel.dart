import 'package:flutter/material.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/befehle/befehl.dart' show TrotzdemTeilen;

import '../bilder.dart' show ServerJpeg;
import '../l10n/app_localizations.dart';

/// Heikle Fotos vor dem Teilen (#727) – wie im Browser (web/app.js,
/// `frageHeikel`). Geprüft wird auf dem Server, wo Bildvektoren und
/// Textmodell liegen; das Telefon fragt nur und zeigt, was er nennt.

/// Was nach dem Hinweis geschieht.
enum Heikelwahl {
  /// Teilen, und bei diesen Fotos nicht wieder fragen.
  trotzdem,

  /// Ohne diese Fotos teilen.
  weglassen,
}

/// Die Fotos unter [fall] (`{ids}`, `{album}`, `{person}` oder
/// `{freigabe}`), bei denen vor dem Teilen gefragt wird – als Zeilen wie im
/// Raster. Leer, wenn der Server nicht prüfen kann (kein Textmodell, ältere
/// Fassung, keine Verbindung): Dann wird ohne Frage geteilt wie bisher.
Future<List<Map<String, Object?>>> heikleFotos(
  Serververbindung verbindung,
  Map<String, Object?> fall,
) async {
  try {
    final d = await verbindung.schicke('api/v1/heikel', fall);
    if (d['geprueft'] != true) return const [];
    return [
      for (final z in (d['aufnahmen'] as List? ?? const []))
        if (z is Map) z.cast<String, Object?>(),
    ];
  } on Object {
    return const [];
  }
}

/// „Trotzdem teilen“: Der Server merkt es sich je Foto (Befehl
/// `trotzdemTeilen`), und danach fragt bei ihnen keine App mehr.
Future<void> trotzdemTeilen(
  Serververbindung verbindung,
  List<String> ids, {
  DateTime? jetzt,
}) => verbindung.schicke(
  'api/v1/befehle',
  TrotzdemTeilen(ids, jetzt ?? DateTime.now()).alsJson(),
);

/// Zeigt [aufnahmen] als Liste und fragt; `null`, wenn abgebrochen. Mit
/// [text] statt des Satzes über Links – etwa für die Auswahl aus anderen
/// Apps (#761), wo die Datei hinausgeht.
Future<Heikelwahl?> frageHeikel(
  BuildContext context,
  Serververbindung verbindung,
  List<Map<String, Object?>> aufnahmen, {
  String? text,
}) => showDialog<Heikelwahl>(
  context: context,
  builder: (context) =>
      Heikeldialog(verbindung: verbindung, aufnahmen: aufnahmen, text: text),
);

class Heikeldialog extends StatelessWidget {
  const Heikeldialog({
    super.key,
    required this.verbindung,
    required this.aufnahmen,
    this.text,
  });

  final Serververbindung verbindung;
  final List<Map<String, Object?>> aufnahmen;

  /// Was über der Liste steht; ohne den Satz über Links.
  final String? text;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(t.heikelTitel),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text ?? t.heikelText(aufnahmen.length)),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.extent(
                shrinkWrap: true,
                maxCrossAxisExtent: 96,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                children: [
                  for (final z in aufnahmen)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image(
                        image: ServerJpeg(
                          verbindung,
                          '${z['id']}',
                          256,
                          stand: '${z['stand'] ?? ''}',
                        ),
                        fit: BoxFit.cover,
                        semanticLabel: '${z['name'] ?? ''}',
                        errorBuilder: (_, _, _) =>
                            ColoredBox(color: farben.surfaceContainerHighest),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              t.heikelHinweis,
              style: TextStyle(fontSize: 12, color: farben.onSurfaceVariant),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.abbrechen),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, Heikelwahl.weglassen),
          child: Text(t.heikelWeglassen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, Heikelwahl.trotzdem),
          child: Text(t.heikelTrotzdem),
        ),
      ],
    );
  }
}
