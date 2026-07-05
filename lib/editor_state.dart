// CeyhanCAD — editör durumu: araç durum makinesi, kenetlenme, seçim,
// görünüm (pan/zoom) ve komut satırı yorumlayıcısı.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'document.dart';
import 'entities.dart';
import 'geom.dart';

enum Tool {
  select,
  line,
  polyline,
  rect,
  circle,
  arc,
  ellipse,
  text,
  dim,
  move,
  copy,
  rotate,
  mirror,
  scaleTool,
  measure,
}

/// Araç başına adım adım istem metinleri.
const Map<Tool, List<String>> _prompts = {
  Tool.select: ['Nesne seçin (sürükleyerek pencere seçimi)'],
  Tool.line: ['İlk noktayı belirtin', 'Sonraki noktayı belirtin (Esc: bitir)'],
  Tool.polyline: ['İlk noktayı belirtin', 'Sonraki nokta (Enter: bitir, k: kapat)'],
  Tool.rect: ['İlk köşeyi belirtin', 'Karşı köşeyi belirtin'],
  Tool.circle: ['Merkezi belirtin', 'Yarıçapı belirtin (nokta ya da sayı)'],
  Tool.arc: ['Merkezi belirtin', 'Başlangıç noktasını belirtin', 'Bitiş açısını belirtin'],
  Tool.ellipse: ['Merkezi belirtin', 'Birinci eksen ucunu belirtin', 'İkinci yarı ekseni belirtin'],
  Tool.text: ['Yazı ekleme noktasını belirtin'],
  Tool.dim: ['Birinci ölçü noktası', 'İkinci ölçü noktası', 'Ölçü çizgisi konumu'],
  Tool.move: ['Taşınacak nesneyi seçin', 'Baz noktayı belirtin', 'Hedef noktayı belirtin'],
  Tool.copy: ['Kopyalanacak nesneyi seçin', 'Baz noktayı belirtin', 'Hedef noktayı belirtin'],
  Tool.rotate: ['Döndürülecek nesneyi seçin', 'Baz noktayı belirtin', 'Referans yönü belirtin', 'Yeni yönü belirtin (ya da açı girin)'],
  Tool.mirror: ['Aynalanacak nesneyi seçin', 'Ayna ekseninin ilk noktası', 'Ayna ekseninin ikinci noktası'],
  Tool.scaleTool: ['Ölçeklenecek nesneyi seçin', 'Baz noktayı belirtin', 'Referans uzunluğu belirtin', 'Yeni uzunluğu belirtin (ya da çarpan girin)'],
  Tool.measure: ['Birinci noktayı belirtin', 'İkinci noktayı belirtin'],
};

class EditorState extends ChangeNotifier {
  final Doc doc = Doc();

  // Görünüm
  Offset viewCenter = const Offset(0, 0);
  double scale = 2.0;
  Size canvasSize = const Size(800, 600);

  // Araç durumu
  Tool tool = Tool.select;
  final List<Offset> pts = [];
  final Set<Entity> selection = {};

  // Kenetlenme / modlar
  bool snapOn = true;
  bool gridSnap = false;
  bool ortho = false;
  bool showGrid = true;
  double gridSize = 10;

  // İmleç
  Offset? hoverWorld; // kenetlenme uygulanmış
  Offset? hoverRaw;
  SnapPoint? activeSnap;

  // Pencere seçimi
  Offset? marqueeStart;
  Offset? marqueeEnd;
  bool marqueeCrossing = false;

  // UI geri çağrıları
  Future<String?> Function(String title, {String initial})? textPrompt;
  void Function(String msg)? onToast;

  String hint = 'Nesne seçin (sürükleyerek pencere seçimi)';

  void toast(String msg) => onToast?.call(msg);

  // ------------------------------------------------------ Koordinatlar
  Offset worldToScreen(Offset w) => Offset(
        (w.dx - viewCenter.dx) * scale + canvasSize.width / 2,
        canvasSize.height / 2 - (w.dy - viewCenter.dy) * scale,
      );

