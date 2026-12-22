import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';

/// Größe der Klartext-Chunks beim Ver-/Entschlüsseln einer Datei – erlaubt
/// Streaming mit konstantem Speicherbedarf, auch für mehrere Gigabyte große
/// Videos, statt eine Datei komplett in den Speicher zu laden.
const int _chunkSize = 1 << 20; // 1 MiB

/// Länge des AES-256-GCM-Authentifizierungs-Tags in Bytes.
const int _macLength = 16;

/// Erste Fassung des Dateiformats: jeder Block für sich authentifiziert,
/// aber nichts sichert ihre Reihenfolge. Wird nur noch gelesen.
const List<int> _magicV1 = [0x50, 0x56, 0x45, 0x31]; // "PVE1"

/// Zweite Fassung: jeder Block trägt seine laufende Nummer als
/// mitauthentifizierte Zusatzdaten, und ein Abschlussblock hält fest, wie
/// viele es waren.
const List<int> _magicV2 = [0x50, 0x56, 0x45, 0x32]; // "PVE2"

/// Dritte Fassung: 32 zufällige Bytes binden alle Blöcke an genau diese
/// Datei. Selbst gültige Blöcke einer anderen Datei passen nicht hinein.
const List<int> _magicV3 = [0x50, 0x56, 0x45, 0x33]; // "PVE3"
const int _dateikennungLaenge = 32;

/// Ergebnis von [VaultCrypto.createMasterKey]/[VaultCrypto.wrapMasterKey]:
/// alles, was zusätzlich zum Master-Key selbst in [PrivacySettings]
/// gespeichert werden muss, um ihn später mit demselben PIN wieder
/// entpacken zu können.
class WrappedMasterKey {
  final SecretKey masterKey;
  final Uint8List kdfSalt;
  final Uint8List nonce;
  final Uint8List wrapped;
  const WrappedMasterKey({
    required this.masterKey,
    required this.kdfSalt,
    required this.nonce,
    required this.wrapped,
  });
}

/// AES-256-GCM-Dateiverschlüsselung + PIN-basiertes "Envelope Encryption"
/// für den gesperrten Ordner (siehe Klassenkommentar in [PrivacySettings]).
///
/// Architektur: ein einmalig zufällig erzeugter 256-Bit-"Master-Key"
/// verschlüsselt tatsächlich die Dateien. Der PIN selbst verschlüsselt (=
/// "wrapped") nur diesen Master-Key – über Argon2id, damit ein Angreifer mit
/// Zugriff auf die Datenbank nicht einfach alle 10.000-1.000.000
/// PIN-Kombinationen durchprobieren kann. Der Vorteil dieser Trennung: ein
/// PIN-Wechsel muss nur den (kurzen) Master-Key neu verpacken, nicht alle
/// Dateien neu verschlüsseln.
///
/// WICHTIG: Es gibt bewusst keine Wiederherstellung ohne PIN – wer den PIN
/// vergisst, kann die gesperrten Fotos nicht mehr entschlüsseln. Das ist der
/// Preis für echte Verschlüsselung statt eines reinen Anzeige-Filters.
class VaultCrypto {
  VaultCrypto._();

  static final AesGcm _cipher = AesGcm.with256bits();
  static const _bytesMagic = <int>[0x50, 0x56, 0x42, 0x31]; // PVB1

  /// Bewusst moderate statt maximale Argon2id-Parameter: die reine
  /// Dart-Implementierung (keine native Beschleunigung, siehe pubspec.yaml)
  /// wäre bei OWASP-Empfehlungswerten spürbar langsam beim Entsperren. Immer
  /// noch deutlich widerstandsfähiger gegen Offline-Brute-Force als ein
  /// einfacher, schneller Hash.
  static final Argon2id _kdf = Argon2id(
    parallelism: 1,
    memory: 65536, // 64 MiB
    iterations: 3,
    hashLength: 32,
  );

  static Uint8List _randomBytes(int length) {
    final rnd = Random.secure();
    return Uint8List.fromList(List.generate(length, (_) => rnd.nextInt(256)));
  }

  static Future<SecretKey> _deriveWrappingKey(String pin, List<int> salt) =>
      _kdf.deriveKeyFromPassword(password: pin, nonce: salt);

