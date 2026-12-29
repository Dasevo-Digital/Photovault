import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/db/database.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../benachrichtigungen.dart';
import '../fehlertext.dart';
import '../l10n/app_localizations.dart';
import '../sicherung/dienst.dart';
import '../sicherung/freigabe.dart';
import '../sicherung/lauf.dart' show Fortschritt;
import '../sicherung/photo_manager_rolle.dart';
import '../sicherung/sofort.dart';
import '../sicherung/tempo.dart';
import 'freigabeblatt.dart';
import 'loeschen.dart' show loeschhinweis, mitRest, vomGeraetLoeschen;

/// Kamerarolle sichern: ein- und ausschalten, sehen, wie weit es ist, und
/// was mitgeht.
class Sicherungsseite extends StatelessWidget {
  const Sicherungsseite({super.key, required this.dienst, this.db});

  final Sicherungsdienst dienst;

  /// Die Kopie der Bibliothek – für „Speicher freigeben“; ohne sie fehlt
  /// der Punkt.
  final AppDatabase? db;

  Future<void> _freigeben(BuildContext context, AppDatabase db) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    bote.showSnackBar(SnackBar(content: Text(t.sicherungFreigebenSucht)));
    final f = dienst.freigabe(db);
    final List<Freigabekandidat> kandidaten;
    try {
      kandidaten = await f.kandidatenMitAngaben();
    } on Exception catch (fehler) {
      // Ohne Bestätigung des Servers bleibt alles auf dem Telefon (#425).
      bote
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              t.sicherungFreigebenUngeprueft(fehlertext(t, fehler)),
            ),
          ),
        );
      return;
    }
    bote.hideCurrentSnackBar();
    if (!context.mounted) return;
    if (kandidaten.isEmpty) {
      bote.showSnackBar(SnackBar(content: Text(t.sicherungFreigebenNichts)));
      return;
    }
    final weise = await PhotoManagerRolle.loeschweise();
    if (!context.mounted) return;
    // Was davon gehen soll: älter als …, Favoriten und Alben behalten (#697).
    final ids = await waehleFreigabe(context, f, kandidaten, weise: weise);
    if (ids == null || ids.isEmpty) return;
    // Lehnt das System ab, sagt es eine Meldung (#729).
    final r = await vomGeraetLoeschen(
      bote,
      t,
      ids,
      f.gib,
      weise: () async => weise,
    );
    if (r == null) return;
    bote.showSnackBar(
      SnackBar(
        content: Text(mitRest(t, t.sicherungFreigegeben(r.geloescht), r)),
      ),
    );
  }

  /// Was in Photo Vault im Papierkorb liegt, auch vom Telefon löschen –
  /// für Fotos, die auf einem anderen Gerät gelöscht wurden (#205).
  Future<void> _papierkorbVomTelefon(
    BuildContext context,
    AppDatabase db,
  ) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final l = dienst.loeschung(db);
    final ids = await l.ausDemPapierkorb();
    final weise = await PhotoManagerRolle.loeschweise();
    if (!context.mounted) return;
    if (ids.isEmpty) {
      bote.showSnackBar(
        SnackBar(content: Text(t.sicherungPapierkorbTelefonNichts)),
      );
      return;
    }
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.sicherungFreigebenTitel(ids.length)),
        content: Text(
          '${t.sicherungPapierkorbTelefonText} ${loeschhinweis(t, weise)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.sicherungFreigebenLoeschen),
          ),
        ],
      ),
    );
    if (ja != true) return;
    final r = await vomGeraetLoeschen(
      bote,
      t,
      ids,
      l.loesche,
      weise: () async => weise,
    );
    if (r == null) return;
    bote.showSnackBar(
      SnackBar(
        content: Text(mitRest(t, t.vomTelefonGeloescht(r.geloescht), r)),
      ),
    );
  }

  Future<void> _einschalten(BuildContext context, bool an) async {
    if (!an) return dienst.schalteAus();
    await dienst.schalteEin();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return ListenableBuilder(
      listenable: dienst,
      builder: (context, _) {
        final e = dienst.einstellungen;
        return Scaffold(
          appBar: AppBar(title: Text(t.sicherungTitel)),
          body: ListView(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.backup_outlined),
                title: Text(t.sicherungAn),
                subtitle: Text(t.sicherungAnHinweis),
                value: e.an,
                onChanged: (an) => _einschalten(context, an),
              ),
              ..._zugriff(t),
              // Abgelehnt (#731): Die Sicherung läuft, nur ihr Stand
              // erscheint ausserhalb der App nirgends.
              if (e.an &&
                  defaultTargetPlatform == TargetPlatform.android &&
                  !dienst.benachrichtigungen)
                ListTile(
                  leading: const Icon(Icons.notifications_off_outlined),
                  title: Text(t.sicherungOhneBenachrichtigung),
                  subtitle: Text(t.sicherungOhneBenachrichtigungHinweis),
                  trailing: TextButton(
                    onPressed: oeffneBenachrichtigungseinstellungen,
                    child: Text(t.sicherungEinstellungenOeffnen),
                  ),
                ),
              if (dienst.abgemeldet)
                ListTile(
                  leading: const Icon(Icons.error_outline),
                  title: Text(t.abgemeldetHinweis),
                ),
              if (e.an) ..._stand(context, t),
              if (e.an && db != null)
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: Text(t.sicherungFreigeben),
                  // Steht der Abgleich still, lässt sich nicht prüfen, was
                  // auf dem Server noch liegt (#425).
                  enabled: dienst.freigabeMoeglich,
                  subtitle: Text(
                    !dienst.freigabeMoeglich
                        ? t.sicherungFreigebenGesperrt
                        // Mit iCloud-Fotos geht es auch dort und auf den
                        // anderen Geräten (#730).
                        : Platform.isIOS
                        ? t.sicherungFreigebenHinweisIos
                        : t.sicherungFreigebenHinweis,
                  ),
                  onTap: () => _freigeben(context, db!),
                ),
              if (e.an && db != null)
                ListTile(
                  leading: const Icon(Icons.auto_delete_outlined),
                  title: Text(t.sicherungPapierkorbTelefon),
                  subtitle: Text(t.sicherungPapierkorbTelefonHinweis),
                  onTap: () => _papierkorbVomTelefon(context, db!),
                ),
              if (e.an)
                SwitchListTile(
                  secondary: const Icon(Icons.phonelink_erase_outlined),
                  title: Text(t.sicherungVomTelefon),
                  subtitle: Text(t.sicherungVomTelefonHinweis),
                  value: e.vomTelefon,
                  onChanged: (v) => dienst.setze(e.mit(vomTelefon: v)),
                ),
              const Divider(),
              SwitchListTile(
                secondary: const Icon(Icons.videocam_outlined),
                title: Text(t.sicherungVideos),
                value: e.videos,
                onChanged: (v) => dienst.setze(e.mit(videos: v)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.wifi),
                title: Text(t.sicherungNurWlan),
                value: e.nurWlan,
                onChanged: (v) => dienst.setze(e.mit(nurWlan: v)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.battery_charging_full),
                title: Text(t.sicherungNurBeimLaden),
                value: e.nurBeimLaden,
                onChanged: (v) => dienst.setze(e.mit(nurBeimLaden: v)),
              ),
              if (Platform.isIOS)
                ListTile(
                  leading: const Icon(Icons.visibility_off_outlined),
                  subtitle: Text(t.sicherungAusgeblendeteHinweis),
                ),
              ListTile(
                leading: const Icon(Icons.photo_album_outlined),
                title: Text(t.sicherungAlben),
                subtitle: Text(
                  e.alben.isEmpty
                      ? t.sicherungAlleFotos
                      : t.sicherungAlbenAnzahl(e.alben.length),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _Albenwahl(dienst: dienst),
                  ),
                ),
              ),
              // Favoriten und Alben des Telefons übernehmen (#542).
              SwitchListTile(
                secondary: const Icon(Icons.favorite_border),
                title: Text(t.sicherungFavoritenUebernehmen),
                subtitle: Text(t.sicherungFavoritenUebernehmenHinweis),
                value: e.favoritenUebernehmen,
                onChanged: (v) => dienst.setze(e.mit(favoritenUebernehmen: v)),
              ),
              ListTile(
                leading: const Icon(Icons.collections_bookmark_outlined),
                title: Text(t.sicherungAlbenUebernehmen),
                subtitle: Text(
                  e.albenUebernehmen.isEmpty
                      ? t.sicherungAlbenUebernehmenKeine
                      : t.sicherungAlbenUebernehmenAnzahl(
                          e.albenUebernehmen.length,
                        ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        _Albenwahl(dienst: dienst, uebernahme: true),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Text(
                  Platform.isIOS
                      ? t.sicherungHinweisIos
                      : t.sicherungHinweisAndroid,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _zugriff(AppTexte t) => switch (dienst.zugriff) {
    Zugriff.verweigert => [
      ListTile(
        leading: const Icon(Icons.no_photography_outlined),
        title: Text(t.sicherungKeinZugriff),
        subtitle: Text(t.sicherungKeinZugriffHinweis),
        trailing: TextButton(
          onPressed: dienst.oeffneEinstellungen,
          child: Text(t.sicherungEinstellungenOeffnen),
        ),
      ),
    ],
    Zugriff.teilweise => [
      ListTile(
        leading: const Icon(Icons.photo_library_outlined),
        title: Text(t.sicherungTeilweise),
        subtitle: Text(t.sicherungTeilweiseHinweis),
        trailing: TextButton(
          onPressed: dienst.auswahlAendern,
          child: Text(t.sicherungAuswahlAendern),
        ),
      ),
    ],
    _ => const [],
  };

  String _sofortText(AppTexte t, String sprache) {
    final b = dienst.sofortbericht;
    return switch (dienst.sofort) {
      Sofortstand.beimLaden => t.sicherungSofortBeimLaden,
      Sofortstand.zugriff => t.sicherungSofortZugriff,
      Sofortstand.system => t.sicherungSofortSystem,
      Sofortstand.server => t.sicherungSofortServer,
      Sofortstand.fehler => t.sicherungSofortFehler,
      _ when Platform.isAndroid && !dienst.akkuAusgenommen =>
        t.sicherungSofortAndroidGedrosselt,
      _ when Platform.isAndroid => t.sicherungSofortAndroid,
      _ when b == null => t.sicherungSofortNochNie,
      _ => t.sicherungSofortZuletzt(
        DateFormat.yMd(sprache).add_Hm().format(b.zeit),
        b.gesichert,
      ),
    };
  }

  /// „Lädt IMG_0001.MOV hoch · 2,4 MB/s · noch 3 min“ (#710).
  static String _laedtText(
    AppTexte t,
    Fortschritt f,
    String datei,
    String sprache,
  ) {
    final tempo = f.tempo, rest = f.rest;
    return [
      t.sicherungLaedt(datei),
      if (tempo != null) tempoText(tempo, sprache),
      if (rest != null) t.sicherungRest(dauerText(rest)),
    ].join(' · ');
  }

  List<Widget> _stand(BuildContext context, AppTexte t) {
    final f = dienst.fortschritt;
    final b = dienst.letzterLauf;
    final gesamt = f?.gesamt ?? b?.gesamt;
    final sicher =
        f?.sicher ?? (b == null ? null : b.gesamt - b.offen - b.fehlgeschlagen);
    final probleme = dienst.fehlgeschlagen.length + dienst.abgelehnt;
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final warte = switch (dienst.wartegrund) {
      Wartegrund.wlan => t.sicherungWartetWlan,
      Wartegrund.netz => t.sicherungWartetNetz,
      Wartegrund.hintergrund => t.sicherungImHintergrund,
      Wartegrund.serverVoll => t.sicherungServerVoll,
      Wartegrund.kontingentVoll => t.sicherungKontingentVoll,
      Wartegrund.server => t.sicherungServerWeg,
      null => null,
    };
    final fehler = dienst.fehler;
    final datei = f?.datei;
    final anteil = f?.anteil;
    return [
      ListTile(
        // Wie weit die Datei ist, die gerade hochgeht (#710); der Balken
        // darunter zeigt immer den Gesamtstand.
        leading: dienst.laeuft
            ? Dateikreis(
                anteil: anteil,
                semantik: datei == null || anteil == null
                    ? null
                    : t.sicherungDateiHochgeladen(
                        datei,
                        NumberFormat.percentPattern(sprache).format(anteil),
                      ),
              )
            : Icon(
                gesamt != null && sicher == gesamt
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_upload_outlined,
              ),
        title: Text(
          gesamt == null
              ? t.sicherungNochNicht
              : t.sicherungStand(sicher ?? 0, gesamt),
        ),
        subtitle: Text(
          f != null && datei != null
              ? _laedtText(t, f, datei, sprache)
              : warte ??
                    (b == null
                        ? t.sicherungNochNicht
                        : t.sicherungZuletzt(
                            DateFormat.yMd(sprache).add_Hm().format(b.ende),
                          )),
        ),
      ),
      if (gesamt != null && gesamt > 0)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LinearProgressIndicator(value: (sicher ?? 0) / gesamt),
        ),
      // Wer bei der ersten grossen Sicherung zusieht, legt das Telefon oft
      // hin; nach der automatischen Sperre hielt iOS sie an (#707).
      if (dienst.laeuft && gesamt != null && (sicher ?? 0) < gesamt)
        DisplayAn(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              t.sicherungDisplayAn,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
      if (dienst.sofort != Sofortstand.aus)
        ListTile(
          leading: const Icon(Icons.bolt_outlined),
          title: Text(t.sicherungSofort),
          subtitle: Text(_sofortText(t, sprache)),
          trailing: dienst.akkuAusgenommen
              ? null
              : TextButton(
                  onPressed: dienst.nimmVomAkkuAus,
                  child: Text(t.sicherungSofortAkku),
                ),
        ),
      // Die Abmeldung steht schon oben, auch bei ausgeschalteter Sicherung.
      if (fehler != null && !dienst.abgemeldet)
        ListTile(
          leading: const Icon(Icons.error_outline),
          title: Text(t.sicherungFehler),
        ),
      if (probleme > 0)
        ListTile(
          leading: const Icon(Icons.warning_amber_outlined),
          title: Text(t.sicherungProbleme(probleme)),
          subtitle: switch ((
            dienst.fehlgeschlagen.values,
            dienst.abgelehntGruende.values,
          )) {
            (final f, _) when f.isNotEmpty => Text(f.first),
            (_, final g) when g.isNotEmpty => Text(g.first),
            _ => null,
          },
          trailing: TextButton(
            onPressed: dienst.versucheFehlerErneut,
            child: Text(t.sicherungErneut),
          ),
        ),
      // Gesichert sind sie, aber nur als Clip in Echtzeit (#752).
      if (dienst.zeitlupenOhneFassung case final n when n > 0)
        ListTile(
          leading: const Icon(Icons.slow_motion_video),
          title: Text(t.sicherungZeitlupenOhneFassung(n)),
          subtitle: Text(t.sicherungZeitlupenHinweis),
          trailing: TextButton(
            onPressed: dienst.laeuft ? null : dienst.versucheZeitlupenErneut,
            child: Text(t.sicherungErneut),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: FilledButton.tonalIcon(
          icon: const Icon(Icons.sync),
          label: Text(t.sicherungJetzt),
          onPressed: dienst.laeuft
              ? null
              : () => jetztSichern(context, dienst, db: db),
        ),
      ),
    ];
  }
}

/// Hält das Display wach, solange [child] zu sehen ist (#707).
class DisplayAn extends StatefulWidget {
  const DisplayAn({super.key, required this.child});

  final Widget child;

  /// Schaltet das Wachhalten; in Tests ersetzbar.
  @visibleForTesting
  static Future<void> Function(bool an) schalte = (an) =>
      WakelockPlus.toggle(enable: an);

  @override
  State<DisplayAn> createState() => _DisplayAnState();
}

class _DisplayAnState extends State<DisplayAn> {
  void _schalte(bool an) =>
      unawaited(DisplayAn.schalte(an).catchError((Object _) {}));

  @override
  void initState() {
    super.initState();
    _schalte(true);
  }

  @override
  void dispose() {
    _schalte(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Wie weit die Datei ist, die gerade hochgeht (#710): ein Kreis, der sich
/// im Uhrzeigersinn füllt. Ohne [anteil] (beim Bereitstellen, beim Rechnen
/// der Prüfsummen) dreht sich der Kreis wie bisher.
class Dateikreis extends StatelessWidget {
  const Dateikreis({super.key, this.anteil, this.semantik});

  /// 0 bis 1.
  final double? anteil;

  /// Was ein Bildschirmleser sagt, etwa „IMG_0001.MOV: 42 % hochgeladen“.
  final String? semantik;

  @override
  Widget build(BuildContext context) {
    final a = anteil;
    if (a == null) {
      return const SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      );
    }
    return Semantics(
      label: semantik,
      child: SizedBox.square(
        dimension: 24,
        child: CustomPaint(
          painter: _Kreisfuellung(a, Theme.of(context).colorScheme.primary),
        ),
      ),
    );
  }
}

class _Kreisfuellung extends CustomPainter {
  _Kreisfuellung(this.anteil, this.farbe);

  final double anteil;
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) {
    const rand = 2.0;
    final kreis = (Offset.zero & size).deflate(rand / 2);
    canvas
      ..drawOval(kreis, Paint()..color = farbe.withValues(alpha: 0.15))
      ..drawArc(
        kreis,
        -math.pi / 2,
        2 * math.pi * anteil.clamp(0.0, 1.0),
        true,
        Paint()..color = farbe,
      )
      ..drawOval(
        kreis,
        Paint()
          ..color = farbe
          ..style = PaintingStyle.stroke
          ..strokeWidth = rand,
      );
  }

  @override
  bool shouldRepaint(_Kreisfuellung alt) =>
      alt.anteil != anteil || alt.farbe != farbe;
}

/// Welche Alben mitgehen – „Alle Fotos“ oder eine Auswahl. Mit
/// [uebernahme]: welche Alben des Telefons zu Alben der Bibliothek werden
/// (#542).
class _Albenwahl extends StatefulWidget {
  const _Albenwahl({required this.dienst, this.uebernahme = false});

  final Sicherungsdienst dienst;
  final bool uebernahme;

  @override
  State<_Albenwahl> createState() => _AlbenwahlState();
}

class _AlbenwahlState extends State<_Albenwahl> {
  late final Future<List<(AssetPathEntity, int)>> _alben = _lade();
  late var _gewaehlt = {
    ...widget.uebernahme
        ? widget.dienst.einstellungen.albenUebernehmen
        : widget.dienst.einstellungen.alben,
  };

  static Future<List<(AssetPathEntity, int)>> _lade() async => [
    for (final a in await PhotoManagerRolle.albenZurAuswahl())
      if (!a.isAll) (a, await a.assetCountAsync),
  ];

  void _speichere() {
    final e = widget.dienst.einstellungen;
    final liste = _gewaehlt.toList()..sort();
    widget.dienst.setze(
      widget.uebernahme ? e.mit(albenUebernehmen: liste) : e.mit(alben: liste),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.uebernahme ? t.sicherungAlbenUebernehmen : t.sicherungAlben,
        ),
      ),
      body: FutureBuilder<List<(AssetPathEntity, int)>>(
        future: _alben,
        builder: (context, snap) {
          final alben = snap.data;
          if (alben == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            children: [
              if (widget.uebernahme)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text(t.sicherungAlbenUebernehmenHinweis),
                )
              else
                CheckboxListTile(
                  title: Text(t.sicherungAlleFotos),
                  value: _gewaehlt.isEmpty,
                  onChanged: (_) {
                    setState(() => _gewaehlt = {});
                    _speichere();
                  },
                ),
              const Divider(),
              for (final (album, anzahl) in alben)
                CheckboxListTile(
                  title: Text(album.name),
                  subtitle: Text(t.karteFotos(anzahl)),
                  value: _gewaehlt.contains(album.id),
                  onChanged: (an) {
                    setState(() {
                      an == true
                          ? _gewaehlt.add(album.id)
                          : _gewaehlt.remove(album.id);
                    });
                    _speichere();
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Für die Kontoseite: eine Zeile mit dem Stand der Sicherung.
String sicherungKurz(AppTexte t, Sicherungsdienst d) {
  final e = d.einstellungen;
  if (!e.an) return t.sicherungAus;
  final b = d.letzterLauf;
  if (d.laeuft) return t.sicherungLaeuft;
  if (b == null) return t.sicherungNochNicht;
  return t.sicherungStand(b.gesamt - b.offen - b.fehlgeschlagen, b.gesamt);
}

/// „Jetzt sichern“ von Hand – überall gleich (Zeitleiste, Betrachter,
/// Sicherungsseite): sichern und **sagen, wie es ausging** (#204). Vorher
/// tat ein Tipp oft sichtbar nichts, siehe [Sicherungsdienst.sichereJetzt].
Future<void> jetztSichern(
  BuildContext context,
  Sicherungsdienst d, {
  AppDatabase? db,
  bool mobil = false,
}) async {
  final t = AppTexte.of(context);
  final bote = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  void seite() => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => Sicherungsseite(dienst: d, db: db),
    ),
  );
  void sag(String text, [SnackBarAction? aktion]) => bote
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: aktion));

  final antwort = await d.sichereJetzt(mobil: mobil);
  final b = d.letzterLauf;
  switch (antwort) {
    case Sicherungsantwort.aus:
      sag(
        t.jetztAus,
        SnackBarAction(label: t.jetztEinrichten, onPressed: seite),
      );
    case Sicherungsantwort.keinZugriff:
      sag(
        t.sicherungKeinZugriff,
        SnackBarAction(
          label: t.sicherungEinstellungenOeffnen,
          onPressed: d.oeffneEinstellungen,
        ),
      );
    case Sicherungsantwort.wartetWlan:
      sag(
        t.jetztWartetWlan,
        SnackBarAction(
          label: t.jetztMobil,
          onPressed: () {
            if (context.mounted) {
              jetztSichern(context, d, db: db, mobil: true);
            }
          },
        ),
      );
    case Sicherungsantwort.wartetNetz:
      sag(t.sicherungWartetNetz);
    case Sicherungsantwort.imHintergrund:
      sag(t.sicherungImHintergrund);
    case Sicherungsantwort.serverVoll:
      sag(t.sicherungServerVoll);
    case Sicherungsantwort.kontingentVoll:
      sag(t.sicherungKontingentVoll);
    case Sicherungsantwort.serverWeg:
      sag(t.sicherungServerWeg);
    case Sicherungsantwort.laeuft:
      sag(t.sicherungLaeuft);
    case Sicherungsantwort.fehler:
      final f = d.fehler;
      sag(
        f is Serverfehler && f.abgemeldet
            ? t.abgemeldetHinweis
            : t.sicherungFehler,
      );
    case Sicherungsantwort.fertig when b != null && b.fehlgeschlagen > 0:
      sag(
        t.jetztTeils(b.hochgeladen + b.vorhanden, b.fehlgeschlagen),
        SnackBarAction(label: t.jetztDetails, onPressed: seite),
      );
    case Sicherungsantwort.fertig when b != null && b.hochgeladen > 0:
      sag(t.jetztGesichert(b.hochgeladen));
    case Sicherungsantwort.fertig:
      sag(t.jetztAllesSicher);
  }
}
