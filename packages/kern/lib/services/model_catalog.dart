/// Katalog aller lokal nutzbaren, quelloffenen KI-Modelle. Ähnlich wie
/// digiKam (das seine Gesichtserkennungs- und Objekterkennungs-Modelle
/// automatisch von einem KDE-Server lädt), lädt PhotoVault diese Dateien
/// bei Bedarf direkt aus offiziellen, öffentlichen Repositories – es werden
/// keine Modellgewichte mit der App selbst ausgeliefert (zu groß, und so
/// bleibt immer nachvollziehbar, woher sie stammen und unter welcher
/// Lizenz sie stehen).
///
/// Alle Modelle hier sind quelloffen und stammen aus etablierten,
/// öffentlichen Projekten:
///   - YuNet / SFace: Teil von OpenCV Zoo (Apache-2.0)
///   - CLIP: OpenAI-Originalgewichte (MIT), hier als von der Community
///     bereitgestellte ONNX-Exporte (Xenova/transformers.js-Projekt, MIT)
///
/// Falls sich die Downloadpfade auf HuggingFace/GitHub ändern, reicht es,
/// die URLs in dieser Datei anzupassen.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import 'ocr_service.dart';

class ModelFile {
  final String fileName; // Zieldateiname im models-Ordner
  final String url;

  /// SHA-256-Prüfsumme der Datei am [url] (kleingeschrieben, hex). Wird nach
  /// jedem Download verglichen (siehe ModelDownloadService) – schlägt der
  /// Vergleich fehl, wird die heruntergeladene Datei verworfen. Schützt vor
  /// stillschweigend veränderten/kompromittierten Downloads, da hier ONNX-
  /// Modelldateien direkt in die App-Inferenz geladen werden.
  ///
  /// **Sie wirkte lange nur genau einmal**, nämlich beim Herunterladen:
  /// Danach fragte `isEntryInstalled` allein, ob die Datei *da* ist. Eine
  /// später ausgetauschte Modelldatei fiel nie wieder auf, und eine im
  /// Katalog geänderte Adresse erreichte niemanden, der das Modell schon
  /// hatte. Beides hängt jetzt an [bytes] (billig, immer) und
  /// `ModelDownloadService.pruefe` (gründlich, auf Verlangen).
  final String sha256;

  /// Länge der Datei am [url] in Bytes.
  ///
  /// Nicht abgetippt, sondern aus den Kopfzeilen der Auslieferung geholt
  /// und gegen die tatsächlich installierten Dateien gegengelesen – bei
  /// HuggingFace steht in `x-linked-etag` genau die SHA-256 oben, was
  /// beides in einem Zug bestätigt.
  ///
  /// Wozu: Ein `stat` kostet nichts und beantwortet zwei Fragen, für die
  /// es sonst 2,6 Sekunden Prüfsummenrechnung bräuchte – ist die Datei
  /// abgeschnitten, und ist es überhaupt die Fassung, die der Katalog
  /// heute will? Was eine Grösse **nicht** beantwortet: ob jemand sie
  /// gegen eine gleich grosse andere getauscht hat. Dafür gibt es
  /// `pruefe`.
  final int bytes;

  const ModelFile(this.fileName, this.url, this.sha256, this.bytes);
}

class ModelCatalogEntry {
  final String id;

  /// Herkunft der Gewichte – dokumentiert, nicht angezeigt.
  final String sourceUrl;
  final List<ModelFile> files;

  /// Dateien, die die App aus den heruntergeladenen selbst erzeugt.
  ///
  /// Sie stehen in keinem Download und haben keine Prüfsumme – aber sie
  /// liegen im selben Ordner, belegen Platz und müssen beim Löschen des
  /// Eintrags mit verschwinden. Ohne diese Liste bliebe eine solche Datei
  /// für immer liegen, weil niemand mehr weiss, wozu sie gehört.
  final List<String> abgeleiteteDateien;

  const ModelCatalogEntry({
    required this.id,
    required this.sourceUrl,
    required this.files,
    this.abgeleiteteDateien = const [],
  });
}

class ModelCatalog {
  static const faceDetection = ModelCatalogEntry(
    id: 'face_detection_yunet',
    sourceUrl:
        'https://github.com/opencv/opencv_zoo/tree/main/models/face_detection_yunet',
    files: [
      ModelFile(
        'face_detection_yunet.onnx',
        'https://github.com/opencv/opencv_zoo/raw/main/models/face_detection_yunet/face_detection_yunet_2023mar.onnx',
        '8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4',
        232589,
      ),
    ],
  );

  static const faceRecognition = ModelCatalogEntry(
    id: 'face_recognition_sface',
    sourceUrl:
        'https://github.com/opencv/opencv_zoo/tree/main/models/face_recognition_sface',
    files: [
      ModelFile(
        'face_recognition_sface.onnx',
        'https://github.com/opencv/opencv_zoo/raw/main/models/face_recognition_sface/face_recognition_sface_2021dec.onnx',
        '0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79',
        38696353,
      ),
    ],
  );

