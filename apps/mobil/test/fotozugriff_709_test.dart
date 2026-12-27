// #709: Bei „Ausgewählte Fotos“ darf iOS nicht nach jedem Start von sich
// aus nach der Auswahl fragen; die App bietet „Auswahl ändern“ selbst an.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    '#709 Info.plist der App unterdrückt die automatische Auswahlabfrage',
    () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(
        RegExp(
          r'<key>PHPhotoLibraryPreventAutomaticLimitedAccessAlert</key>\s*'
          r'<true/>',
        ).hasMatch(plist),
        isTrue,
      );
    },
  );
}
