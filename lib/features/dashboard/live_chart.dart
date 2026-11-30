import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/models.dart';
import '../../core/config.dart';
import '../../ui/theme.dart';

/// Rolling 60-second line chart with a red safety-threshold line (FR-3.2).
class LiveChart extends StatelessWidget {
  const LiveChart({
    super.key,
    required this.title,
    required this.unit,
    required this.samples,
    required this.value,
    required this.threshold,
    required this.color,
  });

  final String title;
  final String unit;
  final List<Telemetry> samples;
  final double Function(Telemetry) value;
  final double Function(Telemetry) threshold;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final now = samples.isEmpty ? DateTime.now().toUtc() : samples.last.recordedAtUtc;
    final spots = [
      for (final t in samples) FlSpot(-now.difference(t.recordedAtUtc).inMilliseconds / 1000.0, value(t)),
    ];
    final limit = samples.isEmpty ? 0.0 : threshold(samples.last);
    final values = spots.map((s) => s.y).toList()..add(limit);
    final minY = values.isEmpty ? 0.0 : values.reduce(min);
    final maxY = values.isEmpty ? 1.0 : values.reduce(max);
    final pad = max(1.0, (maxY - minY) * 0.15);
    final current = samples.isEmpty ? null : value(samples.last);
    final over = current != null && current > limit;

    return DecoratedBox(
      decoration: BoxDecoration(color: LgColors.surfaceMuted, borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Padding(padding: const EdgeInsets.only(left: 8), child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
            const Spacer(),
            Text(
              current == null ? '--' : '${current.toStringAsFixed(2)} $unit',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: over ? LgColors.fault : LgColors.ink),
            ),
            const SizedBox(width: 8),
            Text('limit ${limit.toStringAsFixed(1)} $unit', style: const TextStyle(fontSize: 12, color: LgColors.inkSoft)),
          ]),
          const SizedBox(height: 8),
          Expanded(
            child: LineChart(
              duration: Duration.zero,
              LineChartData(
                minX: -AppConfig.chartWindowSeconds.toDouble(),
                maxX: 0,
                minY: minY - pad,
                maxY: maxY + pad,
                clipData: const FlClipData.all(),
                gridData: FlGridData(drawVerticalLine: false, getDrawingHorizontalLine: (_) => const FlLine(color: LgColors.line, strokeWidth: 1)),
                borderData: FlBorderData(show: false),
                lineTouchData: const LineTouchData(enabled: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 15,
                      reservedSize: 22,
                      getTitlesWidget: (v, _) => Text('${v.toInt()}s', style: const TextStyle(fontSize: 10, color: LgColors.inkSoft)),
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, meta) => Text(meta.formattedValue, style: const TextStyle(fontSize: 10, color: LgColors.inkSoft)),
                    ),
                  ),
                ),
                extraLinesData: ExtraLinesData(horizontalLines: [
                  HorizontalLine(
                    y: limit,
                    color: LgColors.fault,
                    strokeWidth: 2,
                    dashArray: [6, 4],
                    label: HorizontalLineLabel(show: true, labelResolver: (_) => 'MAX', style: const TextStyle(color: LgColors.fault, fontSize: 10)),
                  ),
                ]),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.2,
                    color: color,
                    barWidth: 2,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(show: true, color: color.withValues(alpha: 0.12)),
                  ),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Compact radial gauge for OEE components.
class OeeGauge extends StatelessWidget {
  const OeeGauge({super.key, required this.label, required this.value, this.size = 84});
  final String label;
  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    final color = v >= 0.85 ? LgColors.running : (v >= 0.6 ? LgColors.warning : LgColors.fault);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox.expand(child: CircularProgressIndicator(value: v, strokeWidth: 8, color: color, backgroundColor: LgColors.line)),
          Text('${(v * 100).toStringAsFixed(0)}%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ]),
      ),
      const SizedBox(height: 4),
      Text(label, style: const TextStyle(fontSize: 12)),
    ]);
  }
}
