import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// White rounded card with an optional icon chip + title header (bento tile).
class LgCard extends StatelessWidget {
  const LgCard({super.key, this.icon, this.title, this.trailing, required this.child, this.padding = const EdgeInsets.all(18), this.height, this.onTap, this.color});

  final IconData? icon;
  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  final double? height;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null) ...[
          Row(children: [
            if (icon != null) ...[IconChip(icon!), const SizedBox(width: 10)],
            Expanded(child: Text(title!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis)),
            ?trailing,
          ]),
          const SizedBox(height: 14),
        ],
        if (height != null) Expanded(child: child) else child,
      ]),
    );
    return SizedBox(
      height: height,
      child: Card(
        color: color,
        margin: EdgeInsets.zero,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// Small circular icon badge used in card headers.
class IconChip extends StatelessWidget {
  const IconChip(this.icon, {super.key, this.size = 34, this.color});
  final IconData icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: LgColors.line), color: color?.withValues(alpha: 0.12)),
        child: Icon(icon, size: size * 0.5, color: color ?? LgColors.ink),
      );
}

/// Big number with a small suffix, e.g. "72/100".
class BigValue extends StatelessWidget {
  const BigValue(this.value, {super.key, this.suffix, this.caption, this.color, this.size = 36});
  final String value;
  final String? suffix;
  final String? caption;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: value, style: TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: color ?? LgColors.ink, height: 1.05)),
          if (suffix != null) TextSpan(text: suffix, style: TextStyle(fontSize: size * 0.42, color: LgColors.inkSoft)),
        ])),
        if (caption != null) Text(caption!, style: const TextStyle(color: LgColors.inkSoft)),
      ]);
}

/// Soft pill with coloured text (status badge).
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, this.color, {super.key, this.dense = false});
  final String label;
  final Color color;
  final bool dense;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 12, vertical: dense ? 3 : 5),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(LgRadius.pill)),
        child: Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: TextStyle(color: Color.lerp(color, Colors.black, 0.25), fontWeight: FontWeight.w600, fontSize: dense ? 11 : 12)),
      );
}

/// Two-tone progress bar: filled part + soft remainder (like the reference "score" bar).
class ScoreBar extends StatelessWidget {
  const ScoreBar({super.key, required this.value, this.color = LgColors.primary, this.height = 22});
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    if (v <= 0.005) {
      return Container(height: height, decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)));
    }
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      return SizedBox(
        height: height,
        child: Row(children: [
          Container(width: max(height, w * v - 3), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8))),
          const SizedBox(width: 3),
          Expanded(child: Container(decoration: BoxDecoration(color: color.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(8)))),
        ]),
      );
    });
  }
}

/// Gradient scale with labels and a marker (e.g. Poor → World class).
class GradientScale extends StatelessWidget {
  const GradientScale({super.key, required this.value, required this.labels, this.colors = const [Color(0xFFDCFCE7), LgColors.running]});
  final double value;
  final List<String> labels;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (final l in labels) Text(l, style: const TextStyle(fontSize: 11, color: LgColors.inkSoft)),
      ]),
      const SizedBox(height: 6),
      LayoutBuilder(builder: (context, c) => SizedBox(
            height: 22,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(colors: colors), borderRadius: BorderRadius.circular(LgRadius.pill)),
                ),
              ),
              Positioned(
                left: (c.maxWidth - 16) * v,
                top: 3,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.last, width: 3),
                  ),
                ),
              ),
            ]),
          )),
    ]);
  }
}

/// Five-segment level bar; the active segment is where [value] sits relative to [max] (like a BP meter).
class LevelSegments extends StatelessWidget {
  const LevelSegments({super.key, required this.value, required this.max});
  final double value;
  final double max;

  static const _colors = [LgColors.running, Color(0xFF84CC16), LgColors.idle, LgColors.warning, LgColors.fault];

  @override
  Widget build(BuildContext context) {
    final ratio = max <= 0 ? 0.0 : value / max;
    // 0-60% | 60-80% | 80-95% | 95-100% | >100%
    final active = ratio > 1 ? 4 : ratio > 0.95 ? 3 : ratio > 0.8 ? 2 : ratio > 0.6 ? 1 : 0;
    return Row(children: [
      for (var i = 0; i < 5; i++) ...[
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: i == active ? 16 : 12,
            decoration: BoxDecoration(
              color: i <= active ? _colors[i] : _colors[i].withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        if (i < 4) const SizedBox(width: 4),
      ],
    ]);
  }
}

class DonutSegment {
  const DonutSegment(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
}

/// Donut chart with a centre label and a legend.
class DonutWithLegend extends StatelessWidget {
  const DonutWithLegend({super.key, required this.segments, required this.centerLabel, this.size = 120});
  final List<DonutSegment> segments;
  final String centerLabel;
  final double size;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final s = [size, c.maxHeight, c.maxWidth * 0.42].reduce(min);
        return _build(s);
      });

