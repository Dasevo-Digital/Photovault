import 'package:flutter/material.dart';
import 'package:kern/services/exif_camera.dart';
import 'package:kern/services/lensfun_datenbank.dart';

import '../l10n/app_localizations.dart';
import '../services/native_image_converter.dart' show Objektivkorrekturstand;
import '../theme/app_theme.dart';

/// Was das Entwickeln zum Lensfun-Profil einer Aufnahme sagt (#792): welches
/// Profil gefunden wurde und was es korrigiert, oder klar, dass es keines
/// gibt und warum. `null`, wo Lensfun gar nicht in Frage kommt.
///
/// - **Kein RAW, nicht lesbar:** nichts – der Satz unter dem Schalter sagt
///   schon alles.
/// - **Am Mac mit Profil in Core Image** ([coreImageKenntObjektiv]): nichts,
///   denn dann gilt Apples Korrektur und Lensfun bleibt liegen.
/// - **Noch nicht gesucht** ([suche] `null`): nichts, statt kurz „kein
///   Profil“ zu zeigen.
String? objektivprofilText(
  AppTexte t, {
  required Objektivkorrekturstand stand,
  required Objektivsuche? suche,
  required CameraInfo? kamera,
  required bool coreImageKenntObjektiv,
}) {
  if (suche == null) return null;
  if (stand == Objektivkorrekturstand.keinRaw ||
      stand == Objektivkorrekturstand.nichtLesbar) {
    return null;
  }
  if (coreImageKenntObjektiv && stand == Objektivkorrekturstand.verfuegbar) {
    return null;
  }
  switch (suche.grund) {
    case Profilgrund.gefunden:
      final p = suche.profil!;
      final sony = stand == Objektivkorrekturstand.ausDerDatei;
      final teile = [
        if (p.hatVerzeichnung && !sony) t.entwObjektivTeilVerzeichnung,
        if (p.hatFarbquerfehler) t.entwObjektivTeilFarbquerfehler,
        if (p.hatRandabdunklung) t.entwObjektivTeilRandabdunklung,
      ];
      final o = suche.objektiv!;
      final k = suche.kamera!;
      final satz = t.entwObjektivprofilGefunden(
        mitHersteller(o.hersteller, o.modell),
        mitHersteller(k.hersteller, k.modell),
        teile.join(', '),
      );
      return sony && p.hatVerzeichnung
          ? '$satz ${t.entwObjektivprofilOhneVerzeichnung}'
          : satz;
    case Profilgrund.keineDatenbank:
      return t.entwObjektivprofilKeineDatenbank;
    case Profilgrund.keineAngaben:
      return t.entwObjektivprofilKeineAngaben;
    case Profilgrund.kameraUnbekannt:
      return t.entwObjektivprofilKameraUnbekannt(
        mitHersteller(kamera?.make ?? '', kamera?.model ?? '').trim(),
      );
    case Profilgrund.objektivUnbekannt:
      final name = kamera?.lensModel?.trim();
      return (name == null || name.isEmpty || name.startsWith('--'))
          ? t.entwObjektivprofilOhneObjektivname
          : t.entwObjektivprofilObjektivUnbekannt(name);
    case Profilgrund.keineBrennweite:
      return t.entwObjektivprofilKeineBrennweite;
  }
}

/// „Canon EOS R5“ statt „Canon Canon EOS R5“: den Hersteller nur voranstellen,
/// wenn das Modell ihn nicht schon nennt.
String mitHersteller(String hersteller, String modell) {
  final h = hersteller.trim();
  final m = modell.trim();
  if (h.isEmpty) return m;
  final erstes = h.split(RegExp(r'[\s,]+')).first.toLowerCase();
  return m.toLowerCase().startsWith(erstes) ? m : '$h $m';
}

/// Die Zeile zum Profil und der Hinweis auf die Handregler, unter dem
/// Schalter der Objektivkorrektur.
class ObjektivprofilHinweis extends StatelessWidget {
  const ObjektivprofilHinweis({
    super.key,
    required this.stand,
    required this.suche,
    required this.kamera,
    required this.coreImageKenntObjektiv,
  });

  final Objektivkorrekturstand stand;
  final Objektivsuche? suche;
  final CameraInfo? kamera;
  final bool coreImageKenntObjektiv;

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final profil = objektivprofilText(
      t,
      stand: stand,
      suche: suche,
      kamera: kamera,
      coreImageKenntObjektiv: coreImageKenntObjektiv,
    );
    const stil = TextStyle(color: DunkleFlaeche.hinweis, fontSize: 11);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (profil != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              profil,
              key: const ValueKey('objektivprofil'),
              style: stil.copyWith(
                color: suche?.gefunden ?? false ? Colors.white70 : null,
              ),
            ),
          ),
        Text(t.entwObjektivHandHinweis, style: stil),
      ],
    );
  }
}
