import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kern/abgleich/anmeldung.dart';
import 'package:kern/abgleich/passkey_anmeldung.dart';
import 'package:kern/abgleich/konten.dart' show grundAus;
import 'package:kern/abgleich/serveradresse.dart';
import 'package:kern/abgleich/verbindung.dart';
import 'package:url_launcher/url_launcher.dart';

import '../fehlertext.dart';
import '../l10n/app_localizations.dart';
import '../sitzung.dart';
import '../einfuegbares_menue.dart';

enum _Schritt { eingabe, erstesKonto, code, einrichten, codes, laden }

/// Das Telefon mit einem Photo Vault Server verbinden: Adresse, Name,
/// Passwort, dann der Code der Authenticator-App – beim ersten Mal mit
/// deren Einrichtung. Danach holt das Telefon die Bibliothek.
///
/// Anders als am Desktop gibt es hier keinen QR-Code: Die Authenticator-App
/// läuft auf demselben Telefon. Der Knopf öffnet sie mit dem Geheimnis
/// (`otpauth://`); wer eine App ohne diesen Weg hat, tippt es ab.
///
/// Hat der Server noch kein Konto, legt diese Seite das erste an (nur aus
/// dem Heimnetz) – mit Name und Passwort von eben, nach einer zweiten
/// Eingabe des Passworts. „Neuer Server? Erstes Konto anlegen“ führt immer
/// dorthin: Von aussen meldet der Server nicht, ob er schon eingerichtet
/// ist.
class Anmelden extends StatefulWidget {
  const Anmelden({
    super.key,
    required this.sitzung,
    @visibleForTesting this.anmeldungFuer = Anmeldung.new,
    this.oeffne = _imBrowserDerApp,
  });

  /// Öffnet die Seite des Servers, auf der der Passkey gefragt wird (#277)
  /// – im Browser der App, wie die OIDC-Verknüpfung.
  final Future<void> Function(Uri adresse) oeffne;

  static Future<void> _imBrowserDerApp(Uri adresse) async {
    await launchUrl(adresse, mode: LaunchMode.inAppBrowserView);
  }

  final Sitzung sitzung;

  /// Wie die Anmeldung an einen Server entsteht – im Test gegen einen
  /// nachgestellten.
  final Anmeldung Function(Uri server) anmeldungFuer;

  @override
  State<Anmelden> createState() => _AnmeldenState();
}

class _AnmeldenState extends State<Anmelden> {
  final _adresse = TextEditingController();
  final _name = TextEditingController();
  final _passwort = TextEditingController();
  final _passwort2 = TextEditingController();
  final _geraet = TextEditingController();
  final _code = TextEditingController();

  var _schritt = _Schritt.eingabe;
  var _arbeitet = false;
  String? _fehler;

  /// Der technische Grund zu [_fehler], klein darunter – für die
  /// Fehlersuche. „Unter dieser Adresse antwortet kein Server.“ allein sagte
  /// nicht, ob der Name nicht aufgelöst wurde, das Zertifikat nicht passte
  /// oder ein grosser Download abriss.
  String? _grund;

