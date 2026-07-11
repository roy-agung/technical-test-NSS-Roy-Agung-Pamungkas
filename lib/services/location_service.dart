import 'package:geolocator/geolocator.dart';

class LocationResult {
  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final bool isMocked;
  final bool isSuspicious;
  final String? suspicionReason;

  const LocationResult({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.isMocked,
    required this.isSuspicious,
    this.suspicionReason,
  });
}

class LocationServiceException implements Exception {
  final String message;
  LocationServiceException(this.message);
  @override
  String toString() => message;
}

/// Ambang batas akurasi GPS: di atas ini lokasi dianggap terlalu kasar
/// untuk dipakai sebagai bukti kunjungan lapangan.
const double _kMaxAcceptableAccuracyMeters = 50;

class LocationService {
  Position? _lastPosition;

  Future<LocationResult> getCurrentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw LocationServiceException('Aktifkan GPS terlebih dahulu.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw LocationServiceException('Izin lokasi ditolak.');
      }
    }
    if (permission == LocationPermission.deniedForever) {
      throw LocationServiceException(
          'Izin lokasi ditolak permanen. Aktifkan lewat pengaturan aplikasi.');
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );

    final reasons = <String>[];

    // `isMocked` dipetakan oleh geolocator dari flag mock-provider Android
    // (ACCESS_MOCK_LOCATION) / lokasi hasil simulasi di iOS.
    if (position.isMocked) {
      reasons.add('Perangkat menandai lokasi ini sebagai mock/simulasi');
    }

    if (position.accuracy > _kMaxAcceptableAccuracyMeters) {
      reasons.add(
          'Akurasi GPS terlalu rendah (${position.accuracy.toStringAsFixed(0)} m)');
    }

    // Deteksi lompatan posisi tidak wajar dibanding pembacaan sebelumnya
    // dalam sesi yang sama (mis. surveyor "teleport" antar kota dalam detik).
    if (_lastPosition != null) {
      final distance = Geolocator.distanceBetween(
        _lastPosition!.latitude,
        _lastPosition!.longitude,
        position.latitude,
        position.longitude,
      );
      final seconds = position.timestamp
          .difference(_lastPosition!.timestamp)
          .inSeconds
          .abs()
          .clamp(1, 999999);
      final speedKmh = (distance / seconds) * 3.6;
      if (speedKmh > 200) {
        reasons.add(
            'Perpindahan lokasi tidak wajar (~${speedKmh.toStringAsFixed(0)} km/jam)');
      }
    }

    _lastPosition = position;

    return LocationResult(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyMeters: position.accuracy,
      isMocked: position.isMocked,
      isSuspicious: reasons.isNotEmpty,
      suspicionReason: reasons.isEmpty ? null : reasons.join('; '),
    );
  }
}
