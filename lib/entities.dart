// CeyhanCAD — çizim varlıkları: çizgi, çoklu çizgi, daire, yay, elips,
// yazı ve ölçülendirme. Her varlık kendi çizimini, kenetlenme noktalarını,
// seçim testini ve geometrik dönüşümlerini bilir.
import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'geom.dart';

/// Kenetlenme noktası türleri (uç, orta, merkez, çeyrek).
enum SnapKind { end, mid, center, quad }

class SnapPoint {
  final Offset p;
  final SnapKind kind;
  const SnapPoint(this.p, this.kind);
}

/// Ölçü çizgisi geometrisi — çizim ve seçim testinde ortak kullanılır.
class DimGeom {
  final Offset p1, p2, q1, q2, mid;
  final double ang, len;
  DimGeom(this.p1, this.p2, this.q1, this.q2, this.mid, this.ang, this.len);
}

abstract class Entity {
  String layer;
  int? color; // ARGB; null = katman rengi
  double width;

  Entity({required this.layer, this.color, this.width = 1});

  String get type;

  void paint(Canvas c, Paint p, double scale);
  List<SnapPoint> snapPoints();
  bool hitTest(Offset pt, double tol);
  BBox bbox();

  void translate(Offset d) => mapPoints((p) => p + d);
  void rotate(Offset c, double ang) => mapPoints((p) => rotatePt(p, c, ang));
  void scaleBy(Offset c, double k) => mapPoints((p) => scalePt(p, c, k));
  void mirror(Offset a, Offset b) => mapPoints((p) => mirrorPt(p, a, b));

  void mapPoints(Offset Function(Offset) fn);

  Entity clone();

  Map<String, dynamic> toJson();

  Map<String, dynamic> baseJson() => {
        'type': type,
        'layer': layer,
        if (color != null) 'color': color,
        'width': width,
      };

  static Entity fromJson(Map<String, dynamic> j) {
    final type = j['type'] as String;
    final e = switch (type) {
      'line' => LineE(
          p1: _pt(j['p1']),
          p2: _pt(j['p2']),
          layer: j['layer'] as String,
        ),
      'polyline' => PolylineE(
          pts: (j['pts'] as List).map((p) => _pt(p)).toList(),
          closed: j['closed'] == true,
          layer: j['layer'] as String,
        ),
      'circle' => CircleE(
          center: _pt(j['c']),
          r: (j['r'] as num).toDouble(),
          layer: j['layer'] as String,
        ),
      'arc' => ArcE(
          center: _pt(j['c']),
          r: (j['r'] as num).toDouble(),
          a1: (j['a1'] as num).toDouble(),
          a2: (j['a2'] as num).toDouble(),
          layer: j['layer'] as String,
        ),
      'ellipse' => EllipseE(
          center: _pt(j['c']),
          rx: (j['rx'] as num).toDouble(),
          ry: (j['ry'] as num).toDouble(),
          rot: (j['rot'] as num?)?.toDouble() ?? 0,
          layer: j['layer'] as String,
        ),
      'text' => TextE(
          anchor: _pt(j['p']),
          text: j['text'] as String,
          size: (j['size'] as num).toDouble(),
          rot: (j['rot'] as num?)?.toDouble() ?? 0,
          layer: j['layer'] as String,
        ),
      'dim' => DimE(
          p1: _pt(j['p1']),
          p2: _pt(j['p2']),
          off: (j['off'] as num).toDouble(),
          layer: j['layer'] as String,
        ),
      _ => throw FormatException('Bilinmeyen varlık türü: $type'),
    };
    e.color = j['color'] as int?;
    e.width = (j['width'] as num?)?.toDouble() ?? 1;
    return e;
  }

  static Offset _pt(dynamic v) =>
      Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());

  static List<double> ptJson(Offset p) => [p.dx, p.dy];
}

// ---------------------------------------------------------------- Çizgi
class LineE extends Entity {
  Offset p1, p2;

  LineE({required this.p1, required this.p2, required super.layer});

  @override
  String get type => 'line';

  @override
  void paint(Canvas c, Paint p, double scale) => c.drawLine(p1, p2, p);

  @override
  List<SnapPoint> snapPoints() => [
        SnapPoint(p1, SnapKind.end),
        SnapPoint(p2, SnapKind.end),
        SnapPoint(midPoint(p1, p2), SnapKind.mid),
      ];

  @override
  bool hitTest(Offset pt, double tol) => distToSeg(pt, p1, p2) <= tol;

  @override
  BBox bbox() => BBox()
    ..add(p1)
    ..add(p2);

  @override
  void mapPoints(Offset Function(Offset) fn) {
    p1 = fn(p1);
    p2 = fn(p2);
  }

