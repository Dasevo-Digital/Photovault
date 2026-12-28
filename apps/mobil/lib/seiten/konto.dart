import 'dart:async';

import 'package:abgleich_ui/abgleichsuebersicht.dart';
import 'package:teilen_ui/geteilte_alben.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/abgleich/konten.dart';
import 'package:kern/abgleich/speicher.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/services/groessentext.dart';
import 'package:kern/unterstuetzen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../fehlertext.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import 'eigenes_konto.dart';
import 'konten.dart';
import 'sicherung.dart';
import 'freigaben.dart';

/// Womit das Telefon verbunden ist, wie der Abgleich steht – und abmelden.
class Konto extends StatelessWidget {
  const Konto({super.key, required this.sitzung});

  final Sitzung sitzung;

  Future<void> _abmelden(BuildContext context) async {
    final t = AppTexte.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.kontoAbmeldenTitel),
        content: Text(t.kontoAbmeldenText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.kontoAbmelden),
          ),
        ],
      ),
    );
    if (ja != true || !context.mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    await sitzung.abmelden();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return ListenableBuilder(
      listenable: sitzung,
      builder: (context, _) {
        final v = sitzung.verbindung;
        final z = sitzung.abgleichszustand;
        return Scaffold(
          appBar: AppBar(title: Text(t.kontoTitel)),
          body: ListView(
            children: [
              if (v != null) ...[
                ListTile(
                  leading: const Icon(Icons.dns_outlined),
                  title: Text(v.server.host),
                  subtitle: Text(t.kontoKontoGeraet(v.konto, v.geraet)),
                ),
                // Nur, wenn der Server eine Heimadresse meldet (#699).
                if (sitzung.imHeimnetz case final heim?)
                  ListTile(
                    leading: Icon(
                      heim ? Icons.home_outlined : Icons.public_outlined,
                    ),
                    title: Text(heim ? t.kontoImHeimnetz : t.kontoVonAussen),
                  ),
                ListTile(
                  leading: Icon(
                    z?.erreichbar ?? false
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                  ),
                  title: Text(
                    z == null || z.ungeklaert
                        ? t.kontoVerbindet
                        : z.schemaAnders
                        ? (z.appZuAlt ? t.appZuAlt : t.serverZuAlt)
                        : z.serverOhneKonfliktpruefung
                        ? t.serverZuAlt
                        : z.abgemeldet
                        ? t.abgemeldetHinweis
                        : !z.erreichbar
                        ? t.offline(z.ausstehend)
                        : z.ausstehend > 0
                        ? t.kontoSendet(z.ausstehend)
                        : t.kontoAbgeglichen,
                  ),
                ),
                if (sitzung.serverspeicher
                    case Serverspeicher(:final gesamt?, :final frei?) &&
                        final sp)
                  ListTile(
                    leading: Icon(
                      Icons.storage_outlined,
                      color: sp.knapp || sp.voll
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
                    title: Text(
                      sp.voll
                          ? t.speicherVoll
                          : t.speicherStand(
                              groessentext(frei),
                              groessentext(gesamt),
                            ),
                    ),
                  ),
                // Die Grenze des eigenen Kontos (#698).
                if (sitzung.serverspeicher?.konto case final k?
                    when k.grenze != null)
                  ListTile(
                    leading: Icon(
                      Icons.pie_chart_outline,
                      color: k.knapp || k.voll
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
                    title: Text(
                      k.voll
                          ? t.kontingentVoll(groessentext(k.grenze!))
                          : t.kontingentStand(
                              groessentext(k.belegt),
                              groessentext(k.grenze!),
                            ),
                    ),
                  ),
              ],
              if (sitzung.serversicherung case final sv? when sv.stufe != 'aus')
                ListTile(
                  leading: Icon(
                    Icons.backup_outlined,
                    color: sv.warnt
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
                  title: Text(
                    sv.warnt
                        ? t.serverSicherungWarnung
                        : sv.letzterErfolg != null
                        ? t.serverSicherungStand(
                            DateFormat.yMd(
                              Localizations.localeOf(context).toString(),
                            ).add_Hm().format(sv.letzterErfolg!),
                          )
                        : t.serverSicherungOffen,
                  ),
                ),
              if (sitzung.abgleich != null) _Zwischenspeicherzeile(sitzung),
              if (sitzung.abgleich != null) Miniaturenzeile(sitzung),
              if (sitzung.sicherung case final d?)
                ListenableBuilder(
                  listenable: d,
                  builder: (context, _) => ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: Text(t.sicherungTitel),
                    subtitle: Text(sicherungKurz(t, d)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            Sicherungsseite(dienst: d, db: sitzung.db),
                      ),
                    ),
                  ),
                ),
              if (sitzung.abgleich case final a?) ...[
                ListTile(
                  leading: const Icon(Icons.sync_problem_outlined),
                  title: Text(t.syncUebersicht),
                  subtitle: z == null
                      ? null
                      : Text('${z.ausstehend} / ${z.faelle}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Abgleichsuebersicht(abgleich: a),
                    ),
                  ),
                ),
                EigenesKonto(
                  verbindung: a.verbindung,
                  abmelden: () => _abmelden(context),
                  // Der Abgleich fragt gleich nach und zeigt die Abmeldung
                  // wie nach jedem anderen 401 (#530).
                  abgemeldet: a.jetzt,
                ),
                GeteilteLinks(verbindung: a.verbindung),
                // Die ganze Bibliothek für ein anderes Konto (#293).
                ListTile(
                  leading: const Icon(Icons.people_outline),
                  title: Text(teilenTexte(context).bibliothekTeilen),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => bibliothekTeilen(context, a.verbindung),
                ),
                // Gruppen von Konten, mit denen sich teilen lässt (#724).
                ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: Text(teilenTexte(context).familiengruppen),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => familiengruppenVerwalten(context, a.verbindung),
                ),
                // Wer Zugang verlangen darf, wenn einem etwas zustösst (#300).
                ListTile(
                  leading: const Icon(Icons.key_outlined),
                  title: Text(teilenTexte(context).nachlass),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => nachlassVerwalten(context, a.verbindung),
                ),
                _KontenZugang(sitzung, a.verbindung),
              ],
              FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (context, s) => ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(t.kontoFassung),
                  subtitle: Text(
                    t.kontoFassungText(
                      s.data == null
                          ? '…'
                          : '${s.data!.version} (${s.data!.buildNumber})',
                      sitzung.serverfassung ?? '…',
                    ),
                  ),
                ),
              ),
              if (!fuerAppStore)
                ListTile(
                  leading: const Icon(Icons.coffee_outlined),
                  title: Text(t.kontoUnterstuetzen),
                  subtitle: Text(t.kontoUnterstuetzenText),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => launchUrl(
                    Uri.parse(unterstuetzenAdresse),
                    mode: LaunchMode.externalApplication,
                  ).then((_) {}, onError: (_) {}),
                ),
              // Pflicht im App Store, aber für alle Fassungen (#507).
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(t.kontoDatenschutz),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => launchUrl(
                  Uri.parse(datenschutzAdresse),
                  mode: LaunchMode.externalApplication,
                ).then((_) {}, onError: (_) {}),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(t.kontoLizenzen),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final info = await PackageInfo.fromPlatform();
                  if (!context.mounted) return;
                  showLicensePage(
                    context: context,
                    applicationName: 'Photo Vault',
                    applicationVersion: info.version,
                  );
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(t.kontoAbmelden),
                subtitle: Text(t.kontoAbmeldenHinweis),
                onTap: () => _abmelden(context),
              ),
              if (sitzung.abgleich case final a?)
                ListTile(
                  leading: Icon(
                    Icons.person_remove_outlined,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    t.kontoLoeschen,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  subtitle: Text(t.kontoLoeschenHinweis),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (seite) => KontoLoeschen(
                        verbindung: a.verbindung,
                        abgemeldet: a.jetzt,
                        nachDemLoeschen: () async {
                          if (!seite.mounted) return;
                          Navigator.of(seite).popUntil((r) => r.isFirst);
                          await sitzung.abmelden();
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Was Verwalter am Server tun – wie die Verwaltung im Browser: Konten
/// verwalten, die Auswertung anstossen, die Sicherung jetzt laufen lassen.
/// Ob man Verwalter ist, fragt die Zeile einmal beim Server nach.
class _KontenZugang extends StatefulWidget {
  const _KontenZugang(this.sitzung, this.verbindung);

  final Sitzung sitzung;
  final Serververbindung verbindung;

  @override
  State<_KontenZugang> createState() => _KontenZugangState();
}

class _KontenZugangState extends State<_KontenZugang> {
  late final _verwaltung = Kontenverwaltung(widget.verbindung);
  late final Future<bool> _verwalter = _verwaltung.binVerwalter().catchError(
    (_) => false,
  );

  Map<String, Object?>? _auswertung;

  /// Wie oft die Zeilen nach dem Anstossen nachsehen.
  static const _nachsehen = Duration(seconds: 3);

  Timer? _auswertungUhr;
  Timer? _sicherungUhr;

  /// Lädt den Stand der Auswertung. Läuft sie, sieht die Zeile wieder nach,
  /// bis sie fertig ist; [mindestens] so oft auch dann, wenn sie noch nicht
  /// läuft – gleich nach dem Anstossen hat der Server oft noch keinen
  /// Stand. Vorher kam er genau einmal, direkt nach dem POST, und die
  /// Zeile blieb bei „Auswertung: nichts offen“.
  Future<void> _ladeAuswertung({int mindestens = 0}) async {
    try {
      final a = await widget.verbindung.hole('api/v1/auswertung');
      if (!mounted) return;
      setState(() => _auswertung = a);
      if (a['laeuft'] == true || mindestens > 0) {
        _auswertungUhr?.cancel();
        _auswertungUhr = Timer(
          _nachsehen,
          () => _ladeAuswertung(mindestens: mindestens - 1),
        );
      }
    } catch (_) {
      // Ohne Modelle gibt es keine Auswertung – dann bleibt die Zeile weg.
    }
  }

  /// Nach „Jetzt sichern“: den Stand der Server-Sicherung nachsehen, bis
  /// der Lauf vorbei ist. Sonst stand oben der alte Zeitpunkt, bis die
  /// Sitzung nach einer Viertelstunde wieder fragte.
  Future<void> _ladeSicherung(DateTime? vorher, [int runde = 0]) async {
    await widget.sitzung.pruefeServersicherung();
    if (!mounted) return;
    final s = widget.sitzung.serversicherung;
    final vorbei = s == null || (!s.laeuft && s.ende != vorher);
    // Höchstens eine Viertelstunde, dann übernimmt die Sitzung.
    if (vorbei || _nachsehen * runde > const Duration(minutes: 15)) return;
    _sicherungUhr?.cancel();
    _sicherungUhr = Timer(_nachsehen, () => _ladeSicherung(vorher, runde + 1));
  }

  @override
  void initState() {
    super.initState();
    _verwalter.then((ja) {
      if (ja) _ladeAuswertung();
    });
  }

  @override
  void dispose() {
    _auswertungUhr?.cancel();
    _sicherungUhr?.cancel();
    super.dispose();
  }

  Future<void> _poste(String pfad, Future<void> Function() danach) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    try {
      await widget.verbindung.schicke(pfad, const <String, Object?>{});
    } catch (x) {
      bote.showSnackBar(SnackBar(content: Text(fehlertext(t, x))));
      return;
    }
    await danach();
  }

  String _auswertungText(AppTexte t) {
    final a = _auswertung!;
    final stand = (a['stand'] as Map?)?.cast<String, Object?>();
    if (a['laeuft'] != true) return t.verwAuswertungRuht;
    if (stand == null) return t.verwAuswertungStartet;
    int zahl(String k) => (stand[k] as num?)?.toInt() ?? 0;
    return t.verwAuswertungLaeuft(
      '${stand['stufe']}',
      zahl('stufeNummer'),
      zahl('stufenGesamt'),
      zahl('erledigt'),
      zahl('gesamt'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sicherung = widget.sitzung.serversicherung;
    return FutureBuilder<bool>(
      future: _verwalter,
      builder: (context, s) => s.data != true
          ? const SizedBox.shrink()
          : Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined),
                  title: Text(t.kontenVerwalten),
                  subtitle: Text(t.kontenVerwaltenHinweis),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Konten(verwaltung: _verwaltung),
                    ),
                  ),
                ),
                if (_auswertung != null)
                  ListTile(
                    leading: const Icon(Icons.auto_awesome_outlined),
                    title: Text(_auswertungText(t)),
                    trailing: TextButton(
                      onPressed: () => _poste(
                        'api/v1/auswertung',
                        () => _ladeAuswertung(mindestens: 3),
                      ),
                      child: Text(t.verwAnstossen),
                    ),
                  ),
                if (sicherung != null &&
                    sicherung.stufe != 'aus' &&
                    sicherung.stufe != 'nichtEingerichtet')
                  ListTile(
                    leading: const Icon(Icons.backup_table_outlined),
                    title: Text(t.verwJetztSichern),
                    onTap: () {
                      final vorher = widget.sitzung.serversicherung?.ende;
                      _poste(
                        'api/v1/sicherung/jetzt',
                        () => _ladeSicherung(vorher),
                      );
                    },
                  ),
              ],
            ),
    );
  }
}

/// Wie viel Platz die vom Server geholten Vorschauen und Originale auf
/// dem Telefon belegen – mit Grenze zum Wählen und einem Knopf zum Leeren
/// (Issue #131).
class _Zwischenspeicherzeile extends StatefulWidget {
  const _Zwischenspeicherzeile(this.sitzung);

  final Sitzung sitzung;

  @override
  State<_Zwischenspeicherzeile> createState() => _ZwischenspeicherzeileState();
}

class _ZwischenspeicherzeileState extends State<_Zwischenspeicherzeile> {
  late Future<int> _groesse = widget.sitzung.zwischenspeicher.groesse();

  static const _stufenMb = [512, 1024, 2048, 5120, 0];

  void _neuMessen() =>
      // Mit Block: Ein Pfeil gäbe die Zukunft an setState zurück.
      setState(() {
        _groesse = widget.sitzung.zwischenspeicher.groesse();
      });

  Future<void> _leeren() async {
    await widget.sitzung.leereZwischenspeicher();
    if (mounted) _neuMessen();
  }

  Future<void> _grenze() async {
    final t = AppTexte.of(context);
    final jetzt = widget.sitzung.zwischenspeicherGrenzeMb;
    final mb = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(t.kontoZwischenspeicherGrenze),
        children: [
          RadioGroup<int>(
            groupValue: jetzt,
            onChanged: (w) => Navigator.pop(context, w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final s in _stufenMb)
                  RadioListTile<int>(
                    value: s,
                    title: Text(
                      s == 0
                          ? t.kontoZwischenspeicherOhneGrenze
                          : groessentext(s << 20),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (mb == null || mb == jetzt) return;
    await widget.sitzung.setzeZwischenspeicherGrenze(mb);
    if (mounted) _neuMessen();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final mb = widget.sitzung.zwischenspeicherGrenzeMb;
    return FutureBuilder<int>(
      future: _groesse,
      builder: (context, s) {
        final belegt = s.data == null ? '…' : groessentext(s.data!);
        return ListTile(
          leading: const Icon(Icons.sd_storage_outlined),
          title: Text(t.kontoZwischenspeicher),
          subtitle: Text(
            mb == 0
                ? t.kontoZwischenspeicherOhneGrenzeStand(belegt)
                : t.kontoZwischenspeicherStand(belegt, groessentext(mb << 20)),
          ),
          trailing: TextButton(
            onPressed: _leeren,
            child: Text(t.kontoZwischenspeicherLeeren),
          ),
          onTap: _grenze,
        );
      },
    );
  }
}

/// Der Vorrat der Miniaturen (#539): an oder aus, wie viel er belegt, und
/// – wenn aus – ein Knopf, der das Geladene entfernt.
class Miniaturenzeile extends StatefulWidget {
  const Miniaturenzeile(this.sitzung, {super.key});

  final Sitzung sitzung;

  @override
  State<Miniaturenzeile> createState() => _MiniaturenzeileState();
}

class _MiniaturenzeileState extends State<Miniaturenzeile> {
  late Future<int> _groesse = widget.sitzung.miniaturengroesse();

  void _neuMessen() => setState(() {
    _groesse = widget.sitzung.miniaturengroesse();
  });

  Future<void> _schalte(bool an) async {
    await widget.sitzung.setzeMiniaturenOffline(an);
    if (mounted) _neuMessen();
  }

  Future<void> _entfernen() async {
    await widget.sitzung.entferneMiniaturen();
    if (mounted) _neuMessen();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sitzung = widget.sitzung;
    final an = sitzung.miniaturenOffline;
    final vorrat = sitzung.miniaturenvorrat;
    return FutureBuilder<int>(
      future: _groesse,
      builder: (context, s) {
        final belegt = s.data == null ? '…' : groessentext(s.data!);
        final stand = switch (vorrat?.gesamt) {
          _ when !an => t.kontoMiniaturenAus(belegt),
          final gesamt? when gesamt > 0 => t.kontoMiniaturenStand(
            belegt,
            vorrat!.vorhanden,
            gesamt,
          ),
          _ => t.kontoMiniaturenAn(belegt),
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.photo_library_outlined),
              title: Text(t.kontoMiniaturen),
              subtitle: Text(stand),
              value: an,
              onChanged: _schalte,
            ),
            if (!an && (s.data ?? 0) > 0)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: TextButton(
                    onPressed: _entfernen,
                    child: Text(t.kontoMiniaturenEntfernen),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
