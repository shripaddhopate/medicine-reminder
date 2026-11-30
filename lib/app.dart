import 'package:flutter/material.dart';

import 'app_services.dart';
import 'ui/screens/dashboard_screen.dart';
import 'ui/theme.dart';

class MedicineReminderApp extends StatelessWidget {
  const MedicineReminderApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Medicine Reminder',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      themeMode: ThemeMode.light,
      home: DashboardScreen(services: services),
    );
  }
}
