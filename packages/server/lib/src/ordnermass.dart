import 'dart:io';

import 'package:path/path.dart' as p;

/// Wie viel in einem Ordner liegt und wann sich darin zuletzt etwas
/// änderte – für liegengebliebene Umzüge (#702) und die Belegung je Konto
/// (#698).
class Ordnermass {
  const Ordnermass({this.bytes = 0, this.dateien = 0, this.zuletzt});

  final int bytes;
  final int dateien;

  /// Die jüngste Änderung an einer Datei oder einem Ordner darin; `null`,
  /// wenn es den Ordner nicht gibt.
  final DateTime? zuletzt;

  Ordnermass operator +(Ordnermass o) => Ordnermass(
    bytes: bytes + o.bytes,
    dateien: dateien + o.dateien,
    zuletzt: _spaeter(zuletzt, o.zuletzt),
  );

  static DateTime? _spaeter(DateTime? a, DateTime? b) =>
      a == null || (b != null && b.isAfter(a)) ? b : a;
}

/// Misst [ordner] samt allen Unterordnern, ohne Verknüpfungen zu folgen.
/// [jeDatei] bekommt jede Datei mit ihrem Pfad relativ zu [ordner] (mit
/// `/`) und ihrer Grösse.
///
/// Verschwindet unterwegs etwas – ein Upload wird gerade fertig –, zählt
/// es nicht; die Messung bricht deshalb nicht ab.
Future<Ordnermass> vermesse(
  Directory ordner, {
  void Function(String relativ, int bytes)? jeDatei,
}) async {
  final FileStat oben;
  try {
    oben = await ordner.stat();
  } on FileSystemException {
    return const Ordnermass();
  }
  if (oben.type != FileSystemEntityType.directory) return const Ordnermass();
  var bytes = 0, dateien = 0;
  var zuletzt = oben.modified;
  try {
    await for (final e in ordner.list(recursive: true, followLinks: false)) {
      if (e is Link) continue;
      final FileStat s;
      try {
        s = await e.stat();
      } on FileSystemException {
        continue;
      }
      if (s.type == FileSystemEntityType.notFound) continue;
      if (s.modified.isAfter(zuletzt)) zuletzt = s.modified;
      if (e is File) {
        bytes += s.size;
        dateien++;
        jeDatei?.call(
          p.posix.joinAll(p.split(p.relative(e.path, from: ordner.path))),
          s.size,
        );
      }
    }
  } on FileSystemException {
    // Der Ordner selbst verschwand – was bis dahin gezählt ist, gilt.
  }
  return Ordnermass(bytes: bytes, dateien: dateien, zuletzt: zuletzt);
}
