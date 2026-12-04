import 'package:abgleich_ui/geraetestand_anzeige.dart';
import 'package:kern/db/database.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/abgleich/oidc_verknuepfung.dart';
import 'package:kern/abgleich/verbindung.dart';

import '../l10n/app_localizations.dart';
import 'einstellungen/gemeinsam.dart' show fehlertext;
import '../services/meldungsdienst.dart';
import '../services/platform/webseite_oeffnen.dart';
import '../theme/app_spacing.dart';
import '../widgets/einfuegbares_menue.dart';

/// Das eigene Konto auf dem Server, wie in Browser und Handy: wer man ist,
/// die Geräte des Kontos zum Abmelden, „Passwort ändern“, die Verknüpfung
/// mit der Anmeldung beim Anbieter (OIDC), wenn der Server eine kennt
/// (Issue #110) – und „Konto löschen“ (#529).
class ServerEigenesKontoScreen extends StatefulWidget {
  const ServerEigenesKontoScreen({
    super.key,
    required this.verbindung,
    this.nachDemLoeschen,
  });

  final Serververbindung verbindung;

  /// Was nach dem Löschen des Kontos geschieht: Der Rechner löst sich vom
  /// Server wie beim Trennen. Ohne Angabe gibt es kein „Konto löschen“.
  final Future<void> Function()? nachDemLoeschen;

  @override
  State<ServerEigenesKontoScreen> createState() =>
      _ServerEigenesKontoScreenState();
}

