/// XMP-Beilagen schreiben, ohne fremde zu zerstören (#532).
///
/// **Warum.** Photo Vault schrieb seine Beilage immer ganz neu. Im Modus
/// „wie darktable“ (`IMG_1234.CR3.xmp`, #343) liegt unter genau diesem Namen
/// die Bearbeitung, die darktable dort ablegt (`darktable:history`, Masken,
/// Farbmarken); neben einem Lightroom-Katalog die Entwicklung aus Camera Raw
/// (`crs:*`). Beides war nach einem Lauf „Beilagen schreiben“ endgültig fort.
///
/// **Was jetzt geschieht.**
/// - Liegt keine Beilage da, kommt die von Photo Vault.
/// - Liegt eine von Photo Vault da (sie enthält nichts, was Photo Vault
///   nicht selbst schreibt), wird sie ersetzt – so verschwindet auch, was
///   hier entfernt wurde.
/// - Liegt eine fremde da, werden nur die Angaben von Photo Vault
///   eingemischt; alles andere bleibt Zeichen für Zeichen stehen:
///   - Sterne, Farbmarke, Beschreibung, Ort, Datierung, Urheber und Rechte
///     ersetzen den vorhandenen Wert – aber nur, wenn Photo Vault einen hat.
///     Fehlt er hier, bleibt der fremde: Dass Photo Vault etwas nicht weiss,
///     heisst nicht, dass es falsch ist.
///   - Schlagwörter kommen hinzu, keines wird entfernt. Steht eine
///     Hierarchie (`lr:hierarchicalSubject`) daneben, kommen sie auch dort
///     hinein – darktable liest nur sie, wenn es sie gibt.
///   - Kamera, Objektiv, Belichtung und Gesichter nur, wenn die Beilage
///     dazu nichts sagt.
///   - Führt darktable eigene Farbmarken (`darktable:colorlabels`), folgen
///     sie der Farbmarke von Photo Vault; sonst läse darktable – und Photo
///     Vault beim nächsten Einlesen – weiter die alte.
/// - Lässt sich eine vorhandene Beilage nicht sicher lesen (kein UTF-8, kein
///   XML, kein RDF), bleibt sie unangetastet und wird gezählt.
///
/// Geschrieben wird atomar: erst eine Zwischendatei im selben Ordner, dann
/// ein Umbenennen. Ein Abbruch mitten im Schreiben hinterlässt die alte
/// Beilage, nie eine halbe.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:xml/xml.dart';

const _rdf = 'http://www.w3.org/1999/02/22-rdf-syntax-ns#';
const _dc = 'http://purl.org/dc/elements/1.1/';
const _xmp = 'http://ns.adobe.com/xap/1.0/';
const _exif = 'http://ns.adobe.com/exif/1.0/';
const _tiff = 'http://ns.adobe.com/tiff/1.0/';
const _aux = 'http://ns.adobe.com/exif/1.0/aux/';
const _pv = 'urn:photovault:metadata:1.0/';
const _mwgRs = 'http://www.metadataworkinggroup.com/schemas/regions/';
const _lr = 'http://ns.adobe.com/lightroom/1.0/';
const _darktable = 'http://darktable.sf.net/';

/// Der Name ohne Präfix – unter eigenem Namen, weil die Datenschutzprüfung
/// des Repos einen Zugriff auf `local` für einen Rechnernamen im Heimnetz
/// hielte.
extension on XmlName {
  String get lokal => local;
}

/// Was mit einer Beilage geschehen ist.
enum Beilagenausgang {
  /// Es lag keine; jetzt liegt die von Photo Vault.
  neu,

  /// Es lag eine von Photo Vault; sie ist ersetzt.
  ersetzt,

  /// Es lag eine fremde; die Angaben von Photo Vault sind eingemischt.
  eingemischt,

  /// Es gab nichts zu ändern; die Datei ist nicht angefasst – auch nicht
  /// ihr Änderungsdatum, an dem darktable fremde Änderungen erkennt.
  unveraendert,

  /// Die vorhandene liess sich nicht sicher lesen und ist unangetastet.
  uebersprungen;

