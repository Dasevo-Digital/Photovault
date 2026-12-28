import 'package:abgleich_ui/abgleichsuebersicht.dart';
import 'package:teilen_ui/geteilte_alben.dart';
import 'package:flutter/material.dart';
import 'package:kern/abgleich/konten.dart';
import 'package:kern/abgleich/rechenhilfe.dart';
import 'package:kern/abgleich/speicher.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:kern/auswertung/rechenhilfe.dart' show Rechenfaehigkeit;

import '../../l10n/app_localizations.dart';
import '../../services/groessentext.dart';
import '../../services/library_location.dart';
import '../../services/meldungsdienst.dart';
import '../../services/rechnerzustand.dart';
import '../../state/library_state.dart';
import '../../theme/app_spacing.dart';
import '../server_eigenes_konto_screen.dart';
import '../server_konten_screen.dart';
import '../server_verbinden_screen.dart';
import 'einstellungsstand.dart';
import 'gemeinsam.dart';
import 'server_sicherung.dart';

/// Die Verbindung zu einem Photo Vault Server (Issue #86, Stufe 2): wie
/// es steht, verbinden, trennen.
class ServerGruppe extends StatelessWidget {
  const ServerGruppe(this.stand, {super.key});

  final Einstellungsstand stand;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final library = stand.library;
    final v = library.verbindung;
    if (v == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(t.serverErklaerung),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            icon: const Icon(Icons.cloud_outlined),
            label: Text(t.serverVerbinden),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ServerVerbindenScreen(stand: stand),
              ),
            ),
          ),
        ],
      );
    }
    final z = library.abgleichszustand;
    final zustand = z == null
        ? null
        : z.schemaAnders
        ? (z.appZuAlt ? t.serverAppZuAlt : t.serverZuAlt)
        : z.serverOhneKonfliktpruefung
        ? t.serverZuAlt
        : z.abgemeldet
        ? t.serverAbgemeldet
        : z.ungeklaert
        ? t.serverVerbindet
        : !z.erreichbar
        ? t.serverOffline(z.ausstehend)
        : z.ausstehend > 0
        ? t.serverSendet(z.ausstehend)
        : t.serverAbgeglichen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            z?.erreichbar ?? false
                ? Icons.cloud_done_outlined
                : Icons.cloud_off_outlined,
          ),
          title: Text(t.serverVerbundenMit(v.server.host)),
          subtitle: Text(t.serverKontoGeraet(v.konto, v.geraet)),
        ),
        if (zustand != null) Text(zustand),
        // Nur, wenn der Server eine Heimadresse meldet (#699).
        if (library.imHeimnetz case final heim?)
          Text(heim ? t.serverImHeimnetz : t.serverVonAussen),
        if (library.serverspeicher
            case Serverspeicher(:final gesamt?, :final frei?) && final sp)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              sp.voll
                  ? t.serverSpeicherVoll
                  : t.serverSpeicherStand(
                      groessentext(frei),
                      groessentext(gesamt),
                    ),
              style: sp.knapp || sp.voll
                  ? TextStyle(color: Theme.of(context).colorScheme.error)
                  : null,
            ),
          ),
        // Die Grenze des eigenen Kontos (#698).
        if (library.serverspeicher?.konto
            case Kontobelegung(:final grenze?) && final k)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              k.voll
                  ? t.serverKontingentVoll(groessentext(grenze))
                  : t.serverKontingentStand(
                      groessentext(k.belegt),
                      groessentext(grenze),
                    ),
              style: k.knapp || k.voll
                  ? TextStyle(color: Theme.of(context).colorScheme.error)
                  : null,
            ),
          ),
        if (z != null && z.faelle > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            t.serverAbgelehnt(z.faelle),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (library.abgleich case final a?) ...[
          OutlinedButton.icon(
            icon: const Icon(Icons.sync_problem_outlined),
            label: Text(t.syncUebersicht),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Abgleichsuebersicht(abgleich: a),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.account_circle_outlined),
              label: Text(t.serverEigenesKonto),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ServerEigenesKontoScreen(
                    verbindung: a.verbindung,
                    nachDemLoeschen: () => _loese(stand, v, geloescht: true),
                  ),
                ),
              ),
            ),
          ),
          // Die ganze Bibliothek für ein anderes Konto (#293).
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.people_outline),
              label: Text(teilenTexte(context).bibliothekTeilen),
              onPressed: () => bibliothekTeilen(context, a.verbindung),
            ),
          ),
          // Gruppen von Konten, mit denen sich teilen lässt (#724).
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.groups_outlined),
              label: Text(teilenTexte(context).familiengruppen),
              onPressed: () => familiengruppenVerwalten(context, a.verbindung),
            ),
          ),
          // Wer Zugang verlangen darf, wenn einem etwas zustösst (#300).
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.key_outlined),
              label: Text(teilenTexte(context).nachlass),
              onPressed: () => nachlassVerwalten(context, a.verbindung),
            ),
          ),
          _KontenZugang(a.verbindung),
        ],
        if (library.serversicherung != null) ...[
          const Divider(height: AppSpacing.xl),
          ServerSicherungAbschnitt(library),
        ],
        const Divider(height: AppSpacing.xl),
        _Rechenhilfe(library),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          icon: const Icon(Icons.link_off_outlined),
          label: Text(t.serverTrennen),
          onPressed: () => _trenne(stand, v),
        ),
      ],
    );
  }
}

