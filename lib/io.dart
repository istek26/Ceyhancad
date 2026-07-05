// CeyhanCAD — dosya işlemleri: kaydet/aç (.ceycad), DXF ve PNG dışa aktarma.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';

import 'dxf.dart';
import 'document.dart';
import 'editor_state.dart';
import 'painter.dart';

bool get _isDesktop =>
    Platform.isWindows || Platform.isMacOS || Platform.isLinux;

Future<String?> _saveBytes(
    String title, String fileName, Uint8List bytes, String ext) async {
  final path = await FilePicker.platform.saveFile(
    dialogTitle: title,
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: [ext],
    bytes: bytes,
  );
  if (path == null) return null;
  // Masaüstünde saveFile yalnızca yol döndürür — veriyi kendimiz yazarız.
  if (_isDesktop) {
    await File(path).writeAsBytes(bytes);
  }
  return path;
}

Future<void> saveDrawing(EditorState st) async {
  final bytes = Uint8List.fromList(utf8.encode(st.doc.toJsonString()));
  final path =
      await _saveBytes('Çizimi kaydet', 'cizim.ceycad', bytes, 'ceycad');
  if (path != null) st.toast('Kaydedildi: $path');
}

Future<void> openDrawing(EditorState st) async {
  final res = await FilePicker.platform.pickFiles(
    dialogTitle: 'Çizim aç',
    type: FileType.any,
    withData: true,
  );
  if (res == null || res.files.isEmpty) return;
  final f = res.files.first;
  final bytes = f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
  if (bytes == null) {
    st.toast('Dosya okunamadı');
    return;
  }
  try {
    final d = Doc.fromJsonString(utf8.decode(bytes));
    st.doc
      ..entities = d.entities
      ..layers = d.layers
      ..currentLayer = d.currentLayer;
    st.selection.clear();
    st.zoomFit();
    st.toast('Açıldı: ${f.name}');
  } catch (err) {
    st.toast('Dosya açılamadı — geçerli bir CeyhanCAD dosyası değil');
  }
}

Future<void> exportDxfFile(EditorState st) async {
  final bytes = Uint8List.fromList(utf8.encode(exportDxf(st.doc)));
  final path = await _saveBytes('DXF dışa aktar', 'cizim.dxf', bytes, 'dxf');
  if (path != null) st.toast('DXF aktarıldı: $path');
}

Future<void> exportPngFile(EditorState st) async {
  final img = await renderDocImage(st);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) return;
  final path = await _saveBytes(
      'PNG dışa aktar', 'cizim.png', data.buffer.asUint8List(), 'png');
  if (path != null) st.toast('PNG aktarıldı: $path');
}
