import 'package:abgleich_ui/geraetestand_anzeige.dart';
import 'package:kern/db/database.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kern/abgleich/oidc_verknuepfung.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:url_launcher/url_launcher.dart';

import '../einfuegbares_menue.dart';
import '../formate.dart';
import '../fehlertext.dart';
import '../l10n/app_localizations.dart';

/// Das eigene Konto wie im Browser (web/app.js, zeigeKonto): wer man ist,
/// die Geräte des Kontos zum Abmelden, „Passwort ändern“ und – kennt der
/// Server einen Anbieter – die Verknüpfung mit der Anmeldung dort.
class EigenesKonto extends StatefulWidget {
  const EigenesKonto({
    super.key,
    required this.verbindung,
    required this.abmelden,
    this.oeffne = _imBrowserDerApp,
    this.abgemeldet,
  });

  final Serververbindung verbindung;

  /// Öffnet die Adresse beim Anbieter – im Browser innerhalb der App, damit
  /// sie im Vordergrund bleibt und ihr Rückweg auf diesem Telefon
  /// (kern/abgleich/oidc_verknuepfung.dart) die Antwort annehmen kann.
  final Future<void> Function(Uri adresse) oeffne;

  static Future<void> _imBrowserDerApp(Uri adresse) async {
    await launchUrl(adresse, mode: LaunchMode.inAppBrowserView);
  }

  /// Dieses Telefon abmelden – wie der Knopf unten auf der Kontoseite.
  final VoidCallback abmelden;

  /// Der Server hat dieses Gerät abgemeldet (siehe [bestaetigungsfehler]).
  final VoidCallback? abgemeldet;

  @override
  State<EigenesKonto> createState() => _EigenesKontoState();
}

class _EigenesKontoState extends State<EigenesKonto> {
  Map<String, Object?>? _konto;
  List<Map<String, Object?>> _geraete = const [];
  int _zielSchema = AppDatabase.aktuelleSchemaVersion;
  bool _oidcMoeglich = false;
  bool _verknuepft = false;