  /// CLIP ViT-B/32 – Bildsuche, KI-Schlagwörter, Duplikate und Serien.
  ///
  /// **In fp32, und das ist seit dem 02.09.2026 wieder eine Entscheidung
  /// und kein Versehen.** In der 21. Prüfrunde wurden beide Encoder auf
  /// fp16 umgestellt; gemessen wurde damals die *Qualität* (600 echte
  /// Fotos, `docs/clip_quantisierung.md`: Kosinus 0,999999, Suche 60 von
  /// 60, gespeicherte Einbettungen bleiben gültig). Nicht gemessen wurde,
  /// ob die Dateien sich überhaupt **laden** lassen – und das tun sie
  /// nicht:
  ///
  /// ```
  /// SESSION_CREATION_FAILED  graph_utils.cc:30  GetIndexFromName
  ///   InsertedPrecisionFreeCast_/text_model/final_layer_norm/…
  ///   for node: …/layer_norm1/Mul/SimplifiedLayerNormFusion/
  /// ```
  ///
  /// Beide Encoder, derselbe Fehler. Die mitgelieferte ONNX Runtime
  /// (1.23.0) fügt bei fp16 auf der CPU Umwandlungsknoten ein und
  /// verschluckt sich anschliessend an der eigenen LayerNorm-Verschmelzung.
  /// ONNX Runtime 1.19 in Python lädt dieselben Dateien anstandslos – die
  /// Fassung entscheidet, nicht die Datei.
  ///
  /// **Warum es einen Monat lang niemandem auffiel**, und das ist die
  /// eigentliche Lehre: Der Prüfstand liest die Modelle aus dem Container
  /// des Testbaus, und dort lagen noch die fp32-Dateien vom 17.08. Jede
  /// Sonde seit der Umstellung hat ein Modell geprüft, das die App gar
  /// nicht ausliefert. Dagegen steht jetzt
  /// `integration_test/clip_modelle_laden_test.dart`, das **beide**
  /// Encoder wirklich öffnet.
  ///
  /// uint8 bleibt ebenfalls draussen, aus dem alten Grund: Der Kosinus
  /// zwischen beiden Fassungen desselben Fotos liegt bei 0,9236 – auf
  /// einer Skala, auf der zwei *verschiedene* Fotos bei 0,477 liegen, ist
  /// das weit weg. Schneller ist es obendrein nicht (20,0 gegen 16,8 ms).
  ///
  /// CoreML wurde mitgemessen und bringt hier nichts (17,1 gegen 16,8 ms),
  /// anders als bei [neuralRestore] – ein Faltungsnetz auf grossen Kacheln
  /// und ein Aufmerksamkeitsnetz auf 224×224 sind verschiedene Lasten.
  ///
  /// **Warum die Ausfuhr von Xenova und nicht die von Immich.** Immich
  /// liefert dasselbe Modell unter `immich-app/ViT-B-32__openai`, und die
  /// Gewichte sind bitgleich – 116 der grossen Tensoren stimmen Byte für
  /// Byte überein, der Rest unterscheidet sich nur in der Verpackung der
  /// Aufmerksamkeit (drei Matrizen 768×768 gegen eine 768×2304).
  /// Verschieden sind trotzdem die Einbettungen, Kosinus 0,952 bis 0,966:
  ///
  /// ```
  /// unser    Sigmoid × 12   ->  QuickGELU,  x · sigma(1,702 x)
  /// immich   Erf     × 12   ->  GELU (exakt)
  /// ```
  ///
  /// **OpenAI hat CLIP mit QuickGELU trainiert.** OpenCLIP hat seine
  /// Vorgabe später auf `nn.GELU` umgestellt und führt die passenden
  /// Bauformen unter dem Zusatz `-quickgelu`; wer die OpenAI-Gewichte in
  /// die Bauform ohne diesen Zusatz lädt, zahlt Genauigkeit. Tauscht man
  /// in Immichs Graphen die zwölf GELU-Blöcke gegen QuickGELU, steigt der
  /// Kosinus auf 0,99999988 – dieselbe Rechnung. Unsere Ausfuhr ist also
  /// die, die zu den Gewichten passt. Siehe
  /// `docs/immich_modellvergleich.md`.
  static const clip = ModelCatalogEntry(
    id: 'clip_vit_b32',
    sourceUrl: 'https://huggingface.co/Xenova/clip-vit-base-patch32',
    files: [
      ModelFile(
        'clip_image_encoder.onnx',
        'https://huggingface.co/Xenova/clip-vit-base-patch32/resolve/main/onnx/vision_model.onnx',
        'fd6e1402a588279d1723c7534d4bcba5bc0b14b47dfab0e46f8c47b8270d7d40',
        351685709,
      ),
      ModelFile(
        'clip_text_encoder.onnx',
        'https://huggingface.co/Xenova/clip-vit-base-patch32/resolve/main/onnx/text_model.onnx',
        '3f6571f5bad13a97c469c1622e1cfc4d9aef78b79fdbfcff804ca357bfada8cc',
        254058553,
      ),
      ModelFile(
        'vocab.json',
        'https://huggingface.co/openai/clip-vit-base-patch32/resolve/main/vocab.json',
        '5047b556ce86ccaf6aa22b3ffccfc52d391ea4accdab9c2f2407da5b742d4363',
        862328,
      ),
      ModelFile(
        'merges.txt',
        'https://huggingface.co/openai/clip-vit-base-patch32/resolve/main/merges.txt',
        'f526393189112391ce6f9795d4695f704121ce452c3aad1f5335cc41337eba85',
        524657,
      ),
    ],
  );

