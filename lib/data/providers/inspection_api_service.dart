import 'package:dio/dio.dart';

import '../models/vehicle_inspection_model.dart';

/// Mengirim hasil inspeksi ke backend leasing sebagai multipart/form-data:
/// field JSON (termasuk metadata GPS+waktu tiap foto) + file foto & tanda
/// tangan. Endpoint bersifat placeholder — sesuaikan dengan base URL nyata.
class InspectionApiService {
  final Dio _dio = Dio();
  final String _baseUrl = 'https://api.leasing.example.com';

  Future<void> submitInspection(VehicleInspection inspection) async {
    final formMap = <String, dynamic>{
      'id': inspection.id,
      'nomorPolisi': inspection.nomorPolisi,
      'kondisiEksterior': inspection.kondisiEksterior?.name,
      'kondisiMesin': inspection.kondisiMesin?.name,
      'kilometer': inspection.kilometer,
      'latitude': inspection.latitude,
      'longitude': inspection.longitude,
      'lokasiIsMocked': inspection.lokasiIsMocked,
      'alamat': inspection.alamat,
      'bisaDipindahkan': inspection.bisaDipindahkan,
      'alasanTidakBisaDipindahkan': inspection.alasanTidakBisaDipindahkan,
      'catatanTambahan': inspection.catatanTambahan,
      // Metadata GPS + timestamp + nama surveyor per foto dikirim sebagai
      // JSON string agar backend bisa mencocokkan tiap file dengan buktinya.
      'photoMetadata': {
        for (final entry in inspection.photos.entries)
          entry.key.name: entry.value.metadata.toJson(),
      },
    };

    final formData = FormData.fromMap(formMap);

    for (final entry in inspection.photos.entries) {
      formData.files.add(MapEntry(
        'photo_${entry.key.name}',
        await MultipartFile.fromFile(entry.value.localPath,
            filename: '${entry.key.name}.jpg'),
      ));
    }

    if (inspection.signaturePath != null) {
      formData.files.add(MapEntry(
        'signature',
        await MultipartFile.fromFile(inspection.signaturePath!,
            filename: 'signature.png'),
      ));
    }

    final response = await _dio.post(
      '$_baseUrl/vehicle-inspections',
      data: formData,
      options: Options(sendTimeout: const Duration(seconds: 30)),
    );

    if (response.statusCode == null ||
        response.statusCode! < 200 ||
        response.statusCode! >= 300) {
      throw Exception('Gagal mengirim inspeksi: HTTP ${response.statusCode}');
    }
  }
}
