import 'package:flutter/material.dart';
import 'package:kern/services/groessentext.dart';

import '../fehlertext.dart';
import '../l10n/app_localizations.dart';
import '../sicherung/freigabe.dart';
import '../sicherung/photo_manager_rolle.dart' show Loeschweise;
import 'loeschen.dart' show loeschhinweis;

/// Das Blatt vor „Speicher freigeben“ (#697): Was von den [kandidaten]
/// gehen soll – älter als …, Fotos oder Videos, Favoriten und bestimmte
/// Telefonalben behalten –, mit der Vorschau, wie viele es sind und wie viel
/// Platz frei wird. Die Wahl merkt sich die App.
///
/// Die [kandidaten] haben die Sicherheitsbedingungen schon hinter sich
/// (Server bestätigt, unverändert, keine Serien, siehe
/// [Speicherfreigabe.kandidatenMitAngaben]); das Blatt nimmt nur weg.
///
/// Gibt die Kennungen zurück, die vom Telefon sollen; `null`, wenn
/// abgebrochen. Was das System danach tut – noch einmal fragen, in den
/// Papierkorb legen –, sagt das Blatt nach der [weise] (#729).
Future<List<String>?> waehleFreigabe(
  BuildContext context,
  Speicherfreigabe freigabe,
  List<Freigabekandidat> kandidaten, {
  DateTime Function() jetzt = DateTime.now,
  Loeschweise weise = Loeschweise.papierkorb,
}) => showModalBottomSheet<List<String>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => Freigabeblatt(
    freigabe: freigabe,
    kandidaten: kandidaten,
    jetzt: jetzt,
    weise: weise,
  ),
);

class Freigabeblatt extends StatefulWidget {
  const Freigabeblatt({
    super.key,
    required this.freigabe,
    required this.kandidaten,
    this.jetzt = DateTime.now,
    this.weise = Loeschweise.papierkorb,
  });

  final Speicherfreigabe freigabe;
  final List<Freigabekandidat> kandidaten;
  final DateTime Function() jetzt;

  /// Wie das Telefon löscht (#729).
  final Loeschweise weise;

  @override
  State<Freigabeblatt> createState() => _FreigabeblattState();
}

class _FreigabeblattState extends State<Freigabeblatt> {
  late var _wahl = widget.freigabe.wahl;
  late final Future<List<({String id, String name})>> _alben = widget.freigabe
      .albenliste();

  /// Die Einträge je behaltenem Album, sobald gelesen.
  final _inhalt = <String, Set<String>>{};
  final _laedt = <String>{};

  /// Was sich je Album nicht lesen liess.
  final _fehler = <String, Object>{};

  @override
  void initState() {
    super.initState();
    for (final id in _wahl.albenBehalten) {
      _ladeAlbum(id);
    }
  }

  Future<void> _ladeAlbum(String id) async {
    if (_inhalt.containsKey(id) || !_laedt.add(id)) return;
    _fehler.remove(id);
    try {
      final inhalt = await widget.freigabe.inAlben([id]);
      // Ein gemerktes Album, das es nicht mehr gibt, ist leer.
      _inhalt[id] = inhalt;
    } on Object catch (f) {
      _fehler[id] = f;
    } finally {
      _laedt.remove(id);
      if (mounted) setState(() {});
    }
  }

  void _album(String id, bool behalten) {
    setState(() {
      _wahl = _wahl.mit(
        albenBehalten: behalten
            ? {..._wahl.albenBehalten, id}
            : ({..._wahl.albenBehalten}..remove(id)),
      );
    });
    if (behalten) _ladeAlbum(id);
  }