  /// Erzeugt einen neuen zufälligen Master-Key und verpackt ihn direkt mit
  /// [pin] – für die Erst-Einrichtung des gesperrten Ordners.
  static Future<WrappedMasterKey> createMasterKey(String pin) async {
    final masterKey = await _cipher.newSecretKey();
    return wrapMasterKey(masterKey, pin);
  }

  /// Verpackt einen (neuen oder bestehenden) Master-Key mit [pin] – für die
  /// Erst-Einrichtung und für einen PIN-Wechsel (dort mit dem unverändert
  /// bleibenden, bereits vorhandenen Master-Key).
  static Future<WrappedMasterKey> wrapMasterKey(
    SecretKey masterKey,
    String pin,
  ) async {
    final salt = _randomBytes(16);
    final wrappingKey = await _deriveWrappingKey(pin, salt);
    final masterKeyBytes = await masterKey.extractBytes();
    final nonce = _cipher.newNonce();
    final box = await _cipher.encrypt(
      masterKeyBytes,
      secretKey: wrappingKey,
      nonce: nonce,
    );
    return WrappedMasterKey(
      masterKey: masterKey,
      kdfSalt: salt,
      nonce: Uint8List.fromList(nonce),
      wrapped: Uint8List.fromList([...box.cipherText, ...box.mac.bytes]),
    );
  }

  /// Wie [unwrapMasterKey], für eine eingegebene Passphrase: Passt sie
  /// nicht, kommt [PassphraseFalsch] statt des rohen
  /// [SecretBoxAuthenticationError].
  static Future<SecretKey> unwrapMitPassphrase(
    String passphrase, {
    required List<int> kdfSalt,
    required List<int> nonce,
    required List<int> wrapped,
  }) async {
    try {
      return await unwrapMasterKey(
        passphrase,
        kdfSalt: kdfSalt,
        nonce: nonce,
        wrapped: wrapped,
      );
    } on SecretBoxAuthenticationError {
      throw const PassphraseFalsch();
    }
  }

  /// Entpackt den Master-Key mit [pin]. Wirft [SecretBoxAuthenticationError],
  /// wenn der PIN falsch ist (GCM-Authentifizierung schlägt fehl) – das ist
  /// zugleich die einzige PIN-Prüfung der App, es gibt keinen separat
  /// gespeicherten PIN-Hash mehr.
  static Future<SecretKey> unwrapMasterKey(
    String pin, {
    required List<int> kdfSalt,
    required List<int> nonce,
    required List<int> wrapped,
  }) async {
    final wrappingKey = await _deriveWrappingKey(pin, kdfSalt);
    final cipherText = wrapped.sublist(0, wrapped.length - _macLength);
    final mac = Mac(wrapped.sublist(wrapped.length - _macLength));
    final box = SecretBox(cipherText, nonce: nonce, mac: mac);
    final masterKeyBytes = await _cipher.decrypt(box, secretKey: wrappingKey);
    return SecretKey(masterKeyBytes);
  }

  /// Authentifizierte Verschlüsselung für kleine Steuerdaten, die nie als
  /// Klartextdatei auf der Platte landen sollen (z.B. Paket-Manifeste).
  static Future<Uint8List> encryptBytes(
    List<int> clearText,
    SecretKey masterKey, {
    List<int> aad = const [],
  }) async {
    final nonce = _cipher.newNonce();
    final box = await _cipher.encrypt(
      clearText,
      secretKey: masterKey,
      nonce: nonce,
      aad: aad,
    );
    return Uint8List.fromList([
      ..._bytesMagic,
      ...nonce,
      ...box.cipherText,
      ...box.mac.bytes,
    ]);
  }

