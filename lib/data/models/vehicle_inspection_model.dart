enum KondisiEksterior { baik, lecetRingan, rusak, sangatRusak }

enum KondisiMesin { hidupNormal, hidupTidakNormal, mati }

extension KondisiEksteriorLabel on KondisiEksterior {
  String get label => switch (this) {
        KondisiEksterior.baik => 'Baik',
        KondisiEksterior.lecetRingan => 'Lecet Ringan',
        KondisiEksterior.rusak => 'Rusak',
        KondisiEksterior.sangatRusak => 'Sangat Rusak',
      };
}

extension KondisiMesinLabel on KondisiMesin {
  String get label => switch (this) {
        KondisiMesin.hidupNormal => 'Hidup Normal',
        KondisiMesin.hidupTidakNormal => 'Hidup Tidak Normal',
        KondisiMesin.mati => 'Mati',
      };
}

enum PhotoSlot { depan, belakang, kiri, kanan, speedometer }

extension PhotoSlotLabel on PhotoSlot {
  String get label => switch (this) {
        PhotoSlot.depan => 'Depan',
        PhotoSlot.belakang => 'Belakang',
        PhotoSlot.kiri => 'Kiri',
        PhotoSlot.kanan => 'Kanan',
        PhotoSlot.speedometer => 'Speedometer',
      };
}

/// Metadata GPS + waktu yang diambil pada saat rana kamera ditekan.
/// Disimpan terpisah dari file foto agar tetap bisa diaudit walau
/// watermark di gambar terkompresi ulang.
class PhotoMetadata {
  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final bool isMocked;
  final DateTime capturedAt;
  final String surveyorName;

  const PhotoMetadata({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.isMocked,
    required this.capturedAt,
    required this.surveyorName,
  });

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'accuracyMeters': accuracyMeters,
        'isMocked': isMocked,
        'capturedAt': capturedAt.toIso8601String(),
        'surveyorName': surveyorName,
      };

  factory PhotoMetadata.fromJson(Map<String, dynamic> json) => PhotoMetadata(
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        accuracyMeters: (json['accuracyMeters'] as num).toDouble(),
        isMocked: json['isMocked'] as bool,
        capturedAt: DateTime.parse(json['capturedAt'] as String),
        surveyorName: json['surveyorName'] as String,
      );
}

class PhotoEvidence {
  final PhotoSlot slot;
  final String localPath;
  final PhotoMetadata metadata;

  const PhotoEvidence({
    required this.slot,
    required this.localPath,
    required this.metadata,
  });

  Map<String, dynamic> toJson() => {
        'slot': slot.name,
        'localPath': localPath,
        'metadata': metadata.toJson(),
      };

  factory PhotoEvidence.fromJson(Map<String, dynamic> json) => PhotoEvidence(
        slot: PhotoSlot.values.byName(json['slot'] as String),
        localPath: json['localPath'] as String,
        metadata: PhotoMetadata.fromJson(
            Map<String, dynamic>.from(json['metadata'] as Map)),
      );
}

/// Status pengiriman draft ke server, dipakai oleh antrian offline.
enum SyncStatus { draft, queued, uploading, uploaded, failed }

class VehicleInspection {
  final String id;
  String nomorPolisi;
  Map<PhotoSlot, PhotoEvidence> photos;
  KondisiEksterior? kondisiEksterior;
  KondisiMesin? kondisiMesin;
  String kilometer;
  double? latitude;
  double? longitude;
  bool? lokasiIsMocked;
  String alamat;
  bool? bisaDipindahkan;
  String alasanTidakBisaDipindahkan;
  String catatanTambahan;
  String? signaturePath;
  SyncStatus syncStatus;
  DateTime updatedAt;

  VehicleInspection({
    required this.id,
    this.nomorPolisi = '',
    Map<PhotoSlot, PhotoEvidence>? photos,
    this.kondisiEksterior,
    this.kondisiMesin,
    this.kilometer = '',
    this.latitude,
    this.longitude,
    this.lokasiIsMocked,
    this.alamat = '',
    this.bisaDipindahkan,
    this.alasanTidakBisaDipindahkan = '',
    this.catatanTambahan = '',
    this.signaturePath,
    this.syncStatus = SyncStatus.draft,
    DateTime? updatedAt,
  })  : photos = photos ?? {},
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'nomorPolisi': nomorPolisi,
        'photos': photos.map((k, v) => MapEntry(k.name, v.toJson())),
        'kondisiEksterior': kondisiEksterior?.name,
        'kondisiMesin': kondisiMesin?.name,
        'kilometer': kilometer,
        'latitude': latitude,
        'longitude': longitude,
        'lokasiIsMocked': lokasiIsMocked,
        'alamat': alamat,
        'bisaDipindahkan': bisaDipindahkan,
        'alasanTidakBisaDipindahkan': alasanTidakBisaDipindahkan,
        'catatanTambahan': catatanTambahan,
        'signaturePath': signaturePath,
        'syncStatus': syncStatus.name,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory VehicleInspection.fromJson(Map<String, dynamic> json) {
    final photosJson =
        Map<String, dynamic>.from(json['photos'] as Map? ?? {});
    return VehicleInspection(
      id: json['id'] as String,
      nomorPolisi: json['nomorPolisi'] as String? ?? '',
      photos: photosJson.map((k, v) => MapEntry(
          PhotoSlot.values.byName(k),
          PhotoEvidence.fromJson(Map<String, dynamic>.from(v as Map)))),
      kondisiEksterior: json['kondisiEksterior'] != null
          ? KondisiEksterior.values.byName(json['kondisiEksterior'] as String)
          : null,
      kondisiMesin: json['kondisiMesin'] != null
          ? KondisiMesin.values.byName(json['kondisiMesin'] as String)
          : null,
      kilometer: json['kilometer'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      lokasiIsMocked: json['lokasiIsMocked'] as bool?,
      alamat: json['alamat'] as String? ?? '',
      bisaDipindahkan: json['bisaDipindahkan'] as bool?,
      alasanTidakBisaDipindahkan:
          json['alasanTidakBisaDipindahkan'] as String? ?? '',
      catatanTambahan: json['catatanTambahan'] as String? ?? '',
      signaturePath: json['signaturePath'] as String?,
      syncStatus: json['syncStatus'] != null
          ? SyncStatus.values.byName(json['syncStatus'] as String)
          : SyncStatus.draft,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : DateTime.now(),
    );
  }

  bool get semuaFotoLengkap =>
      PhotoSlot.values.every((slot) => photos.containsKey(slot));
}
