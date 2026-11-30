import 'package:material_ui/material_ui.dart';

import '../core/api/models.dart';

/// Light "bento" design system: soft grey canvas, white rounded cards, colour reserved for state
/// (in line with ISA-101 HMI guidance: neutral background, colour only where it means something).
class LgColors {
  static const background = Color(0xFFE9ECEF);
  static const surface = Colors.white;
  static const surfaceMuted = Color(0xFFF3F4F6);
  static const line = Color(0xFFE5E7EB);
  static const ink = Color(0xFF16181D);
  static const inkSoft = Color(0xFF8A8F98);
  static const primary = Color(0xFF2F6BFF);
  static const primarySoft = Color(0xFFC7D7FF);

  static const running = Color(0xFF22C55E);
  static const warning = Color(0xFFF59E0B);
  static const fault = Color(0xFFEF4444);
  static const maintenance = Color(0xFF3B82F6);
  static const idle = Color(0xFFEAB308);

  static Color forState(MachineState s) => switch (s) {
        MachineState.RUNNING => running,
        MachineState.WARNING => warning,
        MachineState.IDLE => idle,
        MachineState.FAULT || MachineState.STOPPED => fault,
        MachineState.MAINTENANCE => maintenance,
      };

  static Color forBatch(BatchStatus s) => switch (s) {
        BatchStatus.PASS => running,
        BatchStatus.HOLD => warning,
        BatchStatus.REJECT => fault,
        BatchStatus.PENDING_QC => maintenance,
        BatchStatus.PENDING_WEIGHING => inkSoft,
        BatchStatus.CANCELLED => inkSoft,
      };

  static Color forSeverity(AlertSeverity s) => s == AlertSeverity.CRITICAL ? fault : warning;
}

class LgRadius {
  static const card = 22.0;
  static const pill = 999.0;
  static const field = 14.0;
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: LgColors.primary, brightness: Brightness.light).copyWith(
    primary: LgColors.primary,
    surface: LgColors.surface,
    onSurface: LgColors.ink,
    surfaceContainerLowest: LgColors.surface,
    surfaceContainerLow: LgColors.surfaceMuted,
    surfaceContainer: LgColors.surfaceMuted,
    outline: LgColors.line,
    outlineVariant: LgColors.line,
    error: LgColors.fault,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Outfit');
  final text = base.textTheme.apply(bodyColor: LgColors.ink, displayColor: LgColors.ink);

  return base.copyWith(
    scaffoldBackgroundColor: LgColors.background,
    textTheme: text.copyWith(
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: LgColors.surface,
      elevation: 0,
      margin: const EdgeInsets.all(6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LgRadius.card)),
      clipBehavior: Clip.antiAlias,
    ),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, foregroundColor: LgColors.ink, elevation: 0),
    dividerTheme: const DividerThemeData(color: LgColors.line, space: 1),
    listTileTheme: const ListTileThemeData(iconColor: LgColors.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: LgColors.surfaceMuted,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(LgRadius.field), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(LgRadius.field), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LgRadius.field),
        borderSide: const BorderSide(color: LgColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LgRadius.field),
        borderSide: const BorderSide(color: LgColors.fault),
      ),
      labelStyle: const TextStyle(color: LgColors.inkSoft),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: LgColors.ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(120, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LgRadius.pill)),
        textStyle: const TextStyle(fontFamily: 'Outfit', fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: LgColors.ink,
        minimumSize: const Size(100, 44),
        side: const BorderSide(color: LgColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LgRadius.pill)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: LgColors.primary)),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: LgColors.ink,
        selectedForegroundColor: Colors.white,
        side: const BorderSide(color: LgColors.line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: LgColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LgRadius.card)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: LgColors.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    tabBarTheme: const TabBarThemeData(labelColor: LgColors.ink, indicatorColor: LgColors.ink, unselectedLabelColor: LgColors.inkSoft),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: LgColors.primary),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? LgColors.running : null),
    ),
  );
}