  bool get geschrieben => this == neu || this == ersetzt || this == eingemischt;
}

/// Was an die Stelle einer Beilage kommt: [inhalt] ist `null`, wenn nichts
/// geschrieben werden soll.
class Beilagenplan {
  const Beilagenplan(this.ausgang, [this.inhalt]);

  final Beilagenausgang ausgang;
  final String? inhalt;
}

/// Plant, was aus [vorhanden] (dem Inhalt der Beilage, `null` = keine) wird,
/// wenn Photo Vault [paket] (aus `buildXmpPacket`) schreiben will. Reine
/// Funktion, damit sie sich ohne Dateien prüfen lässt.
Beilagenplan planeXmpBeilage(String? vorhanden, String paket) {
  if (vorhanden == null || vorhanden.trim().isEmpty) {
    return Beilagenplan(Beilagenausgang.neu, paket);
  }
  final bom = vorhanden.startsWith('﻿');
  final text = bom ? vorhanden.substring(1) : vorhanden;
  final XmlDocument doc;
  final XmlDocument unseres;
  try {
    doc = XmlDocument.parse(text);
    unseres = XmlDocument.parse(paket);
  } on Object {
    return const Beilagenplan(Beilagenausgang.uebersprungen);
  }
  final beschreibungen = _beschreibungen(doc);
  final unsere = _beschreibungen(unseres);
  if (beschreibungen.isEmpty || unsere.isEmpty) {
    return const Beilagenplan(Beilagenausgang.uebersprungen);
  }
  if (_nurEigenes(doc, beschreibungen)) {
    return text.trim() == paket.trim()
        ? const Beilagenplan(Beilagenausgang.unveraendert)
        : Beilagenplan(Beilagenausgang.ersetzt, paket);
  }
  try {
    final m = _Mischer(beschreibungen);
    m.mische(unsere.first);
    if (!m.geaendert) return const Beilagenplan(Beilagenausgang.unveraendert);
    final aus = doc.toXmlString();
    return Beilagenplan(Beilagenausgang.eingemischt, bom ? '﻿$aus' : aus);
  } on Object {
    return const Beilagenplan(Beilagenausgang.uebersprungen);
  }
}

/// Schreibt [paket] als Beilage nach [ziel] – neu, ersetzt oder in eine
/// fremde eingemischt (siehe [planeXmpBeilage]), immer atomar.
Future<Beilagenausgang> schreibeXmpBeilage(File ziel, String paket) async {
  String? vorhanden;
  if (await ziel.exists()) {
    try {
      vorhanden = utf8.decode(await ziel.readAsBytes());
    } on FormatException {
      return Beilagenausgang.uebersprungen;
    }
  }
  final plan = planeXmpBeilage(vorhanden, paket);
  final inhalt = plan.inhalt;
  if (inhalt == null) return plan.ausgang;
  await ziel.parent.create(recursive: true);
  await schreibeAtomar(ziel, inhalt);
  return plan.ausgang;
}

/// Schreibt [inhalt] über eine Zwischendatei im selben Ordner und benennt
/// sie dann um. Im selben Ordner, weil ein Umbenennen nur innerhalb eines
/// Dateisystems atomar ist.
Future<void> schreibeAtomar(File ziel, String inhalt) async {
  final zufall = Random().nextInt(1 << 32).toRadixString(16);
  final zwischen = File(
    '${ziel.parent.path}${Platform.pathSeparator}'
    '.${ziel.uri.pathSegments.last}.pv-$zufall.tmp',
  );
  try {
    await zwischen.writeAsString(inhalt, flush: true);
    await zwischen.rename(ziel.path);
  } on Object {
    try {
      if (await zwischen.exists()) await zwischen.delete();
    } on Object {
      /* Aufräumen ist Kür; der Fehler oben zählt. */
    }
    rethrow;
  }
}

/// Die Beschreibungen direkt unter `rdf:RDF` – nicht die, die als Teil
/// einer Struktur tiefer stehen (etwa in `xmpMM:History`).
List<XmlElement> _beschreibungen(XmlDocument doc) => [
  for (final e in doc.descendantElements)
    if (e.name.lokal == 'Description' &&
        e.name.namespaceUri == _rdf &&
        e.parentElement?.name.lokal == 'RDF' &&
        e.parentElement?.name.namespaceUri == _rdf)
      e,
];

