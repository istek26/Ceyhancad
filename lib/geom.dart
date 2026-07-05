// CeyhanCAD — geometri yardımcıları
// Dünya koordinat sistemi y-yukarı (CAD standardı), açılar radyan ve saat
// yönünün tersine (CCW) pozitiftir.
import 'dart:math' as math;
import 'dart:ui';

const double tau = math.pi * 2;

double deg(double rad) => rad * 180 / math.pi;
double rad(double d) => d * math.pi / 180;

/// Açıyı [0, 2π) aralığına indirger.
double normAngle(double a) {
  a = a % tau;
  return a < 0 ? a + tau : a;
}

/// a1'den a2'ye CCW giden yay t açısını kapsıyor mu?
bool angleInArc(double t, double a1, double a2) {
  t = normAngle(t - a1);
  var span = normAngle(a2 - a1);
  if (span == 0) span = tau;
  return t <= span + 1e-9;
}

double dist(Offset a, Offset b) => (b - a).distance;

Offset midPoint(Offset a, Offset b) => (a + b) / 2;

double angleOf(Offset from, Offset to) =>
    math.atan2(to.dy - from.dy, to.dx - from.dx);

Offset polar(Offset c, double ang, double r) =>
    c + Offset(math.cos(ang) * r, math.sin(ang) * r);

/// p noktasının [a, b] doğru parçasına uzaklığı.
double distToSeg(Offset p, Offset a, Offset b) {
  final d = b - a;
  final l2 = d.dx * d.dx + d.dy * d.dy;
  if (l2 == 0) return dist(p, a);
  var t = ((p.dx - a.dx) * d.dx + (p.dy - a.dy) * d.dy) / l2;
  t = t.clamp(0.0, 1.0);
  return dist(p, a + d * t);
}

Offset rotatePt(Offset p, Offset c, double ang) {
  final s = math.sin(ang), co = math.cos(ang);
  final dx = p.dx - c.dx, dy = p.dy - c.dy;
  return Offset(c.dx + dx * co - dy * s, c.dy + dx * s + dy * co);
}

/// p noktasını (a, b) doğrusuna göre aynalar.
Offset mirrorPt(Offset p, Offset a, Offset b) {
  final d = b - a;
  final l2 = d.dx * d.dx + d.dy * d.dy;
  if (l2 == 0) return p;
  final t = ((p.dx - a.dx) * d.dx + (p.dy - a.dy) * d.dy) / l2;
  final proj = a + d * t;
  return proj * 2 - p;
}

Offset scalePt(Offset p, Offset c, double k) => c + (p - c) * k;

/// p3'ün p1→p2 doğrusuna imzalı dik uzaklığı (sol taraf pozitif).
double signedPerpDist(Offset p3, Offset p1, Offset p2) {
  final ang = angleOf(p1, p2);
  final n = Offset(-math.sin(ang), math.cos(ang));
  return (p3.dx - p1.dx) * n.dx + (p3.dy - p1.dy) * n.dy;
}

/// Boş/birleştirilebilir sınır kutusu.
class BBox {
  double minx = double.infinity, miny = double.infinity;
  double maxx = double.negativeInfinity, maxy = double.negativeInfinity;

  bool get isEmpty => minx > maxx;

  void add(Offset p) {
    if (p.dx < minx) minx = p.dx;
    if (p.dy < miny) miny = p.dy;
    if (p.dx > maxx) maxx = p.dx;
    if (p.dy > maxy) maxy = p.dy;
  }

  void merge(BBox o) {
    if (o.isEmpty) return;
    add(Offset(o.minx, o.miny));
    add(Offset(o.maxx, o.maxy));
  }

  double get width => maxx - minx;
  double get height => maxy - miny;
  Offset get center => Offset((minx + maxx) / 2, (miny + maxy) / 2);
}
