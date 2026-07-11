import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/models/vehicle_inspection_model.dart';

/// Menyimpan draft form (data + path foto lokal) di Hive, sebuah key-value
/// store yang membaca/menulis lewat file binary kecil dan tidak menahan
/// seluruh dataset di RAM — cocok untuk perangkat 2 GB dibanding
/// SharedPreferences (yang memuat semuanya sekaligus ke memori sebagai XML)
/// atau menyimpan JSON mentah di satu file besar (harus di-parse utuh
/// setiap autosave, main-thread jank untuk data yang makin besar).
///
/// Foto sendiri TIDAK disimpan di Hive: hanya path filenya. File JPEG hasil
/// kompresi tetap berada di filesystem (lihat PhotoService), sehingga Hive
/// box hanya berisi teks/metadata berukuran kecil.
class InspectionStorageService {
  static const String _boxName = 'inspection_drafts';
  Box<String>? _box;

  Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox<String>(_boxName);
  }

  Box<String> get _requireBox {
    final box = _box;
    if (box == null) {
      throw StateError('InspectionStorageService belum di-init.');
    }
    return box;
  }

  /// Autosave: dipanggil dengan debounce dari controller setiap form
  /// berubah. Menulis satu key (id draft) sehingga cepat walau draft lain
  /// menumpuk di antrian offline.
  Future<void> saveDraft(VehicleInspection inspection) async {
    await _requireBox.put(inspection.id, jsonEncode(inspection.toJson()));
  }

  VehicleInspection? loadDraft(String id) {
    final raw = _requireBox.get(id);
    if (raw == null) return null;
    return VehicleInspection.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map));
  }

  List<VehicleInspection> loadAllPending() {
    return _requireBox.values
        .map((raw) =>
            VehicleInspection.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map)))
        .where((i) => i.syncStatus != SyncStatus.uploaded)
        .toList();
  }

  Future<void> deleteDraft(String id) async {
    await _requireBox.delete(id);
  }

  Stream<ConnectivityResult> get onConnectivityChanged =>
      Connectivity().onConnectivityChanged.map(
            (results) => results.firstWhere(
              (r) => r != ConnectivityResult.none,
              orElse: () => ConnectivityResult.none,
            ),
          );

  Future<bool> get isOnline async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }
}