  /// Die Passkeys des Kontos (#277) – `null` bei einem Server, der keine
  /// kennt.
  List<Map<String, Object?>>? _passkeys;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    try {
      final k = await widget.verbindung.hole('api/v1/konto');
      final g = await widget.verbindung.hole('api/v1/geraete');
      final gemeldetSchema = g['schema'];
      final zielSchema =
          gemeldetSchema is int &&
              gemeldetSchema > AppDatabase.aktuelleSchemaVersion
          ? gemeldetSchema
          : AppDatabase.aktuelleSchemaVersion;
      // Ein älterer Server kennt die Frage nicht – dann eben ohne.
      var oidc = false;
      List<Map<String, Object?>>? passkeys;
      try {
        final z = await widget.verbindung.hole('api/v1/zustand');
        oidc = (z['anmeldung'] as Map?)?['oidc'] == true;
        if ((z['anmeldung'] as Map?)?['passkeys'] == true) {
          final p = await widget.verbindung.hole('api/v1/konto/passkeys');
          passkeys = [
            for (final x in (p['passkeys'] as List? ?? const []))
              (x as Map).cast<String, Object?>(),
          ];
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _konto = k;
        _zielSchema = zielSchema;
        _oidcMoeglich = oidc;
        _passkeys = passkeys;
        _geraete = [
          for (final x in (g['geraete'] as List? ?? const []))
            (x as Map).cast<String, Object?>(),
        ];
      });
    } catch (_) {
      // Ohne Verbindung bleibt der Abschnitt leer – der Abgleich meldet
      // das schon weiter oben.
    }
  }

  Future<void> _geraetAbmelden(Map<String, Object?> g) async {
    final t = AppTexte.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(t.eigenGeraetAbmeldenFrage('${g['name']}')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.eigenGeraetAbmelden),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    final bote = ScaffoldMessenger.of(context);
    try {
      final r = await widget.verbindung.anfrage(
        'DELETE',
        'api/v1/geraete/${Uri.encodeComponent('${g['id']}')}',
      );
      if (r.statusCode >= 300) throw Serverfehler(r.statusCode, r.body);
      await _lade();
    } catch (x) {
      bote.showSnackBar(SnackBar(content: Text(fehlertext(t, x))));
    }
  }

  /// Einen Passkey anlegen (#277): Die Seite des Servers fragt im Browser
  /// der App danach – dort gehört er hin, an die Adresse des Servers. Wann
  /// sie fertig ist, sagt der Browser nicht; die Liste schaut deshalb eine
  /// Weile nach, ob einer dazukam.
  Future<void> _passkeyAnlegen() async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    try {
      final d = await widget.verbindung.schicke(
        'api/v1/konto/passkeys/ticket',
        const {},
      );
      final vorher = _passkeys?.length ?? 0;
      await widget.oeffne(
        widget.verbindung.basis.resolve('${d['adresse']}'.substring(1)),
      );
      bote.showSnackBar(SnackBar(content: Text(t.eigenPasskeyImBrowser)));
      for (var i = 0; i < 100 && mounted; i++) {
        await Future<void>.delayed(const Duration(seconds: 3));
        await _lade();
        if ((_passkeys?.length ?? 0) > vorher) {
          await closeInAppWebView().catchError((_) {});
          bote
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(t.eigenPasskeyAngelegt)));
          return;
        }
      }
    } catch (x) {
      bote.showSnackBar(SnackBar(content: Text(fehlertext(t, x))));
    }
  }

  Future<void> _passkeyEntfernen(Map<String, Object?> p) async {
    final t = AppTexte.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(t.eigenPasskeyEntfernenFrage('${p['name']}')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.eigenPasskeyEntfernen),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    final bote = ScaffoldMessenger.of(context);
    try {
      final r = await widget.verbindung.anfrage(
        'DELETE',
        'api/v1/konto/passkeys/${Uri.encodeComponent('${p['id']}')}',
      );
      if (r.statusCode >= 300) throw Serverfehler(r.statusCode, r.body);
      await _lade();
    } catch (x) {
      bote.showSnackBar(SnackBar(content: Text(fehlertext(t, x))));
    }
  }

  /// Wie am Rechner (server_eigenes_konto_screen.dart): der Browser geht
  /// zum Anbieter und kehrt über den Server auf einen Port nur auf diesem
  /// Telefon zurück (#182).
  Future<void> _verknuepfen() async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    setState(() => _verknuepft = true);
    bote.showSnackBar(SnackBar(content: Text(t.eigenOidcLaeuft)));
    try {
      final ausgang = await OidcVerknuepfung(
        widget.verbindung,
      ).verknuepfe(antwort: t.eigenOidcSeite, oeffne: widget.oeffne);
      // Die Antwortseite hat ihren Dienst getan; zurück in die App.
      await closeInAppWebView().catchError((_) {});
      bote
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(switch (ausgang) {
              Oidcausgang.verknuepft => t.eigenOidcFertig,
              Oidcausgang.abgelehnt => t.eigenOidcAbgelehnt,
              Oidcausgang.zeitUm => t.eigenOidcZeitUm,
              Oidcausgang.vergeben => t.eigenOidcVergeben,
            }),
          ),
        );
      await _lade();
    } catch (x) {
      bote
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(fehlertext(t, x))));
    } finally {
      if (mounted) setState(() => _verknuepft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final k = _konto;
    if (k == null) return const SizedBox.shrink();
    final anbieter = [for (final a in (k['oidc'] as List? ?? const [])) '$a'];
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final zeit = datumZeitMittel(sprache);
    final farben = Theme.of(context).colorScheme;
    final dieses = k['geraet'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: Text(
            [
              '${k['name']}',
              if (k['verwalter'] == true) t.kontoVerwalter,
              if (k['totp'] == true) t.eigenTotpEingerichtet,
            ].join(' · '),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            t.eigenGeraete,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        GeraeteAktualisierungsplan(geraete: _geraete, zielSchema: _zielSchema),
        for (final g in _geraete)
          ListTile(
            leading: const Icon(Icons.devices_other_outlined),
            title: Text(
              '${g['name']}${g['id'] == dieses ? ' ${t.eigenDiesesTelefon}' : ''}',
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    if (DateTime.tryParse('${g['zuletzt']}') case final z?)
                      t.eigenZuletzt(zeit.format(z.toLocal())),
                    if ((g['adresse'] ?? '') != '') '${g['adresse']}',
                  ].join(' · '),
                  style: TextStyle(color: farben.onSurfaceVariant),
                ),
                GeraetestandAnzeige(daten: g, zielSchema: _zielSchema),
              ],
            ),
            trailing: TextButton(
              onPressed: g['id'] == dieses
                  ? widget.abmelden
                  : () => _geraetAbmelden(g),
              child: Text(
                g['id'] == dieses ? t.kontoAbmelden : t.eigenGeraetAbmelden,
              ),
            ),
          ),
        // Neue Wiederherstellungscodes – etwa wenn die alten irgendwo offen
        // lagen. Wie im Browser nur mit eingerichtetem zweiten Faktor.
        if (k['totp'] == true)
          ListTile(
            leading: const Icon(Icons.key_outlined),
            title: Text(t.anmeldenCodesTitel),
            subtitle: Text(
              t.eigenCodesUebrig(
                (k['wiederherstellungscodes'] as num?)?.toInt() ?? 0,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NeueCodes(
                    verbindung: widget.verbindung,
                    mitPasswort: k['passwort'] != false,
                    abgemeldet: widget.abgemeldet,
                  ),
                ),
              );
              if (mounted) _lade();
            },
          ),
        ListTile(
          leading: const Icon(Icons.password_outlined),
          title: Text(t.eigenPasswortAendern),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PasswortAendern(
                verbindung: widget.verbindung,
                mitCode: k['totp'] == true,
                abgemeldet: widget.abgemeldet,
              ),
            ),
          ),
        ),
        if (_passkeys case final passkeys?) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              t.eigenPasskeys,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              t.eigenPasskeysText,
              style: TextStyle(color: farben.onSurfaceVariant),
            ),
          ),
          for (final p in passkeys)
            ListTile(
              leading: const Icon(Icons.fingerprint),
              title: Text('${p['name']}'),
              subtitle: Text(switch (DateTime.tryParse('${p['zuletzt']}')) {
                final z? => t.eigenZuletzt(zeit.format(z.toLocal())),
                null => t.eigenPasskeyNieBenutzt,
              }, style: TextStyle(color: farben.onSurfaceVariant)),
              trailing: TextButton(
                onPressed: () => _passkeyEntfernen(p),
                child: Text(t.eigenPasskeyEntfernen),
              ),
            ),
          ListTile(
            leading: const Icon(Icons.add),
            title: Text(t.eigenPasskeyHinzufuegen),
            onTap: _passkeyAnlegen,
          ),
        ],
        if (_oidcMoeglich)
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: Text(t.eigenOidcTitel),
            subtitle: Text(
              anbieter.isEmpty
                  ? t.eigenOidcNicht
                  : t.eigenOidcVerknuepft(anbieter.join(', ')),
              style: TextStyle(color: farben.onSurfaceVariant),
            ),
            trailing: OutlinedButton(
              onPressed: _verknuepft ? null : _verknuepfen,
              child: Text(t.eigenOidcVerknuepfen),
            ),
          ),
      ],
    );
  }
}

