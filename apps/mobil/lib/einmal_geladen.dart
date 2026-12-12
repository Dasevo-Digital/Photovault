import 'package:flutter/widgets.dart';

/// Wie ein `FutureBuilder`, nur dass [lade] einmal läuft – und erst wieder,
/// wenn sich [schluessel] ändert (#595).
///
/// **Warum.** Ein `FutureBuilder(future: db.abfrage())` fragt bei jedem
/// Neubau neu: wenn die Tastatur aufgeht, das Telefon gedreht wird oder
/// ein Elternteil der Sitzung zuhört. Bis 3.84 baute jede Meldung der
/// Sitzung die ganze App neu, und die Statistik rechnete die Bibliothek
/// jedes Mal durch. Ausserdem bekam das Raster bei jedem Neubau eine neue
/// Liste, und seine Zwischenstände gingen verloren.
class EinmalGeladen<T> extends StatefulWidget {
  const EinmalGeladen({
    super.key,
    required this.schluessel,
    required this.lade,
    required this.builder,
    this.initialData,
  });

  /// Wofür geladen wird. Ändert er sich (`==`), wird neu geladen.
  final Object? schluessel;
  final Future<T> Function() lade;
  final AsyncWidgetBuilder<T> builder;
  final T? initialData;

  @override
  State<EinmalGeladen<T>> createState() => _EinmalGeladenState<T>();
}

class _EinmalGeladenState<T> extends State<EinmalGeladen<T>> {
  late Future<T> _laden = widget.lade();

  @override
  void didUpdateWidget(EinmalGeladen<T> alt) {
    super.didUpdateWidget(alt);
    if (alt.schluessel != widget.schluessel) _laden = widget.lade();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _laden,
    initialData: widget.initialData,
    builder: widget.builder,
  );
}
