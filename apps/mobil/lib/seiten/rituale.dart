import 'dart:async';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/fotoritual.dart';
import 'package:uuid/uuid.dart';

import '../bilder.dart';
import '../einfuegbares_menue.dart';
import '../l10n/app_localizations.dart';
import '../rituale/ritualfoto.dart';
import '../rituale/ritualkanal.dart';
import '../rituale/ritualplan.dart';
import '../sitzung.dart';
import 'alben.dart';

/// Ein Ritual in Worten: „Sonntag um 10:00“, „Jeden Monat am 15. um 9:30“.
String ritualBeschreibung(BuildContext context, Fotoritual r) {
  final t = AppTexte.of(context);
  final sprache = Localizations.localeOf(context).toLanguageTag();
  final uhrzeit = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay(hour: r.stunde, minute: r.minute),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  switch (r.rhythmus) {
    case Ritualrhythmus.woche:
      if (r.wochentage.length == 7) return t.ritualTaeglich(uhrzeit);
      final format = r.wochentage.length == 1
          ? DateFormat.EEEE(sprache)
          : DateFormat.E(sprache);
      final tage = [for (final w in r.wochentage) format.format(_wochentag(w))];
      return t.ritualBeschreibungWoche(tage.join(', '), uhrzeit);
    case Ritualrhythmus.monat:
      return t.ritualBeschreibungMonat(r.tag, uhrzeit);
    case Ritualrhythmus.jahr:
      return t.ritualBeschreibungJahr(
        DateFormat.MMMMd(sprache).format(DateTime(2024, r.monat, r.tag)),
        uhrzeit,
      );
  }
}

/// Ein Tag mit dem Wochentag [w] (1 = Montag) – für dessen Namen.
DateTime _wochentag(int w) =>
    DateTime(2024, 1, w); // der 1.1.2024 war ein Montag

/// Die Fotorituale (#725): regelmässig dasselbe Motiv festhalten, mit
/// Erinnerung und eigenem Album.
///
/// Hier legt man sie an, ändert und beendet sie; die Erinnerung plant
/// `Ritualplaner`. Jedes Ritual zeigt seine Serie – wie viele Termine
/// hintereinander ein Foto haben – und öffnet die Kamera.
class RitualeSeite extends StatefulWidget {
  const RitualeSeite({super.key, required this.sitzung});

  final Sitzung sitzung;

  @override
  State<RitualeSeite> createState() => _RitualeSeiteState();
}

typedef _Eintrag = ({AlbumData album, Ritualstand stand, AssetData? letztes});

class _RitualeSeiteState extends State<RitualeSeite> {
  Sitzung get sitzung => widget.sitzung;

  List<_Eintrag>? _liste;
  bool? _erlaubt;
  StreamSubscription<Object?>? _abo;
  Timer? _wecker;

  late final _lebenslauf = AppLifecycleListener(onResume: _pruefeErlaubnis);

  @override
  void initState() {
    super.initState();
    _lebenslauf;
    final db = sitzung.db;
    _abo = db
        .tableUpdates(
          TableUpdateQuery.onAllTables([db.albums, db.albumAssets, db.assets]),
        )
        .listen((_) {
          _wecker?.cancel();
          _wecker = Timer(const Duration(milliseconds: 300), _lade);
        });
    _lade();
    _pruefeErlaubnis();
  }

  @override
  void dispose() {
    _wecker?.cancel();
    _abo?.cancel();
    _lebenslauf.dispose();
    super.dispose();
  }

  Future<void> _pruefeErlaubnis() async {
    final e = await Ritualkanal.erlaubt();
    if (mounted && e != _erlaubt) setState(() => _erlaubt = e);
  }

  Future<void> _lade() async {
    final db = sitzung.db;
    final stande = await ladeRituale(
      db,
      offen: sitzung.sicherung?.offeneRitualfotos ?? const [],
    );
    final alben = {for (final a in await db.ritualalben()) a.id: a};
    final liste = <_Eintrag>[];
    for (final s in stande) {
      final album = alben[s.albumId];
      if (album == null) continue;
      AssetData? letztes;
      for (final a in await db.assetsInAlbumOnce(s.albumId)) {
        if (letztes == null || a.fileCreatedAt.isAfter(letztes.fileCreatedAt)) {
          letztes = a;
        }
      }
      liste.add((album: album, stand: s, letztes: letztes));
    }
    if (mounted) setState(() => _liste = liste);
  }