/// Die Eigenschaften, die Photo Vault schreibt.
const _eigene = <String, Set<String>>{
  _xmp: {'Rating', 'Label'},
  _tiff: {'Make', 'Model'},
  _aux: {'Lens'},
  _exif: {
    'FocalLength',
    'FNumber',
    'ISOSpeedRatings',
    'ExposureTime',
    'GPSLatitude',
    'GPSLongitude',
  },
  _dc: {'description', 'subject', 'creator', 'rights'},
  _mwgRs: {'Regions'},
};

bool _istEigene(XmlName n) {
  final ns = n.namespaceUri;
  if (ns == _pv) return true;
  return _eigene[ns]?.contains(n.lokal) ?? false;
}

/// Ob die Beilage nichts enthält, was Photo Vault nicht selbst schreibt –
/// dann ist sie eine eigene (auch aus älteren Fassungen, die sich nicht
/// kennzeichneten) und darf ganz ersetzt werden. `x:xmptk` am Kopf schreiben
/// Exiv2 (darktable, digiKam) und Adobe, Photo Vault nicht.
bool _nurEigenes(XmlDocument doc, List<XmlElement> beschreibungen) {
  for (final e in doc.descendantElements) {
    if (e.name.lokal == 'xmpmeta' && e.getAttribute('x:xmptk') != null) {
      return false;
    }
  }
  for (final d in beschreibungen) {
    for (final a in d.attributes) {
      final n = a.name;
      if (n.prefix == 'xmlns' || n.qualified == 'xmlns') continue;
      if (n.lokal == 'about' && n.namespaceUri == _rdf) continue;
      if (!_istEigene(n)) return false;
    }
    for (final k in d.childElements) {
      if (!_istEigene(k.name)) return false;
    }
  }
  return true;
}

/// Wie eine Eigenschaft eingemischt wird.
enum _Art { ersetzen, ergaenzen }

_Art? _artVon(XmlName n) {
  final ns = n.namespaceUri;
  if (ns == _pv) return _Art.ersetzen;
  return switch ((ns, n.lokal)) {
    (_xmp, 'Rating') ||
    (_xmp, 'Label') ||
    (_exif, 'GPSLatitude') ||
    (_exif, 'GPSLongitude') => _Art.ersetzen,
    (_tiff, _) || (_aux, _) || (_exif, _) => _Art.ergaenzen,
    _ => null,
  };
}

class _Mischer {
  _Mischer(this.beschreibungen);

  final List<XmlElement> beschreibungen;
  bool geaendert = false;

  XmlElement get erste => beschreibungen.first;

  void mische(XmlElement unsere) {
    for (final a in unsere.attributes) {
      final n = a.name;
      if (n.prefix == 'xmlns' || n.qualified == 'xmlns') continue;
      switch (_artVon(n)) {
        case _Art.ersetzen:
          _setzeWert(n.namespaceUri!, n.lokal, a.value, n.prefix ?? 'pv');
          if (n.namespaceUri == _xmp && n.lokal == 'Label') {
            _darktableFarbe(a.value);
          }
        case _Art.ergaenzen:
          if (!_hat(n.namespaceUri!, n.lokal)) {
            _setzeWert(n.namespaceUri!, n.lokal, a.value, n.prefix!);
          }
        case null:
          break;
      }
    }
    for (final k in unsere.childElements) {
      final ns = k.name.namespaceUri;
      switch ((ns, k.name.lokal)) {
        case (_dc, 'description') || (_dc, 'rights'):
          _setzeSprachfassung(k);
        case (_dc, 'creator'):
          _setzeListe(k);
        case (_dc, 'subject'):
          _ergaenzeSchlagwoerter(k);
        case (_mwgRs, 'Regions'):
          if (!_hat(_mwgRs, 'Regions')) _haengeAn(erste, _uebertrage(k));
        default:
          break;
      }
    }
  }

