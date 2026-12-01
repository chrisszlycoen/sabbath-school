import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A small, resolution-independent companion; no downloads or looping animation.
class PeaceDove extends StatelessWidget {
  const PeaceDove({super.key, this.size = 110});
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Transform.translate(
        offset: Offset(0, (1 - value) * 16),
        child: Transform.rotate(
          angle: (1 - value) * -.12,
          child: CustomPaint(
            size: Size.square(size),
            painter: _DovePainter(value),
          ),
        ),
      ),
    ),
  );
}

class _DovePainter extends CustomPainter {
  const _DovePainter(this.arrival);
  final double arrival;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120, size.height / 120);
    final glow = Paint()
      ..color = const Color(0xFFE9C994).withValues(alpha: .10);
    canvas.drawCircle(const Offset(62, 58), 48, glow);
    canvas.drawCircle(
      const Offset(62, 58),
      36,
      Paint()..color = const Color(0xFFE9C994).withValues(alpha: .08),
    );
    final farWing = Path()
      ..moveTo(61, 68)
      ..cubicTo(32, 60, 28, 27, 35, 14 + (1 - arrival) * 12)
      ..cubicTo(43, 32, 67, 38, 76, 57)
      ..close();
    canvas.drawPath(farWing, Paint()..color = const Color(0xFFDECBBE));
    final bird = Path()
      ..moveTo(21, 87)
      ..lineTo(38, 68)
      ..cubicTo(47, 70, 50, 71, 60, 68)
      ..cubicTo(48, 55, 48, 31, 59, 16)
      ..cubicTo(61, 38, 77, 43, 80, 57)
      ..cubicTo(84, 47, 96, 46, 99, 55)
      ..cubicTo(104, 67, 91, 77, 79, 78)
      ..cubicTo(66, 91, 52, 94, 38, 83)
      ..lineTo(21, 87)
      ..close();
    canvas.drawPath(bird, Paint()..color = const Color(0xFFFFF6E8));
    canvas.drawPath(
      Path()
        ..moveTo(99, 57)
        ..lineTo(108, 61)
        ..lineTo(98, 64)
        ..close(),
      Paint()..color = const Color(0xFFE0B878),
    );
    canvas.drawCircle(
      const Offset(94, 56),
      1.6,
      Paint()..color = const Color(0xFF4E3036),
    );
    final stem = Paint()
      ..color = const Color(0xFFB6BE92)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(104, 63), const Offset(107, 83), stem);
    for (var i = 0; i < 3; i++) {
      final y = 71.0 + i * 5;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(103, y), width: 7, height: 3),
        stem,
      );
    }
  }

  @override
  bool shouldRepaint(_DovePainter old) => arrival != old.arrival;
}

class SabbathLandscape extends StatelessWidget {
  const SabbathLandscape({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, 110),
      painter: _LandscapePainter(
        Theme.of(context).brightness == Brightness.dark,
      ),
    ),
  );
}

class _LandscapePainter extends CustomPainter {
  const _LandscapePainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * .67, h * .69);
    final radius = h * .27;
    canvas.drawCircle(
      center,
      radius * 2.4,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFEAC18B).withValues(alpha: .3),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 2.4)),
    );
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFFECC798));
    final rays = Paint()
      ..color = const Color(0xFFECC798).withValues(alpha: .35)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 7; i++) {
      final angle = math.pi + i * math.pi / 6;
      canvas.drawLine(
        center + Offset(math.cos(angle), math.sin(angle)) * (radius + 8),
        center + Offset(math.cos(angle), math.sin(angle)) * (radius + 13),
        rays,
      );
    }
    final far = Path()
      ..moveTo(0, h * .8)
      ..cubicTo(w * .18, h * .2, w * .32, h, w * .48, h * .72)
      ..cubicTo(w * .72, h * .36, w * .82, h * .77, w, h * .5)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      far,
      Paint()..color = dark ? const Color(0xFF55404C) : const Color(0xFFD9B8AE),
    );
    final near = Path()
      ..moveTo(0, h * .9)
      ..cubicTo(w * .23, h * .65, w * .34, h * .98, w * .52, h * .89)
      ..cubicTo(w * .73, h * .68, w * .85, h * .86, w, h * .76)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      near,
      Paint()..color = dark ? const Color(0xFF362A35) : const Color(0xFFB88D89),
    );
  }

  @override
  bool shouldRepaint(_LandscapePainter old) => old.dark != dark;
}
