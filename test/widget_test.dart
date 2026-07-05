// CeyhanCAD — arayüz smoke testi: uygulama açılır, araç paleti ve
// komut satırı çalışır durumda olmalı.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ceyhancad/main.dart';

void main() {
  testWidgets('editör açılır ve temel bileşenler görünür', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const CeyhanCadApp());
    await tester.pumpAndSettle();

    // Komut satırı ve durum çubuğu
    expect(find.text('Komut:'), findsOneWidget);
    expect(find.text('SNAP'), findsOneWidget);
    expect(find.text('ORTO'), findsOneWidget);

    // Katman paneli (geniş ekranda sabit görünür)
    expect(find.text('KATMANLAR'), findsOneWidget);

    // Komut satırından araç değiştirme
    await tester.enterText(find.byType(TextField).first, 'daire');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.textContaining('Merkezi belirtin'), findsOneWidget);
  });
}