  Future<void> _bearbeite([AlbumData? album]) async {
    final gespeichert = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RitualBearbeiten(sitzung: sitzung, album: album),
      ),
    );
    if (gespeichert == true) {
      unawaited(_pruefeErlaubnis());
      unawaited(Ritualplaner.aktiv?.jetzt());
    }
  }

  Future<void> _beende(AlbumData album) async {
    final t = AppTexte.of(context);
    final bote = ScaffoldMessenger.of(context);
    final ja = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.ritualBeenden),
        content: Text(t.ritualBeendenFrage(album.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.abbrechen),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.ritualBeenden),
          ),
        ],
      ),
    );
    if (ja != true) return;
    final vorher = album.ritual;
    await sitzung.db.fuehreAus(AlbumRitualSetzen(album.id, null));
    bote.showSnackBar(
      SnackBar(
        content: Text(t.ritualBeendet),
        action: SnackBarAction(
          label: t.variantenRueckgaengig,
          onPressed: () => sitzung.db.fuehreAus(
            AlbumRitualSetzen(album.id, Fotoritual.aus(vorher)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final liste = _liste;
    final e = sitzung.sicherung?.einstellungen;
    final hinweise = <Widget>[
      if (_erlaubt == false && (liste?.isNotEmpty ?? false))
        _Hinweis(
          symbol: Icons.notifications_off_outlined,
          text: t.ritualMitteilungenAus,
          knopf: t.ritualMitteilungenErlauben,
          beiKnopf: () async {
            await Ritualkanal.erlaube(einstellungen: true);
            await _pruefeErlaubnis();
            unawaited(Ritualplaner.aktiv?.jetzt(erzwingen: true));
          },
        ),
      if (e != null && !e.an)
        _Hinweis(symbol: Icons.backup_outlined, text: t.ritualSicherungAus)
      else if (e != null && e.alben.isNotEmpty)
        _Hinweis(symbol: Icons.backup_outlined, text: t.ritualSicherungAlben),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t.bibRituale)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _bearbeite,
        icon: const Icon(Icons.add),
        label: Text(t.ritualNeu),
      ),
      body: liste == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                ...hinweise,
                if (liste.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      t.ritualeLeer,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                for (final x in liste)
                  _RitualKarte(
                    sitzung: sitzung,
                    eintrag: x,
                    bearbeiten: () => _bearbeite(x.album),
                    beenden: () => _beende(x.album),
                    // Das Foto wartet auf die Sicherung; die Kopie ändert
                    // sich dabei noch nicht.
                    aufgenommen: _lade,
                  ),
              ],
            ),
    );
  }
}

class _Hinweis extends StatelessWidget {
  const _Hinweis({
    required this.symbol,
    required this.text,
    this.knopf,
    this.beiKnopf,
  });

  final IconData symbol;
  final String text;
  final String? knopf;
  final VoidCallback? beiKnopf;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: ListTile(
      leading: Icon(symbol),
      title: Text(text),
      trailing: knopf == null
          ? null
          : TextButton(onPressed: beiKnopf, child: Text(knopf!)),
    ),
  );
}

enum _Aktion { album, bearbeiten, beenden }

class _RitualKarte extends StatelessWidget {
  const _RitualKarte({
    required this.sitzung,
    required this.eintrag,
    required this.bearbeiten,
    required this.beenden,
    required this.aufgenommen,
  });