  Offset screenToWorld(Offset s) => Offset(
        (s.dx - canvasSize.width / 2) / scale + viewCenter.dx,
        (canvasSize.height / 2 - s.dy) / scale + viewCenter.dy,
      );

  void zoomAt(Offset screenPos, double factor) {
    final before = screenToWorld(screenPos);
    scale = (scale * factor).clamp(1e-4, 1e5);
    final after = screenToWorld(screenPos);
    viewCenter += before - after;
    notifyListeners();
  }

  void panBy(Offset screenDelta) {
    viewCenter -= Offset(screenDelta.dx / scale, -screenDelta.dy / scale);
    notifyListeners();
  }

  void zoomFit() {
    if (doc.entities.isEmpty) {
      viewCenter = const Offset(0, 0);
      scale = 2;
      notifyListeners();
      return;
    }
    final bb = BBox();
    for (final e in doc.entities) {
      bb.merge(e.bbox());
    }
    if (bb.isEmpty) return;
    viewCenter = bb.center;
    final sx = canvasSize.width / math.max(bb.width, 1e-6);
    final sy = canvasSize.height / math.max(bb.height, 1e-6);
    scale = (math.min(sx, sy) * 0.85).clamp(1e-4, 1e5);
    notifyListeners();
  }

  // ------------------------------------------------------- Kenetlenme
  Offset _applySnaps(Offset raw) {
    activeSnap = null;
    if (snapOn) {
      final tolWorld = 12 / scale;
      SnapPoint? best;
      var bestD = tolWorld;
      for (final e in doc.entities) {
        final ly = doc.layerOf(e);
        if (!ly.visible) continue;
        for (final sp in e.snapPoints()) {
          final d = dist(sp.p, raw);
          if (d < bestD) {
            bestD = d;
            best = sp;
          }
        }
      }
      if (best != null) {
        activeSnap = best;
        return best.p;
      }
    }
    var p = raw;
    if (gridSnap && gridSize > 0) {
      p = Offset(
        (p.dx / gridSize).roundToDouble() * gridSize,
        (p.dy / gridSize).roundToDouble() * gridSize,
      );
    }
    if (ortho && pts.isNotEmpty && _toolUsesOrtho()) {
      final last = pts.last;
      p = (p.dx - last.dx).abs() >= (p.dy - last.dy).abs()
          ? Offset(p.dx, last.dy)
          : Offset(last.dx, p.dy);
    }
    return p;
  }

  bool _toolUsesOrtho() => const {
        Tool.line,
        Tool.polyline,
        Tool.rect,
        Tool.move,
        Tool.copy,
        Tool.dim,
        Tool.mirror,
      }.contains(tool);

  void updateHover(Offset screenPos) {
    hoverRaw = screenToWorld(screenPos);
    hoverWorld = _applySnaps(hoverRaw!);
    notifyListeners();
  }

  // ------------------------------------------------------------ Araçlar
  void setTool(Tool t) {
    tool = t;
    pts.clear();
    marqueeStart = marqueeEnd = null;
    _updateHint();
    notifyListeners();
  }

  void _updateHint() {
    final list = _prompts[tool]!;
    var step = pts.length;
    if (_isModifyTool() && selection.isNotEmpty) step += 1;
    hint = list[math.min(step, list.length - 1)];
  }

  bool _isModifyTool() => const {
        Tool.move,
        Tool.copy,
        Tool.rotate,
        Tool.mirror,
        Tool.scaleTool,
      }.contains(tool);

  double get pickTol => 8 / scale;

  Entity? _pick(Offset p) {
    for (final e in doc.entities.reversed) {
      final ly = doc.layerOf(e);
      if (!ly.visible || ly.locked) continue;
      if (e.hitTest(p, pickTol)) return e;
    }
    return null;
  }

  /// Ekrandan tıklama — kenetlenme uygulanır ve araca yönlendirilir.
  Future<void> clickScreen(Offset screenPos, {bool shift = false}) async {
    final p = _applySnaps(screenToWorld(screenPos));
    await clickWorld(p, rawWorld: screenToWorld(screenPos), shift: shift);
  }