/// Was „Passwort ändern“, „Konto löschen“ und „Neue Codes“ zu einem Fehler
/// sagen. Der Server bremst und sperrt diese Bestätigungen wie die
/// Anmeldung (#530): 429 mit `Retry-After`, und nach drei Fehlversuchen in
/// Folge meldet er das fragende Gerät ab (401, `grund: fehlversuche`). Wie
/// bei jedem anderen 401 ist das Gerät dann abgemeldet.
String bestaetigungsfehler(AppTexte t, Object fehler) {
  if (fehler is Serverfehler && fehler.abgemeldet) {
    return switch (jsonOderNull(fehler.text)) {
      {'grund': 'fehlversuche'} => t.eigenFehlversucheAbgemeldet,
      _ => t.abgemeldetHinweis,
    };
  }
  if (fehler is Serverfehler && fehler.status == 429) {
    final s = fehler.erneutNach?.inSeconds ?? 0;
    return t.eigenZuVieleVersuche(s <= 0 ? 0 : (s + 59) ~/ 60);
  }
  return fehlertext(t, fehler);
}

/// Ob [fehler] heisst, dass das Gerät nicht mehr angemeldet ist.
bool _abgemeldet(Object fehler) => fehler is Serverfehler && fehler.abgemeldet;

/// „Passwort ändern“ – dieselben Felder wie im Browser.
class PasswortAendern extends StatefulWidget {
  const PasswortAendern({
    super.key,
    required this.verbindung,
    required this.mitCode,
    this.abgemeldet,
  });

