import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/design_tokens.dart';

class AnalogVUMeterWidget extends StatelessWidget {
  final String channel;
  final double dbValue;
  final Color accent;
  final bool isDark;

  const AnalogVUMeterWidget({
    super.key,
    required this.channel,
    required this.dbValue,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = dbValue.clamp(-20.0, 3.0);
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F131A) : const Color(0xFFF0F2F5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.11) : Colors.black.withOpacity(0.10),
        ),
      ),
      child: CustomPaint(
        painter: _VUPainter(dbValue: clamped, accent: accent, isDark: isDark),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  channel,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: (isDark ? Colors.white : Colors.black).withOpacity(0.75),
                  ),
                ),
                Text(
                  '${clamped >= 0 ? '+' : ''}${clamped.toStringAsFixed(1)} dB',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                    color: clamped >= 0 ? const Color(0xFFF55C73) : accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VUPainter extends CustomPainter {
  final double dbValue;
  final Color accent;
  final bool isDark;

  _VUPainter({required this.dbValue, required this.accent, required this.isDark});

  double _angleForDB(double db) {
    final norm = pow((db.clamp(-20.0, 3.0) + 20.0) / 23.0, 1.32);
    return (-90.0 - 44.0 + norm * 88.0) * pi / 180.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width * 0.5, size.height * 1.04);
    final radius = min(size.width * 0.62, size.height * 0.80);

    final start = _angleForDB(-20.0);
    final zero = _angleForDB(0.0);
    final end = _angleForDB(3.0);

    final safePaint = Paint()
      ..color = accent.withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;

    final redPaint = Paint()
      ..color = const Color(0xFFF55C73)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: pivot, radius: radius);
    canvas.drawArc(rect, start, zero - start, false, safePaint);
    canvas.drawArc(rect, zero, end - zero, false, redPaint);

    final needleAngle = _angleForDB(dbValue);
    final tip = Offset(
      pivot.dx + cos(needleAngle) * (radius + 8),
      pivot.dy + sin(needleAngle) * (radius + 8),
    );
    final needlePaint = Paint()
      ..color = dbValue >= 0 ? const Color(0xFFF55C73) : accent
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(pivot, tip, needlePaint);
  }

  @override
  bool shouldRepaint(covariant _VUPainter old) =>
      old.dbValue != dbValue || old.accent != accent || old.isDark != isDark;
}