  /// Dünya koordinatında bir nokta girildi (tıklama ya da komut satırı).
  Future<void> clickWorld(Offset p, {Offset? rawWorld, bool shift = false}) async {
    final raw = rawWorld ?? p;
    switch (tool) {
      case Tool.select:
        final hit = _pick(raw);
        if (hit == null) {
          if (!shift) selection.clear();
        } else {
          if (shift && selection.contains(hit)) {
            selection.remove(hit);
          } else {
            if (!shift) selection.clear();
            selection.add(hit);
          }
        }
        break;

      case Tool.line:
        pts.add(p);
        if (pts.length == 2) {
          doc.snapshot();
          doc.entities.add(LineE(p1: pts[0], p2: pts[1], layer: doc.currentLayer));
          final last = pts[1];
          pts
            ..clear()
            ..add(last); // zincirleme çizim
        }
        break;

      case Tool.polyline:
        pts.add(p);
        break;

      case Tool.rect:
        pts.add(p);
        if (pts.length == 2) {
          final a = pts[0], b = pts[1];
          doc.snapshot();
          doc.entities.add(PolylineE(
            pts: [a, Offset(b.dx, a.dy), b, Offset(a.dx, b.dy)],
            closed: true,
            layer: doc.currentLayer,
          ));
          pts.clear();
        }
        break;

      case Tool.circle:
        pts.add(p);
        if (pts.length == 2) {
          final r = dist(pts[0], pts[1]);
          if (r > 1e-9) {
            doc.snapshot();
            doc.entities
                .add(CircleE(center: pts[0], r: r, layer: doc.currentLayer));
          }
          pts.clear();
        }
        break;

      case Tool.arc:
        pts.add(p);
        if (pts.length == 3) {
          final c = pts[0];
          final r = dist(c, pts[1]);
          if (r > 1e-9) {
            doc.snapshot();
            doc.entities.add(ArcE(
              center: c,
              r: r,
              a1: angleOf(c, pts[1]),
              a2: angleOf(c, pts[2]),
              layer: doc.currentLayer,
            ));
          }
          pts.clear();
        }
        break;

      case Tool.ellipse:
        pts.add(p);
        if (pts.length == 3) {
          final c = pts[0];
          final rx = dist(c, pts[1]);
          final rot = angleOf(c, pts[1]);
          final ry = signedPerpDist(pts[2], c, pts[1]).abs();
          if (rx > 1e-9 && ry > 1e-9) {
            doc.snapshot();
            doc.entities.add(EllipseE(
              center: c,
              rx: rx,
              ry: ry,
              rot: rot,
              layer: doc.currentLayer,
            ));
          }
          pts.clear();
        }
        break;

      case Tool.text:
        final txt = await textPrompt?.call('Yazı içeriği');
        if (txt != null && txt.trim().isNotEmpty) {
          doc.snapshot();
          doc.entities.add(TextE(
            anchor: p,
            text: txt.trim(),
            size: (14 / scale).clamp(0.1, 1e6),
            layer: doc.currentLayer,
          ));
        }
        break;

      case Tool.dim:
        pts.add(p);
        if (pts.length == 3) {
          final off = signedPerpDist(pts[2], pts[0], pts[1]);
          if (dist(pts[0], pts[1]) > 1e-9) {
            doc.snapshot();
            doc.entities.add(DimE(
              p1: pts[0],
              p2: pts[1],
              off: off,
              layer: doc.currentLayer,
            ));
          }
          pts.clear();
        }
        break;

      case Tool.move:
      case Tool.copy:
        if (selection.isEmpty) {
          final hit = _pick(raw);
          if (hit != null) selection.add(hit);
          break;
        }
        pts.add(p);
        if (pts.length == 2) {
          final d = pts[1] - pts[0];
          doc.snapshot();
          if (tool == Tool.copy) {
            final clones = [for (final e in selection) e.clone()];
            for (final c in clones) {
              c.translate(d);
            }
            doc.entities.addAll(clones);
            toast('${clones.length} nesne kopyalandı');
          } else {
            for (final e in selection) {
              e.translate(d);
            }
          }
          pts.clear();
        }
        break;

      case Tool.rotate:
        if (selection.isEmpty) {
          final hit = _pick(raw);
          if (hit != null) selection.add(hit);
          break;
        }
        pts.add(p);
        if (pts.length == 3) {
          final ang = angleOf(pts[0], pts[2]) - angleOf(pts[0], pts[1]);
          _applyRotate(ang);
        }
        break;

      case Tool.mirror:
        if (selection.isEmpty) {
          final hit = _pick(raw);
          if (hit != null) selection.add(hit);
          break;
        }
        pts.add(p);
        if (pts.length == 2) {
          doc.snapshot();
          final clones = [for (final e in selection) e.clone()];
          for (final c in clones) {
            c.mirror(pts[0], pts[1]);
          }
          doc.entities.addAll(clones);
          toast('${clones.length} nesne aynalandı');
          pts.clear();
        }
        break;

      case Tool.scaleTool:
        if (selection.isEmpty) {
          final hit = _pick(raw);
          if (hit != null) selection.add(hit);
          break;
        }
        pts.add(p);
        if (pts.length == 3) {
          final ref = dist(pts[0], pts[1]);
          final k = ref > 1e-9 ? dist(pts[0], pts[2]) / ref : 1.0;
          _applyScale(k);
        }
        break;

      case Tool.measure:
        pts.add(p);
        if (pts.length == 2) {
          final d = dist(pts[0], pts[1]);
          final a = deg(angleOf(pts[0], pts[1]));
          final dx = pts[1].dx - pts[0].dx, dy = pts[1].dy - pts[0].dy;
          toast(
              'Mesafe: ${d.toStringAsFixed(2)}   ΔX: ${dx.toStringAsFixed(2)}   ΔY: ${dy.toStringAsFixed(2)}   Açı: ${a.toStringAsFixed(1)}°');
          pts.clear();
        }
        break;
    }
    _updateHint();
    notifyListeners();
  }