  /// SAM (Segment Anything) ViT-Base, quantisiert – für KI-Objektmasken im
  /// Entwickeln-Screen (siehe SegmentationService, DevelopMasks). Zwei
  /// Teilmodelle wie bei CLIP: ein schwerer Bild-Encoder (einmal pro Foto
  /// berechnet) und ein leichter, promptbarer Masken-Decoder (ein einzelner
  /// Forward-Pass pro Klick, kein Mehrschritt-Loop). Derselbe Anbieter
  /// (Xenova/transformers.js) wie beim CLIP-Export oben, daher dieselbe
  /// Vertrauensbasis. Exakte Ein-/Ausgabe-Tensoren gegen die echten
  /// ONNX-Dateien verifiziert: Encoder nimmt `pixel_values`
  /// [1,3,1024,1024] entgegen (Skalierung auf Faktor 1/255, Normalisierung
  /// mit Mittel [0.485,0.456,0.406]/Standardabweichung
  /// [0.229,0.224,0.225], längste Kante auf 1024px, danach auf 1024x1024
  /// aufgefüllt), liefert `image_embeddings`/`image_positional_embeddings`
  /// [1,256,64,64]. Der Decoder nimmt zusätzlich `input_points`
  /// [1,1,n,2]/`input_labels` [1,1,n] (int64; 1=Vordergrund, 0=Hintergrund)
  /// entgegen – NUR Punkt-Prompts, kein Box-Prompt-Eingang in diesem Export
  /// – und liefert `iou_scores`/`pred_masks` (3 Kandidatenmasken, 256x256,
  /// höchster IoU-Wert gewinnt).
  static const segmentation = ModelCatalogEntry(
    id: 'segmentation_sam_vit_base',
    sourceUrl: 'https://huggingface.co/Xenova/sam-vit-base',
    files: [
      ModelFile(
        'sam_vision_encoder.onnx',
        'https://huggingface.co/Xenova/sam-vit-base/resolve/main/onnx/vision_encoder_quantized.onnx',
        'd9d7bca3b256ab71b3b7cdc35839983bc8ebaf68ea9022f15805ac43955cd247',
        101088469,
      ),
      ModelFile(
        'sam_prompt_mask_decoder.onnx',
        'https://huggingface.co/Xenova/sam-vit-base/resolve/main/onnx/prompt_encoder_mask_decoder_quantized.onnx',
        'cb90b279f549d2cab7fd6e20c38522438c65d84bdcca3d2a764cff7d857fdce2',
        4903810,
      ),
    ],
  );

  /// Florence-2 (base-ft) – das Beschreibungsmodell seit Version 1.4.
  ///
  /// **Warum der Wechsel weg von ViT-GPT2.** An 40 echten Fotos einer
  /// gewachsenen Bibliothek von Hand beurteilt: ViT-GPT2 traf 11, traf
  /// halb 18, lag 11 Mal falsch. Florence-2 traf 27, halb 11, falsch 2.
  /// An einer zweiten, überschneidungsfreien Stichprobe dasselbe Bild
  /// (7 gegen 27). ViT-GPT2 ist auf COCO trainiert und griff deshalb zu
  /// COCO-Gegenständen: Katze, Hydrant, Fernbedienung und Krawatte
  /// standen in Beschreibungen von Fotos, auf denen nichts davon zu
  /// sehen war.
  ///
  /// Florence-2 liest zudem Schrift im Bild – Ladenschilder, Ortstafeln,
  /// Aufschriften kamen in der Prüfstichprobe wörtlich richtig heraus.
  ///
  /// **Warum nicht gleich mehrsprachig?** Weil es dafür nichts in dieser
  /// Grössenordnung gibt. Geprüft wurden BLIP (nur Gemeinschaftskopien
  /// mit zweistelligen Downloadzahlen, die Kopie von onnx-community
  /// enthält gar keine Modelldatei) und die mehrsprachigen
  /// Seh-Sprach-Modelle, die alle im Gigabyte-Bereich liegen. Der Umweg
  /// über [translationEnDe] ist ausgemessen und gut: Die Übersetzung
  /// liefert flüssiges Deutsch und kostet 0,07 s je Satz. Sie war nie das
  /// Problem – sie bekam nur schlechtes Englisch.
  ///
  /// **Der Preis:** vier Dateien statt zwei (275 statt 246 MB) und rund
  /// fünfmal so viel Rechenzeit je Foto.
  ///
  /// Ein-/Ausgabetensoren real gegen die heruntergeladenen Dateien
  /// geprüft (Python `onnx`/`onnxruntime`) und mit einem
  /// End-zu-End-Lauf über 80 Fotos bestätigt:
  /// `vision_encoder` nimmt `pixel_values` [1,3,768,768] (ImageNet-
  /// Statistik, **kein** mittiger Zuschnitt) und liefert `image_features`
  /// [1,577,768]; `embed_tokens` bildet `input_ids` auf `inputs_embeds`
  /// ab; der Encoder nimmt `inputs_embeds` + `attention_mask`; der
  /// zusammengeführte Decoder zusätzlich 24 `past_key_values.{0..5}.
  /// {decoder,encoder}.{key,value}` und ein `use_cache_branch`-Flag.
  static const captioningFlorence = ModelCatalogEntry(
    id: 'captioning_florence2_base_ft',
    sourceUrl: 'https://huggingface.co/onnx-community/Florence-2-base-ft',
    files: [
      ModelFile(
        'florence_vision.onnx',
        'https://huggingface.co/onnx-community/Florence-2-base-ft/resolve/main/onnx/vision_encoder_quantized.onnx',
        '3b79d54f23f666f731549db23cb070c35a979ce19cbd9720e90e67a78dc9768c',
        93746540,
      ),
      ModelFile(
        'florence_embed.onnx',
        'https://huggingface.co/onnx-community/Florence-2-base-ft/resolve/main/onnx/embed_tokens_quantized.onnx',
        '6b2258db1c8ee9b160576ccde3cd3814d83a2edaed0dd1c6ca9ff3c38fa62214',
        39390433,
      ),
      ModelFile(
        'florence_encoder.onnx',
        'https://huggingface.co/onnx-community/Florence-2-base-ft/resolve/main/onnx/encoder_model_quantized.onnx',
        'f4ad7a68f1fb875d3bcf735ea14a7021b7ba7e83baf7cf10289881b4ed6d9b85',
        43651493,
      ),
      ModelFile(
        'florence_decoder.onnx',
        'https://huggingface.co/onnx-community/Florence-2-base-ft/resolve/main/onnx/decoder_model_merged_quantized.onnx',
        'f22f52f980c33df0efa15932c2f3db6d9d3595ce6387eca938b8cfe23dc4c641',
        98177697,
      ),
      ModelFile(
        'florence_vocab.json',
        'https://huggingface.co/onnx-community/Florence-2-base-ft/resolve/main/vocab.json',
        '394fdc63c71aabe0a9b97117f5d62fb5fcc4d59b2b3ea929a3929e6a53217b3c',
        1099884,
      ),
      ModelFile(
        'florence_merges.txt',
        'https://huggingface.co/onnx-community/Florence-2-base-ft/resolve/main/merges.txt',
        '1ce1664773c50f3e0cc8842619a93edc4624525b728b188a9e0be33b7726adc5',
        456318,
      ),
    ],
  );