  @override
  Entity clone() => LineE(p1: p1, p2: p2, layer: layer)
    ..color = color
    ..width = width;

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'p1': Entity.ptJson(p1),
        'p2': Entity.ptJson(p2),
      };
}

// ---------------------------------------------------------- Çoklu çizgi
class PolylineE extends Entity {
  List<Offset> pts;
  bool closed;

  PolylineE({required this.pts, this.closed = false, required super.layer});

  @override
  String get type => 'polyline';

  Path _path() {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    if (closed) path.close();
    return path;
  }

  @override
  void paint(Canvas c, Paint p, double scale) {
    if (pts.length < 2) return;
    c.drawPath(_path(), p);
  }

  @override
  List<SnapPoint> snapPoints() {
    final out = <SnapPoint>[for (final p in pts) SnapPoint(p, SnapKind.end)];
    for (var i = 0; i < pts.length - 1; i++) {
      out.add(SnapPoint(midPoint(pts[i], pts[i + 1]), SnapKind.mid));
    }
    if (closed && pts.length > 2) {
      out.add(SnapPoint(midPoint(pts.last, pts.first), SnapKind.mid));
    }
    return out;
  }

  @override
  bool hitTest(Offset pt, double tol) {
    for (var i = 0; i < pts.length - 1; i++) {
      if (distToSeg(pt, pts[i], pts[i + 1]) <= tol) return true;
    }
    if (closed && pts.length > 2) {
      return distToSeg(pt, pts.last, pts.first) <= tol;
    }
    return false;
  }

  @override
  BBox bbox() {
    final bb = BBox();
    for (final p in pts) {
      bb.add(p);
    }
    return bb;
  }

  @override
  void mapPoints(Offset Function(Offset) fn) => pts = pts.map(fn).toList();

  @override
  Entity clone() => PolylineE(pts: List.of(pts), closed: closed, layer: layer)
    ..color = color
    ..width = width;

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'pts': [for (final p in pts) Entity.ptJson(p)],
        'closed': closed,
      };
}

// ---------------------------------------------------------------- Daire
class CircleE extends Entity {
  Offset center;
  double r;

  CircleE({required this.center, required this.r, required super.layer});

  @override
  String get type => 'circle';

  @override
  void paint(Canvas c, Paint p, double scale) => c.drawCircle(center, r, p);

  @override
  List<SnapPoint> snapPoints() => [
        SnapPoint(center, SnapKind.center),
        for (final a in const [0.0, math.pi / 2, math.pi, math.pi * 1.5])
          SnapPoint(polar(center, a, r), SnapKind.quad),
      ];

  @override
  bool hitTest(Offset pt, double tol) =>
      (dist(pt, center) - r).abs() <= tol;

  @override
  BBox bbox() => BBox()
    ..add(center - Offset(r, r))
    ..add(center + Offset(r, r));

  @override
  void mapPoints(Offset Function(Offset) fn) => center = fn(center);

  @override
  void scaleBy(Offset c, double k) {
    super.scaleBy(c, k);
    r *= k.abs();
  }

  @override
  Entity clone() => CircleE(center: center, r: r, layer: layer)
    ..color = color
    ..width = width;

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'c': Entity.ptJson(center),
        'r': r,
      };
}

// ------------------------------------------------------------------ Yay
class ArcE extends Entity {
  Offset center;
  double r, a1, a2; // radyan, a1'den a2'ye CCW

  ArcE({
    required this.center,
    required this.r,
    required this.a1,
    required this.a2,
    required super.layer,
  });

  @override
  String get type => 'arc';

  double get span {
    final s = normAngle(a2 - a1);
    return s == 0 ? tau : s;
  }