  Widget _build(double size) {
    final total = segments.fold<double>(0, (a, s) => a + s.value);
    return Row(children: [
      SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          PieChart(
            PieChartData(
              startDegreeOffset: -90,
              sectionsSpace: 3,
              centerSpaceRadius: size * 0.33,
              sections: [
                if (total == 0) PieChartSectionData(value: 1, color: LgColors.line, radius: size * 0.16, showTitle: false),
                for (final s in segments)
                  if (s.value > 0) PieChartSectionData(value: s.value, color: s.color, radius: size * 0.16, showTitle: false),
              ],
            ),
            duration: Duration.zero,
          ),
          Text(centerLabel, style: TextStyle(fontSize: size * 0.18, fontWeight: FontWeight.w600, color: LgColors.inkSoft)),
        ]),
      ),
      const SizedBox(width: 16),
      Expanded(
        // Legend never overflows: it scales down when the card is short.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 170,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final s in segments)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Container(width: 9, height: 9, decoration: BoxDecoration(color: s.color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(child: Text(s.label, style: const TextStyle(fontSize: 13))),
                Text(total == 0 ? '0%' : '${(100 * s.value / total).round()}%', style: const TextStyle(fontSize: 13, color: LgColors.inkSoft)),
              ]),
            ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// Compact sparkline with an optional dashed threshold line.
class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, this.threshold, this.color = LgColors.primary, this.filled = true});
  final List<double> values;
  final double? threshold;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) {
      return const Center(child: Text('Waiting for data…', style: TextStyle(color: LgColors.inkSoft, fontSize: 12)));
    }
    // Scale to the data so small process variations stay visible; draw the limit only when it is close enough.
    var lo = values.reduce(min), hi = values.reduce(max);
    final mean = values.reduce((a, b) => a + b) / values.length;
    final pad = max((hi - lo) * 0.25, max(mean.abs() * 0.01, 0.05));
    final showLimit = threshold != null && threshold! - hi <= max(hi - lo, mean.abs() * 0.04);
    if (showLimit) {
      lo = min(lo, threshold!);
      hi = max(hi, threshold!);
    }
    return LineChart(
      duration: Duration.zero,
      LineChartData(
        minY: lo - pad,
        maxY: hi + pad,
        minX: 0,
        maxX: (values.length - 1).toDouble(),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        extraLinesData: !showLimit
            ? null
            : ExtraLinesData(horizontalLines: [HorizontalLine(y: threshold!, color: LgColors.fault, strokeWidth: 1.5, dashArray: [5, 4])]),
        lineBarsData: [
          LineChartBarData(
            spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
            isCurved: true,
            curveSmoothness: 0.25,
            color: color,
            barWidth: 2.2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: filled,
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0.02)]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Simple table built from rows of widgets with a muted header (used for alarms, machines).
class LgTable extends StatelessWidget {
  const LgTable({super.key, required this.columns, required this.rows, this.flex, this.onRowTap, this.selectedRow, this.emptyText = 'No data'});
  final List<String> columns;
  final List<List<Widget>> rows;
  final List<int>? flex;
  final void Function(int index)? onRowTap;
  final int? selectedRow;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    int f(int i) => flex != null && i < flex!.length ? flex![i] : 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(children: [
          for (var i = 0; i < columns.length; i++)
            Expanded(flex: f(i), child: Text(columns[i], style: const TextStyle(color: LgColors.inkSoft, fontSize: 12))),
        ]),
      ),
      if (rows.isEmpty)
        Padding(padding: const EdgeInsets.all(16), child: Text(emptyText, style: const TextStyle(color: LgColors.inkSoft))),
      for (var r = 0; r < rows.length; r++)
        Material(
          color: r == selectedRow ? LgColors.surfaceMuted : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onRowTap == null ? null : () => onRowTap!(r),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(children: [
                for (var i = 0; i < rows[r].length; i++) Expanded(flex: f(i), child: Align(alignment: Alignment.centerLeft, child: rows[r][i])),
              ]),
            ),
          ),
        ),
    ]);
  }
}