  /// OCEC ("Open Closed Eyes Classification"), Variante "n" – für die
  /// Geschlossene-Augen-Erkennung im Sichtungs-Modus (siehe
  /// EyeStateService). Nimmt einen kleinen Augen-Ausschnitt entgegen
  /// (Zentren aus den bereits vorhandenen YuNet-Landmarks abgeleitet, siehe
  /// FaceEngineService) und liefert eine Sigmoid-Wahrscheinlichkeit "Augen
  /// offen". Ein-/Ausgabetensoren real gegen die heruntergeladene ONNX-Datei
  /// verifiziert (Python `onnx`-Paket): Eingabe `images` [1,3,24,40] float32
  /// (BGR, Werte 0..1 – kein Mittelwert/Std wie bei CLIP/SAM), Ausgabe
  /// `prob_open` [1] float32. Kleinste sinnvolle Variante der 6 verfügbaren
  /// Größen (n: 176 KB, F1 0.9933) – die kleinste (p, 112 KB) hat einen
  /// minimal niedrigeren F1-Wert (0.9924) für einen kaum spürbaren
  /// Geschwindigkeitsvorteil bei <1ms Inferenzzeit ohnehin.
  static const eyeState = ModelCatalogEntry(
    id: 'eye_state_ocec',
    sourceUrl: 'https://github.com/PINTO0309/OCEC',
    files: [
      ModelFile(
        'eye_state_ocec_n.onnx',
        'https://github.com/PINTO0309/OCEC/releases/download/onnx/ocec_n.onnx',
        'c1e2af08ad822cb3d685babe0221499cdbf4952c0272cc66e5ed76c4007ef54e',
        176580,
      ),
    ],
  );

  /// Tiere finden und wiedererkennen (#542, siehe `Tiererkennung`).
  ///
  /// - **YOLOX-S** aus OpenCV Zoo (Apache-2.0, Megvii): findet Hunde,
  ///   Katzen und Pferde. Eingabe `images` [1,3,640,640] (BGR, 0..255),
  ///   Ausgabe `output` [1,8400,85] als Rohwerte je Gitterzelle.
  /// - **DINOv2-small** (Apache-2.0, Meta), ONNX-Export aus dem
  ///   transformers.js-Projekt, in der 8-Bit-Fassung: Eingabe
  ///   `pixel_values` [1,3,224,224], Ausgabe `last_hidden_state`
  ///   [1,257,384]; der erste Vektor ist die Einbettung.
  ///
  /// Kein Ultralytics-YOLO (AGPL). Die 8-Bit-Fassung von DINOv2 trennt an
  /// den Messbildern so gut wie die volle (Fläche unter der ROC-Kurve
  /// 0,857 gegen 0,864) und ist mit 24 MB ein Viertel so gross.
  static const tiere = ModelCatalogEntry(
    id: 'pets_yolox_dinov2',
    sourceUrl:
        'https://github.com/opencv/opencv_zoo/tree/main/models/object_detection_yolox',
    files: [
      ModelFile(
        'tiere_yolox_s.onnx',
        'https://github.com/opencv/opencv_zoo/raw/main/models/object_detection_yolox/object_detection_yolox_2022nov.onnx',
        'c5c2d13e59ae883e6af3b45daea64af4833a4951c92d116ec270d9ddbe998063',
        35858002,
      ),
      ModelFile(
        'tiere_dinov2_small.onnx',
        'https://huggingface.co/Xenova/dinov2-small/resolve/main/onnx/model_quantized.onnx',
        '3afdc8bc63b50558d6e5770f5b799bb82455c2311183a2de43803f343a29d917',
        24451943,
      ),
    ],
  );

