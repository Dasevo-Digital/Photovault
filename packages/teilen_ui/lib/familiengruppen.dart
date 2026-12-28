import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:kern/abgleich/konten.dart' show grundAus;
import 'package:kern/abgleich/verbindung.dart';

import 'geteilte_alben.dart';

// Familiengruppen (#724) – wie im Browser (web/app.js, zeigeGruppen): Ein
// Konto fasst andere Konten zu Gruppen zusammen („Familie“, „Großeltern“)
// und teilt Alben („Mit Konten teilen“) und seine Bibliothek („Bibliothek
// teilen“) mit der ganzen Gruppe. Wer dazukommt, bekommt gleich, was die
// Gruppe hat; wer geht, verliert es. Die Gruppen sieht nur, wer sie anlegt.

String _k(String s) => Uri.encodeComponent(s);

/// So meldet der Server einen Namen, den es unter den eigenen Gruppen schon
/// gibt (409).
const _vergeben = 'Eine Gruppe mit diesem Namen gibt es schon.';

/// Eine eigene Familiengruppe, wie der Server sie schickt.
class Familiengruppe {
  const Familiengruppe({
    required this.id,
    required this.name,
    this.mitglieder = const [],
    this.alben = const [],
    this.partner = false,
  });

  factory Familiengruppe.aus(Map<String, Object?> j) => Familiengruppe(
    id: '${j['id']}',
    name: '${j['name'] ?? ''}',
    mitglieder: [
      for (final m in (j['mitglieder'] as List? ?? const []))
        if (m case {'konto': final konto, 'name': final name})
          ('$konto', '$name'),
    ],
    alben: [
      for (final a in (j['alben'] as List? ?? const []))
        if (a case {'name': final name}) '$name',
    ],
    partner: j['partner'] == true,
  );

  final String id;
  final String name;

  /// Konto und Name je Mitglied.
  final List<(String, String)> mitglieder;

  /// Die Namen der Alben, die der Besitzer mit der Gruppe teilt.
  final List<String> alben;

  /// Ob die Gruppe die ganze Bibliothek sieht.
  final bool partner;
}

/// Die eigenen Gruppen – leer bei einem Server, der sie nicht kennt.
Future<List<Familiengruppe>> holeFamiliengruppen(Serververbindung v) async {
  try {
    final d = await v.hole('api/v1/gruppen');
    return [
      for (final g in (d['gruppen'] as List? ?? const []))
        Familiengruppe.aus((g as Map).cast<String, Object?>()),
    ];
  } on Serverfehler catch (f) {
    if (f.status == 404) return const [];
    rethrow;
  }
}

/// Schickt [json] (oder nichts) und wirft [Serverfehler], wenn der Server
/// ablehnt.
Future<void> sendeAnGruppen(
  Serververbindung v,
  String methode,
  String pfad, [
  Object? json,
]) async {
  final r = await v.anfrage(
    methode,
    pfad,
    kopf: json == null ? const {} : {'content-type': 'application/json'},
    inhalt: json == null ? null : utf8.encode(jsonEncode(json)),
  );
  if (r.statusCode >= 300) throw Serverfehler(r.statusCode, r.body);
}

/// „Familiengruppen“: die eigenen Gruppen anlegen, umbenennen, ihre
/// Mitglieder verwalten und löschen – am Rechner als Dialog, am Telefon als
/// Blatt von unten.
Future<void> familiengruppenVerwalten(
  BuildContext context,
  Serververbindung? verbindung,
) async {
  if (verbindung == null) return;
  final blatt = _Gruppenblatt(verbindung: verbindung);
  if (MediaQuery.sizeOf(context).width >= 600) {
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(child: SingleChildScrollView(child: blatt)),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 0, 12, 12),
                child: TextButton(
                  onPressed: () => Navigator.pop(c),
                  child: Text(teilenTexte(c).schliessen),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => SingleChildScrollView(child: blatt),
  );
}

class _Gruppenblatt extends StatefulWidget {
  const _Gruppenblatt({required this.verbindung});

  final Serververbindung verbindung;

  @override
  State<_Gruppenblatt> createState() => _GruppenblattState();
}

class _GruppenblattState extends State<_Gruppenblatt> {
  List<Familiengruppe>? _gruppen;
  List<(String, String)> _konten = const [];

  /// Je Gruppe das Konto, das als nächstes dazukommen soll.
  final _wahl = <String, String>{};
  final _name = TextEditingController();
  String? _fehler;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _lade() async {
    try {
      final (g, k) = await (
        holeFamiliengruppen(widget.verbindung),
        widget.verbindung.hole('api/v1/konten/andere'),
      ).wait;
      if (!mounted) return;
      setState(() {
        _gruppen = g;
        _konten = [
          for (final x in (k['konten'] as List? ?? const []))
            if (x case {'id': final id, 'name': final name}) ('$id', '$name'),
        ];
        _fehler = null;
      });
    } on ParallelWaitError<dynamic, dynamic> {
      if (mounted) {
        setState(() => _fehler = teilenTexte(context).geteiltOffline);
      }
    }
  }