  /// Ob der Server gemeldet hat, dass er noch kein Konto hat – sonst ist
  /// das erste Konto ein Versuch (siehe [_neuerServer]).
  var _erstesSicher = true;
  Uri? _server;
  Anmeldung? _anmeldung;
  String? _vorgang;
  AnmeldungTotpEinrichten? _einrichten;
  String? _token;
  List<String>? _codes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_geraet.text.isEmpty) _geraet.text = _geraetVorgabe();
  }

  /// Der vorgeschlagene Gerätename: was der Nutzer selbst dazu sagen würde.
  /// Auf einem iPad stand hier „Telefon“ (#519). Der Name erscheint später
  /// in der Geräteliste des Kontos, darum lieber zu genau als zu allgemein.
  String _geraetVorgabe() {
    final t = AppTexte.of(context);
    // 600 dp: die übliche Grenze zwischen Telefon und Tablet, unabhängig
    // davon, wie das Gerät gerade gehalten wird.
    final tablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    if (Platform.isIOS) return tablet ? 'iPad' : 'iPhone';
    return tablet ? t.geraetVorgabeTablet : t.geraetVorgabe;
  }

  @override
  void dispose() {
    _anmeldung?.schliesse();
    for (final c in [_adresse, _name, _passwort, _passwort2, _geraet, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _mitArbeit(Future<void> Function() arbeit) async {
    final t = AppTexte.of(context);
    setState(() {
      _arbeitet = true;
      _fehler = null;
      _grund = null;
    });
    try {
      await arbeit();
    } on KeineVerbindung catch (e) {
      _fehler = t.anmeldenNichtErreichbar;
      _grund = technischerGrund(e);
    } on Serverfehler catch (e) {
      _fehler = t.anmeldenKeinServer;
      _grund = technischerGrund(e);
    } catch (e) {
      // Sonst bliebe die Seite ohne Meldung im letzten Schritt stehen.
      _fehler = fehlertext(t, e);
    } finally {
      if (mounted) setState(() => _arbeitet = false);
    }
  }

  /// Die Anmeldung an den eingegebenen Server samt seinem Zustand – oder
  /// `null` mit einer Meldung, wenn dort keiner in passender Fassung ist.
  Future<(Anmeldung, Map<String, Object?>)?> _verbinde() async {
    final t = AppTexte.of(context);
    final server = serveradresseAus(_adresse.text);
    if (server == null) {
      _fehler = t.anmeldenNichtErreichbar;
      return null;
    }
    if (!ohneTlsErlaubt(server)) {
      _fehler = t.anmeldenNurHttps;
      return null;
    }
    _anmeldung?.schliesse();
    final a = _anmeldung = widget.anmeldungFuer(server);
    _server = server;
    final z = await a.zustand();
    if (((z['protokoll'] as int?) ?? 0) < 2) {
      _fehler = t.anmeldenKeinServer;
      return null;
    }
    return (a, z);
  }

  /// Weiter zum ersten Konto mit Name und Passwort von eben – wenn beide
  /// taugen. [sicher]: Der Server hat gemeldet, dass er noch keines hat.
  void _zumErstenKonto({required bool sicher}) {
    final t = AppTexte.of(context);
    if (!kontonameGueltig(_name.text)) {
      _fehler = t.anmeldenNameUngueltig;
    } else if (_passwort.text.length < passwortMindestlaenge) {
      _fehler = t.anmeldenPasswortZuKurz(passwortMindestlaenge);
    } else {
      _erstesSicher = sicher;
      _schritt = _Schritt.erstesKonto;
    }
  }

  Future<void> _anmelden() => _mitArbeit(() async {
    final v = await _verbinde();
    if (v == null) return;
    final (a, z) = v;
    if (z['einrichten'] == true) {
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

  /// Mit Passkey statt Name und Passwort (#277), siehe
  /// kern/abgleich/passkey_anmeldung.dart.
  Future<void> _mitPasskey() => _mitArbeit(() async {
    final t = AppTexte.of(context);
    final server = serveradresseAus(_adresse.text);
    if (server == null) {
      _fehler = t.anmeldenNichtErreichbar;
      return;
    }
    if (!ohneTlsErlaubt(server)) {
      _fehler = t.anmeldenNurHttps;
      return;
    }
    _anmeldung?.schliesse();
    final a = _anmeldung = widget.anmeldungFuer(server);
    _server = server;
    final z = await a.zustand();
    if ((z['anmeldung'] as Map?)?['passkeys'] != true) {
      _fehler = t.anmeldenPasskeyUnbekannt;
      return;
    }
    final p = PasskeyAnmeldung(server);
    try {
      final s = await p.melde(
        geraet: _geraet.text.trim(),
        oeffne: widget.oeffne,
        antwort: t.anmeldenPasskeySeite,
      );
      await closeInAppWebView().catchError((_) {});
      if (s == null) {
        _fehler = t.anmeldenPasskeyAbgebrochen;
        return;
      }
      _verarbeite(s);
    } finally {
      p.schliesse();
    }
  });

  Future<void> _erstesAnlegen() => _mitArbeit(() async {
    final t = AppTexte.of(context);
    if (_passwort2.text != _passwort.text) {
      _fehler = t.anmeldenPasswortUngleich;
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
          _fehler = t.anmeldenErstesNurHeimnetz;
        case 409:
          _fehler = t.anmeldenSchonEingerichtet;
          _passwort2.clear();
          _schritt = _Schritt.eingabe;
        default:
          _fehler = grundAus(f) ?? t.fehlerAllgemein;
      }
    }
  });

  Future<void> _bestaetigen() => _mitArbeit(() async {
    final v = _vorgang;
    if (v == null) return;
    _verarbeite(await _anmeldung!.bestaetige(v, _code.text.trim()));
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
          _hole();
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
            ? t.anmeldenFalsch
            : t.anmeldenGebremst(warte.inSeconds + 1);
    }
  }

  /// Die Bibliothek vom Server holen; danach zeigt die App sie.
  void _hole() {
    setState(() => _schritt = _Schritt.laden);
    _mitArbeit(() async {
      await widget.sitzung.verbinde(
        server: _server!,
        konto: _name.text.trim(),
        geraet: _geraet.text.trim(),
        token: _token!,
      );
    }).then((_) {
      // Mit Wiederherstellungscodes zurück zu ihnen – „Weiter“ holt noch
      // einmal, und die Codes sind nicht verloren. Ohne Codes gab es den
      // Schritt nie; dann bleibt diese Seite mit der Meldung, „Erneut
      // versuchen“ und dem Weg zurück zur Anmeldung.
      if (mounted && _fehler != null && _codes != null) {
        setState(() => _schritt = _Schritt.codes);
      }
    });
  }

  /// Zurück zur Eingabe, nachdem das Holen der Bibliothek scheiterte: Das
  /// Token von eben bleibt ungenutzt, die nächste Anmeldung holt ein neues.
  void _zurueckZurEingabe() => setState(() {
    _token = null;
    _codes = null;
    _vorgang = null;
    _einrichten = null;
    _fehler = null;
    _grund = null;
    _schritt = _Schritt.eingabe;
  });

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.anmeldenTitel)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ..._inhalt(t),
            if (_fehler != null) ...[
              const SizedBox(height: 12),
              Text(
                _fehler!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              if (_grund != null) ...[
                const SizedBox(height: 6),
                SelectableText(
                  t.fehlerTechnisch(_grund!),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
            // Beim Holen der Bibliothek zeigt der Schritt selbst, wie weit
            // es ist.
            if (_arbeitet && _schritt != _Schritt.laden) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _inhalt(AppTexte t) => switch (_schritt) {
    _Schritt.eingabe => [
      Text(t.anmeldenErklaerung),
      const SizedBox(height: 16),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _adresse,
        keyboardType: TextInputType.url,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: t.anmeldenAdresse,
          hintText: t.anmeldenAdresseHinweis,
        ),
      ),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _name,
        autocorrect: false,
        decoration: InputDecoration(labelText: t.anmeldenName),
      ),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _passwort,
        obscureText: true,
        decoration: InputDecoration(labelText: t.anmeldenPasswort),
        onSubmitted: (_) => _arbeitet ? null : _anmelden(),
      ),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _geraet,
        decoration: InputDecoration(labelText: t.anmeldenGeraet),
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _arbeitet ? null : _anmelden,
        child: Text(t.anmeldenAnmelden),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        icon: const Icon(Icons.fingerprint),
        label: Text(t.anmeldenPasskey),
        onPressed: _arbeitet ? null : _mitPasskey,
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _arbeitet ? null : _neuerServer,
        child: Text(t.anmeldenNeuerServer),
      ),
    ],
    _Schritt.erstesKonto => [
      Text(
        t.anmeldenErstesTitel,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      Text(
        _erstesSicher
            ? t.anmeldenErstesText(_name.text.trim())
            : t.anmeldenErstesTextOffen(_name.text.trim()),
      ),
      TextField(
        contextMenuBuilder: einfuegbaresMenue,
        controller: _passwort2,
        autofocus: true,
        obscureText: true,
        decoration: InputDecoration(labelText: t.anmeldenPasswortWiederholen),
        onSubmitted: (_) => _arbeitet ? null : _erstesAnlegen(),
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _arbeitet ? null : _erstesAnlegen,
        child: Text(t.anmeldenErstesAnlegen),
      ),
      TextButton(
        onPressed: _arbeitet
            ? null
            : () => setState(() {
                _passwort2.clear();
                _fehler = null;
                _grund = null;
                _schritt = _Schritt.eingabe;
              }),
        child: Text(t.abbrechen),
      ),
    ],
    _Schritt.code => [
      Text(t.anmeldenCodeTitel, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Text(t.anmeldenCodeHinweis),
      _codefeld(),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _arbeitet ? null : _bestaetigen,
        child: Text(t.anmeldenBestaetigen),
      ),
    ],
    _Schritt.einrichten => [
      Text(t.anmeldenTotpTitel, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Text(t.anmeldenTotpText),
      const SizedBox(height: 12),
      FilledButton.tonalIcon(
        icon: const Icon(Icons.open_in_new),
        label: Text(t.anmeldenTotpOeffnen),
        // Ohne App für `otpauth://` bleibt das Abtippen; ein Fehler
        // hier wäre nur Lärm.
        onPressed: () => launchUrl(
          Uri.parse(_einrichten!.adresse),
          mode: LaunchMode.externalApplication,
        ).then((_) {}, onError: (_) {}),
      ),
      const SizedBox(height: 12),
      SelectableText(
        _gruppiert(_einrichten!.geheimnis),
        textAlign: TextAlign.center,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
      ),
      TextButton.icon(
        icon: const Icon(Icons.copy_outlined),
        label: Text(t.kopieren),
        onPressed: () =>
            Clipboard.setData(ClipboardData(text: _einrichten!.geheimnis)),
      ),
      _codefeld(),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _arbeitet ? null : _bestaetigen,
        child: Text(t.anmeldenBestaetigen),
      ),
    ],
    _Schritt.codes => [
      Text(
        t.anmeldenCodesTitel,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      Text(t.anmeldenCodesText),
      const SizedBox(height: 12),
      SelectableText(
        _codes!.join('\n'),
        style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
      ),
      TextButton.icon(
        icon: const Icon(Icons.copy_outlined),
        label: Text(t.kopieren),
        onPressed: () =>
            Clipboard.setData(ClipboardData(text: _codes!.join('\n'))),
      ),
      const SizedBox(height: 12),
      FilledButton(onPressed: _arbeitet ? null : _hole, child: Text(t.weiter)),
    ],
    _Schritt.laden => [
      Text(t.anmeldenLaedt, textAlign: TextAlign.center),
      ValueListenableBuilder(
        valueListenable: widget.sitzung.abzug,
        // Nach dem Stand, nicht nach [_arbeitet]: Das Holen beginnt in der
        // Arbeit der Anmeldung (_verarbeite → _hole), und deren Ende setzt
        // [_arbeitet] zurück, während das Holen noch läuft. Deshalb fehlte
        // hier bisher sogar der Balken.
        builder: (context, stand, _) {
          if (stand == null) return const SizedBox.shrink();
          final gesamt = stand.gesamt;
          final mb = (stand.erhalten / 1000000).round();
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: gesamt == null || gesamt == 0
                      ? null
                      : stand.erhalten / gesamt,
                ),
                const SizedBox(height: 8),
                if (stand.erhalten > 0)
                  Text(
                    gesamt == null
                        ? t.anmeldenLaedtMb(mb)
                        : t.anmeldenLaedtMbVon(mb, (gesamt / 1000000).round()),
                    textAlign: TextAlign.center,
                  ),
                if (stand.versuch > 1)
                  Text(
                    t.anmeldenNeuerVersuch(stand.versuch, stand.von),
                    textAlign: TextAlign.center,
                  ),
              ],
            ),
          );
        },
      ),
      if (_fehler != null && !_arbeitet) ...[
        const SizedBox(height: 20),
        FilledButton(onPressed: _hole, child: Text(t.startfehlerErneut)),
        TextButton(
          onPressed: _zurueckZurEingabe,
          child: Text(t.anmeldenZurueck),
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
