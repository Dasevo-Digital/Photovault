part of '../database.dart';

/// Personen, Gesichter und die lernende Wiedererkennung.
extension PersonenAbfragen on AppDatabase {
  // -----------------------------------------------------------------------
  // Personen / Gesichter
  // -----------------------------------------------------------------------

  Stream<List<PersonData>> watchPeople() => select(people).watch();

  /// Dasselbe als einmalige Abfrage – siehe [alleTags].
  Future<List<PersonData>> allePersonen() => select(people).get();

  /// Wie viele Personen angelegt sind – für die Zahl am Reiter.
  ///
  /// Als Zählung und nicht über [watchPeople]: Ein zweiter Beobachter auf
  /// derselben Tabelle würde bei jeder Zuordnung den ganzen Bildschirm neu
  /// aufbauen, samt der 200 Gesichtskacheln darunter – genau das, was das
  /// stückweise Entfernen im Raster gerade vermeidet.
  /// Wie viele Aufnahmen jede Person zeigt (Gesichter je Aufnahme einmal
  /// gezählt), nach Kennung – für Listen, die keine Kopie halten.
  Future<Map<String, int>> personenAnzahlen() async {
    final n = faces.assetId.count(distinct: true);
    final q =
        selectOnly(
            faces,
          ).join([innerJoin(assets, assets.id.equalsExp(faces.assetId))])
          ..addColumns([faces.personId, n])
          ..where(
            faces.personId.isNotNull() &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false),
          )
          ..groupBy([faces.personId]);
    return {for (final z in await q.get()) z.read(faces.personId)!: z.read(n)!};
  }

  Future<int> countPeople() async {
    final anzahl = people.id.count();
    final row = await (selectOnly(people)..addColumns([anzahl])).getSingle();
    return row.read(anzahl) ?? 0;
  }

  Stream<PersonData?> watchPerson(String id) =>
      (select(people)..where((t) => t.id.equals(id))).watchSingleOrNull();

  Future<void> createPerson(PeopleCompanion person) =>
      into(people).insert(person);

  Future<void> insertFace(FacesCompanion face) => into(faces).insert(face);

  /// Der Verbund eines Gesichts mit seiner Aufnahme, wo die Aufnahme nur
  /// filtert (Papierkorb, gesperrter Ordner) und allein das Gesicht
  /// gelesen wird (#650).
  ///
  /// Ohne `useColumns: false` nimmt drift jede Spalte der Aufnahme mit ins
  /// SELECT – darunter Texterkennung, Transkript und Beschreibungen – und
  /// baut je Gesicht eine [AssetData], die niemand ansieht. Ein
  /// Clustering-Lauf über 60.000 offene Gesichter schob so 60.000 volle
  /// Fotozeilen über die Grenze des Datenbank-Isolats, und jedes Öffnen
  /// einer grossen Person ebenso viele, wie sie Gesichter hat.
  Join get _nurAlsFilterAufnahme =>
      innerJoin(assets, assets.id.equalsExp(faces.assetId), useColumns: false);

  /// Unbenannte Gesichter für den "Unbenannte Gesichter"-Tab – über einen
  /// Join gegen Assets gefiltert, damit Gesichter aus gelöschten oder
  /// gesperrten Fotos dort nicht auftauchen (sonst würde ein Foto-Crop aus
  /// dem gesperrten Ordner beiläufig sichtbar, obwohl das zugehörige Foto
  /// selbst versteckt ist).
  Future<List<FaceData>> unassignedFaces({int limit = 200}) async {
    final query = select(faces).join([_nurAlsFilterAufnahme])
      ..where(
        faces.personId.isNull() &
            faces.isIgnored.equals(false) &
            assets.isTrashed.equals(false) &
            assets.isLocked.equals(false),
      )
      ..limit(limit);
    final rows = await query.get();
    return rows.map((r) => r.readTable(faces)).toList();
  }

  /// Unlimitierte Variante von [unassignedFaces] – ein vollständiger
  /// Clustering-Lauf (siehe face_clustering_service.dart) braucht alle
  /// unzugeordneten Gesichter, nicht nur die ersten 200 (Standard-Limit für
  /// die Rasteransicht im "Unbenannte Gesichter"-Tab).
  Future<List<FaceData>> allUnassignedFaces() async {
    final query = select(faces).join([_nurAlsFilterAufnahme])
      ..where(
        faces.personId.isNull() &
            faces.isIgnored.equals(false) &
            assets.isTrashed.equals(false) &
            assets.isLocked.equals(false),
      );
    final rows = await query.get();
    return rows.map((r) => r.readTable(faces)).toList();
  }

  /// Beiseitegelegte Gesichter für den Tab „Ignoriert" – dieselbe
  /// Absicherung über Assets wie [unassignedFaces], damit auch hier kein
  /// Ausschnitt aus einem gesperrten Foto sichtbar wird.
  Future<List<FaceData>> ignoredFaces({int limit = 200}) async {
    final query = select(faces).join([_nurAlsFilterAufnahme])
      ..where(
        faces.isIgnored.equals(true) &
            assets.isTrashed.equals(false) &
            assets.isLocked.equals(false),
      )
      ..limit(limit);
    final rows = await query.get();
    return rows.map((r) => r.readTable(faces)).toList();
  }

  /// Wie viele Gesichter insgesamt beiseitegelegt sind – für die Zahl am
  /// Tab, damit auch jenseits des Anzeigelimits von 200 ersichtlich ist,
  /// wie viel dort liegt.
  Future<int> ignoredFacesCount() async {
    final anzahl = faces.id.count();
    final query =
        selectOnly(
            faces,
          ).join([innerJoin(assets, assets.id.equalsExp(faces.assetId))])
          ..addColumns([anzahl])
          ..where(
            faces.isIgnored.equals(true) &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false),
          );
    final row = await query.getSingle();
    return row.read(anzahl) ?? 0;
  }

  /// Löscht mehrere Erkennungen auf einmal und liefert die Pfade ihrer
  /// Ausschnitte – für „Alle unbenannten Erkennungen löschen“ und die
  /// unbenannten eines Fotos (Issue #192).
  ///
  /// Ein Profilbild aus einem der Ausschnitte zeigte danach ins Leere: Ein
  /// anderes Gesicht der Person übernimmt, sonst keins. Fest geordnet,
  /// damit jedes Gerät, das den Befehl anwendet, dasselbe wählt.
  Future<List<String>> loescheGesichter(List<String> faceIds) =>
      transaction(() async {
        final pfade = <String>[];
        // In Stücken: SQLite nimmt nicht beliebig viele Platzhalter.
        for (var i = 0; i < faceIds.length; i += 500) {
          final ende = i + 500 < faceIds.length ? i + 500 : faceIds.length;
          final stueck = faceIds.sublist(i, ende);
          final vorher = await (select(
            faces,
          )..where((t) => t.id.isIn(stueck))).get();
          await (delete(faces)..where((t) => t.id.isIn(stueck))).go();
          for (final f in vorher) {
            if (f.cropRelativePath != null) pfade.add(f.cropRelativePath!);
          }
        }
        if (pfade.isEmpty) return pfade;
        final weg = pfade.toSet();
        for (final p in await select(people).get()) {
          if (!weg.contains(p.coverFaceCropPath)) continue;
          final ersatz =
              await (select(faces)
                    ..where(
                      (t) =>
                          t.personId.equals(p.id) &
                          t.cropRelativePath.isNotNull(),
                    )
                    ..orderBy([(t) => OrderingTerm.asc(t.id)])
                    ..limit(1))
                  .getSingleOrNull();
          await (update(people)..where((t) => t.id.equals(p.id))).write(
            PeopleCompanion(coverFaceCropPath: Value(ersatz?.cropRelativePath)),
          );
        }
        return pfade;
      });

  /// Nimmt Gesichtern ihre Person, ohne sie zu löschen – sie landen
  /// wieder unter „Unbenannte Gesichter".
  ///
  /// Für die falsch zugeordnete Erkennung: Sie zu löschen wäre zu viel
  /// (die Stelle IST ein Gesicht), sie beiseitezulegen auch (man will sie
  /// ja richtig benennen).
  ///
  /// Merkt sich dabei, dass das Gesicht nicht diese Person ist (#626) –
  /// siehe [_merkeNichtDiesePerson]. Ohne das ordnete der nächste Lauf mit
  /// „alle“ es derselben Person gleich wieder zu, „Weitere Fotos“ legte es
  /// ihr erneut vor, und die Personenauswahl schlug sie vor.
  ///
  /// **Mehrere auf einmal** (#652) – für „Unpassende Gesichter“, wo oft
  /// dutzende Fremde zugleich gehen. Einzeln las jedes Lösen alle
  /// Gesichter der Person samt Einbettung, bildete daraus ihren Kern und
  /// weckte mit seiner Transaktion jeden Beobachter auf Gesichter und
  /// Personen: 50 Fremde unter 3.000 Gesichtern hiessen 150.000 gelesene
  /// Zeilen und 50 Neuberechnungen der offenen Ansichten. Jetzt wird der
  /// Kern je Person einmal gebildet, und alles steht in einer Transaktion.
  ///
  /// Der Kern ist der **ohne alle** gelösten Gesichter. Einzeln nacheinander
  /// mass das erste Gesicht an einem Kern, in dem die übrigen Fremden noch
  /// steckten – es schien der Person ähnlicher, als es nach dem Lösen ist,
  /// und ging womöglich mit zu hohem Wert in ihre Schwelle ein. Hier zählt,
  /// woran der nächste Lauf es misst: der Kern danach.
  Future<void> loeseZuordnungen(List<String> faceIds) => transaction(() async {
    if (faceIds.isEmpty) return;
    final jePerson = <String, List<FaceData>>{};
    for (final stueck in inStuecken(faceIds)) {
      for (final g in await (select(
        faces,
      )..where((t) => t.id.isIn(stueck))).get()) {
        if (g.personId case final person?) {
          (jePerson[person] ??= []).add(g);
        }
      }
    }
    for (final MapEntry(key: person, value: gesichter) in jePerson.entries) {
      await _merkeNichtDiesePerson(person, gesichter);
    }
    for (final stueck in inStuecken(faceIds)) {
      await (update(faces)..where((t) => t.id.isIn(stueck))).write(
        const FacesCompanion(
          personId: Value(null),
          automatischZugeordnet: Value(false),
        ),
      );
    }
  });

  /// Hält fest, dass [gesichter] nicht [personId] sind – als Ablehnung wie
  /// in den Vorschlagslisten, mit der Ähnlichkeit zum Kern der Person ohne
  /// sie alle.
  ///
  /// Nur, wo diese Ähnlichkeit die Schwelle der Person erreicht, das
  /// Gesicht also wieder vorgeschlagen würde. Genau diese Fälle braucht die
  /// gelernte Schwelle ([leiteSchwelleAb]); eine Ablehnung weit darunter
  /// sagt über sie nichts, rückte sie aber womöglich nach unten – und
  /// ohne Kern (keine bestätigten Gesichter ausser diesen) gibt es nichts
  /// zu vergleichen. Verglichen wird gegen dieselben Einbettungen wie in
  /// der Wiedererkennung: nur die bestätigten.
  Future<void> _merkeNichtDiesePerson(
    String personId,
    List<FaceData> gesichter,
  ) async {
    if (gesichter.every((g) => g.embedding == null)) return;
    final person = await (select(
      people,
    )..where((t) => t.id.equals(personId))).getSingleOrNull();
    if (person == null) return;
    final weg = {for (final g in gesichter) g.id};
    final bekannt = [
      for (final f in await facesForPerson(personId))
        if (!weg.contains(f.id) &&
            !f.automatischZugeordnet &&
            f.embedding != null)
          floatsFromEmbeddingBlob(f.embedding!),
    ];
    if (bekannt.isEmpty) return;
    final kern = meanNormalizedEmbedding(bekannt);
    final allgemein = await faceSimilarityThresholdWert();
    final schwelle = person.similarityThreshold ?? allgemein;
    final abgelehnt = <({String faceId, bool accepted, double similarity})>[];
    for (final g in gesichter) {
      final eigene = g.embedding;
      if (eigene == null) continue;
      final wert = cosineSimilarity(floatsFromEmbeddingBlob(eigene), kern);
      if (wert < schwelle) continue;
      abgelehnt.add((faceId: g.id, accepted: false, similarity: wert));
    }
    await merkeGesichtsEntscheidungen(
      personId,
      abgelehnt,
      allgemeineSchwelle: allgemein,
    );
  }

  /// Legt alle noch unbenannten Gesichter auf einen Schlag beiseite und
  /// liefert, wie viele es waren.
  ///
  /// Für den Fall, dass die Erkennung überwiegend Unbrauchbares gefunden
  /// hat – Plakate, Statuen, Passanten. Von Hand wären das hunderte Klicks;
  /// danach holt man sich unter „Ignoriert" die wenigen zurück, die man
  /// wirklich benennen will.
  ///
  /// Bereits benannte Gesichter bleiben unberührt: Sie sind ja gerade das
  /// Ergebnis der Arbeit, die hier nicht verloren gehen darf.
  Future<int> ignoriereAlleUnbenannten() async {
    final betroffen = await allUnassignedFaces();
    if (betroffen.isEmpty) return 0;
    await setFacesIgnored([for (final f in betroffen) f.id], true);
    return betroffen.length;
  }

  /// Die Kennungen aller unbenannten Erkennungen, auch der
  /// beiseitegelegten – was „Alle unbenannten Erkennungen löschen“ trifft.
  /// Ohne Papierkorb und gesperrten Ordner, wie überall bei den Gesichtern.
  ///
  /// Für den Befehl [GesichterLoeschen]: Er nennt die Gesichter beim
  /// Namen, damit er auf jeder Kopie dasselbe löscht.
  ///
  /// Anders als das Beiseitelegen ist das Löschen **nicht dauerhaft**: Der
  /// nächste Gesichts-Scan findet dieselben Stellen wieder und legt sie neu
  /// an. Dafür wird der Platz auf der Platte frei. Beiseitegelegte gehören
  /// dazu: Wer „alle Erkennungen löschen“ wählt, meint auch die, die schon
  /// aussortiert waren.
  Future<List<String>> unbenannteErkennungen() async {
    final query =
        selectOnly(
            faces,
          ).join([innerJoin(assets, assets.id.equalsExp(faces.assetId))])
          ..addColumns([faces.id])
          ..where(
            faces.personId.isNull() &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false),
          );
    return [for (final r in await query.get()) r.read(faces.id)!];
  }

  /// Wie viele unbenannte Erkennungen es insgesamt gibt – für die Zahlen in
  /// der Rückfrage, die über das Anzeigelimit von 200 hinausgeht.
  Future<int> unassignedFacesCount() async {
    final anzahl = faces.id.count();
    final query =
        selectOnly(
            faces,
          ).join([innerJoin(assets, assets.id.equalsExp(faces.assetId))])
          ..addColumns([anzahl])
          ..where(
            faces.personId.isNull() &
                faces.isIgnored.equals(false) &
                assets.isTrashed.equals(false) &
                assets.isLocked.equals(false),
          );
    return (await query.getSingle()).read(anzahl) ?? 0;
  }

  /// Legt Gesichter beiseite bzw. holt sie zurück.
  ///
  /// Beim Beiseitelegen wird eine bestehende Personen-Zuordnung entfernt:
  /// Ein Gesicht, das noch als „Anna" zählte und zugleich ignoriert wäre,
  /// hinge zwischen beiden Zuständen – es erschiene weiter in Annas Fotos,
  /// wäre aber unter „Ignoriert" gelistet.
  Future<void> setFacesIgnored(List<String> faceIds, bool ignoriert) async {
    if (faceIds.isEmpty) return;
    await (update(faces)..where((t) => t.id.isIn(faceIds))).write(
      FacesCompanion(
        isIgnored: Value(ignoriert),
        personId: ignoriert ? const Value(null) : const Value.absent(),
      ),
    );
  }

  /// Alle erkannten (und ggf. manuell hinzugefügten) Gesichter eines
  /// einzelnen Fotos – für die Foto-Detailansicht mit Gesichts-Overlay.
  Future<List<FaceData>> facesForAsset(String assetId) =>
      (select(faces)..where((t) => t.assetId.equals(assetId))).get();

  /// Alle Gesichter als ganze Zeilen, samt Einbettung. Die
  /// Integritätsprüfung nimmt seit #650 [gesichtsausschnitte].
  Future<List<FaceData>> allFaces() => select(faces).get();

  /// Je Gesicht mit Ausschnitt dessen Pfad – was die Integritätsprüfung
  /// von den Gesichtern braucht (#650). Mit [allFaces] brachte sie dafür
  /// jedes Gesicht der Bibliothek samt seiner Einbettung mit.
  Future<List<({String faceId, String pfad})>> gesichtsausschnitte() async {
    final abfrage = selectOnly(faces)
      ..addColumns([faces.id, faces.cropRelativePath])
      ..where(faces.cropRelativePath.isNotNull());
    return [
      for (final z in await abfrage.get())
        (faceId: z.read(faces.id)!, pfad: z.read(faces.cropRelativePath)!),
    ];
  }

  /// Alle Gesichter, die bereits einer bestimmten Person zugeordnet sind –
  /// z.B. um in der Personen-Detailansicht ein anderes Profilbild auswählen
  /// zu lassen. Ebenfalls ohne gelöschte/gesperrte Fotos (siehe
  /// [unassignedFaces]), sonst ließe sich darüber ein Profilbild aus einem
  /// gesperrten Foto auswählen.
  /// Alle Einbettungen zugeordneter Gesichter, in EINER Abfrage.
  ///
  /// Für den Personenvorschlag. [facesForPerson] daneben zu benutzen hiesse
  /// eine Abfrage je Person – bei 39 Personen also 39 Abfragen, jedes Mal,
  /// wenn jemand ein Gesicht antippt. An der gewachsenen Bibliothek sind es
  /// so 2060 Zeilen zu je 512 Byte, zusammen ein Megabyte.
  ///
  /// Gesperrte und gelöschte Aufnahmen bleiben draussen – aus demselben
  /// Grund wie bei [facesForPerson]: Sonst schlüge die App einen Namen vor,
  /// der aus einem Foto stammt, das der Benutzer gerade weggeschlossen hat.
  ///
  /// **Ohne die ungeprüften automatischen Zuordnungen** (#626): Sie sind
  /// eine Vermutung der Wiedererkennung, kein Wissen über die Person. Zählten
  /// sie mit, verstärkte sich jeder Fehlgriff selbst – ein fremdes Gesicht
  /// unter einer Person zog beim nächsten Lauf seine Doppelgänger nach, und die
  /// nächsten deren. Erst bestätigt zählt ein Gesicht.
  Future<List<({String personId, Uint8List vektor})>>
  einbettungenZugeordneterGesichter() async {
    // Nur die beiden Spalten, die gebraucht werden (#638). Als ganze Zeilen
    // kam jedes bestätigte Gesicht samt Ausschnitt, Kasten und Vorschlag
    // und dazu die volle Zeile seiner Aufnahme – ein Foto mit fünf
    // Gesichtern fünfmal. Am Server hielt das bei jedem Öffnen von
    // „Personen“ im Browser das Haupt-Isolat auf, am Handy jedes Öffnen
    // der Personenseite, dazu jeder Lauf der Wiedererkennung.
    final abfrage = selectOnly(faces).join([_nurAlsFilterAufnahme])
      ..addColumns([faces.personId, faces.embedding])
      ..where(
        faces.personId.isNotNull() &
            faces.embedding.isNotNull() &
            faces.automatischZugeordnet.equals(false) &
            assets.isTrashed.equals(false) &
            assets.isLocked.equals(false),
      );
    return [
      for (final z in await abfrage.get())
        (personId: z.read(faces.personId)!, vektor: z.read(faces.embedding)!),
    ];
  }

  /// Die Gesichter von [personId], die die Wiedererkennung ohne Rückfrage
  /// zugeordnet hat und die noch niemand bestätigt hat – je Aufnahme ihre
  /// Kennungen. Für das Zeichen an den Fotos der Personenseite (PER-074).
  Stream<Map<String, List<String>>> watchAutomatischZugeordnete(
    String personId,
  ) {
    final abfrage = selectOnly(faces)
      ..addColumns([faces.id, faces.assetId])
      ..where(
        faces.personId.equals(personId) &
            faces.automatischZugeordnet.equals(true),
      );
    return abfrage.watch().map((zeilen) {
      final jeAufnahme = <String, List<String>>{};
      for (final z in zeilen) {
        final String aufnahme = z.read(faces.assetId)!;
        final String gesicht = z.read(faces.id)!;
        (jeAufnahme[aufnahme] ??= <String>[]).add(gesicht);
      }
      return jeAufnahme;
    });
  }

  Future<List<FaceData>> facesForPerson(String personId) async {
    final query = select(faces).join([_nurAlsFilterAufnahme])
      ..where(
        faces.personId.equals(personId) &
            assets.isTrashed.equals(false) &
            assets.isLocked.equals(false),
      );
    final rows = await query.get();
    return rows.map((r) => r.readTable(faces)).toList();
  }

  /// Benannte Personen, die auf diesem Foto erkannt wurden (über die
  /// zugeordneten Gesichter) – für die "Personen"-Sektion der Info-Ansicht.
  Future<List<PersonData>> peopleForAsset(String assetId) async {
    final query = select(people).join([
      innerJoin(faces, faces.personId.equalsExp(people.id)),
    ])..where(faces.assetId.equals(assetId));
    final rows = await query.get();
    final seen = <String>{};
    final result = <PersonData>[];
    for (final row in rows) {
      final person = row.readTable(people);
      if (seen.add(person.id)) result.add(person);
    }
    return result;
  }

  /// Gesichter ohne berechnete Schärfe – für den Nachlauf nach Schema 61.
  ///
  /// Nur solche mit gespeichertem Ausschnitt: Ohne ihn gäbe es nichts zu
  /// messen, und sie stünden bei jedem Lauf erneut in der Liste.
  Future<List<FaceData>> gesichterOhneSchaerfe() async {
    final zeilen = await (select(
      faces,
    ).join([_nurAlsFilterAufnahme])..where(_schaerfeOffen)).get();
    return [for (final z in zeilen) z.readTable(faces)];
  }

  /// Zählvariante von [gesichterOhneSchaerfe].
  Future<int> countGesichterOhneSchaerfe() async {
    final abfrage =
        selectOnly(
            faces,
          ).join([innerJoin(assets, assets.id.equalsExp(faces.assetId))])
          ..addColumns([faces.id.count()])
          ..where(_schaerfeOffen);
    final zeile = await abfrage.getSingle();
    return zeile.read(faces.id.count()) ?? 0;
  }

  /// Wessen Schärfe noch aussteht.
  ///
  /// **Gesperrte Aufnahmen bleiben draussen.** Ihr Ausschnitt liegt als
  /// Chiffrat auf der Platte; `decodeImage` gibt dafür `null` zurück, der
  /// Wert bliebe leer, und die Aufgabe fände dieselben Gesichter beim
  /// nächsten Lauf wieder. Eine Hintergrundaufgabe, die dauerhaft „noch N
  /// offen" meldet und nie fertig wird, ist schlimmer als eine, die es gar
  /// nicht gibt – und die Zahl gehört ausserdem zu den Auskünften, die der
  /// gesperrte Ordner nicht geben soll.
  Expression<bool> get _schaerfeOffen =>
      faces.schaerfe.isNull() &
      faces.cropRelativePath.isNotNull() &
      assets.isLocked.equals(false);

  /// Trägt einen neu gezeichneten Ausschnitt samt seiner Schärfe ein.
  ///
  /// Liegt er unter einem neuen Pfad (#459), ziehen die Profilbilder mit,
  /// die auf den alten zeigten – sie zeigten sonst auf eine Datei, die es
  /// nicht mehr gibt.
  Future<void> setzeGesichtsausschnitt(
    String faceId,
    String pfad, {
    double? schaerfe,
  }) => transaction(() async {
    final alt = (await (select(
      faces,
    )..where((f) => f.id.equals(faceId))).getSingleOrNull())?.cropRelativePath;
    await (update(faces)..where((f) => f.id.equals(faceId))).write(
      FacesCompanion(
        cropRelativePath: Value(pfad),
        schaerfe: schaerfe == null ? const Value.absent() : Value(schaerfe),
      ),
    );
    if (alt == null || alt == pfad) return;
    await (update(people)..where((t) => t.coverFaceCropPath.equals(alt))).write(
      PeopleCompanion(coverFaceCropPath: Value(pfad)),
    );
  });

  Future<void> setzeGesichtsschaerfe(String faceId, double wert) =>
      (update(faces)..where((f) => f.id.equals(faceId))).write(
        FacesCompanion(schaerfe: Value(wert)),
      );

  /// Gesichter, fuer die noch kein Vorschlag gerechnet wurde.
  ///
  /// [alle] nimmt auch die schon geprueften wieder mit – der Weg, nachdem
  /// neue Personen benannt wurden: Ein Gesicht, zu dem es vor einem Monat
  /// keinen Kern gab, kann heute einen haben.
  ///
  /// [beiseite] entscheidet ueber die 14.065 beiseitegelegten. Sie sind
  /// standardmaessig **draussen**: Wer sie weggelegt hat, hat entschieden,
  /// und dieselbe Frage von selbst noch einmal zu stellen waere keine
  /// Hilfe, sondern Widerspruch. Als ausdruecklicher Durchgang lohnt es
  /// sich trotzdem – an der echten Bibliothek liegen dort 960 Gesichter,
  /// die heute ueber der Schwelle einer inzwischen benannten Person
  /// liegen.
  Expression<bool> _wiedererkennungOffen({
    required bool alle,
    required bool beiseite,
  }) =>
      faces.personId.isNull() &
      faces.embedding.isNotNull() &
      (beiseite
          ? const CustomExpression<bool>('1')
          : faces.isIgnored.equals(false)) &
      (alle
          ? const CustomExpression<bool>('1')
          : faces.vorschlagGeprueftAm.isNull());

  Future<List<FaceData>> gesichterFuerWiedererkennung({
    bool alle = false,
    bool beiseite = false,
  }) async {
    final zeilen =
        await (select(faces).join([_nurAlsFilterAufnahme])..where(
              _wiedererkennungOffen(alle: alle, beiseite: beiseite) &
                  assets.isTrashed.equals(false) &
                  assets.isLocked.equals(false),
            ))
            .get();
    return [for (final z in zeilen) z.readTable(faces)];
  }

  /// Zaehlvariante von [gesichterFuerWiedererkennung].
  Future<int> countWiedererkennungOffen({
    bool alle = false,
    bool beiseite = false,
  }) async =>
      _zaehleGesichter(_wiedererkennungOffen(alle: alle, beiseite: beiseite));

  /// Beiseitegelegte Gesichter, die noch nie mit den benannten Personen
  /// verglichen wurden.
  ///
  /// **Warum das eine eigene Zahl braucht.** Der Lauf nach dem Import
  /// sieht sie nicht an – sie sind entschieden. Wer aber, wie an der
  /// echten Bibliothek, **14.065** Gesichter weggelegt hat, bevor es die
  /// heutigen 45 Personen gab, hat dort 960 liegen, die heute einen Namen
  /// bekommen koennten. [countVorschlaege] meldet davon nichts: Ohne
  /// Durchgang gibt es keinen Vorschlag, und ohne Vorschlag keine Karte –
  /// die Funktion waere genau dort unsichtbar, wo sie gebraucht wird.
  Future<int> countBeiseiteNieVerglichen() => _zaehleGesichter(
    faces.personId.isNull() &
        faces.isIgnored.equals(true) &
        faces.embedding.isNotNull() &
        faces.vorschlagGeprueftAm.isNull(),
  );

  /// Wie viele Vorschlaege auf eine Entscheidung warten – die Zahl fuer
  /// den Gesundheitsbildschirm.
  ///
  /// Beiseitegelegte zaehlen hier **nicht** mit: Sie sind entschieden, und
  /// eine Zahl, die mehr verspricht als die Liste dahinter zeigt, ist
  /// schlimmer als keine (siehe [countOffeneGesichter]).
  Future<int> countVorschlaege({bool beiseite = false}) => _zaehleGesichter(
    faces.personId.isNull() &
        faces.vorschlagPersonId.isNotNull() &
        faces.isIgnored.equals(beiseite),
  );

  Future<int> _zaehleGesichter(Expression<bool> bedingung) async {
    final anzahl = faces.id.count();
    final zeile =
        await (selectOnly(
                faces,
              ).join([innerJoin(assets, assets.id.equalsExp(faces.assetId))])
              ..addColumns([anzahl])
              ..where(
                bedingung &
                    assets.isTrashed.equals(false) &
                    assets.isLocked.equals(false),
              ))
            .getSingle();
    return zeile.read(anzahl) ?? 0;
  }

  /// Schreibt das Ergebnis eines Wiedererkennungslaufs.
  ///
  /// **In einem Zug und nicht je Gesicht.** Bei den Ortsnamen kostete das
  /// einzeln 2131 ms gegen 139 ms in Bloecken; hier geht es um
  /// zehntausende Zeilen. Die Marke [Faces.vorschlagGeprueftAm] wird auch
  /// dort gesetzt, wo nichts gefunden wurde – sonst begaenne der naechste
  /// Lauf wieder von vorn.
  ///
  /// [uebernehmen] `false` überlässt das Übernehmen dem Aufrufer – der Lauf
  /// der Wiedererkennung benennt erst ganze Gruppen (siehe
  /// [uebernimmEinigeGruppen]) und dann die sicheren einzelnen.
  Future<void> merkeVorschlaege(
    List<({String faceId, String? personId, double? wert})> ergebnisse, {
    DateTime? jetzt,
    bool uebernehmen = true,
  }) async {
    if (ergebnisse.isEmpty) return;
    final zeitpunkt = jetzt ?? DateTime.now();
    // Wurde ein Gesicht für diese Person schon abgelehnt, merkt der Lauf es
    // nicht wieder für sie vor – und übernimmt es auch nicht von selbst
    // (siehe [abgelehnteGesichterFuer]).
    final abgelehnt = <String, Set<String>>{};
    for (final personId in {for (final e in ergebnisse) ?e.personId}) {
      abgelehnt[personId] = {
        ...await abgelehnteGesichterFuer(personId),
        ...await unmoeglicheGesichterFuer(
          personId,
          nurGesichter: [
            for (final e in ergebnisse)
              if (e.personId == personId) e.faceId,
          ],
        ),
      };
    }
    ergebnisse = [
      for (final e in ergebnisse)
        if (e.personId != null &&
            (abgelehnt[e.personId]?.contains(e.faceId) ?? false))
          (faceId: e.faceId, personId: null, wert: null)
        else
          e,
    ];
    await batch((b) {
      for (final e in ergebnisse) {
        b.update(
          faces,
          FacesCompanion(
            vorschlagPersonId: Value(e.personId),
            vorschlagWert: Value(e.wert),
            vorschlagGeprueftAm: Value(zeitpunkt),
          ),
          where: (t) => t.id.equals(e.faceId),
        );
      }
    });
    if (!uebernehmen) return;
    await uebernimmSichereVorschlaege([
      for (final e in ergebnisse)
        if (e.personId != null) e.faceId,
    ]);
  }

  /// Übernimmt unter [faceIds] die Vorschläge, die mindestens so sicher
  /// sind wie `vorschlaegeAutomatischAb` verlangt – ohne Rückfrage, aber
  /// gekennzeichnet (`automatischZugeordnet`). Ohne Schwelle geschieht
  /// nichts; Beiseitegelegtes bleibt liegen. Gibt zurück, wie viele es
  /// waren.
  Future<int> uebernimmSichereVorschlaege(List<String> faceIds) async {
    if (faceIds.isEmpty) return 0;
    final ab = await vorschlaegeAutomatischAbWert();
    if (ab == null) return 0;
    final sicher =
        await (select(faces)..where(
              (t) =>
                  t.id.isIn(faceIds) &
                  t.personId.isNull() &
                  t.isIgnored.equals(false) &
                  t.vorschlagPersonId.isNotNull() &
                  t.vorschlagWert.isBiggerOrEqualValue(ab),
            ))
            .get();
    if (sicher.isEmpty) return 0;
    final jePerson = <String, List<String>>{};
    for (final f in sicher) {
      jePerson.putIfAbsent(f.vorschlagPersonId!, () => []).add(f.id);
    }
    var uebernommen = 0;
    for (final MapEntry(key: person, value: ids) in jePerson.entries) {
      // Ein Vorschlag kann auf eine inzwischen gelöschte Person zeigen.
      if (!await personGibtEs(person)) continue;
      await assignFacesToPerson(ids, person);
      await (update(faces)..where((t) => t.id.isIn(ids))).write(
        const FacesCompanion(automatischZugeordnet: Value(true)),
      );
      uebernommen += ids.length;
    }
    return uebernommen;
  }

  /// Die offenen Gesichter mit Vorschlag samt Einbettung – der Stoff für
  /// [uebernimmEinigeGruppen].
  Future<List<FaceData>> offeneVorschlaegeMitEinbettung() async {
    final zeilen =
        await (select(faces).join([_nurAlsFilterAufnahme])..where(
              faces.personId.isNull() &
                  faces.isIgnored.equals(false) &
                  faces.embedding.isNotNull() &
                  faces.vorschlagPersonId.isNotNull() &
                  assets.isTrashed.equals(false) &
                  assets.isLocked.equals(false),
            ))
            .get();
    return [for (final z in zeilen) z.readTable(faces)];
  }

  /// Benennt ganze Gruppen auf einmal, in denen alle Treffer
  /// übereinstimmen (#282, wie PhotoPrism im Oktober 2026).
  ///
  /// [gruppen] sind Gruppen einander ähnlicher, noch offener Gesichter
  /// (aus `clusterFaces`). Eine Gruppe wird zugeordnet, wenn **jedes**
  /// ihrer Gesichter für sich dieselbe Person vorgeschlagen bekam und
  /// mindestens eines davon die Schwelle `vorschlaegeAutomatischAb`
  /// erreicht. Einzeln läge der Rest darunter; dass alle unabhängig
  /// voneinander auf dieselbe Person zeigen und einander zugleich
  /// ähnlich sind, ist die Sicherheit, die ihnen fehlt. Schlägt auch nur
  /// ein Gesicht jemand anderen oder niemanden vor, bleibt die ganze
  /// Gruppe Vorschlag – eine Kette aus zwei Leuten soll nicht unter einem
  /// Namen landen.
  ///
  /// Gekennzeichnet wie [uebernimmSichereVorschlaege]; ohne Schwelle
  /// geschieht nichts. Gibt zurück, wie viele Gesichter es waren.
  Future<int> uebernimmEinigeGruppen(List<List<String>> gruppen) async {
    final ab = await vorschlaegeAutomatischAbWert();
    if (ab == null) return 0;
    var anzahl = 0;
    for (final g in gruppen) {
      if (g.length < 2) continue;
      final offen =
          await (select(faces)..where(
                (t) =>
                    t.id.isIn(g) &
                    t.personId.isNull() &
                    t.isIgnored.equals(false),
              ))
              .get();
      if (offen.length != g.length) continue;
      final personen = {for (final f in offen) f.vorschlagPersonId};
      if (personen.length != 1) continue;
      final person = personen.single;
      if (person == null) continue;
      final bester = offen
          .map((f) => f.vorschlagWert ?? 0)
          .fold(0.0, (a, b) => a > b ? a : b);
      if (bester < ab) continue;
      final ids = [for (final f in offen) f.id];
      if (!await personGibtEs(person)) continue;
      await assignFacesToPerson(ids, person);
      await (update(faces)..where((t) => t.id.isIn(ids))).write(
        const FacesCompanion(automatischZugeordnet: Value(true)),
      );
      anzahl += ids.length;
    }
    return anzahl;
  }

  /// Die wartenden Vorschlaege, nach Person gebuendelt und nach Menge
  /// sortiert.
  Future<List<({PersonData person, int anzahl})>> vorschlaegeJePerson({
    bool beiseite = false,
  }) async {
    // Erst zaehlen, dann die Personen dazuholen. Ein `readTable` auf die
    // gruppierte Abfrage geht nicht: Eine Gruppe ist keine Zeile der
    // Personentabelle, und drift sagt das auch so.
    final anzahl = faces.id.count();
    final zeilen =
        await (selectOnly(
                faces,
              ).join([innerJoin(assets, assets.id.equalsExp(faces.assetId))])
              ..addColumns([faces.vorschlagPersonId, anzahl])
              ..where(
                faces.personId.isNull() &
                    faces.vorschlagPersonId.isNotNull() &
                    faces.isIgnored.equals(beiseite) &
                    assets.isTrashed.equals(false) &
                    assets.isLocked.equals(false),
              )
              ..groupBy([faces.vorschlagPersonId]))
            .get();
    final mengen = {
      for (final z in zeilen)
        z.read(faces.vorschlagPersonId)!: z.read(anzahl) ?? 0,
    };
    if (mengen.isEmpty) return const [];
    final leute = await (select(
      people,
    )..where((t) => t.id.isIn(mengen.keys.toList()))).get();
    final liste = [
      for (final p in leute) (person: p, anzahl: mengen[p.id] ?? 0),
    ]..sort((a, b) => b.anzahl.compareTo(a.anzahl));
    return liste;
  }

  /// Die Vorschlaege zu einer Person, wie [PersonSuggestionsScreen] sie
  /// erwartet – absteigend nach Aehnlichkeit, das Sicherste zuerst.
  Future<List<({FaceData gesicht, double aehnlichkeit})>> vorschlaegeFuerPerson(
    String personId, {
    bool beiseite = false,
  }) async {
    final zeilen =
        await (select(faces).join([_nurAlsFilterAufnahme])..where(
              faces.personId.isNull() &
                  faces.vorschlagPersonId.equals(personId) &
                  faces.isIgnored.equals(beiseite) &
                  assets.isTrashed.equals(false) &
                  assets.isLocked.equals(false),
            ))
            .get();
    // Vorgemerkt, ehe das Geburtsdatum eingetragen war (#600).
    final unmoeglich = await unmoeglicheGesichterFuer(personId);
    final liste = [
      for (final z in zeilen)
        if (!unmoeglich.contains(z.readTable(faces).id))
          (
            gesicht: z.readTable(faces),
            aehnlichkeit: z.readTable(faces).vorschlagWert ?? 0,
          ),
    ]..sort((a, b) => b.aehnlichkeit.compareTo(a.aehnlichkeit));
    return liste;
  }

  /// Nimmt den Vorschlag von diesen Gesichtern weg – nach einer
  /// Ablehnung.
  ///
  /// Die Marke [Faces.vorschlagGeprueftAm] bleibt stehen: Der naechste
  /// Lauf soll dieselbe Frage nicht sofort wieder stellen. Erst ein Lauf
  /// mit „alle" fragt erneut, und bis dahin ist die Schwelle dieser
  /// Person durch die Ablehnung gestiegen.
  Future<void> verwirfVorschlaege(List<String> faceIds) =>
      (update(faces)..where((t) => t.id.isIn(faceIds))).write(
        const FacesCompanion(
          vorschlagPersonId: Value(null),
          vorschlagWert: Value(null),
        ),
      );

  /// Nimmt die gespeicherten Vorschläge weg, die unter der Schwelle ihrer
  /// Person liegen – der persönlichen, sonst [allgemein] (#626).
  ///
  /// Die Marke [Faces.vorschlagGeprueftAm] bleibt wie bei
  /// [verwirfVorschlaege] stehen. Wer die Schwelle wieder senkt, holt die
  /// Gesichter mit einem Lauf über „alle“ zurück.
  Future<int> verwirfVorschlaegeUnterSchwelle(double allgemein) => customUpdate(
    'UPDATE faces SET vorschlag_person_id = NULL, vorschlag_wert = NULL '
    'WHERE person_id IS NULL AND vorschlag_person_id IS NOT NULL '
    'AND coalesce(vorschlag_wert, 0) < coalesce('
    '  (SELECT p.similarity_threshold FROM people p '
    '   WHERE p.id = faces.vorschlag_person_id), ?)',
    variables: [Variable.withReal(allgemein)],
    updates: {faces},
    updateKind: UpdateKind.update,
  );

  /// Ob es die Person [personId] (noch) gibt.
  Future<bool> personGibtEs(String personId) async =>
      await (selectOnly(people)
            ..addColumns([people.id])
            ..where(people.id.equals(personId)))
          .getSingleOrNull() !=
      null;

  /// Ordnet [faceIds] der Person [personId] zu.
  ///
  /// Gibt es die Person nicht mehr (auf einem anderen Gerät gelöscht oder
  /// zusammengeführt), wirft das [StateError] `pv_person_fehlt`, statt die
  /// Gesichter einer Kennung ohne Person zu geben – sie wären danach in
  /// keiner Ansicht mehr zu finden. Am Server wird der Befehl damit
  /// abgelehnt und auf dem Gerät zum Fall.
  Future<void> assignFacesToPerson(
    List<String> faceIds,
    String personId,
  ) async {
    if (!await personGibtEs(personId)) throw StateError('pv_person_fehlt');
    // Wer einem beiseitegelegten Gesicht einen Namen gibt, hat es damit
    // zurückgeholt – sonst verschwände es unmittelbar nach dem Benennen
    // wieder aus der Personenansicht.
    await (update(faces)..where((t) => t.id.isIn(faceIds))).write(
      FacesCompanion(
        personId: Value(personId),
        isIgnored: const Value(false),
        // Der Vorschlag ist erledigt, sobald er angenommen wurde – er
        // stuende sonst weiter in der Warteschlange.
        vorschlagPersonId: const Value(null),
        vorschlagWert: const Value(null),
        // Von Hand zugeordnet oder bestätigt: nicht mehr „automatisch“
        // (PER-074). Wer dieselbe Person noch einmal zuordnet, bestätigt
        // die Zuordnung damit. Die automatische Übernahme setzt die
        // Kennzeichnung danach selbst.
        automatischZugeordnet: const Value(false),
      ),
    );
    final assignedFaces = await (select(
      faces,
    )..where((t) => t.id.isIn(faceIds))).get();
    final withCrop = assignedFaces.where((f) => f.cropRelativePath != null);
    if (withCrop.isNotEmpty) {
      await setPersonCoverIfUnset(personId, withCrop.first.cropRelativePath!);
    }
  }

  /// Der Stand der Gesichter vor einer Zuordnung – genau das, was
  /// [nimmZuordnungZurueck] zurückschreiben muss.
  ///
  /// Vorher lesen statt hinterher raten: Ein Gesicht kann schon jemandem
  /// gehört haben oder beiseitegelegt gewesen sein, und [assignFacesToPerson]
  /// holt Beiseitegelegtes ausdrücklich zurück.
  Future<List<Gesichtsstand>> gesichtsstand(List<String> faceIds) async {
    final rows = await (select(faces)..where((t) => t.id.isIn(faceIds))).get();
    return [
      for (final f in rows)
        (id: f.id, personId: f.personId, ignoriert: f.isIgnored),
    ];
  }

  /// Nimmt eine Zuordnung samt allem zurück, was sie ausgelöst hat.
  ///
  /// Eine Zuordnung ändert mehr als die eine Spalte: Sie holt
  /// beiseitegelegte Gesichter zurück, setzt gegebenenfalls das Titelbild
  /// der Person, legt Rückmeldungen für die lernende Wiedererkennung an und
  /// verschiebt damit deren Schwelle. Ein Rückgängig, das nur `person_id`
  /// leert, liesse die Person mit einem fremden Titelbild und einer
  /// Schwelle zurück, die aus einer zurückgenommenen Entscheidung stammt.
  ///
  /// [rueckmeldungenSeit] ist der Zeitpunkt, den
  /// [merkeGesichtsEntscheidungen] verwendet hat; `null`, wenn keine
  /// Rückmeldungen entstanden sind.
  Future<void> nimmZuordnungZurueck({
    required List<Gesichtsstand> gesichter,
    required String personId,
    required bool personWarNeu,
    required String? titelbildVorher,
    required DateTime? rueckmeldungenSeit,
    required double allgemeineSchwelle,
  }) async {
    if (gesichter.isEmpty) return;
    await transaction(() async {
      for (final g in gesichter) {
        await (update(faces)..where((t) => t.id.equals(g.id))).write(
          FacesCompanion(
            personId: Value(g.personId),
            isIgnored: Value(g.ignoriert),
          ),
        );
      }
      if (rueckmeldungenSeit != null) {
        await (delete(faceMatchFeedback)..where(
              (t) =>
                  t.personId.equals(personId) &
                  t.faceId.isIn([for (final g in gesichter) g.id]) &
                  t.createdAt.isBiggerOrEqualValue(rueckmeldungenSeit),
            ))
            .go();
      }
      if (personWarNeu) {
        // Die Person entstand allein für diese Zuordnung; ohne sie bliebe
        // ein leerer Name in der Liste stehen.
        await (delete(people)..where((t) => t.id.equals(personId))).go();
      } else {
        await (update(people)..where((t) => t.id.equals(personId))).write(
          PeopleCompanion(coverFaceCropPath: Value(titelbildVorher)),
        );
        await _aktualisiereSchwelle(personId, allgemeineSchwelle);
      }
    });
  }

  // -----------------------------------------------------------------------
  // Lernende Wiedererkennung (siehe face_threshold.dart)
  // -----------------------------------------------------------------------

  /// Hält Entscheidungen über Wiedererkennungs-Vorschläge fest und führt
  /// die persönliche Schwelle der Person in einem Zug nach.
  ///
  /// Beides zusammen in einer Transaktion, damit die gespeicherte Schwelle
  /// nie zu einem anderen Satz Rückmeldungen gehört als dem, der in der
  /// Oberfläche als Begründung angezeigt wird.
  ///
  /// Gibt den Zeitpunkt zurück, unter dem die Rückmeldungen abgelegt wurden
  /// – [nimmZuordnungZurueck] braucht ihn, um genau diese Zeilen wieder zu
  /// entfernen und nicht ältere zu derselben Person. `null`, wenn nichts
  /// abzulegen war.
  Future<DateTime?> merkeGesichtsEntscheidungen(
    String personId,
    List<({String faceId, bool accepted, double similarity})> entscheidungen, {
    required double allgemeineSchwelle,
  }) async {
    if (entscheidungen.isEmpty) return null;
    final jetzt = DateTime.now();
    await transaction(() async {
      await batch(
        (b) => b.insertAll(faceMatchFeedback, [
          for (final e in entscheidungen)
            FaceMatchFeedbackCompanion.insert(
              personId: personId,
              faceId: e.faceId,
              accepted: e.accepted,
              similarity: e.similarity,
              createdAt: jetzt,
            ),
        ]),
      );
      await _aktualisiereSchwelle(personId, allgemeineSchwelle);
    });
    return jetzt;
  }

  Future<void> _aktualisiereSchwelle(String personId, double allgemein) async {
    final rueckmeldungen = await gesichtsRueckmeldungen(personId);
    final abgeleitet = leiteSchwelleAb(rueckmeldungen, allgemein);
    await (update(people)..where((t) => t.id.equals(personId))).write(
      // Genau die allgemeine Schwelle wird als "nichts Eigenes" gespeichert
      // – sonst wanderte sie nicht mit, wenn der Nutzer die allgemeine
      // später in den Werkzeugen ändert.
      PeopleCompanion(
        similarityThreshold: Value(abgeleitet == allgemein ? null : abgeleitet),
      ),
    );
  }

  /// Die unbenannten Gesichter, die als Vorschlag für [personId] abgelehnt
  /// wurden – deren letzte Rückmeldung zu dieser Person „nicht sie“ ist.
  ///
  /// Sie kommen für diese Person nicht wieder (PER-063, WEB-129). Die
  /// Schwelle allein hält sie nicht fern: Sie steigt höchstens um
  /// [maximaleAbweichung] über die allgemeine und bleibt bei
  /// widersprüchlichen Entscheidungen ganz, wo sie ist – ein abgelehntes
  /// Gesicht darüber kam bei jedem „Weitere Fotos“ wieder.
  /// Unbenannte Gesichter auf Fotos, die verlässlich **vor dem
  /// Geburtsjahr** der Person entstanden sind (#600) – sie kann darauf
  /// nicht sein, wie ähnlich das Gesicht auch aussieht (Eltern und
  /// Geschwister in jungen Jahren).
  ///
  /// Verglichen wird mit dem 1. Januar des Geburtsjahres: Oft ist nur das
  /// Jahr bekannt und als 1. Januar eingetragen (siehe
  /// [People.geburtsdatum]). Verlässlich heisst: eine Datierung, deren
  /// Spanne vor diesem Tag endet, oder ein nicht geratenes Aufnahmedatum.
  /// **Nach dem Tod wird nichts ausgeschlossen:** Ein Scan trägt das Datum
  /// des Scannens, und ein Foto der Grossmutter, 2020 eingescannt, ist
  /// trotzdem eines von ihr.
  ///
  /// [nurGesichter] beschränkt die Frage auf diese Gesichter – die
  /// Wiedererkennung fragt je Block nach seinen 200, nicht jedes Mal nach
  /// allen unbenannten der Bibliothek (#618).
  Future<Set<String>> unmoeglicheGesichterFuer(
    String personId, {
    List<String>? nurGesichter,
  }) async {
    final person = await (select(
      people,
    )..where((t) => t.id.equals(personId))).getSingleOrNull();
    final geburt = person?.geburtsdatum;
    if (geburt == null) return const {};
    if (nurGesichter != null && nurGesichter.isEmpty) return const {};
    final vorGeburt =
        faces.personId.isNull() &
        ((assets.datumBis.isNotNull() &
                assets.datumBis.isSmallerOrEqualValue(
                  DateTime.utc(geburt.year),
                )) |
            (assets.datumBis.isNull() &
                assets.datumGeschaetzt.equals(false) &
                assets.fileCreatedAt.isSmallerThanValue(
                  DateTime(geburt.year),
                )));
    final unmoeglich = <String>{};
    final stuecke = nurGesichter == null
        ? const <List<String>?>[null]
        : <List<String>?>[...inStuecken(nurGesichter)];
    for (final stueck in stuecke) {
      final abfrage =
          selectOnly(
              faces,
            ).join([innerJoin(assets, assets.id.equalsExp(faces.assetId))])
            ..addColumns([faces.id])
            ..where(
              stueck == null ? vorGeburt : vorGeburt & faces.id.isIn(stueck),
            );
      for (final z in await abfrage.get()) {
        unmoeglich.add(z.read(faces.id)!);
      }
    }
    return unmoeglich;
  }

  /// Die benannten Personen je Aufnahme unter [assetIds] (#602).
  Future<Map<String, Set<String>>> personenJeAufnahme(
    List<String> assetIds,
  ) async {
    final je = <String, Set<String>>{};
    for (var i = 0; i < assetIds.length; i += 500) {
      final teil = assetIds.sublist(i, math.min(i + 500, assetIds.length));
      final q = selectOnly(faces)
        ..addColumns([faces.assetId, faces.personId])
        ..where(faces.assetId.isIn(teil) & faces.personId.isNotNull());
      for (final z in await q.get()) {
        final String aufnahme = z.read(faces.assetId)!;
        final String person = z.read(faces.personId)!;
        (je[aufnahme] ??= <String>{}).add(person);
      }
    }
    return je;
  }

  /// Fotos, auf denen [personId] zugeordnet ist, obwohl sie verlässlich vor
  /// ihrem Geburtsjahr entstanden sind (#600) – ein Widerspruch: Entweder
  /// stimmt das Datum nicht, die Zuordnung oder das Geburtsdatum. Dieselbe
  /// Grenze wie bei [unmoeglicheGesichterFuer].
  Future<List<AssetData>> vorDerGeburtZugeordnet(String personId) async {
    final person = await (select(
      people,
    )..where((t) => t.id.equals(personId))).getSingleOrNull();
    final geburt = person?.geburtsdatum;
    if (geburt == null) return const [];
    // Die Gesichter filtern nur – ohne ihre Spalten, an denen je Zeile
    // die Einbettung hinge (#650).
    final zeilen =
        await (select(assets).join([
                innerJoin(
                  faces,
                  faces.assetId.equalsExp(assets.id),
                  useColumns: false,
                ),
              ])
              ..where(
                faces.personId.equals(personId) &
                    assets.isTrashed.equals(false) &
                    assets.isLocked.equals(false) &
                    ((assets.datumBis.isNotNull() &
                            assets.datumBis.isSmallerOrEqualValue(
                              DateTime.utc(geburt.year),
                            )) |
                        (assets.datumBis.isNull() &
                            assets.datumGeschaetzt.equals(false) &
                            assets.fileCreatedAt.isSmallerThanValue(
                              DateTime(geburt.year),
                            ))),
              )
              ..orderBy([OrderingTerm.asc(assets.fileCreatedAt)]))
            .get();
    final gesehen = <String>{};
    return [
      for (final z in zeilen)
        if (gesehen.add(z.readTable(assets).id)) z.readTable(assets),
    ];
  }

  /// Die Lebensspanne der benannten Personen auf jedem der Fotos
  /// [assetIds] (#600): frühestens das späteste Geburtsjahr, spätestens
  /// das früheste Sterbejahr – ein Foto mit Anna (* 1975) ist nicht aus
  /// den Sechzigern. [namen] nennt die Personen, die eine Grenze setzen.
  /// Fotos ohne solche Personen fehlen in der Antwort.
  Future<
    Map<String, ({int? fruehestens, int? spaetestens, List<String> namen})>
  >
  lebensspannenAufFotos(List<String> assetIds) async {
    // Nur die nötigen Spalten – nicht die ganzen Gesichtszeilen samt
    // Einbettung (#617).
    final je =
        <
          String,
          List<
            ({
              String id,
              String name,
              DateTime? geburtsdatum,
              DateTime? sterbedatum,
            })
          >
        >{};
    for (var i = 0; i < assetIds.length; i += 500) {
      final teil = assetIds.sublist(i, math.min(i + 500, assetIds.length));
      final abfrage =
          selectOnly(
              faces,
            ).join([innerJoin(people, people.id.equalsExp(faces.personId))])
            ..addColumns([
              faces.assetId,
              people.id,
              people.name,
              people.geburtsdatum,
              people.sterbedatum,
            ])
            ..where(
              faces.assetId.isIn(teil) &
                  (people.geburtsdatum.isNotNull() |
                      people.sterbedatum.isNotNull()),
            );
      for (final z in await abfrage.get()) {
        final liste = je.putIfAbsent(z.read(faces.assetId)!, () => []);
        final id = z.read(people.id)!;
        if (liste.any((q) => q.id == id)) continue;
        liste.add((
          id: id,
          name: z.read(people.name)!,
          geburtsdatum: z.read(people.geburtsdatum),
          sterbedatum: z.read(people.sterbedatum),
        ));
      }
    }
    return {
      for (final MapEntry(key: id, value: leute) in je.entries)
        id: (
          fruehestens: leute
              .map((q) => q.geburtsdatum?.year)
              .whereType<int>()
              .fold<int?>(null, (a, b) => a == null || b > a ? b : a),
          spaetestens: leute
              .map((q) => q.sterbedatum?.year)
              .whereType<int>()
              .fold<int?>(null, (a, b) => a == null || b < a ? b : a),
          namen: [for (final q in leute) q.name]..sort(),
        ),
    };
  }

  /// Die Personen, für die [faceId] zuletzt abgelehnt wurde – damit die
  /// Personenauswahl sie diesem Gesicht nicht wieder vorschlägt (#626).
  Future<Set<String>> abgelehntePersonenFuerGesicht(String faceId) async {
    final rows =
        await (select(faceMatchFeedback)
              ..where((t) => t.faceId.equals(faceId))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get();
    final zuletzt = <String, bool>{
      for (final r in rows) r.personId: r.accepted,
    };
    return {
      for (final MapEntry(key: id, value: angenommen) in zuletzt.entries)
        if (!angenommen) id,
    };
  }

  Future<Set<String>> abgelehnteGesichterFuer(String personId) async {
    final rows =
        await (select(faceMatchFeedback)
              ..where((t) => t.personId.equals(personId))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get();
    final zuletzt = <String, bool>{for (final r in rows) r.faceId: r.accepted};
    return {
      for (final MapEntry(key: id, value: angenommen) in zuletzt.entries)
        if (!angenommen) id,
    };
  }

  Future<List<GesichtsRueckmeldung>> gesichtsRueckmeldungen(
    String personId,
  ) async {
    final rows = await (select(
      faceMatchFeedback,
    )..where((t) => t.personId.equals(personId))).get();
    return [
      for (final r in rows)
        GesichtsRueckmeldung(
          bestaetigt: r.accepted,
          aehnlichkeit: r.similarity,
        ),
    ];
  }

  /// Verwirft alles Gelernte zu einer Person – der Ausweg, wenn die
  /// Anpassung einmal danebenliegt und der Nutzer nicht nachvollziehen
  /// kann, warum.
  Future<void> vergissGesichtsEntscheidungen(String personId) =>
      transaction(() async {
        await (delete(
          faceMatchFeedback,
        )..where((t) => t.personId.equals(personId))).go();
        await (update(people)..where((t) => t.id.equals(personId))).write(
          const PeopleCompanion(similarityThreshold: Value(null)),
        );
      });

  /// Rechnet die persönlichen Schwellen aller Personen neu.
  ///
  /// Nötig, wenn der Nutzer die allgemeine Schwelle ändert: Die
  /// persönlichen sind daran gebunden (Ausgangspunkt und Deckel), sonst
  /// hätte der Regler in den Werkzeugen für gelernte Personen keine
  /// Wirkung mehr.
  Future<void> rechneAlleSchwellenNeu(double allgemein) async {
    for (final person in await select(people).get()) {
      await _aktualisiereSchwelle(person.id, allgemein);
    }
  }

  /// Setzt das Profilbild einer Person auf den Foto-Ausschnitt (Crop) eines
  /// bestimmten Gesichts – sowohl für die automatische Erstzuordnung als
  /// auch für die manuelle Auswahl in der Personen-Detailansicht.
  Future<void> setPersonCover(String personId, String cropRelativePath) =>
      (update(people)..where((t) => t.id.equals(personId))).write(
        PeopleCompanion(coverFaceCropPath: Value(cropRelativePath)),
      );

  /// Wie [setPersonCover], setzt das Profilbild aber nur, wenn die Person
  /// noch keins hat – wird beim automatischen Zuordnen eines Gesichts
  /// aufgerufen, damit ein bereits manuell gewähltes Profilbild nicht
  /// überschrieben wird.
  Future<void> setPersonCoverIfUnset(
    String personId,
    String cropRelativePath,
  ) async {
    final person = await (select(
      people,
    )..where((t) => t.id.equals(personId))).getSingleOrNull();
    if (person != null && person.coverFaceCropPath == null) {
      await setPersonCover(personId, cropRelativePath);
    }
  }

  /// Führt zwei Personen zusammen: alle Gesichter von [removePersonId] werden
  /// [keepPersonId] zugeordnet, anschließend wird die überflüssige
  /// Personen-Zeile gelöscht. Nützlich, wenn die Gesichtserkennung
  /// dieselbe reale Person versehentlich als zwei Personen angelegt hat.
  ///
  /// Mit den Gesichtern geht alles, was an der aufgelösten Person hing:
  /// Lebensdaten und Geschlecht, wo die behaltene keine hat, der
  /// Lebenslauf, Vorschläge der Wiedererkennung und die Rückmeldungen für
  /// ihre Schwelle. Bis PER-101 gingen nur Gesichter und Verwandtschaften
  /// mit; Geburtsdatum und Geschlecht fehlten danach, und der Lebenslauf
  /// blieb unter der gelöschten Kennung verwaist liegen.
  Future<void> mergePeople({
    required String keepPersonId,
    required String removePersonId,
  }) async {
    if (keepPersonId == removePersonId) return;
    await transaction(() async {
      final behalten = await (select(
        people,
      )..where((t) => t.id.equals(keepPersonId))).getSingleOrNull();
      final entfernen = await (select(
        people,
      )..where((t) => t.id.equals(removePersonId))).getSingleOrNull();
      // Ohne die behaltene Person gingen Gesichter und Lebenslauf an eine
      // Kennung, die es nicht gibt – lieber ablehnen (wie beim Zuordnen).
      if (behalten == null) throw StateError('pv_person_fehlt');
      if (entfernen != null) {
        // Die behaltene Person gilt; Lücken füllt die aufgelöste.
        await (update(people)..where((t) => t.id.equals(keepPersonId))).write(
          PeopleCompanion(
            geburtsdatum: Value(
              behalten.geburtsdatum ?? entfernen.geburtsdatum,
            ),
            sterbedatum: Value(behalten.sterbedatum ?? entfernen.sterbedatum),
            geschlecht: Value(behalten.geschlecht ?? entfernen.geschlecht),
            coverFaceCropPath: Value(
              behalten.coverFaceCropPath ?? entfernen.coverFaceCropPath,
            ),
          ),
        );
      }
      await (update(faces)..where((t) => t.personId.equals(removePersonId)))
          .write(FacesCompanion(personId: Value(keepPersonId)));
      await (update(faces)
            ..where((t) => t.vorschlagPersonId.equals(removePersonId)))
          .write(FacesCompanion(vorschlagPersonId: Value(keepPersonId)));
      await (update(lebensereignisse)
            ..where((t) => t.personId.equals(removePersonId)))
          .write(LebensereignisseCompanion(personId: Value(keepPersonId)));
      final rueckmeldungen =
          await (update(faceMatchFeedback)
                ..where((t) => t.personId.equals(removePersonId)))
              .write(FaceMatchFeedbackCompanion(personId: Value(keepPersonId)));
      if (rueckmeldungen > 0) {
        await _aktualisiereSchwelle(
          keepPersonId,
          await faceSimilarityThresholdWert(),
        );
      }
      await (update(appSettings)
            ..where((t) => t.stammbaumPerson.equals(removePersonId)))
          .write(AppSettingsCompanion(stammbaumPerson: Value(keepPersonId)));
      // Die Verwandtschaften der aufgelösten Person würden sonst ins Leere
      // zeigen: Kanten auf eine nicht mehr vorhandene Kennung erscheinen im
      // Stammbaum als namenlose Karte. Übertragen statt löschen – wer zwei
      // Einträge derselben Person zusammenführt, will deren Familie
      // behalten.
      await _uebertrageBeziehungen(removePersonId, keepPersonId);
      await (delete(people)..where((t) => t.id.equals(removePersonId))).go();
    });
  }

  /// Die Fotos der Person vom Tag [tag] (#608) – für den Lebenslauf, der
  /// zu einem Ereignis die Bilder zeigt. Nur sicher datierte; ein
  /// geschätztes Datum träfe den Tag nur zufällig.
  Future<List<AssetData>> fotosDerPersonAmTag(
    String personId,
    DateTime tag, {
    int hoechstens = 8,
  }) {
    final von = DateTime(tag.year, tag.month, tag.day);
    final bis = DateTime(tag.year, tag.month, tag.day + 1);
    return (select(assets)
          ..where(
            (t) =>
                _fotosVonPersonen([personId]) &
                t.isTrashed.equals(false) &
                t.isLocked.equals(false) &
                t.datumGeschaetzt.equals(false) &
                // Gescannt trägt es den Tag des Scannens (#617).
                vomScannerAusdruck(t).not() &
                t.fileCreatedAt.isBiggerOrEqualValue(von) &
                t.fileCreatedAt.isSmallerThanValue(bis),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.fileCreatedAt)])
          ..limit(hoechstens))
        .get();
  }
}