class _ServerEigenesKontoScreenState extends State<ServerEigenesKontoScreen> {
  Map<String, Object?>? _konto;
  List<Map<String, Object?>> _geraete = const [];
  int _zielSchema = AppDatabase.aktuelleSchemaVersion;
  bool _oidcMoeglich = false;
  bool _verknuepft = false;
  String? _fehler;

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
      final z = await widget.verbindung.hole('api/v1/zustand');
      if (!mounted) return;
      setState(() {
        _konto = k;
        _zielSchema = zielSchema;
        _geraete = [
          for (final x in (g['geraete'] as List? ?? const []))
            (x as Map).cast<String, Object?>(),
        ];
        _oidcMoeglich = (z['anmeldung'] as Map?)?['oidc'] == true;
        _fehler = null;
      });
    } catch (x) {
      if (mounted) setState(() => _fehler = fehlertext(context, x));
    }
  }

  Future<void> _geraetAbmelden(Map<String, Object?> g) async {
    final t = AppTexte.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(t.serverGeraetAbmeldenFrage('${g['name']}')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.allgAbbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.serverGeraetAbmelden),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    try {
      final r = await widget.verbindung.anfrage(
        'DELETE',
        'api/v1/geraete/${Uri.encodeComponent('${g['id']}')}',
      );
      if (r.statusCode >= 300) throw Serverfehler(r.statusCode, r.body);
      await _lade();
    } catch (x) {
      melde.warnung('$x');
    }
  }

  /// „Konto löschen“ (#529): Apple verlangt, dass ein Konto, das sich in
  /// der App anlegen lässt, auch in der App gelöscht werden kann – am Mac
  /// legt „Erstes Konto anlegen“ eines an. Dieselbe Bestätigung wie am
  /// Telefon (#507). Danach löst sich der Rechner vom Server.
  Future<void> _kontoLoeschen(Map<String, Object?> k) async {
    final geloescht = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _KontoLoeschenDialog(verbindung: widget.verbindung, konto: k),
    );
    if (geloescht != true || !mounted) return;
    Navigator.of(context).pop();
    await widget.nachDemLoeschen?.call();
  }

  Future<void> _verknuepfen() async {
    final t = AppTexte.of(context);
    setState(() => _verknuepft = true);
    melde.hinweis(t.serverOidcLaeuft);
    try {
      final ausgang = await OidcVerknuepfung(widget.verbindung).verknuepfe(
        antwort: t.serverOidcSeite,
        oeffne: (adresse) => oeffneWebseite('$adresse'),
      );
      switch (ausgang) {
        case Oidcausgang.verknuepft:
          melde.hinweis(t.serverOidcFertig);
        case Oidcausgang.abgelehnt:
          melde.warnung(t.serverOidcAbgelehnt);
        case Oidcausgang.zeitUm:
          melde.warnung(t.serverOidcZeitUm);
        case Oidcausgang.vergeben:
          melde.warnung(t.serverOidcVergeben);
      }
      await _lade();
    } catch (x) {
      melde.warnung('$x');
    } finally {
      if (mounted) setState(() => _verknuepft = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    final k = _konto;
    final zeit = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    ).add_Hm();
    final anbieter = [for (final a in (k?['oidc'] as List? ?? const [])) '$a'];
    return Scaffold(
      appBar: AppBar(title: Text(t.serverEigenesKontoTitel)),
      body: k == null
          ? Center(
              child: _fehler == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(AppSpacing.xxl),
                      child: Text(_fehler!),
                    ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(
                    [
                      '${k['name']}',
                      if (k['verwalter'] == true) t.serverKontoVerwalter,
                      k['totp'] == true
                          ? t.serverKontoMitTotp
                          : t.serverKontoOhneTotp,
                    ].join(' · '),
                  ),
                ),
                const Divider(),
                Text(
                  t.serverGeraeteTitel,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                GeraeteAktualisierungsplan(
                  geraete: _geraete,
                  zielSchema: _zielSchema,
                ),
                for (final g in _geraete)
                  ListTile(
                    leading: const Icon(Icons.devices_other_outlined),
                    title: Text(
                      g['id'] == k['geraet']
                          ? '${g['name']} (${t.serverDiesesGeraet})'
                          : '${g['name']}',
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            if (DateTime.tryParse('${g['zuletzt']}')
                                case final z?)
                              t.serverGeraetZuletzt(zeit.format(z.toLocal())),
                            if ((g['adresse'] ?? '') != '') '${g['adresse']}',
                          ].join(' · '),
                          style: TextStyle(color: farben.onSurfaceVariant),
                        ),
                        GeraetestandAnzeige(daten: g, zielSchema: _zielSchema),
                      ],
                    ),
                    // Dieser Rechner meldet sich über „Trennen“ ab – dort
                    // steht, was mit der Bibliothek geschieht.
                    trailing: g['id'] == k['geraet']
                        ? null
                        : TextButton(
                            onPressed: () => _geraetAbmelden(g),
                            child: Text(t.serverGeraetAbmelden),
                          ),
                  ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.password_outlined),
                  title: Text(t.serverPasswortAendern),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => _PasswortDialog(
                      verbindung: widget.verbindung,
                      mitCode: k['totp'] == true,
                    ),
                  ),
                ),
                if (_oidcMoeglich) ...[
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.key_outlined),
                    title: Text(t.serverOidcTitel),
                    subtitle: Text(
                      anbieter.isEmpty
                          ? t.serverOidcNicht
                          : t.serverOidcVerknuepft(anbieter.join(', ')),
                    ),
                    trailing: OutlinedButton(
                      onPressed: _verknuepft ? null : _verknuepfen,
                      child: Text(t.serverOidcVerknuepfen),
                    ),
                  ),
                ],
                if (widget.nachDemLoeschen != null) ...[
                  const Divider(),
                  ListTile(
                    leading: Icon(
                      Icons.person_remove_outlined,
                      color: farben.error,
                    ),
                    title: Text(
                      t.serverKontoLoeschen,
                      style: TextStyle(color: farben.error),
                    ),
                    subtitle: Text(t.serverKontoLoeschenHinweis),
                    onTap: () => _kontoLoeschen(k),
                  ),
                ],
              ],
            ),
    );
  }
}

/// Bestätigt „Konto löschen“ mit dem Passwort (und dem TOTP-Code), ein
/// Konto ohne Passwort mit seinem Namen – wie am Telefon. Gibt `true`
/// zurück, wenn der Server das Konto gelöscht hat.
class _KontoLoeschenDialog extends StatefulWidget {
  const _KontoLoeschenDialog({required this.verbindung, required this.konto});

  final Serververbindung verbindung;
  final Map<String, Object?> konto;

  @override
  State<_KontoLoeschenDialog> createState() => _KontoLoeschenDialogState();
}

class _KontoLoeschenDialogState extends State<_KontoLoeschenDialog> {
  /// Wie lange der Server die Bibliothek eines gelöschten Kontos
  /// beiseitelegt (packages/server, Bibliotheken.geloeschtFrist).
  static const _tage = 30;

  final _passwort = TextEditingController();
  final _name = TextEditingController();
  final _code = TextEditingController();
  var _laeuft = false;
  String? _meldung;

