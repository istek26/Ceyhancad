// CeyhanCAD — çekirdek birim testleri
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:ceyhancad/document.dart';
import 'package:ceyhancad/dxf.dart';
import 'package:ceyhancad/editor_state.dart';
import 'package:ceyhancad/entities.dart';
import 'package:ceyhancad/geom.dart';

void main() {
  group('Geometri', () {
    test('mesafe ve orta nokta', () {
      expect(dist(const Offset(0, 0), const Offset(3, 4)), 5);
      expect(midPoint(const Offset(0, 0), const Offset(10, 20)),
          const Offset(5, 10));
    });

    test('doğru parçasına uzaklık', () {
      expect(
          distToSeg(const Offset(5, 5), const Offset(0, 0), const Offset(10, 0)),
          5);
      expect(
          distToSeg(const Offset(-3, 4), const Offset(0, 0), const Offset(10, 0)),
          5);
    });

    test('döndürme ve aynalama', () {
      final r = rotatePt(const Offset(1, 0), Offset.zero, math.pi / 2);
      expect(r.dx, closeTo(0, 1e-9));
      expect(r.dy, closeTo(1, 1e-9));

      final m = mirrorPt(const Offset(3, 2), Offset.zero, const Offset(10, 0));
      expect(m.dx, closeTo(3, 1e-9));
      expect(m.dy, closeTo(-2, 1e-9));
    });

    test('yay açı kapsaması', () {
      expect(angleInArc(math.pi / 4, 0, math.pi / 2), isTrue);
      expect(angleInArc(math.pi, 0, math.pi / 2), isFalse);
      // Sarmalama: 350° → 10° yayı 0°yi kapsar
      expect(angleInArc(0, rad(350), rad(10)), isTrue);
    });

    test('imzalı dik uzaklık', () {
      expect(
          signedPerpDist(
              const Offset(5, 3), const Offset(0, 0), const Offset(10, 0)),
          3);
      expect(
          signedPerpDist(
              const Offset(5, -3), const Offset(0, 0), const Offset(10, 0)),
          -3);
    });
  });

  group('Varlıklar', () {
    test('çizgi seçim testi ve kenetlenme noktaları', () {
      final l = LineE(p1: Offset.zero, p2: const Offset(10, 0), layer: '0');
      expect(l.hitTest(const Offset(5, 0.5), 1), isTrue);
      expect(l.hitTest(const Offset(5, 3), 1), isFalse);
      final snaps = l.snapPoints();
      expect(snaps.length, 3);
      expect(snaps.any((s) => s.kind == SnapKind.mid && s.p == const Offset(5, 0)),
          isTrue);
    });

    test('daire ölçekleme yarıçapı da büyütür', () {
      final c = CircleE(center: const Offset(10, 0), r: 5, layer: '0');
      c.scaleBy(Offset.zero, 2);
      expect(c.center, const Offset(20, 0));
      expect(c.r, 10);
    });

    test('yay aynalama yönelimi korur', () {
      // 0°→90° yayı x eksenine göre aynala → 270°→360°
      final a = ArcE(
          center: Offset.zero, r: 5, a1: 0, a2: math.pi / 2, layer: '0');
      a.mirror(Offset.zero, const Offset(1, 0));
      expect(normAngle(a.a1), closeTo(normAngle(-math.pi / 2), 1e-9));
      expect(normAngle(a.a2), closeTo(0, 1e-9));
    });

    test('JSON gidiş-dönüş tüm türleri korur', () {
      final doc = Doc();
      doc.entities.addAll([
        LineE(p1: Offset.zero, p2: const Offset(1, 2), layer: '0'),
        PolylineE(
            pts: [Offset.zero, const Offset(5, 0), const Offset(5, 5)],
            closed: true,
            layer: '0'),
        CircleE(center: const Offset(1, 1), r: 3, layer: '0'),
        ArcE(center: Offset.zero, r: 2, a1: 0, a2: 1.5, layer: '0'),
        EllipseE(center: Offset.zero, rx: 4, ry: 2, rot: 0.3, layer: '0'),
        TextE(anchor: Offset.zero, text: 'Merhaba', size: 12, layer: '0'),
        DimE(p1: Offset.zero, p2: const Offset(10, 0), off: 5, layer: '0'),
      ]);
      final restored = Doc.fromJsonString(doc.toJsonString());
      expect(restored.entities.length, 7);
      expect(
        [for (final e in restored.entities) e.type],
        ['line', 'polyline', 'circle', 'arc', 'ellipse', 'text', 'dim'],
      );
      final circle = restored.entities[2] as CircleE;
      expect(circle.r, 3);
      final text = restored.entities[5] as TextE;
      expect(text.text, 'Merhaba');
    });
  });

  group('Belge', () {
    test('geri al / yinele', () {
      final doc = Doc();
      doc.snapshot();
      doc.entities.add(LineE(p1: Offset.zero, p2: const Offset(1, 1), layer: '0'));
      expect(doc.entities.length, 1);
      doc.undo();
      expect(doc.entities.length, 0);
      doc.redo();
      expect(doc.entities.length, 1);
    });
  });

  group('DXF', () {
    test('R12 dışa aktarma temel yapısı', () {
      final doc = Doc();
      doc.entities.addAll([
        LineE(p1: Offset.zero, p2: const Offset(10, 5), layer: '0'),
        CircleE(center: const Offset(1, 2), r: 7, layer: '0'),
        ArcE(center: Offset.zero, r: 3, a1: 0, a2: math.pi, layer: '0'),
      ]);
      final dxf = exportDxf(doc);
      expect(dxf, contains('AC1009'));
      expect(dxf, contains('LINE'));
      expect(dxf, contains('CIRCLE'));
      expect(dxf, contains('ARC'));
      expect(dxf, contains('EOF'));
      expect(dxf, contains('CONTINUOUS'));
    });

    test('ACI renk eşleme', () {
      expect(aciColor(0xFFEF4444), 1); // kırmızı
      expect(aciColor(0xFF22C55E), 3); // yeşil
      expect(aciColor(0xFFE2E8F0), 7); // beyaz
    });
  });

  group('Editör', () {
    test('çizgi aracı zincirleme çizer', () async {
      final st = EditorState();
      st.setTool(Tool.line);
      await st.clickWorld(Offset.zero);
      await st.clickWorld(const Offset(10, 0));
      await st.clickWorld(const Offset(10, 10));
      expect(st.doc.entities.length, 2);
      final l2 = st.doc.entities[1] as LineE;
      expect(l2.p1, const Offset(10, 0));
      expect(l2.p2, const Offset(10, 10));
    });

    test('komut satırı: mutlak, göreli ve kutupsal koordinat', () async {
      final st = EditorState();
      st.setTool(Tool.line);
      await st.command('0,0');
      await st.command('@10,0');
      expect(st.doc.entities.length, 1);
      final l = st.doc.entities[0] as LineE;
      expect(l.p2, const Offset(10, 0));
      await st.command('@10<90');
      final l2 = st.doc.entities[1] as LineE;
      expect(l2.p2.dx, closeTo(10, 1e-9));
      expect(l2.p2.dy, closeTo(10, 1e-9));
    });

    test('komut satırı: araç takma adları', () async {
      final st = EditorState();
      await st.command('daire');
      expect(st.tool, Tool.circle);
      await st.command('l');
      expect(st.tool, Tool.line);
      await st.command('taşı');
      expect(st.tool, Tool.move);
    });

    test('daire: merkez + sayı ile yarıçap', () async {
      final st = EditorState();
      await st.command('daire');
      await st.command('5,5');
      await st.command('2.5');
      expect(st.doc.entities.length, 1);
      final c = st.doc.entities[0] as CircleE;
      expect(c.center, const Offset(5, 5));
      expect(c.r, 2.5);
    });

    test('taşıma aracı seçimi taşır', () async {
      final st = EditorState();
      final line = LineE(p1: Offset.zero, p2: const Offset(10, 0), layer: '0');
      st.doc.entities.add(line);
      st.selection.add(line);
      st.setTool(Tool.move);
      st.selection.add(line); // setTool seçim korunur
      await st.clickWorld(Offset.zero);
      await st.clickWorld(const Offset(5, 5));
      expect(line.p1, const Offset(5, 5));
      expect(line.p2, const Offset(15, 5));
    });

    test('katman silinince nesneler aktarılır', () {
      final st = EditorState();
      st.addLayer();
      final lyName = st.doc.currentLayer;
      st.doc.entities
          .add(LineE(p1: Offset.zero, p2: const Offset(1, 1), layer: lyName));
      st.removeLayer(st.doc.layers.firstWhere((l) => l.name == lyName));
      expect(st.doc.entities.first.layer, '0');
    });
  });
}
