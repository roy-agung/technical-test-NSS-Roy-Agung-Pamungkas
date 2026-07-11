import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../data/models/vehicle_inspection_model.dart';
import '../data/providers/inspection_api_service.dart';
import '../services/inspection_storage_service.dart';
import '../services/location_service.dart';
import '../services/photo_service.dart';

class VehicleInspectionController extends GetxController {
  final InspectionStorageService _storage = InspectionStorageService();
  final LocationService _locationService = LocationService();
  final PhotoService _photoService = PhotoService();
  final InspectionApiService _apiService = InspectionApiService();

  final String surveyorName;

  VehicleInspectionController({required this.surveyorName});

  late final VehicleInspection inspection;

  final isLoadingLocation = false.obs;
  final isCapturingPhoto = false.obs;
  final isSubmitting = false.obs;
  final isSyncing = false.obs;

  final nomorPolisi = ''.obs;
  final kilometer = ''.obs;
  final alamat = ''.obs;
  final catatanTambahan = ''.obs;
  final alasanTidakBisaDipindahkan = ''.obs;
  final kondisiEksterior = Rxn<KondisiEksterior>();
  final kondisiMesin = Rxn<KondisiMesin>();
  final bisaDipindahkan = Rxn<bool>();
  final latitude = Rxn<double>();
  final longitude = Rxn<double>();
  final lokasiPeringatan = RxnString();
  final photos = <PhotoSlot, PhotoEvidence>{}.obs;
  final hasSignature = false.obs;
  String? signaturePath;

  Timer? _autosaveDebounce;
  StreamSubscription? _connectivitySub;

  static final RegExp platNomorRegex =
      RegExp(r'^[A-Z]{1,2}\s?\d{1,4}\s?[A-Z]{1,3}$');

  @override
  void onInit() {
    super.onInit();
    inspection = VehicleInspection(id: const Uuid().v4());
    _initStorageAndSync();
  }

  Future<void> _initStorageAndSync() async {
    await _storage.init();
    _connectivitySub = _storage.onConnectivityChanged.listen((result) {
      if (result.toString() != 'ConnectivityResult.none') {
        syncPendingDrafts();
      }
    });
  }

  /// Dipanggil dari onChanged tiap field. Menunda penulisan ke disk 800ms
  /// agar pengetikan cepat tidak memicu I/O berkali-kali per huruf — ini
  /// yang membuat autosave murah di perangkat RAM/CPU terbatas.
  void scheduleAutosave() {
    _autosaveDebounce?.cancel();
    _autosaveDebounce = Timer(const Duration(milliseconds: 800), _persistDraft);
  }

  Future<void> _persistDraft() async {
    inspection
      ..nomorPolisi = nomorPolisi.value
      ..kilometer = kilometer.value
      ..alamat = alamat.value
      ..catatanTambahan = catatanTambahan.value
      ..alasanTidakBisaDipindahkan = alasanTidakBisaDipindahkan.value
      ..kondisiEksterior = kondisiEksterior.value
      ..kondisiMesin = kondisiMesin.value
      ..bisaDipindahkan = bisaDipindahkan.value
      ..latitude = latitude.value
      ..longitude = longitude.value
      ..photos = Map.of(photos)
      ..signaturePath = signaturePath
      ..updatedAt = DateTime.now();
    await _storage.saveDraft(inspection);
  }

  Future<void> fetchCurrentLocation() async {
    isLoadingLocation.value = true;
    try {
      final result = await _locationService.getCurrentLocation();
      latitude.value = result.latitude;
      longitude.value = result.longitude;
      lokasiPeringatan.value = result.isSuspicious
          ? 'Lokasi mencurigakan: ${result.suspicionReason}'
          : null;
      scheduleAutosave();
    } catch (e) {
      Get.snackbar('Gagal mengambil lokasi', e.toString());
    } finally {
      isLoadingLocation.value = false;
    }
  }

  Future<void> capturePhoto(PhotoSlot slot) async {
    if (latitude.value == null || longitude.value == null) {
      Get.snackbar('Lokasi belum tersedia',
          'Ambil lokasi GPS terlebih dahulu sebelum memotret.');
      return;
    }
    isCapturingPhoto.value = true;
    try {
      final locationResult = LocationResult(
        latitude: latitude.value!,
        longitude: longitude.value!,
        accuracyMeters: 0,
        isMocked: false,
        isSuspicious: false,
      );
      final path = await _photoService.captureAndProcess(
        fileNamePrefix: slot.name,
        location: locationResult,
        surveyorName: surveyorName,
      );
      photos[slot] = PhotoEvidence(
        slot: slot,
        localPath: path,
        metadata: PhotoMetadata(
          latitude: latitude.value!,
          longitude: longitude.value!,
          accuracyMeters: 0,
          isMocked: false,
          capturedAt: DateTime.now(),
          surveyorName: surveyorName,
        ),
      );
      scheduleAutosave();
    } catch (e) {
      Get.snackbar('Gagal mengambil foto', e.toString());
    } finally {
      isCapturingPhoto.value = false;
    }
  }

