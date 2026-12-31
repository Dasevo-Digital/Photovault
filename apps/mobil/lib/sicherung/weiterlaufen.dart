import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import 'hintergrund.dart';
import 'lauf.dart';

/// Unter iOS: Eine Sicherung, die der Nutzer angestossen hat, läuft weiter,
/// wenn er die App verlässt oder sich das Display sperrt (#707).
///
/// Bis dahin legte iOS die App Sekunden nach der automatischen Sperre
/// still; die erste grosse Sicherung zog sich so über viele Nächte, unter
/// Android lief sie im Vordergrunddienst weiter.
///
/// - **Ab iOS 26** über eine `BGContinuedProcessingTask`, beim Tipp auf
///   „Jetzt sichern“ oder beim Einschalten ([beginne]). Das System zeigt
///   den Stand ([melde]) an, auch auf dem gesperrten Bildschirm, und lässt
///   die App laufen, bis die Sicherung fertig ist ([ende]) oder der
///   Nutzer sie dort beendet.
/// - **Sonst** holt [verlassen] beim Wechsel in den Hintergrund die kurze
///   Zeit, die iOS jeder App gibt (`beginBackgroundTask`), damit das
///   laufende Stück noch hochgeht.
///
/// Endet die Zeit, ruft die App [beiAblauf]: Der Lauf hört auf, und der
/// nächste macht an derselben Stelle weiter.
class Weiterlaufen {
  Weiterlaufen({@visibleForTesting MethodChannel? kanal})
    : _kanal =
          kanal ?? const MethodChannel('de.dasevo.photovault/weiterlaufen') {
    _kanal.setMethodCallHandler((aufruf) async {
      if (aufruf.method == 'abgelaufen') {
        _aktiv = false;
        beiAblauf?.call();
      }
    });
  }

  final MethodChannel _kanal;

  /// Die Zeit ist um: den Lauf beenden.
  void Function()? beiAblauf;

  /// Ob eine Aufgabe des Systems den Lauf begleitet.
  bool get aktiv => _aktiv;
  var _aktiv = false;

  var _gemeldet = DateTime.fromMillisecondsSinceEpoch(0);
  Fortschritt? _letzter;

  /// Zählt jedes [ende]. Endet ein Lauf, bevor iOS auf [beginne]
  /// geantwortet hat – etwa weil er gleich [Gesperrt] warf –, darf die
  /// späte Antwort [aktiv] nicht mehr setzen: Sonst kehrte jedes weitere
  /// [beginne] sofort zurück, und bis zum Ende des Prozesses lief keine
  /// Sicherung mehr ausserhalb der App weiter.
  var _runde = 0;

  /// Wie viele [beginne] auf die Antwort von iOS warten.
  var _fragen = 0;

  AppTexte get _texte => lookupAppTexte(telefonsprache());

  /// Ein vom Nutzer angestossener Lauf beginnt.
  Future<void> beginne() async {
    if (_aktiv) return;
    final t = _texte;
    final runde = _runde;
    _fragen++;
    final bool angenommen;
    try {
      angenommen =
          await _rufe<bool>('beginne', {
            'titel': t.sicherungBenachrichtigungTitel,
            'untertitel': t.sicherungBenachrichtigungText,
          }) ??
          false;
    } finally {
      _fragen--;
    }
    if (runde != _runde) {
      // Schon vorbei: Was iOS eben angenommen hat, wieder beenden – nur
      // nicht, wenn schon der nächste Lauf darum bittet; dessen Aufgabe
      // ginge sonst mit.
      if (angenommen && !_aktiv && _fragen == 0) await _rufe<void>('ende');
      return;
    }
    _aktiv = angenommen;
    final f = _letzter;
    if (_aktiv && f != null) _sende(f);
  }

  /// Der Stand für die Anzeige des Systems, höchstens einmal je Sekunde.
  void melde(Fortschritt f) {
    _letzter = f;
    if (!_aktiv) return;
    if (DateTime.now().difference(_gemeldet) < const Duration(seconds: 1)) {
      return;
    }
    _sende(f);
  }

  void _sende(Fortschritt f) {
    _gemeldet = DateTime.now();
    final sprache = telefonsprache();
    final s = benachrichtigungsstand(_texte, f, sprache.languageCode);
    final (erledigt, gesamt) = einheiten(f);
    unawaited(
      _rufe<void>('melde', {
        'erledigt': erledigt,
        'gesamt': gesamt,
        'titel': s['titel'],
        'untertitel': s['text'],
      }),
    );
  }

  /// Der Fortschritt in Tausendsteln je Eintrag: So rückt die Anzeige
  /// auch während eines grossen Videos weiter, und iOS hält die Aufgabe
  /// nicht für hängengeblieben – auch während eine Zeitlupe gerendert wird
  /// ([Fortschritt.vorbereitet], #770).
  @visibleForTesting
  static (int, int) einheiten(Fortschritt f) {
    final gesamt = f.gesamt * 1000;
    final anteil = f.anteil ?? f.vorbereitet ?? 0;
    final erledigt = f.sicher * 1000 + (anteil * 1000).round();
    return (erledigt.clamp(0, gesamt), gesamt);
  }

  /// Die App geht in den Hintergrund, während ein Lauf arbeitet.
  Future<void> verlassen() => _rufe<void>('verlassen');

  /// Wieder in der App.
  Future<void> zurueck() => _rufe<void>('zurueck');

  /// Der Lauf ist zu Ende.
  Future<void> ende() async {
    _runde++;
    _aktiv = false;
    _letzter = null;
    await _rufe<void>('ende');
  }

  Future<T?> _rufe<T>(String methode, [Map<String, Object?>? werte]) async {
    try {
      return await _kanal.invokeMethod<T>(methode, werte);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (f) {
      debugPrint('Weiterlaufen ($methode): $f');
      return null;
    }
  }
}
