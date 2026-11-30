import 'package:flutter/material.dart';

import '../logic/dose_status.dart';

/// Light theme with large text and large touch targets for elderly users.
class AppColors {
  static const primary = Color(0xFF00695C); // teal
  static const background = Color(0xFFF5F7F6);
  static const text = Color(0xFF1C1C1C);
  static const textMuted = Color(0xFF555555);

  static const taken = Color(0xFF2E7D32);
  static const takenBg = Color(0xFFE8F5E9);
  static const pending = Color(0xFFE65100);
  static const pendingBg = Color(0xFFFFF3E0);
  static const upcoming = Color(0xFF616161);
  static const upcomingBg = Color(0xFFF0F0F0);
  static const missed = Color(0xFFC62828);
  static const missedBg = Color(0xFFFFEBEE);
}

class StatusStyle {
  const StatusStyle(this.label, this.color, this.background, this.icon);
  final String label;
  final Color color;
  final Color background;
  final IconData icon;
}

StatusStyle styleFor(DoseStatus status) => switch (status) {
      DoseStatus.taken =>
        const StatusStyle('TAKEN', AppColors.taken, AppColors.takenBg, Icons.check_circle),
      DoseStatus.pending => const StatusStyle(
          'PENDING', AppColors.pending, AppColors.pendingBg, Icons.notifications_active),
      DoseStatus.upcoming =>
        const StatusStyle('UPCOMING', AppColors.upcoming, AppColors.upcomingBg, Icons.schedule),
      DoseStatus.missed =>
        const StatusStyle('MISSED', AppColors.missed, AppColors.missedBg, Icons.error),
    };

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    brightness: Brightness.light,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  final t = base.textTheme;
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );
  const buttonText = TextStyle(fontSize: 20, fontWeight: FontWeight.w700);

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    textTheme: t.copyWith(
      headlineMedium: t.headlineMedium?.copyWith(
          fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.text),
      headlineSmall: t.headlineSmall?.copyWith(
          fontSize: 26, fontWeight: FontWeight.w700, color: AppColors.text),
      titleLarge: t.titleLarge?.copyWith(
          fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.text),
      titleMedium: t.titleMedium?.copyWith(
          fontSize: 21, fontWeight: FontWeight.w600, color: AppColors.text),
      bodyLarge: t.bodyLarge?.copyWith(fontSize: 20, color: AppColors.text),
      bodyMedium: t.bodyMedium?.copyWith(fontSize: 18, color: AppColors.text),
      bodySmall: t.bodySmall?.copyWith(fontSize: 16, color: AppColors.textMuted),
      labelLarge: t.labelLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      toolbarHeight: 72,
      titleTextStyle: TextStyle(
          fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.text),
      iconTheme: IconThemeData(size: 30),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 64),
        textStyle: buttonText,
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 64),
        textStyle: buttonText,
        shape: shape,
        side: const BorderSide(color: AppColors.primary, width: 2),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 52),
        textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      labelStyle: TextStyle(fontSize: 20),
      hintStyle: TextStyle(fontSize: 18, color: AppColors.textMuted),
      errorStyle: TextStyle(fontSize: 16),
    ),
    chipTheme: base.chipTheme.copyWith(
      labelStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(fontSize: 19, color: Colors.white),
    ),
  );
}
