import 'package:material_ui/material_ui.dart';

import '../core/api/models.dart';

/// Industrial HMI palette (ISA-101 inspired: muted background, colour reserved for state).
class LgColors {
  static const running = Color(0xFF2E9E4F);
  static const warning = Color(0xFFE0A800);
  static const fault = Color(0xFFD32F2F);
  static const maintenance = Color(0xFF1E88E5);
  static const idle = Color(0xFFB8A040);
  static const surface = Color(0xFF1B1F24);
  static const background = Color(0xFF121417);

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
        BatchStatus.PENDING_WEIGHING => Colors.blueGrey,
        BatchStatus.CANCELLED => Colors.grey,
      };

  static Color forSeverity(AlertSeverity s) => s == AlertSeverity.CRITICAL ? fault : warning;
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF2F6FB0), brightness: Brightness.dark)
      .copyWith(surface: LgColors.surface);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: LgColors.background,
    visualDensity: VisualDensity.standard,
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    cardTheme: const CardThemeData(margin: EdgeInsets.all(6)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(120, 48), textStyle: const TextStyle(fontSize: 16)),
    ),
  );
}
