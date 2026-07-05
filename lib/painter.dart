// CeyhanCAD — kanvas ressamı: ızgara, eksenler, varlıklar, önizleme,
// kenetlenme imleci ve pencere seçimi.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart';

import 'editor_state.dart';
import 'entities.dart';
import 'geom.dart';

const int bgColor = 0xFF0B1220;
const int gridMinor = 0xFF16213A;
const int gridMajor = 0xFF1E2C4A;
const int axisX = 0x66EF4444;
const int axisY = 0x6622C55E;
const int accent = 0xFF38BDF8;
const int selColor = 0xFF60D5FF;
const int previewColor = 0xAA38BDF8;
const int snapColor = 0xFFFBBF24;
const int marqueeWin = 0x2238BDF8;
const int marqueeCross = 0x2222C55E;

class CadPainter extends CustomPainter {
  final EditorState st;

  CadPainter(this.st) : super(repaint: st);

  @override
  void paint(Canvas c, Size size) {
    st.canvasSize = size;
    c.drawRect(Offset.zero & size, Paint()..color = const Color(bgColor));

    _drawGrid(c, size);

    // Dünya dönüşümü: y-yukarı
    c.save();
    c.translate(size.width / 2, size.height / 2);
    c.scale(st.scale, -st.scale);
    c.translate(-st.viewCenter.dx, -st.viewCenter.dy);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Varlıklar
    for (final e in st.doc.entities) {
      final ly = st.doc.layerOf(e);
      if (!ly.visible) continue;
      final selected = st.selection.contains(e);
      if (selected) {
        // Seçim halesi
        final halo = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..color = const Color(selColor).withValues(alpha: 0.35)
          ..strokeWidth = (e.width + 5) / st.scale;
        e.paint(c, halo, st.scale);
      }
      paint
        ..color = selected
            ? const Color(selColor)
            : Color(e.color ?? ly.color)
        ..strokeWidth = e.width / st.scale;
      e.paint(c, paint, st.scale);
    }

    // Seçim tutamaçları
    if (st.selection.isNotEmpty && st.selection.length <= 24) {
      final grip = Paint()..color = const Color(0xFF60D5FF);
      final gs = 3.5 / st.scale;
      for (final e in st.selection) {
        for (final sp in e.snapPoints()) {
          if (sp.kind == SnapKind.end || sp.kind == SnapKind.center) {
            c.drawRect(
                Rect.fromCenter(center: sp.p, width: gs * 2, height: gs * 2),
                grip);
          }
        }
      }
    }

    _drawPreview(c, paint);
    _drawMarquee(c);
    _drawSnapMarker(c);

    c.restore();
  }

  // Uyarlanabilir ızgara — ekranda 8–80 px aralık olacak şekilde 10'un katları
  void _drawGrid(Canvas c, Size size) {
    if (!st.showGrid) return;
    var step = st.gridSize;
    while (step * st.scale < 8) {
      step *= 10;
    }
    while (step * st.scale > 80) {
      step /= 10;
    }

    final tl = st.screenToWorld(Offset.zero);
    final br = st.screenToWorld(Offset(size.width, size.height));

    final minor = Paint()
      ..color = const Color(gridMinor)
      ..strokeWidth = 1;
    final major = Paint()
      ..color = const Color(gridMajor)
      ..strokeWidth = 1;

    final x0 = (tl.dx / step).floor() * step;
    final x1 = br.dx;
    for (var x = x0; x <= x1; x += step) {
      final sx = st.worldToScreen(Offset(x, 0)).dx;
      final isMajor = (x / (step * 5)).round() * step * 5 - x == 0;
      c.drawLine(Offset(sx, 0), Offset(sx, size.height), isMajor ? major : minor);
    }
    final y0 = (br.dy / step).floor() * step;
    final y1 = tl.dy;
    for (var y = y0; y <= y1; y += step) {
      final sy = st.worldToScreen(Offset(0, y)).dy;
      final isMajor = (y / (step * 5)).round() * step * 5 - y == 0;
      c.drawLine(Offset(0, sy), Offset(size.width, sy), isMajor ? major : minor);
    }

    // Eksenler
    final origin = st.worldToScreen(Offset.zero);
    if (origin.dy >= 0 && origin.dy <= size.height) {
      c.drawLine(Offset(0, origin.dy), Offset(size.width, origin.dy),
          Paint()..color = const Color(axisX));
    }
    if (origin.dx >= 0 && origin.dx <= size.width) {
      c.drawLine(Offset(origin.dx, 0), Offset(origin.dx, size.height),
          Paint()..color = const Color(axisY));
    }
  }

