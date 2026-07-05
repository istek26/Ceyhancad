// CeyhanCAD — çizim belgesi: katmanlar, varlıklar, geri al/yinele.
import 'dart:convert';

import 'entities.dart';

class Layer {
  String name;
  int color; // ARGB
  bool visible;
  bool locked;

  Layer({
    required this.name,
    this.color = 0xFFE2E8F0,
    this.visible = true,
    this.locked = false,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'color': color,
        'visible': visible,
        'locked': locked,
      };

  static Layer fromJson(Map<String, dynamic> j) => Layer(
        name: j['name'] as String,
        color: j['color'] as int? ?? 0xFFE2E8F0,
        visible: j['visible'] != false,
        locked: j['locked'] == true,
      );
}

class Doc {
  List<Entity> entities = [];
  List<Layer> layers = [Layer(name: '0')];
  String currentLayer = '0';

  final List<String> _undo = [];
  final List<String> _redo = [];
  static const _maxUndo = 100;

  Layer layerOf(Entity e) => layers.firstWhere(
        (l) => l.name == e.layer,
        orElse: () => layers.first,
      );

  Layer get current => layers.firstWhere(
        (l) => l.name == currentLayer,
        orElse: () => layers.first,
      );

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Değişiklikten ÖNCE çağrılır — mevcut durumu geri alma yığınına koyar.
  void snapshot() {
    _undo.add(toJsonString());
    if (_undo.length > _maxUndo) _undo.removeAt(0);
    _redo.clear();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(toJsonString());
    _restore(_undo.removeLast());
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(toJsonString());
    _restore(_redo.removeLast());
  }

  void _restore(String json) {
    final d = Doc.fromJsonString(json);
    entities = d.entities;
    layers = d.layers;
    currentLayer = d.currentLayer;
  }

  void clear() {
    entities = [];
    layers = [Layer(name: '0')];
    currentLayer = '0';
    _undo.clear();
    _redo.clear();
  }

  String toJsonString() => jsonEncode({
        'app': 'CeyhanCAD',
        'version': 1,
        'currentLayer': currentLayer,
        'layers': [for (final l in layers) l.toJson()],
        'entities': [for (final e in entities) e.toJson()],
      });

  static Doc fromJsonString(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    final d = Doc();
    d.layers = [
      for (final l in (j['layers'] as List? ?? []))
        Layer.fromJson(l as Map<String, dynamic>)
    ];
    if (d.layers.isEmpty) d.layers = [Layer(name: '0')];
    d.entities = [
      for (final e in (j['entities'] as List? ?? []))
        Entity.fromJson(e as Map<String, dynamic>)
    ];
    d.currentLayer = j['currentLayer'] as String? ?? d.layers.first.name;
    if (!d.layers.any((l) => l.name == d.currentLayer)) {
      d.currentLayer = d.layers.first.name;
    }
    return d;
  }
}
