import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ein Server zum Schein, für Tests, die keinen echten brauchen (siehe
/// `testserver.dart`), aber eine Adresse, die antwortet.
///
/// [antwort] beantwortet eine Anfrage und gibt `true` zurück – oder `false`,
/// dann gilt die Vorgabe: Die Frage nach dem Speicher (#531) beantwortet
/// er mit „ausreichend“, alles andere mit 404. Der Server endet mit dem
/// Test.
Future<Uri> starteAttrappe([
  FutureOr<bool> Function(HttpRequest r)? antwort,
]) async {
  final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => s.close(force: true));
  s.listen((r) async {
    if (!(await antwort?.call(r) ?? false)) {
      if (r.uri.path == '/api/v1/speicher') {
        r.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'stufe': 'ausreichend'}));
      } else {
        r.response.statusCode = 404;
      }
    }
    await r.response.close();
  });
  return Uri.parse('http://127.0.0.1:${s.port}/');
}