  static Future<Uint8List> decryptBytes(
    List<int> encrypted,
    SecretKey masterKey, {
    List<int> aad = const [],
  }) async {
    if (encrypted.length < 4 + 12 + _macLength ||
        !_bytesEqual(encrypted.sublist(0, 4), _bytesMagic)) {
      throw const FormatException('Keine gültigen verschlüsselten Daten.');
    }
    final nonce = encrypted.sublist(4, 16);
    final cipherText = encrypted.sublist(16, encrypted.length - _macLength);
    final mac = Mac(encrypted.sublist(encrypted.length - _macLength));
    return Uint8List.fromList(
      await _cipher.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: masterKey,
        aad: aad,
      ),
    );
  }

  /// Die laufende Nummer eines Blocks als mitauthentifizierte Zusatzdaten.
  ///
  /// Sie steht nicht in der Datei – beide Seiten zählen mit. Dadurch passt
  /// ein an eine andere Stelle geschobener Block nicht mehr: Die
  /// Authentifizierung schlägt fehl, obwohl der Block selbst unverändert
  /// ist.
  static Uint8List _blockNummer(int nummer) =>
      (ByteData(8)..setUint64(0, nummer, Endian.big)).buffer.asUint8List();

  static List<int> _dateiBlock(List<int> kennung, int nummer) => [
    ..._magicV3,
    ...kennung,
    ..._blockNummer(nummer),
  ];

  /// Ob [datei] so gross ist, wie eine vollständige Verschlüsselung von
  /// [klartextBytes] Bytes in ihrem Format sein muss (#388). Fängt eine
  /// abgeschnittene Teilkopie, ohne zu entschlüsseln: Jedes Format legt die
  /// Grösse fest – PVE1: Kopf (4) und je Block 32 Bytes Rahmen; PVE2
  /// zusätzlich ein leerer Abschlussblock; PVE3 dazu 32 Bytes Dateikennung.
  /// Ein unbekannter Kopf gilt als unpassend.
  ///
  /// Geöffnet wird die Datei nur, wenn ihre Grösse nicht schon zu PVE3
  /// passt (#395): Die Sicherung fragt jede Datei in jedem Lauf, und bei
  /// einem Ziel in der Cloud mit Dateien nur online hiesse schon das Lesen
  /// des Kopfs, die ganze Datei herunterzuladen.
  static Future<bool> passtZurGroesse(File datei, int klartextBytes) async {
    final (:v2, :v3) = _groessen(klartextBytes);
    const rahmen = 4 + 12 + _macLength;
    try {
      final laenge = await datei.length();
      if (laenge == v3) return true;
      final f = await datei.open();
      try {
        final magic = await f.read(4);
        if (_bytesEqual(magic, _magicV2)) return laenge == v2;
        if (_bytesEqual(magic, _magicV1)) return laenge == v2 - rahmen;
        return false;
      } finally {
        await f.close();
      }
    } on FileSystemException {
      return false;
    }
  }

  /// Ob [laenge] die Grösse einer vollständigen Verschlüsselung von
  /// [klartextBytes] Bytes in irgendeinem Format sein kann – ohne die Datei
  /// zu öffnen, für die Anzeige des Stands (#395). Die Sicherung selbst
  /// fragt [passtZurGroesse].
  static bool passtNachGroesse(int laenge, int klartextBytes) {
    final (:v2, :v3) = _groessen(klartextBytes);
    return laenge == v3 || laenge == v2 || laenge == v2 - (4 + 12 + _macLength);
  }

  static ({int v2, int v3}) _groessen(int klartextBytes) {
    final bloecke = (klartextBytes + _chunkSize - 1) ~/ _chunkSize;
    const rahmen = 4 + 12 + _macLength;
    final v2 = 4 + klartextBytes + (bloecke + 1) * rahmen;
    return (v2: v2, v3: v2 + _dateikennungLaenge);
  }

  /// Verschlüsselt [source] blockweise nach [destination].
  ///
  /// Dateiformat: 4 Bytes Magic ("PVE3"), 32 Bytes Dateikennung, danach
  /// Blöcke aus je
  /// [4 Bytes Klartextlänge][12 Bytes Nonce][Chiffretext][16 Bytes GCM-Tag].
  /// Jeder Block ist an Format, zufällige Dateikennung und laufende Nummer
  /// gebunden; den Schluss bildet ein ebenso gebundener leerer Abschlussblock.
  /// PVE1 und PVE2 bleiben ausschliesslich zum Lesen unterstützt.
  ///
  /// Der Abschlussblock verhindert wie bei PVE2, dass sich eine Datei am
  /// Ende kürzen lässt, ohne dass es beim Entschlüsseln
  /// auffiel – jeder verbliebene Block war ja gültig. Er wird auch für eine
  /// leere Quelldatei geschrieben, damit „gar keine Blöcke" nie ein
  /// gültiger Zustand ist.
  ///
  /// Gerechnet wird in einem eigenen Isolat, siehe [_imHintergrund].
  static Future<void> encryptFile(
    File source,
    File destination,
    SecretKey masterKey, {
    String? erwartetePruefsumme,
  }) async => _imHintergrund(
    await _Dateiauftrag.von(
      _Dateiart.verschluesseln,
      source,
      masterKey,
      ziel: destination,
      erwartetePruefsumme: erwartetePruefsumme,
    ),
  );

  static Future<void> _verschluesseleDatei(
    File source,
    File destination,
    SecretKey masterKey, {
    String? erwartetePruefsumme,
  }) async {
    final input = await source.open(mode: FileMode.read);
    String? pruefsumme;
    final hash = erwartetePruefsumme == null
        ? null
        : crypto.sha256.startChunkedConversion(
            ChunkedConversionSink<crypto.Digest>.withCallback(
              (werte) => pruefsumme = werte.single.toString(),
            ),
          );
    RandomAccessFile? ausgabe;
    try {
      // Eine Datei mit Schreibzugriff statt eines IOSink, siehe
      // [decryptFile].
      ausgabe = await destination.open(mode: FileMode.write);
      final kennung = _randomBytes(_dateikennungLaenge);
      await ausgabe.writeFrom([..._magicV3, ...kennung]);

      Future<void> schreibe(List<int> klartext, int nummer) async {
        final nonce = _cipher.newNonce();
        final box = await _cipher.encrypt(
          klartext,
          secretKey: masterKey,
          nonce: nonce,
          aad: _dateiBlock(kennung, nummer),
        );
        final header = ByteData(4)..setUint32(0, klartext.length, Endian.big);
        await ausgabe!.writeFrom(
          (BytesBuilder(copy: false)
                ..add(header.buffer.asUint8List())
                ..add(nonce)
                ..add(box.cipherText)
                ..add(box.mac.bytes))
              .takeBytes(),
        );
      }

      // Jeder Block bis auf den letzten ganz voll, auch wenn ein Dateisystem
      // (FUSE, Netzablage) kürzer liest als verlangt: Sonst stimmte die
      // Grösse nicht mehr zu [passtZurGroesse], und die Sicherung schriebe
      // eine heile Datei in jedem Lauf neu (#395).
      final puffer = Uint8List(_chunkSize);
      var nummer = 0;
      while (true) {
        var gelesen = 0;
        while (gelesen < _chunkSize) {
          final n = await input.readInto(puffer, gelesen);
          if (n == 0) break;
          gelesen += n;
        }
        if (gelesen == 0) break;
        final block = Uint8List.sublistView(puffer, 0, gelesen);
        hash?.add(block);
        await schreibe(block, nummer);
        nummer++;
        if (gelesen < _chunkSize) break;
      }
      hash?.close();
      if (pruefsumme != erwartetePruefsumme) {
        throw const FormatException('pv_vault_quellpruefsumme');
      }
      await schreibe(const <int>[], nummer);
      await ausgabe.flush();
    } finally {
      await input.close();
      await ausgabe?.close();
    }
  }

  /// Entschlüsselt eine mit [encryptFile] erzeugte Datei. Wirft
  /// [FormatException] bei falschem Datei-Format bzw.
  /// [SecretBoxAuthenticationError], wenn ein Chunk manipuliert/beschädigt
  /// ist oder der falsche Master-Key übergeben wurde.
  ///
  /// Gerechnet wird in einem eigenen Isolat, siehe [_imHintergrund].
  static Future<void> decryptFile(
    File source,
    File destination,
    SecretKey masterKey,
  ) async => _imHintergrund(
    await _Dateiauftrag.von(
      _Dateiart.entschluesseln,
      source,
      masterKey,
      ziel: destination,
    ),
  );

  static Future<void> _entschluesseleDatei(
    File source,
    File destination,
    SecretKey masterKey,
  ) async {
    final input = await source.open(mode: FileMode.read);
    RandomAccessFile? ausgabe;
    var vollstaendig = false;
    try {
      // **Eine Datei mit Schreibzugriff, kein IOSink.** Ein IOSink meldet
      // einen Schreibfehler – keine Rechte, Platte oder tmpfs voll – nicht
      // dem, der auf ihn wartet: Der Fehler lief als unbehandelt durch, und
      // `flush()` kehrte nie zurück. Ein gesperrtes Video, das nicht in das
      // tmpfs des Flatpaks passte, lud deshalb ewig, statt zu scheitern.
      // Hier kommt jeder Fehler beim Aufrufer an.
      ausgabe = await destination.open(mode: FileMode.write);
      await _entschluessele(input, masterKey, ausgabe.writeFrom);
      await ausgabe.flush();
      vollstaendig = true;
    } finally {
      await input.close();
      await ausgabe?.close();
      // Bricht das Entschlüsseln ab – falscher Schlüssel, beschädigte oder
      // abgeschnittene Datei –, dann steht in [destination] bereits der
      // Klartext aller Blöcke, die bis dahin durchgingen. Bei einer
      // gesperrten Datei ist das genau das, was nie auf der Platte stehen
      // soll: eine unverschlüsselte Teilkopie, die kein Aufrufer je wieder
      // anfasst, weil er die Ausnahme sieht und nicht die Datei.
      //
      // Gemessen an einem 3-MiB-Foto, dem die letzten 40 Byte fehlten:
      // 2 MiB lesbarer Klartext blieben liegen (Prüfrunde 8).
      if (!vollstaendig && await destination.exists()) {
        try {
          await destination.delete();
        } catch (_) {
          // Ein fehlgeschlagenes Aufräumen darf den eigentlichen Fehler
          // nicht verdecken – der Aufrufer soll erfahren, warum das
          // Entschlüsseln scheiterte, nicht warum das Löschen scheiterte.
        }
      }
    }
  }

  /// Entschlüsselt eine kleine mit [encryptFile] erzeugte Datei in den
  /// Speicher, höchstens [hoechstens] Bytes – ohne Klartext auf der Platte.
  /// Für Angaben, die nur geprüft oder gelesen werden (#396). Wirft wie
  /// [decryptFile].
  ///
  /// Auch das im eigenen Isolat: Ein voller Block allein kostet rund 50 ms.
  /// Das Ergebnis kommt über `Isolate.exit` zurück, ohne Kopie.
  static Future<Uint8List> decryptFileToBytes(
    File source,
    SecretKey masterKey, {
    int hoechstens = 1 << 20,
  }) async => (await _imHintergrund(
    await _Dateiauftrag.von(
      _Dateiart.inDenSpeicher,
      source,
      masterKey,
      hoechstens: hoechstens,
    ),
  ))!;

  static Future<Uint8List> _entschluesseleInDenSpeicher(
    File source,
    SecretKey masterKey, {
    required int hoechstens,
  }) async {
    final input = await source.open(mode: FileMode.read);
    final aus = BytesBuilder(copy: false);
    try {
      await _entschluessele(input, masterKey, (klar) async {
        if (aus.length + klar.length > hoechstens) {
          throw const FormatException('pv_vault_zu_gross');
        }
        aus.add(klar);
      });
    } finally {
      await input.close();
    }
    return aus.takeBytes();
  }

  /// Authentifiziert die ganze Datei und vergleicht gegebenenfalls die
  /// Klartext-Prüfsumme. Hält nur einen Block im Speicher und schreibt nichts.
  ///
  /// Gerechnet wird in einem eigenen Isolat, siehe [_imHintergrund].
  static Future<void> pruefeDatei(
    File source,
    SecretKey masterKey, {
    String? erwartetePruefsumme,
  }) async => _imHintergrund(
    await _Dateiauftrag.von(
      _Dateiart.pruefen,
      source,
      masterKey,
      erwartetePruefsumme: erwartetePruefsumme,
    ),
  );

  static Future<void> _pruefeDatei(
    File source,
    SecretKey masterKey, {
    String? erwartetePruefsumme,
  }) async {
    final input = await source.open(mode: FileMode.read);
    String? pruefsumme;
    final hash = erwartetePruefsumme == null
        ? null
        : crypto.sha256.startChunkedConversion(
            ChunkedConversionSink<crypto.Digest>.withCallback(
              (werte) => pruefsumme = werte.single.toString(),
            ),
          );
    try {
      await _entschluessele(
        input,
        masterKey,
        (block) async => hash?.add(block),
      );
      hash?.close();
      if (pruefsumme != erwartetePruefsumme) {
        throw const FormatException('pv_vault_dateipruefsumme');
      }
    } finally {
      await input.close();
    }
  }

  /// Führt [auftrag] in einem eigenen Isolat aus (#649).
  ///
  /// **Warum.** `AesGcm` aus `cryptography` rechnet in reinem Dart, rund
  /// 20 MiB/s, also etwa 50 ms am Stück je Block von 1 MiB. Im Isolat der
  /// Oberfläche hiess das: Eine verschlüsselte Sicherung, das Sperren eines
  /// grossen Videos oder das Ansehen eines gesperrten liefen mit einem Bild
  /// je 50 ms, ein 1-GB-Video zu öffnen hielt die Oberfläche fast eine
  /// Minute lang zäh.
  ///
  /// **Warum die ganze Datei auf einmal und nicht je Block.** Ein Isolat ist
  /// schnell gestartet (unter 0,1 ms), aber jeder Block hin und zurück wäre
  /// eine Kopie von 2 MiB. Übergeben werden nur Pfade und die 32 Bytes des
  /// Schlüssels; das Isolat öffnet die Dateien selbst. Format und Ergebnis
  /// sind dieselben wie vorher, nur der Faden ist ein anderer.
  ///
  /// Fehler kommen mit ihrem Typ beim Aufrufer an – [FormatException],
  /// [SecretBoxAuthenticationError] und [FileSystemException] lassen sich
  /// zwischen Isolaten senden, und `Isolate.run` gibt sie so weiter.
  static Future<Uint8List?> _imHintergrund(_Dateiauftrag auftrag) =>
      Isolate.run(auftrag.ausfuehren, debugName: 'VaultCrypto');

  /// Liest [input] Block für Block, prüft jeden und gibt den Klartext an
  /// [schreibe].
  static Future<void> _entschluessele(
    RandomAccessFile input,
    SecretKey masterKey,
    Future<void> Function(List<int> klar) schreibe,
  ) async {
    final magic = await input.read(4);
    final istV3 = magic.length == 4 && _bytesEqual(magic, _magicV3);
    final istV2 = magic.length == 4 && _bytesEqual(magic, _magicV2);
    final istV1 = magic.length == 4 && _bytesEqual(magic, _magicV1);
    if (!istV1 && !istV2 && !istV3) {
      throw const FormatException('Keine gültige verschlüsselte Vault-Datei.');
    }
    final kennung = istV3
        ? await input.read(_dateikennungLaenge)
        : const <int>[];
    if (istV3 && kennung.length != _dateikennungLaenge) {
      throw const FormatException('pv_vault_dateikennung_unvollstaendig');
    }

    var nummer = 0;
    while (true) {
      final header = await input.read(4);
      if (header.isEmpty) {
        // Vor der Umstellung gab es keinen Abschlussblock; dort ist das
        // Dateiende das Ende. Bei PVE2 und PVE3 fehlt hier etwas.
        if (istV1) break;
        throw const FormatException(
          'Die Datei endet vor dem Abschlussblock – sie wurde abgeschnitten.',
        );
      }
      if (header.length != 4) {
        throw const FormatException('Unvollständiger Blockkopf.');
      }
      final plainLength = ByteData.sublistView(
        Uint8List.fromList(header),
      ).getUint32(0, Endian.big);
      // Die Länge steht unverschlüsselt in der Datei und ist damit das
      // einzige Feld, das ein Angreifer frei setzen kann. Ohne diese
      // Schranke ginge sie ungeprüft an read() – bis zu 4 GiB für einen
      // Block, der höchstens _chunkSize gross sein darf.
      if (plainLength > _chunkSize) {
        throw const FormatException('Unplausible Blocklänge.');
      }
      final nonce = await input.read(12);
      final cipherText = await input.read(plainLength);
      final macBytes = await input.read(_macLength);
      if (nonce.length != 12 ||
          cipherText.length != plainLength ||
          macBytes.length != _macLength) {
        throw const FormatException('Unvollständiger Block.');
      }
      final box = SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes));
      final plain = await _cipher.decrypt(
        box,
        secretKey: masterKey,
        aad: istV3
            ? _dateiBlock(kennung, nummer)
            : istV2
            ? _blockNummer(nummer)
            : const <int>[],
      );

      if (!istV1 && plainLength == 0) {
        // Abschlussblock: Seine Nummer ist die Anzahl der Datenblöcke,
        // und sie ist mitauthentifiziert – ein Kürzen fällt damit auf.
        if ((await input.read(1)).isNotEmpty) {
          throw const FormatException('Daten hinter dem Abschlussblock.');
        }
        break;
      }
      await schreibe(plain);
      nummer++;
    }
  }

  /// Billiger Sanity-Check für die Bibliotheks-Integritätsprüfung: prüft nur
  /// die ersten 4 Bytes (Magic Header), ohne den Rest zu entschlüsseln. Ein
  /// [SecretKey] wird bewusst nicht gebraucht – geht nicht um Entschlüsseln,
  /// sondern nur darum, offensichtlich beschädigte/verkürzte Dateien zu
  /// erkennen (z.B. durch einen abgebrochenen Schreibvorgang).
  static Future<bool> hasValidEncryptedHeader(File file) async {
    final raf = await file.open(mode: FileMode.read);
    try {
      final magic = await raf.read(4);
      if (magic.length != 4) return false;
      return _bytesEqual(magic, _magicV3) ||
          _bytesEqual(magic, _magicV2) ||
          _bytesEqual(magic, _magicV1);
    } finally {
      await raf.close();
    }
  }

  static bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