  @override
  void paint(Canvas c, Paint p, double scale) {
    // Örneklenmiş yol: dönüşüm/açı işaret karmaşasına karşı garantili doğru.
    final n = math.max(8, (span * r * scale / 4).clamp(8, 256).toInt());
    final path = Path();
    for (var i = 0; i <= n; i++) {
      final a = a1 + span * i / n;
      final pt = polar(center, a, r);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(path, p);
  }

  @override
  List<SnapPoint> snapPoints() => [
        SnapPoint(center, SnapKind.center),
        SnapPoint(polar(center, a1, r), SnapKind.end),
        SnapPoint(polar(center, a2, r), SnapKind.end),
        SnapPoint(polar(center, a1 + span / 2, r), SnapKind.mid),
      ];

  @override
  bool hitTest(Offset pt, double tol) {
    if ((dist(pt, center) - r).abs() > tol) return false;
    return angleInArc(
        math.atan2(pt.dy - center.dy, pt.dx - center.dx), a1, a2);
  }

  @override
  BBox bbox() {
    final bb = BBox()
      ..add(polar(center, a1, r))
      ..add(polar(center, a2, r));
    for (final a in const [0.0, math.pi / 2, math.pi, math.pi * 1.5]) {
      if (angleInArc(a, a1, a2)) bb.add(polar(center, a, r));
    }
    return bb;
  }

  @override
  void mapPoints(Offset Function(Offset) fn) => center = fn(center);

  @override
  void rotate(Offset c, double ang) {
    super.rotate(c, ang);
    a1 += ang;
    a2 += ang;
  }

  @override
  void scaleBy(Offset c, double k) {
    super.scaleBy(c, k);
    r *= k.abs();
  }

  @override
  void mirror(Offset a, Offset b) {
    super.mirror(a, b);
    final axis = angleOf(a, b);
    final na1 = 2 * axis - a2, na2 = 2 * axis - a1;
    a1 = na1;
    a2 = na2;
  }

  @override
  Entity clone() => ArcE(center: center, r: r, a1: a1, a2: a2, layer: layer)
    ..color = color
    ..width = width;

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'c': Entity.ptJson(center),
        'r': r,
        'a1': a1,
        'a2': a2,
      };
}

// ---------------------------------------------------------------- Elips
class EllipseE extends Entity {
  Offset center;
  double rx, ry, rot;

  EllipseE({
    required this.center,
    required this.rx,
    required this.ry,
    this.rot = 0,
    required super.layer,
  });

  @override
  String get type => 'ellipse';

  List<Offset> poly([int n = 96]) => [
        for (var i = 0; i < n; i++)
          rotatePt(
            center +
                Offset(math.cos(i / n * tau) * rx, math.sin(i / n * tau) * ry),
            center,
            rot,
          ),
      ];

  @override
  void paint(Canvas c, Paint p, double scale) {
    final pts = poly();
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final pt in pts.skip(1)) {
      path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    c.drawPath(path, p);
  }

  @override
  List<SnapPoint> snapPoints() => [
        SnapPoint(center, SnapKind.center),
        for (final d in [
          Offset(rx, 0),
          Offset(-rx, 0),
          Offset(0, ry),
          Offset(0, -ry)
        ])
          SnapPoint(rotatePt(center + d, center, rot), SnapKind.quad),
      ];

  @override
  bool hitTest(Offset pt, double tol) {
    final pts = poly(48);
    for (var i = 0; i < pts.length; i++) {
      if (distToSeg(pt, pts[i], pts[(i + 1) % pts.length]) <= tol) return true;
    }
    return false;
  }

  @override
  BBox bbox() {
    final bb = BBox();
    for (final p in poly(24)) {
      bb.add(p);
    }
    return bb;
  }

  @override
  void mapPoints(Offset Function(Offset) fn) => center = fn(center);

  @override
  void rotate(Offset c, double ang) {
    super.rotate(c, ang);
    rot += ang;
  }

  @override
  void scaleBy(Offset c, double k) {
    super.scaleBy(c, k);
    rx *= k.abs();
    ry *= k.abs();
  }

  @override
  void mirror(Offset a, Offset b) {
    super.mirror(a, b);
    rot = 2 * angleOf(a, b) - rot;
  }

  @override
  Entity clone() =>
      EllipseE(center: center, rx: rx, ry: ry, rot: rot, layer: layer)
        ..color = color
        ..width = width;

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'c': Entity.ptJson(center),
        'rx': rx,
        'ry': ry,
        'rot': rot,
      };
}

// ----------------------------------------------------------------- Yazı
class TextE extends Entity {
  Offset anchor;
  String text;
  double size;
  double rot;

  TextE({
    required this.anchor,
    required this.text,
    required this.size,
    this.rot = 0,
    required super.layer,
  });

  @override
  String get type => 'text';