  Future<void> saveSignature(Uint8List pngBytes) async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'inspeksi',
        'signature_${inspection.id}.png');
    await Directory(p.dirname(path)).create(recursive: true);
    await File(path).writeAsBytes(pngBytes);
    signaturePath = path;
    hasSignature.value = true;
    scheduleAutosave();
  }

  void clearSignature() {
    signaturePath = null;
    hasSignature.value = false;
    scheduleAutosave();
  }

  String? validatePlatNomor(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Nomor polisi wajib diisi';
    }
    if (!platNomorRegex.hasMatch(value.trim().toUpperCase())) {
      return 'Format tidak valid, contoh: B 1234 ABC';
    }
    return null;
  }

  String? validateKilometer(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Kilometer wajib diisi';
    }
    final km = int.tryParse(value.trim());
    if (km == null) {
      return 'Hanya angka yang diperbolehkan';
    }
    if (km <= 0) {
      return 'Kilometer tidak boleh 0 atau negatif';
    }
    return null;
  }

  String? validateAlasanTidakBisaDipindahkan(String? value) {
    if (bisaDipindahkan.value == false) {
      if (value == null || value.trim().length < 30) {
        return 'Alasan wajib diisi, minimal 30 karakter';
      }
    }
    return null;
  }

  /// Validasi non-field: kelengkapan foto & tanda tangan, dicek terpisah
  /// dari Form.validate() karena bukan TextFormField.
  String? validateMediaCompleteness() {
    final missingPhotos = PhotoSlot.values
        .where((slot) => !photos.containsKey(slot))
        .map((s) => s.label)
        .toList();
    if (missingPhotos.isNotEmpty) {
      return 'Foto berikut belum diambil: ${missingPhotos.join(', ')}';
    }
    if (!hasSignature.value) {
      return 'Tanda tangan surveyor wajib diisi sebelum submit';
    }
    return null;
  }

  Future<bool> submit() async {
    final mediaError = validateMediaCompleteness();
    if (mediaError != null) {
      Get.snackbar('Form belum lengkap', mediaError);
      return false;
    }

    isSubmitting.value = true;
    await _persistDraft();
    try {
      final online = await _storage.isOnline;
      if (!online) {
        inspection.syncStatus = SyncStatus.queued;
        await _storage.saveDraft(inspection);
        Get.snackbar('Tersimpan offline',
            'Tidak ada internet data akan otomatis terkirim saat online.');
        return true;
      }
      inspection.syncStatus = SyncStatus.uploading;
      await _storage.saveDraft(inspection);
      await _apiService.submitInspection(inspection);
      inspection.syncStatus = SyncStatus.uploaded;
      await _storage.saveDraft(inspection);
      Get.snackbar('Berhasil', 'Inspeksi kendaraan berhasil dikirim.');
      return true;
    } catch (e) {
      inspection.syncStatus = SyncStatus.queued;
      await _storage.saveDraft(inspection);
      Get.snackbar('Tersimpan sebagai antrian',
          'Gagal Mengirim sekarang, akan dicoba lagi otomatis: $e');
      return true;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// Dipanggil saat konektivitas kembali online: mengirim semua draft yang
  /// berstatus queued/failed satu per satu.
  Future<void> syncPendingDrafts() async {
    if (isSyncing.value) return;
    isSyncing.value = true;
    try {
      final pending = _storage.loadAllPending().where(
          (i) => i.syncStatus == SyncStatus.queued || i.syncStatus == SyncStatus.failed);
      for (final draft in pending) {
        try {
          draft.syncStatus = SyncStatus.uploading;
          await _storage.saveDraft(draft);
          await _apiService.submitInspection(draft);
          draft.syncStatus = SyncStatus.uploaded;
          await _storage.saveDraft(draft);
        } catch (_) {
          draft.syncStatus = SyncStatus.failed;
          await _storage.saveDraft(draft);
        }
      }
    } finally {
      isSyncing.value = false;
    }
  }

  @override
  void onClose() {
    _autosaveDebounce?.cancel();
    _connectivitySub?.cancel();
    super.onClose();
  }
}