  final Sitzung sitzung;
  final _Eintrag eintrag;
  final VoidCallback bearbeiten;
  final VoidCallback beenden;
  final VoidCallback aufgenommen;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final s = eintrag.stand;
    final jetzt = DateTime.now();
    final serie = s.serie(jetzt);
    final naechster = s.ritual.naechsterTermin(jetzt);
    final uhrzeit = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(naechster),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final stand = s.ritual.istTermintag(jetzt) && s.heuteErledigt(jetzt)
        ? t.ritualHeuteErledigt
        : t.ritualNaechstes(
            DateFormat.MMMEd(sprache).format(naechster),
            uhrzeit,
          );
    final letztes = eintrag.letztes;
    void oeffneAlbum() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AlbumSeite(sitzung: sitzung, album: eintrag.album),
      ),
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: oeffneAlbum,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 64,
                  child: Miniatur(
                    paths: sitzung.paths,
                    relativ: letztes?.thumbnailRelativePath,
                    zeile: letztes == null ? null : Rasterzeile.aus(letztes),
                    herz: false,
                    format: false,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eintrag.album.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(ritualBeschreibung(context, s.ritual)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.local_fire_department_outlined,
                          size: 18,
                          color: serie > 0
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).disabledColor,
                        ),
                        const SizedBox(width: 4),
                        Flexible(child: Text(t.ritualSerie(serie))),
                      ],
                    ),
                    Text(stand, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: t.ritualFotoAufnehmen,
                icon: const Icon(Icons.photo_camera_outlined),
                onPressed: () async {
                  await nimmRitualfotoAuf(context, sitzung, eintrag.album.id);
                  aufgenommen();
                },
              ),
              PopupMenuButton<_Aktion>(
                onSelected: (a) => switch (a) {
                  _Aktion.album => oeffneAlbum(),
                  _Aktion.bearbeiten => bearbeiten(),
                  _Aktion.beenden => beenden(),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _Aktion.album,
                    child: Text(t.ritualAlbumOeffnen),
                  ),
                  PopupMenuItem(
                    value: _Aktion.bearbeiten,
                    child: Text(t.ritualBearbeiten),
                  ),
                  PopupMenuItem(
                    value: _Aktion.beenden,
                    child: Text(t.ritualBeenden),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ein Ritual anlegen oder ändern: das Album, wie oft und um wie viel Uhr.
///
/// Neu gehört es zu einem neuen Album mit dem eingegebenen Namen oder zu
/// einem vorhandenen ohne Ritual. Geändert bleibt das Album dasselbe.
class RitualBearbeiten extends StatefulWidget {
  const RitualBearbeiten({super.key, required this.sitzung, this.album});

  final Sitzung sitzung;

  /// Das Album eines bestehenden Rituals; `null` für ein neues.
  final AlbumData? album;

  @override
  State<RitualBearbeiten> createState() => _RitualBearbeitenState();
}

class _RitualBearbeitenState extends State<RitualBearbeiten> {
  final _name = TextEditingController();
  List<AlbumData> _alben = const [];

  /// Das gewählte vorhandene Album; `null` heisst neu anlegen.
  String? _albumId;
  late Ritualrhythmus _rhythmus;
  late Set<int> _wochentage;
  late int _tag;
  late int _monat;
  late TimeOfDay _uhr;
  String? _fehler;
  var _speichert = false;

  @override
  void initState() {
    super.initState();
    final heute = DateTime.now();
    final r = Fotoritual.aus(widget.album?.ritual);
    _rhythmus = r?.rhythmus ?? Ritualrhythmus.woche;
    _wochentage = {...?r?.wochentage};
    if (_wochentage.isEmpty) _wochentage = {heute.weekday};
    _tag = r == null || r.rhythmus == Ritualrhythmus.woche ? heute.day : r.tag;
    _monat = r?.rhythmus == Ritualrhythmus.jahr ? r!.monat : heute.month;
    _uhr = r == null
        ? const TimeOfDay(hour: 10, minute: 0)
        : TimeOfDay(hour: r.stunde, minute: r.minute);
    if (widget.album == null) {
      widget.sitzung.db.alleAlben().then((alben) {
        if (!mounted) return;
        setState(
          () => _alben = [
            for (final a in alben)
              if (a.ritual == null) a,
          ],
        );
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Fotoritual _ritual() => switch (_rhythmus) {
    Ritualrhythmus.woche => Fotoritual.woechentlich(
      _wochentage,
      stunde: _uhr.hour,
      minute: _uhr.minute,
    ),
    Ritualrhythmus.monat => Fotoritual.monatlich(
      _tag,
      stunde: _uhr.hour,
      minute: _uhr.minute,
    ),
    Ritualrhythmus.jahr => Fotoritual.jaehrlich(
      _monat,
      // Der 31. passt nicht in jeden Monat: dann sein letzter Tag.
      _tag.clamp(1, DateTime(2024, _monat + 1, 0).day),
      stunde: _uhr.hour,
      minute: _uhr.minute,
    ),
  };

  Future<void> _speichere() async {
    final t = AppTexte.of(context);
    final neu = widget.album == null && _albumId == null;
    final name = _name.text.trim();
    if (neu && name.isEmpty) {
      setState(() => _fehler = t.ritualNameFehlt);
      return;
    }
    if (_rhythmus == Ritualrhythmus.woche && _wochentage.isEmpty) {
      setState(() => _fehler = t.ritualTageFehlen);
      return;
    }
    setState(() {
      _fehler = null;
      _speichert = true;
    });
    final navigator = Navigator.of(context);
    final bote = ScaffoldMessenger.of(context);
    final db = widget.sitzung.db;
    var id = widget.album?.id ?? _albumId;
    if (id == null) {
      id = const Uuid().v4();
      await db.fuehreAus(AlbumAnlegen(id, name, DateTime.now()));
    }
    await db.fuehreAus(AlbumRitualSetzen(id, _ritual()));
    // Die kleinste eigene Frage nach den Mitteilungen: erst, wenn es etwas
    // zu erinnern gibt.
    await Ritualkanal.erlaube();
    bote.showSnackBar(SnackBar(content: Text(t.ritualGespeichert)));
    navigator.pop(true);
  }

  Future<void> _waehleUhr() async {
    final u = await showTimePicker(context: context, initialTime: _uhr);
    if (u != null) setState(() => _uhr = u);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final sprache = Localizations.localeOf(context).toLanguageTag();
    final album = widget.album;
    final uhrzeit = MaterialLocalizations.of(context).formatTimeOfDay(
      _uhr,
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final tageImMonat = _rhythmus == Ritualrhythmus.jahr
        ? DateTime(2024, _monat + 1, 0).day
        : 31;
    return Scaffold(
      appBar: AppBar(
        title: Text(album == null ? t.ritualNeu : t.ritualBearbeiten),
        actions: [
          TextButton(
            onPressed: _speichert ? null : _speichere,
            child: Text(t.speichern),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (album != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.photo_album_outlined),
              title: Text(album.name),
              subtitle: Text(t.ritualAlbum),
            )
          else ...[
            DropdownButtonFormField<String?>(
              initialValue: _albumId,
              decoration: InputDecoration(labelText: t.ritualAlbum),
              items: [
                DropdownMenuItem(value: null, child: Text(t.ritualNeuesAlbum)),
                for (final a in _alben)
                  DropdownMenuItem(
                    value: a.id,
                    child: Text(a.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _albumId = v),
            ),
            if (_albumId == null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                contextMenuBuilder: einfuegbaresMenue,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: t.ritualName,
                  hintText: t.ritualNameBeispiel,
                ),
              ),
            ],
          ],
          const SizedBox(height: 20),
          Text(t.ritualRhythmus, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<Ritualrhythmus>(
            segments: [
              ButtonSegment(
                value: Ritualrhythmus.woche,
                label: Text(t.ritualWoechentlich),
              ),
              ButtonSegment(
                value: Ritualrhythmus.monat,
                label: Text(t.ritualMonatlich),
              ),
              ButtonSegment(
                value: Ritualrhythmus.jahr,
                label: Text(t.ritualJaehrlich),
              ),
            ],
            selected: {_rhythmus},
            onSelectionChanged: (s) => setState(() => _rhythmus = s.single),
          ),
          const SizedBox(height: 16),
          switch (_rhythmus) {
            Ritualrhythmus.woche => Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var w = 1; w <= 7; w++)
                  FilterChip(
                    label: Text(DateFormat.E(sprache).format(_wochentag(w))),
                    selected: _wochentage.contains(w),
                    onSelected: (an) => setState(
                      () => an ? _wochentage.add(w) : _wochentage.remove(w),
                    ),
                  ),
              ],
            ),
            Ritualrhythmus.monat => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: _tag,
                  decoration: InputDecoration(labelText: t.ritualTag),
                  items: [
                    for (var d = 1; d <= 31; d++)
                      DropdownMenuItem(value: d, child: Text('$d.')),
                  ],
                  onChanged: (d) => setState(() => _tag = d ?? _tag),
                ),
                if (_tag > 28)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      t.ritualTagHinweis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
            Ritualrhythmus.jahr => Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _tag.clamp(1, tageImMonat),
                    decoration: InputDecoration(labelText: t.ritualTag),
                    items: [
                      for (var d = 1; d <= tageImMonat; d++)
                        DropdownMenuItem(value: d, child: Text('$d.')),
                    ],
                    onChanged: (d) => setState(() => _tag = d ?? _tag),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<int>(
                    initialValue: _monat,
                    decoration: InputDecoration(labelText: t.ritualMonat),
                    items: [
                      for (var m = 1; m <= 12; m++)
                        DropdownMenuItem(
                          value: m,
                          child: Text(
                            DateFormat.MMMM(sprache).format(DateTime(2024, m)),
                          ),
                        ),
                    ],
                    onChanged: (m) => setState(() {
                      _monat = m ?? _monat;
                      _tag = _tag.clamp(1, DateTime(2024, _monat + 1, 0).day);
                    }),
                  ),
                ),
              ],
            ),
          },
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: Text(t.ritualUhrzeit),
            trailing: Text(
              uhrzeit,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            onTap: _waehleUhr,
          ),
          if (_fehler case final f?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                f,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            t.ritualErklaerung,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
