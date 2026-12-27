import 'dart:io';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kern/abgleich/abgleich.dart';
import 'package:kern/abgleich/anmeldung.dart';
import 'package:kern/abgleich/konten.dart' show grundAus;
import 'package:kern/abgleich/passkey_anmeldung.dart';
import 'package:kern/abgleich/serveradresse.dart';
import 'package:kern/abgleich/umzug.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:kern/abgleich/verbindungsdatei.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../services/library_location.dart';
import '../services/meldungsdienst.dart';
import '../services/platform/webseite_oeffnen.dart';
import '../theme/app_spacing.dart';
import '../widgets/qr_bild.dart';
import 'einstellungen/einstellungsstand.dart';
import 'einstellungen/gemeinsam.dart';
import '../widgets/einfuegbares_menue.dart';

enum _Schritt { eingabe, erstesKonto, code, einrichten, codes, wahl }

/// Verbindet diesen Rechner mit einem Photo Vault Server (Issue #86,
/// Stufe 2): anmelden – mit Zwei-Faktor-Code, beim ersten Mal mit dessen
/// Einrichtung –, dann entweder die Bibliothek des Servers hierher holen
/// oder die Bibliothek dieses Rechners zum Server umziehen.
///
/// Hat der Server noch kein Konto, legt dieser Bildschirm das erste an
/// (aus dem Heimnetz) – mit dem Namen und Passwort, die eben eingegeben
/// wurden, nach einer zweiten Eingabe des Passworts. „Neuer Server? Erstes
/// Konto anlegen“ führt immer dorthin: Von aussen meldet der Server nicht,
/// ob er schon eingerichtet ist.
///
/// Beides endet mit einem Neustart: Datenbank, Pfade und Zwischenspeicher
/// hängen an der Bibliothek, die beim Start geöffnet wurde.
class ServerVerbindenScreen extends StatefulWidget {
  const ServerVerbindenScreen({
    super.key,
    required this.stand,
    @visibleForTesting this.anmeldungFuer = Anmeldung.new,
  });

  final Einstellungsstand stand;

  /// Wie die Anmeldung an einen Server entsteht – im Test gegen einen
  /// nachgestellten.
  final Anmeldung Function(Uri server) anmeldungFuer;

  @override
  State<ServerVerbindenScreen> createState() => _ServerVerbindenScreenState();
}

class _ServerVerbindenScreenState extends State<ServerVerbindenScreen> {
  final _adresse = TextEditingController();
  final _name = TextEditingController();
  final _passwort = TextEditingController();
  final _passwort2 = TextEditingController();
  final _geraet = TextEditingController(text: Platform.localHostname);
  final _code = TextEditingController();

  var _schritt = _Schritt.eingabe;
  var _arbeitet = false;
  String? _fehler;

  /// Ob der Server gemeldet hat, dass er noch kein Konto hat – sonst ist
  /// das erste Konto ein Versuch (siehe [_neuerServer]).
  var _erstesSicher = true;

  Uri? _server;
  Anmeldung? _anmeldung;
  String? _vorgang;
  AnmeldungTotpEinrichten? _einrichten;
  String? _token;
  List<String>? _codes;
  int? _aufnahmenServer;
  int? _aufnahmenHier;

