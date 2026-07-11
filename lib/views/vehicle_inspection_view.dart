import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/vehicle_inspection_controller.dart';
import '../data/models/vehicle_inspection_model.dart';
import '../widgets/signature_pad.dart';

class VehicleInspectionView extends StatefulWidget {
  final String surveyorName;

  const VehicleInspectionView({super.key, required this.surveyorName});

  @override
  State<VehicleInspectionView> createState() => _VehicleInspectionViewState();
}

class _VehicleInspectionViewState extends State<VehicleInspectionView> {
  final _formKey = GlobalKey<FormState>();
  final _signatureKey = GlobalKey<SignaturePadState>();
  late final VehicleInspectionController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
        VehicleInspectionController(surveyorName: widget.surveyorName));
  }

  @override
  void dispose() {
    Get.delete<VehicleInspectionController>();
    super.dispose();
  }

  Future<void> _onExportSignature() async {
    final bytes = await _signatureKey.currentState?.exportAsPng();
    if (bytes != null) {
      await controller.saveSignature(bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Form Inspeksi Kendaraan'),
        backgroundColor: Colors.blueAccent,
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionTitle('Identitas Kendaraan'),
            TextFormField(
              decoration: const InputDecoration(
                labelText: 'Nomor Polisi',
                hintText: 'Contoh: B 1234 ABC',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.characters,
              validator: controller.validatePlatNomor,
              onChanged: (v) {
                controller.nomorPolisi.value = v;
                controller.scheduleAutosave();
              },
            ),
            const SizedBox(height: 24),
            _sectionTitle('Foto Kendaraan (4 sisi)'),
            _photoGrid(),
            const SizedBox(height: 12),
            _photoTile(PhotoSlot.speedometer),
            const SizedBox(height: 24),
            _sectionTitle('Kondisi Kendaraan'),
            Obx(() => DropdownButtonFormField<KondisiEksterior>(
                  decoration: const InputDecoration(
                    labelText: 'Kondisi Eksterior',
                    border: OutlineInputBorder(),
                  ),
                  value: controller.kondisiEksterior.value,
                  items: KondisiEksterior.values
                      .map((k) => DropdownMenuItem(value: k, child: Text(k.label)))
                      .toList(),
                  validator: (v) => v == null ? 'Wajib dipilih' : null,
                  onChanged: (v) {
                    controller.kondisiEksterior.value = v;
                    controller.scheduleAutosave();
                  },
                )),
            const SizedBox(height: 12),
            Obx(() => DropdownButtonFormField<KondisiMesin>(
                  decoration: const InputDecoration(
                    labelText: 'Kondisi Mesin',
                    border: OutlineInputBorder(),
                  ),
                  value: controller.kondisiMesin.value,
                  items: KondisiMesin.values
                      .map((k) => DropdownMenuItem(value: k, child: Text(k.label)))
                      .toList(),
                  validator: (v) => v == null ? 'Wajib dipilih' : null,
                  onChanged: (v) {
                    controller.kondisiMesin.value = v;
                    controller.scheduleAutosave();
                  },
                )),
            const SizedBox(height: 12),
            TextFormField(
              decoration: const InputDecoration(
                labelText: 'Kilometer Saat Ini',
                border: OutlineInputBorder(),
                suffixText: 'km',
              ),
              keyboardType: TextInputType.number,
              validator: controller.validateKilometer,
              onChanged: (v) {
                controller.kilometer.value = v;
                controller.scheduleAutosave();
              },
            ),
            const SizedBox(height: 24),
            _sectionTitle('Lokasi Kendaraan Ditemukan'),
            Obx(() => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                controller.latitude.value != null
                                    ? 'Lat: ${controller.latitude.value!.toStringAsFixed(6)}, '
                                        'Lng: ${controller.longitude.value!.toStringAsFixed(6)}'
                                    : 'GPS belum diambil',
                              ),
                            ),
                            controller.isLoadingLocation.value
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2))
                                : IconButton(
                                    icon: const Icon(Icons.my_location),
                                    onPressed: controller.fetchCurrentLocation,
                                  ),
                          ],
                        ),
                        if (controller.lokasiPeringatan.value != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              controller.lokasiPeringatan.value!,
                              style: const TextStyle(color: Colors.deepOrange, fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                )),
            const SizedBox(height: 12),
            TextFormField(
              decoration: const InputDecoration(
                labelText: 'Keterangan Alamat',
                hintText: 'Nama jalan, patokan, dsb.',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
              onChanged: (v) {
                controller.alamat.value = v;
                controller.scheduleAutosave();
              },
            ),
            const SizedBox(height: 24),
            _sectionTitle('Kendaraan Bisa Dipindahkan?'),
            Obx(() => Row(
                  children: [
                    Expanded(
                      child: RadioListTile<bool>(
                        title: const Text('Ya'),
                        value: true,
                        groupValue: controller.bisaDipindahkan.value,
                        onChanged: (v) {
                          controller.bisaDipindahkan.value = v;
                          controller.scheduleAutosave();
                        },
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<bool>(
                        title: const Text('Tidak'),
                        value: false,
                        groupValue: controller.bisaDipindahkan.value,
                        onChanged: (v) {
                          controller.bisaDipindahkan.value = v;
                          controller.scheduleAutosave();
                        },
                      ),
                    ),
                  ],
                )),
            Obx(() => controller.bisaDipindahkan.value == false
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextFormField(
                      decoration: const InputDecoration(
                        labelText: 'Alasan Tidak Bisa Dipindahkan',
                        helperText: 'Minimal 30 karakter',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 3,
                      validator: controller.validateAlasanTidakBisaDipindahkan,
                      onChanged: (v) {
                        controller.alasanTidakBisaDipindahkan.value = v;
                        controller.scheduleAutosave();
                      },
                    ),
                  )
                : const SizedBox.shrink()),
            const SizedBox(height: 12),
            TextFormField(
              decoration: const InputDecoration(
                labelText: 'Catatan Tambahan (opsional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
              onChanged: (v) {
                controller.catatanTambahan.value = v;
                controller.scheduleAutosave();
              },
            ),
            const SizedBox(height: 24),
            _sectionTitle('Tanda Tangan Surveyor'),
            Container(
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SignaturePad(key: _signatureKey, onChanged: (_) {}),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () {
                    _signatureKey.currentState?.clear();
                    controller.clearSignature();
                  },
                  icon: const Icon(Icons.clear),
                  label: const Text('Hapus'),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _onExportSignature,
                  icon: const Icon(Icons.check),
                  label: const Text('Simpan Tanda Tangan'),
                ),
              ],
            ),
            Obx(() => controller.hasSignature.value
                ? const Text('Tanda tangan tersimpan',
                    style: TextStyle(color: Colors.green))
                : const SizedBox.shrink()),
            const SizedBox(height: 32),
            Obx(() => SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: controller.isSubmitting.value
                        ? null
                        : () async {
                            if (!_formKey.currentState!.validate()) return;
                            await controller.submit();
                          },
                    child: controller.isSubmitting.value
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Kirim Inspeksi'),
                  ),
                )),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      );

  Widget _photoGrid() {
    const frontBackLeftRight = [
      PhotoSlot.depan,
      PhotoSlot.belakang,
      PhotoSlot.kiri,
      PhotoSlot.kanan,
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
      childAspectRatio: 1.3,
      children: frontBackLeftRight.map(_photoTile).toList(),
    );
  }

  Widget _photoTile(PhotoSlot slot) {
    return Obx(() {
      final evidence = controller.photos[slot];
      return InkWell(
        onTap: controller.isCapturingPhoto.value
            ? null
            : () => controller.capturePhoto(slot),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
                color: evidence != null ? Colors.green : Colors.grey),
            borderRadius: BorderRadius.circular(8),
          ),
          child: evidence != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(File(evidence.localPath), fit: BoxFit.cover),
                      Positioned(
                        left: 4,
                        top: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          color: Colors.black54,
                          child: Text(slot.label,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 11)),
                        ),
                      ),
                    ],
                  ),
                )
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.camera_alt, size: 28, color: Colors.grey),
                      const SizedBox(height: 4),
                      Text(slot.label, style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
        ),
      );
    });
  }
}