  @override
  void dispose() {
    for (final c in [_passwort, _name, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Ein Server vor #507 meldet nicht, ob es ein Passwort gibt – dann wie
  /// bisher immer mit Passwort.
  bool get _mitPasswort => widget.konto['passwort'] != false;
  bool get _mitCode => widget.konto['totp'] == true;

  bool get _bereit =>
      !_laeuft &&
      (_mitPasswort
          ? _passwort.text.isNotEmpty
          : _name.text.trim().toLowerCase() ==
                '${widget.konto['name']}'.toLowerCase()) &&
      (!_mitCode || _code.text.trim().isNotEmpty);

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
      if (!mounted) return;
      setState(() {
        _laeuft = false;
        _meldung = switch (jsonOderNull(f.text)) {
          {'code': 'letzter_verwalter'} =>
            t.serverKontoLoeschenLetzterVerwalter,
          {'code': 'bestaetigung'} => t.serverKontoLoeschenFalsch,
          _ => fehlertext(context, f),
        };
      });
      return;
    } catch (x) {
      if (!mounted) return;
      setState(() {
        _laeuft = false;
        _meldung = fehlertext(context, x);
      });
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final farben = Theme.of(context).colorScheme;
    Widget feld(
      TextEditingController c,
      String name, {
      List<String> hilfe = const [AutofillHints.password],
      bool verdeckt = true,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: TextField(
        controller: c,
        obscureText: verdeckt,
        autofillHints: hilfe,
        contextMenuBuilder: einfuegbaresMenue,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: name,
          border: const OutlineInputBorder(),
        ),
      ),
    );
    return AlertDialog(
      title: Text(t.serverKontoLoeschenTitel),
      content: SizedBox(
        width: 420,
        child: AutofillGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.serverKontoLoeschenText('${widget.konto['name']}', _tage)),
              const SizedBox(height: AppSpacing.lg),
              if (_mitPasswort)
                feld(_passwort, t.serverPasswort)
              else
                feld(
                  _name,
                  t.serverKontoLoeschenName,
                  hilfe: const [AutofillHints.username],
                  verdeckt: false,
                ),
              if (_mitCode)
                feld(
                  _code,
                  t.serverTotpCode,
                  hilfe: const [AutofillHints.oneTimeCode],
                  verdeckt: false,
                ),
              if (_meldung != null)
                Text(_meldung!, style: TextStyle(color: farben.error)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _laeuft ? null : () => Navigator.pop(context, false),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: farben.error,
            foregroundColor: farben.onError,
          ),
          onPressed: _bereit ? _loeschen : null,
          child: Text(t.serverKontoLoeschenKnopf),
        ),
      ],
    );
  }
}

/// „Passwort ändern“ – dieselben Felder wie in Browser und Handy.
class _PasswortDialog extends StatefulWidget {
  const _PasswortDialog({required this.verbindung, required this.mitCode});

  final Serververbindung verbindung;
  final bool mitCode;

  @override
  State<_PasswortDialog> createState() => _PasswortDialogState();
}

class _PasswortDialogState extends State<_PasswortDialog> {
  final _alt = TextEditingController();
  final _neu = TextEditingController();
  final _neu2 = TextEditingController();
  final _code = TextEditingController();
  var _andere = false;
  var _laeuft = false;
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
      setState(() => _meldung = t.serverPasswortUngleich);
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
      if (!mounted) return;
      Navigator.pop(context);
      melde.hinweis(t.serverPasswortGeaendert);
    } catch (x) {
      if (mounted) setState(() => _meldung = fehlertext(context, x));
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
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: TextField(
        controller: c,
        obscureText: verdeckt,
        autofillHints: hilfe,
        contextMenuBuilder: einfuegbaresMenue,
        decoration: InputDecoration(
          labelText: name,
          border: const OutlineInputBorder(),
        ),
      ),
    );
    return AlertDialog(
      title: Text(t.serverPasswortAendern),
      content: SizedBox(
        width: 380,
        child: AutofillGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              feld(_alt, t.serverPasswortAlt),
              feld(
                _neu,
                t.serverPasswortNeu,
                hilfe: const [AutofillHints.newPassword],
              ),
              feld(
                _neu2,
                t.serverPasswortWiederholen,
                hilfe: const [AutofillHints.newPassword],
              ),
              if (widget.mitCode)
                feld(
                  _code,
                  t.serverTotpCode,
                  hilfe: const [AutofillHints.oneTimeCode],
                  verdeckt: false,
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _andere,
                title: Text(t.serverAndereAbmelden),
                onChanged: (w) => setState(() => _andere = w ?? false),
              ),
              if (_meldung != null)
                Text(
                  _meldung!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.allgAbbrechen),
        ),
        FilledButton(
          onPressed: _laeuft ? null : _aendern,
          child: Text(t.serverAendern),
        ),
      ],
    );
  }
}