  final Serververbindung verbindung;

  /// Mit TOTP verlangt der Server auch den Code.
  final bool mitCode;

  /// Der Server hat dieses Gerät abgemeldet (siehe [bestaetigungsfehler]).
  final VoidCallback? abgemeldet;

  @override
  State<PasswortAendern> createState() => _PasswortAendernState();
}

class _PasswortAendernState extends State<PasswortAendern> {
  final _alt = TextEditingController();
  final _neu = TextEditingController();
  final _neu2 = TextEditingController();
  final _code = TextEditingController();
  var _andere = false;
  var _laeuft = false;
  var _aus = false;
  String? _meldung;

  @override
  void dispose() {
    for (final c in [_alt, _neu, _neu2, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _aendern() async {
    final t = AppTexte.of(context);
    if (_neu.text != _neu2.text) {
      setState(() => _meldung = t.eigenPasswortUngleich);
      return;
    }
    setState(() {
      _laeuft = true;
      _meldung = null;
    });
    try {
      await widget.verbindung.schicke('api/v1/konto/passwort', {
        'alt': _alt.text,
        'neu': _neu.text,
        if (_code.text.trim().isNotEmpty) 'code': _code.text.trim(),
        'andereAbmelden': _andere,
      });
      for (final c in [_alt, _neu, _neu2, _code]) {
        c.clear();
      }
      setState(() => _meldung = t.eigenPasswortGeaendert);
    } catch (x) {
      if (_abgemeldet(x)) {
        _aus = true;
        widget.abgemeldet?.call();
      }
      if (mounted) setState(() => _meldung = bestaetigungsfehler(t, x));
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    Widget feld(
      TextEditingController c,
      String name, {
      List<String> hilfe = const [AutofillHints.password],
      bool verdeckt = true,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: verdeckt,
        autofillHints: hilfe,
        contextMenuBuilder: einfuegbaresMenue,
        keyboardType: verdeckt ? null : TextInputType.number,
        decoration: InputDecoration(
          labelText: name,
          border: const OutlineInputBorder(),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(t.eigenPasswortAendern)),
      body: AutofillGroup(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            feld(_alt, t.eigenPasswortAlt),
            feld(_neu, t.eigenPasswortNeu, hilfe: [AutofillHints.newPassword]),
            feld(
              _neu2,
              t.eigenPasswortNochmal,
              hilfe: [AutofillHints.newPassword],
            ),
            if (widget.mitCode)
              feld(
                _code,
                t.eigenTotpCode,
                hilfe: [AutofillHints.oneTimeCode],
                verdeckt: false,
              ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _andere,
              title: Text(t.eigenAndereAbmelden),
              onChanged: (w) => setState(() => _andere = w ?? false),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _laeuft || _aus ? null : _aendern,
              child: Text(t.eigenAendern),
            ),
            if (_meldung != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_meldung!),
              ),
          ],
        ),
      ),
    );
  }
}

/// Neue Wiederherstellungscodes, bestätigt mit einem Code aus der
/// Authenticator-App und – hat das Konto eines – dem Passwort (#530), wie
/// auf der Kontoseite im Browser. Die neuen stehen danach markierbar da,
/// mit „Kopieren“.
class NeueCodes extends StatefulWidget {
  const NeueCodes({
    super.key,
    required this.verbindung,
    this.mitPasswort = true,
    this.abgemeldet,
  });

  final Serververbindung verbindung;

  /// Ob das Konto ein Passwort hat. Ein Server vor #507 sagt es nicht –
  /// dann wie bei „Konto löschen“ mit Passwort.
  final bool mitPasswort;

  /// Der Server hat dieses Gerät abgemeldet (siehe [bestaetigungsfehler]).
  final VoidCallback? abgemeldet;

  @override
  State<NeueCodes> createState() => _NeueCodesState();
}

class _NeueCodesState extends State<NeueCodes> {
  final _passwort = TextEditingController();
  final _code = TextEditingController();
  List<String>? _codes;
  String? _meldung;
  var _laeuft = false;
  var _aus = false;

  @override
  void dispose() {
    _passwort.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _bereit =>
      !_laeuft &&
      !_aus &&
      (!widget.mitPasswort || _passwort.text.isNotEmpty) &&
      _code.text.trim().isNotEmpty;

  Future<void> _erzeugen() async {
    if (!_bereit) return;
    final t = AppTexte.of(context);
    setState(() {
      _laeuft = true;
      _meldung = null;
    });
    try {
      final d = await widget.verbindung
          .schicke('api/v1/konto/wiederherstellungscodes', {
            if (widget.mitPasswort) 'passwort': _passwort.text,
            'code': _code.text.trim(),
          });
      _passwort.clear();
      _code.clear();
      if (!mounted) return;
      setState(() {
        _codes = [
          for (final c in (d['wiederherstellungscodes'] as List? ?? const []))
            '$c',
        ];
      });
    } catch (x) {
      if (_abgemeldet(x)) {
        _aus = true;
        widget.abgemeldet?.call();
      }
      if (mounted) setState(() => _meldung = bestaetigungsfehler(t, x));
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final codes = _codes;
    return Scaffold(
      appBar: AppBar(title: Text(t.anmeldenCodesTitel)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (codes == null) ...[
            Text(
              widget.mitPasswort
                  ? t.eigenCodesHinweisPasswort
                  : t.eigenCodesHinweis,
            ),
            const SizedBox(height: 16),
            if (widget.mitPasswort) ...[
              TextField(
                controller: _passwort,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                contextMenuBuilder: einfuegbaresMenue,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: t.eigenPasswortAlt,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _code,
              autofillHints: const [AutofillHints.oneTimeCode],
              contextMenuBuilder: einfuegbaresMenue,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: t.eigenTotpCode,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _erzeugen(),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _bereit ? _erzeugen : null,
              child: Text(t.eigenCodesNeu),
            ),
          ] else ...[
            Text(t.eigenCodesFertig),
            const SizedBox(height: 12),
            SelectableText(
              codes.join('\n'),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.copy_outlined),
                label: Text(t.kopieren),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: codes.join('\n')),
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(content: Text(t.eigenCodesKopiert)),
                    );
                },
              ),
            ),
          ],
          if (_meldung != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _meldung!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}

/// „Konto löschen“ (#507): Apple verlangt, dass ein Konto, das sich in der
/// App anlegen lässt, auch in der App gelöscht werden kann. Bestätigt wird
/// mit dem Passwort (und dem TOTP-Code), ein Konto ohne Passwort mit
/// seinem Namen. Danach meldet [nachDemLoeschen] das Telefon ab.
class KontoLoeschen extends StatefulWidget {
  const KontoLoeschen({
    super.key,
    required this.verbindung,
    required this.nachDemLoeschen,
    this.abgemeldet,
  });

  final Serververbindung verbindung;
  final Future<void> Function() nachDemLoeschen;

  /// Der Server hat dieses Gerät abgemeldet (siehe [bestaetigungsfehler]).
  final VoidCallback? abgemeldet;

  @override
  State<KontoLoeschen> createState() => _KontoLoeschenState();
}

class _KontoLoeschenState extends State<KontoLoeschen> {
  final _passwort = TextEditingController();
  final _name = TextEditingController();
  final _code = TextEditingController();
  Map<String, Object?>? _konto;
  var _laeuft = false;
  var _aus = false;
  String? _meldung;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    try {
      final k = await widget.verbindung.hole('api/v1/konto');
      if (mounted) setState(() => _konto = k);
    } catch (x) {
      if (mounted) {
        setState(() => _meldung = fehlertext(AppTexte.of(context), x));
      }
    }
  }

  @override
  void dispose() {
    for (final c in [_passwort, _name, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Ein Server vor #507 meldet nicht, ob es ein Passwort gibt – dann wie
  /// bisher immer mit Passwort.
  bool get _mitPasswort => _konto?['passwort'] != false;

  Future<void> _loeschen() async {
    final t = AppTexte.of(context);
    setState(() {
      _laeuft = true;
      _meldung = null;
    });
    try {
      await widget.verbindung.schicke('api/v1/konto/loeschen', {
        if (_mitPasswort) 'passwort': _passwort.text else 'name': _name.text,
        if (_code.text.trim().isNotEmpty) 'code': _code.text.trim(),
      });
    } on Serverfehler catch (f) {
      final code = switch (jsonOderNull(f.text)) {
        {'code': final String c} => c,
        _ => null,
      };
      if (_abgemeldet(f)) {
        _aus = true;
        widget.abgemeldet?.call();
      }
      if (mounted) {
        setState(() {
          _laeuft = false;
          _meldung = switch (code) {
            'letzter_verwalter' => t.kontoLoeschenLetzterVerwalter,
            'bestaetigung' => t.kontoLoeschenFalsch,
            _ => bestaetigungsfehler(t, f),
          };
        });
      }
      return;
    } catch (x) {
      if (mounted) {
        setState(() {
          _laeuft = false;
          _meldung = bestaetigungsfehler(t, x);
        });
      }
      return;
    }
    await widget.nachDemLoeschen();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final k = _konto;
    final farben = Theme.of(context).colorScheme;
    Widget feld(
      TextEditingController c,
      String name, {
      List<String> hilfe = const [AutofillHints.password],
      bool verdeckt = true,
      TextInputType? tastatur,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: verdeckt,
        autofillHints: hilfe,
        contextMenuBuilder: einfuegbaresMenue,
        keyboardType: tastatur,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: name,
          border: const OutlineInputBorder(),
        ),
      ),
    );
    final bereit =
        k != null &&
        !_laeuft &&
        !_aus &&
        (_mitPasswort
            ? _passwort.text.isNotEmpty
            : _name.text.trim().toLowerCase() ==
                  '${k['name']}'.toLowerCase()) &&
        (k['totp'] != true || _code.text.trim().isNotEmpty);
    return Scaffold(
      appBar: AppBar(title: Text(t.kontoLoeschen)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (k != null) ...[
            Text(t.kontoLoeschenText('${k['name']}', 30)),
            const SizedBox(height: 16),
            if (_mitPasswort)
              feld(_passwort, t.eigenPasswortAlt)
            else
              feld(
                _name,
                t.kontoLoeschenName,
                hilfe: const [AutofillHints.username],
                verdeckt: false,
              ),
            if (k['totp'] == true)
              feld(
                _code,
                t.eigenTotpCode,
                hilfe: const [AutofillHints.oneTimeCode],
                verdeckt: false,
                tastatur: TextInputType.number,
              ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: farben.error,
                foregroundColor: farben.onError,
              ),
              onPressed: bereit ? _loeschen : null,
              child: Text(t.kontoLoeschenKnopf),
            ),
          ] else if (_meldung == null)
            const Center(child: CircularProgressIndicator()),
          if (_meldung != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_meldung!, style: TextStyle(color: farben.error)),
            ),
        ],
      ),
    );
  }
}
