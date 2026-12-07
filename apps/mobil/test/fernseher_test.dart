import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault_mobil/fernseher.dart';
import 'package:photo_vault_mobil/seiten/videospieler.dart';
import 'package:video_player/video_player.dart';

/// AirPlay im Betrachter (#542): Der Knopf erscheint nur, wenn iOS ein
/// Ziel kennt, und ein Video, das mit dem Token der App vom Server kommt,
/// braucht für das Apple TV eine Fernsehadresse.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bote =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final aufrufe = <MethodCall>[];
  var zieleBeimStart = false;
  // Die Kennungen der angelegten eingebetteten Ansichten.
  final angelegt = <int>[];

  setUp(() {
    aufrufe.clear();
    angelegt.clear();
    zieleBeimStart = false;
    bote.setMockMethodCallHandler(Fernseher.kanal, (aufruf) async {
      aufrufe.add(aufruf);
      return switch (aufruf.method) {
        'beobachten' => zieleBeimStart,
        'verbunden' => false,
        _ => null,
      };
    });
    // Die eingebettete Ansicht gibt es im Test nicht; ihr Anlegen genügt.
    bote.setMockMethodCallHandler(SystemChannels.platform_views, (a) async {
      if (a.method == 'create') angelegt.add((a.arguments as Map)['id'] as int);
      return null;
    });
  });
  tearDown(() {
    bote.setMockMethodCallHandler(Fernseher.kanal, null);
    bote.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });

  /// Was iOS von sich aus meldet.
  Future<void> meldet(String methode, Object? werte) async {
    await bote.handlePlatformMessage(
      Fernseher.kanal.name,
      Fernseher.kanal.codec.encodeMethodCall(MethodCall(methode, werte)),
      (_) {},
    );
  }

  Widget knopf({VoidCallback? beimWaehlen}) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: AirPlayKnopf(beimWaehlen: beimWaehlen)),
  );

  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('ausser unter iOS: kein Knopf und keine Frage an iOS', (
    tester,
  ) async {
    await tester.pumpWidget(knopf());
    expect(find.byType(UiKitView), findsNothing);
    expect(aufrufe, isEmpty);
    expect(await Fernseher.verbunden(), isFalse);
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('unter iOS erst mit einem Ziel, und weg, wenn es geht', (
    tester,
  ) async {
    await tester.pumpWidget(knopf());
    await tester.pump();
    expect(aufrufe.map((a) => (a.method, a.arguments)), [('beobachten', true)]);
    expect(find.byType(UiKitView), findsNothing, reason: 'kein Ziel');

    await meldet('ziele', true);
    await tester.pump();
    expect(find.byType(UiKitView), findsOneWidget);
    expect(tester.getSize(find.byType(UiKitView)), const Size(44, 44));

    await meldet('ziele', false);
    await tester.pump();
    expect(find.byType(UiKitView), findsNothing);

    // Mit dem Betrachter endet auch die Suche.
    await tester.pumpWidget(const SizedBox());
    expect(aufrufe.last.method, 'beobachten');
    expect(aufrufe.last.arguments, false);
    expect(Fernseher.ziele.value, isFalse);
  }, variant: ios);

  testWidgets('kennt iOS schon ein Ziel, steht der Knopf gleich da; zwei '
      'Knöpfe suchen einmal', (tester) async {
    zieleBeimStart = true;
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Row(children: [AirPlayKnopf(), AirPlayKnopf()]),
      ),
    );
    await tester.pump();
    expect(find.byType(UiKitView), findsNWidgets(2));
    expect(aufrufe.where((a) => a.method == 'beobachten'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
    expect(aufrufe.where((a) => a.method == 'beobachten'), hasLength(2));
  }, variant: ios);

  testWidgets('bevor die Liste aufgeht, erfährt es genau dieser Knopf', (
    tester,
  ) async {
    zieleBeimStart = true;
    var gewaehlt = 0;
    await tester.pumpWidget(knopf(beimWaehlen: () => gewaehlt++));
    await tester.pump();
    expect(angelegt, hasLength(1));
    await meldet('waehlt', angelegt.single);
    expect(gewaehlt, 1);
    await meldet('waehlt', angelegt.single + 1);
    expect(gewaehlt, 1, reason: 'ein anderer Knopf');
    await tester.pumpWidget(const SizedBox());
    await meldet('waehlt', angelegt.single);
    expect(gewaehlt, 1, reason: 'der Knopf ist weg');
  }, variant: ios);

  test('vom Server mit Token braucht das Apple TV eine Fernsehadresse', () {
    final mitToken = VideoPlayerController.networkUrl(
      Uri.parse('https://server/api/v1/dateien/originals/a.mov'),
      httpHeaders: const {'authorization': 'Bearer x'},
    );
    final ohneToken = VideoPlayerController.networkUrl(
      Uri.parse('https://server/api/v1/fernsehen/abc/abspielbar'),
    );
    final vomTelefon = VideoPlayerController.asset('a.mov');
    expect(brauchtFernsehadresse(mitToken), isTrue);
    expect(brauchtFernsehadresse(ohneToken), isFalse);
    expect(brauchtFernsehadresse(vomTelefon), isFalse);
    // Die leichte Fassung bleibt als solche erkennbar – sonst wiche der
    // Betrachter von ihr noch einmal auf sie aus.
    expect(spieltLeichteFassung(ohneToken), isTrue);
  });
}