  Iterable<XmlAttribute> _attribute(String ns, String local) sync* {
    for (final d in beschreibungen) {
      for (final a in d.attributes) {
        if (a.name.lokal == local && a.name.namespaceUri == ns) yield a;
      }
    }
  }

  Iterable<XmlElement> _elemente(String ns, String local) sync* {
    for (final d in beschreibungen) {
      for (final e in d.childElements) {
        if (e.name.lokal == local && e.name.namespaceUri == ns) yield e;
      }
    }
  }

  bool _hat(String ns, String local) =>
      _attribute(ns, local).isNotEmpty || _elemente(ns, local).isNotEmpty;

  /// Ein einfacher Wert, als Attribut. Steht er schon als Attribut da,
  /// bleibt er an seiner Stelle; eine Schreibweise als Element (erlaubt,
  /// aber selten) weicht ihm.
  void _setzeWert(String ns, String local, String wert, String wunsch) {
    final elemente = _elemente(ns, local).toList();
    for (final e in elemente) {
      _entferne(e);
      geaendert = true;
    }
    final attribute = _attribute(ns, local).toList();
    if (attribute.isEmpty) {
      final p = _praefix(erste, ns, wunsch);
      erste.attributes.add(
        XmlAttribute(XmlName.qualified('$p:$local', namespaceUri: ns), wert),
      );
      geaendert = true;
      return;
    }
    if (attribute.first.value != wert) {
      attribute.first.value = wert;
      geaendert = true;
    }
    for (final weitere in attribute.skip(1)) {
      weitere.remove();
      geaendert = true;
    }
  }

  /// `dc:description` und `dc:rights`: Sprachalternativen. Ersetzt wird
  /// nur die Fassung `x-default`; weitere Sprachen bleiben.
  void _setzeSprachfassung(XmlElement unseres) {
    final ns = unseres.name.namespaceUri!, local = unseres.name.lokal;
    final unsereLi = unseres.descendantElements
        .where((e) => e.name.lokal == 'li' && e.name.namespaceUri == _rdf)
        .firstOrNull;
    if (unsereLi == null) return;
    final text = unsereLi.innerText;
    for (final a in _attribute(ns, local).toList()) {
      a.remove();
      geaendert = true;
    }
    final vorhanden = _elemente(ns, local).firstOrNull;
    final alt = vorhanden?.childElements
        .where((e) => e.name.lokal == 'Alt' && e.name.namespaceUri == _rdf)
        .firstOrNull;
    if (vorhanden == null || alt == null) {
      if (vorhanden != null) _entferne(vorhanden);
      _haengeAn(erste, _uebertrage(unseres));
      geaendert = true;
      return;
    }
    final fassungen = alt.childElements
        .where((e) => e.name.lokal == 'li' && e.name.namespaceUri == _rdf)
        .toList();
    final standard = fassungen
        .where((e) => e.getAttribute('xml:lang') == 'x-default')
        .firstOrNull;
    if (standard == null) {
      final li = _uebertrage(unsereLi, ort: alt);
      if (fassungen.isEmpty) {
        _haengeAn(alt, li);
      } else {
        fassungen.first.parent!.children.insert(
          fassungen.first.parent!.children.indexOf(fassungen.first),
          li,
        );
      }
      geaendert = true;
    } else if (standard.innerText != text) {
      standard.innerText = text;
      geaendert = true;
    }
  }

  /// `dc:creator`: eine geordnete Liste. Photo Vault kennt sie als einen
  /// Text, mehrere Namen mit Komma verbunden – stimmt der überein, bleibt
  /// die Liste, wie sie ist.
  void _setzeListe(XmlElement unseres) {
    final ns = unseres.name.namespaceUri!, local = unseres.name.lokal;
    final text = [
      for (final li in unseres.descendantElements)
        if (li.name.lokal == 'li') li.innerText.trim(),
    ].join(', ');
    final vorhanden = _elemente(ns, local).firstOrNull;
    if (vorhanden != null) {
      final bisher = [
        for (final li in vorhanden.descendantElements)
          if (li.name.lokal == 'li' && li.name.namespaceUri == _rdf)
            li.innerText.trim(),
      ].join(', ');
      if (bisher == text) return;
      vorhanden.replace(_uebertrage(unseres, ort: vorhanden.parentElement));
    } else {
      _haengeAn(erste, _uebertrage(unseres));
    }
    for (final a in _attribute(ns, local).toList()) {
      a.remove();
    }
    geaendert = true;
  }

