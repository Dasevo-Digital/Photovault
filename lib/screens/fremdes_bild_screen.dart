import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:kern/db/database.dart';
import 'package:kern/db/rasterzeile.dart';
import 'package:kern/services/bild_lesen.dart';
import 'package:kern/services/fremdes_bild.dart';
import 'package:kern/services/pruefsumme.dart';
import 'package:kern/berechne.dart';

import '../l10n/app_localizations.dart';
import '../services/native_image_converter.dart';
import '../state/library_state.dart';
import '../theme/app_spacing.dart';
import '../widgets/asset_thumbnail_tile.dart';
import 'asset_viewer_screen.dart';

/// Mit einem fremden Bild suchen: „Haben wir das schon?“ (#610). Die
/// Rechnung steht im Kern (fremdes_bild.dart); hier wird das Bild gelesen,
/// durch den Bildteil von CLIP geschickt und das Ergebnis gezeigt.
typedef _Ergebnis = ({FremdesBildFund fund, bool ohneBildsuche, bool unlesbar});

class FremdesBildScreen extends StatefulWidget {
  const FremdesBildScreen({
    super.key,
    required this.library,
    required this.pfad,
  });

  final LibraryState library;
  final String pfad;

  @override
  State<FremdesBildScreen> createState() => _FremdesBildScreenState();
}

class _FremdesBildScreenState extends State<FremdesBildScreen> {
  late final Future<_Ergebnis> _suche = _suchen();

  Future<_Ergebnis> _suchen() async {
    final db = widget.library.db;
    final pruefsumme = await pruefsummeDerDatei(widget.pfad);
    final halter = widget.library.clipBildHalter;
    if (!halter.installiert) {
      return (
        fund: await sucheFremdesBild(db, pruefsumme: pruefsumme),
        ohneBildsuche: true,
        unlesbar: false,
      );
    }
    final bild = await _bildFuerSuche();
    if (bild == null) {
      // HEIC, RAW & Co., die weder das Bildwerkzeug noch das Paket image
      // lesen: Der genaue Vergleich über die Prüfsumme gilt trotzdem.
      return (
        fund: await sucheFremdesBild(db, pruefsumme: pruefsumme),
        ohneBildsuche: false,
        unlesbar: true,
      );
    }
    final vektor = await halter.mit((c) => c.embedImage(bild));
    return (
      fund: await sucheFremdesBild(
        db,
        pruefsumme: pruefsumme,
        vektor: vektor,
        vektoren: await widget.library.cachedEmbeddings(),
      ),
      ohneBildsuche: false,
      unlesbar: false,
    );
  }

  /// Das Bild klein genug für CLIP (224 px): erst über das Bildwerkzeug,
  /// das auch HEIC, RAW, AVIF und JXL liest und gleich verkleinert, sonst
  /// über das Paket image (#617).
  Future<img.Image?> _bildFuerSuche() async {
    final datei = File(widget.pfad);
    final jpeg = await NativeImageConverter.convertToJpegBytes(
      datei,
      maxDimension: 1024,
      objektivkorrektur: false,
    );
    if (jpeg != null) {
      if (await berechne(decodeImageBytes, jpeg) case final bild?) {
        return bild;
      }
    }
    return berechne(decodeImageBytes, await datei.readAsBytes());
  }

  void _oeffnen(List<AssetData> liste, int i) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => AssetViewerScreen(
          assets: liste,
          initialIndex: i,
          paths: widget.library.paths,
          db: widget.library.db,
          library: widget.library,
          onToggleFavorite: (a) =>
              widget.library.db.fuehreAus(FavoritSetzen([a.id], !a.isFavorite)),
        ),
      ),
    );
  }

  Widget _raster(List<AssetData> liste) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 160,
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
    ),
    itemCount: liste.length,
    itemBuilder: (context, i) => AssetThumbnailTile(
      asset: Rasterzeile.aus(liste[i]),
      paths: widget.library.paths,
      onTap: () => _oeffnen(liste, i),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final titel = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(t.fremdesBildTitel)),
      body: FutureBuilder(
        future: _suche,
        builder: (context, s) {
          if (s.hasError) {
            return Center(child: Text(t.fremdesBildUnlesbar));
          }
          final d = s.data;
          if (d == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final f = d.fund;
          final antwort = f.gleich.isNotEmpty
              ? t.fremdesBildGleich
              : f.fastGleich.isNotEmpty
              ? t.fremdesBildFastGleich
              : t.fremdesBildNicht;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(widget.pfad),
                      width: 160,
                      height: 160,
                      fit: BoxFit.cover,
                      cacheWidth: 320,
                      errorBuilder: (_, _, _) => const SizedBox(
                        width: 160,
                        height: 160,
                        child: Icon(Icons.image_not_supported_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(antwort, style: titel),
                        if (d.ohneBildsuche) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(t.fremdesBildOhneBildsuche),
                        ],
                        if (d.unlesbar) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(t.fremdesBildNurPruefsumme),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (f.gleich.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(t.fremdesBildGleichKopf, style: titel),
                const SizedBox(height: AppSpacing.sm),
                _raster(f.gleich),
              ],
              if (f.fastGleich.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(t.fremdesBildFastGleichKopf, style: titel),
                const SizedBox(height: AppSpacing.sm),
                _raster([for (final x in f.fastGleich) x.asset]),
              ],
              if (f.aehnlich.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(t.fremdesBildAehnlichKopf, style: titel),
                const SizedBox(height: AppSpacing.sm),
                _raster([for (final x in f.aehnlich) x.asset]),
              ],
            ],
          );
        },
      ),
    );
  }
}
