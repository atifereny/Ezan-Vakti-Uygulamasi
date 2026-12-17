import 'package:application/presentation/screens/hicri_takvim_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in [const Size(360, 740), const Size(320, 568)]) {
    testWidgets('Hicri takvim ${size.width.toInt()}x${size.height.toInt()}: taşma yok, ay geçişi çalışır',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: HicriTakvimScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Hicri Takvim'), findsOneWidget);
      final now = DateTime.now();
      expect(find.text('${now.day}'), findsWidgets);

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