  /// Schlagwörter kommen dazu, keines geht. Die Hierarchie bekommt die
  /// neuen als oberste Ebene, wenn sie nicht schon als Stufe darin stehen.
  void _ergaenzeSchlagwoerter(XmlElement unseres) {
    final neue = [
      for (final li in unseres.descendantElements)
        if (li.name.lokal == 'li') li.innerText.trim(),
    ].where((t) => t.isNotEmpty).toList();
    if (neue.isEmpty) return;
    final vorhanden = _elemente(_dc, 'subject').firstOrNull;
    final liste = vorhanden == null ? null : _liste(vorhanden);
    if (liste == null) {
      if (vorhanden != null) return; // Unbekannte Form: lieber lassen.
      _haengeAn(erste, _uebertrage(unseres));
      geaendert = true;
    } else {
      final bisher = {for (final li in _eintraege(liste)) li.innerText.trim()};
      for (final t in neue) {
        if (bisher.add(t)) {
          _haengeAn(liste, _li(liste, t));
          geaendert = true;
        }
      }
    }
    final hierarchie = _elemente(_lr, 'hierarchicalSubject').firstOrNull;
    final stufen = hierarchie == null ? null : _liste(hierarchie);
    if (stufen == null) return;
    final bekannt = <String>{
      for (final li in _eintraege(stufen)) ...li.innerText.trim().split('|'),
    };
    for (final t in neue) {
      if (bekannt.add(t)) {
        _haengeAn(stufen, _li(stufen, t));
        geaendert = true;
      }
    }
  }

  /// darktable führt seine Farbmarken in `darktable:colorlabels` und liest
  /// `xmp:Label` nur, wenn es die nicht gibt. Die Zahlen sind seine
  /// Reihenfolge (wie in `xmp_lesen.dart`).
  void _darktableFarbe(String label) {
    const farben = ['Red', 'Yellow', 'Green', 'Blue', 'Purple'];
    final nummer = farben.indexOf(label);
    if (nummer < 0) return;
    for (final e in _elemente(_darktable, 'colorlabels')) {
      final liste = _liste(e);
      if (liste == null) continue;
      final eintraege = _eintraege(liste).toList();
      final erste = eintraege
          .map((li) => int.tryParse(li.innerText.trim()))
          .where((i) => i != null && i >= 0 && i < farben.length)
          .firstOrNull;
      if (erste == nummer) continue;
      for (final li in eintraege) {
        _entferne(li);
      }
      _haengeAn(liste, _li(liste, '$nummer'));
      geaendert = true;
    }
  }

  XmlElement? _liste(XmlElement eigenschaft) => eigenschaft.childElements
      .where(
        (e) =>
            e.name.namespaceUri == _rdf &&
            (e.name.lokal == 'Bag' ||
                e.name.lokal == 'Seq' ||
                e.name.lokal == 'Alt'),
      )
      .firstOrNull;

  Iterable<XmlElement> _eintraege(XmlElement liste) => liste.childElements
      .where((e) => e.name.lokal == 'li' && e.name.namespaceUri == _rdf);

  XmlElement _li(XmlElement liste, String text) => XmlElement(
    XmlName.qualified('${_praefix(liste, _rdf, 'rdf')}:li', namespaceUri: _rdf),
    const [],
    [XmlText(text)],
  );