  void _drawPreview(Canvas c, Paint base) {
    final h = st.hoverWorld;
    if (h == null || st.pts.isEmpty) return;

    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(previewColor)
      ..strokeWidth = 1 / st.scale;
    final pts = st.pts;

    switch (st.tool) {
      case Tool.line:
      case Tool.measure:
      case Tool.mirror:
      case Tool.move:
      case Tool.copy:
        c.drawLine(pts.last, h, p);
        if ((st.tool == Tool.move || st.tool == Tool.copy) &&
            pts.length == 1) {
          // Taşıma önizlemesi: seçimin hayaleti
          final d = h - pts[0];
          for (final e in st.selection) {
            final ghost = e.clone()..translate(d);
            ghost.paint(c, p, st.scale);
          }
        }
        break;
      case Tool.polyline:
        final path = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (final q in pts.skip(1)) {
          path.lineTo(q.dx, q.dy);
        }
        path.lineTo(h.dx, h.dy);
        c.drawPath(path, p);
        break;
      case Tool.rect:
        final a = pts[0];
        c.drawRect(Rect.fromPoints(a, h), p);
        break;
      case Tool.circle:
        c.drawCircle(pts[0], dist(pts[0], h), p);
        c.drawLine(pts[0], h, p..strokeWidth = 0.5 / st.scale);
        break;
      case Tool.arc:
        if (pts.length == 1) {
          c.drawLine(pts[0], h, p);
        } else {
          final r = dist(pts[0], pts[1]);
          final ghost = ArcE(
            center: pts[0],
            r: r,
            a1: angleOf(pts[0], pts[1]),
            a2: angleOf(pts[0], h),
            layer: '0',
          );
          ghost.paint(c, p, st.scale);
          c.drawLine(pts[0], h, p..strokeWidth = 0.5 / st.scale);
        }
        break;
      case Tool.ellipse:
        if (pts.length == 1) {
          c.drawLine(pts[0], h, p);
        } else {
          final rx = dist(pts[0], pts[1]);
          final rot = angleOf(pts[0], pts[1]);
          final ry = signedPerpDist(h, pts[0], pts[1]).abs();
          if (rx > 1e-9 && ry > 1e-9) {
            EllipseE(center: pts[0], rx: rx, ry: ry, rot: rot, layer: '0')
                .paint(c, p, st.scale);
          }
        }
        break;
      case Tool.dim:
        if (pts.length == 1) {
          c.drawLine(pts[0], h, p);
        } else {
          final off = signedPerpDist(h, pts[0], pts[1]);
          DimE(p1: pts[0], p2: pts[1], off: off, layer: '0')
              .paint(c, p, st.scale);
        }
        break;
      case Tool.rotate:
        if (pts.isNotEmpty) c.drawLine(pts[0], h, p);
        if (pts.length == 2) c.drawLine(pts[0], pts[1], p);
        break;
      case Tool.scaleTool:
        if (pts.isNotEmpty) c.drawLine(pts[0], h, p);
        break;
      default:
        break;
    }
  }

  void _drawMarquee(Canvas c) {
    final a = st.marqueeStart, b = st.marqueeEnd;
    if (a == null || b == null) return;
    final fill = Paint()
      ..color = Color(st.marqueeCrossing ? marqueeCross : marqueeWin);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 / st.scale
      ..color = Color(st.marqueeCrossing ? 0xFF22C55E : 0xFF38BDF8);
    final r = Rect.fromPoints(a, b);
    c.drawRect(r, fill);
    c.drawRect(r, stroke);
  }

  void _drawSnapMarker(Canvas c) {
    final sp = st.activeSnap;
    if (sp == null) return;
    final s = 6 / st.scale;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 / st.scale
      ..color = const Color(snapColor);
    switch (sp.kind) {
      case SnapKind.end: // kare
        c.drawRect(
            Rect.fromCenter(center: sp.p, width: s * 2, height: s * 2), p);
        break;
      case SnapKind.mid: // üçgen
        final path = Path()
          ..moveTo(sp.p.dx, sp.p.dy + s)
          ..lineTo(sp.p.dx - s, sp.p.dy - s)
          ..lineTo(sp.p.dx + s, sp.p.dy - s)
          ..close();
        c.drawPath(path, p);
        break;
      case SnapKind.center: // daire
        c.drawCircle(sp.p, s, p);
        break;
      case SnapKind.quad: // eşkenar dörtgen
        final path = Path()
          ..moveTo(sp.p.dx, sp.p.dy + s)
          ..lineTo(sp.p.dx - s, sp.p.dy)
          ..lineTo(sp.p.dx, sp.p.dy - s)
          ..lineTo(sp.p.dx + s, sp.p.dy)
          ..close();
        c.drawPath(path, p);
        break;
    }
  }

  @override
  bool shouldRepaint(CadPainter old) => true;
}

/// PNG dışa aktarma için belge görüntüsü üretir.
Future<Image> renderDocImage(EditorState st, {int maxDim = 2048}) async {
  final bb = BBox();
  for (final e in st.doc.entities) {
    bb.merge(e.bbox());
  }
  if (bb.isEmpty) {
    bb.add(const Offset(-100, -100));
    bb.add(const Offset(100, 100));
  }
  final pad = math.max(bb.width, bb.height) * 0.05 + 1;
  final w = bb.width + pad * 2, h = bb.height + pad * 2;
  final k = maxDim / math.max(w, h);

  final rec = PictureRecorder();
  final c = Canvas(rec);
  final size = Size(w * k, h * k);
  c.drawRect(Offset.zero & size, Paint()..color = const Color(bgColor));
  c.translate(size.width / 2, size.height / 2);
  c.scale(k, -k);
  final ctr = bb.center;
  c.translate(-ctr.dx, -ctr.dy);

  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (final e in st.doc.entities) {
    final ly = st.doc.layerOf(e);
    if (!ly.visible) continue;
    paint
      ..color = Color(e.color ?? ly.color)
      ..strokeWidth = (e.width * 1.5) / k;
    e.paint(c, paint, k);
  }
  return rec.endRecording().toImage(size.width.round(), size.height.round());
}
