import 'dart:io';
import 'dart:isolate';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'location_service.dart';

/// Parameter yang dikirim ke isolate terpisah supaya decode/resize/watermark
/// resolusi tinggi tidak memblokir UI thread dan tidak menahan bitmap besar
/// di heap utama lebih lama dari perlunya (penting di perangkat RAM 2 GB).
class _WatermarkJob {
  final String sourcePath;
  final String targetPath;
  final List<String> watermarkLines;
  final SendPort sendPort;

  _WatermarkJob(
      this.sourcePath, this.targetPath, this.watermarkLines, this.sendPort);
}

/// Batas resolusi & kualitas encode. 1600px sisi terpanjang sudah lebih dari
/// cukup untuk bukti visual kondisi kendaraan, tapi menurunkan ukuran file
/// (dan pemakaian RAM saat decode) secara drastis dibanding foto asli 12MP+.
const int _kMaxDimension = 1600;
const int _kJpegQuality = 78;

class PhotoService {
  final ImagePicker _picker = ImagePicker();

  /// Mengambil foto HANYA dari kamera (tidak ada opsi galeri), lalu
  /// membubuhkan watermark GPS + waktu dan mengompresnya sebelum disimpan
  /// ke direktori dokumen aplikasi.
  Future<String> captureAndProcess({
    required String fileNamePrefix,
    required LocationResult location,
    required String surveyorName,
  }) async {
    // maxWidth/maxHeight di sini membuat OS men-downsample gambar SEBELUM
    // dikembalikan ke Dart, sehingga aplikasi tidak pernah harus men-decode
    // bitmap resolusi sensor penuh ke memori.
    final XFile? shot = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: _kMaxDimension.toDouble(),
      maxHeight: _kMaxDimension.toDouble(),
      imageQuality: 85,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (shot == null) {
      throw Exception('Pengambilan foto dibatalkan.');
    }

    final dir = await getApplicationDocumentsDirectory();
    final targetPath = p.join(dir.path, 'inspeksi',
        '${fileNamePrefix}_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await Directory(p.dirname(targetPath)).create(recursive: true);

    final timestamp = DateTime.now();
    final watermarkLines = [
      'Lat: ${location.latitude.toStringAsFixed(6)}, Lng: ${location.longitude.toStringAsFixed(6)}',
      '${timestamp.toIso8601String()}  ${location.isMocked ? "(GPS DICURIGAI)" : ""}',
      'Surveyor: $surveyorName',
    ];

    await _processInIsolate(shot.path, targetPath, watermarkLines);

    // Sumber asli dari image_picker tidak lagi diperlukan setelah versi
    // watermark tersimpan; hapus untuk menghemat storage.
    final original = File(shot.path);
    if (await original.exists()) {
      try {
        await original.delete();
      } catch (_) {
        // non-fatal, cache OS akan membersihkannya sendiri
      }
    }

    return targetPath;
  }

  Future<void> _processInIsolate(
      String sourcePath, String targetPath, List<String> lines) async {
    final receivePort = ReceivePort();
    await Isolate.spawn(
      _watermarkAndCompressEntryPoint,
      _WatermarkJob(sourcePath, targetPath, lines, receivePort.sendPort),
    );
    final result = await receivePort.first;
    if (result is String && result != 'ok') {
      throw Exception('Gagal memproses foto: $result');
    }
  }
}

/// Entry point isolate: decode -> resize (jaga-jaga jika sumber masih besar)
/// -> gambar watermark -> encode ulang sebagai JPEG kualitas rendah.
/// Semua langkah dilakukan di isolate agar heap-nya dibuang seutuhnya oleh
/// GC begitu isolate selesai, tanpa menyisakan jejak di heap isolate utama.
void _watermarkAndCompressEntryPoint(_WatermarkJob job) {
  try {
    final bytes = File(job.sourcePath).readAsBytesSync();
    img.Image? image = img.decodeImage(bytes);
    if (image == null) {
      job.sendPort.send('decode gagal');
      return;
    }

    if (image.width > _kMaxDimension || image.height > _kMaxDimension) {
      image = img.copyResize(
        image,
        width: image.width >= image.height ? _kMaxDimension : null,
        height: image.height > image.width ? _kMaxDimension : null,
      );
    }

    // Pita semi-transparan di bawah gambar agar teks watermark tetap
    // terbaca di atas foto apa pun warnanya.
    final bandHeight = (image.height * 0.16).round();
    img.fillRect(
      image,
      x1: 0,
      y1: image.height - bandHeight,
      x2: image.width,
      y2: image.height,
      color: img.ColorRgba8(0, 0, 0, 130),
    );

    var y = image.height - bandHeight + 6;
    for (final line in job.watermarkLines) {
      img.drawString(
        image,
        line,
        font: img.arial14,
        x: 8,
        y: y,
        color: img.ColorRgb8(255, 255, 255),
      );
      y += 16;
    }

    final compressed = img.encodeJpg(image, quality: _kJpegQuality);
    File(job.targetPath).writeAsBytesSync(compressed);
    job.sendPort.send('ok');
  } catch (e) {
    job.sendPort.send(e.toString());
  }
}
