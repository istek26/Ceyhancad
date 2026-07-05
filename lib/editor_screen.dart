// CeyhanCAD — ana editör ekranı: araç paleti, kanvas, katman/özellik
// panelleri, komut satırı ve durum çubuğu. Dokunmatik (tek parmak çizim,
// iki parmak pan/zoom) ve fare (tekerlek zoom, orta tuş pan) desteklenir.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'document.dart';
import 'editor_state.dart';
import 'entities.dart';
import 'io.dart' as io;
import 'painter.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final EditorState st = EditorState();
  final TextEditingController cmdCtrl = TextEditingController();
  final FocusNode cmdFocus = FocusNode();
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  String? _toastMsg;

  // İşaretçi durumu
  final Map<int, Offset> _pointers = {};
  Offset? _downPos;
  Offset? _lastPos;
  int _downButtons = 0;
  bool _dragging = false;
  bool _panMode = false;
  double? _pinchDist;
  Offset? _pinchCenter;

  @override
  void initState() {
    super.initState();
    st.onToast = _showToast;
    st.textPrompt = _promptText;
    st.addListener(_onState);
  }

  void _onState() => setState(() {});

  @override
  void dispose() {
    st.removeListener(_onState);
    cmdCtrl.dispose();
    cmdFocus.dispose();
    super.dispose();
  }

  void _showToast(String msg) {
    setState(() => _toastMsg = msg);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _toastMsg == msg) setState(() => _toastMsg = null);
    });
  }

  Future<String?> _promptText(String title, {String initial = ''}) async {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('Tamam')),
        ],
      ),
    );
  }

  bool get _shift => HardwareKeyboard.instance.isShiftPressed;

  // ------------------------------------------------------ İşaretçiler
  void _pointerDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 2) {
      // Pinç başlat — tek parmak modlarını iptal et
      _dragging = false;
      st.marqueeStart = st.marqueeEnd = null;
      final ps = _pointers.values.toList();
      _pinchDist = (ps[0] - ps[1]).distance;
      _pinchCenter = (ps[0] + ps[1]) / 2;
    } else if (_pointers.length == 1) {
      _downPos = e.localPosition;
      _lastPos = e.localPosition;
      _downButtons = e.buttons;
      _dragging = false;
      _panMode = false;
    }
  }

  void _pointerMove(PointerMoveEvent e) {
    _pointers[e.pointer] = e.localPosition;

    if (_pointers.length >= 2) {
      final ps = _pointers.values.toList();
      final nd = (ps[0] - ps[1]).distance;
      final nc = (ps[0] + ps[1]) / 2;
      if (_pinchDist != null && _pinchDist! > 1) {
        st.zoomAt(nc, nd / _pinchDist!);
      }
      if (_pinchCenter != null) st.panBy(nc - _pinchCenter!);
      _pinchDist = nd;
      _pinchCenter = nc;
      return;
    }

    final pos = e.localPosition;
    if (!_dragging && _downPos != null &&
        (pos - _downPos!).distance > 8) {
      _dragging = true;
      // Orta tuş ya da çizim araçları: pan; seçim aracında sol tuş: pencere
      _panMode = (_downButtons & kMiddleMouseButton) != 0 ||
          st.tool != Tool.select;
      if (!_panMode) st.marqueeBegin(_downPos!);
    }
    if (_dragging) {
      if (_panMode) {
        st.panBy(pos - _lastPos!);
      } else {
        st.marqueeUpdate(pos);
      }
    }
    _lastPos = pos;
    st.updateHover(pos);
  }

  void _pointerUp(PointerUpEvent e) {
    final wasPinch = _pointers.length >= 2;
    _pointers.remove(e.pointer);
    if (wasPinch) {
      _pinchDist = null;
      _pinchCenter = null;
      _downPos = null;
      return;
    }
    if (_dragging) {
      if (!_panMode) st.marqueeFinish(shift: _shift);
    } else if (_downPos != null) {
      if ((_downButtons & kSecondaryMouseButton) != 0) {
        st.finish(); // sağ tık = Enter
      } else {
        st.clickScreen(_downPos!, shift: _shift);
      }
    }
    _downPos = null;
    _dragging = false;
  }

  void _pointerSignal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      final factor = e.scrollDelta.dy > 0 ? 1 / 1.15 : 1.15;
      st.zoomAt(e.localPosition, factor);
    }
  }

  // ------------------------------------------------------- Kısayollar
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final ctrl = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final k = e.logicalKey;

    if (k == LogicalKeyboardKey.escape) {
      st.cancel();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.enter) {
      st.finish();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.delete || k == LogicalKeyboardKey.backspace) {
      st.deleteSelection();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.keyZ) {
      st.undo();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.keyY) {
      st.redo();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.keyA) {
      st.selectAll();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.keyS) {
      io.saveDrawing(st);
      return KeyEventResult.handled;
    }
    // Tek harf araç kısayolları
    const keys = {
      'S': Tool.select, 'L': Tool.line, 'P': Tool.polyline, 'R': Tool.rect,
      'C': Tool.circle, 'A': Tool.arc, 'E': Tool.ellipse, 'T': Tool.text,
      'D': Tool.dim, 'M': Tool.move, 'K': Tool.copy, 'O': Tool.rotate,
      'Y': Tool.mirror, 'B': Tool.scaleTool, 'U': Tool.measure,
    };
    final ch = e.character?.toUpperCase();
    if (!ctrl && ch != null && keys.containsKey(ch)) {
      st.setTool(keys[ch]!);
      return KeyEventResult.handled;
    }
    if (ch == 'Z' && !ctrl) {
      st.zoomFit();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // -------------------------------------------------------------- UI
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width > 900;
    return Scaffold(
      key: scaffoldKey,
      endDrawer: wide ? null : Drawer(child: SafeArea(child: _sidebar())),
      body: SafeArea(
        child: Column(
          children: [
            _topBar(wide),
            Expanded(
              child: Row(
                children: [
                  _toolPalette(),
                  Expanded(child: _canvas()),
                  if (wide) SizedBox(width: 230, child: _sidebar()),
                ],
              ),
            ),
            _cmdLine(),
            _statusBar(),
          ],
        ),
      ),
    );
  }

  Widget _topBar(bool wide) {
    return Container(
      height: 44,
      color: const Color(0xFF111A2E),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          const Icon(Icons.architecture, color: Color(0xFF38BDF8), size: 22),
          const SizedBox(width: 6),
          if (wide)
            RichText(
              text: const TextSpan(
                style: TextStyle(fontSize: 15, color: Color(0xFFDBE4F5)),
                children: [
                  TextSpan(text: 'Ceyhan'),
                  TextSpan(
                      text: 'CAD',
                      style: TextStyle(
                          color: Color(0xFF38BDF8),
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _barBtn(Icons.note_add_outlined, 'Yeni', () async {
                    final ok = await _confirm('Yeni çizim',
                        'Kaydedilmemiş değişiklikler kaybolacak. Devam edilsin mi?');
                    if (ok) st.newDrawing();
                  }),
                  _barBtn(Icons.folder_open_outlined, 'Aç',
                      () => io.openDrawing(st)),
                  _barBtn(Icons.save_outlined, 'Kaydet',
                      () => io.saveDrawing(st)),
                  _barBtn(Icons.upload_file_outlined, 'DXF',
                      () => io.exportDxfFile(st)),
                  _barBtn(Icons.image_outlined, 'PNG',
                      () => io.exportPngFile(st)),
                  const SizedBox(width: 6),
                  _barBtn(Icons.undo, 'Geri al',
                      st.doc.canUndo ? st.undo : null),
                  _barBtn(Icons.redo, 'Yinele',
                      st.doc.canRedo ? st.redo : null),
                  _barBtn(Icons.fit_screen_outlined, 'Sığdır', st.zoomFit),
                ],
              ),
            ),
          ),
          Text('%${(st.scale * 100).round()}',
              style: const TextStyle(color: Color(0xFF7D8DB0), fontSize: 12)),
          if (!wide)
            IconButton(
              icon: const Icon(Icons.layers_outlined, size: 20),
              tooltip: 'Katmanlar ve özellikler',
              onPressed: () => scaffoldKey.currentState?.openEndDrawer(),
            ),
        ],
      ),
    );
  }

  Widget _barBtn(IconData icon, String tip, VoidCallback? onTap) {
    return IconButton(
      icon: Icon(icon, size: 20),
      tooltip: tip,
      onPressed: onTap,
      color: const Color(0xFFDBE4F5),
      disabledColor: const Color(0xFF3A4664),
      visualDensity: VisualDensity.compact,
    );
  }

  Future<bool> _confirm(String title, String msg) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(msg),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Evet')),
        ],
      ),
    );
    return r == true;
  }

  // ------------------------------------------------------ Araç paleti
  static const _tools = [
    (Tool.select, Icons.near_me_outlined, 'Seç (S)'),
    (Tool.line, Icons.show_chart, 'Çizgi (L)'),
    (Tool.polyline, Icons.timeline, 'Çoklu çizgi (P)'),
    (Tool.rect, Icons.crop_square, 'Dikdörtgen (R)'),
    (Tool.circle, Icons.circle_outlined, 'Daire (C)'),
    (Tool.arc, Icons.architecture_outlined, 'Yay (A)'),
    (Tool.ellipse, Icons.egg_outlined, 'Elips (E)'),
    (Tool.text, Icons.text_fields, 'Yazı (T)'),
    (Tool.dim, Icons.straighten_outlined, 'Ölçü (D)'),
    (Tool.move, Icons.open_with, 'Taşı (M)'),
    (Tool.copy, Icons.copy_outlined, 'Kopyala (K)'),
    (Tool.rotate, Icons.rotate_right, 'Döndür (O)'),
    (Tool.mirror, Icons.flip, 'Aynala (Y)'),
    (Tool.scaleTool, Icons.aspect_ratio, 'Ölçekle (B)'),
    (Tool.measure, Icons.square_foot_outlined, 'Mesafe ölç (U)'),
  ];

  Widget _toolPalette() {
    return Container(
      width: 46,
      color: const Color(0xFF111A2E),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: [
                for (final (tool, icon, tip) in _tools)
                  _toolBtn(tool, icon, tip),
                const Divider(height: 12, color: Color(0xFF24304D)),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  tooltip: 'Seçileni sil (Del)',
                  color: const Color(0xFF7D8DB0),
                  onPressed: st.deleteSelection,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolBtn(Tool tool, IconData icon, String tip) {
    final active = st.tool == tool;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      child: Material(
        color: active
            ? const Color(0xFF38BDF8).withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: Tooltip(
          message: tip,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => st.setTool(tool),
            child: SizedBox(
              height: 36,
              child: Icon(icon,
                  size: 20,
                  color: active
                      ? const Color(0xFF38BDF8)
                      : const Color(0xFF7D8DB0)),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Kanvas
  Widget _canvas() {
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Listener(
        onPointerDown: _pointerDown,
        onPointerMove: _pointerMove,
        onPointerUp: _pointerUp,
        onPointerHover: (e) => st.updateHover(e.localPosition),
        onPointerSignal: _pointerSignal,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          children: [
            Positioned.fill(
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                child: CustomPaint(
                  painter: CadPainter(st),
                  isComplex: true,
                ),
              ),
            ),
            // İstem çipi
            Positioned(
              top: 8,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xEE111A2E),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0xFF24304D)),
                  ),
                  child: Text(
                    st.selection.isNotEmpty
                        ? '${st.hint}  •  ${st.selection.length} nesne seçili'
                        : st.hint,
                    style: const TextStyle(
                        color: Color(0xFF38BDF8), fontSize: 12.5),
                  ),
                ),
              ),
            ),
            if (_toastMsg != null)
              Positioned(
                bottom: 12,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xEE0E7490),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(_toastMsg!,
                        style: const TextStyle(
                            color: Color(0xFFECFEFF), fontSize: 13)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Panel
  Widget _sidebar() {
    return Container(
      color: const Color(0xFF111A2E),
      child: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('KATMANLAR',
                  style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      color: Color(0xFF7D8DB0))),
              IconButton(
                icon: const Icon(Icons.add, size: 18),
                tooltip: 'Yeni katman',
                onPressed: st.addLayer,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          for (final l in st.doc.layers) _layerRow(l),
          const Divider(color: Color(0xFF24304D), height: 24),
          const Text('ÖZELLİKLER',
              style: TextStyle(
                  fontSize: 11, letterSpacing: 1, color: Color(0xFF7D8DB0))),
          const SizedBox(height: 8),
          _propsPanel(),
        ],
      ),
    );
  }

  Widget _layerRow(Layer l) {
    final current = st.doc.currentLayer == l.name;
    return Material(
      color: current
          ? const Color(0xFF38BDF8).withValues(alpha: 0.1)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () {
          st.doc.currentLayer = l.name;
          st.poke();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => _pickLayerColor(l),
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Color(l.color),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(l.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13)),
              ),
              _miniIcon(
                l.visible ? Icons.visibility : Icons.visibility_off,
                l.visible ? const Color(0xFF38BDF8) : const Color(0xFF3A4664),
                () {
                  l.visible = !l.visible;
                  st.poke();
                },
              ),
              _miniIcon(
                l.locked ? Icons.lock : Icons.lock_open,
                l.locked ? const Color(0xFFFBBF24) : const Color(0xFF3A4664),
                () {
                  l.locked = !l.locked;
                  st.poke();
                },
              ),
              _miniIcon(Icons.close, const Color(0xFF3A4664),
                  () => st.removeLayer(l)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniIcon(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, size: 15, color: color),
      ),
    );
  }

  static const _palette = [
    0xFFE2E8F0, 0xFFEF4444, 0xFFF59E0B, 0xFF22C55E,
    0xFF38BDF8, 0xFF3B82F6, 0xFFA855F7, 0xFFEC4899,
  ];

  Future<void> _pickLayerColor(Layer l) async {
    final c = await _pickColor(l.color);
    if (c != null) {
      l.color = c;
      st.poke();
    }
  }

  Future<int?> _pickColor(int current) {
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renk seç'),
        content: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in _palette)
              InkWell(
                onTap: () => Navigator.pop(ctx, c),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Color(c),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: c == current ? Colors.white : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _propsPanel() {
    if (st.selection.isEmpty) {
      return const Text('Seçim yok',
          style: TextStyle(color: Color(0xFF7D8DB0), fontSize: 12));
    }
    final sel = st.selection;
    final first = sel.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${sel.length} nesne seçili',
            style: const TextStyle(color: Color(0xFF7D8DB0), fontSize: 12)),
        const SizedBox(height: 8),
        _propRow(
          'Katman',
          DropdownButton<String>(
            value: st.doc.layers.any((l) => l.name == first.layer)
                ? first.layer
                : st.doc.layers.first.name,
            isExpanded: true,
            isDense: true,
            items: [
              for (final l in st.doc.layers)
                DropdownMenuItem(value: l.name, child: Text(l.name)),
            ],
            onChanged: (v) {
              if (v == null) return;
              st.doc.snapshot();
              for (final e in sel) {
                e.layer = v;
              }
              st.poke();
            },
          ),
        ),
        _propRow(
          'Renk',
          OutlinedButton.icon(
            icon: Container(
              width: 12,
              height: 12,
              color: Color(first.color ?? st.doc.layerOf(first).color),
            ),
            label: Text(first.color == null ? 'Katman' : 'Özel',
                style: const TextStyle(fontSize: 12)),
            onPressed: () async {
              final c = await _pickColor(
                  first.color ?? st.doc.layerOf(first).color);
              if (c != null) {
                st.doc.snapshot();
                for (final e in sel) {
                  e.color = c;
                }
                st.poke();
              }
            },
          ),
        ),
        _propRow(
          'Kalınlık',
          DropdownButton<double>(
            value: const [1.0, 2.0, 3.0, 4.0].contains(first.width)
                ? first.width
                : 1.0,
            isExpanded: true,
            isDense: true,
            items: const [
              DropdownMenuItem(value: 1.0, child: Text('1 px')),
              DropdownMenuItem(value: 2.0, child: Text('2 px')),
              DropdownMenuItem(value: 3.0, child: Text('3 px')),
              DropdownMenuItem(value: 4.0, child: Text('4 px')),
            ],
            onChanged: (v) {
              if (v == null) return;
              st.doc.snapshot();
              for (final e in sel) {
                e.width = v;
              }
              st.poke();
            },
          ),
        ),
        if (sel.length == 1 && first is TextE)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.edit, size: 15),
              label: const Text('Yazıyı düzenle'),
              onPressed: () async {
                final t = await _promptText('Yazıyı düzenle',
                    initial: first.text);
                if (t != null && t.trim().isNotEmpty) {
                  st.doc.snapshot();
                  first.text = t.trim();
                  st.poke();
                }
              },
            ),
          ),
      ],
    );
  }

  Widget _propRow(String label, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            child: Text(label,
                style:
                    const TextStyle(color: Color(0xFF7D8DB0), fontSize: 12)),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  // ------------------------------------------------- Komut + durum
  Widget _cmdLine() {
    return Container(
      color: const Color(0xFF111A2E),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        children: [
          const Text('Komut:',
              style: TextStyle(
                  color: Color(0xFF38BDF8), fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 32,
              child: TextField(
                controller: cmdCtrl,
                focusNode: cmdFocus,
                style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  hintText: 'komut ya da koordinat — örn: line, daire, 100,50, @40<30',
                  hintStyle:
                      TextStyle(color: Color(0xFF3A4664), fontSize: 12),
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (v) async {
                  await st.command(v);
                  cmdCtrl.clear();
                  cmdFocus.requestFocus();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBar() {
    final h = st.hoverWorld;
    return Container(
      color: const Color(0xFF111A2E),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: Text(
              h == null
                  ? '—'
                  : '${h.dx.toStringAsFixed(2)}, ${h.dy.toStringAsFixed(2)}',
              style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: Color(0xFFDBE4F5)),
            ),
          ),
          const Spacer(),
          _statToggle('SNAP', st.snapOn, () {
            st.snapOn = !st.snapOn;
            st.poke();
          }),
          _statToggle('GRID', st.gridSnap, () {
            st.gridSnap = !st.gridSnap;
            st.poke();
          }),
          _statToggle('ORTO', st.ortho, () {
            st.ortho = !st.ortho;
            st.poke();
          }),
          _statToggle('IZGARA', st.showGrid, () {
            st.showGrid = !st.showGrid;
            st.poke();
          }),
        ],
      ),
    );
  }

  Widget _statToggle(String label, bool on, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
                color: on ? const Color(0xFF0E7490) : const Color(0xFF24304D)),
            color: on
                ? const Color(0xFF38BDF8).withValues(alpha: 0.08)
                : Colors.transparent,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 0.5,
              color: on ? const Color(0xFF38BDF8) : const Color(0xFF7D8DB0),
            ),
          ),
        ),
      ),
    );
  }
}