  @override
  void dispose() {
    _anmeldung?.schliesse();
    for (final c in [_adresse, _name, _passwort, _passwort2, _geraet, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _mitArbeit(Future<void> Function() arbeit) async {
    setState(() {
      _arbeitet = true;
      _fehler = null;
    });
    final t = AppTexte.of(context);
    try {
      await arbeit();
    } on KeineVerbindung {
      _fehler = t.serverNichtErreichbar;
    } on Serverfehler {
      _fehler = t.serverKeinPhotoVault;
    } finally {
      if (mounted) setState(() => _arbeitet = false);
    }
  }

  /// Mit Passkey statt Name und Passwort (#277): Die Seite des Servers
  /// fragt im Browser danach und schickt ihn auf einen Port nur auf diesem
  /// Rechner zurück, siehe kern/abgleich/passkey_anmeldung.dart.
  Future<void> _mitPasskey() => _mitArbeit(() async {
    final t = AppTexte.of(context);
    final server = serveradresseAus(_adresse.text);
    if (server == null) {
      _fehler = t.serverNichtErreichbar;
      return;
    }
    if (!ohneTlsErlaubt(server)) {
      _fehler = t.serverNurHttps;
      return;
    }
    _anmeldung?.schliesse();
    final a = _anmeldung = widget.anmeldungFuer(server);
    _server = server;
    final zustand = await a.zustand();
    if ((zustand['anmeldung'] as Map?)?['passkeys'] != true) {
      _fehler = t.serverPasskeyUnbekannt;
      return;
    }
    final p = PasskeyAnmeldung(server);
    try {
      final s = await p.melde(
        geraet: _geraet.text.trim(),
        oeffne: (adresse) => oeffneWebseite('$adresse'),
        antwort: t.serverPasskeySeite,
      );
      if (s == null) {
        _fehler = t.serverPasskeyAbgebrochen;
        return;
      }
      _verarbeite(s);
    } finally {
      p.schliesse();
    }
  });

  /// Die Anmeldung an den eingegebenen Server samt seinem Zustand – oder
  /// `null` mit einer Meldung, wenn dort keiner in passender Fassung ist.
  Future<(Anmeldung, Map<String, Object?>)?> _verbinde() async {
    final t = AppTexte.of(context);
    final server = serveradresseAus(_adresse.text);
    if (server == null) {
      _fehler = t.serverNichtErreichbar;
      return null;
    }
    if (!ohneTlsErlaubt(server)) {
      _fehler = t.serverNurHttps;
      return null;
    }
    _anmeldung?.schliesse();
    final a = _anmeldung = widget.anmeldungFuer(server);
    _server = server;
    final zustand = await a.zustand();
    if (((zustand['protokoll'] as int?) ?? 0) < 2) {
      _fehler = t.serverKeinPhotoVault;
      return null;
    }
    return (a, zustand);
  }

  /// Weiter zum ersten Konto mit Name und Passwort von eben – wenn beide
  /// taugen. [sicher]: Der Server hat gemeldet, dass er noch keines hat.
  void _zumErstenKonto({required bool sicher}) {
    final t = AppTexte.of(context);
    if (!kontonameGueltig(_name.text)) {
      _fehler = t.serverNameUngueltig;
    } else if (_passwort.text.length < passwortMindestlaenge) {
      _fehler = t.serverPasswortZuKurz(passwortMindestlaenge);
    } else {
      _erstesSicher = sicher;
      _schritt = _Schritt.erstesKonto;
    }
  }

  Future<void> _anmelden() => _mitArbeit(() async {
    final v = await _verbinde();
    if (v == null) return;
    final (a, zustand) = v;
    if (zustand['einrichten'] == true) {
      // Noch kein Konto: Name und Passwort von eben werden das erste.
      _zumErstenKonto(sicher: true);
      return;
    }
    _verarbeite(
      await a.anmelden(
        _name.text.trim(),
        _passwort.text,
        geraet: _geraet.text.trim(),
      ),
    );
  });

  /// „Neuer Server? Erstes Konto anlegen“ – immer angeboten, nicht nur,
  /// wenn der Zustand `einrichten` meldet: Von aussen verrät der Server
  /// nicht, ob er schon eingerichtet ist, und sagt erst beim Anlegen, dass
  /// das nur aus dem Heimnetz geht.
  Future<void> _neuerServer() => _mitArbeit(() async {
    final v = await _verbinde();
    if (v == null) return;
    _zumErstenKonto(sicher: v.$2['einrichten'] == true);
  });

  Future<void> _erstesAnlegen() => _mitArbeit(() async {
    final t = AppTexte.of(context);
    if (_passwort2.text != _passwort.text) {
      _fehler = t.serverPasswortUngleich;
      return;
    }
    try {
      _verarbeite(
        await _anmeldung!.einrichten(
          _name.text.trim(),
          _passwort.text,
          geraet: _geraet.text.trim(),
        ),
      );
      _passwort2.clear();
    } on Serverfehler catch (f) {
      switch (f.status) {
        case 403:
          // Der Satz des Servers – derselbe, ob er schon Konten hat oder
          // nicht. Übersetzt, nicht als rohe Antwort.
          _fehler = t.serverErstesNurHeimnetz;
        case 409:
          // Jemand war schneller (oder ein zweites Fenster): anmelden.
          _fehler = t.serverSchonEingerichtet;
          _passwort2.clear();
          _schritt = _Schritt.eingabe;
        default:
          _fehler = grundAus(f) ?? t.serverFehler;
      }
    }
  });

  Future<void> _bestaetigen() => _mitArbeit(() async {
    final vorgang = _vorgang;
    if (vorgang == null) return;
    _verarbeite(await _anmeldung!.bestaetige(vorgang, _code.text.trim()));
  });

  void _verarbeite(Anmeldeschritt s) {
    final t = AppTexte.of(context);
    switch (s) {
      case AnmeldungFertig(:final token, :final wiederherstellungscodes):
        _token = token;
        _codes = wiederherstellungscodes;
        _passwort.clear();
        _code.clear();
        if (wiederherstellungscodes != null) {
          _schritt = _Schritt.codes;
        } else {
          _schritt = _Schritt.wahl;
          _zaehle();
        }
      case AnmeldungCode(:final vorgang):
        _vorgang = vorgang;
        _schritt = _Schritt.code;
      case AnmeldungTotpEinrichten(:final vorgang):
        _vorgang = vorgang;
        _einrichten = s;
        _schritt = _Schritt.einrichten;
      case AnmeldungAbgewiesen(:final warte):
        _fehler = warte == null
            ? t.serverFalsch
            : t.serverGebremst(warte.inSeconds + 1);
    }
  }

  /// Wie viele Aufnahmen hier und dort liegen – für die Wahl.
  Future<void> _zaehle() async {
    final library = widget.stand.library;
    try {
      final v = Serververbindung(_server!, _token!);
      final b = await v.hole('api/v1/bibliothek');
      v.schliesse();
      final db = library.db;
      final anzahl = db.assets.id.count();
      final hier =
          await (db.selectOnly(db.assets)
                ..addColumns([anzahl])
                ..where(db.assets.isTrashed.equals(false)))
              .getSingle();
      if (!mounted) return;
      setState(() {
        _aufnahmenServer = b['aufnahmen'] as int?;
        _aufnahmenHier = hier.read(anzahl);
      });
    } catch (e) {
      if (mounted) setState(() => _fehler = '$e');
    }
  }

  Verbindungsdatei _verbindungsdatei() => Verbindungsdatei(
    server: _server!,
    konto: _name.text.trim(),
    geraet: _geraet.text.trim(),
    token: _token!,
  );

  /// Holt die Bibliothek des Servers in einen eigenen Ordner, trägt sie
  /// in die Liste ein und öffnet sie beim nächsten Start.
  Future<void> _holeServerbibliothek() async {
    final t = AppTexte.of(context);
    await verlegeBibliothek(
      widget.stand,
      loadingText: t.serverLaedt,
      restartMessage: t.serverFertigNeustart,
      errorPrefix: t.serverFehler,
      action: () async {
        final daten = await LibraryLocation.datenordner();
        final basis = '${_name.text.trim()}-${_server!.host}'.replaceAll(
          RegExp(r'[^A-Za-z0-9._-]'),
          '_',
        );
        var ordner = Directory(p.join(daten.path, 'verbunden', basis));
        for (var i = 2; await ordner.exists(); i++) {
          ordner = Directory(p.join(daten.path, 'verbunden', '$basis-$i'));
        }
        await ordner.create(recursive: true);
        final v = Serververbindung(_server!, _token!);
        try {
          // Statt des Umzugs verbunden: Was von einem abgebrochenen Umzug
          // auf dem Server liegt, wird nie mehr gebraucht (#702).
          await Umzug.verwerfe(v);
          await Abgleich.holeAbzug(
            v,
            File(p.join(ordner.path, 'library.sqlite')),
          );
        } finally {
          v.schliesse();
        }
        await _verbindungsdatei().schreibe(ordner);
        final eintrag = await LibraryLocation.fuegeEigenenOrdnerHinzu(
          ordner,
          name: '${_name.text.trim()} @ ${_server!.host}',
        );
        await LibraryLocation.wechsleZu(eintrag);
        await widget.stand.library.schliesseDatenbank();
      },
    );
  }

  /// Zieht die Bibliothek dieses Rechners auf den Server; danach ist sie
  /// dessen Kopie.
  Future<void> _ziehUm() async {
    final t = AppTexte.of(context);
    final library = widget.stand.library;
    final fortschritt = ValueNotifier<BibliotheksVerschiebefortschritt?>(null);
    await verlegeBibliothek(
      widget.stand,
      loadingText: t.serverZiehtUm,
      restartMessage: t.serverFertigNeustart,
      errorPrefix: t.serverFehler,
      progress: fortschritt,
      action: () async {
        final v = Serververbindung(_server!, _token!);
        try {
          await for (final s in Umzug(
            v,
            library.db,
            library.paths.root,
          ).laufe()) {
            // Die Anzahl aus dem Umzug selbst: Ein eigener Zähler kannte nur
            // die bisher geschickten Dateien und zeigte „3988 von 3988“,
            // während noch neun Zehntel fehlten.
            fortschritt.value = BibliotheksVerschiebefortschritt(
              kopierteBytes: s.erledigt,
              gesamtBytes: s.gesamt,
              kopierteDateien: s.dateienErledigt,
              gesamtDateien: s.dateienGesamt,
            );
          }
        } finally {
          v.schliesse();
        }
        await _verbindungsdatei().schreibe(await LibraryLocation.currentRoot());
        await library.schliesseDatenbank();
      },
    );
    fortschritt.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.serverVerbindenTitel)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._inhalt(t),
                if (_fehler != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    _fehler!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (_arbeitet) ...[
                  const SizedBox(height: AppSpacing.md),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _inhalt(AppTexte t) => switch (_schritt) {
    _Schritt.eingabe => [
      Text(t.serverErklaerung),
      const SizedBox(height: AppSpacing.lg),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _adresse,
        keyboardType: TextInputType.url,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: t.serverAdresse,
          hintText: t.serverAdresseHinweis,
        ),
      ),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _name,
        autocorrect: false,
        decoration: InputDecoration(labelText: t.serverName),
      ),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _passwort,
        obscureText: true,
        decoration: InputDecoration(labelText: t.serverPasswort),
        onSubmitted: (_) => _arbeitet ? null : _anmelden(),
      ),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _geraet,
        decoration: InputDecoration(labelText: t.serverGeraet),
      ),
      const SizedBox(height: AppSpacing.lg),
      FilledButton(
        onPressed: _arbeitet ? null : _anmelden,
        child: Text(t.serverAnmelden),
      ),
      const SizedBox(height: AppSpacing.sm),
      OutlinedButton.icon(
        icon: const Icon(Icons.fingerprint),
        label: Text(t.serverPasskey),
        onPressed: _arbeitet ? null : _mitPasskey,
      ),
      const SizedBox(height: AppSpacing.sm),
      TextButton(
        onPressed: _arbeitet ? null : _neuerServer,
        child: Text(t.serverNeuerServer),
      ),
    ],
    _Schritt.erstesKonto => [
      Text(t.serverErstesTitel, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.sm),
      Text(
        _erstesSicher
            ? t.serverErstesText(_name.text.trim())
            : t.serverErstesTextOffen(_name.text.trim()),
      ),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _passwort2,
        autofocus: true,
        obscureText: true,
        decoration: InputDecoration(labelText: t.serverPasswortWiederholen),
        onSubmitted: (_) => _arbeitet ? null : _erstesAnlegen(),
      ),
      const SizedBox(height: AppSpacing.lg),
      // Schmal stehen die Knöpfe untereinander, statt überzulaufen.
      OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        overflowAlignment: OverflowBarAlignment.end,
        overflowSpacing: AppSpacing.sm,
        children: [
          TextButton(
            onPressed: _arbeitet
                ? null
                : () => setState(() {
                    _passwort2.clear();
                    _fehler = null;
                    _schritt = _Schritt.eingabe;
                  }),
            child: Text(t.allgAbbrechen),
          ),
          FilledButton(
            onPressed: _arbeitet ? null : _erstesAnlegen,
            child: Text(t.serverErstesAnlegen),
          ),
        ],
      ),
    ],
    _Schritt.code => [
      Text(t.serverCodeTitel, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.sm),
      Text(t.serverCodeHinweis),
      _codefeld(),
      const SizedBox(height: AppSpacing.lg),
      FilledButton(
        onPressed: _arbeitet ? null : _bestaetigen,
        child: Text(t.serverBestaetigen),
      ),
    ],
    _Schritt.einrichten => [
      Text(t.serverTotpTitel, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.sm),
      Text(t.serverTotpText),
      const SizedBox(height: AppSpacing.md),
      Center(child: QrBild(_einrichten!.adresse)),
      const SizedBox(height: AppSpacing.md),
      Center(
        child: SelectableText(
          _gruppiert(_einrichten!.geheimnis),
          style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
        ),
      ),
      _codefeld(),
      const SizedBox(height: AppSpacing.lg),
      FilledButton(
        onPressed: _arbeitet ? null : _bestaetigen,
        child: Text(t.serverBestaetigen),
      ),
    ],
    _Schritt.codes => [
      Text(t.serverCodesTitel, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.sm),
      Text(t.serverCodesText),
      const SizedBox(height: AppSpacing.md),
      SelectableText(
        _codes!.join('\n'),
        style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
      ),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.copy_outlined),
            label: Text(t.serverKopieren),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _codes!.join('\n')));
              melde.erfolg(t.serverKopiert);
            },
          ),
          const Spacer(),
          FilledButton(
            onPressed: () {
              setState(() => _schritt = _Schritt.wahl);
              _zaehle();
            },
            child: Text(t.serverWeiter),
          ),
        ],
      ),
    ],
    _Schritt.wahl => [
      Text(t.serverWahlTitel, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.md),
      if (_aufnahmenServer == null)
        const Center(child: CircularProgressIndicator())
      else ...[
        Card(
          child: ListTile(
            leading: const Icon(Icons.cloud_download_outlined),
            title: Text(t.serverServerBib),
            subtitle: Text(t.serverServerBibText(_aufnahmenServer!)),
            onTap: _arbeitet ? null : _holeServerbibliothek,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.cloud_upload_outlined),
            title: Text(t.serverUmziehen),
            subtitle: Text(
              widget.stand.library.verbunden
                  ? t.serverUmziehenSchonVerbunden
                  : _aufnahmenServer! > 0
                  ? t.serverUmziehenNichtLeer
                  : t.serverUmziehenText(_aufnahmenHier ?? 0),
            ),
            enabled:
                !_arbeitet &&
                !widget.stand.library.verbunden &&
                _aufnahmenServer == 0,
            onTap: _ziehUm,
          ),
        ),
      ],
    ],
  };

  Widget _codefeld() => TextField(
    contextMenuBuilder: einfuegbaresMenue,
    controller: _code,
    autofocus: true,
    autocorrect: false,
    keyboardType: TextInputType.visiblePassword,
    style: const TextStyle(fontFamily: 'monospace', fontSize: 20),
    onSubmitted: (_) => _arbeitet ? null : _bestaetigen(),
  );

  static String _gruppiert(String s) => [
    for (var i = 0; i < s.length; i += 4)
      s.substring(i, i + 4 > s.length ? s.length : i + 4),
  ].join(' ');
}