  void _applyRotate(double ang) {
    doc.snapshot();
    for (final e in selection) {
      e.rotate(pts[0], ang);
    }
    toast('Döndürüldü: ${deg(ang).toStringAsFixed(1)}°');
    pts.clear();
    _updateHint();
    notifyListeners();
  }

  void _applyScale(double k) {
    if (k <= 1e-9) return;
    doc.snapshot();
    for (final e in selection) {
      e.scaleBy(pts[0], k);
    }
    toast('Ölçeklendi: ×${k.toStringAsFixed(3)}');
    pts.clear();
    _updateHint();
    notifyListeners();
  }

  /// Enter / sağ tık — devam eden işlemi bitirir.
  void finish() {
    if (tool == Tool.polyline && pts.length >= 2) {
      doc.snapshot();
      doc.entities.add(
          PolylineE(pts: List.of(pts), closed: false, layer: doc.currentLayer));
    }
    pts.clear();
    _updateHint();
    notifyListeners();
  }

  /// Çoklu çizgiyi kapatarak bitirir.
  void closePolyline() {
    if (tool == Tool.polyline && pts.length >= 3) {
      doc.snapshot();
      doc.entities.add(
          PolylineE(pts: List.of(pts), closed: true, layer: doc.currentLayer));
    }
    pts.clear();
    _updateHint();
    notifyListeners();
  }

  void cancel() {
    if (pts.isNotEmpty) {
      pts.clear();
    } else if (tool != Tool.select) {
      tool = Tool.select;
    } else {
      selection.clear();
    }
    marqueeStart = marqueeEnd = null;
    _updateHint();
    notifyListeners();
  }

  void deleteSelection() {
    if (selection.isEmpty) {
      toast('Silinecek nesne seçili değil');
      return;
    }
    doc.snapshot();
    doc.entities.removeWhere(selection.contains);
    toast('${selection.length} nesne silindi');
    selection.clear();
    notifyListeners();
  }