  /// Real-ESRGAN x4, ONNX-Export – für KI-Restaurierung (Hochskalieren +
  /// Entrauschen in einem Durchgang, siehe RestoreService/RestoreJobs).
  /// Anders als die übrigen Modelle hier KEIN kleines, promptbares Modell,
  /// sondern ein rechenintensives Bild-zu-Bild-Netz: eine 512×512-Kachel
  /// dauert real gemessen ~4,8s mit CoreML-Beschleunigung (~20,1s rein auf
  /// der CPU) – ein typisches 12-MP-Foto (~63 Kacheln) liegt damit bei
  /// mehreren Minuten, läuft daher als Hintergrund-Warteschlange statt
  /// interaktiv. Eingabe `input` [1,3,h,w] float32 RGB 0..1 (dynamische
  /// Höhe/Breite), Ausgabe `output` [1,3,4h,4w] float32 RGB – real per
  /// Python `onnx`/`onnxruntime` gegen die heruntergeladene Datei
  /// verifiziert. Original-Gewichte (Real-ESRGAN, BSD-3-Clause), 1:1-Export
  /// ohne Modifikation.
  static const neuralRestore = ModelCatalogEntry(
    id: 'neural_restore_real_esrgan_x4',
    sourceUrl: 'https://huggingface.co/SceneWorks/real-esrgan-onnx',
    files: [
      ModelFile(
        'real_esrgan_x4.onnx',
        'https://huggingface.co/SceneWorks/real-esrgan-onnx/resolve/main/real_esrgan_x4.onnx',
        '5c586662929cbc686c1a5c38d9c060dbdb4ea5863a1f7672b8c0761e6b89c033',
        67051616,
      ),
    ],
  );

  /// NAFNet, auf echtem Sensorrauschen trainiert (SIDD, width32) – für das
  /// KI-Entrauschen im Entwickeln (#275), wie Lightroom „Entrauschen",
  /// Capture One 16.8 und darktable 5.6 „Neural Restore". Dieselben
  /// Gewichte wie bei darktable; deren Export liegt nur als Zip mit fester
  /// Kachelgrösse vor, dieser hat eine dynamische Eingabe. Beide gegen
  /// einander gerechnet: höchstens 3,6e-7 Abweichung. Auf den Commit
  /// festgelegt, weil das Verzeichnis nur einen Betreuer hat.
  ///
  /// Eingabe `input` [1,3,h,w] float32 RGB 0..1, Ausgabe `output` gleich
  /// gross; h und w müssen Vielfache von 16 sein (das Auffüllen im Netz
  /// fiel beim Export weg). Auf der CPU gemessen rund 0,5 s je Kachel von
  /// 512 Pixeln, mit CoreML um ein Vielfaches langsamer – deshalb nur CPU.
  /// Code MIT (megvii-research/NAFNet), Gewichte die offiziellen.
  static const entrauschen = ModelCatalogEntry(
    id: 'denoise_nafnet_sidd_w32',
    sourceUrl: 'https://huggingface.co/tomfl/obscura-models',
    files: [
      ModelFile(
        'denoise_nafnet_sidd_w32.onnx',
        'https://huggingface.co/tomfl/obscura-models/resolve/d55684db2a6d43c29bed6223c6bbf0fb11bbcdae/nafnet-sidd-w32.onnx',
        '092dc37894ee36f3ceef1359f73b0e566a24c9194138458cfd92b56d8f74647a',
        117085438,
      ),
    ],
  );

  /// NAFNet gegen Bewegungsunschärfe – für „KI-Schärfen“ (#616): ein
  /// verwackeltes Foto als neue Variante neben dem Original. Der Export
  /// stammt aus dem OpenCV Model Zoo (`models/deblurring_nafnet`, dort als
  /// quantisiertes Modell beschrieben), gespiegelt im Verzeichnis `opencv`
  /// auf Hugging Face und auf den Commit festgelegt; Prüfsumme und Grösse
  /// sind die des Git-LFS-Objekts, auf GitHub und Hugging Face gleich.
  ///
  /// Eingabe laut Beispiel des Zoos ein Bild beliebiger Grösse als
  /// [1,3,h,w] float32 RGB 0..1, Ausgabe gleich gross. Die Namen der Ein-
  /// und Ausgabe nennt der Zoo nicht; `Schaerfdienst` nimmt die, die die
  /// Sitzung meldet. Gerechnet wird wie beim Entrauschen kachelweise auf
  /// der CPU, die Kanten auf ein Vielfaches von 16 aufgefüllt.
  /// Lizenz MIT (megvii-research/NAFNet) und Apache 2.0 (BasicSR).
  static const schaerfen = ModelCatalogEntry(
    id: 'deblur_nafnet_opencv',
    sourceUrl: 'https://huggingface.co/opencv/deblurring_nafnet',
    files: [
      ModelFile(
        'deblur_nafnet_2025may.onnx',
        'https://huggingface.co/opencv/deblurring_nafnet/resolve/f1f255116cdb628a311d2b5749871189a4639d84/deblurring_nafnet_2025may.onnx',
        '07263f416febecce10193dd648e950b22e397cf521eedab1a114ef77b2bc9587',
        91736251,
      ),
    ],
  );

  /// Gemeinsames Wörterbuch beider Übersetzungsrichtungen.
  ///
  /// Die `tokenizer.json` von `Xenova/opus-mt-en-de` und
  /// `Xenova/opus-mt-de-en` sind Byte für Byte identisch (geprüft) – OPUS-MT
  /// nutzt für ein Sprachpaar ein gemeinsames SentencePiece-Wörterbuch.
  /// Deshalb steht sie in beiden Einträgen unter demselben Zielnamen und
  /// wird nur einmal geladen, egal welche Richtung zuerst installiert wird.
  static const _uebersetzungsVokabular = ModelFile(
    'translate_vocab.json',
    'https://huggingface.co/Xenova/opus-mt-en-de/resolve/main/tokenizer.json',
    '8e0fcf45621ea87fa680c7f9969c37a7f819c1f4c7658a2e6e0879b866a14b17',
    5498450,
  );

