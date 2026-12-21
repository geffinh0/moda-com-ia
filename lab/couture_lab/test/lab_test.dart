import 'package:couture_lab/couture/garments.dart';
import 'package:couture_lab/couture/photos.dart';
import 'package:couture_lab/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpAt(WidgetTester tester, Size size, Widget child, {bool reduceMotion = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MediaQuery(
    data: MediaQueryData(size: size, disableAnimations: reduceMotion),
    child: MaterialApp(home: child),
  ));
  // Let shader futures resolve and entrance animations run.
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  group('Look model', () {
    test('a dress replaces top and bottom; a top replaces a dress', () {
      final base = sampleLooks.first; // blazer + shirt + trousers + loafer + bag
      final withDress = base.swap(byId('vestido'));
      expect(withDress.pieces.containsKey(Slot.top), isFalse);
      expect(withDress.pieces.containsKey(Slot.bottom), isFalse);
      expect(withDress.pieces[Slot.onePiece]?.id, 'vestido');
      final back = withDress.swap(byId('trico'));
      expect(back.pieces.containsKey(Slot.onePiece), isFalse);
      expect(back.pieces[Slot.top]?.id, 'trico');
    });

    test('swapping keeps the other slots', () {
      final l = sampleLooks.first.swap(byId('tenis'));
      expect(l.pieces[Slot.shoes]?.id, 'tenis');
      expect(l.pieces[Slot.outer]?.id, 'blazer');
    });
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    group('${size.width.toInt()}×${size.height.toInt()}', () {
      testWidgets('index lists the six experiments', (tester) async {
        await _pumpAt(tester, size, const LabIndex());
        for (final e in experiments) {
          final row = find.bySemanticsLabel(RegExp('Experimento ${e.number}'));
          await tester.scrollUntilVisible(row, 120);
          expect(row, findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });

      for (final e in experiments) {
        testWidgets('${e.number} ${e.title} renders without overflow or errors', (tester) async {
          await _pumpAt(tester, size, Builder(builder: e.builder));
          expect(tester.takeException(), isNull);
          expect(find.bySemanticsLabel(RegExp(e.title)), findsWidgets);
        });
      }
    });
  }

  testWidgets('every experiment survives reduced motion', (tester) async {
    for (final e in experiments) {
      await _pumpAt(tester, const Size(360, 640), Builder(builder: e.builder), reduceMotion: true);
      expect(tester.takeException(), isNull, reason: e.title);
    }
  });

  testWidgets('wardrobe: tapping a rail piece swaps it into the look (tap path for the drag)', (tester) async {
    await _pumpAt(tester, const Size(390, 844), Builder(builder: experiments[5].builder));
    // Focusing the shoes slot brings the shoes to the front of the rail.
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Calçado: Mocassim de camurça')));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Tênis branco\. Toque')));
    await tester.pumpAndSettle();
    expect(find.text('Tênis branco no lugar de Mocassim de camurça.'), findsOneWidget);
  });

  testWidgets('gesture lab: "Levar ao look" puts the selected piece in the look', (tester) async {
    await _pumpAt(tester, const Size(390, 844), Builder(builder: experiments[1].builder));
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Jeans azul, na mesa')));
    await tester.pump();
    await tester.tap(find.text('Levar ao look'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp(r'^Jeans azul, no look')), findsOneWidget);
  });

  testWidgets('tap targets in the lab chrome meet 48dp', (tester) async {
    await _pumpAt(tester, const Size(390, 844), Builder(builder: experiments[0].builder));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  testWidgets('every real photo and texture decodes (no silent fallback to drawings)', (tester) async {
    await tester.runAsync(PhotoBank.loadAll);
    for (final g in PhotoBank.garments) {
      expect(PhotoBank.photo(g), isNotNull, reason: g);
    }
    for (final t in PhotoBank.textures) {
      expect(PhotoBank.texture(t), isNotNull, reason: t);
    }
    // Aspect ratios declared in code match the files.
    for (final g in wardrobe) {
      final img = PhotoBank.photo(g.id)!;
      expect(g.photoAspect, closeTo(img.width / img.height, 0.01), reason: g.id);
    }
  });
}
