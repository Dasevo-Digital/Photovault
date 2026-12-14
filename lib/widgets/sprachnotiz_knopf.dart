import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:kern/db/database.dart';
import 'package:kern/services/whisper_mel.dart' show whisperAbtastrate;
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../services/meldungsdienst.dart';
import '../services/native_image_converter.dart';
import '../state/library_state.dart';

/// Endungen, die sich als Sprachnotiz anhängen lassen – was das Telefon
/// beim Diktieren schreibt. Ogg und Opus (etwa Sprachnachrichten aus
/// Messengern) nur, wo ffmpeg den Ton liest: AVFoundation unter macOS
/// öffnet den Ogg-Container nicht (#617).
List<String> get sprachnotizEndungen => [
  'm4a',
  'mp3',
  'wav',
  'aac',
  'caf',
  if (!Platform.isMacOS) ...['ogg', 'opus'],
];

/// Hängt eine eingesprochene Erinnerung an ein Foto (#609): Eine
/// Audiodatei wird mit Whisper abgeschrieben und als Text ans Foto
/// gehängt, durchsuchbar und im Infoblatt unter „Gesprochen“. Steht dort
/// schon etwas, kommt die neue Notiz dazu.
class SprachnotizKnopf extends StatefulWidget {
  const SprachnotizKnopf({super.key, required this.asset});

  final AssetData asset;

  @override
  State<SprachnotizKnopf> createState() => _SprachnotizKnopfState();
}

class _SprachnotizKnopfState extends State<SprachnotizKnopf> {
  var _arbeitet = false;

  Future<void> _anhaengen() async {
    final t = AppTexte.of(context);
    final library = context.read<LibraryState>();
    if (!library.spracherkennungHalter.installiert) {
      melde.hinweis(t.sprachnotizModellFehlt);
      return;
    }
    final wahl = await FilePicker.pickFiles(
      dialogTitle: t.sprachnotizWaehlen,
      type: FileType.custom,
      allowedExtensions: sprachnotizEndungen,
    );
    final pfad = wahl.singleOrNull?.path;
    if (pfad == null || !mounted) return;
    setState(() => _arbeitet = true);
    try {
      // Derselbe Weg wie der Ton eines Videos: AVFoundation bzw. ffmpeg
      // lesen auch reine Tondateien.
      // Dieselbe Grenze wie beim Ton der Videos: Drei Stunden Aufnahme
      // wären rund 345 MB im Speicher und eine Rechnung über Dutzende
      // Minuten (#617).
      final ton = await NativeImageConverter.videoTon(
        File(pfad),
        hoechstensSekunden: LibraryState.transkriptHoechstensSekunden,
      );
      final gekuerzt =
          ton != null &&
          ton.length >=
              LibraryState.transkriptHoechstensSekunden * whisperAbtastrate;
      final gehoert = ton == null || ton.isEmpty
          ? null
          : await library.spracherkennungHalter.mit(
              (s) => s.transkribiere(ton),
            );
      final text = gehoert?.text.trim() ?? '';
      if (text.isEmpty) {
        melde.warnung(t.sprachnotizNichtsGehoert);
        return;
      }
      final bisher = widget.asset.transkript?.trim() ?? '';
      await library.db.fuehreAus(
        SprachnotizSetzen(
          widget.asset.id,
          bisher.isEmpty ? text : '$bisher\n\n$text',
          sprache: gehoert?.sprache ?? widget.asset.transkriptSprache,
        ),
      );
      if (gekuerzt) {
        melde.hinweis(
          t.sprachnotizGekuerzt(
            LibraryState.transkriptHoechstensSekunden ~/ 60,
          ),
        );
      } else {
        melde.erfolg(t.sprachnotizFertig);
      }
    } catch (e) {
      melde.fehler(t.sprachnotizFehler('$e'));
    } finally {
      if (mounted) setState(() => _arbeitet = false);
    }
  }

  Future<void> _entfernen() async {
    await context.read<LibraryState>().db.fuehreAus(
      SprachnotizSetzen(widget.asset.id, null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTexte.of(context);
    final vorhanden = (widget.asset.transkript ?? '').trim().isNotEmpty;
    return Wrap(
      spacing: 8,
      children: [
        TextButton.icon(
          onPressed: _arbeitet ? null : _anhaengen,
          icon: _arbeitet
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.mic_none_outlined, size: 18),
          label: Text(_arbeitet ? t.sprachnotizLaeuft : t.sprachnotizAnhaengen),
        ),
        if (vorhanden && !_arbeitet)
          TextButton.icon(
            onPressed: _entfernen,
            icon: const Icon(Icons.close, size: 18),
            label: Text(t.sprachnotizEntfernen),
          ),
      ],
    );
  }
}