  /// Englisch → Deutsch, für die Bildbeschreibungen.
  ///
  /// **Warum Übersetzen und nicht gleich ein deutsches Modell?** Weil es
  /// kein vergleichbar kleines gibt (siehe [captioning]). Der naheliegende
  /// Weg für die Suche – ein mehrsprachiger CLIP-Text-Encoder, der in
  /// denselben Bildraum abbildet – scheitert an der Vertrauensfrage: Von
  /// `clip-ViT-B-32-multilingual-v1` existieren als ONNX nur
  /// Gemeinschaftskopien mit zweistelligen Downloadzahlen, weder bei Xenova
  /// noch bei onnx-community.
  ///
  /// **Kein Zwischenspeicher für die Aufmerksamkeit.** Anders als beim
  /// Beschreibungsmodell wird hier der Decoder OHNE `past_key_values`
  /// benutzt, also bei jedem Wort die ganze bisherige Folge neu gerechnet.
  /// Zwei Gründe, beide gemessen:
  ///
  ///  * Der zusammengeführte Decoder (`decoder_model_merged_quantized`)
  ///    lässt sich im ersten Schritt gar nicht ausführen – die
  ///    Kreuz-Aufmerksamkeit stolpert über den leeren Cache
  ///    (`encoder_attn/Reshape_4`, „dimension with value zero"). Das gilt
  ///    für leere wie für volllange Nulltensoren.
  ///  * Gebraucht werden hier Bildunterschriften und Suchbegriffe, also
  ///    eine Handvoll Wörter. Ein realer Lauf braucht dafür 0,03–0,05 s
  ///    pro Satz. Der Cache würde Rechenzeit sparen, die es nicht zu
  ///    sparen gibt, und dafür eine dritte Modelldatei und 24 Tensoren
  ///    Buchführung je Schritt kosten.
  static const translationEnDe = ModelCatalogEntry(
    id: 'translation_en_de',
    sourceUrl: 'https://huggingface.co/Xenova/opus-mt-en-de',
    files: [
      ModelFile(
        'translate_en_de_encoder.onnx',
        'https://huggingface.co/Xenova/opus-mt-en-de/resolve/main/onnx/encoder_model_quantized.onnx',
        '15834b45fabd2dfb8c6c029b3ca3e7289aeefd90ece798ce42bcf548d1bd3b8d',
        49366942,
      ),
      ModelFile(
        'translate_en_de_decoder.onnx',
        'https://huggingface.co/Xenova/opus-mt-en-de/resolve/main/onnx/decoder_model_quantized.onnx',
        '75ef79aa9bde9e3dce9ca584c29507be5f464973f6c600c89ff419bc8de29ebc',
        56281702,
      ),
      _uebersetzungsVokabular,
    ],
  );

  /// Deutsch → Englisch, für Suchanfragen und das Tag-Vokabular.
  ///
  /// Der CLIP-Text-Encoder versteht nur Englisch. Das Tag-Vokabular
  /// (`defaultAiTagVocabulary`) ist aber durchgehend deutsch – „Sonnen-
  /// untergang", „Geburtstagstorte" – und wurde bisher unübersetzt gegen
  /// einen englischen Encoder gerechnet. Diese Richtung schliesst die
  /// Lücke: Ein realer Lauf übersetzt genau in die Begriffe, die CLIP
  /// erwartet (Sunset, Birthday cake, Screenshot, Playground).
  static const translationDeEn = ModelCatalogEntry(
    id: 'translation_de_en',
    sourceUrl: 'https://huggingface.co/Xenova/opus-mt-de-en',
    files: [
      ModelFile(
        'translate_de_en_encoder.onnx',
        'https://huggingface.co/Xenova/opus-mt-de-en/resolve/main/onnx/encoder_model_quantized.onnx',
        '4cedda8f8c89b72a42b3c6cd1e7a27f2de24457093e3bf80cb3e46829641fcd8',
        49366942,
      ),
      ModelFile(
        'translate_de_en_decoder.onnx',
        'https://huggingface.co/Xenova/opus-mt-de-en/resolve/main/onnx/decoder_model_quantized.onnx',
        'e44c1c4b50e8f51e49d4d5e54a9af1550dc74763d4023644a38af62611e6efc9',
        56281702,
      ),
      _uebersetzungsVokabular,
    ],
  );