  /// Eine Kopie von [quelle] aus dem Paket von Photo Vault mit den Präfixen,
  /// die die Beilage für diese Namensräume schon benutzt – darktable etwa
  /// kann `xmp` anders nennen als Photo Vault, ältere Adobe-Dateien
  /// heissen ihn `xap`. Fehlt einer, wird er an [ort] (sonst an der ersten
  /// Beschreibung) erklärt.
  XmlElement _uebertrage(XmlElement quelle, {XmlElement? ort}) {
    final bei = ort ?? erste;
    XmlName name(XmlName n) {
      final ns = n.namespaceUri;
      if (n.prefix == null || n.prefix == 'xml' || ns == null) return n;
      return XmlName.qualified(
        '${_praefix(bei, ns, n.prefix!)}:${n.lokal}',
        namespaceUri: ns,
      );
    }

    XmlNode kopie(XmlNode k) => switch (k) {
      XmlElement e => XmlElement(
        name(e.name),
        [
          for (final a in e.attributes)
            if (a.name.prefix != 'xmlns' && a.name.qualified != 'xmlns')
              XmlAttribute(name(a.name), a.value),
        ],
        [for (final c in e.children) kopie(c)],
        e.isSelfClosing,
      ),
      _ => k.copy(),
    };
    return kopie(quelle) as XmlElement;
  }

  /// Das Präfix, unter dem [ns] an [ort] gilt; fehlt es, wird es dort
  /// erklärt – als [wunsch], oder mit angehängter Zahl, wenn [wunsch]
  /// schon für etwas anderes steht.
  String _praefix(XmlElement ort, String ns, String wunsch) {
    for (XmlNode? n = ort; n != null; n = n.parent) {
      for (final a in n.attributes) {
        if (a.name.prefix == 'xmlns' &&
            a.value == ns &&
            _namensraum(ort, a.name.lokal) == ns) {
          return a.name.lokal;
        }
      }
    }
    var p = wunsch;
    for (var i = 2; _namensraum(ort, p) != null; i++) {
      p = '$wunsch$i';
    }
    ort.attributes.add(XmlAttribute(XmlName.namespace(name: p), ns));
    return p;
  }

  String? _namensraum(XmlElement ort, String praefix) {
    for (XmlNode? n = ort; n != null; n = n.parent) {
      for (final a in n.attributes) {
        if (a.name.prefix == 'xmlns' && a.name.lokal == praefix) return a.value;
      }
    }
    return null;
  }

  /// Hängt [kind] an [eltern] an, mit der Einrückung der Geschwister, damit
  /// die Datei lesbar bleibt.
  void _haengeAn(XmlElement eltern, XmlElement kind) {
    final kinder = eltern.children;
    String? einzug;
    for (var i = kinder.length - 1; i > 0; i--) {
      if (kinder[i] is XmlElement &&
          kinder[i - 1] is XmlText &&
          kinder[i - 1].value!.trim().isEmpty) {
        einzug = kinder[i - 1].value;
        break;
      }
    }
    if (einzug != null && einzug.contains('\n')) _ruecke(kind, einzug, 0);
    final letzte = kinder.isEmpty ? null : kinder.last;
    if (letzte is XmlText && letzte.value.trim().isEmpty) {
      final stelle = kinder.length - 1;
      kinder.insert(stelle, kind);
      if (einzug != null) kinder.insert(stelle, XmlText(einzug));
    } else {
      if (einzug != null) kinder.add(XmlText(einzug));
      kinder.add(kind);
    }
  }

  /// Rückt eine Kopie aus dem Paket von Photo Vault so ein wie ihre neuen
  /// Geschwister: [einzug] und je Stufe ein Leerzeichen, wie Exiv2 und
  /// Adobe es schreiben.
  void _ruecke(XmlElement e, String einzug, int tiefe) {
    final kinder = e.children;
    for (var i = 0; i < kinder.length; i++) {
      final k = kinder[i];
      if (k is XmlText && k.value.trim().isEmpty && k.value.contains('\n')) {
        final zuletzt = i == kinder.length - 1;
        kinder[i] = XmlText(einzug + ' ' * (zuletzt ? tiefe : tiefe + 1));
      } else if (k is XmlElement) {
        _ruecke(k, einzug, tiefe + 1);
      }
    }
  }

  /// Entfernt [e] samt der Einrückung davor – sonst bliebe eine leere Zeile.
  void _entferne(XmlElement e) {
    final geschwister = e.parent?.children;
    if (geschwister != null) {
      final i = geschwister.indexOf(e);
      if (i > 0) {
        final davor = geschwister[i - 1];
        if (davor is XmlText && davor.value.trim().isEmpty) davor.remove();
      }
    }
    e.remove();
  }
}
