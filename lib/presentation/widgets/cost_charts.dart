import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';

class ChartSlice {
  final String label;
  final double value;
  final Color color;

  const ChartSlice({
    required this.label,
    required this.value,
    required this.color,
  });
}

class CostDonutChart extends StatelessWidget {
  final List<ChartSlice> slices;

  const CostDonutChart({super.key, required this.slices});

  @override
  Widget build(BuildContext context) {
    final positive = slices.where((s) => s.value > 0).toList();
    final total = positive.fold<double>(0, (sum, s) => sum + s.value);

    if (total <= 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text('Chưa có dữ liệu chi phí để vẽ biểu đồ.',
              style: TextStyle(color: AppTheme.textMuted)),
        ),
      );
    }

    return Row(
      children: [
        SizedBox(
          width: 130,
          height: 130,
          child: CustomPaint(
            painter: _DonutPainter(slices: positive, total: total),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Tổng', style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted)),
                  Text(
                    AppFormatters.formatVnd(total),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryGreen),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: positive.map((s) {
              final pct = (s.value / total * 100).toStringAsFixed(1);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        s.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    Text(
                      '$pct%',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<ChartSlice> slices;
  final double total;

  const _DonutPainter({required this.slices, required this.total});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 8;
    const strokeWidth = 20.0;
    final rect = Rect.fromCircle(center: center, radius: radius - strokeWidth / 2);

    double startAngle = -math.pi / 2;
    for (final s in slices) {
      final sweep = (s.value / total) * 2 * math.pi;
      final paint = Paint()
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => true;
}

class CostBarChart extends StatelessWidget {
  final Map<String, double> data; // period label -> value
  final Color barColor;

  const CostBarChart({
    super.key,
    required this.data,
    this.barColor = AppTheme.primaryGreen,
  });

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: Text('Chưa có dữ liệu theo thời gian.', style: TextStyle(color: AppTheme.textMuted)),
        ),
      );
    }

    final keys = data.keys.toList()..sort();
    final recentKeys = keys.length > 8 ? keys.sublist(keys.length - 8) : keys;
    double maxVal = 0;
    for (final k in recentKeys) {
      final v = (data[k] ?? 0).abs();
      if (v > maxVal) maxVal = v;
    }
    if (maxVal <= 0) maxVal = 1;

    return SizedBox(
      height: 160,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: recentKeys.map((k) {
          final val = data[k] ?? 0;
          final ratio = (val.abs() / maxVal).clamp(0.05, 1.0);
          final shortLabel = k.length == 7 ? '${k.substring(5)}/${k.substring(2, 4)}' : k;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    val >= 1000000
                        ? '${(val / 1000000).toStringAsFixed(1)}tr'
                        : val >= 1000
                            ? '${(val / 1000).toStringAsFixed(0)}k'
                            : val.toStringAsFixed(0),
                    style: const TextStyle(fontSize: 9.5, color: AppTheme.textMuted),
                    maxLines: 1,
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 105 * ratio,
                    decoration: BoxDecoration(
                      color: val >= 0 ? barColor : Colors.red.shade400,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    shortLabel,
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