/// „Konten verwalten“ – nur für Verwalter; ob man einer ist, fragt der
/// Knopf einmal beim Server nach.
class _KontenZugang extends StatefulWidget {
  const _KontenZugang(this.verbindung);

  final Serververbindung verbindung;

  @override
  State<_KontenZugang> createState() => _KontenZugangState();
}

class _KontenZugangState extends State<_KontenZugang> {
  late final _verwaltung = Kontenverwaltung(widget.verbindung);
  late final Future<bool> _verwalter = _verwaltung.binVerwalter().catchError(
    (_) => false,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _verwalter,
    builder: (context, s) => s.data != true
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.manage_accounts_outlined),
              label: Text(AppTexte.of(context).serverKontenVerwalten),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ServerKontenScreen(verwaltung: _verwaltung),
                ),
              ),
            ),
          ),
  );
}

/// Für den Server mitrechnen (Issue #104).
class _Rechenhilfe extends StatelessWidget {
  const _Rechenhilfe(this.library);

  final LibraryState library;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final an = library.rechenhilfeAn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.memory_outlined),
          title: Text(t.serverRechenhilfe),
          subtitle: Text(t.serverRechenhilfeText),
          value: an,
          onChanged: (an) async {
            try {
              await library.setzeRechenhilfe(an);
            } catch (e) {
              if (context.mounted) melde.fehler(fehlertext(context, e));
            }
          },
        ),
        if (an) _Rechenzeitwahl(library),
        if (an)
          ValueListenableBuilder(
            valueListenable: library.rechenhilfestand,
            builder: (context, s, _) {
              final n = s?.geliefert ?? 0;
              final lage = library.auswertungen.rechenarten.isEmpty
                  ? t.serverRechenhilfeKeinModell
                  : switch (s?.lage) {
                      null || Rechenhilfelage.aus => null,
                      Rechenhilfelage.rechnet => t.serverRechenhilfeRechnet(n),
                      Rechenhilfelage.wartet => t.serverRechenhilfeWartet(n),
                      Rechenhilfelage.pausiert => switch (s?.pause) {
                        Rechenpause.akku => t.serverRechenhilfePausiertAkku,
                        Rechenpause.inBenutzung =>
                          t.serverRechenhilfePausiertBenutzt,
                        null => t.serverRechenhilfeWartet(n),
                      },
                      Rechenhilfelage.offline => t.serverRechenhilfeOffline,
                      Rechenhilfelage.serverZuAlt =>
                        t.serverRechenhilfeServerZuAlt,
                      Rechenhilfelage.abgemeldet => t.serverAbgemeldet,
                    };
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ?(lage == null ? null : Text(lage)),
                  if ((s?.ausgelassen ?? 0) > 0)
                    Text(t.serverRechenhilfeAusgelassen(s!.ausgelassen)),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// Wann die Rechenhilfe rechnen darf (#120): immer, nur am Netzteil (die
/// Vorgabe) oder am Netzteil und nur, wenn niemand den Rechner benutzt.
/// „Unbenutzt“ fehlt, wo sich der Leerlauf nicht messen lässt (Linux).
class _Rechenzeitwahl extends StatelessWidget {
  const _Rechenzeitwahl(this.library);

  final LibraryState library;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final jetzt = library.rechenzeit;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.power_outlined),
      title: Text(t.serverRechenzeit),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<Rechenzeit>(
              segments: [
                ButtonSegment(
                  value: Rechenzeit.immer,
                  label: Text(t.serverRechenzeitImmer),
                ),
                ButtonSegment(
                  value: Rechenzeit.amNetz,
                  label: Text(t.serverRechenzeitAmNetz),
                ),
                if (Rechnerzustand.leerlaufMessbar ||
                    jetzt == Rechenzeit.unbenutzt)
                  ButtonSegment(
                    value: Rechenzeit.unbenutzt,
                    label: Text(t.serverRechenzeitUnbenutzt),
                  ),
              ],
              selected: {jetzt},
              onSelectionChanged: (wahl) async {
                try {
                  await library.setzeRechenzeit(wahl.single);
                } catch (e) {
                  if (context.mounted) melde.fehler(fehlertext(context, e));
                }
              },
            ),
            const SizedBox(height: 6),
            Text(switch (jetzt) {
              Rechenzeit.immer => t.serverRechenzeitImmerText,
              Rechenzeit.amNetz => t.serverRechenzeitAmNetzText,
              Rechenzeit.unbenutzt => t.serverRechenzeitUnbenutztText,
            }),
          ],
        ),
      ),
    );
  }
}