  void selectAll() {
    selection
      ..clear()
      ..addAll(doc.entities.where((e) => doc.layerOf(e).visible));
    notifyListeners();
  }

  void undo() {
    selection.clear();
    doc.undo();
    notifyListeners();
  }

  void redo() {
    selection.clear();
    doc.redo();
    notifyListeners();
  }

  // -------------------------------------------------- Pencere seçimi
  void marqueeBegin(Offset screenPos) {
    marqueeStart = screenToWorld(screenPos);
    marqueeEnd = marqueeStart;
    notifyListeners();
  }

  void marqueeUpdate(Offset screenPos) {
    if (marqueeStart == null) return;
    marqueeEnd = screenToWorld(screenPos);
    marqueeCrossing = marqueeEnd!.dx < marqueeStart!.dx;
    notifyListeners();
  }

  void marqueeFinish({bool shift = false}) {
    if (marqueeStart == null || marqueeEnd == null) return;
    final a = marqueeStart!, b = marqueeEnd!;
    final bb = BBox()
      ..add(a)
      ..add(b);
    if (!shift) selection.clear();
    for (final e in doc.entities) {
      final ly = doc.layerOf(e);
      if (!ly.visible || ly.locked) continue;
      final eb = e.bbox();
      final inside = eb.minx >= bb.minx &&
          eb.maxx <= bb.maxx &&
          eb.miny >= bb.miny &&
          eb.maxy <= bb.maxy;
      final crosses = !(eb.maxx < bb.minx ||
          eb.minx > bb.maxx ||
          eb.maxy < bb.miny ||
          eb.miny > bb.maxy);
      if (marqueeCrossing ? crosses : inside) selection.add(e);
    }
    marqueeStart = marqueeEnd = null;
    notifyListeners();
  }

  // ------------------------------------------------------ Komut satırı
  static const Map<String, Tool> _aliases = {
    's': Tool.select, 'seç': Tool.select, 'select': Tool.select,
    'l': Tool.line, 'line': Tool.line, 'çizgi': Tool.line, 'cizgi': Tool.line,
    'p': Tool.polyline, 'pl': Tool.polyline, 'pline': Tool.polyline,
    'çoklu': Tool.polyline,
    'r': Tool.rect, 'rect': Tool.rect, 'dikdörtgen': Tool.rect,
    'dikdortgen': Tool.rect, 'kutu': Tool.rect,
    'c': Tool.circle, 'circle': Tool.circle, 'daire': Tool.circle,
    'a': Tool.arc, 'arc': Tool.arc, 'yay': Tool.arc,
    'e': Tool.ellipse, 'ellipse': Tool.ellipse, 'elips': Tool.ellipse,
    't': Tool.text, 'text': Tool.text, 'yazı': Tool.text, 'yazi': Tool.text,
    'd': Tool.dim, 'dim': Tool.dim, 'ölçü': Tool.dim, 'olcu': Tool.dim,
    'm': Tool.move, 'move': Tool.move, 'taşı': Tool.move, 'tasi': Tool.move,
    'k': Tool.copy, 'co': Tool.copy, 'copy': Tool.copy, 'kopyala': Tool.copy,
    'o': Tool.rotate, 'rotate': Tool.rotate, 'döndür': Tool.rotate,
    'dondur': Tool.rotate,
    'y': Tool.mirror, 'mirror': Tool.mirror, 'aynala': Tool.mirror,
    'b': Tool.scaleTool, 'scale': Tool.scaleTool, 'ölçek': Tool.scaleTool,
    'olcek': Tool.scaleTool,
    'u': Tool.measure, 'measure': Tool.measure, 'mesafe': Tool.measure,
  };