  /// Erst, wenn jedes behaltene Album gelesen ist: Sonst ginge, was darin
  /// liegt.
  bool get _bereit => _wahl.albenBehalten.every(_inhalt.containsKey);

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final themen = Theme.of(context).textTheme;
    final gewaehlt = _wahl.waehle(
      widget.kandidaten,
      inAlben: {for (final id in _wahl.albenBehalten) ...?_inhalt[id]},
      jetzt: widget.jetzt(),
    );
    // Was wirklich frei wird (#730): Liegt nur eine Vorschau auf dem
    // Telefon und das Original in iCloud, zählt die Grösse nicht. Vorher
    // versprach die Vorschau mit iCloud-Fotos oft Gigabytes, frei wurde
    // kaum etwas.
    final bytes = gewaehlt.fold<int>(
      0,
      (s, k) => s + (k.aufDemGeraet ? k.bytes : 0),
    );
    final nurIcloud = gewaehlt.where((k) => !k.aufDemGeraet).length;
    final fehler = [
      for (final id in _wahl.albenBehalten) ?_fehler[id],
    ].firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.sicherungFreigeben, style: themen.titleLarge),
          const SizedBox(height: 4),
          Text(
            '${t.sicherungFreigebenText} ${loeschhinweis(t, widget.weise)}',
            style: themen.bodySmall,
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _Ueberschrift(t.sicherungFreigebenAlter),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (a, text) in [
                      (Freigabealter.tage30, t.sicherungFreigebenAlter30Tage),
                      (Freigabealter.monate3, t.sicherungFreigebenAlter3Monate),
                      (Freigabealter.jahr1, t.sicherungFreigebenAlter1Jahr),
                      (Freigabealter.alle, t.sicherungFreigebenAlterAlle),
                    ])
                      ChoiceChip(
                        label: Text(text),
                        selected: _wahl.alter == a,
                        onSelected: (_) =>
                            setState(() => _wahl = _wahl.mit(alter: a)),
                      ),
                  ],
                ),
                _Ueberschrift(t.sicherungFreigebenArt),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (a, text) in [
                      (Freigabeart.fotos, t.sicherungFreigebenFotos),
                      (Freigabeart.videos, t.sicherungFreigebenVideos),
                      (Freigabeart.beides, t.sicherungFreigebenBeides),
                    ])
                      ChoiceChip(
                        label: Text(text),
                        selected: _wahl.art == a,
                        onSelected: (_) =>
                            setState(() => _wahl = _wahl.mit(art: a)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.sicherungFreigebenFavoriten),
                  subtitle: Text(t.sicherungFreigebenFavoritenHinweis),
                  value: _wahl.favoritenBehalten,
                  onChanged: (v) =>
                      setState(() => _wahl = _wahl.mit(favoritenBehalten: v)),
                ),
                _Ueberschrift(t.sicherungFreigebenAlben),
                FutureBuilder(
                  future: _alben,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Text(
                        t.sicherungFreigebenAlbenFehler(
                          fehlertext(t, snap.error!),
                        ),
                      );
                    }
                    final alben = snap.data;
                    if (alben == null) {
                      return const Padding(
                        padding: EdgeInsets.all(8),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (alben.isEmpty) {
                      return Text(
                        t.sicherungFreigebenKeineAlben,
                        style: themen.bodySmall,
                      );
                    }
                    return Column(
                      children: [
                        for (final a in alben)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(a.name),
                            value: _wahl.albenBehalten.contains(a.id),
                            secondary: _laedt.contains(a.id)
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : null,
                            onChanged: (v) => _album(a.id, v ?? false),
                          ),
                      ],
                    );
                  },
                ),
                if (fehler != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      t.sicherungFreigebenAlbenFehler(fehlertext(t, fehler)),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),
          Text(
            t.sicherungFreigebenVorschau(gewaehlt.length, groessentext(bytes)),
            style: themen.titleMedium,
          ),
          if (nurIcloud > 0)
            Text(
              t.sicherungFreigebenNurIcloud(nurIcloud),
              style: themen.bodySmall,
            ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t.abbrechen),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: gewaehlt.isEmpty || !_bereit
                    ? null
                    : () {
                        widget.freigabe.merke(_wahl);
                        Navigator.pop(context, [
                          for (final k in gewaehlt) k.lokal,
                        ]);
                      },
                child: Text(t.sicherungFreigebenLoeschen),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Ueberschrift extends StatelessWidget {
  const _Ueberschrift(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}