/// Meldet dieses Gerät beim Server ab und macht aus der Kopie eine eigene
/// Bibliothek. Danach startet Photo Vault neu.
Future<void> _trenne(Einstellungsstand stand, Verbindungsdatei v) async {
  final context = stand.kontext;
  final t = AppTexte.of(context);
  final ja = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(t.serverTrennenTitel),
      content: Text(t.serverTrennenText),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(t.serverTrennenAktion),
        ),
      ],
    ),
  );
  if (ja != true || !context.mounted) return;
  await _loese(stand, v);
}

/// Löst diesen Rechner vom Server: Die Kopie wird zur eigenen Bibliothek,
/// danach startet Photo Vault neu. Nach „Konto löschen“ ([geloescht], #529)
/// gibt es nichts mehr abzumelden – der Server hat das Konto samt seinen
/// Geräten schon entfernt.
Future<void> _loese(
  Einstellungsstand stand,
  Verbindungsdatei v, {
  bool geloescht = false,
}) async {
  final t = AppTexte.of(stand.kontext);
  await verlegeBibliothek(
    stand,
    loadingText: t.serverTrennt,
    restartMessage: geloescht ? t.serverKontoGeloescht : t.serverGetrennt,
    errorPrefix: t.serverFehler,
    action: () async {
      await stand.library.beendeRechenhilfe();
      await stand.library.abgleich?.beende();
      // Abmelden, wenn der Server erreichbar ist – sonst bleibt das Token
      // dort gültig, bis jemand es abmeldet (Geräteliste, Kommandozeile).
      if (!geloescht) {
        final s = Serververbindung(v.server, v.token);
        try {
          await s.schicke('api/v1/abmelden', const {});
        } catch (_) {
          // Offline getrennt: die Verbindung hier löst sich trotzdem.
        } finally {
          s.schliesse();
        }
      }
      await Verbindungsdatei.loesche(await LibraryLocation.currentRoot());
      await stand.library.schliesseDatenbank();
    },
  );
}
