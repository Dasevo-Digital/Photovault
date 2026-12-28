import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kern/abgleich/papierkorb.dart';

import '../l10n/app_localizations.dart';
import '../sicherung/photo_manager_rolle.dart';
import '../sicherung/telefonloeschung.dart';
import '../sitzung.dart';

/// Was von einer Auswahl auch in der Fotomediathek dieses Telefons liegt.
typedef Telefonteil = ({Telefonloeschung loeschung, List<String> lokal});

/// Welche der Aufnahmen [ids] auch in der Fotomediathek dieses Telefons
/// liegen (#205) – `null`, wenn keine, ohne Sicherung oder ohne Zugriff.
Future<Telefonteil?> aufDemTelefon(Sitzung sitzung, List<String> ids) async {
  final d = sitzung.sicherung;
  if (d == null) return null;
  try {
    final l = d.loeschung(sitzung.db);
    final lokal = await l.zu(ids);
    return lokal.isEmpty ? null : (loeschung: l, lokal: lokal);
  } catch (_) {
    return null; // ohne Zugriff auf die Fotos oder ohne Telefon (Tests)
  }
}

/// Die Rückfrage vor dem Papierkorb. Liegt etwas davon auch auf dem
/// Telefon ([telefon]), steht darunter „Auch vom Telefon löschen“ – mit
/// der zuletzt getroffenen Wahl. `null` heisst abgebrochen, sonst ob auch
/// vom Telefon gelöscht werden soll.
Future<bool?> fragePapierkorb(
  BuildContext context, {
  required Sitzung sitzung,
  required String titel,
  required String text,
  required String knopf,
  Telefonteil? telefon,
}) async {
  final t = AppTexte.of(context);
  final d = sitzung.sicherung;
  var auchTelefon = telefon != null && (d?.einstellungen.vomTelefon ?? true);
  final hinweis = telefon == null
      ? null
      : loeschhinweis(t, await PhotoManagerRolle.loeschweise());
  if (!context.mounted) return null;
  final ja = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setze) => AlertDialog(
        title: Text(titel),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text),
            if (telefon != null) ...[
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: auchTelefon,
                onChanged: (an) => setze(() => auchTelefon = an ?? false),
                title: Text(t.loeschenAuchTelefon(telefon.lokal.length)),
                subtitle: Text(hinweis!),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(knopf),
          ),
        ],
      ),
    ),
  );
  if (ja != true) return null;
  if (telefon != null &&
      d != null &&
      d.einstellungen.vomTelefon != auchTelefon) {
    await d.setze(d.einstellungen.mit(vomTelefon: auchTelefon));
  }
  return auchTelefon;
}

/// Löscht [telefon] aus der Fotomediathek – das System fragt dabei selbst
/// noch einmal – und sagt, wie viele gingen.
Future<void> loescheVomTelefon(
  ScaffoldMessengerState bote,
  AppTexte t,
  Sitzung sitzung,
  Telefonteil telefon,
) async {
  final r = await vomGeraetLoeschen(
    bote,
    t,
    telefon.lokal,
    telefon.loeschung.loesche,
  );
  if (r == null) return;
  bote
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(mitRest(t, t.vomTelefonGeloescht(r.geloescht), r)),
      ),
    );
  unawaited(sitzung.sicherung?.zaehleUngesicherte());
}

/// Wie viele Aufnahmen unter Android 10 höchstens auf einmal vom Gerät
/// gehen (#729): Dort fragt das System bei jeder einzeln, und „Speicher
/// freigeben“ mit „Alle“ öffnete sonst Tausende Dialoge nacheinander.
const einzelnHoechstens = 20;

/// Was [vomGeraetLoeschen] geschafft hat: wie viele gingen und wie viele
/// unter Android 10 für das nächste Mal liegen blieben.
typedef Geraeteloeschung = ({int geloescht, int offen});

/// Löscht [ids] mit [loesche] vom Gerät (#729) – unter Android 10
/// höchstens [einzelnHoechstens] auf einmal ([weise]). Lehnt das System
/// ab, sagt unten eine Meldung Bescheid, und es kommt `null`.
///
/// **Warum.** Vorher lief das ohne Fang: Unter Android 7 bis 9 warf das
/// Plugin ohne Schreibrecht, die Suchmeldung von „Speicher freigeben“
/// verschwand, und sonst geschah nichts.
Future<Geraeteloeschung?> vomGeraetLoeschen(
  ScaffoldMessengerState bote,
  AppTexte t,
  List<String> ids,
  Future<int> Function(List<String> ids) loesche, {
  Future<Loeschweise> Function() weise = PhotoManagerRolle.loeschweise,
}) async {
  final teil =
      await weise() == Loeschweise.einzeln && ids.length > einzelnHoechstens
      ? ids.sublist(0, einzelnHoechstens)
      : ids;
  try {
    return (geloescht: await loesche(teil), offen: ids.length - teil.length);
  } on Object catch (f) {
    debugPrint('Vom Gerät löschen: $f');
    bote
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t.vomGeraetFehler)));
    return null;
  }
}

/// [text] und, wenn unter Android 10 etwas liegen blieb, wie viel.
String mitRest(AppTexte t, String text, Geraeteloeschung r) =>
    r.offen == 0 ? text : '$text ${t.vomGeraetRest(r.offen)}';

/// Was das System beim Löschen vom Gerät tut (#729) – der Satz unter jeder
/// Rückfrage dazu. Vorher hiess es unter Android immer, das Gerät frage
/// noch einmal; unter Android 7 bis 9 tut es das nicht, und einen
/// Papierkorb gibt es erst ab Android 11.
String loeschhinweis(AppTexte t, Loeschweise w) => switch (w) {
  Loeschweise.zuletztGeloescht => t.loeschenAuchTelefonHinweisIos,
  Loeschweise.papierkorb => t.loeschenAuchTelefonHinweis,
  Loeschweise.einzeln => t.loeschenAuchTelefonHinweisAndroid10(
    einzelnHoechstens,
  ),
  Loeschweise.sofort => t.loeschenAuchTelefonHinweisAndroidAlt,
};

/// Die Rückfrage vor dem endgültigen Löschen aus dem Papierkorb (#296).
Future<bool?> frageEndgueltig(BuildContext context, int anzahl) {
  final t = AppTexte.of(context);
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(t.bibEndgueltigTitel(anzahl)),
      content: Text(t.bibEndgueltigText),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(t.abbrechen),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: Text(t.bibEndgueltig),
        ),
      ],
    ),
  );
}

/// Löscht [ids] – ohne sie den ganzen Papierkorb – endgültig am Server
/// und sagt unten Bescheid, wenn es nicht ging. `true`, wenn es ging.
Future<bool> loescheEndgueltig(
  BuildContext context,
  Sitzung sitzung, [
  List<String>? ids,
]) async {
  final t = AppTexte.of(context);
  final bote = ScaffoldMessenger.of(context);
  try {
    await sitzung.endgueltigLoeschen(ids);
    return true;
  } on PapierkorbServerZuAlt {
    bote.showSnackBar(SnackBar(content: Text(t.bibEndgueltigServerZuAlt)));
  } catch (_) {
    bote.showSnackBar(SnackBar(content: Text(t.bibEndgueltigFehler)));
  }
  return false;
}
