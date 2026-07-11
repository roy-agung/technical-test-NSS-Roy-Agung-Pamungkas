import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'views/vehicle_inspection_view.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: "NSS Technical Test",
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: VehicleInspectionView(surveyorName: '',),
      debugShowCheckedModeBanner: false,
    );
  }
}
