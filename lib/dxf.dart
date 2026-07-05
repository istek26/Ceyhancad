// CeyhanCAD — DXF (AutoCAD R12 / AC1009) dışa aktarma.
// R12 seçilme nedeni: hemen her CAD yazılımı tarafından okunabilmesi.
import 'entities.dart';
import 'document.dart';
import 'geom.dart';

/// Katman rengini en yakın standart AutoCAD (ACI) rengine eşler.
int aciColor(int argb) {
  const std = <int, int>{
    1: 0xEF4444, // kırmızı
    2: 0xF59E0B, // sarı
    3: 0x22C55E, // yeşil
    4: 0x38BDF8, // camgöbeği
    5: 0x3B82F6, // mavi
    6: 0xA855F7, // magenta/mor
    7: 0xE2E8F0, // beyaz
    8: 0x7D8DB0, // gri
  };
  final r = argb >> 16 & 255, g = argb >> 8 & 255, b = argb & 255;
  var best = 7;
  var bd = 1 << 30;
  std.forEach((code, c) {
    final cr = c >> 16 & 255, cg = c >> 8 & 255, cb = c & 255;
    final d = (r - cr) * (r - cr) + (g - cg) * (g - cg) + (b - cb) * (b - cb);
    if (d < bd) {
      bd = d;
      best = code;
    }
  });
  return best;
}

String exportDxf(Doc doc) {
  final out = StringBuffer();
  void w(int code, Object val) {
    out.write('$code\r\n$val\r\n');
  }

  String num(double n) {
    final r = (n * 1e6).round() / 1e6;
    return r == r.truncateToDouble() ? r.toInt().toString() : r.toString();
  }

  // Başlık
  w(0, 'SECTION');
  w(2, 'HEADER');
  w(9, r'$ACADVER');
  w(1, 'AC1009');
  w(0, 'ENDSEC');

  // Katman tablosu
  w(0, 'SECTION');
  w(2, 'TABLES');
  w(0, 'TABLE');
  w(2, 'LAYER');
  w(70, doc.layers.length);
  for (final ly in doc.layers) {
    w(0, 'LAYER');
    w(2, ly.name);
    w(70, 0);
    w(62, aciColor(ly.color));
    w(6, 'CONTINUOUS');
  }
  w(0, 'ENDTAB');
  w(0, 'ENDSEC');

  // Varlıklar
  w(0, 'SECTION');
  w(2, 'ENTITIES');

  void line(double x1, double y1, double x2, double y2, String layer) {
    w(0, 'LINE');
    w(8, layer);
    w(10, num(x1));
    w(20, num(y1));
    w(30, 0);
    w(11, num(x2));
    w(21, num(y2));
    w(31, 0);
  }

  void poly(List<dynamic> pts, bool closed, String layer) {
    w(0, 'POLYLINE');
    w(8, layer);
    w(66, 1);
    w(70, closed ? 1 : 0);
    for (final p in pts) {
      w(0, 'VERTEX');
      w(8, layer);
      w(10, num(p.dx));
      w(20, num(p.dy));
      w(30, 0);
    }
    w(0, 'SEQEND');
  }

  void text(double x, double y, double h, String s, double rotDeg, String layer) {
    w(0, 'TEXT');
    w(8, layer);
    w(10, num(x));
    w(20, num(y));
    w(30, 0);
    w(40, num(h));
    w(1, s);
    w(50, num(rotDeg));
  }

  for (final e in doc.entities) {
    final ly = e.layer;
    switch (e) {
      case LineE l:
        line(l.p1.dx, l.p1.dy, l.p2.dx, l.p2.dy, ly);
      case PolylineE p:
        poly(p.pts, p.closed, ly);
      case CircleE c:
        w(0, 'CIRCLE');
        w(8, ly);
        w(10, num(c.center.dx));
        w(20, num(c.center.dy));
        w(30, 0);
        w(40, num(c.r));
      case ArcE a:
        w(0, 'ARC');
        w(8, ly);
        w(10, num(a.center.dx));
        w(20, num(a.center.dy));
        w(30, 0);
        w(40, num(a.r));
        w(50, num(deg(normAngle(a.a1))));
        w(51, num(deg(normAngle(a.a2))));
      case EllipseE el:
        poly(el.poly(72), true, ly);
      case TextE t:
        text(t.anchor.dx, t.anchor.dy, t.size, t.text, deg(t.rot), ly);
      case DimE d:
        // R12 uyumluluğu için ölçüyü çizgi + yazı olarak aktar
        final g = d.geom();
        line(g.p1.dx, g.p1.dy, g.q1.dx, g.q1.dy, ly);
        line(g.p2.dx, g.p2.dy, g.q2.dx, g.q2.dy, ly);
        line(g.q1.dx, g.q1.dy, g.q2.dx, g.q2.dy, ly);
        text(g.mid.dx, g.mid.dy, 3, d.label, deg(g.ang), ly);
    }
  }

  w(0, 'ENDSEC');
  w(0, 'EOF');
  return out.toString();
}