enum _Dateiart { verschluesseln, entschluesseln, inDenSpeicher, pruefen }

/// Was ein Isolat von [VaultCrypto._imHintergrund] tun soll – nur Werte,
/// die sich zwischen Isolaten senden lassen: Pfade statt [File], die Bytes
/// des Schlüssels statt [SecretKey].
class _Dateiauftrag {
  const _Dateiauftrag._(
    this.art,
    this.quelle,
    this.schluessel, {
    this.ziel,
    this.erwartetePruefsumme,
    this.hoechstens = 0,
  });

  static Future<_Dateiauftrag> von(
    _Dateiart art,
    File quelle,
    SecretKey schluessel, {
    File? ziel,
    String? erwartetePruefsumme,
    int hoechstens = 0,
  }) async => _Dateiauftrag._(
    art,
    quelle.path,
    Uint8List.fromList(await schluessel.extractBytes()),
    ziel: ziel?.path,
    erwartetePruefsumme: erwartetePruefsumme,
    hoechstens: hoechstens,
  );

  final _Dateiart art;
  final String quelle;
  final Uint8List schluessel;
  final String? ziel;
  final String? erwartetePruefsumme;
  final int hoechstens;

  /// Läuft im Isolat.
  Future<Uint8List?> ausfuehren() async {
    final key = SecretKey(schluessel);
    final von = File(quelle);
    switch (art) {
      case _Dateiart.verschluesseln:
        await VaultCrypto._verschluesseleDatei(
          von,
          File(ziel!),
          key,
          erwartetePruefsumme: erwartetePruefsumme,
        );
      case _Dateiart.entschluesseln:
        await VaultCrypto._entschluesseleDatei(von, File(ziel!), key);
      case _Dateiart.inDenSpeicher:
        return VaultCrypto._entschluesseleInDenSpeicher(
          von,
          key,
          hoechstens: hoechstens,
        );
      case _Dateiart.pruefen:
        await VaultCrypto._pruefeDatei(
          von,
          key,
          erwartetePruefsumme: erwartetePruefsumme,
        );
    }
    return null;
  }
}

/// Die eingegebene Passphrase passt nicht zum Schlüssel.
///
/// Eigene Klasse statt des [SecretBoxAuthenticationError] von unten: Die
/// Oberfläche übersetzt den Fall. Vorher stand beim Wiederherstellen mit
/// falscher Passphrase „SecretBoxAuthenticationError: SecretBox has wrong
/// message authentication code (MAC)“ im Fenster (SIC-065).
class PassphraseFalsch implements Exception {
  const PassphraseFalsch();
}