  /// Einen vergebenen Namen meldet der Server ohne ihn; [name] sagt ihn in
  /// der Sprache der App dazu.
  Future<void> _tue(Future<void> Function() schritt, {String? name}) async {
    try {
      await schritt();
    } on Serverfehler catch (e) {
      if (!mounted) return;
      setState(
        () => _fehler =
            name != null && e.status == 409 && grundAus(e) == _vergeben
            ? teilenTexte(context).familiengruppeNameVergeben(name)
            : teilenFehlertext(context, e),
      );
      return;
    } on KeineVerbindung {
      if (mounted) {
        setState(() => _fehler = teilenTexte(context).geteiltOffline);
      }
      return;
    }
    await _lade();
  }

  Future<void> _anlegen() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    await _tue(() async {
      await sendeAnGruppen(widget.verbindung, 'POST', 'api/v1/gruppen', {
        'name': name,
      });
      _name.clear();
    }, name: name);
  }

  Future<void> _umbenennen(Familiengruppe g) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _Namensdialog(g.name),
    );
    final rein = name?.trim() ?? '';
    if (rein.isEmpty || rein == g.name) return;
    await _tue(
      () => sendeAnGruppen(
        widget.verbindung,
        'PUT',
        'api/v1/gruppen/${_k(g.id)}',
        {'name': rein},
      ),
      name: rein,
    );
  }

  Future<void> _loeschen(Familiengruppe g) async {
    final t = teilenTexte(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.familiengruppeLoeschen),
        content: Text(t.familiengruppeLoeschenFrage(g.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.familiengruppeLoeschen),
          ),
        ],
      ),
    );
    if (ja != true) return;
    await _tue(
      () => sendeAnGruppen(
        widget.verbindung,
        'DELETE',
        'api/v1/gruppen/${_k(g.id)}',
      ),
    );
  }

  Widget _gruppe(BuildContext context, Familiengruppe g) {
    final t = teilenTexte(context);
    final klein = Theme.of(context).textTheme.bodySmall;
    final schon = {for (final (k, _) in g.mitglieder) k};
    final frei = [
      for (final k in _konten)
        if (!schon.contains(k.$1)) k,
    ];
    final gewaehlt = switch (_wahl[g.id]) {
      final w? when frei.any((k) => k.$1 == w) => w,
      _ => frei.firstOrNull?.$1,
    };
    final sieht = [
      for (final a in g.alben) t.familiengruppeAlbum(a),
      if (g.partner) t.familiengruppeBibliothek,
    ];
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    g.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: t.familiengruppeUmbenennen,
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _umbenennen(g),
                ),
                IconButton(
                  tooltip: t.familiengruppeLoeschen,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _loeschen(g),
                ),
              ],
            ),
            if (g.mitglieder.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(t.familiengruppeNiemand, style: klein),
              ),
            for (final (konto, name) in g.mitglieder)
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(name)),
                  IconButton(
                    tooltip: t.familiengruppeMitgliedEntfernen(name),
                    icon: const Icon(Icons.close),
                    onPressed: () => _tue(
                      () => sendeAnGruppen(
                        widget.verbindung,
                        'DELETE',
                        'api/v1/gruppen/${_k(g.id)}/mitglieder/${_k(konto)}',
                      ),
                    ),
                  ),
                ],
              ),
            if (frei.isNotEmpty)
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: gewaehlt,
                      items: [
                        for (final (id, name) in frei)
                          DropdownMenuItem(value: id, child: Text(name)),
                      ],
                      onChanged: (w) {
                        if (w != null) setState(() => _wahl[g.id] = w);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: gewaehlt == null
                        ? null
                        : () => _tue(
                            () => sendeAnGruppen(
                              widget.verbindung,
                              'PUT',
                              'api/v1/gruppen/${_k(g.id)}/mitglieder/'
                                  '${_k(gewaehlt)}',
                            ),
                          ),
                    child: Text(t.familiengruppeAufnehmen),
                  ),
                ],
              ),
            const SizedBox(height: 4),
            Text(
              sieht.isEmpty
                  ? t.familiengruppeSiehtNichts
                  : t.familiengruppeSieht(sieht.join(', ')),
              style: klein,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = teilenTexte(context);
    final gruppen = _gruppen;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.familiengruppen,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              t.familiengruppenHinweis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (gruppen == null && _fehler == null)
              const Center(child: CircularProgressIndicator())
            else if (gruppen != null) ...[
              if (gruppen.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(t.familiengruppenKeine),
                ),
              for (final g in gruppen) _gruppe(context, g),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _name,
                      maxLength: 60,
                      decoration: InputDecoration(
                        labelText: t.familiengruppeNeu,
                        counterText: '',
                      ),
                      onSubmitted: (_) => _anlegen(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _anlegen,
                    child: Text(t.familiengruppeAnlegen),
                  ),
                ],
              ),
            ],
            if (_fehler case final f?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  f,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Fragt einen neuen Namen für eine Gruppe; das Feld lebt so lange wie der
/// Dialog samt seiner Ausblendung.
class _Namensdialog extends StatefulWidget {
  const _Namensdialog(this.name);

  final String name;

  @override
  State<_Namensdialog> createState() => _NamensdialogState();
}

class _NamensdialogState extends State<_Namensdialog> {
  late final _feld = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _feld.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = teilenTexte(context);
    return AlertDialog(
      title: Text(t.familiengruppeUmbenennen),
      content: TextField(
        controller: _feld,
        autofocus: true,
        maxLength: 60,
        decoration: InputDecoration(labelText: t.familiengruppeName),
        onSubmitted: (w) => Navigator.pop(context, w),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.abbrechen),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _feld.text),
          child: Text(t.speichern),
        ),
      ],
    );
  }
}
