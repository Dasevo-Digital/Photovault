import 'package:flutter/gestures.dart' show kPrimaryButton, kSecondaryButton;
import 'package:flutter/material.dart';

/// Nimmt den Tipp entgegen, ohne sich um ihn zu streiten.
///
/// Gemeinsam genutzt von [Gesichtsrahmen] und `Textrahmen` – beide liegen
/// über demselben `PhotoView` und stossen deshalb auf dasselbe Problem.
///
/// **Warum kein gewöhnlicher [GestureDetector].** Im Vollbild liegt das
/// Foto in einem `PhotoView`, und das erkennt Zoom- und Schiebegesten mit
/// einem eigenen Erkenner. In der Auseinandersetzung darüber, wem eine
/// Berührung gehört, gewinnt dieser – ein Tipp auf einen Rahmen kam nie
/// an, gemessen: die Behandlungsroutine wurde kein einziges Mal
/// aufgerufen. Ein [Listener] nimmt an dieser Auseinandersetzung gar
/// nicht teil und bekommt seine Ereignisse in jedem Fall.
///
/// Der Preis ist, dass „Tipp" hier selbst entschieden werden muss: als
/// Berührung, die sich zwischen Aufsetzen und Abheben um weniger als
/// [Tippfaenger.wackeln] bewegt hat. Wer über das Foto zieht,
/// verschiebt es also weiterhin, auch wenn er dabei auf einem Gesicht
/// beginnt.
class Tippfaenger extends StatefulWidget {
  final VoidCallback? beiTipp;
  final void Function(Offset stelle)? beiMenue;
  final Widget child;

  const Tippfaenger({
    super.key,
    required this.beiTipp,
    required this.beiMenue,
    required this.child,
  });

  /// Wie weit der Finger zwischen Aufsetzen und Abheben wandern darf,
  /// damit es noch als Tipp gilt.
  static const double wackeln = 8;

  @override
  State<Tippfaenger> createState() => TippfaengerState();
}

class TippfaengerState extends State<Tippfaenger> {
  Offset? _start;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) {
      // Nur die linke Taste ist ein Tipp. Ohne diese Prüfung löste ein
      // Rechtsklick beides aus: das Menü und das Benennen – zwei Fenster
      // übereinander für einen Klick.
      _start = e.buttons == kPrimaryButton ? e.position : null;
      // Der Rechtsklick ebenfalls am Listener, nicht am Gestenerkenner
      // (#625): Auch um ihn streitet sich der Erkenner des `PhotoView` –
      // er nimmt jede Taste und gewinnt, sobald sich der Zeiger in den
      // ersten 100 ms um mehr als zwei Punkte bewegt. Dann kam gar kein
      // Menü, und mit dem Trackpad geschieht das leicht. Die Fläche
      // darunter meldet denselben Klick danach womöglich noch einmal;
      // siehe [Rahmenklick].
      if (e.buttons == kSecondaryButton) widget.beiMenue?.call(e.position);
    },
    onPointerUp: (e) {
      final start = _start;
      _start = null;
      if (start == null || widget.beiTipp == null) return;
      if ((e.position - start).distance > Tippfaenger.wackeln) return;
      widget.beiTipp!();
    },
    onPointerCancel: (_) => _start = null,
    child: widget.child,
  );
}

/// Der letzte Rechtsklick auf einen Rahmen: welcher, wo und wann.
///
/// Ein Rahmen liegt über einer Fläche, die selbst ein Menü hat. Ein
/// Rechtsklick auf den Rahmen erreicht beide – den Rahmen sofort (siehe
/// [Tippfaenger]), die Fläche über ihren Gestenerkenner kurz darauf. Die
/// Fläche fragt deshalb hier nach, ob ihr Klick in Wahrheit einem Rahmen
/// galt; sonst überschriebe sie dessen Menü mit ihrem eigenen.
class Rahmenklick<T> {
  ({T wert, Offset stelle, DateTime zeit})? _letzter;

  /// Merkt sich einen Rechtsklick auf den Rahmen von [wert].
  void merke(T wert, Offset stelle) =>
      _letzter = (wert: wert, stelle: stelle, zeit: DateTime.now());

  /// Der Rahmen, dem ein Klick an [stelle] galt – nur an genau derselben
  /// Stelle und gleich danach. Jeder andere Klick ist einer daneben.
  T? fuer(Offset stelle) {
    final klick = _letzter;
    if (klick == null || klick.stelle != stelle) return null;
    if (DateTime.now().difference(klick.zeit) >= const Duration(seconds: 1)) {
      return null;
    }
    return klick.wert;
  }
}