  @override
  void paint(Canvas c, Paint p, double scale) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: p.color, fontSize: size),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    c.save();
    c.translate(anchor.dx, anchor.dy);
    c.scale(1, -1); // y-yukarı dünyada yazıyı düz çevir
    c.rotate(-rot);
    tp.paint(c, Offset(0, -tp.height));
    c.restore();
  }

  @override
  List<SnapPoint> snapPoints() => [SnapPoint(anchor, SnapKind.end)];

  @override
  bool hitTest(Offset pt, double tol) {
    final w = text.length * size * 0.6, h = size * 1.2;
    final lp = rotatePt(pt, anchor, -rot);
    return lp.dx >= anchor.dx - tol &&
        lp.dx <= anchor.dx + w + tol &&
        lp.dy >= anchor.dy - tol &&
        lp.dy <= anchor.dy + h + tol;
  }

  @override
  BBox bbox() => BBox()
    ..add(anchor)
    ..add(rotatePt(
        anchor + Offset(text.length * size * 0.6, size * 1.2), anchor, rot));

  @override
  void mapPoints(Offset Function(Offset) fn) => anchor = fn(anchor);

  @override
  void rotate(Offset c, double ang) {
    super.rotate(c, ang);
    rot += ang;
  }

  @override
  void scaleBy(Offset c, double k) {
    super.scaleBy(c, k);
    size *= k.abs();
  }

  @override
  Entity clone() =>
      TextE(anchor: anchor, text: text, size: size, rot: rot, layer: layer)
        ..color = color
        ..width = width;

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'p': Entity.ptJson(anchor),
        'text': text,
        'size': size,
        'rot': rot,
      };
}

// --------------------------------------------------------- Ölçülendirme
class DimE extends Entity {
  Offset p1, p2;
  double off; // ölçü çizgisinin imzalı dik ofseti

  DimE({required this.p1, required this.p2, required this.off, required super.layer});

  @override
  String get type => 'dim';

  DimGeom geom() {
    final ang = angleOf(p1, p2);
    final n = Offset(-math.sin(ang), math.cos(ang));
    final q1 = p1 + n * off, q2 = p2 + n * off;
    return DimGeom(p1, p2, q1, q2, midPoint(q1, q2), ang, dist(p1, p2));
  }

  String get label {
    final t = geom().len.toStringAsFixed(2);
    return t.endsWith('.00') ? t.substring(0, t.length - 3) : t;
  }

  @override
  void paint(Canvas c, Paint p, double scale) {
    final g = geom();
    final ah = 10 / scale; // ok boyu — ekranda sabit
    final gap = 3 / scale;

    // Uzatma çizgileri + ölçü çizgisi
    void ext(Offset from, Offset to) {
      final a = angleOf(from, to);
      c.drawLine(polar(from, a, gap), polar(to, a, 4 / scale), p);
    }

    ext(g.p1, g.q1);
    ext(g.p2, g.q2);
    c.drawLine(g.q1, g.q2, p);

    // Oklar
    final fill = Paint()
      ..color = p.color
      ..style = PaintingStyle.fill;
    void arrow(Offset tip, double dirAng) {
      final b1 = polar(tip, dirAng + 0.16, ah);
      final b2 = polar(tip, dirAng - 0.16, ah);
      c.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(b1.dx, b1.dy)
          ..lineTo(b2.dx, b2.dy)
          ..close(),
        fill,
      );
    }

    arrow(g.q1, g.ang);
    arrow(g.q2, g.ang + math.pi);

    // Ölçü metni — daima okunur yönde
    var ta = g.ang;
    if (ta > math.pi / 2 || ta < -math.pi / 2) ta += math.pi;
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(color: p.color, fontSize: 12 / scale),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    c.save();
    c.translate(g.mid.dx, g.mid.dy);
    c.scale(1, -1);
    c.rotate(-ta);
    tp.paint(c, Offset(-tp.width / 2, -tp.height - 2 / scale));
    c.restore();
  }

  @override
  List<SnapPoint> snapPoints() {
    final g = geom();
    return [
      SnapPoint(g.p1, SnapKind.end),
      SnapPoint(g.p2, SnapKind.end),
      SnapPoint(g.q1, SnapKind.end),
      SnapPoint(g.q2, SnapKind.end),
    ];
  }

  @override
  bool hitTest(Offset pt, double tol) {
    final g = geom();
    return distToSeg(pt, g.q1, g.q2) <= tol ||
        distToSeg(pt, g.p1, g.q1) <= tol ||
        distToSeg(pt, g.p2, g.q2) <= tol;
  }

  @override
  BBox bbox() {
    final g = geom();
    return BBox()
      ..add(g.p1)
      ..add(g.p2)
      ..add(g.q1)
      ..add(g.q2);
  }

  @override
  void mapPoints(Offset Function(Offset) fn) {
    p1 = fn(p1);
    p2 = fn(p2);
  }

  @override
  void scaleBy(Offset c, double k) {
    super.scaleBy(c, k);
    off *= k.abs();
  }

  @override
  void mirror(Offset a, Offset b) {
    super.mirror(a, b);
    off = -off;
  }

  @override
  Entity clone() => DimE(p1: p1, p2: p2, off: off, layer: layer)
    ..color = color
    ..width = width;

  @override
  Map<String, dynamic> toJson() => {
        ...baseJson(),
        'p1': Entity.ptJson(p1),
        'p2': Entity.ptJson(p2),
        'off': off,
      };
}