  /// Texterkennung: PaddleOCR-Paar aus Finden (DBNet) und Lesen (CRNN).
  ///
  /// Zwei Modelle, weil OCR zwei verschiedene Aufgaben sind: Das erste
  /// findet, WO Text steht, das zweite liest, WAS dort steht. Zusammen
  /// 12,8 MB – das kleinste Gespann im Katalog.
  ///
  /// **Das Findemodell ist das chinesische, das Lesemodell das
  /// lateinische.** Kein Versehen: Wo Schrift steht, hängt nicht von der
  /// Sprache ab, und für diese Richtung gibt es nur die eine gepflegte
  /// Fassung. Beim Lesen ist die Sprache dagegen entscheidend.
  ///
  /// **Das Lesemodell ist seit dem 31.08.2026 `latin_PP-OCRv5`**, vorher
  /// `latin_PP-OCRv3`. An 96 Proben gemessen – 16 deutsche Zeilen in drei
  /// Schriften und zwei Grössen, gegen die jeweils ausgelieferte Datei:
  ///
  /// ```
  /// latin v3   9,0 MB   95,5 % der Zeichen   25/96 Zeilen fehlerfrei
  /// ch v5     16,5 MB   96,8 %               42/96
  /// ch v5 gross 84 MB   97,9 %               55/96
  /// latin v5   8,0 MB   99,7 %               90/96      <- gewählt
  /// ```
  ///
  /// Aufschlussreicher als die Prozente ist, WAS schiefging: v3 machte aus
  /// jedem `ß` ein `B` (39-mal) und liess grosse Umlaute teils ganz weg;
  /// v5 hat davon keinen einzigen Fehler. Sein einziger Patzer ist der
  /// Gedankenstrich `–`, und der steht in **keiner** der beiden Tabellen.
  ///
  /// Das lateinische v5 ist zugleich **kleiner** als das v3 und gleich
  /// schnell (12 gegen 10 ms je Stelle). Gemessen an gerendertem Text,
  /// nicht an Fotos – der Abstand ist zu gross für Zufall, die absoluten
  /// Zahlen halten auf echten Aufnahmen aber nicht.
  ///
  /// **Das Findemodell bleibt bei v4.** Das offizielle v5 wurde gemessen
  /// (Tafel gerade, 5° und 12° geneigt): beide finden alle acht Zeilen,
  /// kein Unterschied. Ohne Beleg kein Tausch.
  ///
  /// Wird nur ausserhalb von macOS gebraucht; dort ist Apples
  /// Vision-Framework besser und kostet keinen Download.
  static const ocrPaddle = ModelCatalogEntry(
    id: 'ocr_ppocr_latin',
    sourceUrl: 'https://github.com/PaddlePaddle/PaddleOCR',
    files: [
      ModelFile(
        'ocr_det.onnx',
        'https://huggingface.co/SWHL/RapidOCR/resolve/main/PP-OCRv4/ch_PP-OCRv4_det_infer.onnx',
        'd2a7720d45a54257208b1e13e36a8479894cb74155a5efe29462512d42f49da9',
        4745517,
      ),
      ModelFile(
        'ocr_rec.onnx',
        'https://huggingface.co/PaddlePaddle/latin_PP-OCRv5_mobile_rec_onnx/resolve/main/inference.onnx',
        '7888113072263cb471b93f66dd5e2ad70548dc526fa1ace760d0d973dd121498',
        8042023,
      ),
      // Die Zeichentabelle des Modells, 836 Einträge – siehe
      // [OcrService.zeichenAusKonfig]. Aus derselben Ablage wie das Modell
      // und damit garantiert zu ihm passend; eine getrennt gepflegte
      // Tabelle wäre eine zweite Wahrheit.
      ModelFile(
        'ocr_rec.yml',
        'https://huggingface.co/PaddlePaddle/latin_PP-OCRv5_mobile_rec_onnx/resolve/main/inference.yml',
        '0bbe984570f597af3638e50bdf2e8276f3ab26a61966096538b3b0d1849f5c84',
        6817,
      ),
    ],
    // Beim ersten Laden aus ocr_rec.onnx erzeugt. Der Anlass – HardSwish
    // lieferte unter deutscher Spracheinstellung null – ist seit
    // flutter_onnxruntime 1.8.4 behoben; die Umformung bleibt als
    // Absicherung, siehe OnnxHardswish.
    abgeleiteteDateien: [OcrService.lesungUmgebaut],
  );

  /// LaMa (Large Mask Inpainting), fp32 – füllt eine markierte Stelle aus
  /// der Umgebung neu auf, für die Objektentfernung im Bildeditor.
  ///
  /// **Fest auf 512×512.** Der Export nimmt `image` [1,3,512,512] in 0..1
  /// und `mask` [1,1,512,512] entgegen und liefert `output` in **0..255** –
  /// nachgemessen, nicht angenommen. Weil die Grösse fest ist, arbeitet
  /// [InpaintingService] auf einem Ausschnitt um die markierte Stelle.
  ///
  /// Mit 208 MB das grösste Modell im Katalog und das einzige, das NICHT
  /// quantisiert vorliegt; eine quantisierte Fassung dieses Exports gibt es
  /// beim selben Anbieter nicht.
  static const inpainting = ModelCatalogEntry(
    id: 'inpainting_lama',
    sourceUrl: 'https://huggingface.co/Carve/LaMa-ONNX',
    files: [
      ModelFile(
        'lama_fp32.onnx',
        'https://huggingface.co/Carve/LaMa-ONNX/resolve/main/lama_fp32.onnx',
        '1faef5301d78db7dda502fe59966957ec4b79dd64e16f03ed96913c7a4eb68d6',
        208044816,
      ),
    ],
  );

  /// Färbt alte Schwarzweiss-Fotos ein (DDColor-tiny, siehe
  /// [KolorierService]).
  ///
  /// Ein ONNX-Export eines Dritten, nicht der Autoren: Die Autoren bieten
  /// nur die PyTorch-Gewichte an. Der Export nennt die Prüfsumme der
  /// Gewichte, aus denen er entstand (`piddnad/ddcolor_paper_tiny`), und
  /// legt sie in float16 ab; Ein- und Ausgabe bleiben float32. In Python
  /// an einem entfärbten Bild nachgeprüft, bevor er hier aufgenommen
  /// wurde.
  static const kolorieren = ModelCatalogEntry(
    id: 'colorize_ddcolor',
    sourceUrl: 'https://huggingface.co/edgetools/ddcolor',
    files: [
      ModelFile(
        'ddcolor-tiny-fp16.onnx',
        'https://huggingface.co/edgetools/ddcolor/resolve/main/ddcolor-tiny-fp16.onnx',
        '2653da00dc15e54a45e5200b61dbf82ee9ceaf56b02bb9b9657569ac775e82e6',
        135444402,
      ),
    ],
  );