  /// Komut satırı girişini yorumlar. Tanınırsa true döner.
  Future<bool> command(String input) async {
    final s = input.trim().toLowerCase();
    if (s.isEmpty) {
      finish();
      return true;
    }

    // Araç adı
    final t = _aliases[s];
    if (t != null) {
      setTool(t);
      return true;
    }

    // Eylem komutları
    switch (s) {
      case 'undo':
      case 'geri':
        undo();
        return true;
      case 'redo':
      case 'yinele':
        redo();
        return true;
      case 'sil':
      case 'del':
      case 'erase':
        deleteSelection();
        return true;
      case 'z':
      case 'zoom':
      case 'sığdır':
      case 'sigdir':
        zoomFit();
        return true;
      case 'grid':
      case 'ızgara':
        gridSnap = !gridSnap;
        notifyListeners();
        return true;
      case 'snap':
      case 'kenet':
        snapOn = !snapOn;
        notifyListeners();
        return true;
      case 'orto':
      case 'ortho':
        ortho = !ortho;
        notifyListeners();
        return true;
      case 'kapat':
        closePolyline();
        return true;
      case 'hepsi':
      case 'all':
        selectAll();
        return true;
    }

    // Nokta girişi: "x,y" mutlak — "@dx,dy" göreli — "@r<açı" kutupsal
    final ptAbs = RegExp(r'^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$');
    final ptRel = RegExp(r'^@(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$');
    final ptPol = RegExp(r'^@(-?\d+(?:\.\d+)?)\s*<\s*(-?\d+(?:\.\d+)?)$');

    var m = ptAbs.firstMatch(s);
    if (m != null) {
      await clickWorld(Offset(double.parse(m[1]!), double.parse(m[2]!)));
      return true;
    }
    m = ptRel.firstMatch(s);
    if (m != null && pts.isNotEmpty) {
      await clickWorld(
          pts.last + Offset(double.parse(m[1]!), double.parse(m[2]!)));
      return true;
    }
    m = ptPol.firstMatch(s);
    if (m != null && pts.isNotEmpty) {
      await clickWorld(
          polar(pts.last, rad(double.parse(m[2]!)), double.parse(m[1]!)));
      return true;
    }

    // Bağlama duyarlı sayı girişi
    final n = double.tryParse(s);
    if (n != null) {
      if (tool == Tool.circle && pts.length == 1 && n > 0) {
        doc.snapshot();
        doc.entities
            .add(CircleE(center: pts[0], r: n, layer: doc.currentLayer));
        pts.clear();
        _updateHint();
        notifyListeners();
        return true;
      }
      if (tool == Tool.rotate && selection.isNotEmpty && pts.isNotEmpty) {
        pts.removeRange(1, pts.length);
        _applyRotate(rad(n));
        return true;
      }
      if (tool == Tool.scaleTool && selection.isNotEmpty && pts.isNotEmpty && n > 0) {
        pts.removeRange(1, pts.length);
        _applyScale(n);
        return true;
      }
    }

    toast('Anlaşılmadı: $input');
    return false;
  }

  // ------------------------------------------------------- Katmanlar
  void addLayer() {
    var i = 1;
    while (doc.layers.any((l) => l.name == 'Katman $i')) {
      i++;
    }
    doc.snapshot();
    const palette = [0xFFEF4444, 0xFF22C55E, 0xFF38BDF8, 0xFFF59E0B, 0xFFA855F7];
    doc.layers.add(Layer(
      name: 'Katman $i',
      color: palette[(doc.layers.length - 1) % palette.length],
    ));
    doc.currentLayer = 'Katman $i';
    notifyListeners();
  }

  void removeLayer(Layer l) {
    if (doc.layers.length <= 1) {
      toast('Son katman silinemez');
      return;
    }
    doc.snapshot();
    final target = doc.layers.firstWhere((x) => x != l).name;
    for (final e in doc.entities.where((e) => e.layer == l.name)) {
      e.layer = target;
    }
    doc.layers.remove(l);
    if (doc.currentLayer == l.name) doc.currentLayer = target;
    notifyListeners();
  }

  void newDrawing() {
    doc.clear();
    selection.clear();
    pts.clear();
    viewCenter = const Offset(0, 0);
    scale = 2;
    setTool(Tool.select);
  }

  void poke() => notifyListeners();
}
