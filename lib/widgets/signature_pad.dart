import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Canvas tanda tangan sederhana: menampung goresan sebagai daftar stroke
/// (tiap stroke = daftar titik), digambar ulang lewat CustomPainter.
/// Diekspos lewat `GlobalKey<SignaturePadState>` agar parent bisa memanggil
/// [SignaturePadState.exportAsPng] dan [SignaturePadState.clear] tanpa
/// state management tambahan.
class SignaturePad extends StatefulWidget {
  final void Function(bool hasSignature)? onChanged;

  const SignaturePad({super.key, this.onChanged});

  @override
  State<SignaturePad> createState() => SignaturePadState();
}

class SignaturePadState extends State<SignaturePad> {
  final List<List<Offset>> _strokes = [];
  final GlobalKey _repaintKey = GlobalKey();

  bool get isEmpty => _strokes.isEmpty;

  void clear() {
    setState(() => _strokes.clear());
    widget.onChanged?.call(false);
  }

  void _startStroke(Offset point) {
    setState(() => _strokes.add([point]));
    widget.onChanged?.call(true);
  }

  void _extendStroke(Offset point) {
    setState(() => _strokes.last.add(point));
  }

  /// Merender goresan menjadi PNG dan menyimpannya sebagai bytes; controller
  /// yang menuliskannya ke file di direktori dokumen aplikasi.
  Future<Uint8List?> exportAsPng() async {
    if (_strokes.isEmpty) return null;
    final boundary = _repaintKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: _repaintKey,
      child: Container(
        color: Colors.white,
        child: GestureDetector(
          onPanStart: (details) => _startStroke(details.localPosition),
          onPanUpdate: (details) => _extendStroke(details.localPosition),
          child: CustomPaint(
            painter: _SignaturePainter(_strokes),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;

  _SignaturePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      for (var i = 0; i < stroke.length - 1; i++) {
        canvas.drawLine(stroke[i], stroke[i + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