  /// Findet Kratzer, Knicke und Risse in alten Fotos (U-Net aus „Bringing
  /// Old Photos Back to Life“, siehe [KratzerModellService]).
  ///
  /// **Selbst umgewandelt und selbst abgelegt** – das einzige Modell, das
  /// nicht von Hugging Face kommt: Die Autoren geben nur PyTorch-Gewichte
  /// heraus, und eine ONNX-Fassung gab es nirgends. Wie die Datei entsteht,
  /// steht in `tool/kratzermodell/umwandeln.py`; zweimal ausgeführt ergibt
  /// es dieselbe Prüfsumme.
  static const kratzer = ModelCatalogEntry(
    id: 'scratch_detection_bopbtl',
    sourceUrl: 'https://github.com/microsoft/Bringing-Old-Photos-Back-to-Life',
    files: [
      ModelFile(
        'kratzererkennung_fp16.onnx',
        'https://github.com/Dasevo-Digital/Photovault/releases/download/modell-kratzer-1/kratzererkennung_fp16.onnx',
        '400ae32d8d00c2461186328efc4c964b2beac92b80d02b631e73549a71a235c7',
        75404898,
      ),
    ],
  );

  /// Whisper small – Sprache in Videos (siehe WhisperService).
  ///
  /// Auf den Commit des Exports festgenagelt statt `main`: Die
  /// Prüfsummen gehören zu genau diesen Dateien, und ein neuer Export
  /// unter demselben Namen wäre sonst ein Download, der an der Prüfung
  /// scheitert, statt einer, der funktioniert.
  static const spracherkennung = ModelCatalogEntry(
    id: 'speech_whisper_small',
    sourceUrl: 'https://huggingface.co/onnx-community/whisper-small',
    files: [
      ModelFile(
        'whisper_encoder.onnx',
        'https://huggingface.co/onnx-community/whisper-small/resolve/36050c46d777d46dc4b5f43f6d90574fc38f8732/onnx/encoder_model_quantized.onnx',
        'a43a83f3c5361cd591cfa7c36f14b43cf7cb22f47a415cc14a8d557be800fa92',
        92326160,
      ),
      ModelFile(
        'whisper_decoder.onnx',
        'https://huggingface.co/onnx-community/whisper-small/resolve/36050c46d777d46dc4b5f43f6d90574fc38f8732/onnx/decoder_model_merged_quantized.onnx',
        'ec07c3cbb64172c39791e26ee870a65ac22b458c36722bfe2776b3dbf741e0c9',
        156750845,
      ),
      ModelFile(
        'whisper_vocab.json',
        'https://huggingface.co/onnx-community/whisper-small/resolve/36050c46d777d46dc4b5f43f6d90574fc38f8732/vocab.json',
        '50d6a919f0a0601d56a04eb583c780d18553aa388254ba3158eb6a00f13e2c1a',
        1036584,
      ),
    ],
  );

  /// Liegt die Datei [dateiname] vollständig in [ordner]?
  ///
  /// Dieselbe Frage, die `ModelDownloadService.isEntryInstalled` für die
  /// Modellkarten stellt, für die Dienste, die vor dem Laden wissen
  /// wollen, ob ihr Modell da ist. Die fragten früher nur, ob die Datei
  /// *existiert*: Mit einer abgeschnittenen YuNet-Datei bot die Karte
  /// richtig „Herunterladen“ an, „Gesichtserkennung aktiv“ und die
  /// Analyse hielten das Modell aber weiter für einsatzbereit, und der
  /// Fehler kam erst beim Laden heraus. Kennt der Katalog die Datei
  /// nicht (selbst erzeugte), genügt wie bisher, dass sie da ist.
  static bool dateiVollstaendig(String ordner, String dateiname) {
    final datei = File(p.join(ordner, dateiname));
    if (!datei.existsSync()) return false;
    final erwartet = _laengen[dateiname];
    return erwartet == null || datei.lengthSync() == erwartet;
  }

  static final Map<String, int> _laengen = {
    for (final e in all)
      for (final f in e.files) f.fileName: f.bytes,
  };

  static const all = [
    faceDetection,
    faceRecognition,
    clip,
    segmentation,
    captioningFlorence,
    spracherkennung,
    eyeState,
    tiere,
    neuralRestore,
    entrauschen,
    schaerfen,
    inpainting,
    kolorieren,
    kratzer,
    translationEnDe,
    translationDeEn,
    ocrPaddle,
  ];

  /// Die beiden Modelle, die es nur wegen der deutschen Oberfläche gibt.
  static const nurFuerDeutsch = [translationEnDe, translationDeEn];

  /// Welche Modelle bei dieser Oberflächensprache überhaupt zu etwas
  /// gut sind.
  ///
  /// **Warum das eine Rolle spielt.** Beide OPUS-MT-Modelle übersetzen
  /// zwischen Englisch und Deutsch: das eine die Bildbeschreibungen ins
  /// Deutsche, das andere deutsche Suchbegriffe ins Englische. Steht die
  /// Oberfläche auf Englisch, ist beides gegenstandslos – die
  /// Beschreibungen liegen bereits in der Sprache vor, in der man sucht.
  /// Die zwei Schalter dazu wurden aus genau diesem Grund schon
  /// ausgeblendet; die zwei Modellkarten daneben standen weiter da und
  /// boten 200 MB zum Herunterladen an, die nichts bewirken würden.
  ///
  /// **Was schon auf der Platte liegt, bleibt sichtbar.** Wer sie auf
  /// Deutsch geladen und danach umgestellt hat, muss sie wieder
  /// loswerden können – ein verstecktes Modell ist ein Modell, das
  /// niemand mehr löscht.
  static List<ModelCatalogEntry> fuerSprache(
    String sprachcode, {
    required bool Function(ModelCatalogEntry) istInstalliert,
  }) => [
    for (final e in all)
      if (sprachcode == 'de' ||
          !nurFuerDeutsch.contains(e) ||
          istInstalliert(e))
        e,
  ];
}
